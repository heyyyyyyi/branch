import Foundation
import SQLite3

/// Query only local navigation metadata, on demand. Never open a rollout.
struct CodexEntry: Equatable {
    let id:String
    let name:String
    let cwd:String
    static func uuid(_ text:String) -> String? {
        let trimmed=text.trimmingCharacters(in:.whitespacesAndNewlines)
        let candidate:String
        if let url=URL(string:trimmed), url.scheme == "codex",url.host == "threads" {
            candidate=url.lastPathComponent
        } else {candidate=trimmed}
        guard let uuid=UUID(uuidString:candidate) else {return nil}
        return uuid.uuidString.lowercased()
    }
    static func deepLink(_ text:String) -> URL? {
        guard let id=uuid(text) else {return nil}
        return URL(string:"codex://threads/"+id)
    }
    static func recent(home:URL) -> [CodexEntry] {
        let urls=(try? FileManager.default.contentsOfDirectory(at:home,includingPropertiesForKeys:nil)) ?? []
        let stores=urls.filter{$0.lastPathComponent.hasPrefix("state_") && $0.pathExtension=="sqlite"}
            .sorted{$0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedDescending}
        for url in stores {
            if let threads=loadDatabase(url) {return threads}
        }
        guard let contents=try? String(contentsOf:home.appendingPathComponent("session_index.jsonl"),encoding:.utf8) else {return []}
        var seen=Set<String>(),answer=[CodexEntry]()
        for line in contents.split(separator:"\n").reversed(){
            guard let row=try? JSONSerialization.jsonObject(with:Data(line.utf8)) as? [String:Any],
                  let key=row["id"] as? String,let id=uuid(key),seen.insert(id).inserted else {continue}
            let name=(row["thread_name"] as? String) ?? "Codex"
            answer.append(CodexEntry(id:id,name:String(name.prefix(110)),cwd:""))
        }
        return answer
    }
    private static func loadDatabase(_ url:URL) -> [CodexEntry]? {
        var db:OpaquePointer?
        defer {sqlite3_close(db)}
        guard sqlite3_open_v2(url.path,&db,SQLITE_OPEN_READONLY,nil)==SQLITE_OK else {return nil}
        sqlite3_busy_timeout(db,800)
        let filter = " FROM threads WHERE archived=0 AND source NOT LIKE '%subagent%' ORDER BY updated_at DESC"
        for label in ["substr(name,1,110)", "NULL"] {
            var statement:OpaquePointer?
            defer {sqlite3_finalize(statement)}
            let sql = "SELECT id, "+label+", cwd"+filter
            guard sqlite3_prepare_v2(db,sql,-1,&statement,nil)==SQLITE_OK else {continue}
            func string(_ i:Int32) -> String {
                guard let ptr=sqlite3_column_text(statement,i) else {return ""}
                return String(cString:ptr)
            }
            var result=[CodexEntry]()
            var code=sqlite3_step(statement)
            while code==SQLITE_ROW {
                if let id=uuid(string(0)){
                    let name=string(1).trimmingCharacters(in:.whitespacesAndNewlines)
                    let label=name.isEmpty ? "Codex · "+String(id.suffix(8)) : name
                    result.append(CodexEntry(id:id,name:label,cwd:string(2)))
                }
                code=sqlite3_step(statement)
            }
            if code==SQLITE_DONE {return result}
        }
        return nil
    }
}
