import Foundation
import Darwin

struct LiveAgent: Equatable {
    let pane: String
    let name: String
    let status: String
    let session: String
    let cwd: String
    let workspace: String
    let title: String
    let focused: Bool
}

/// A failed launch can leave a live tab. Keep that handle so that the user can
/// resolve a trust/approval prompt without Branch approving it or retrying work.
struct HerdrError: LocalizedError {
    let code: String
    let message: String
    var pane: String?
    init(_ code: String, _ message: String, pane: String? = nil) {
        self.code = code
        self.message = message
        self.pane = pane
    }
    var errorDescription: String? {
        if code == "agent_not_ready" || code == "agent_blocked" {
            return "请先到 herdr 的 \(pane ?? "新标签页") 检查提示，再手动发送任务。"
        }
        return (pane.map { "请检查 herdr 的 \($0)。" } ?? "") + message
    }
}

/// Synchronous CLI client. Call off the UI thread. The injectable transport
/// enables contract tests against herdr's bundled protocol 22 JSON schema.
struct Herdr {
    typealias Run = ([String], TimeInterval) throws -> Data
    private typealias Object = [String: Any]
    private let run: Run

    init() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let locations = [home + "/.local/bin/herdr", "/opt/homebrew/bin/herdr", "/usr/local/bin/herdr"]
        let path = locations.first { FileManager.default.isExecutableFile(atPath: $0) }
        let named = ProcessInfo.processInfo.environment["BRANCH_HERDR_SESSION"] ?? ""
        let prefix = named.isEmpty ? [] : ["--session", named]
        run = { args, timeout in
            guard let path else { throw HerdrError("missing", "找不到 herdr，请先安装 herdr。") }
            return try Self.execute(path, prefix + args, timeout)
        }
    }
    init(run: @escaping Run) { self.run = run }

    private static var invalid: HerdrError {
        HerdrError("invalid_response", "herdr 返回了无法识别的数据，请检查客户端与服务端版本。")
    }

    @discardableResult
    private func request(_ args: [String], timeout: TimeInterval = 5) throws -> Object {
        let data = try run(args, timeout)
        guard let response = try? JSONSerialization.jsonObject(with: data) as? Object else {
            throw Self.invalid
        }
        if let error = response["error"] as? Object {
            throw HerdrError(error["code"] as? String ?? "server", error["message"] as? String ?? "herdr 请求失败。")
        }
        guard let result = response["result"] as? Object else { throw Self.invalid }
        return result
    }

    func workspaceLabels() throws -> [String:String] {
        let response = try request(["workspace","list"])
        var labels = [String:String]()
        for w in response["workspaces"] as? [Object] ?? [] {
            if let id = w["workspace_id"] as? String, let label = w["label"] as? String, !label.isEmpty {
                labels[id] = label
            }
        }
        return labels
    }

    func current() throws -> String {
        let response = try request(["pane", "current"])
        guard let pane = response["pane"] as? Object, let id = pane["pane_id"] as? String else {
            throw Self.invalid
        }
        return id
    }

    func agents() throws -> [LiveAgent] {
        let response = try request(["agent", "list"])
        guard let agents = response["agents"] as? [Object] else { throw Self.invalid }
        return try agents.map { row in
            guard let pane = row["pane_id"] as? String else { throw Self.invalid }
            let info = row["agent_session"] as? Object
            var session = ""
            if info?["agent"] as? String == "codex", info?["kind"] as? String == "id",
               let value = info?["value"] as? String, UUID(uuidString: value) != nil {
                session = value
            }
            let workspace = row["workspace_id"] as? String ?? String(pane.prefix { $0 != ":" })
            let title = ["name","terminal_title_stripped","title","agent"].compactMap { row[$0] as? String }
                .map {$0.trimmingCharacters(in:.whitespacesAndNewlines)}.first { !$0.isEmpty } ?? "Agent"
            return LiveAgent(pane: pane, name: row["name"] as? String ?? "",
                             status: row["agent_status"] as? String ?? "unknown", session: session,
                             cwd: row["foreground_cwd"] as? String ?? row["cwd"] as? String ?? "",
                             workspace:workspace, title:String(title.prefix(55)), focused:row["focused"] as? Bool ?? false)
        }
    }

    private func validateTarget(_ target: String) throws {
        guard !target.isEmpty, !target.hasPrefix("-"), !target.contains("\0") else {
            throw HerdrError("invalid_target", "无效的 herdr 目标。")
        }
    }

    func focus(_ target: String) throws {
        try validateTarget(target)
        try request(["agent", "focus", target])
    }

    func read(_ target: String) throws -> String {
        try validateTarget(target)
        let response = try request(["agent", "read", target, "--source", "recent-unwrapped", "--lines", "120"], timeout: 10)
        guard let read = response["read"] as? Object, let text = read["text"] as? String else {
            throw Self.invalid
        }
        return text
    }

    func start(name: String, cwd: String, prompt: String, focus: Bool, workspace: String = "") throws -> String {
        guard !prompt.contains("\0") else { throw HerdrError("invalid_prompt", "任务中包含无效字符。") }
        return try launch(name: name, cwd: cwd, prompt: prompt, focus: focus, args: [], workspace: workspace)
    }

    func resume(name: String, cwd: String, session: String, label: String = "") throws -> String {
        guard UUID(uuidString: session) != nil else { throw HerdrError("invalid_session", "缺少有效的 Codex 会话 ID。") }
        return try launch(name: name, cwd: cwd, prompt: "", focus: true, args: ["--", "resume", session], label:label)
    }

    private func launch(name: String, cwd: String, prompt: String, focus: Bool, args: [String], workspace: String = "", label: String = "") throws -> String {
        guard name.range(of: #"^[a-z][a-z0-9_-]{0,31}\z"#, options: .regularExpression) != nil else {
            throw HerdrError("invalid_name", "herdr 会话名称需要以小写字母开头，最长 32 个字符。")
        }
        let path = (cwd as NSString).expandingTildeInPath
        // Keep the ASCII agent handle separate from the user's visible tab title.
        let title = label.trimmingCharacters(in:.whitespacesAndNewlines)
        let safe = !title.isEmpty && !title.hasPrefix("-") && title.rangeOfCharacter(from:.controlCharacters) == nil
        var tabArgs = ["tab", "create", "--label", safe ? title : name, focus ? "--focus" : "--no-focus"]
        if !workspace.isEmpty {
            try validateTarget(workspace)
            tabArgs += ["--workspace",workspace]
        }
        if !path.isEmpty {
            var directory: ObjCBool = false
            guard path.hasPrefix("/"), FileManager.default.fileExists(atPath: path, isDirectory: &directory),
                  directory.boolValue else { throw HerdrError("invalid_cwd", "请重新选择有效的工作目录。") }
            tabArgs += ["--cwd", path]
        }
        let tab = try request(tabArgs, timeout: 10)
        guard let root = tab["root_pane"] as? Object, let pane = root["pane_id"] as? String else { throw Self.invalid }
        do {
            try validateTarget(pane)
            let start = ["agent", "start", name, "--kind", "codex", "--pane", pane, "--timeout", "30000"] + args
            // Starting zsh may briefly own the foreground. Only a confirmed
            // pre-launch refusal is safe to retry, never a timeout or prompt.
            for attempt in 0...5 {
                do {
                    try request(start, timeout: 35)
                    break
                } catch let error as HerdrError where error.code == "agent_pane_busy" && attempt < 5 {
                    Thread.sleep(forTimeInterval: 0.15 * Double(attempt + 1))
                }
            }
            if !prompt.isEmpty {
                let check = try request(["agent", "get", name])
                guard let agent = check["agent"] as? Object, agent["pane_id"] as? String == pane,
                      agent["interactive_ready"] as? Bool == true,
                      ["idle", "done"].contains(agent["agent_status"] as? String ?? "") else {
                    throw HerdrError("agent_not_ready", "Codex 尚未就绪。")
                }
                // A prompt is one literal argv value, never shell input.
                try request(["agent", "prompt", name, "--", prompt], timeout: 10)
            }
            return pane
        } catch var error as HerdrError {
            error.pane = pane
            throw error
        } catch {
            throw HerdrError("launch", error.localizedDescription, pane: pane)
        }
    }

    /// Drain both pipes concurrently so long terminal snapshots cannot fill
    /// stdout and deadlock the child. A timeout targets only this CLI process.
    static func execute(_ path: String, _ args: [String], _ timeout: TimeInterval) throws -> Data {
        let child = Process()
        child.executableURL = URL(fileURLWithPath: path)
        child.arguments = args
        child.standardInput = FileHandle.nullDevice
        let out = Pipe(), err = Pipe()
        child.standardOutput = out
        child.standardError = err
        let exited = DispatchSemaphore(value: 0)
        child.terminationHandler = { _ in exited.signal() }
        try child.run()
        let stdout = PipeReader(out), stderr = PipeReader(err)
        let deadline = DispatchTime.now() + timeout
        guard exited.wait(timeout: deadline) == .success else {
            if child.isRunning { child.terminate() }
            if exited.wait(timeout: .now() + 0.5) == .timedOut, child.isRunning {
                kill(child.processIdentifier, SIGKILL)
            }
            throw HerdrError("timeout", "herdr 响应超时，请先确认任务状态。")
        }
        let output = try stdout.result(deadline), diagnostic = try stderr.result(deadline)
        if child.terminationStatus == 0 { return output }
        // Protocol errors are structured JSON on stderr, exit status 1.
        if let body = try? JSONSerialization.jsonObject(with: diagnostic) as? Object, body["error"] != nil {
            return diagnostic
        }
        let detail = String(decoding: diagnostic.prefix(480), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        throw HerdrError("cli", detail.isEmpty ? "无法连接 herdr，请先在终端启动 herdr。" : detail)
    }

    private final class PipeReader: @unchecked Sendable {
        private let ready = DispatchSemaphore(value: 0)
        private var bytes = Data()
        init(_ pipe: Pipe) {
            DispatchQueue.global(qos: .utility).async { [self] in
                bytes = pipe.fileHandleForReading.readDataToEndOfFile()
                ready.signal()
            }
        }
        func result(_ deadline: DispatchTime) throws -> Data {
            guard ready.wait(timeout: deadline) == .success else { throw HerdrError("timeout", "读取 herdr 输出超时。") }
            return bytes
        }
    }
}

extension Herdr {
    /// Confirm the actual server selection, not merely acceptance of the request.
    func focusVerified(_ target:String, expectedSession:String, expectedName:String? = nil) throws -> String {
        let list = try agents()
        guard let item = list.first(where:{ $0.pane == target || $0.name == target }),
              expectedSession.isEmpty || item.session == expectedSession ||
                (item.session.isEmpty && !item.name.isEmpty && item.name == expectedName) else {
            throw HerdrError("unavailable","这个会话已不在原面板。点「连接 herdr」重新关联，或在详情中恢复会话。")
        }
        try focus(item.pane)
        for pause in [0.03,0.09,0.18] {
            Thread.sleep(forTimeInterval:pause)
            if (try? current()) == item.pane {return item.pane}
            if try agents().contains(where:{$0.pane == item.pane && $0.focused}) {return item.pane}
        }
        throw HerdrError("focus_failed","herdr 未确认切到目标面板。请检查当前终端连接的工作区。")
    }
}
