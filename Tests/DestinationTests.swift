import Foundation
@main struct DestinationTests {
    static func main() {
        var t = Tree()
        let group = Leaf(id:"project",parent:"root",title:"demo · w3",path:"/tmp/demo",workspace:"w3")
        let one = Leaf(id:"one",parent:"project",kind:"session",title:"p1 · 调查慢查询 | demo",path:"/tmp/demo",status:"idle")
        let two = Leaf(id:"two",parent:"project",kind:"session",title:"p2 · 写测试 | demo",path:"/tmp/demo",status:"idle")
        precondition(group.displayTitle=="demo" && one.displayTitle=="调查慢查询")
        t.append(group,focus:true)
        t.append(one,focus:true)
        t.append(two,focus:true)
        precondition(t.preferredSession(under:"project")?.id=="two")
        precondition(t.journal().contains("demo → 写测试") && !t.journal().contains("p2 ·"))
        t.edit("two"){$0.status="offline"}
        precondition(t.preferredSession(under:"project")?.id=="one")
        t.archive("one")
        precondition(t.preferredSession(under:"project")==nil)
        precondition(t.projectPath("two")=="/tmp/demo")
        precondition(!Leaf.safeProject("/") && !Leaf.safeProject(""))
        precondition(Leaf.notionURL("notion://www.notion.so/test")?.absoluteString=="https://www.notion.so/test")
        precondition(Leaf.notionURL("https://notion.so.evil.example/")==nil)
        precondition(Leaf.notionURL("javascript:alert(1)")==nil)
        precondition(Leaf(kind:"chrome",link:"https://team.notion.site/some-page").destination=="notion")
        precondition(Leaf(kind:"chrome",link:"https://example.org").destination=="chrome")
        print("Destination tests passed")
    }
}
