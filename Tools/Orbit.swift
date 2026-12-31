import Foundation

/// Make an importable sample with checkout-relative files resolved on this Mac.
/// Never inspect the user's boards, sessions, or app preferences.
@main struct Orbit {
    static func main() throws {
        let checkout = URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
        let site = checkout.appendingPathComponent("docs/orbit",isDirectory:true)
        let preview = site.appendingPathComponent("index.html")
        guard FileManager.default.fileExists(atPath:preview.path) else {throw CocoaError(.fileNoSuchFile)}
        var tree = Tree()
        func add(_ id:String,_ parent:String,_ title:String,_ kind:String = "task",
                 body:String = "",link:String = "",path:String = "") {
            tree.append(Leaf(id:id,parent:parent,kind:kind,title:title,body:body,path:path,link:link),focus:false)
        }
        add("ux","root","搜索体验",body:"先点本地预览，再点搜索面板。用 ⌃⌥ ← 回到预览。")
        add("spec","ux","交互清单","note",body:"搜索行星，用 ↑ ↓ 选择，按回车显示简介。试试输入不存在的名称。")
        add("keys","spec","键盘事件参考","chrome",link:"https://developer.mozilla.org/en-US/docs/Web/API/KeyboardEvent/key")
        add("code","ux","搜索面板","vscode",path:site.path)
        add("preview","ux","本地预览","file",link:preview.absoluteString)
        add("a11y","preview","无障碍交互规范","chrome",link:"https://www.w3.org/WAI/ARIA/apg/patterns/combobox/")
        add("release","root","发布检查",body:"将示例链接换成你自己的仓库、部署和文档。")
        add("repo","release","Branch 源码","chrome",link:"https://github.com/heyyyyyyi/branch")
        add("pulls","repo","合并请求","chrome",link:"https://github.com/heyyyyyyi/branch/pulls")
        add("deploy","release","部署指南","chrome",link:"https://vercel.com/docs/deployments")
        add("perf","deploy","性能检查","chrome",link:"https://web.dev/performance/")
        add("notes","release","发布记录","note",body:"记录本次改动、验证结果和下一步。可将自己的 Notion 页面挂在这里。")
        tree.select("preview")
        try tree.validateBoard()
        let output = checkout.appendingPathComponent("dist/Orbit.json")
        try FileManager.default.createDirectory(at:output.deletingLastPathComponent(),withIntermediateDirectories:true)
        try JSONEncoder().encode(tree).write(to:output,options:.withoutOverwriting)
        print("Import a copy from Branch → 设置 → 导入画布副本")
        print(output.path)
    }
}
