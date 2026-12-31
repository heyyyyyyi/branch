import AppKit

extension Branch {
    func beginNavigation() {
        navigation += 1
        if pending != nil {
            pending = nil
            send(map,"progress",["id":""])
        }
    }
    func openApp(_ kind:String, leaf:Leaf? = nil, from id:String? = nil, verified:Bool = false) {
        let key = id ?? leaf?.id ?? tree.current
        if kind == "terminal", leaf == nil {
            let task = tree.ancestors(key).first(where:{$0.kind == "session"}) ?? tree.preferredSession(under:key)
            if let task {activate(task.id);return}
        }
        let ticket = navigation
        let report:(String?) -> Void = { [weak self] error in
            guard let self, ticket == self.navigation else {return}
            if let error {self.message(error)}
            else if verified, let leaf {
                self.send(self.map,"arrived",["text":"已切到终端 · "+leaf.displayTitle])
            }
        }
        switch kind {
        case "terminal":
            guard leaf == nil || !NSRunningApplication.runningApplications(withBundleIdentifier:tree.terminal).isEmpty else {
                message("当前终端没有运行。请在设置里选定运行 herdr 的应用。")
                return
            }
            Applications.launch(tree.terminal,done:report)
        case "vscode":
            let folder = leaf?.path ?? tree.projectPath(key)
            if let folder, !folder.isEmpty {
                guard Leaf.safeProject(folder),FileManager.default.fileExists(atPath:folder) else {
                    message("目录已失效，请在节点详情中重新选择。");return
                }
                Applications.launch("com.microsoft.VSCode",target:URL(fileURLWithPath:folder),done:report)
            } else {Applications.launch("com.microsoft.VSCode",done:report)}
        case "notion":
            if let url = Leaf.notionURL(leaf?.link ?? "") {
                var c = URLComponents(url:url,resolvingAgainstBaseURL:false)
                c?.scheme = "notion"
                Applications.launch("notion.id",target:c?.url,fallback:url,done:report)
            } else {Applications.launch("notion.id",done:report)}
        case "chrome":
            if let leaf, !leaf.link.isEmpty {Browser.open(leaf,background:false,done:report)}
            else { Applications.launch("com.google.Chrome",done:report) }
        default: break
        }
    }

    func activate(_ id:String, restore:Bool = false) {
        guard let n = tree.node(id) else {return}
        beginNavigation()
        let ticket = navigation
        if n.kind == "task", n.workspace != nil, !restore, let session = tree.preferredSession(under:id) {
            activate(session.id)
            return
        }
        if n.kind == "codex" {openCodex(n,using:n.openWith ?? "gui");return}
        if n.kind == "session" || n.kind == "shortcut" {
            guard let session = n.kind == "session" ? n : tree.node(n.targetID ?? ""),
                  session.kind == "session" else {
                showBoard();send(map,"detail",["id":id]);message("请选择要返回的会话。");return
            }
            let target = session.agent.isEmpty ? session.pane : session.agent
            guard !target.isEmpty, session.status != "offline" else {
                showBoard()
                send(map,"detail",["id":id])
                message("会话不在线，请恢复会话或重新关联。")
                return
            }
            pending = id
            send(map,"progress",["id":id])
            focusQueue.async {
                let result = Result {try Herdr().focusVerified(target,expectedSession:session.session)}
                DispatchQueue.main.async {
                    guard self.navigation == ticket else {return}
                    self.pending = nil
                    self.send(self.map,"progress",["id":""])
                    switch result {
                    case .success(let pane):
                        self.lastPane = pane
                        self.tree.select(id)
                        self.emit()
                        self.openApp("terminal",leaf:n,verified:true)
                    case .failure(let error):
                        self.showBoard()
                        self.message("无法打开会话 · "+error.localizedDescription)
                        self.poll()
                    }
                }
            }
            return
        }
        tree.select(id)
        emit()
        if !n.destination.isEmpty {openApp(n.destination,leaf:n)}
        else if n.kind == "root" {showBoard();send(map,"fit")}
        else if restore {showBoard()}
        else {
            showBoard()
            send(map,"detail",["id":id])
        }
    }
}
