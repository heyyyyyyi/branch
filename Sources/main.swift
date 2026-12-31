import AppKit
import WebKit

// Else the first click on the second display may only activate the window.
final class BoardView: WKWebView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {true}
}
final class Palette: NSPanel {
    override var canBecomeKey: Bool {true}
}
final class Branch: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate, NSWindowDelegate {
    var file = Branch.initialFile()
    var tree = Tree()
    var board:NSWindow!
    var panel:Palette!
    var map:WKWebView!
    var input:WKWebView!
    var tray:NSStatusItem!
    let keys = Hotkeys()
    var connection = "未连接"
    var busy = false
    var checkingActivity = false
    var codexActivity = [String:String]()
    var lastPane = ""
    let focusQueue = DispatchQueue(label:"branch.focus",qos:.userInitiated)
    var pending: String?
    var navigation = 0
    var icons = [String:String]()
    var live = [LiveAgent]()
    var codexEntries = [CodexEntry]()
    var codexProjects = [CodexProject]()
    let projectQueue = DispatchQueue(label:"branch.projects",qos:.userInitiated)
    var creationToken:String?
    var labels = [String:String]()
    var starting = Set<String>()
    var unavailable = [String]()
    var path:String { tree.ancestors(tree.current).first(where:{!$0.path.isEmpty})?.path ?? "" }
    var screens:[NSScreen] { NSScreen.screens.sorted{$0.frame.midY < $1.frame.midY} }
    func applicationDidFinishLaunching(_ notification: Notification) {
        do { tree = try Tree.load(file) }
        catch { NSAlert(error:error).runModal(); NSApp.terminate(nil); return }
        guard let screen = screens.first else {fputs("No graphical display\n",stderr); NSApp.terminate(nil); return}
        icons = Applications.icons(terminal:tree.terminal)
        let f = screen.visibleFrame.insetBy(dx:14,dy:14)
        board = NSWindow(contentRect:f,styleMask:[.titled,.resizable,.closable,.miniaturizable,.fullSizeContentView],backing:.buffered,defer:false)
        board.title = "Branch"
        board.acceptsMouseMovedEvents = true
        board.titleVisibility = .hidden
        board.titlebarAppearsTransparent = true
        board.minSize = NSSize(width:780,height:480)
        board.isMovableByWindowBackground = false
        board.isReleasedWhenClosed = false
        map = web("index")
        board.contentView = map
        board.setFrame(f,display:false)
        panel = Palette(contentRect:NSRect(x:0,y:0,width:650,height:64),styleMask:[.nonactivatingPanel,.borderless],backing:.buffered,defer:false)
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary]
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.delegate = self
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        input = web("capture")
        input.wantsLayer = true
        input.layer?.cornerRadius = 15
        input.layer?.borderWidth = 0.65
        input.layer?.borderColor = CGColor(gray:0,alpha:0.16)
        input.layer?.masksToBounds = true
        panel.contentView = input
        let bar = NSMenu()
        let app = NSMenu()
        app.addItem(withTitle:"快捷输入",action:#selector(showCapture),keyEquivalent:"k")
        app.addItem(withTitle:"显示脑图",action:#selector(showBoard),keyEquivalent:"1")
        app.addItem(withTitle:"关闭窗口",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        app.addItem(withTitle:"退出 Branch",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        bar.addItem(withTitle:"Branch",action:nil,keyEquivalent:"").submenu = app
        let edit = NSMenu(title:"编辑")
        for (name,selector,key) in [("撤销","undo:","z"),("剪切","cut:","x"),("拷贝","copy:","c"),("粘贴","paste:","v"),("全选","selectAll:","a")] {
            edit.addItem(withTitle:name,action:Selector(selector),keyEquivalent:key)
        }
        bar.addItem(withTitle:"编辑",action:nil,keyEquivalent:"").submenu = edit
        NSApp.mainMenu = bar
        tray = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        tray.button?.image = NSImage(systemSymbolName:"point.3.connected.trianglepath.dotted",accessibilityDescription:"Branch") ?? NSImage(systemSymbolName:"leaf",accessibilityDescription:"Branch")
        tray.menu = app.copy() as? NSMenu
        keys.onPress = { [weak self] index in
            guard let self else {return}
            if index == 0 {
                if panel.isVisible {hide()} else {showCapture()}
            } else {navigate(index == 3 ? "up" : index == 1 ? "back" : "next")}
        }
        unavailable = keys.install()
        board.orderFrontRegardless()
        Timer.scheduledTimer(withTimeInterval:3,repeats:true) { [weak self] _ in self?.poll() }
        poll()
    }
    func web(_ page:String) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.userContentController.add(self,name:"branch")
        cfg.websiteDataStore = .nonPersistent()
        let view = BoardView(frame:.zero,configuration:cfg)
        view.navigationDelegate = self
        let url = Bundle.main.url(forResource:page,withExtension:"html")!
        view.loadFileURL(url,allowingReadAccessTo:url.deletingLastPathComponent())
        return view
    }
    func webView(_ webView:WKWebView,decidePolicyFor action:WKNavigationAction,decisionHandler:@escaping (WKNavigationActionPolicy)->Void) {
        decisionHandler(action.request.url?.isFileURL == true && action.navigationType == .other ? .allow : .cancel)
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows:Bool)->Bool {showBoard();return true}
    @objc func showBoard() { board.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true) }
    @objc func showCapture() {
        guard let frame = screens.last?.visibleFrame else {return}
        // Anchor the input row, letting only the help/results area grow downwards.
        let width = min(650,frame.width-36)
        let top = frame.maxY - min(0.32*frame.height, max(16,frame.height-500))
        let rows = max(1,min(10,Int((top-frame.minY-132)/36)))
        panel.setFrame(NSRect(x:round(frame.midX-width/2),y:round(top)-64,width:width,height:64),display:true)
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(input)
        send(input,"open",["id":tree.current,"maxRows":rows])
    }
    func hide() {panel.orderOut(nil)}
    func windowDidResignKey(_ note:Notification) {if (note.object as? NSWindow) === panel {hide()}}
    func send(_ view:WKWebView,_ event:String,_ args:[String:Any] = [:]) {
        view.callAsyncJavaScript("window.receive(eventName, payload)",arguments:["eventName":event,"payload":args],in:nil,in:.page,completionHandler:nil)
    }
    func emit(_ save:Bool = true) {
        if save {do {try tree.save(to:file)} catch {message("未能保存 · "+error.localizedDescription)}}
        guard let data = try? JSONEncoder().encode(tree), var json = try? JSONSerialization.jsonObject(with:data) as? [String:Any],
              var rows = json["nodes"] as? [[String:Any]] else {return}
        for (i,n) in tree.nodes.enumerated() {
            rows[i]["title"] = n.displayTitle
            rows[i]["destination"] = n.destination
            rows[i]["project"] = Leaf.safeProject(n.path)
        }
        json["nodes"] = rows
        let payload:[String:Any] = ["tree":json,"boards":files.map{["key":$0.lastPathComponent,"name":boardName($0)]},"board":file.lastPathComponent,"connected":connection,"path":path,"conflicts":unavailable,"agents":live.map{["pane":$0.pane,"name":$0.title,"status":$0.status,"group":labels[$0.workspace] ?? $0.workspace]}]
        let activity = tree.activity(live: live, codex: codexActivity, starting: starting,
                                     connected: connection == "已连接")
        send(map,"state",payload.merging(["icons":icons, "activity":activity]) {x,_ in x})
        send(input,"state",payload)
    }
    func message(_ s:String) {send(map,"toast",["text":s]);tray.button?.toolTip = s}
    func choose(_ directory:Bool) -> String? {
        hide()
        showBoard()
        let dialog = NSOpenPanel()
        dialog.canChooseDirectories = directory
        dialog.canChooseFiles = !directory
        if !directory {dialog.allowedContentTypes = [.html,.pdf,.plainText,.image]}
        return dialog.runModal() == .OK ? dialog.url?.path : nil
    }
    func navigate(_ direction:String) {
        let prior = tree.current
        if direction == "up" {tree.select(tree.node(prior)?.parent ?? "")}
        else {tree.move(direction == "back" ? -1 : 1)}
        if prior != tree.current { activate(tree.current,restore:true) }
    }
    func launch(_ leaf:Leaf,_ focus:Bool,resume:Bool = false) {
        let id = leaf.id
        starting.insert(id)
        tree.edit(id){$0.status="starting"}
        emit()
        DispatchQueue.global().async {
            var pane = ""
            var problem = ""
            do {
                let h = Herdr()
                if resume {pane = try h.resume(name:leaf.agent,cwd:leaf.path,session:leaf.session)}
                else {pane = try h.start(name:leaf.agent,cwd:leaf.path,prompt:leaf.body,focus:focus,workspace:leaf.workspace ?? "")}
            } catch {
                pane = (error as? HerdrError)?.pane ?? ""
                problem = error.localizedDescription
            }
            DispatchQueue.main.async { [pane,problem] in
                self.starting.remove(id)
                self.tree.edit(id) { $0.pane = pane; $0.status = problem.isEmpty ? "idle":"error" }
                self.emit()
                if !problem.isEmpty {self.message(problem)}
                if focus && self.tree.current == id && !pane.isEmpty { self.lastPane = pane; self.openApp("terminal",leaf:leaf) }
            }
        }
    }
    func poll() {
        pollCodex()
        guard !busy else {return}
        busy = true
        let ticket = navigation, snapshotFile = file
        DispatchQueue.global().async {
            do {
                let h = Herdr()
                let agents = try h.agents()
                let pane = agents.first(where:{$0.focused})?.pane ?? (try? h.current()) ?? ""
                let workspaceLabels = (try? h.workspaceLabels()) ?? [:]
                DispatchQueue.main.async {
                    defer {self.busy = false}
                    guard self.file == snapshotFile else {return}
                    let old = self.tree.nodes
                    let previous = self.tree.current
                    let changed = self.live != agents || self.labels != workspaceLabels || self.connection != "已连接"
                    self.live = agents
                    self.labels = workspaceLabels
                    self.connection = "已连接"
                    let added = self.tree.syncSessions(agents,labels:workspaceLabels,starting:self.starting)
                    if self.pending == nil && ticket == self.navigation && !pane.isEmpty && (pane != self.lastPane || added.contains(where:{self.tree.node($0)?.pane == pane})) && !self.panel.isVisible {
                        self.lastPane = pane
                        if let n = self.tree.nodes.first(where:{$0.pane == pane && $0.status != "offline" && $0.status != "error" && $0.kind == "session" && !self.tree.ancestors($0.id).contains(where:{$0.archived})}) { self.tree.select(n.id) }
                    }
                    let dirty = old != self.tree.nodes || previous != self.tree.current
                    if dirty || changed {self.emit(dirty)}
                    if !added.isEmpty {self.send(self.map,"joined",["ids":added])}
                }
            } catch {
                DispatchQueue.main.async {
                    self.busy = false
                    guard self.file == snapshotFile else {return}
                    if self.connection != "未连接" {
                        self.live = []; self.connection = "未连接"
                        self.emit(false); self.message("herdr 已断开，正在自动重连")
                    }
                }
            }
        }
    }
    func userContentController(_ userContentController:WKUserContentController,didReceive message:WKScriptMessage) {
        guard message.frameInfo.isMainFrame,let d = message.body as? [String:Any],let action = d["action"] as? String else {return}
        let id = d["id"] as? String ?? tree.current
        let text = (d["text"] as? String ?? "").trimmingCharacters(in:.whitespacesAndNewlines)
        switch action {
        case "ready":emit(false)
        case "resize":
            guard message.webView === input, panel.isVisible, let height = d["height"] as? Int else {return}
            var rect = panel.frame
            let newHeight = CGFloat(max(64,min(472,height)))
            rect.origin.y = rect.maxY - newHeight
            rect.size.height = newHeight
            panel.setFrame(rect,display:true)
            panel.invalidateShadow()
        case "sample":
            let task = Leaf(parent:"root",title:"示例 · 探索一篇论文")
            tree.append(task,focus:true)
            let question = Leaf(parent:task.id,title:"提出研究问题")
            tree.append(question,focus:false)
            tree.append(Leaf(parent:question.id,kind:"idea",title:"换一个基线试试",body:"如何区分模型能力和上下文的影响？"),focus:false)
            tree.append(Leaf(parent:question.id,kind:"note",title:"记录评价标准",body:"先确定怎样判断结果，再开始实验。"),focus:false)
            tree.append(Leaf(parent:task.id,title:"设计一组对照实验"),focus:false)
            tree.append(Leaf(parent:task.id,title:"写下结果和局限"),focus:false)
            emit(); send(map,"fit")
        case "capture":showCapture()
        case "hide":hide()
        case "connect":poll()
        case "projects":if let view=message.webView {loadProjects(into:view)}
        case "newProjectSession":if let view=message.webView {newProjectSession(d,from:view)}
        case "threads":loadCodexEntries()
        case "openWith":
            guard let n=tree.node(id), n.kind=="codex", ["herdr","gui"].contains(text) else {return}
            beginNavigation();openCodex(n,using:text)
        case "switchBoard":switchBoard(text)
        case "importBoard":switchBoard(nil)
        case "pick":pickTarget(text)
        case "card":saveCard(d)
        case "position","link","remove","restore","arrange","move":changeCanvas(d,action:action,id:id,text:text)
        case "open":hide();activate(id)
        case "select":beginNavigation();tree.select(id);emit()
        case "app":hide();beginNavigation();openApp(text,from:id)
        case "pin":
            guard let parent = tree.node(id) else {return}
            if text == "vscode" {
                guard let path = tree.projectPath(id) ?? choose(true),Leaf.safeProject(path) else {return}
                if let existing = tree.nodes.first(where:{$0.parent == id && $0.kind == text && $0.path == path && !$0.archived}) {
                    activate(existing.id); return
                }
                let leaf = Leaf(parent:parent.id,kind:text,title:(path as NSString).lastPathComponent,path:path)
                tree.append(leaf,focus:false);emit()
            }
        case "back","next","up":navigate(action)
        case "collapse":tree.edit(id){$0.collapsed.toggle()};emit()
        case "archive":tree.archive(id);emit()
        case "edit":
            if !text.isEmpty {tree.edit(id){$0.title = text; $0.customTitle = true; $0.body = d["body"] as? String ?? $0.body};emit()}
        case "done":tree.edit(id){$0.finished = $0.finished == nil ? Date().timeIntervalSince1970 : nil};emit()
        case "directory":if let p = choose(true) {tree.edit(id){$0.path = p};emit()}
        case "terminal":tree.terminal = text;icons = Applications.icons(terminal:text);emit()
        case "journal":send(map,"journal",["text":tree.journal()])
        case "copy":NSPasteboard.general.clearContents();NSPasteboard.general.setString(text,forType:.string); self.message("已复制")
        case "export":
            let picker = NSSavePanel()
            picker.nameFieldStringValue = "Branch-\(Date.now.formatted(.iso8601.year().month().day())).md"
            if picker.runModal() == .OK, let url = picker.url {
                do {try text.write(to:url,atomically:true,encoding:.utf8)} catch {self.message(error.localizedDescription)}
            }
        case "resume":
            guard var n = tree.node(id),n.status == "offline",!n.session.isEmpty else {return}
            n.agent = "br-"+String(UUID().uuidString.prefix(12)).lowercased()
            tree.edit(id){$0.agent = n.agent};tree.select(id);launch(n,true,resume:true)
        case "create":
            guard let kind = d["kind"] as? String,tree.node(id) != nil else {return}
            let focus = (d["background"] as? Bool) != true
            if focus && kind != "bookmark" && kind != "chrome" {beginNavigation()}
            var n = Leaf(parent:id,kind:kind,title:String(text.prefix(54)),body:text)
            hide()
            switch kind {
            case "session","research":
                guard !text.isEmpty else {return}
                let folder = tree.ancestors(id).first(where:{!$0.path.isEmpty})?.path ?? ""
                guard let dir = folder.isEmpty ? choose(true) : folder else {return}
                if folder.isEmpty {tree.edit(id){$0.path = dir}}
                n.path = dir
                n.kind = "session"
                n.workspace = tree.ancestors(id).compactMap{$0.workspace}.first
                n.agent = "br-" + n.id.prefix(12).lowercased()
                if kind == "research" { n.body = "请只做调研，列出证据和结论，不修改任何文件。\n" + text }
                tree.append(n,focus:focus)
                launch(n,focus)
                return
            case "vscode":
                let inherited = tree.projectPath(id)
                guard let folder = inherited ?? choose(true), Leaf.safeProject(folder) else {return}
                n.path = folder
                n.title = text.isEmpty ? (folder as NSString).lastPathComponent : text
            case "notion":
                if !text.isEmpty {
                    let pieces = text.split(maxSplits:1,whereSeparator:{$0.isWhitespace})
                    guard let url = Leaf.notionURL(String(pieces[0])) else {
                        showBoard();self.message("请输入 Notion 页面链接，后面可以加空格和名称。");return
                    }
                    n.link = url.absoluteString
                    let slug = url.lastPathComponent.removingPercentEncoding ?? url.lastPathComponent
                    let label = slug.replacingOccurrences(of:#"[-]?[a-fA-F0-9]{32}$"#,with:"",options:.regularExpression).replacingOccurrences(of:"-",with:" ")
                    n.title = pieces.count > 1 ? String(pieces[1]) : (label.isEmpty ? "Notion 页面" : label)
                } else { n.title = "Notion" }
            case "search":
                guard !text.isEmpty else {return}
                n.link = Browser.search(text)
            case "chrome":
                do {
                    let (title,url,tab) = try Browser.capture()
                    n.link = url; n.tab = tab; n.title = text.isEmpty ? title:text
                } catch {self.message(error.localizedDescription);return}
            case "file":
                guard let p = choose(false) else {return}
                let url = URL(fileURLWithPath:p)
                n.title = text.isEmpty ? url.lastPathComponent:text
                n.link = url.absoluteString
            case "bookmark":
                guard let agent = tree.ancestors(id).first(where:{$0.kind=="session"}), !agent.pane.isEmpty else {self.message("请先选择已绑定的会话");return}
                let bookmark = n, bookmarkFile = file
                DispatchQueue.global().async {
                    do {
                        let output = try Herdr().read(agent.agent.isEmpty ? agent.pane : agent.agent)
                        DispatchQueue.main.async {
                            guard self.file == bookmarkFile else {return}
                            var leaf = bookmark
                            leaf.body = String(output.suffix(32000))
                            if leaf.title.isEmpty {leaf.title = "终端快照 " + Date.now.formatted(date:.omitted,time:.shortened)}
                            self.tree.append(leaf,focus:false);self.emit();self.message("已保存终端快照")
                        }
                    } catch { DispatchQueue.main.async {self.message(error.localizedDescription)} }
                }
                return
            case "idea","note","task":guard !text.isEmpty else {return}
            default:return
            }
            tree.append(n,focus:focus && kind != "chrome")
            emit()
            if focus && ["vscode","notion","search"].contains(kind) { openApp(n.destination,leaf:n) }
        default:break
        }
    }
}
let app = NSApplication.shared
let delegate = Branch()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
