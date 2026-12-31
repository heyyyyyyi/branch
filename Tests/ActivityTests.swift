import Foundation
import SQLite3

@main struct ActivityTests {
    static func main() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:dir) }
        func sql(_ file:String, _ statements:String) {
            var db:OpaquePointer?
            precondition(sqlite3_open(dir.appendingPathComponent(file).path,&db)==SQLITE_OK)
            defer {sqlite3_close(db)}
            precondition(sqlite3_exec(db,statements,nil,nil,nil)==SQLITE_OK)
        }
        let ids = (0..<10).map { _ in UUID().uuidString.lowercased() }
        let history="thread_history_1.sqlite"
        let state="state_5.sqlite"
        let now = 10000.0
        precondition(CodexActivity.snapshot(ids:Set(ids),home:dir,now:now).isEmpty)
        sql(history,"""
            CREATE TABLE thread_turns(thread_id,turn_id,rollout_ordinal INTEGER,status,started_at INTEGER);
            CREATE TABLE thread_items(thread_id,turn_id,rollout_ordinal INTEGER,created_at_ms INTEGER,completed_at_ms INTEGER);
            INSERT INTO thread_turns VALUES
            ('\(ids[0])','a',1,'completed',1), ('\(ids[0])','b',2,'inProgress',2),
            ('\(ids[1])','c',1,'completed',5), ('\(ids[2])','d',2,'interrupted',5),
            ('\(ids[3])','e',2,'failed',5), ('\(ids[4])','f',2,'completed',2),
            ('\(ids[5])','g',2,'inProgress',2), ('\(ids[6])','h',2,'new-format',3),
            ('\(ids[9])','i',2,'inProgress',9999);
            INSERT INTO thread_items VALUES ('\(ids[0])','b',1,0,9999000), ('\(ids[5])','old',1,9999000,NULL);
            """)
        sql(state,"""
            CREATE TABLE threads(id,has_user_event);
            CREATE TABLE thread_read_receipts(thread_id,first_unread_turn,last_published_turn);
            INSERT INTO threads VALUES ('\(ids[1])',1),('\(ids[4])',1),('\(ids[7])',0);
            INSERT INTO thread_read_receipts VALUES ('\(ids[1])','c','c'),('\(ids[4])','old','old');
            """)
        let snapshot = CodexActivity.snapshot(ids:Set(ids.dropLast()),home:dir,now:now)
        for (i,expected) in ["working","done","interrupted","failed","completed","stale","unknown","idle"].enumerated() {
            precondition(snapshot[ids[i]] == expected)
        }
        precondition(snapshot.count == 8 && snapshot[ids[8]] == nil && snapshot[ids[9]] == nil)
        sql(state,"UPDATE thread_read_receipts SET first_unread_turn=NULL")
        sql(history,"UPDATE thread_turns SET status='completed' WHERE turn_id='b'")
        let next = CodexActivity.snapshot(ids:[ids[0],ids[1],ids[9]],home:dir,now:now)
        precondition(next == [ids[0]:"completed",ids[1]:"completed",ids[9]:"working"])

        var tree = Tree()
        tree.append(Leaf(id:"parent",parent:"root",kind:"task"),focus:false)
        tree.append(Leaf(id:"gui",parent:"parent",kind:"codex",session:ids[0],openWith:"gui"),focus:false)
        tree.append(Leaf(id:"tab",parent:"root",kind:"session",pane:"p1",session:ids[0],status:"working"),focus:false)
        tree.append(Leaf(id:"link",parent:"root",kind:"shortcut",targetID:"tab"),focus:false)
        tree.append(Leaf(id:"free",parent:"root",kind:"session",pane:"p2"),focus:false)
        tree.append(Leaf(id:"unbound",parent:"root",kind:"codex"),focus:false)
        tree.append(Leaf(id:"hidden",parent:"root",kind:"codex",session:ids[1],archived:true),focus:false)
        tree.edit("parent"){$0.collapsed=true}
        precondition(tree.trackedThreads == [ids[0]])
        func agent(_ state:String, _ id:String) -> LiveAgent {
            LiveAgent(pane:"p1",name:"test",status:state,session:id,cwd:"",workspace:"",title:"",focused:false)
        }
        let signals=tree.activity(live:[agent("blocked",ids[0])],codex:snapshot,starting:[],connected:true)
        precondition(signals["gui"]?["state"]=="blocked" && signals["gui"]==signals["tab"])
        precondition(signals["link"]==signals["tab"] && signals["hidden"]==nil && signals["unbound"]==nil)
        precondition(signals["free"]?["state"]=="offline")
        let lost=tree.activity(live:[],codex:next,starting:[],connected:false)
        precondition(lost["gui"]?["state"]=="completed" && lost["free"]?["state"]=="disconnected")
        let reused=tree.activity(live:[agent("working",ids[1])],codex:[:],starting:[],connected:true)
        precondition(reused["gui"]?["state"]=="unknown" && reused["tab"]?["state"]=="offline")
        let start=tree.activity(live:[],codex:snapshot,starting:["gui"],connected:true)
        precondition(start["gui"]?["state"]=="starting")
        precondition(tree.current=="root" && tree.node("parent")!.collapsed)
        print("Read-only Codex turn status, freshness, herdr priority and shortcut tests passed")
    }
}
