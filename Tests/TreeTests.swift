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
        print("Tree tests passed")
    }
}
