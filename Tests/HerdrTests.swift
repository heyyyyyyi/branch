import Foundation

/// Offline contract checks. No connection to a real herdr server or agent.
@main
struct HerdrTests {
    static func main() throws {
        let pane = "w2:p3", name = "branch-test"
        let session = "12782e2f-bab1-435c-9102-891723456789"
        let prompt = "--test\n$(exit 1) '引号'; & *"
        var calls = [[String]]()
        var status = "idle", error = ""
        var initiallyBusy = true
        let client = Herdr { args, _ in
            calls.append(args)
            let row: [String: Any] = ["pane_id":pane, "name":name, "agent_status":status,
                                      "interactive_ready":true, "cwd":"/tmp",
                                      "agent_session":["kind":"id", "agent":"codex", "value":session]]
            let result: [String: Any]
            switch args.prefix(2).joined(separator: " ") {
            case "agent list":
                result = ["agents":[row, ["pane_id":"w2:p5", "name":NSNull(), "agent_session":["kind":"path","value":"/tmp"]]]]
            case "pane current": result = ["pane":row]
            case "agent read": result = ["read":["text":"foo\nbar"]]
            case "agent get": result = ["agent":row]
            case "tab create": result = ["root_pane":row]
            case "agent focus": result = ["type":"ok"]
            case "agent start":
                if initiallyBusy {
                    initiallyBusy = false
                    return Data(#"{"error":{"code":"agent_pane_busy","message":"shell loading"}}"#.utf8)
                }
                result = ["agent":row]
            case "agent prompt":
                if !error.isEmpty { throw HerdrError(error, "CLI error") }
                result = ["agent":row]
            default: fatalError("Unexpected command")
            }
            return try JSONSerialization.data(withJSONObject:["result":result])
        }
        let agents = try client.agents()
        precondition(agents.count == 2 && agents[0].session == session && agents[0].cwd == "/tmp")
        precondition(agents[1].name.isEmpty && agents[1].session.isEmpty && agents[1].status == "unknown")
        let focus = try client.current()
        precondition(focus == pane)
        try client.focus(pane)
        precondition(calls.last == ["agent","focus",pane])
        let confirmed = try client.focusVerified(name,expectedSession:session)
        precondition(confirmed == pane)
        do {
            _ = try client.focusVerified(name,expectedSession:"different-session")
            fatalError("Must not focus a reused pane")
        } catch let e as HerdrError {precondition(e.code == "unavailable")}
        let text = try client.read(pane)
        precondition(text == "foo\nbar")
        calls.removeAll()
        let id = try client.start(name:name, cwd:"/tmp", prompt:prompt, focus:false)
        precondition(id == pane && calls[0].contains("--no-focus") && calls[1] == calls[2])
        precondition(calls.last == ["agent","prompt",name,"--",prompt])
        calls.removeAll()
        _ = try client.resume(name:name, cwd:"/tmp", session:session)
        precondition(calls.count == 2 && calls[0].contains("--focus") && calls[1].suffix(3) == ["--","resume",session])
        calls.removeAll()
        let title = "回归检查 · 第二轮 $(echo test)"
        _ = try client.resume(name:name, cwd:"/tmp", session:session, label:title)
        precondition(calls.count == 2 && calls[0] == ["tab","create","--label",title,"--focus","--cwd","/tmp"])
        precondition(calls[1].prefix(3) == ["agent","start",name] && calls[1].suffix(3) == ["--","resume",session])
        calls.removeAll()
        status = "blocked"
        do {
            _ = try client.start(name:name, cwd:"/tmp", prompt:prompt, focus:true)
            fatalError("Should require manual approval")
        } catch let e as HerdrError { precondition(e.pane == pane && e.code == "agent_not_ready") }
        precondition(!calls.contains { $0.contains("prompt") })
        status = "idle"
        error = "timeout"
        do {
            _ = try client.start(name:name, cwd:"/tmp", prompt:prompt, focus:false)
            fatalError("Expected timeout")
        } catch let e as HerdrError { precondition(e.pane == pane && e.code == error) }
        precondition(calls.filter { $0.contains("prompt") }.count == 1)
        calls.removeAll()
        do {
            _ = try client.resume(name:name, cwd:"/tmp", session:"--last")
            fatalError("Invalid session id")
        } catch let e as HerdrError { precondition(e.code == "invalid_session") }
        precondition(calls.isEmpty)
        let echo = try Herdr.execute("/bin/echo", [prompt], 5)
        precondition(String(decoding:echo, as:UTF8.self) == prompt + "\n")
        let output = try Herdr.execute("/usr/bin/head", ["-c","1048576","/dev/zero"], 5)
        precondition(output.count == 1048576)
        do {
            _ = try Herdr.execute("/bin/sleep", ["5"], 0.05)
            fatalError("Process timeout")
        } catch let e as HerdrError { precondition(e.code == "timeout") }
        print("Herdr contract tests passed")
    }
}
