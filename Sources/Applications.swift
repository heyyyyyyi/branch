import AppKit

// Use the local app's own icon. The web view never needs remote image access.
enum Applications {
    static let ids = ["codex":"com.openai.codex","vscode":"com.microsoft.VSCode","chrome":"com.google.Chrome","notion":"notion.id"]
    static func icons(terminal:String) -> [String:String] {
        var result = [String:String]()
        var apps = ids
        apps["terminal"] = terminal
        for (kind,bundle) in apps {
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier:bundle) else {continue}
            let image = NSWorkspace.shared.icon(forFile:url.path)
            guard let rep = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:72,pixelsHigh:72,
                    bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0),
                    let ctx = NSGraphicsContext(bitmapImageRep:rep) else {continue}
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = ctx
            image.draw(in:NSRect(x:0,y:0,width:72,height:72))
            NSGraphicsContext.restoreGraphicsState()
            if let data = rep.representation(using:.png,properties:[:]) {
                result[kind] = "data:image/png;base64," + data.base64EncodedString()
            }
        }
        return result
    }
    static func launch(_ bundle:String, target:URL? = nil, fallback:URL? = nil, done:@escaping (String?)->Void) {
        let ws = NSWorkspace.shared
        guard let app = ws.urlForApplication(withBundleIdentifier:bundle) else {
            if let page = fallback, ws.open(page) {done(nil);return}
            done("找不到对应的应用，请检查安装位置或终端设置。");return
        }
        let options = NSWorkspace.OpenConfiguration()
        options.activates = true
        options.addsToRecentItems = false
        NSApp.yieldActivation(toApplicationWithBundleIdentifier:bundle)
        let finish:(NSRunningApplication?,Error?)->Void = { running,error in
            DispatchQueue.main.async {
                guard let running, error == nil else {
                    if let page = fallback, ws.open(page) {done(nil);return}
                    done(error?.localizedDescription ?? "没能打开应用");return
                }
                if !running.isActive {
                    running.unhide()
                    NSApp.yieldActivation(to:running)
                    running.activate(options:[])
                }
                DispatchQueue.main.asyncAfter(deadline:.now()+0.35) {
                    done(running.isActive ? nil : "已请求打开，但目标应用没有切到前台。请检查它所在的桌面。")
                }
            }
        }
        if let target {
            ws.open([target],withApplicationAt:app,configuration:options,completionHandler:finish)
        } else {ws.openApplication(at:app,configuration:options,completionHandler:finish)}
    }
}
