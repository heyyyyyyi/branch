import Foundation

struct Leaf: Codable, Equatable {
    var id = UUID().uuidString
    var parent = ""
    var kind = "task"
    var title = ""
    var body = ""
    var path = ""
    var link = ""
    var tab = ""
    var pane = ""
    var agent = ""
    var session = ""
    var status = ""
    var collapsed = false
    var archived = false
    var created = Date().timeIntervalSince1970
    var finished: Double? = nil
    var workspace: String? = nil
    var customTitle: Bool? = nil
    var posX: Double? = nil
    var posY: Double? = nil
    var links: [String]? = nil
    var targetID: String? = nil
    var openWith: String? = nil
    var promoted: [String]? = nil
    var codexProject: String? = nil
}
struct Tree: Codable {
    var nodes = [Leaf(id: "root", kind: "root", title: "我的工作台")]
    var cursor = 0
    var history = ["root"]
    var terminal = "com.googlecode.iterm2"
    var current: String { history[cursor] }
    func node(_ id: String) -> Leaf? { nodes.first { $0.id == id } }
    func ancestors(_ id: String) -> [Leaf] {
        var items = [Leaf](), key = id
        while let item = node(key), !items.contains(where: {$0.id == key}) {
            items.append(item)
            key = item.parent
        }
        return items
    }
    mutating func edit(_ id: String, _ f: (inout Leaf) -> Void) {
        if let i = nodes.firstIndex(where: {$0.id == id}) { f(&nodes[i]) }
    }
    mutating func append(_ leaf: Leaf, focus: Bool) {
        guard node(leaf.parent) != nil, node(leaf.id) == nil else { return }
        nodes.append(leaf)
        edit(leaf.parent) { $0.collapsed = false }
        if focus { select(leaf.id) }
    }
    mutating func select(_ id: String, record: Bool = true) {
        guard let _ = node(id) else { return }
        for x in ancestors(id).dropFirst() { edit(x.id) {$0.collapsed = false} }
        if record && current != id {
            history = Array((history.prefix(cursor+1) + [id]).suffix(150))
            cursor = history.count - 1
        }
    }
    mutating func move(_ offset: Int) {
        var i = cursor + offset
        while history.indices.contains(i) {
            if !ancestors(history[i]).contains(where: {$0.archived}) {
                cursor = i
                select(current, record: false)
                break
            }
            i += offset
        }
    }
    mutating func reparent(_ id: String, _ parent: String) {
        guard id != "root", node(parent) != nil, !ancestors(parent).contains(where: {$0.id == id}) else { return }
        guard node(id)?.parent != parent, !ancestors(parent).contains(where:{$0.archived}) else {return}
        edit(id) { $0.parent = parent; $0.posX = nil; $0.posY = nil }
        edit(parent) { $0.collapsed = false }
        select(id)
    }
    mutating func archive(_ id: String) {
        guard id != "root", let n = node(id) else { return }
        if ancestors(current).contains(where: {$0.id == id}) { select(n.parent) }
        edit(id) { $0.archived.toggle() }
    }
    // Single-card removal leaves descendants and their live processes intact.
    mutating func removeCard(_ id:String) {
        guard let n = node(id), id != "root", !n.archived else {return}
        let children = nodes.filter{$0.parent == id}.map{$0.id}
        for child in children {edit(child){$0.parent = n.parent}}
        if current == id {select(n.parent)}
        edit(id){$0.archived = true; $0.promoted = children}
    }
    mutating func restore(_ id:String) {
        guard let n = node(id), n.archived else {return}
        for parent in ancestors(n.parent).reversed() where parent.archived {
            edit(parent.id){$0.archived = false; $0.promoted = nil}
        }
        edit(id){$0.archived = false; $0.promoted = nil}
        for child in n.promoted ?? [] where node(child)?.parent == n.parent {
            edit(child){$0.parent = id}
        }
        select(id)
    }
    mutating func toggleLink(_ a:String,_ b:String) -> Bool {
        guard a != b, node(a) != nil, node(b) != nil,
              !ancestors(a).contains(where:{$0.archived}), !ancestors(b).contains(where:{$0.archived}) else {return false}
        if node(a)?.links?.contains(b) == true || node(b)?.links?.contains(a) == true {
            edit(a){$0.links?.removeAll{$0 == b}}
            edit(b){$0.links?.removeAll{$0 == a}}
            return false
        }
        edit(a){$0.links = ($0.links ?? []) + [b]}
        return true
    }
    func journal(_ date: Date = Date()) -> String {
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        var result = "# Branch · " + formatter.string(from: date) + "\n"
        for n in nodes.dropFirst() {
            if ancestors(n.id).contains(where: {$0.archived}) { continue }
            let new = calendar.isDate(Date(timeIntervalSince1970:n.created), inSameDayAs:date)
            let done = n.finished.map{calendar.isDate(Date(timeIntervalSince1970:$0),inSameDayAs:date)} ?? false
            guard new || done else {continue}
            let context = ancestors(n.parent).reversed().dropFirst().map{$0.displayTitle}.joined(separator:" / ")
            result += "\n- " + (done ? "[x] " : "") + (context.isEmpty ? "" : context + " → ") + n.displayTitle
            if n.kind == "note" || n.kind == "idea" || n.kind == "task" {
                if !n.body.isEmpty && n.body != n.title { result += "\n  " + n.body.replacingOccurrences(of:"\n",with:"\n  ") }
            }
            if n.link.hasPrefix("https://") || n.link.hasPrefix("http://") {result += " (\(n.link))"}
        }
        return result + "\n\n## 下次从这里继续\n\n" + ancestors(current).reversed().map{$0.displayTitle}.joined(separator:" → ") + "\n"
    }
    func validateBoard() throws {
        let ids=Set(nodes.map{$0.id})
        guard nodes.first?.id=="root", nodes.first?.kind=="root", nodes.first?.parent=="",
              ids.count==nodes.count, !ids.contains(""), history.allSatisfy({ids.contains($0)}),
              nodes.allSatisfy({ancestors($0.id).last?.id=="root"}) else {
            throw CocoaError(.fileReadCorruptFile)
        }
    }
    func save(to url: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        try JSONEncoder().encode(self).write(to:url,options:.atomic)
    }
    static func load(_ url: URL) throws -> Tree {
        if !FileManager.default.fileExists(atPath:url.path) {return Tree()}
        let t = try JSONDecoder().decode(Tree.self,from:Data(contentsOf:url))
        guard t.history.indices.contains(t.cursor), t.node(t.current) != nil, t.node("root") != nil else {throw CocoaError(.fileReadCorruptFile)}
        return t
    }
}
