import Foundation
@main struct Test {
    static func main() throws {
        var tree = Tree()
        tree.append(Leaf(id:"a",parent:"root",title:"排查"),focus:true)
        tree.append(Leaf(id:"b",parent:"a",title:"后台"),focus:false)
        precondition(tree.current=="a")
        tree.select("b")
        tree.reparent("a","b")
        precondition(tree.node("a")?.parent=="root")
        tree.move(-1)
        precondition(tree.current=="a")
        tree.move(1)
        precondition(tree.current=="b")
        tree.archive("a")
        precondition(tree.current=="root")
        tree.archive("a")
        tree.select("b")
        tree.edit("b") { $0.finished = Date().timeIntervalSince1970 }
        precondition(tree.journal().contains("[x] 排查 → 后台"))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:url) }
        try tree.save(to:url)
        let other = try Tree.load(url)
        precondition(other.nodes == tree.nodes && other.current=="b")
        precondition(tree.toggleLink("a","b"))
        precondition(!tree.toggleLink("b","a"))
        precondition(!tree.toggleLink("b","b"))
        tree.removeCard("a")
        precondition(tree.node("a")!.archived && tree.node("b")!.parent=="root")
        tree.restore("a")
        precondition(!tree.node("a")!.archived && tree.node("b")!.parent=="a")
        tree.removeCard("root")
        precondition(!tree.node("root")!.archived)
        tree.edit("b"){$0.posX = -6; $0.posY = 35}
        precondition(tree.toggleLink("a","b"))
        try tree.save(to:url)
        let restored = try Tree.load(url)
        precondition(restored.node("b")?.posX == -6 && restored.node("a")?.links == ["b"])
        print("Tree and card tests passed")
    }
}
