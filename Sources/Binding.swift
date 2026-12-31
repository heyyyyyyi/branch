import Foundation

extension Leaf {
    func matches(_ candidate:LiveAgent) -> Bool {
        guard kind == "session" else {return false}
        if !session.isEmpty && !candidate.session.isEmpty {return session == candidate.session}
        return agent.isEmpty ? pane == candidate.pane : agent == candidate.name
    }
}

extension Tree {
    /// Reconcile a snapshot with the latest local edits on the main thread.
    /// Archived sessions are retained as identities so polling cannot undo a deletion.
    @discardableResult
    mutating func syncSessions(_ live:[LiveAgent], labels:[String:String],
                               starting:Set<String> = []) -> [String] {
        var seen = Set<String>(), added = [String]()
        for a in live {
            let prior = nodes.first { !$0.session.isEmpty && $0.kind == "session" && $0.session == a.session }
                ?? nodes.first { $0.matches(a) && !$0.archived }
                ?? nodes.first { $0.matches(a) }
            if let prior {
                guard seen.insert(prior.id).inserted, !starting.contains(prior.id) else {continue}
                edit(prior.id) { n in
                    n.pane = a.pane; n.agent = a.name; n.status = a.status; n.workspace = a.workspace
                    if !a.session.isEmpty {n.session = a.session}
                    if n.path.isEmpty {n.path = a.cwd}
                    if n.customTitle != true && n.body.isEmpty && !a.title.isEmpty {
                        var updated = n
                        updated.title = a.title
                        if !updated.displayTitle.hasSuffix(" · 未命名会话") { n.title = a.title }
                    }
                }
                continue
            }
            // A dedicated Codex card already represents this exact resumed tab.
            if let owned = nodes.first(where:{$0.kind == "codex" && !$0.agent.isEmpty &&
                $0.agent == a.name && (a.session.isEmpty || $0.session == a.session)}) {
                if !starting.contains(owned.id) {edit(owned.id){$0.pane=a.pane;$0.status=a.status}}
                continue
            }
            // A Branch launch can briefly appear as an unnamed agent before it
            // receives its final name and pane. Recheck on the next snapshot.
            if !starting.isEmpty && a.name.isEmpty {continue}
            let group:Leaf
            if let existing = nodes.first(where:{
                $0.kind == "task" && $0.workspace == a.workspace && !ancestors($0.id).contains(where:{$0.archived})
            }) { group = existing }
            else {
                let folder = (a.cwd as NSString).lastPathComponent
                let label = labels[a.workspace] ?? (folder.isEmpty ? "工作区" : folder)
                group = Leaf(parent:"root",title:label+" · "+a.workspace,path:a.cwd,workspace:a.workspace)
                append(group,focus:false)
            }
            let card = Leaf(parent:group.id,kind:"session",title:a.title,path:a.cwd,pane:a.pane,
                            agent:a.name,session:a.session,status:a.status,workspace:a.workspace)
            append(card,focus:false)
            seen.insert(card.id)
            added.append(card.id)
        }
        for i in nodes.indices where nodes[i].kind == "session" && nodes[i].status != "error" {
            let id = nodes[i].id
            if !seen.contains(id) && !starting.contains(id) { nodes[i].status = "offline" }
        }
        return added
    }
}
