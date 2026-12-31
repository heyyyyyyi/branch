# Branch

A local macOS mind map for parallel Codex sessions. Keep your terminal on the upper display, keep the map below, and capture a side quest without leaving the current task.

## 运行

需要 Apple Silicon、macOS 14+ 和 Xcode Command Line Tools。脑图、想法、笔记和日志可以离线使用。会话功能面向本地 herdr 0.9.3 与已登录的 Codex CLI。无需安装 JS 包或启动本地服务器。

```sh
bash build.sh
open dist/Branch.app
```

应用使用本地临时签名，没有公证。重新构建之前先退出旧版。脚本在当前目录下创建 .build 和 dist。

1. 先在上屏的 iTerm2 或 Terminal 中运行 herdr。使用其他终端时，到 Branch 设置中选择。建议将 herdr 放在该应用前台窗口，Branch 只激活应用，无法定位同一应用里任意标签或窗口。
2. 在下屏写下第一条工作主线，或者点「试用示例脑图」。鼠标移到顶部可看到「连接 herdr」，可以单选，或点「按工作区关联全部」将现有会话按工作区整理到根节点，重复点击只添加未关联项。首次创建会话时选择工作目录，也可以为不同分支单独指定目录。
3. 在任意位置按 ⌃⌥ B。输入 `/s ` 和任务，回车启动，⇧ 回车在后台启动。需要确认目录信任或授权时请到原会话中操作，Branch 不会批准或自动重复发送。若提示未就绪，请核对原终端，再手动提交保存在节点中的任务。
4. 在地图上点击会话，Branch 会先向 herdr 核对面板，再激活终端。看到「已切到终端」说明目标面板和前台应用都已确认。点击工作区文件夹返回该组最近访问的可用会话，点右边的 VS Code 图标打开目录。右键打开详情、移动节点或归档整条分支。⌥ 单击只选中。归档不会停止已有任务或删除记录，设置里可恢复。

默认使用 herdr 的本地默认服务。命名服务可从终端以 `BRANCH_HERDR_SESSION=NAME dist/Branch.app/Contents/MacOS/Branch` 启动。请勿交替使用多个服务绑定同一份脑图。Branch 每三秒刷新已连接的会话，断线后可点「连接 herdr」。仅有 Codex UUID 的离线节点支持恢复。新会话继承工作目录，不会自动复制父对话或新建 Git worktree。并行改代码请分别选择不同的工作目录。

## 从应用回到任务

底栏可以打开 Terminal、VS Code、Chrome 和 Notion。Terminal 优先返回当前任务的会话，VS Code 使用当前项目目录，Chrome 和 Notion 唤起应用。要回到具体的页面或目录，用下表的指令把它挂在任务下。节点显示本机图标和应用名称，辅以绿色、蓝色、琥珀色和紫色的细边框。右键可以重命名或固定代码目录。

例如，在终端任务中需要查看 HTML 时，按 ⌃⌥ B，用 `/f ` 选择文件。之后点文件节点用 Chrome 查看，点父会话回到终端。已在 Chrome 打开的页面可以用 `/c ` 收藏。Notion 页面优先使用桌面应用，找不到应用时通过默认浏览器打开。Branch 不会自动读取浏览记录或写入 Notion。

## 键盘

| 操作 | 快捷键 |
| --- | --- |
| 打开或收起输入框 | ⌃⌥ B |
| 后退、前进、返回父节点 | ⌃⌥ ←、⌃⌥ →、⌃⌥ ↑ |
| 在脑图中切换 Zen | Z |
| 查找节点或内容 | ⌘ F |
| 在 Branch 中唤起输入框、显示画布 | ⌘ K、⌘ 1 |
| 切换输入类型、取消 | Tab、Esc |

斜杠指令后加空格。默认只有一行。输入 / 展开帮助，按方向键和回车选择，Esc 收起帮助。点击脑图右上角的小鱼人也能打开输入框。Enter 默认选中新节点，Shift + Enter 只添加，搜索链接会留待点击再打开。Chrome 收藏和书签始终在后台保存。

| 指令 | 行为 |
| --- | --- |
| /t | 新建步骤 |
| /s | 新建 Codex 会话 |
| /r | 新建调研会话，只读要求写入提示词，实际权限由 Codex 配置决定 |
| /i、/n | 想法、笔记 |
| /g | 搜索关键词或打开 HTTP(S) 网址 |
| /v | 关联并打开 VS Code 项目目录，没有继承的目录时选取文件夹 |
| /o | 关联 Notion 页面，粘贴链接后可加空格和标题。留空仅关联应用 |
| /c | 收藏 Chrome 前台标签页，可选填名称 |
| /f | 挂接本地 HTML、PDF、文本或图片 |
| /b | 保存上级或当前会话最近 120 行输出，最多 32000 个字符，点开后可检索 |
| /j | 按最近访问顺序列出节点，输入标题、正文或应用名筛选，方向键选择，回车跳转 |

拖动空白处或使用触控板平移，⌘ 滚动缩放。当前版本支持会话定位和手动快照，无法让原终端滚动到任意历史命令。Chrome 使用 macOS 自动化，首次使用收藏可能需要在系统设置中授权。返回收藏时先核对标签 ID 和网址，不匹配则重新打开。未接入 Orca、Codex 桌面版、Chrome 标签组或 Notion API。

## 本地数据

脑图以 JSON 原子写入 `~/Library/Application Support/Branch/tree.json`，包括网址、工作目录、会话标识、提示和手动快照。数据未加密，请勿在快照中保存密钥。退出应用再备份或迁移。今日日志收集当天新建和标记完成的可见节点，排除归档与快照正文，可能含标题和链接。可编辑、复制到 Notion 或导出 Markdown。应用不托管远程服务。搜索会把关键词发往 Google，启动会话会交给本机配置的 Codex。

## 检查

```sh
bash test.sh
bash build.sh
codesign --verify --strict dist/Branch.app
```

测试包含树结构、历史导航、归档与恢复、保存与读取、herdr 协议模拟和子进程超时。若有 Node.js 还会检查前端脚本语法。测试不会启动真实 Agent 或读写现有工作会话。
