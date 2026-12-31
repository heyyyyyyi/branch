import Foundation

extension Leaf {
    // A name can be reassigned when a terminal is restarted.
    func matches(_ agent:LiveAgent) -> Bool {
        guard kind == "session", session.isEmpty || session == agent.session else {return false}
        return self.agent.isEmpty ? pane == agent.pane : self.agent == agent.name
    }
}

extension Tree {
    /// Link live sessions without moving their terminals or reading the screen.
    mutating func bindWorkspaces(_ live:[LiveAgent], labels:[String:String]) -> Int {
        var added = 0
        for agent in live {
            if nodes.contains(where:{ n in
                guard n.kind == "session" else {return false}
                if !agent.session.isEmpty && !n.session.isEmpty {return n.session == agent.session}
                return n.pane == agent.pane || (!agent.name.isEmpty && n.agent == agent.name)
            }) { continue }
            let group: Leaf
            if let found = nodes.first(where:{$0.kind == "task" && $0.workspace == agent.workspace && !ancestors($0.id).contains(where:{$0.archived})}) {
                group = found
            } else {
                let folder = (agent.cwd as NSString).lastPathComponent
                let name = labels[agent.workspace] ?? (folder.isEmpty ? "工作区" : folder)
                group = Leaf(parent:"root",title:name+" · "+agent.workspace,path:agent.cwd,workspace:agent.workspace)
                append(group,focus:false)
            }
            let paneLabel = agent.pane.split(separator:":").last.map(String.init) ?? agent.pane
            let leaf = Leaf(parent:group.id,kind:"session",title:paneLabel+" · "+agent.title,
                            path:agent.cwd,pane:agent.pane,agent:agent.name,session:agent.session,
                            status:agent.status,workspace:agent.workspace)
            append(leaf,focus:agent.focused)
            added += 1
        }
        return added
    }
}
