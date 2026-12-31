import AppKit

extension Branch {
    static let home = FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("Branch")
    static let boards = home.appendingPathComponent("Boards")
    static let original = home.appendingPathComponent("tree.json")
    static func initialFile() -> URL {
        if let name = UserDefaults.standard.string(forKey:"currentBoard"), name == (name as NSString).lastPathComponent,
           name.hasSuffix(".json") {
            let file = boards.appendingPathComponent(name)
            if FileManager.default.fileExists(atPath:file.path) {return file}
        }
        return original
    }
    var files:[URL] {
        let stored = (try? FileManager.default.contentsOfDirectory(at:Self.boards,includingPropertiesForKeys:nil,options:.skipsHiddenFiles)) ?? []
        return [Self.original] + stored.filter{$0.pathExtension=="json"}.sorted{$0.lastPathComponent < $1.lastPathComponent}
    }
    func boardName(_ url:URL)->String {
        url == Self.original ? "原画布" : url.deletingPathExtension().lastPathComponent
    }
    func switchBoard(_ name:String?) {
        guard starting.isEmpty, creationToken == nil else {message("会话正在启动，请稍后切换。");return}
        do {
            let destination:URL
            let replacement:Tree
            if let name {
                guard let url=files.first(where:{$0.lastPathComponent==name}) else {return}
                destination=url
                replacement=try Tree.load(url)
            } else {
                let picker=NSOpenPanel()
                picker.allowedContentTypes=[.json]
                picker.prompt="导入画布副本"
                picker.message="选择 Branch 保存的 JSON。当前画布和源文件都会保留。"
                guard picker.runModal() == .OK, let source=picker.url else {return}
                replacement=try Tree.load(source)
                try replacement.validateBoard()
                let base=String(source.deletingPathExtension().lastPathComponent.prefix(55))
                var candidate=Self.boards.appendingPathComponent(base+".json")
                var index=1
                while files.contains(where:{$0.lastPathComponent==candidate.lastPathComponent}) || FileManager.default.fileExists(atPath:candidate.path) {
                    index += 1
                    candidate=Self.boards.appendingPathComponent(base+" "+String(index)+".json")
                }
                try replacement.save(to:candidate)
                destination=candidate
            }
            try tree.save(to:file)
            beginNavigation()
            file=destination
            UserDefaults.standard.set(file==Self.original ? nil:file.lastPathComponent,forKey:"currentBoard")
            tree=replacement
            codexActivity=[:]
            icons=Applications.icons(terminal:tree.terminal)
            lastPane=""
            send(map,"switched")
            emit(false);send(map,"fit")
            poll()
        } catch {message("无法切换画布 · "+error.localizedDescription)}
    }
}
