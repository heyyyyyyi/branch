import AppKit

extension Branch {
    func loadCodexEntries(){
        DispatchQueue.global(qos:.userInitiated).async {
            let home=ProcessInfo.processInfo.environment["CODEX_HOME"].map{URL(fileURLWithPath:$0)}
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")
            let entries=CodexEntry.recent(home:home)
            DispatchQueue.main.async {
                self.codexEntries=entries
                self.send(self.map,"threads",["entries":entries.map{["id":$0.id,"name":$0.name,"folder":($0.cwd as NSString).lastPathComponent]}])
            }
        }
    }
    func openCodex(_ n:Leaf, using route:String) {
        guard let url=CodexEntry.deepLink(n.session) else {message("请在卡片里选择一个 Codex 会话。");return}
        if route == "gui" {
            tree.select(n.id);emit()
            Applications.launch("com.openai.codex",target:url){[weak self] error in
                if let error {self?.message(error)}
            }
            return
        }
        guard !starting.contains(n.id) else {message("正在恢复此会话，请稍候。");return}
        let ticket=navigation, originalFile=file
        let name=n.agent.isEmpty ? "br-"+String(UUID().uuidString.prefix(12)).lowercased() : n.agent
        let dir=n.path
        starting.insert(n.id)
        tree.edit(n.id){$0.agent=name;$0.status="starting"}
        tree.select(n.id);emit()
        send(map,"progress",["id":n.id])
        focusQueue.async {
            let result=Result { () -> String in
                let h=Herdr()
                let list=try h.agents()
                if let found=list.first(where:{$0.session==n.session || ($0.name==name && $0.session.isEmpty)}) {
                    return try h.focusVerified(found.pane,expectedSession:found.session)
                }
                // Always resume an explicit ID. No prompt, shell text or '--last'.
                let pane=try h.resume(name:name,cwd:dir,session:n.session,label:n.title)
                return try h.focusVerified(pane,expectedSession:n.session,expectedName:name)
            }
            DispatchQueue.main.async {
                self.starting.remove(n.id)
                guard self.file==originalFile, self.tree.node(n.id)?.session==n.session else {return}
                self.send(self.map,"progress",["id":""])
                switch result {
                case .success(let pane):
                    self.tree.edit(n.id){$0.pane=pane;$0.status="idle"}
                    self.emit()
                    if ticket==self.navigation {
                        self.lastPane=pane
                        self.openApp("terminal",leaf:n,verified:true)
                    }
                case .failure(let error):
                    self.tree.edit(n.id){$0.status="error"}
                    self.emit()
                    if ticket==self.navigation {self.message("herdr 未能恢复 · "+error.localizedDescription)}
                }
                self.poll()
            }
        }
    }
}
