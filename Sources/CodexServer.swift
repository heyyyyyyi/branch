import Foundation
import Darwin

struct CodexProject: Equatable {
    let id:String
    let name:String
    let root:String
    var available:Bool {
        var dir:ObjCBool = false
        return root.hasPrefix("/") && FileManager.default.fileExists(atPath:root,isDirectory:&dir) && dir.boolValue
    }
    static func choices(_ project:[String:Any]) -> [Self] {
        guard let id=project["id"] as? String, !id.isEmpty, let name=project["name"] as? String,
              let roots=project["roots"] as? [[String:Any]] else {return []}
        return roots.compactMap { row in
            guard let path=row["path"] as? String, path.hasPrefix("/") else {return nil}
            return Self(id:id,name:name,root:path)
        }
    }
}

struct ProjectError: LocalizedError {
    let reason:String
    var errorDescription:String? {reason}
    init(_ message:String) {reason=message}
}

/// A short-lived local JSONL connection. No shell, prompts, turns, or approval overrides.
final class CodexServer {
    typealias Object = [String:Any]
    private let process = Process()
    private let input = Pipe(), output = Pipe()
    private let stopped = DispatchSemaphore(value:0)
    private var serial = 0
    private var buffer = Data()

    init(environment:[String:String] = ProcessInfo.processInfo.environment) throws {
        let home = environment["HOME"] ?? NSHomeDirectory()
        let paths = ["/opt/homebrew/bin/codex","/usr/local/bin/codex",home+"/.local/bin/codex",
                     "/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex",
                     "/Applications/Codex.app/Contents/Resources/codex"]
        guard let path=paths.first(where:FileManager.default.isExecutableFile(atPath:)) else {
            throw ProjectError("找不到 Codex CLI，请检查安装位置。")
        }
        var env=environment
        env["PATH"] = ["/opt/homebrew/bin","/usr/local/bin",home+"/.local/bin",env["PATH"] ?? "/usr/bin:/bin"].joined(separator:":")
        process.environment=env
        process.currentDirectoryURL=URL(fileURLWithPath:home,isDirectory:true)
        process.executableURL=URL(fileURLWithPath:path)
        process.arguments=["app-server","--stdio"]
        process.standardInput=input
        process.standardOutput=output
        process.standardError=FileHandle.nullDevice
        process.terminationHandler={ [stopped] _ in stopped.signal() }
        _ = fcntl(input.fileHandleForWriting.fileDescriptor,F_SETNOSIGPIPE,1)
        try process.run()
        _ = try request("initialize",["clientInfo":["name":"branch","title":"Branch","version":"0.5.0"],
                                      "capabilities":["experimentalApi":true]])
        try send(["method":"initialized","params":Object()])
    }
    deinit {
        try? input.fileHandleForWriting.close()
        if process.isRunning && stopped.wait(timeout:.now()+2) == .timedOut && process.isRunning {
            process.terminate()
        }
        try? output.fileHandleForReading.close()
    }
    private func send(_ message:Object) throws {
        var data=try JSONSerialization.data(withJSONObject:message)
        data.append(10)
        try input.fileHandleForWriting.write(contentsOf:data)
    }
    private func readLine(until deadline:TimeInterval) throws -> Data {
        let fd=output.fileHandleForReading.fileDescriptor
        while true {
            if let i=buffer.firstIndex(of:10) {
                let line=Data(buffer[..<i])
                buffer.removeSubrange(...i)
                return line
            }
            let remaining=deadline-ProcessInfo.processInfo.systemUptime
            guard remaining>0 else {throw ProjectError("Codex 响应超时，请先检查最近会话。")}
            var item=pollfd(fd:fd,events:Int16(POLLIN),revents:0)
            let rc=Darwin.poll(&item,1,Int32(remaining*1000)+1)
            if rc<0 && errno==EINTR {continue}
            guard rc>0 else {throw ProjectError("Codex 响应超时，请先检查最近会话。")}
            var bytes=[UInt8](repeating:0,count:16384)
            let count=Darwin.read(fd,&bytes,bytes.count)
            if count<0 && errno==EINTR {continue}
            guard count>0 else {throw ProjectError("Codex 连接已关闭，请检查 CLI 和项目配置。")}
            buffer.append(contentsOf:bytes.prefix(count))
            guard buffer.count<=16*1024*1024 else {throw ProjectError("Codex 响应过长。")}
        }
    }
    @discardableResult
    func request(_ method:String,_ params:Object) throws -> Object {
        serial+=1
        try send(["id":serial,"method":method,"params":params])
        let deadline=ProcessInfo.processInfo.systemUptime+25
        while true {
            let line=try readLine(until:deadline)
            guard let message=try JSONSerialization.jsonObject(with:line) as? Object else {continue}
            if message["method"] != nil {
                if let requestID=message["id"] {
                    try send(["id":requestID,"error":["code":-32601,"message":"Interactive request not supported"]])
                }
                continue
            }
            guard message["id"] as? Int==serial else {continue}
            if let error=message["error"] as? Object {
                let detail=String(((error["message"] as? String) ?? method).prefix(200))
                throw ProjectError("Codex · "+detail)
            }
            guard let result=message["result"] as? Object else {throw ProjectError("无法读取 Codex 的响应。")}
            return result
        }
    }
    func projects() throws -> [CodexProject] {
        var params:Object=["limit":100,"sortKey":"position","sortDirection":"asc"]
        var result=[CodexProject](), seen=Set<String>()
        while true {
            let page=try request("project/list",params)
            guard let rows=page["data"] as? [Object] else {throw ProjectError("无法读取 Codex 项目列表。")}
            result += rows.flatMap(CodexProject.choices)
            guard let next=page["nextCursor"] as? String, !next.isEmpty, seen.insert(next).inserted else {return result}
            params["cursor"]=next
        }
    }
    func create(in project:CodexProject,name:String) throws -> String {
        let name=name.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !name.isEmpty, !name.contains("\n"), !name.contains("\0") else {throw ProjectError("请输入一行会话名称。")}
        guard project.available else {throw ProjectError("项目目录不可用，请检查项目或重新选择。")}
        let response=try request("project/read",["projectId":project.id])
        guard let current=response["project"] as? Object, CodexProject.choices(current).contains(project) else {
            throw ProjectError("项目已变更，请刷新项目列表。")
        }
        let start=try request("thread/start",["projectId":project.id,"cwd":project.root,"ephemeral":false])
        guard let thread=start["thread"] as? Object, let raw=thread["id"] as? String,
              let id=CodexEntry.uuid(raw), thread["projectId"] as? String==project.id else {
            throw ProjectError("Codex 未确认会话的项目归属，请检查客户端版本。")
        }
        // Naming also persists a blank thread in Codex before its first turn.
        try request("thread/name/set",["threadId":id,"name":name])
        let read=try request("thread/read",["threadId":id,"includeTurns":false])
        guard let saved=read["thread"] as? Object, saved["id"] as? String==id,
              saved["name"] as? String==name, saved["projectId"] as? String==project.id,
              let path=saved["cwd"] as? String,
              URL(fileURLWithPath:path).resolvingSymlinksInPath().path==URL(fileURLWithPath:project.root).resolvingSymlinksInPath().path else {
            throw ProjectError("会话已请求创建，名称或目录尚未确认。请先在「关联已有」中查找。")
        }
        return id
    }
}
