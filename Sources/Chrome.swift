import AppKit

enum Browser {
    static func run(_ code:String) throws -> NSAppleEventDescriptor {
        var error: NSDictionary?
        guard let result = NSAppleScript(source:code)?.executeAndReturnError(&error), error == nil else {
            let msg = error?[NSAppleScript.errorMessage] as? String ?? "请检查 Chrome 和系统自动化权限"
            throw NSError(domain:"Branch",code:1,userInfo:[NSLocalizedDescriptionKey:msg])
        }
        return result
    }
    static func capture() throws -> (String,String,String) {
        let d = try run("""
        tell application "Google Chrome"
            if (count windows) = 0 then error "请先打开 Chrome 标签页"
            set t to active tab of front window
            return {title of t, URL of t, (id of t as string)}
        end tell
        """)
        let url = d.atIndex(2)?.stringValue ?? ""
        guard ["http","https","file"].contains(URL(string:url)?.scheme ?? "") else { throw URLError(.unsupportedURL) }
        return (d.atIndex(1)?.stringValue ?? url,url,d.atIndex(3)?.stringValue ?? "")
    }
    static func open(_ n: Leaf, background:Bool) {
        guard let url = URL(string:n.link), ["https","http","file"].contains(url.scheme ?? "") else {return}
        if !background, let id = Int(n.tab) {
            // The only interpolated input is an integer. Check URL before reusing a tab.
            let code = """
            tell application "Google Chrome"
                repeat with w in windows
                    set i to 1
                    repeat with t in tabs of w
                        if id of t is \(id) then
                            return URL of t
                        end if
                        set i to i + 1
                    end repeat
                end repeat
            end tell
            """
            if (try? run(code).stringValue) == n.link {
                let focus = code.replacingOccurrences(of:"return URL of t",with:"set active tab index of w to i\nset index of w to 1\nactivate\nreturn true")
                if (try? run(focus).booleanValue) == true {return}
            }
        }
        if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier:"com.google.Chrome") {
            let cfg = NSWorkspace.OpenConfiguration()
            cfg.activates = !background
            NSWorkspace.shared.open([url],withApplicationAt:app,configuration:cfg)
        } else { NSWorkspace.shared.open(url) }
    }
    static func search(_ query:String) -> String {
        if let url = URL(string:query), ["http","https"].contains(url.scheme ?? ""), url.host != nil {return url.absoluteString}
        var parts = URLComponents(string:"https://www.google.com/search")!
        parts.queryItems = [URLQueryItem(name:"q",value:query)]
        return parts.url!.absoluteString.replacingOccurrences(of:"+",with:"%2B")
    }
}
