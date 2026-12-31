import AppKit
import WebKit

extension Branch {
    func loadProjects(into view:WKWebView) {
        projectQueue.async {
            let result = Result { try CodexServer().projects() }
            DispatchQueue.main.async {
                switch result {
                case .success(let projects):
                    self.codexProjects = projects
                    let rows:[[String:Any]] = projects.map { p in
                        ["id":p.id,"name":p.name,"root":p.root,"available":p.available]
                    }
                    self.send(view,"projects",["rows":rows])
                case .failure(let error):
                    self.send(view,"projects",["rows":[],"error":error.localizedDescription])
                }
            }
        }
    }

    func newProjectSession(_ d:[String:Any],from view:WKWebView) {
        guard let token=d["token"] as? String else {return}
        func report(_ error:String) {
            send(view,"creationFailed",["token":token,"text":error])
            if view === input && !panel.isVisible {message(error)}
        }
        guard creationToken == nil else {report("上一个会话还在创建中。");return}
        guard let name=(d["name"] as? String)?.trimmingCharacters(in:.whitespacesAndNewlines), !name.isEmpty else {
            report("请填写会话名称。");return
        }
        guard let project=codexProjects.first(where:{$0.id == d["project"] as? String && $0.root == d["root"] as? String}), project.available else {
            report("请先选择一个可用的 Codex 项目目录。");return
        }
        guard let parent=d["parent"] as? String, tree.node(parent) != nil, !tree.ancestors(parent).contains(where:{$0.archived}),
              let route=d["route"] as? String, ["gui","herdr"].contains(route) else {
            report("请重新选择上级卡片和打开方式。");return
        }
        let background=(d["background"] as? Bool)==true
        if !background {beginNavigation()}
        let ticket=navigation
        creationToken=token
        let note=d["body"] as? String ?? ""
        projectQueue.async {
            let result=Result {try CodexServer().create(in:project,name:name)}
            DispatchQueue.main.async {
                self.creationToken=nil
                switch result {
                case .success(let id):
                    let base=self.tree.ancestors(parent).contains(where:{$0.archived}) ? "root" : parent
                    let card=Leaf(parent:base,kind:"codex",title:name,body:note,path:project.root,
                                  session:id,customTitle:true,openWith:route,codexProject:project.name)
                    let focus = !background && ticket==self.navigation
                    self.tree.append(card,focus:focus)
                    self.emit()
                    self.send(view,"created",["token":token,"id":card.id])
                    if focus {self.openCodex(card,using:route)}
                    else {self.send(self.map,"arrived",["text":"已创建 · "+name])}
                case .failure(let error):
                    report(error.localizedDescription)
                }
            }
        }
    }
}
