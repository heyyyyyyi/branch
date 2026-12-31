import Foundation

@main struct CodexServerTests {
    static func main() throws {
        let fm=FileManager.default
        let folder=fm.temporaryDirectory.appendingPathComponent(UUID().uuidString).resolvingSymlinksInPath()
        defer {try? fm.removeItem(at:folder)}
        let home=folder.appendingPathComponent("codex")
        let left=folder.appendingPathComponent("项目 A"), right=folder.appendingPathComponent("项目 B")
        for f in [home,left,right] {try fm.createDirectory(at:f,withIntermediateDirectories:true)}
        let env=["HOME":folder.path,"CODEX_HOME":home.path,"PATH":"/usr/bin:/bin:/usr/sbin:/sbin"]
        let name="检查回归 · \"第二轮\" & $(echo test)"
        let id:String, project:CodexProject
        do {
            let server=try CodexServer(environment:env)
            try server.request("project/create",["name":"演示","roots":[["path":left.path],["path":right.path]],"idempotencyKey":UUID().uuidString])
            let projects=try server.projects()
            precondition(projects.map{$0.root} == [left.path,right.path])
            project=projects[1]
            do { _=try server.create(in:project,name:"  ");fatalError("Blank name accepted") } catch is ProjectError {}
            do { _=try server.create(in:CodexProject(id:project.id,name:"演示",root:home.path),name:name)
                fatalError("Wrong project root accepted") } catch is ProjectError {}
            id=try server.create(in:project,name:name)
        }
        let server=try CodexServer(environment:env)
        let result=try server.request("thread/resume",["threadId":id])
        let thread=result["thread"] as! [String:Any]
        precondition(thread["projectId"] as? String==project.id && thread["name"] as? String==name)
        precondition(URL(fileURLWithPath:thread["cwd"] as! String).resolvingSymlinksInPath().path==right.resolvingSymlinksInPath().path && (thread["turns"] as? [Any])?.isEmpty==true)
        let entries=CodexEntry.recent(home:home)
        precondition(entries.count==1 && entries.first?.id==id)
        print("Codex project, empty thread, naming and resume tests passed")
    }
}
