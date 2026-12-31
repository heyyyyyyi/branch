import Foundation

/// Build independent, importable boards. No access to preferences, sessions or saved boards.
@main struct Examples {
    let site: URL
    var tree = Tree()
    var views = [URL: String]()

    init(_ title: String, site: URL) {
        self.site = site
        tree.edit("root") { $0.title = title }
    }

    mutating func add(_ id: String, _ parent: String, _ title: String,
                      _ kind: String = "task", _ target: String = "", body: String = "") {
        precondition(tree.node(parent) != nil && tree.node(id) == nil)
        var card = Leaf(id: id, parent: parent, kind: kind, title: title, body: body, customTitle: true)
        switch kind {
        case "file":
            // File-open events can lose URL fragments. Give every filtered view a real file.
            let name = target.replacingOccurrences(of: "/", with: "-") + ".html"
            let checkout = site.deletingLastPathComponent().deletingLastPathComponent()
            let page = checkout.appendingPathComponent("dist/Examples/views/" + name)
            views[page] = target
            card.link = page.absoluteString
        case "vscode": card.path = site.appendingPathComponent(target).path
        case "chrome": card.link = target
        case "codex": card.openWith = target
        default: break
        }
        tree.append(card, focus: false)
    }

    func write(to folder: URL, focus: String, filename: String? = nil) throws {
        var copy = tree
        precondition(copy.node(focus) != nil)
        copy.select(focus)
        try copy.validateBoard()
        let file = folder.appendingPathComponent((filename ?? copy.nodes[0].title) + ".json")
        for (page, target) in views where !FileManager.default.fileExists(atPath: page.path) {
            let html = """
            <!doctype html><html lang="zh-CN"><meta charset="utf-8">
            <meta http-equiv="refresh" content="0;url=../../../docs/examples/index.html#\(target)">
            <title>Branch</title><a href="../../../docs/examples/index.html#\(target)">打开示例</a></html>
            """
            try Data(html.utf8).write(to: page, options: .withoutOverwriting)
        }
        guard !FileManager.default.fileExists(atPath: file.path) else {
            print("保留已有文件  " + file.path)
            return
        }
        try JSONEncoder().encode(copy).write(to: file, options: .withoutOverwriting)
        print(file.path)
    }

    static func main() throws {
        let checkout = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let site = checkout.appendingPathComponent("docs/examples", isDirectory: true)
        let output = checkout.appendingPathComponent("dist/Examples", isDirectory: true)
        let fm = FileManager.default
        for name in ["index.html", "workbench.css", "workbench.js", "samples.js"] {
            guard fm.fileExists(atPath: site.appendingPathComponent(name).path) else {
                throw CocoaError(.fileNoSuchFile)
            }
        }
        try fm.createDirectory(at: output.appendingPathComponent("views"), withIntermediateDirectories: true)

        var eval = Examples("Agent 评测", site: site)
        eval.add("dataset", "root", "冻结评测集", body: "固定工单、期望工具和两版路由结果。同一条工单只计一次。")
        eval.add("cases", "dataset", "工单与期望工具", "vscode", "samples.js")
        eval.add("rules", "dataset", "标注口径", "notion", body: "右键编辑，关联团队标注规范。")
        eval.add("run", "root", "对比 v17 与 v18", "codex", "herdr", body: "按工单逐条比对期望工具，分别列出退化、修复和两版均错的样本。")
        eval.add("diff", "run", "工具调用准确率", "file", "eval")
        eval.add("experiments", "diff", "用 Langfuse 对比实验", "chrome", "https://langfuse.com/docs/evaluation/get-started/evaluate-experiments")
        eval.add("isolate", "run", "定位路由退化", "codex", "gui", body: "从退化样本中找到第一个选错的工具。复查工具描述、入参和触发条件。")
        eval.add("regressed", "isolate", "只看退化样本", "file", "eval/regressed")
        eval.add("trace", "isolate", "对照 Trace 与 Span", "chrome", "https://opentelemetry.io/docs/concepts/signals/traces/")
        eval.add("review", "isolate", "逐条复查清单", "note", body: "记录工单编号、预期工具、首次偏离的工具与依据。\n检查工具描述是否重叠，补一条反例，再跑同一批工单。")
        eval.add("fixed", "run", "核对已修复样本", "file", "eval/fixed")
        eval.add("assert", "fixed", "用 Promptfoo 补回归断言", "chrome", "https://www.promptfoo.dev/docs/configuration/expected-outputs/")
        eval.add("release", "root", "上线评审", body: "查看新退化的高风险操作。旧问题的修复不能抵消新出现的误操作。")
        eval.add("gate", "release", "退款误调用检查", "note", body: "查物流或取消订单时，是否错误触发了退款？新增资金操作误调用时先暂停上线并复核。")
        eval.add("decision", "release", "记录发布结论", "notion", body: "关联发布记录，写清结论、阻断样本和复测时间。")
        try eval.write(to: output, focus: "isolate", filename: "Agent 回归评测")

        var api = Examples("API 延迟排查", site: site)
        api.add("alert", "root", "确认告警范围", body: "对比发布前后的 /search 请求耗时。先排除样本量、请求类型和时间范围的变化。")
        api.add("dist", "alert", "对比发布前后 P95", "file", "api")
        api.add("promql", "dist", "构造 PromQL 查询", "chrome", "https://prometheus.io/docs/prometheus/latest/querying/basics/")
        api.add("grafana", "dist", "在 Grafana 对照时间窗", "chrome", "https://grafana.com/docs/grafana/latest/visualizations/explore/")
        api.add("logs", "alert", "查看请求明细", "vscode", "samples.js")
        api.add("repro", "root", "复现慢请求", "codex", "herdr", body: "按请求编号复现同一查询。区分数据库耗时、网络耗时和排队时间。")
        api.add("slow", "repro", "筛选超预算请求", "file", "api/slow")
        api.add("sql", "repro", "分析数据库耗时", "codex", "gui", body: "先对照查询计划和返回行数，检查估算偏差。只读分析，不在生产环境执行查询。")
        api.add("plan", "sql", "读懂 EXPLAIN", "chrome", "https://www.postgresql.org/docs/current/using-explain.html")
        api.add("db", "sql", "查看数据库耗时占比", "file", "api/db")
        api.add("restore", "root", "验证恢复", body: "对比修复前后的相同流量区间，检查尾部延迟、错误率和吞吐。")
        api.add("verify", "restore", "回滚后检查项", "note", body: "记录回滚版本与时间。固定观察窗口，核对 P95、错误率和吞吐是否一起恢复。不要从抽样数据推断线上恢复。")
        api.add("timeline", "restore", "事故时间线", "notion", body: "关联事件页，记录首次告警、缓解措施、恢复时间及后续行动。")
        try api.write(to: output, focus: "dist")

        var ab = Examples("A/B 实验复盘", site: site)
        ab.add("design", "root", "明确实验假设", body: "新版引导能否提高首次创建项目的比例？以用户为随机化单位，观察首次曝光后 24 小时。")
        ab.add("spec", "design", "实验设计与停止规则", "notion", body: "绑定实验方案，写明样本量、观察周期和护栏指标。")
        ab.add("docs", "design", "配置对照实验", "chrome", "https://posthog.com/docs/experiments")
        ab.add("quality", "root", "核查分流与埋点", "codex", "herdr", body: "核查曝光去重、跨组用户和 24 小时窗口完整性。按设备拆分汇总。")
        ab.add("events", "quality", "查看分组计数", "vscode", "samples.js")
        ab.add("checks", "quality", "编写数据质量检查", "chrome", "https://docs.getdbt.com/docs/build/data-tests")
        ab.add("effect", "root", "分析转化差异", body: "先比较整体，再按设备检查方向是否一致。分组结果用于提出假设。")
        ab.add("total", "effect", "首次创建项目转化率", "file", "ab")
        ab.add("segment", "effect", "按设备拆解", "codex", "gui", body: "核对移动端和桌面端的分母、转化方向与设备组成。列出还需补采的证据。")
        ab.add("mobile", "segment", "只看移动端", "file", "ab/mobile")
        ab.add("desktop", "segment", "只看桌面端", "file", "ab/desktop")
        ab.add("funnel", "segment", "检查漏斗事件顺序", "chrome", "https://posthog.com/docs/product-analytics/funnels")
        ab.add("decision", "root", "决定是否放量", body: "综合预先约定的统计检验、护栏指标和数据质量。")
        ab.add("guard", "decision", "护栏指标复查", "note", body: "确认崩溃率、加载延迟和次日留存没有越界。示例只有聚合转化计数，无法直接作出放量决定。")
        ab.add("memo", "decision", "留存实验结论", "notion", body: "绑定实验记录，保存观察、局限和下一轮假设。")
        try ab.write(to: output, focus: "segment", filename: "AB 实验复盘")
        print("Branch → 设置 → 导入画布副本")
    }
}
