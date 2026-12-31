<h1 align="center">
  <img src="docs/assets/icon.png" alt="" width="42" height="42" align="absmiddle"> Branch
</h1>

<p align="center">
  <a href=".agents/skills/branch-setup/SKILL.md"><strong>Codex Skill · branch-setup ↗</strong></a><br>
  复制下面这行到 Codex，安装 Branch 启动助手。
</p>

```text
$skill-installer https://github.com/heyyyyyyi/branch/tree/main/.agents/skills/branch-setup
```

<p align="center">安装后，在新对话里输入 <code>$branch-setup 检查我的 Mac 并打开 Branch</code></p>

<p align="center"><strong>工作有分支，思路不断。</strong><br>
把会话、代码、网页和笔记连成一张工作树。点一下卡片，回到刚才那一步。</p>

<p align="center">
  <a href="https://raw.githubusercontent.com/heyyyyyyi/branch/main/docs/assets/branch.mp4"><strong>▶ 看 30 秒短片</strong></a>　·　
  <a href="https://github.com/heyyyyyyi/branch/raw/refs/heads/main/docs/assets/Branch-Demo.zip"><strong>下载交互 Demo</strong></a>　·　
  <a href="#快速开始">在 Mac 上使用</a>　·　
  <a href="docs/guide.md">使用指南</a>
</p>

[![点进「行星搜索」这一支，从 Codex 会话打开浏览器验证，再回到原会话。悬停查看另一条任务的进展。](docs/assets/branch.gif)](https://raw.githubusercontent.com/heyyyyyyi/branch/main/docs/assets/branch.mp4)

<p align="center"><sub>Orbit · 虚构项目，使用模拟数据。自动放大是短片和网页 Demo 的演示效果。<a href="docs/assets/branch.png">静态图</a>　·　<a href="https://raw.githubusercontent.com/heyyyyyyi/branch/main/docs/assets/dual-display.mp4">双屏演示</a></sub></p>

## 刚才，做到哪了？

你在改搜索框。浏览器里刚验证完，另一条回归测试也跑完了。之前负责搜索的会话，是哪一个？

**沿着「行星搜索」这一支走。** 交互清单、写代码的 Codex 会话和本地预览挂在一起。点「本地预览」看结果，按 <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>←</kbd> 回到刚才的会话，接着说「验证通过，准备合并」。

**其他任务，看一眼就够了。** 右上角汇总了谁在运行、谁在等你。鼠标移到「回归测试」上，它在树里的位置就会亮起。准备好再点进去。

[下载离线 Demo](https://github.com/heyyyyyyi/branch/raw/refs/heads/main/docs/assets/Branch-Demo.zip)，解压后双击 **demo.html**。点「行星搜索 → 键盘导航 → 打开本地预览」，按两次 ↓，回车选中土星。无需安装或登录。[查看源码](docs/demo.html)

<details>
<summary>在 Mac 上新建分支、切回会话和记录进度</summary>

| 你想做的事 | 在 Branch 里 |
| --- | --- |
| 开一条支线 | 在编辑器按 <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>B</kbd>，输入 `/p 键盘导航`。选项目，按 Tab 选 Codex GUI 或 herdr。 |
| 先记下来，稍后处理 | 选好项目后按 <kbd>⇧</kbd> <kbd>↵</kbd>。新会话和卡片留在当前任务下，焦点留给编辑器。 |
| 对照资料和结果 | 把 Notion 清单、MDN 文档和本地 HTML 挂在对应步骤下。点卡片打开目标，按 <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>←</kbd> 返回。 |
| 看谁在等你 | 右上角「会话」汇总当前画布的 Codex 和 herdr 状态。悬停预览路径，点名称定位，点 ↗ 打开会话。 |
| 切回另一条任务 | 在 herdr 里新开的 Agent 会自动上图。点会话卡片切回面板，或用 `/j` 直接搜名字。 |
| 收工，留好明天的起点 | 打开「今日日志」，把当天新增、完成的节点和最后停留的位置导出为 Markdown。 |

[导入 Orbit 示例](docs/guide.md#体验-orbit-示例)

</details>

## 工作流画布

**Agent 回归评测**　准确率从 80% 升到 85%，两条原本正确的工单却开始误选退款工具。点「只看退化样本」找出这两条，再沿分支核对 Trace、补断言、记下发布决定。

[![Branch 的 Agent 回归评测示例。黑色根节点分出评测集、版本对比和上线评审，当前路径定位到路由退化。](docs/assets/eval-board.png)](docs/examples/README.md#agent-回归评测)

<details>
<summary><strong>API 延迟排查</strong>　三个请求都超过 1 秒，其中两个的数据库耗时占比超过 80%。</summary>

[![对比发布前后的 P95，筛选慢请求，查看数据库耗时占比，最后验证恢复。](docs/assets/api-board.png)](docs/examples/README.md#api-延迟排查)

[查看排查过程 →](docs/examples/README.md#api-延迟排查)
</details>

<details>
<summary><strong>A/B 实验复盘</strong>　整体转化率提高了 1 个百分点，移动端却在下降。</summary>

[![从实验设计和数据核查，到按设备拆解转化差异、复查护栏。](docs/assets/ab-board.png)](docs/examples/README.md#实验复盘)

[查看复盘过程 →](docs/examples/README.md#实验复盘)
</details>

三套画布都能导入，附带可筛选的本地模拟数据和 Markdown 导出。Codex 会话与 Notion 页面由你绑定。

[查看全部大图](docs/examples/README.md)　·　[导入到 Branch →](docs/examples/README.md#导入到-branch)

## 快速开始

**Apple Silicon · macOS 14+ · Xcode Command Line Tools**。基础画布可离线使用。按项目新建会话需要本机 Codex CLI，使用终端联动时再启动 herdr。

### 交给 Codex

已安装 [branch-setup](.agents/skills/branch-setup/SKILL.md) 时，输入 `$branch-setup 只检查环境` 可单独诊断。也可以直接把下面这段发给本机 Codex，用仓库自带的 Skill 启动应用并生成示例画布。

```text
请在我的 Mac 上检查并启动 Branch。仓库是 https://github.com/heyyyyyyi/branch.git
复用已有的 Branch 目录，或克隆到新目录。按仓库 .agents/skills/branch-setup/SKILL.md
构建并打开应用，生成 Orbit 示例画布。保留现有画布，不创建真实会话。
```

### 或者自己运行

```sh
git clone --depth 1 https://github.com/heyyyyyyi/branch.git
cd branch
bash .agents/skills/branch-setup/scripts/setup.sh --start
```

首次启动会从源码构建，在本地签名并校验 `dist/Branch.app`。应用未经公证。已有构建会直接复用，更新方式见[使用指南](docs/guide.md#从源码运行)。

### 导入工作流画布

```sh
bash .agents/skills/branch-setup/scripts/setup.sh --examples
```

在 **设置 → 导入画布副本** 中选择 `dist/Examples/` 下的任一 JSON。[跟着三个例子走一遍](docs/examples/README.md)。

### 试试片中的行星搜索

```sh
bash .agents/skills/branch-setup/scripts/setup.sh --demo
```

在 **设置 → 导入画布副本** 里选择 `dist/Orbit.json`，点「本地预览」，用上下键选一颗行星，回车打开。再点「搜索面板」看源码。示例使用本地 HTML 和公开站点，你可以把它们换成自己的项目和链接。

---

**数据留在哪里？** 画布以本地 JSON 保存，未经加密。Branch 不托管同步服务。打开外部网页或向 Codex 提交任务时，由相应服务处理请求。`/p` 创建空白会话，`/s` 会发送任务。

[全部快捷键](docs/guide.md#键盘)　·　[会话状态](docs/guide.md#会话状态)　·　[连接 herdr](docs/guide.md#连接-herdr)　·　[数据与备份](docs/guide.md#本地数据)　·　[常见问题](docs/guide.md#常见问题)　·　[反馈问题](https://github.com/heyyyyyyi/branch/issues)
