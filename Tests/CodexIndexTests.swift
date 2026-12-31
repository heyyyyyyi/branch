import Foundation
import SQLite3
@main struct CodexIndexTests {
    static func main() throws {
        let id="19888231-07bb-4516-8024-356723544152"
        precondition(CodexEntry.uuid("codex://threads/"+id)==id)
        precondition(CodexEntry.deepLink(id)?.absoluteString=="codex://threads/"+id)
        precondition(CodexEntry.deepLink("https://example.org/"+id)==nil)
        precondition(CodexEntry.uuid("--last")==nil)
        let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        defer {try? FileManager.default.removeItem(at:dir)}
        let line=try JSONSerialization.data(withJSONObject:["thread_name":"Demo","id":id])
        try line.write(to:dir.appendingPathComponent("session_index.jsonl"))
        precondition(CodexEntry.recent(home:dir).first?.name=="Demo")
        var db:OpaquePointer?
        precondition(sqlite3_open(dir.appendingPathComponent("state_5.sqlite").path,&db)==SQLITE_OK)
        let sql="""
        CREATE TABLE threads(id TEXT, name TEXT, cwd TEXT, source TEXT, archived INT, updated_at INT);
        INSERT INTO threads VALUES ('\(id)','Task','/tmp/project','cli',0,1);
        INSERT INTO threads VALUES ('\(UUID().uuidString)','Hidden','/tmp','subagent',0,2);
        INSERT INTO threads VALUES ('\(UUID().uuidString)','Old','/tmp','cli',1,3);
        """
        precondition(sqlite3_exec(db,sql,nil,nil,nil)==SQLITE_OK)
        sqlite3_close(db)
        precondition(CodexEntry.recent(home:dir)==[CodexEntry(id:id,name:"Task",cwd:"/tmp/project")])
        print("Codex metadata and deep-link tests passed")
    }
}
