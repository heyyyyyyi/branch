<h1 align="center">
  <img src="docs/assets/icon.png" alt="" width="42" height="42" align="absmiddle"> Branch
</h1>

<p align="center"><strong>上屏专注，下屏导航。</strong><br>
把 Codex 会话、代码、网页和笔记放在同一张任务图上。点一下，就回到刚才那一步。</p>

<p align="center">
  <a href="#快速开始">快速开始</a> ·
  <a href="docs/examples/README.md">工作流画布</a> ·
  <a href=".agents/skills/branch-setup/SKILL.md">Codex Skill</a> ·
  <a href="https://raw.githubusercontent.com/heyyyyyyi/branch/main/docs/assets/branch.mp4">高清演示 ↗</a> ·
  <a href="docs/guide.md">使用指南</a>
</p>

[![Branch 双屏交互演示。上屏从 VS Code 新建 Codex 会话，下屏生成卡片。沿分支查看 Notion、MDN、本地预览和 GitHub，再回到同一条 herdr 会话。](docs/assets/branch.gif)](https://raw.githubusercontent.com/heyyyyyyi/branch/main/docs/assets/branch.mp4)

<p align="center"><sub>Orbit · 30 秒双屏交互动画，使用虚构项目和示例数据。<a href="docs/assets/branch.png">查看静态图</a>　·　<a href="docs/guide.md#体验-orbit-示例">在自己的 Mac 上试一遍</a></sub></p>

## 从一个任务出发

假设你在给搜索框加键盘导航。一个 Agent 正在跑回归，你要查键盘事件、看浏览器里的效果，还得回到刚才的代码。

| 你想做的事 | 在 Branch 里 |
| --- | --- |
| 开一条支线 | 在编辑器按 <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>B</kbd>，输入 `/p 键盘导航`。选项目，按 Tab 选 Codex GUI 或 herdr。 |
| 先记下来，稍后处理 | 选好项目后按 <kbd>⇧</kbd> <kbd>↵</kbd>。新会话和卡片留在当前任务下，焦点留给编辑器。 |
| 对照资料和结果 | 把 Notion 清单、MDN 文档和本地 HTML 挂在对应步骤下。点卡片打开目标，按 <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>←</kbd> 返回。 |
| 看谁在等你 | 右上角「会话」汇总当前画布的 Codex 和 herdr 状态。悬停预览路径，点名称定位，点 ↗ 打开会话。 |
| 切回另一条任务 | 在 herdr 里新开的 Agent 会自动上图。点会话卡片切回面板，或用 `/j` 直接搜名字。 |
| 收工，留好明天的起点 | 打开「今日日志」，把当天新增、完成的节点和最后停留的位置导出为 Markdown。 |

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

把下面这段复制给本机 Codex，即可用仓库自带的 [branch-setup](.agents/skills/branch-setup/SKILL.md) 完成初次设置。

```text
请在我的 Mac 上检查并启动 Branch。仓库是 https://github.com/heyyyyyyi/branch.git
复用已有的 Branch 目录，或克隆到新目录。按仓库 .agents/skills/branch-setup/SKILL.md
构建并打开应用，生成 Orbit 示例画布。保留现有画布，不创建真实会话。
```

<details>
<summary>把 branch-setup 安装到 Codex，供其他项目复用</summary>

在 Codex 里发送以下指令。

```text
$skill-installer https://github.com/heyyyyyyi/branch/tree/main/.agents/skills/branch-setup
```

安装后，在新对话中输入 `$branch-setup 检查我的 Mac 并打开 Branch`。只想诊断环境时，输入 `$branch-setup 只检查环境`。

</details>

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
