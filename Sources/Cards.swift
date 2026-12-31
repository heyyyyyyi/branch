import AppKit

extension Branch {
    func pickTarget(_ mode:String) {
        if mode == "tab" {
            do {
                let (name,url,tab) = try Browser.capture()
                send(map,"picked",["value":url,"name":name,"tab":tab])
            } catch {send(map,"invalid",["text":error.localizedDescription])}
            return
        }
        let dialog = NSOpenPanel()
        dialog.canChooseDirectories = mode == "vscode"
        dialog.canChooseFiles = true
        dialog.allowsMultipleSelection = false
        dialog.prompt = "关联到卡片"
        if mode == "file" {dialog.allowedContentTypes = [.html,.pdf,.plainText,.image]}
        if dialog.runModal() == .OK, let url = dialog.url {
            send(map,"picked",["value":url.path,"name":url.lastPathComponent])
        }
    }

    func saveCard(_ d:[String:Any]) {
        func value(_ key:String)->String {(d[key] as? String ?? "").trimmingCharacters(in:.whitespacesAndNewlines)}
        func reject(_ reason:String) {send(map,"invalid",["text":reason])}
        let parent = value("parent"), id = value("editing"), kind = value("kind")
        guard tree.node(parent) != nil, !tree.ancestors(parent).contains(where:{$0.archived || $0.id == id}) else {
            reject("请选择有效的上级卡片。");return
        }
        var n = Leaf(parent:parent,kind:kind)
        if !id.isEmpty {
            guard let existing = tree.node(id), existing.kind == kind, !existing.archived else {reject("卡片已发生变化，请重新打开。");return}
            n = existing
        }
        let target = value("value")
        var fallback = ""
        switch kind {
        case "notion":
            guard let url = Leaf.notionURL(target), !url.lastPathComponent.isEmpty, url.path != "/" else {
                reject("请粘贴具体的 Notion 页面链接。");return
            }
            n.link = url.absoluteString
            let slug = url.lastPathComponent.removingPercentEncoding ?? url.lastPathComponent
            fallback = slug.replacingOccurrences(of:#"[-]?[a-fA-F0-9]{32}$"#,with:"",options:.regularExpression).replacingOccurrences(of:"-",with:" ")
            if fallback.isEmpty {fallback = "Notion 页面"}
        case "chrome","search":
            guard let url = Leaf.webURL(target) else {reject("请填写完整的 http 或 https 网址。");return}
            n.tab = Int(value("tab")) == nil ? "" : value("tab")
            n.link = url.absoluteString
            fallback = url.host ?? "Chrome"
        case "vscode","file":
            let path = (target as NSString).expandingTildeInPath
            var directory:ObjCBool = false
            guard Leaf.safeProject(path), FileManager.default.fileExists(atPath:path,isDirectory:&directory),
                  kind == "vscode" || !directory.boolValue else {
                reject("请选择存在的文件或项目目录。");return
            }
            if kind == "vscode" {n.path = path}
            else {n.link = URL(fileURLWithPath:path).absoluteString}
            fallback = (path as NSString).lastPathComponent
        case "codex":
            guard !starting.contains(id) else {reject("正在恢复此会话，请稍候。");return}
            guard let session=CodexEntry.uuid(target), ["gui","herdr"].contains(value("route")) else {
                reject("选择一个 Codex 会话，或粘贴会话链接或 ID。");return
            }
            let entry=codexEntries.first(where:{$0.id==session})
            if n.session != session {n.codexProject=nil;n.agent="";n.pane="";n.status="";n.path=entry?.cwd ?? ""}
            n.session=session
            n.openWith=value("route")
            fallback=entry?.name ?? "Codex · "+String(session.suffix(8))
        case "shortcut":
            guard let session = tree.node(target), session.kind == "session" else {reject("请先在 herdr 开会话，再选择要跳转的卡片。");return}
            n.targetID = target
            fallback = session.displayTitle
        case "task","idea","note":break
        default:reject("请选择卡片类型。");return
        }
        n.title = value("name").isEmpty ? fallback : value("name")
        guard !n.title.isEmpty else {reject("请填写卡片名称。");return}
        n.body = d["body"] as? String ?? ""
        n.customTitle = true
        beginNavigation()
        if id.isEmpty {tree.append(n,focus:true)}
        else {
            tree.edit(id){$0 = n}
            if n.parent != parent {tree.reparent(id,parent)}
            tree.select(id)
        }
        emit()
        send(map,"saved",["id":n.id])
    }

    func changeCanvas(_ d:[String:Any],action:String,id:String,text:String) {
        guard let n = tree.node(id) else {return}
        beginNavigation()
        switch action {
        case "remove":
            guard id != "root", !n.archived else {return}
            tree.removeCard(id)
            emit()
            send(map,"removed",["id":id,"name":n.displayTitle])
            return
        case "restore":tree.restore(id)
        case "link":
            guard id != text, tree.node(text) != nil else {return}
            let added = tree.toggleLink(id,text)
            send(map,"arrived",["text":added ? "已关联两张卡片" : "已解除关联"])
        case "position":
            guard id != "root", !n.archived,
                  let coordinates = d["points"] as? [String:[Double]] else {return}
            for (key,p) in coordinates where p.count == 2 && p.allSatisfy({$0.isFinite && abs($0)<1_000_000}) {
                guard tree.ancestors(key).contains(where:{$0.id == id}) else {continue}
                tree.edit(key){$0.posX = p[0];$0.posY = p[1]}
            }
        case "arrange":
            for i in tree.nodes.indices {tree.nodes[i].posX = nil;tree.nodes[i].posY = nil}
        case "move":
            guard id != "root", text != n.parent, tree.node(text) != nil, !tree.ancestors(text).contains(where:{$0.id == id}) else {return}
            for item in tree.nodes where tree.ancestors(item.id).contains(where:{$0.id == id}) {
                tree.edit(item.id){$0.posX = nil;$0.posY = nil}
            }
            tree.reparent(id,text)
        default:return
        }
        emit()
        if action == "arrange" {send(map,"fit")}
    }
}
