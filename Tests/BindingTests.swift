import Foundation
@main struct BindingTests {
    static func main() {
        var tree = Tree()
        func agent(_ pane:String,_ session:String="",_ title:String="Codex",name:String="") -> LiveAgent {
            LiveAgent(pane:pane,name:name,status:"idle",session:session,cwd:"/tmp",
                      workspace:String(pane.prefix(2)),title:title,focused:pane == "wF:p2")
        }
        let agents = ["w1:p1","wF:p1","wF:p2"].map { agent($0) }
        let first = tree.syncSessions(agents,labels:["w1":"Draft"])
        precondition(first.count == 3 && tree.current=="root")
        precondition(tree.nodes.filter{$0.kind == "task"}.count == 2)
        precondition(tree.syncSessions(agents,labels:[:]).isEmpty)
        precondition(tree.nodes.count == 6)
        let primary = first[0]
        tree.syncSessions([agent("w1:p1","s1","Investigate latency")],labels:[:])
        precondition(tree.node(primary)?.title=="Investigate latency")
        tree.edit(primary){$0.title="My label";$0.customTitle=true;$0.body="keep";$0.posX=15}
        tree.reparent(primary,"root")
        tree.syncSessions([],labels:[:])
        precondition(tree.node(primary)?.status=="offline")
        let moved = agent("wF:p3","s1","renamed",name:"work")
        precondition(tree.syncSessions([moved],labels:[:]).isEmpty)
        let n=tree.node(primary)!
        precondition(n.title=="My label" && n.body=="keep" && n.posX==nil && n.parent=="root")
        precondition(n.status=="idle" && n.pane=="wF:p3" && n.agent=="work")
        tree.removeCard(primary)
        precondition(tree.syncSessions([moved],labels:[:]).isEmpty)
        precondition(tree.node(primary)!.archived)
        let reused = agent("wF:p3","s2","Next",name:"work")
        precondition(!n.matches(reused))
        let next = tree.syncSessions([reused],labels:[:])
        precondition(next.count==1 && !tree.node(next[0])!.archived)
        tree.edit(next[0]){$0.posX=15;$0.posY=70}
        precondition(tree.syncSessions([reused],labels:[:]).isEmpty && tree.node(next[0])?.posX==15)
        tree.append(Leaf(id:"pending",parent:"root",kind:"session",title:"start",agent:"launch",status:"starting"),focus:true)
        precondition(tree.syncSessions([agent("wF:p4","s4","Launching",name:"launch")],labels:[:],starting:["pending"]).isEmpty)
        precondition(tree.node("pending")?.status=="starting")
        print("Automatic session sync tests passed")
    }
}
