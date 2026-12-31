import Foundation

extension Leaf {
    var displayTitle: String {
        let folder = (path as NSString).lastPathComponent
        var cleaned = title
        if kind == "task", customTitle != true, let ws = workspace, cleaned.hasSuffix(" · " + ws) {
            cleaned.removeLast(ws.count+3)
            if !cleaned.contains(where: { $0.isLetter || $0.isNumber }), !folder.isEmpty {cleaned = folder}
        }
        if kind == "session" && body.isEmpty && customTitle != true {
            cleaned = cleaned.replacingOccurrences(of:#"^p[0-9A-Za-z]+\s*·\s*"#,with:"",options:.regularExpression)
            if !folder.isEmpty && cleaned.hasSuffix(" | " + folder) { cleaned.removeLast(3 + folder.count) }
            if ["handle codex request","codex","agent",""].contains(cleaned.lowercased()) || cleaned == agent {
                return (folder.isEmpty ? "Codex" : folder) + " · 未命名会话"
            }
        }
        return cleaned.isEmpty ? title : cleaned
    }
    var destination: String {
        switch kind {
        case "codex": return openWith == "herdr" ? "terminal" : "codex"
        case "session","terminal","shortcut": return "terminal"
        case "vscode","notion": return kind
        case "file": return "chrome"
        case "search","chrome": return Self.notionURL(link) != nil ? "notion":"chrome"
        default: return ""
        }
    }
    static func webURL(_ text:String) -> URL? {
        guard let url = URL(string:text), ["http","https"].contains(url.scheme?.lowercased() ?? ""),
              let host = url.host, !host.isEmpty, url.user == nil, url.password == nil else {return nil}
        return url
    }
    static func notionURL(_ text:String) -> URL? {
        guard var c = URLComponents(string:text),
              ["https","notion"].contains(c.scheme?.lowercased() ?? ""),
              let host = c.host?.lowercased(), c.user == nil, c.password == nil,
              ["notion.so","notion.site","notion.com"].contains(where:{host == $0 || host.hasSuffix("."+$0)}) else {return nil}
        c.scheme = "https"
        return c.url
    }
    static func safeProject(_ path:String) -> Bool {
        let normalized = URL(fileURLWithPath:path).standardizedFileURL.path
        return path.hasPrefix("/") && normalized != "/" && normalized != FileManager.default.homeDirectoryForCurrentUser.path
    }
}
extension Tree {
    func preferredSession(under id:String) -> Leaf? {
        let available = nodes.filter { n in
            guard n.kind == "session", !["offline","error","starting"].contains(n.status) else {return false}
            let parents = ancestors(n.id)
            return parents.contains{$0.id == id} && !parents.contains{$0.archived}
        }
        for key in history.prefix(cursor+1).reversed() {
            if let match = available.first(where:{$0.id == key}) {return match}
        }
        return available.first
    }
    func projectPath(_ id:String) -> String? {
        ancestors(id).first(where:{Leaf.safeProject($0.path)})?.path
    }
}
