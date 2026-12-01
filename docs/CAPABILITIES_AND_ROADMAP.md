# FizzDeck 现有能力全量梳理与后续演进路线

> **原生版**：macOS [`v0.9.9.7`（Build `40`）](releases/v0.9.9.7.md)｜ [公开下载](https://github.com/CClishan/Fizzdeck/releases/latest) ｜ [官网](https://koroo.top/fizzdeck)
> Build 13 保留独立源码和安装包；Build 16 汇总三个后续阶段，见[发行说明](releases/v0.8.0.md)。Build 24–26 合并为[一次公开发布](https://github.com/CClishan/Fizzdeck/releases/tag/v0.9.3)（ad-hoc 签名，无 Team ID，未经 Apple 公证）。

---

## Wake MCP 能力对照（2026-11-30）

[Wake 的五个工具](https://wake.cool/docs/mcp/#tools)给 Agent 提供「找项目 → 找会话 → 找证据」的链路。FizzDeck 可以在此基础上回答一个不同的问题：**这个项目上次做到哪，现在卡在哪，从哪里接得上？**

| Wake 接口 | 输入与返回 | FizzDeck 可以补上的能力 |
|---|---|---|
| [`wake_list_sessions`](https://wake.cool/docs/mcp/#wake_list_sessions) | `project / agents / since / limit` → 最新会话、工具、时间、模型及稳定引用，排除归档 | **首批。** 复用已关联的日志与项目归属，按更新时间给短摘要和会话 ID。已有项目深链；外部直达单条会话还需扩展路由。 |
| [`wake_search`](https://wake.cool/docs/mcp/#wake_search) | `query` + 项目／工具／时间 → 按会话分组的命中片段和消息序号；可找到归档会话 | **首批。** 先开放现有脱敏摘要索引，能查任务意图、最后请求、错误和改动文件；明确返回 `coverage: summary`。关键词匹配全文、归档日志和消息级引用另做。 |
| [`wake_list_projects`](https://wake.cool/docs/mcp/#wake_list_projects) | `since / limit` → 有已索引会话的目录、最近活动与会话数 | **已接入。** 只列授权项目；`cwd` 定位最深的已入库项目，未授权时不会退到父项目。 |
| [`wake_get_session`](https://wake.cool/docs/mcp/#wake_get_session) | `key / from_seq / max_messages / max_chars` → 分页原文；工具和思考默认不展开 | **已接入。** 可单独开启 Codex、Claude Code 近期用户与助手原文；长消息可续读，并用版本标记避免混页。 |
| [`wake_list_memories`](https://wake.cool/docs/mcp/#wake_list_memories) | 可筛项目／工具 → 记忆或指令文件引用；全局记忆也可能出现 | **已接入。** 支持手动选中的项目文本副本与分页，不自动发现文件，无全局记忆。 |

**接入方式。** [Wake 把 MCP 可执行文件放在 App 内](https://wake.cool/docs/mcp/#where-it-lives)，设置页复制客户端配置，客户端用 `stdio` 按需启动；它不负责刷新索引。FizzDeck 可以用同一分工：App 写已授权的快照；独立 CLI 只读，返回索引时间及可连接状态。现有 `SessionSearchIndex` 用读写方式打开数据库；不能把这个入口直接交给 CLI。首版不替用户注册客户端、不自动注入历史、不监听网络端口。

**FizzDeck 独有接口。** `fizzdeck_get_project_status` 汇总 Git 分支、未保存改动、体检、服务状态和版本保护，并附来源时间。过期状态独立标注；MCP 调用不会扫描仓库、探测端口或启动服务。

**Build 40 提供六个只读工具。** [连接步骤与返回口径](AGENT_CONTEXT_MCP.md)。App 仅对授权项目写快照，随包助手通过 `stdio` 读取。

## 本轮版本与验证边界（2026-11-29）

| 版本 | 原生能力 | 分发状态 |
|---|---|---|
| v0.7.4 / 12 | 原生四页签、Doctor、还原与接力卡 | 历史公开版（Build 12） |
| v0.7.5 / 13 | 规则版「本周回顾」、文件反查相关对话、标记过期提示、菜单栏待处理、Node/Python 版本检查 | 独立源码快照、264 项测试、真机点击和本地 ad-hoc DMG；未作为新版发布 |
| v0.7.6 阶段 | 关注项目 manifest / lock / `.env*` 事件、单项目 L0、限频云端检查、可停 L2、端口图、语言探测、非致命问题豁免 | 随 Build 16 打包；不包含在 Build 13 |
| v0.7.7 阶段 | 项目 14/30 天费用与提交趋势、可选 AI 周报、按栈生成忽略规则并创建首次保护基线 | 随 Build 16 打包；不包含在 Build 13 |
| v0.8.0 阶段 | 受管项目深链、三个 App Intents、CI、tag 打包、许可、规模压测 | 深链及键盘主路径真机通过；使用 Apple Development 签名后，三个动作均从系统快捷指令执行成功。托管 CI 与分发已验证；完整 VoiceOver 和 Apple 公证待验 |
| v0.8.1 / 17、v0.8.2 / 18 | 原生设计 Token、统一图标与动作、等高工作台指标及全页面对齐 | 分波已审核，随 Build 23 分发 |
| v0.8.3 / 19、v0.8.4 / 20 | 安全创建、合并、移除 Worktree；三种接力卡；Cursor / OpenCode 本地对话索引 | 分波已审核，随 Build 23 分发；Windsurf 仍是工作区摘要 |
| v0.8.5 / 21 | 跨 Agent 复盘、项目堆叠趋势、活跃热力图、测试胶囊与匿名 PNG 分享卡 | 已随 Build 23 分发，复盘和实拍见 [HANDOFF](../HANDOFF.md) |
| v0.8.6 / 22 | [四层色彩预算](COLOR_RULES.md)、工作台行动区与全宽周历、复盘费用构成 | 纳入 Build 23；封存的 Wave 6 保留原貌 |
| **v0.9.0 / 23** | 汇总 Build 17–22：Kubai 图标、浅色白底、原生玻璃侧栏、高明度项目色、光栅／ASCII 分享卡；四字重 Obel Mono + 系统中文 | [已公开](https://github.com/CClishan/Fizzdeck/releases/tag/v0.9.0)；双语官网使用 Build 23 隔离实拍 |
| v0.9.1 / 24 | 项目库光栅微头图、单项目匿名战报、黑白与角标选项 | 随 Build 26 分发 |
| v0.9.2 / 25 | 菜单栏继续对话、三种接力卡、临期标记提醒与固定 | 随 Build 26 分发 |
| **v0.9.3 / 26** | 完整中英文界面，Plain English / Git Terms；官网按语言选取实拍 | [发行说明与下载](releases/v0.9.3.md) |

**性能与验收口径：** L0 按既有设计持续监听前 8 个关注项目，事件合并后只重检命中的项目；L1 打开工作台后按关注名单串行检查，含第 9 个及之后手动关注的 Git 项目。不拉取工作树，单项目至少间隔 24 小时；L2 必须点击。公开 Build 16 样机版首屏图片共 116,414 字节（机身 53,770，工作台 62,644），其余三张图延迟加载。Build 23 官网首屏两张共 114,922 字节；四个字体共增加 823,012 字节原生资源，不作为网页字体下载。千项目／万会话查询 P95 0.61ms，千行原生表格 59.0 FPS（本机 60 Hz、3 秒采样）。Build 26 首屏两图英文 127,946 字节，中文 114,922 字节。部署状态、详细测试数字和升级验收见 [HANDOFF](../HANDOFF.md)。

**伴生 Web：** 本轮保留原有六页签与已有操作，未把有写操作的旧网页称为只读。后续是否减为四页签、或移除写操作，另行决定。

**复盘口径：** 7/30/90 天按本机自然日切分，对比前一段等长自然日；All 覆盖已索引历史，无上一期。时长按可核对的 Agent 工作区间汇总，测试按匹配的命令与执行结果判定，证据不足显示 `—`。打开或切周期时从已索引数据计算；趋势图最多 45 桶，热力图显示所选周期最后 42 天（或更短）。复制 PNG 才触发本机 `ImageRenderer`，无上传；项目名默认隐藏。

**Codex 归档与周活动：** 关联本机对话后，后台按入库项目的精确工作目录增量索引归档。统计按日志最后活动时间归期；归档和未归档记录以会话 ID 去重，优先未归档记录。归档只计入统计汇总，使用本地累计用量，不进入明细、搜索、恢复及 MCP。工作台「这周做了什么」按项目汇总近 7 个自然日的本人 Git 提交、未归档对话及其费用。已知来源金额优先，无来源金额时按本地价表估算；缺价不会记为零。

## 一、产品定位与三端形态

FizzDeck 是一个**面向小白 Vibe Coder 的本地优先 macOS 项目与 AI 会话工作台**。它不接管仓库、不需要登录账号、不上传源码或会话内容，状态与索引留在本机 `~/.repodeck`。

核心不是让用户先学会 Git，而是先解决三件事：

1. **记得住**：上次让 AI 做了什么、改过哪些文件、现在做到哪。
2. **回得去**：AI 改坏了，能看差异、能按文件还原、能真正存一个版本。
3. **跑得起**：依赖、端口、密钥、版本保护和本机环境，在启动前先体检。

| 形态 | 定位 | 运行载体 | 核心特征 |
| :--- | :--- | :--- | :--- |
| **macOS 原生 App** | **主入口** | Swift 6 + 纯 SwiftUI + macOS 26 Liquid Glass（Apple Silicon） | 双态侧栏、菜单栏、通知、应用内更新、4 页签详情、Doctor、可选 AI 总结 |
| **本地 Web UI** | **轻量补充** | Node.js 22+（`127.0.0.1:4770`）+ React 19 | 共用 `~/.repodeck`，浏览器查看项目、清理审计与基础操作 |
| **官网落地页** | **分发门户** | `https://koroo.top/fizzdeck`（中/英双语） | 版本下载、安装说明、能力展示与 FAQ |

---

## 二、已公开的能力基线（截至 `v0.7.4`）

### 1. 本地发现、缓存与增量监听

- **首次启动流式发现**（[FirstRunScanView.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Views/FirstRunScanView.swift)、[ProjectDiscovery.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/ProjectDiscovery.swift)）：不预设个人目录，按 1–4 层深度勾选范围，实时列出候选并批量加入。
- **快扫与补全**（[RepositoryScanner.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/RepositoryScanner.swift)、[RepositoryStore.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Stores/RepositoryStore.swift)）：首屏优先读 `scan-cache.json`，随后异步补全 Git、会话和受限并发的 `du` 体积。
- **局部 FSEvents**（[WorkspaceWatcher.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/WorkspaceWatcher.swift)）：监听 AI 会话目录与当前项目的 `.git/HEAD`、`.git/index`，2 秒防抖，不扫描整棵源码树。

### 2. 记得住：人话模式、对话时间线与本地搜索

- **人话模式默认开启**（[FizzCopy.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Support/FizzCopy.swift)、[AppSettingsView.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Views/AppSettingsView.swift)）：Commit / Stash / Pull / 未推送等术语映射成日常表达，专业术语留在悬停提示；可在设置切回专业模式。
- **跨项目「对话」时间线**（[ConversationsWorkspaceView.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Views/ConversationsWorkspaceView.swift)、[ProgressTabView.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Views/ProgressTabView.swift)）：按天串起 Codex、Claude 等 AI 会话，展示首句需求、改动文件、结束状态和费用。
- **中文 FTS5 + 短词回退**（[SessionSearchIndex.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/SessionSearchIndex.swift)）：SQLite FTS5 `trigram` 覆盖跨项目会话；1–2 字用 `LIKE` 回退。搜索框与 `⌘K` 都能跳到对应对话节点。
- **纯剪贴板接力卡**（[HandoffCardBuilder.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/HandoffCardBuilder.swift)、[SecretRedactor.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Support/SecretRedactor.swift)）：把项目状态、最近对话和报错整理成 Markdown，复制前脱敏；不写入项目文件。

### 3. 回得去：对话标记、还原与存版本

- **对话前标记**（[SessionMarkService.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/SessionMarkService.swift)）：新会话开始时写 `marks.json`；默认用临时 index + `commit-tree` 生成不挂分支的隐形版本，不改分支、工作区、暂存区，也不出现在 `git log`。
- **降级与保留**（[SessionMarkService.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/SessionMarkService.swift)）：排除依赖/构建目录、5 MB 单文件和 5,000 文件上限；大仓库或非 Git 项目降级为纯标记，默认保留约 14 天，可固定重要标记。
- **看改了什么 / 还原**（[MarkDiffRestoreSheet.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Views/MarkDiffRestoreSheet.swift)）：对比对话前后差异，按文件还原或整体还原；还原前自动再打标记；对话后新建文件默认只列出、不删除。
- **内联「存个版本」**（[GitTabView.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Views/GitTabView.swift)、[CommitMessageGenerator.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/CommitMessageGenerator.swift)）：把改动存成真实 commit，提交信息可由规则生成，开启 AI 总结后可选润色。
- **推送前密钥守护**（[LightweightProjectCheckService.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/LightweightProjectCheckService.swift)、[DoctorService.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/DoctorService.swift)）：前者检查 `.env` 是否被忽略，后者通过 `git grep` 扫描已跟踪文件中的常见密钥模式；风险会阻断推送并给出人话说明。

### 4. 跑得起：Doctor、闲置整理与启动前体检

- **侧栏「体检 Doctor」**（[DoctorWorkspaceView.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Views/DoctorWorkspaceView.swift)、[DoctorService.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/DoctorService.swift)）：按关注/闲置分层，检查依赖、`.env`、端口占用、密钥风险、版本保护和本机环境。
- **关注策略**（[ProjectFocusPolicy.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Support/ProjectFocusPolicy.swift)）：手动关注 + 7 天自动活跃，默认上限 8 个；状态点与工作台提醒只针对关注项目，避免闲置项目刷屏。
- **闲置整理**：识别 `node_modules`、构建缓存和产物，默认移到系统废纸篓（可恢复或重新生成）；专业模式保留复制清理命令。
- **本机环境与 Git 身份**：内联展示 Node、Git、Agent CLI 状态；缺少 Git `user.name` / `user.email` 时可直接补上。
- **运行页进门体检**（[RunTabView.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Views/RunTabView.swift)）：启动前展示缺依赖、端口冲突、`.env` 等阻断项；依赖安装日志可见、可停止。
- **报错求助**（[LogErrorHelper.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/LogErrorHelper.swift)）：把日志报错解释成人话，或生成可复制给 Agent 的求助 prompt。

### 5. AI 会话、终端回场与可选 AI 总结

- **多工具原生索引**（[SessionIndex.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/SessionIndex.swift)）：Codex、Claude Code、DeepSeek Harness、Antigravity / AGY、Grok、Gemini CLI；Cursor 的 agent-transcripts、OpenCode 的本地 SQLite 纳入对话索引；Trae / Windsurf 只读工作区摘要。
- **多终端回场**（[SessionResumeService.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/SessionResumeService.swift)、[TerminalLauncher.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/TerminalLauncher.swift)）：Terminal、iTerm2、Ghostty、Warp；命令行中显式匹配会话 ID 的 CLI 进程可确认结束，不误杀共享 app-server。
- **可选 AI 总结（默认关闭）**（[SummaryProvider.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/SummaryProvider.swift)、[SummaryEngine.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/SummaryEngine.swift)、[KeychainStore.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Support/KeychainStore.swift)）：Agent CLI（免 Key）、OpenAI 兼容 API（Key 存 macOS 钥匙串）、本地模型（Ollama / LM Studio）。
- **最小输入与防污染**：只发送项目名、文件名、变动计数和脱敏后的一句话意图；Agent CLI 在 `llm-workdir` 隔离执行，FizzDeck 自身会话被过滤并单独计费；失败静默回退规则摘要。

### 6. 项目详情：固定 4 页签

（[ProjectDetailView.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Views/ProjectDetailView.swift)）

| 页签 | 内容 |
| :--- | :--- |
| **进度** | 「做到哪了」、按天对话时间线、对话标记、改动文件与还原入口；可切换查看全部原始会话。 |
| **运行** | 左侧列体检、服务、试跑和日志状态；点击条目后在右侧启动服务、运行命令、读日志或处理问题。 |
| **版本** | 左侧列状态、改动和历史；右侧查看 Diff、暂存、保存、同步及管理并行工作区。 |
| **项目信息** | 项目简介、备注、技术栈、占用空间与清理入口、精简文档列表（点击弹窗预览）。 |

### 7. 项目库、Git、服务与安全边界

- **项目库**：[LibraryView.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Views/LibraryView.swift) 支持卡片/表格、分组与工具筛选、30 天闲置折叠、批量星标/分组/同步/清理、自定义封面。
- **Git**：[GitTabView.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Views/GitTabView.swift) 支持内嵌 Diff、单文件暂存、Stash、切换分支前脏检查、fetch / fast-forward pull / push、Worktree 感知。
- **开发服务**：[RunDetector.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/RunDetector.swift) 读取 npm、Makefile、justfile；启动/停止、测试、端口探测与日志尾部读取。
- **端口冲突**：[PortConflictService.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/PortConflictService.swift) 只读探测 PID，确认后仅发送 `SIGTERM`，排除 FizzDeck 自身与系统关键进程。
  受管启动优先使用默认端口。若已占用且命令支持传入端口，FizzDeck 从下一位起找最多 32 个端口，跳过已有监听和正在分配的端口。不改变项目配置或停止占用进程。运行页、预览、停止和 Agent 状态使用本次实际分配的端口；确认监听属于本次启动后才显示就绪。支持常见的 Vite、Next 等开发脚本；无法传入端口的自定义命令仍会提示去核对占用或修改命令。普通扫描的端口观测仍只表示有监听。
- **安全移除**：[ProjectRemovalService.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/ProjectRemovalService.swift) 只接受受管目录，拒绝过浅/受保护路径，运行中的服务或测试不允许删除，永久删除前复制到 `~/.repodeck/trash`。

### 8. 分发、应用内更新与打包

- **应用内下载与原子更新**（[AppUpdateService.swift](file:///Users/a003/dsh-workspace/repo-dashboard/macos/Sources/FizzDeck/Services/AppUpdateService.swift)）：GitHub Releases 检查、DMG 下载、`.sha256` 校验、挂载验证 Bundle ID 与签名、同卷暂存替换、自动重启。
- **版本注入**（[build_and_run.sh](../macos/script/build_and_run.sh)）：默认 `0.9.3` / Build `26`，支持 `VERSION`、`BUILD_NUM` 环境变量覆盖。
- **DMG 打包**（[package_dmg.sh](file:///Users/a003/dsh-workspace/repo-dashboard/macos/script/package_dmg.sh)）：默认 ad-hoc；支持 `--sign-identity` / `DEVELOPER_ID_APP`、Hardened Runtime、DMG 签名、`--notarize` + `NOTARY_PROFILE`、staple 与 `spctl` 校验。
- **校验文件**：打包结束自动生成同名 `.sha256`，格式为 `shasum -a 256` 仅含文件名，供应用内更新和 GitHub Release 上传。

---

## 三、当前真实边界

| 类别 | 现状 | 下一步 |
| :--- | :--- | :--- |
| **公开安装包签名** | 默认 ad-hoc、未公证；macOS 可能在首次打开时拦截，允许信任的应用需在「隐私与安全性」内操作。Developer ID 公证须提供分发凭据 | 用真实 Developer ID 凭据打一次公证包，并在 Release Notes 明确标注 |
| **应用内更新实机验证** | 原子更新、SHA-256、挂载校验和替换回滚均有实现与测试；隔离升级证据见 [HANDOFF](../HANDOFF.md) | 下一公开版分发后按[实机清单](../macos/README.md)从 v0.5.3、v0.8.0 复走真实下载及更新 |
| **对话标记** | 依赖临时 Git 对象，通常保留约 14 天；非 Git 项目只能纯标记 | 可在后续版本增加更明显的过期提示与固定入口 |
| **长期性能与无障碍** | 千项目原生表格 60.1 FPS、万会话 FTS P95 0.96 ms。干净/有改动项目的版本页键盘往返、四页签与全局快捷键已真机验证；最终页签标题已核对 | 补 VoiceOver 朗读与其他页面的焦点链，见[系统验收](SYSTEM_INTEGRATION.md) |
| **Worktree 与 Web UI** | 本地 Build 19 原生端支持安全创建、合并和移除 Worktree；Web UI 保留六页签 | v1.0 前单独决定旧伴生 Web 的去留 |

---

## 四、现在能做什么，还有什么待验

- **记得住**：Build 13 已有规则周回顾、文件反查；后续工作树增加逐项目 14/30 天提交与 AI 费用趋势、只发数字摘要的可选 AI 周报。有会话但无价格的日子不能记成零花费。
- **回得去**：非 Git 项目可手动开启版本保护；开发版在发布 `.git` 前先准备基线，保留既有 `.gitignore` 的优先级，并跳过不宜纳入快照的文件。
- **跑得起**：L0 因关注项目根目录的配置变动而触发；L1 独立限频、不改工作树；L2 只能手动启动并可停止。外部端口需要确认 PID，拒绝用端口号批量停止。
- **分发与系统集成**：源码提供 URL Scheme、三个 Shortcuts 动作及 CI / 草稿 Release 工作流。Apple 公证与两条原地升级路径仍需单独实测。见[系统集成说明](SYSTEM_INTEGRATION.md)。

---

## 五、版本节奏

| 版本 | 主题 | 状态 |
| :--- | :--- | :--- |
| `v0.6.0` | 接着做：人话模式、对话时间线、接力卡、4 页签骨架 | 已落地 |
| `v0.7.0` | 回得去：对话标记、Diff/还原、存个版本、可选 AI 总结 | 已落地 |
| `v0.7.1` | 详情页瘦身、项目信息与文档列表合并 | 已落地 |
| `v0.7.2` | 找得回：中文 FTS5、短词回退、⌘K 对话直达 | 已落地 |
| `v0.7.3` | 跑得起：Doctor、闲置整理、运行页体检、报错求助 | 已落地 |
| `v0.7.4` | 正式分发：版本统一、签名/公证脚本、双语新手文档、官网同步 | 已发布（ad-hoc，未公证） |
| `v0.7.5` | 周回顾、文件反查、菜单栏与运行时体检 | 独立 Build 13 候选已验，未替换 Latest |
| `v0.7.6` / `v0.7.7` / `v0.8.0` | 事件体检、项目记忆、系统集成 | 已随 Build 16 公开，见顶部逐项状态 |
| `v0.8.1`–`v0.8.6` | 原生 UI、Worktree、接力和复盘 | Build 17–22 的分波改动已随 Build 23 公开 |

---

## 六、独立 `v0.7.5` 候选的历史验收清单

以下命令仅适用于冻结的 Build 13 源码；当前工作树默认生成 `0.9.3 / 26`。

### 1. 本地脚本与构建

```sh
bash -n macos/script/build_and_run.sh
bash -n macos/script/package_dmg.sh
swift build --package-path macos --product FizzDeck
```

改过官网时：

```sh
npm run build
```

### 2. DMG 打包与校验

```sh
./macos/script/package_dmg.sh
hdiutil verify macos/dist/FizzDeck-0.7.5-arm64.dmg
mkdir -p /tmp/fizzdeck-verify
hdiutil attach -nobrowse -readonly -mountpoint /tmp/fizzdeck-verify macos/dist/FizzDeck-0.7.5-arm64.dmg
/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' /tmp/fizzdeck-verify/FizzDeck.app/Contents/Info.plist
/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' /tmp/fizzdeck-verify/FizzDeck.app/Contents/Info.plist
codesign --verify --deep --strict /tmp/fizzdeck-verify/FizzDeck.app
hdiutil detach /tmp/fizzdeck-verify
cd macos/dist && shasum -a 256 -c FizzDeck-0.7.5-arm64.dmg.sha256
```

期望版本 `0.7.5`、Build `13`；上面的 `codesign --verify --deep --strict` 检查的是 DMG 内实际会被安装的 App。

### 3. `v0.5.3 / v0.7.4 → v0.7.5` 真实应用内更新

1. 在测试 Mac 的 `/Applications` 安装旧版，保留现有 `~/.repodeck` 状态。
2. 将 v0.7.5 的 DMG 与 `.sha256` 发布到测试 Release 或正式 Release。
3. 启动旧版，进入「设置 → 关于 → 检查更新」，确认能发现 `v0.7.5`。
4. 开始下载，确认 DMG 和校验文件都下载成功。
5. 确认应用校验 SHA-256、挂载 DMG、检查 Bundle ID 与签名、原子替换并自动重启。
6. 确认重启后的版本与 Build：

```sh
/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' /Applications/FizzDeck.app/Contents/Info.plist
/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' /Applications/FizzDeck.app/Contents/Info.plist
```

7. 检查项目、星标、备注、关注状态和设置是否保留。
8. 再次从 Finder 打开，确认没有空白窗口或重复更新提示。
9. 分别从 `v0.5.3` 和 `v0.7.4` 各跑一次；任一次失败都不能标记为可发布。

### 4. Developer ID + 公证包

```sh
export DEVELOPER_ID_APP="Developer ID Application: <name> (<TEAMID>)"
export NOTARY_PROFILE="<notarytool profile>"
./macos/script/package_dmg.sh --notarize
xcrun stapler validate macos/dist/FizzDeck-0.7.5-arm64.dmg
spctl -a -vvv -t open --context context:primary-signature macos/dist/FizzDeck-0.7.5-arm64.dmg
```

安装后检查：

```sh
spctl -a -vvv -t exec /Applications/FizzDeck.app
codesign --display --verbose=4 /Applications/FizzDeck.app
```

### 5. Release 资产

上传 `FizzDeck-0.7.5-arm64.dmg` 与 `FizzDeck-0.7.5-arm64.dmg.sha256`。发布后再次确认 tag、文件名、校验值、`releases/latest` 指向和下载页版本号一致。
