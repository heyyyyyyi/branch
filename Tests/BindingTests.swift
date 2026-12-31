import Foundation
@main struct BindingTests {
    static func main() {
        var tree = Tree()
        let agents = ["w1:p1","wF:p1","wF:p2"].map { id in
            LiveAgent(pane:id,name:"",status:"idle",session:"",cwd:"/tmp",
                      workspace:String(id.prefix(2)),title:"Codex",focused:id == "wF:p2")
        }
        precondition(tree.bindWorkspaces(agents,labels:["w1":"Draft"]) == 3)
        precondition(tree.node(tree.current)?.pane == "wF:p2")
        precondition(tree.nodes.filter{$0.kind == "task"}.count == 2)
        precondition(tree.bindWorkspaces(agents,labels:[:]) == 0)
        precondition(tree.nodes.count == 6)
        let original = Leaf(kind:"session",pane:"w1:p1",agent:"work",session:"first")
        let reused = LiveAgent(pane:"w1:p1",name:"work",status:"idle",session:"second",cwd:"/tmp",workspace:"w1",title:"Next",focused:true)
        precondition(!original.matches(reused))
        print("Workspace binding tests passed")
    }
}
