# 本轮验收索引 · 2026-11-27

## 厚立体 Cube、工作台互动与原生细节 · 2026-12-01

- 浅色/暗色实窗截图：[首启浅色](output/grok-v3-review-20261201/first-run-light.png)、[首启暗色](output/grok-v3-review-20261201/first-run-dark.png)、[工作台浅色](output/grok-v3-review-20261201/workbench-light.png)、[工作台暗色](output/grok-v3-review-20261201/workbench-dark.png)。核对厚 Cube、黑半透磨砂壳、浅灰宽眼屏、朱红天线球 `0xD9363E`，以及工作台分口连线。
- 首启吸入结束有 `.celebrating` 欢呼和星点；树形线与悬停/分隔线对齐；权限行无左侧图标；远景文件夹单行标题；主目录为 `~/ · 主目录`。
- 工作台 Mac mini 上方接入 3D 机器人：左右悬停视线、状态表情、点击轻震跳跃和磨砂短句。「接着做」卡片悬停提亮。
- 星标实心琥珀金；侧边栏移除「7 天内活跃（自动）」且分组默认折叠；费用弹层对齐；分享卡去掉「未计价」；体检可交给 Agent，提示词脱敏后可复制并唤醒 Codex / Claude / 终端。
- `swift test --package-path macos` **525 通过、1 项既有压测跳过、0 失败**；`swift build --package-path macos` 通过。仅本地提交，未推送、未换装。

## v0.9.16 / Build 49 · 浅色红框 3D 实窗核对、打包与本地换装 · 2026-12-01

- 隔离状态目录强启浅色模式实窗截屏核对（[light-mode-red-mascot.png](output/local-build49-20261201/light-mode-red-mascot.png)）：3D 机器人浅色磨砂阳极氧化红机身、深烟熏玻璃屏、红球天线与 Mac mini 接触阴影渲染正常；三档景深磨砂玻璃文件夹错落环绕，纯文字步骤胶囊、层级缩进线框、炭黑主按钮与复选框对齐。
- `swift test --package-path macos` **515 项通过、1 项既有压测跳过、0 失败**（含 `FizzDesignSystemTests`、`FirstRunStageTests`、`ProjectDiscoveryTests`）。
- 已打包 [FizzDeck-0.9.16-arm64.dmg](output/release-v0.9.16/FizzDeck-0.9.16-arm64.dmg)（10,160,291 字节，SHA-256 `403ebaac9ef5dce89ce38d20abeb7a777a14b59f36b0dc8dfa3854cb76cf8061`，ad-hoc 签名校验通过），并换装本机 `/Applications/FizzDeck.app` 至 `0.9.16 / 49`（保留 [Build 46 回退包](output/local-build49-20261201/FizzDeck-0.9.13-build46-rollback.zip) 与原 `~/.repodeck`）。

## 首启环绕舞台与中性色控件 · 2026-12-01

- 浅暗 1320×860pt 实窗核对黑壳、磨砂白屏、炭黑表情、红球、Mac mini 接触阴影和两套主动作配色。项目库选中行原先仍是蓝色，最终已实窗核对为灰色；复选框去除系统蓝和多余图标。点击 Fizz 后可访问性值切到「开心」，隔离文件夹的访达操作已暴露给辅助功能。
- 隔离扫描都得到 16 个候选。舞台显示 12 个和「+4 个更多项目」，连线接到文件夹边缘；左右勾选联动，父项目与嵌套项目保持互斥。15 个所选项目只保存到隔离目录。窄舞台布局由单测覆盖；未切换系统的减少动态效果开关或逐项运行 VoiceOver。
- [Swift 全量回归](output/first-run-orbit-20261201/swift-test.log)：511 项，510 通过、1 项既有交互压测跳过、0 失败。[构建](output/first-run-orbit-20261201/swift-build.log)与[预览打包](output/first-run-orbit-20261201/package.log)通过。[隔离验收记录](output/first-run-orbit-20261201/native-acceptance.json)核对 USDZ 为 117,339 字节、与源文件相同，临时 App 的 ad-hoc 签名有效。已安装包及检查到的真实数据文件大小和修改时间未变。

## 首次项目扫描动效 · Build 48

- 隔离浅色实窗扫描 8 个真实 Git 仓库。连续采样确认左栏从 1 张到 8 张逐个入列并连至 Mac mini；左栏出现第 2 张时，右栏已经显示全部 8 个可选结果。加入后验证本地隔离配置有 8 个选定目录。
- 较大目录扫描时取消，在实窗验证回到位置选择并清理已发现的卡片。打包候选的暗色空扫描不生成仓库卡片或连线，仍可返回或换个文件夹。已接入系统减少动态效果，实窗验收未切换系统开关。
- [严格 Swift 回归](output/first-scan-20261201/strict-final.log) 502 项，501 通过、1 项既有压测跳过、0 失败；覆盖快速快照顺序、300 项的视觉队列上限及取消清理。[实窗证据](output/first-scan-20261201/native-check.json) · [0.9.15 / 48 本地候选](output/first-scan-20261201/candidate/FizzDeck.app)。隔离副本均已清理，未换装或发布。

## 玻璃悬停、工作台和运行反馈 · Build 47

- 浅色隔离实窗确认待处理卡移除前置图标、底色更浅，工作台标题图标与导航同色。接力弹层及项目头部的文件夹、`···`、展开图标均按按钮尺寸缩小，原生菜单可正常打开。悬停只用 `mutedFill` 叠层；实窗采集未能复现真实鼠标移入移出。
- 真实隔离进程：服务启动时可见计时、光带和日志，专属回环端口返回 HTTP 200 后显示「服务已就绪」，停止后端口关闭；脚本实际失败后重跑，光带保留红色记录，第二次成功；项目试跑分别核对通过和主动停止；原测试仍显示最终结果与 2 项通过计数。
- [严格 Swift 回归](output/run-feedback-20261201/strict-initial.log)：500 项，499 通过、1 项既有压测跳过、0 失败。[实窗与清理记录](output/run-feedback-20261201/native-check.json)；[0.9.14 / 47 本地候选](output/run-feedback-20261201/candidate/FizzDeck.app)已启动复核工作台到运行右栏。隔离 App 和进程均已清理，未替换已安装的 Build 46。

## 玻璃按钮、网关对账与项目备注 · Build 46

- [最终候选实窗](output/local-build46-20261201/native-check.json)：旧备注可见；保存后显示文本并收起输入；另一个项目的备注不变；重启后仍回显。「复制连接配置」与「添加文档」在浅色窗口使用同高的玻璃底，菜单能展开三项选项并用 Esc 收起。隔离统计 2 次未计价都完成核对，分别为 1 次 API 估算和 1 次订阅；重启后仍能读取。隔离副本已清理。
- [严格 Swift 回归](output/local-build46-20261201/strict-final.log)：500 项，499 通过、1 项既有压测跳过、0 失败。覆盖两档菜单高度、备注持久化和写盘失败、对账分页与用量匹配。
- [本机近 30 天回填](output/local-build46-20261201/magpie-backfill.json)：160 次会话（含 69 次归档），已计价 79 → 132，未计价 81 → 26，订阅单列 2 次。53 次 Magpie 估算共约 $511.54；总会话与 Tokens 不变。余下 19 次路由缺实际型号、2 次无可确认型号、1 次无价目、4 次无用量。回填耗时约 17.6 秒；[只读复核](output/local-build46-20261201/magpie-confirm.json)与安装版费用弹层一致。
- [本机换装](output/local-build46-20261201/installed.json)为 `0.9.13 / 46`，核对安装包、主窗口、项目目录、设置和 Agent 授权；在安装版只读确认用户原有备注。已验证 [Build 45 回退包](output/local-build46-20261201/FizzDeck-0.9.12-build45-rollback.zip)。未提交、推送或发布。

## 工作台首屏、体检读数与按钮方向 · 2026-12-01

- [隔离实窗](output/workbench-doctor-20261201/native-check.json)在 1320×860pt 浅色窗口确认标题、项目卡、本机和待处理区占内容首屏约一半。周活动紧接其下。宽窗增加卡片和机型图的空间；[原生离屏核对](output/workbench-doctor-20261201/layout-qa.json)确认 640pt 正文宽时动作区按内容高度排列，1000pt 时留出目标高度。后台拖动未能改变窗口尺寸，窄窗用离屏布局验证。
- 体检光栅按已用比例着色：低于 60% 草绿，60% 起橙，85% 起玫红。实机三盘 65%、69%、6% 对应橙、橙、绿；[原生渲染取样](output/workbench-doctor-20261201/meter-qa.json)在浅暗外观核对三档和空轨。工具链保留「环境」与「Agent」两行，环境中 Node.js/npm/pnpm、Python/uv、Rust/Cargo、Swift/Xcode 相邻；实窗点开 Xcode 和 Node.js，确认 Logo、版本、介绍及 Esc 收起。
- [Magpie 只读复核](output/workbench-doctor-20261201/magpie-readonly-audit.json)：本机 `127.0.0.1:3425` 公告逐请求用量接口，`req` 是别名，`served` 是实际服务型号。11 月 2 日至 12 月 1 日的新快照有 158 条会话、79 条未计价；57 条通过会话/分支 ID 与用量对齐，共 5,246 条去重请求。55 条有 API 计量（约 $679.12 网关参考值），2 条为订阅，22 条尚缺完整匹配。最后活动落在所选范围的会话仍要核对其整个生命周期；请求记录不能当作扣款账单。接入建议手动刷新、分页核对、完整覆盖才展示，并单列来源；本次没有读写接入代码或真实计价数据回填。
- 按钮待确认：以现有原生 `.glass` / `.glassProminent` 为统一底座；普通动作和文本菜单同尺寸，密集区 24pt、常规 28pt，单一区域只突出一个主动作。工具栏用系统组合，开关和可点击列表保留原生语义。图 4 的「复制连接配置」目前是默认 `Menu`，「添加文档」是 `FizzActionButton`；确认后先把这对按钮统一，再迁移其他同类调用。
- [严格全量](output/workbench-doctor-20261201/strict-test.log) 493 项通过、1 项既有压测跳过、0 失败。本次源码和验收证据在本地，隔离 App 已清理。

## 测试详情动效与费用覆盖 · 2026-12-01

- [隔离原生实窗](output/test-motion-coverage-20261201/native-check.json)从普通 `npm run test` 入口打开右栏，点通运行、失败（3 通过、1 失败）、重跑（保留红色标记）、通过（4 通过）和主动停止。真实输出一直在右栏。统计切到 30 天后，费用原因弹层可展开；样本各有一次路由未知和缺用量。隔离窗口和项目已清理。
- [本机只读复算](output/test-motion-coverage-20261201/cost-replay.json)在 11 月 2 日至 12 月 1 日对比同一份会话快照：156 次、69 次归档、152 次有用量均保持一致，未计价 78 → 77，补入约 $1.88。剩余 69 次路由未记实际型号、3 次没有单一可确认的型号、4 次无用量、1 次无匹配价目。前后只改估算；金额会随本机用量快照变化。
- 归档缓存迁移复用临时副本，本机样本约 210ms；下一次复用约 4ms，缓存字节不变。跑测试时右栏时钟每秒刷新，不发新请求；进程退出后保留最终耗时并停动效。[严格全量](output/test-motion-coverage-20261201/strict-acceptance.log) 493 通过、1 项既有压测跳过、0 失败。当前仍安装 Build 45。

## v0.9.12 / Build 45 · 公开发版与本机换装

- 发布源码 `156398f` 通过[主分支 CI](https://github.com/CClishan/Fizzdeck/actions/runs/46587935206)与[标签打包 CI](https://github.com/CClishan/Fizzdeck/actions/runs/46588674011)。从干净源码构建无警告，[中文](output/release-v0.9.12/strict-test-zh.log)与[英文](output/release-v0.9.12/strict-test-en.log)各 491 项通过、1 项既有压测跳过、0 失败。
- [公开 DMG](https://github.com/CClishan/Fizzdeck/releases/download/v0.9.12/FizzDeck-0.9.12-arm64.dmg)与已验草稿的 SHA-256 一致，下载 9,897,853 字节。[已换装 Build 45](output/release-v0.9.12/publish/installed.json)并确认[主窗口与原项目索引](output/release-v0.9.12/publish/installed-ui.json)；[Build 44 回退包](output/release-v0.9.12/publish/FizzDeck-0.9.11-build44-rollback.zip)已解包核对过。

## 会话滚动、运行按钮与周费用 · Build 45

- 本机 Build 44 在 19 条会话中复现空白；用同一批 25 条隔离会话做对照：[旧版](output/compact-sessions-20261201/baseline-verified.json)只有 17 个独立 ID，一次翻页几乎整屏空白；[新版](output/compact-sessions-20261201/native-verified.json)从相同缓存恢复 25 个独立 ID，连续滚到最后一条。专项覆盖活动与归档缓存复用、MCP 只接受文件自身的 ID。
- 工作台实窗核对近 7 天 20 条会话的 `~$1.00+`（另有 7 次未计价）、明确 `$0`、无计价 `—`，以及只有 Git 提交的项目。运行详情中，启动服务和完整日志同一行；临时服务启动后预览、停止、日志三个按钮保持同高单行。回环 HTTP 返回预期内容，停止后端口关闭，[隔离环境已清理](output/compact-sessions-20261201/fixture-cleanup.json)。
- [严格回归](output/compact-sessions-20261201/strict-final.log) 491 通过、1 项既有图形压测跳过、0 失败。200 项目的工作台聚合约 5.1ms（样本）。[候选 App](output/compact-sessions-20261201/candidate/FizzDeck.app)为 `0.9.12 / 45`；[验包](output/compact-sessions-20261201/bundle-verified.json)确认候选验收时本机仍为 Build 44。

## 机型图与开发工具 Logo · Build 44

- 隔离实窗确认工作台两侧连到 Mac mini（`Mac18,5`），三张项目卡同样式，点击打开「进度」，`···` 显示继续 Codex 会话和复制接力卡；待处理项只显示项目和原因，点击依赖提醒打开项目「运行」。右上角摘要和「接着做」标题已移除。
- 体检最上方显示无外层背景的监听拓扑；[两个回环监听](output/mac-topology-20261201/fixture-listeners.json)各显示对应项目，Swift、Xcode、pnpm、Docker 的 Logo 在同一个原生窗口可见。离屏渲染确认宽版连线贴图、窄版回退到端口列表；悬停提亮与恢复尚未用真实鼠标实测。
- [严格全量](output/mac-topology-20261201/strict-final.log) 489 通过、1 项既有交互压测跳过、0 失败。19 个工具 ID 对应的 18 枚 SVG 均通过 13pt 渲染及[随包资源核验](output/mac-topology-20261201/bundle-verified.json)。[候选 App](output/mac-topology-20261201/candidate/FizzDeck.app)为 `0.9.11 / 44`；[隔离副本及监听已清理](output/mac-topology-20261201/fixture-cleanup.json)。
- [本机换装](output/mac-topology-20261201/installed.json)核对安装包与候选一致，含 175 个资源及三个 App Intents；项目目录、设置与 Agent 授权校验一致。[Build 43 回退包](output/mac-topology-20261201/FizzDeck-0.9.10-build43-rollback.zip)解包校验通过。安装版实窗确认同一 Mac mini、项目卡 `···` 的两项操作、待处理项直达「运行」、体检首块及工具 Logo。体检检测到一个系统监听，未操作任何服务。设备指针悬停仍待手验，窗口停在体检页。仅本机换装。

## 工作台接线、统计与工具链 · Build 43

- [工作台浅色](output/native-layout-install-20261201/workbench-light.png) · [暗色](output/native-layout-install-20261201/workbench-dark.png) · [窄窗](output/native-layout-install-20261201/workbench-compact.png)。隔离实窗口确认接线、待处理分列，点「开发服务」仅保留两项。四张活动卡共用 690pt 阈值和等宽公式；200 个项目工作台聚合约 4.0ms（样本）。
- [端口拓扑](output/native-layout-install-20261201/ports-dark.png) · [窄版](output/native-layout-install-20261201/ports-compact.png)。[两个回环监听](output/native-layout-install-20261201/fixture-listeners.json)均实测 HTTP 和 PID，体检实窗分别显示所属项目和「外部监听」。未确认停止；[隔离清理](output/native-layout-install-20261201/fixture-cleanup.json)只退出测试副本与两个自建监听。
- 统计实窗核对 Agent、费用同排；三项目各一行，初始无右栏。点 Atlas 显示三条未归档会话，切 Birch 显示两条，切到 30 天保留 Birch、可关闭。统计总数另含一条归档，未进入右栏。[严格回归](output/native-layout-install-20261201/strict-final.log) 486 通过、1 项既有交互压测跳过、0 失败。离屏 AX 无窗口树时不用于自动回归，保留数据及宽度测试，用实际窗口验证交互。
- [换装](output/native-layout-install-20261201/installed.json)核对已验的 arm64 候选与已安装包一致，含 158 个资源和三个 App Intents。本机主窗已打开；Swift、Xcode、pnpm、Docker 及 DeepSeek Harness `0.2.2-rc.5` 实读成功。[Build 42 回退包](output/native-layout-install-20261201/FizzDeck-0.9.9.9-build42-rollback.zip)已验证。只换装本机，使用构建时版本覆盖，未提交、推送或公开发布。

## 归档统计与工作台周摘要 · 2026-12-01

- 隔离实窗以真实临时 Git 仓库核对：Cedar 3 次提交／2 次对话，Maple 2／1，Birch 1／0。点 Cedar 行进入「进度」；只有归档活动的 Granite 未出现在工作台周卡片。[浅色窄版预览](output/archive-workbench/workbench-en-light.png) · [深色宽版预览](output/archive-workbench/workbench-zh-dark.png)。
- 同一实窗，近 7 天合计 5 次、6,006,000 Tokens，全部历史 6 次、56,006,000 Tokens；明细和「对话」页都是 3 条未归档记录。用归档专属语句搜索得 0 条，未归档对照检索得 2 条。实时加入一份归档后，近 7 天增至 6 次、6,506,000 Tokens；[增量验收](output/archive-workbench-20261201/incremental.json)记录原会话缓存未动，归档缓存无正文。
- [严格全量](output/archive-workbench-20261201/strict-final.log) 482 通过、1 项既有交互压测跳过；归档条数提示的[最终专项](output/archive-workbench-20261201/final-label-tests.log) 34 通过。归档测试覆盖大日志中段用量、修改时间与活动时间不一致、去重、精确目录匹配及独立监听。200 个项目的工作台周统计为 4.1 ms（测试样本）。[最终实窗与清理](output/archive-workbench-20261201/native-final.json)核实「含 3 次 Codex 归档」和重启后复用缓存；[本地候选](output/archive-workbench-20261201/candidate/FizzDeck.app)未替换已安装版本。

## 菜单栏 Logo 与快捷卡片 · 2026-12-01

- 实拍系统菜单栏：[浅色 Logo + 1](output/menu-bar-20261201/logo-light.png) · [深色 Logo](output/menu-bar-20261201/logo-dark.png)。对应状态项宽度为 45pt 和 33pt，一律高 24pt。深色空态的待处理数为零。
- 在隔离 App 的原生预览弹层中，用本地样本验证「接着做」「需要你看一下」「开发服务」「复盘」四个入口及「检查更新 → 关于」。弹层根不要设置 `accessibilityIdentifier`，否则子按钮的独立标识会被覆盖。系统状态项的展开未通过自动操作复验；面板外观及跳转来自同一生产视图的原生预览。
- [严格全量](output/menu-bar-20261201/strict-complete.log) 476 通过、1 项既有压测跳过、0 失败。[本地候选](output/menu-bar-20261201/candidate/FizzDeck.app)已构建，[隔离副本](output/menu-bar-20261201/cleanup.json)已退出并清理。安装中的 Build 42 可执行文件校验值和本机换装记录一致。

## 复盘六色和模型标价 · Build 42

- 隔离 App 读入 98 条测试会话，30 天内 83 条。1320pt 深色简中、1320／1160pt 浅色英文核对星期分布、收窄后的活动摘要、Agent 堆叠周趋势及三组排行。Agent 切提问、项目切提问、模型切 Tokens，其他卡保留各自指标；周轴显示柱所属的周一。测试数据和 App 配置独立，未触碰真实会话数据。
- [严格 Swift 全量](output/recap-palette-20261201/strict-full.log)：477 项，476 通过、1 项既有交互压测跳过、0 失败。新增测试覆盖跨本地周界、缺失轮次、各排行排序、确切模型估价、来源 $0、旧估价不重读会话和未知档位。源码默认版本升为 `0.9.9.9 / 42`；[Release 优化构建](output/local-v0.9.9.9/build/FizzDeck.app)与隔离预览的业务代码一致。
- [本机安装校验](output/local-v0.9.9.9/installed.json)记录新进程、主窗口、原配置和已验证的 [Build 41 回退包](output/local-v0.9.9.9/FizzDeck-0.9.9.8-build41-rollback.zip)。本机版不打发布标签，公开下载与官网仍为 Build 41。
- 归档评估：本机 71 个 Codex 归档文件约 965 MB，现有解析最多读约 316 MB，未做冷扫描基准。先做单独的统计索引与去重验证，再纳入历史汇总。

## v0.9.9.8 / Build 41 · 公开发版、本机换装与官网部署

- [标签打包](https://github.com/CClishan/Fizzdeck/actions/runs/46469549204)使用 `70b435b`。中英文 [严格测试](output/release-v0.9.9.8/strict-test-zh.log)各 468 通过、1 跳过、0 失败。[公开 DMG](https://github.com/CClishan/Fizzdeck/releases/download/v0.9.9.8/FizzDeck-0.9.9.8-arm64.dmg)与草稿字节一致；[下载核验](output/release-v0.9.9.8/publish/public-verification.json)通过。
- [本机换装](output/release-v0.9.9.8/publish/installed.json)确认 Build 41 主窗口、安装路径和保存的项目配置。[回退包](output/release-v0.9.9.8/publish/FizzDeck-0.9.9.7-build40-rollback.zip)已留存。
- [官网生产记录](output/release-v0.9.9.8/publish/site-deployment.json)指向 `701c1aa`。中英文各在 320、390、1440 像素验证跳转、复制和下载链接；无页面错误或横向溢出。线上 Landing HTML SHA-256 `4901e8c010eecaf27ed0ec9cbb0c3ce34a8edb2af140bcf070d539fc31911cd8`。[线上浏览器结果](output/release-v0.9.9.8/publish/live-site-verified.json)。

## 项目详情与端口顺延 · Build 41

- [深色进度](output/project-detail-20261201/qa/dark-progress.jpg)实窗确认重复会话已去掉，时间线行仅显示标题、时间和关键指标，原请求移入右侧。[浅色运行](output/project-detail-20261201/qa/light-run.jpg)核对右栏日志折行；[收窄后的版本页](output/project-detail-20261201/qa/light-version-narrow.jpg)在 1160pt 宽保留左侧文件列表和右侧保存表单。试跑构建成功，结果回到左侧；Diff 的增删和暂存按钮在右侧。[原生检查](output/project-detail-20261201/qa/native-check.json)。
- 两个临时 Vite 项目均显式配置 `55173`。实窗把第二个分到 `55174`，两地址分别返回各自页面，配置未改。停止确认仅显示 `55174` 的 PID。[HTTP 实测](output/project-detail-20261201/qa/live-ports.json) · [严格 Swift 测试](output/project-detail-20261201/qa/strict-final.log)：468 通过、1 项既有压测跳过、0 失败；并发启动与单独停止回归通过。
- [0.9.9.8 / Build 41 本地候选](output/project-detail-20261201/candidate/FizzDeck.app)已构建并运行验证。测试窗口和监听已退出；发行和换装以本页上方的公开版本记录为准。

## MCP 官网文档 · 2026-12-01

- [本地 Landing](http://127.0.0.1:4357/fizzdeck) · [中文文档](http://127.0.0.1:4357/fizzdeck/docs/mcp) · [English docs](http://127.0.0.1:4357/fizzdeck/docs/mcp/en)。Next 生产构建生成两个静态页面；TypeScript 与文档 ESLint 通过。
- [浏览器验收](output/mcp-landing-20261201/verification.json)：两种语言各在 1440、390、320 像素核验入口、目录、两种配置复制、返回 Landing，无横向溢出或控制台错误。另验证复制被拒时可手动选中，以及禁用 JavaScript 时可读文档。预览的 Landing HTML 和 7 项资源与 Vite 产物逐字节一致。
- [桌面文档](output/mcp-landing-20261201/docs-zh-1440.png) · [手机连接指南](output/mcp-landing-20261201/connect-zh-390.png) · [手机 Landing](output/mcp-landing-20261201/landing-zh-390.png)。此节记录本地预览；上线证据见上方公开版本记录。

## v0.9.9.7 / Build 40 · Agent 上下文

- [中文严格全量](output/release-v0.9.9.7/strict-test-zh.log) · [英文严格全量](output/release-v0.9.9.7/strict-test-en.log)：各 466 项通过、1 项既有交互压测跳过、0 失败。新增验证项目归属、原文与文档范围、单独授权及旧副本拒读。
- [官方 MCP SDK](output/release-v0.9.9.7/mcp-verified.json)枚举六个工具及两个已授权项目，拒绝未授权子项目；按 22 页重组含 Unicode 的 Codex 原文，核对 Claude Code 文本和项目记忆正文。原生文件选择器只加入所选文件，未自动共享其他项目资料。两项目枚举在本机隔离样本平均约 0.85 ms。
- [原文撤销](output/release-v0.9.9.7/raw-revoked.json)不会影响记忆；[记忆移除](output/release-v0.9.9.7/scopes-revoked.json)不会关闭摘要。已连接客户端无需重启，下一次调用即拒绝，旧副本已删除。
- [本机 Release 预检](output/release-v0.9.9.7/local-preflight.json)通过。正式版本使用 [GitHub 标签 CI](https://github.com/CClishan/Fizzdeck/actions/runs/46449453575) 的草稿产物；[草稿验包](output/release-v0.9.9.7/publish/verified-draft.json)与[公开下载](output/release-v0.9.9.7/publish/public-verification.json)的 DMG、校验文件一致。GitHub Latest 为 [v0.9.9.7](https://github.com/CClishan/Fizzdeck/releases/tag/v0.9.9.7)。
- [换装](output/release-v0.9.9.7/publish/installed.json)从 Build 37 到 40，校对运行路径、主窗口、设置及 Agent 授权。[Build 37 回退包](output/release-v0.9.9.7/publish/FizzDeck-0.9.9.4-build37-rollback.zip)已验证；[隔离清理](output/release-v0.9.9.7/fixture-cleanup.json)确认测试文档原件未因移除共享而被删除。

## Agent 项目上下文 · Build 39 本地候选

- [严格构建和回归](output/agent-context-20261130/swift-test-final.log)：463 项，462 通过、1 项既有桌面压测跳过、0 失败。新增验证精确根路径、同路径换目录、撤销与重授、记录上限、脱敏与项目归属、未连接对话索引仍为空。
- 原生隔离窗口看到开关默认关闭；启用后可见 Codex 命令、Claude Desktop 配置和可复制的物理根路径。关闭开关后，[已经连接的客户端](output/agent-context-20261130/revocation-verified.json)下一次查询即收到 `not_authorized`，该授权的快照被删除。
- [官方 MCP SDK 验收](output/agent-context-20261130/stdio-verified.json)：`2025-11-25` 握手、工具枚举和三个只读调用通过。授权项目有 127 条真实解析的测试会话，快照保留 120 条（约 33 KB）；核对时间与工具筛选、同一会话稳定引用、中英文检索、短报错、相对文件名和另一个项目被拒绝。真实回环监听返回端口已开且 App 未跟踪该进程；项目卡含 Git 改动、体检发现和版本保护基线。12 次状态调用中位数约 1.1 ms（本机隔离样本）。
- [过期、缺失与旧协议](output/agent-context-20261130/freshness-verified.json)：在没有 App 进程的独立数据目录下用 `2024-11-05` 查询，校对过期索引、Git、体检和端口；部分体检、未连接索引和过期标记的口径独立；坏帧与超长帧后仍可继续 stdio 查询。[候选包核对](output/agent-context-20261130/candidate.json) · [隔离清理](output/agent-context-20261130/cleanup.json)。

## 项目进度与会话统一 · Build 38 本地候选

- 深色下，Cedar Atlas 无缓存，首块显示最新对话的最后一条消息，后两条近期记录各显示一次。点首块后右栏读到对应的 `private-alias` 会话，使用 Codex Agent 标识；Claude 和已知 GPT、DeepSeek 模型在时间线与全部会话中也使用各自标识。浅色下，Birch Grove 的本地 AI 缓存显示标题、下一步建议与重新生成入口；测试未调用 AI 提供方。
- 项目活动验证 14/30 天切换、橙色费用与紫色提交两列、未计价菱形和逐日读数。最终包的 30 天样本，11 月 1 日的悬停提示分别为 `~$0.33` 和 `1 次提交`。全局用量统计验证四种指标色与高用量会话的品牌图标。
- [严格编译及全量回归](output/project-progress-20261130/final-regression.log)：458 项中 457 通过、1 项既有交互压测跳过。真实回环监听确认第二个项目未执行启动命令，原监听进程仍然运行。[候选核验](output/project-progress-20261130/candidate.json) · [六个新增标识的上游和摘要](output/project-progress-20261130/agent-assets.json) · [隔离清理](output/project-progress-20261130/cleanup.json)。本机安装仍是 Build 37。

## v0.9.9.4 / Build 37 深浅配色、复盘与本机换装 · 2026-11-30

- 1320pt 主窗口和 720pt 设置窗口的浅暗实测：设置的原生菜单完整显示选项，切换外观即重绘色阶；对话页的四个筛选可读，工具选择把 97 条样本缩到 3 条。复盘在 7 天和 30 天周期正确重排；从 11 月 30 日的趋势点按左方向键到 11 月 29 日，读数随之更新。完整热力图切到 12 个月，点击圆点进入带提交日期筛选的项目库。
- [严格构建和全量测试](output/local-v0.9.9.4/strict-test.log)：455 通过、1 项既有交互压测跳过、0 失败。[隔离清理](output/local-v0.9.9.4/preview-cleanup.json)确认旧预览进程和临时包均已移除。
- [本机 DMG](output/local-v0.9.9.4/install/FizzDeck-0.9.9.4-arm64.dmg)为 8,850,070 字节、arm64、ad-hoc 签名；[只读验包](output/local-v0.9.9.4/install/verified-package.json)核对 DMG 校验和、包内资源、签名完整性和版本。[换装记录](output/local-v0.9.9.4/install/installed.json)确认新主窗口和可执行文件，[数据对照](output/local-v0.9.9.4/install/state-preservation.json)确认两份持久化文件与外观偏好未改，[Build 36 回退包](output/local-v0.9.9.4/install/FizzDeck-0.9.9.3-build36-rollback.zip)已备份并校验。

## v0.9.9.3 / Build 36 品牌与设置 · 2026-11-30

- [浅色设置实窗](output/branding-v0.9.9.3/settings-light/general-window.png) · [深色设置](output/branding-v0.9.9.3/settings-dark/general.png) · [深色关于](output/branding-v0.9.9.3/settings-dark/about.png)。浅色四页、深色通用和关于通过原生窗口验收，并确认 26 枚 SVG 在 SwiftPM 内均可解码。[简中全量](output/branding-v0.9.9.3/standard-zh.log)和[英文全量](output/branding-v0.9.9.3/standard-en.log)各 454 项通过、1 项既有压测跳过、0 失败。
- [1440px 中文 Landing](output/branding-v0.9.9.3/landing-zh-1440.png) · [390px 英文 Landing](output/branding-v0.9.9.3/landing-en-390.png) · [本地官网导出校验](output/branding-v0.9.9.3/site-export.json)。已核对首屏、滚动导航、页脚及深浅 favicon，无溢出或页面错误。
- [应用系统图标](output/branding-v0.9.9.3/installed-icon.png)来自已安装 App。[包内资源及签名核验](output/branding-v0.9.9.3/install/verified-package.json) · [本机换装](output/branding-v0.9.9.3/install/installed.json) · [Build 35 回退包](output/branding-v0.9.9.3/install/FizzDeck-0.9.9.2-build35-rollback.zip)。

## v0.9.9.2 / Build 35 深炭灰与本机换装 · 2026-11-30

- [1320pt 深色原生窗口](output/local-v0.9.9.2/1320-native/doctor-window.png)实测页底 RGB `(27, 27, 27)`、卡片 RGB `(37, 37, 37)`。同一行的两张卡宽度一致。[像素核对](output/local-v0.9.9.2/render-verification.json)
- [严格并发构建](output/local-v0.9.9.2/visual-build.log)无诊断；[简中](output/local-v0.9.9.2/standard-zh.log)和[英文](output/local-v0.9.9.2/standard-en.log)各 454 通过、1 项既有规模压测跳过、0 失败。
- [安装包核验](output/local-v0.9.9.2/install/verified-package.json)与[本机换装记录](output/local-v0.9.9.2/install/installed.json)。`/Applications/FizzDeck.app` 已启动 Build 35，实装二进制与 DMG 一致。已核对 [Build 34 回退包](output/local-v0.9.9.2/install/FizzDeck-0.9.9.1-build34-rollback.zip)中的旧版及二进制校验和。

## 深浅外观、体检和工作台 · 2026-11-30

- [1000pt 浅色简中体检](output/appearance-doctor-20261130/1000-native/doctor-window.png) · [1320pt 深色英文体检](output/appearance-doctor-20261130/1320-native/doctor-window.png)。两档核对等宽卡片、三列光栅、GPU 实读和工具 Logo。修正浅色失焦按钮的浅字浅底问题。[成像宽度及字色对比度](output/appearance-doctor-20261130/render-verification.json)
- [工作台所有类别](output/appearance-doctor-20261130/1320-native/workbench-window.png) · [开发服务筛选](output/appearance-doctor-20261130/1320-native/services.png) · [云端更新筛选](output/appearance-doctor-20261130/1320-native/updates.png) · [跳转到项目版本页](output/appearance-doctor-20261130/1320-native/routed-version.png)。隔离项目的两个服务保留端口及操作入口；切到云端更新只留下匹配的项目。
- [严格构建](output/appearance-doctor-20261130/strict-build.log)无诊断；[中文](output/appearance-doctor-20261130/standard-zh.log)和[英文](output/appearance-doctor-20261130/standard-en.log)各 454 通过、1 项既有交互规模压测跳过、0 失败。[包内资源核对](output/appearance-doctor-20261130/bundle-verification.json)确认有工具图标和许可、无外接字体；已安装的可执行文件与上一轮哈希相同。

## v0.9.9.1 / Build 34 项目详情与本机安装 · 2026-11-30

- 隔离原生窗口：1000pt 浅色简中与 1320pt 深色英文走通四页、会话列表模式、四类右栏打开及切页／关闭，读取实际临时 Git diff 和 README 正文。[进度](output/project-bento-20261130/1320-native/progress.png) · [运行](output/project-bento-20261130/1320-native/run.png) · [版本](output/project-bento-20261130/1000-native/version.png) · [项目信息及文档](output/project-bento-20261130/1320-native/info-inspector.png) · [窄窗日志](output/project-bento-20261130/1000-native/xctest.log) · [宽窗日志](output/project-bento-20261130/1320-native/xctest.log)。未对实际项目执行启动、提交、推送或还原。
- [严格构建](output/project-bento-20261130/strict-build.log)无诊断；[中文](output/project-bento-20261130/standard-zh.log)和[英文](output/project-bento-20261130/standard-en.log)各 458 项，457 通过、1 项既有图形压测跳过、0 失败。修复 Diff 滚动后，[专项 46 项](output/project-bento-20261130/focused-en.log)及[实际窗口正文识别](output/project-bento-20261130/1320-diff/xctest.log)通过。[最终 Diff](output/project-bento-20261130/1320-diff/diff-window.png)。`git diff --check` 通过。
- [安装包核验](output/project-bento-20261130/install/verified-package.json)：8,376,160 字节、arm64、ad-hoc 签名，无 Team ID，未公证。安装包与换装后的可执行文件哈希一致。[最终启动与换装记录](output/project-bento-20261130/install/installed.json) · [Build 33 回退包](output/project-bento-20261130/install/FizzDeck-0.9.9-build33-rollback.zip)。本地安装，不是公开发布。

## v0.9.9.1 / Build 34 体检与复盘 · 2026-11-30

- 隔离原生窗口：[浅色体检](output/doctor-recap-20261130/1000-native/doctor.png) · [1000pt 依赖详情](output/doctor-recap-20261130/1000-native/cleanup-inspector.png) · [1320pt 深色构建缓存](output/doctor-recap-20261130/1320-native/build-inspector.png) · [核心检查](output/doctor-recap-20261130/1320-native/check-inspector.png)。实测开关两类清理和核心项，目录不串类；另用临时实物验证选中依赖的移除不影响同项目的 `.next`、`dist` 或另一项目的依赖。
- [开发监听](output/doctor-recap-20261130/1320-native/listeners.png)使用两个独立的本机监听进程；只验证端口与展示。[提交热力图](output/doctor-recap-20261130/1320-native/workbench.png)来自临时 Git 仓库。[复盘](output/doctor-recap-20261130/1000-native/recap.png)使用隔离记录，小时分布另测了时区、重复的夏令时小时及未来记录排除。
- [严格构建](output/doctor-recap-20261130/strict-build.log)无诊断；[中](output/doctor-recap-20261130/standard-zh.log)、[英](output/doctor-recap-20261130/standard-en.log)全量各 458 项、457 通过、1 项既有图形压测跳过、0 失败。验收未执行真实清理或停止用户进程。[窄窗](output/doctor-recap-20261130/1000-native/xctest.log) · [宽窗](output/doctor-recap-20261130/1320-native/xctest.log)。

## v0.9.9 / Build 33 发布与本机安装 · 2026-11-30

- 发布树的 285 个原生源码和资源与验收指纹一致。[空缓存严格构建](output/release-v0.9.9/strict-build.log)零诊断，[简中](output/release-v0.9.9/test-zh.log)和[英文](output/release-v0.9.9/test-en.log)各 454/454。千项目、万条会话样本的表格滚动分别为 59.7 / 59.8 FPS；测试用独立目录已清理。
- [源码 CI](https://github.com/CClishan/Fizzdeck/actions/runs/46363709446)与[标签打包](https://github.com/CClishan/Fizzdeck/actions/runs/46364286670)通过。[公开 DMG](output/release-v0.9.9/publish/public-verification.json)与[本机安装来源](output/release-v0.9.9/publish/installed.json)的 SHA-256 一致。Build 33 从 `/Applications/FizzDeck.app` 启动，主窗口已打开。Build 32 保留回退压缩包，临时安装副本已清理。
- [Landing 构建对照](output/release-v0.9.9/publish/landing-unchanged.json)与既有产物逐字节一致。没有部署官网。四张未跟踪的旧素材原样保留。

## 深色字色与会话模型标识 · 2026-11-30

- [深色工作台修改前](output/model-marks-20261130/1320-before-dark/workbench-offscreen.png)和[最终离屏图](output/model-marks-20261130/1320-final-render-dark-ax/workbench.png)可对照侧栏、继续会话、接力卡和热力图分段的字色。[修复后实窗](output/model-marks-20261130/1320-after-dark/workbench.png)也验证了字色；最终 PNG 版因桌面锁屏，改用原生视图离屏验证。
- [1320pt 深色详情](output/model-marks-20261130/1320-final-render-dark-ax/inspector.png)和[1000pt 浅色详情](output/model-marks-20261130/1000-final-render-light-ax/inspector.png)均可看到 OpenAI、Claude、Gemini 等标识，未知模型仍显示对话图标。隔离样本有 2,781 总 Tokens 和 1,175 缓存读取；右栏只保留总量、输入、输出和费用。[深色](output/model-marks-20261130/1320-final-render-dark-ax/statistics.png)及[浅色用量统计](output/model-marks-20261130/1000-final-render-light-ax/statistics.png)的汇总标题均为 `Tokens`。
- [严格构建](output/model-marks-20261130/strict-build.log)通过；[全量测试](output/model-marks-20261130/swift-test.log) 453 通过、1 项既有压测跳过、0 失败。12 枚图标哈希和许可证均在[测试包](output/model-marks-20261130/packaged-assets.json)中核对。已清理隔离目录，安装中的 `0.9.8 / Build 32` 哈希与原记录一致。[清理记录](output/model-marks-20261130/cleanup.json)

## 原生细描边与卡片布局 · 2026-11-30

- [会话窄窗](output/native-chrome-20261130/1000-light-render/inspector.png) · [会话宽窗](output/native-chrome-20261130/1320-dark-render/inspector.png) · [右侧文件名](output/native-chrome-20261130/1000-light-render/detail-files.png)。两档通过打开、切换、关闭和跳转项目，收起前后列表均停在 288pt；详情图可核对键值对齐及 `.v2.4.1.css` 尾缀。
- [工作台与热力图并排](output/native-chrome-20261130/1320-dark-panels/workbench.png) · [窄窗复盘](output/native-chrome-20261130/1000-light-panels/recap.png) · [首次发现](output/native-chrome-20261130/1000-light-panels/first-run.png)。热力图使用临时仓库的真实 Git 提交。1000pt 时两张工作台卡片改为上下。
- [运行双列](output/native-chrome-20261130/1320-dark-panels/project-run.png) · [Git 双列](output/native-chrome-20261130/1320-dark-panels/project-git.png) · [预留 Inspector 后的运行页](output/native-chrome-20261130/1320-dark-panels/project-run-inspector-width.png)。两档分别验证单列、双列及剩余正文宽度；这里单独渲染了项目页签。宽、窄布局有[坐标](output/native-chrome-20261130/1320-dark-panels/cards.json)和[坐标](output/native-chrome-20261130/1000-light-panels/cards.json)可查。
- [原生严格构建](output/native-chrome-20261130/strict-build.log)无诊断。[全量回归](output/native-chrome-20261130/swift-test.log) 451 通过、1 项既有交互压测跳过、0 失败。前台交互因锁屏未复查。[隔离清理](output/native-chrome-20261130/cleanup.json)。

## 对话详情外框与列表 · 2026-11-30

- [浅色窄窗](output/conversations-frame-20261130/1000-light-verified/inspector.png)和[深色宽窗](output/conversations-frame-20261130/1320-dark-verified/inspector.png)共用背景，外框四边可见。开合时保留列表滚动位置，焦点线不伸进两栏之间的空隙。[浅色交互](output/conversations-frame-20261130/1000-light-verified/interactions.json) · [深色交互](output/conversations-frame-20261130/1320-dark-verified/interactions.json) · [隔离清理](output/conversations-frame-20261130/cleanup.json)。
- [严格构建](output/conversations-frame-20261130/native-qa-build.log)无诊断，[全量回归](output/conversations-frame-20261130/swift-test-complete.log) 452 通过、1 跳过、0 失败。

## 对话右侧详情与文案 · 2026-11-30

- 1000pt 浅色中文和 1320pt 深色英文在 300 条隔离会话上通过。详情宽 336pt，关闭后保留左侧滚动位置。搜索排除当前会话后关闭详情，高用量会话复用详情入口，项目跳转匹配选中会话。[窄窗交互](output/conversations-inspector-20261130/1000-final/interactions.json) · [宽窗交互](output/conversations-inspector-20261130/1320-final/interactions.json)。
- 完成原生、网页版和现行文档的文案检查。网页版在临时目录构建通过，`server.mjs` 语法检查通过。官网与演示未改。实窗使用的临时构建已[清理](output/conversations-inspector-20261130/cleanup.json)。
- [严格构建](output/conversations-inspector-20261130/strict-final.log)无诊断，[全量测试](output/conversations-inspector-20261130/swift-test-final.log) 452 通过、1 跳过、0 失败。

## 对话统计与列表性能 · 2026-11-30

- 最近列表改用紧凑行和按需排版；新增可共用筛选的用量统计页。定向覆盖本机日期边界、费用和用量缺失、符号链接归属，以及范围内全文搜索先筛选后限额。
- 1000pt 和 1320pt 已实拍两页；1000pt 验证行详情展开、由模型排行回到模型筛选，搜索一条会话并清除搜索。分别保存[筛选](output/conversations-20261130/perf/new/1000-interactions/model-scoped.png)、[命中](output/conversations-20261130/perf/new/1000-interactions/search.png)和[清除后](output/conversations-20261130/perf/new/1000-interactions/search-cleared.png)的窗体截图。
- [同样本对照](output/conversations-20261130/perf/RESULTS.md)：首三行等待减少 81%–83%，模拟滚动主线程最长间隔降至约 32ms。旧版每档三轮取中位数，最终版每档一轮。[临时窗口与构建目录](output/conversations-20261130/perf/isolation.json)已清理。
- 最终[严格构建](output/conversations-20261130/strict-build-final.log)无诊断，[全量测试](output/conversations-20261130/swift-test-final.log) 452 通过、1 跳过、0 失败。已安装 `0.9.8 / 31` 的可执行文件 SHA-256 与安装记录吻合。

## 本机界面修订 · 2026-11-30

- 项目页头、设置重复行和浅色页底已修复。1000 / 1320pt 各走通四个页签及右侧服务详情，标题和关闭钮都在工具栏下方。进度页下滚约 250pt 后返回顶部。[实窗与滚轮记录](output/native-layout-20261130/final-layout-proof.json)
- 首次发现实机识别 Mac mini（Apple M6），取消勾选后相应节点消失；对三个临时 Git 项目完成真实扫描，逐一核对三组目录与项目分支。[发现结果实拍](output/native-layout-20261130/discovery-verified.png)
- [全量测试](output/native-layout-20261130/swift-test.log) 445 通过、1 跳过、0 失败。临时 App 已退出并清理，没有更新系统安装。

## v0.9.6 / v0.9.7 / v0.9.8 本地候选 · 2026-11-29

- `0.9.6 / 29` 已实现首次发现、流式目录图、多选筛选、按目录恢复、原子入库和可选权限。`0.9.7 / 30` 已实现紧凑指标带、构成条、按项目堆叠趋势、图内选择、会话明细、扫描报告／工作台／项目库密度，以及系统字体与 Obel Mono 的分工。公开版仍是 `0.9.5 / 28`。
- 最新修复把“已读取位置”改为以实际目录读取成功为准：空目录算已读取，整个拒绝的目录不算。发现专项 **15/15** 通过；Build 30 专项 **55/55**，全量 **441 项、0 失败**，仅既有的交互式图形压测跳过。严格并发构建均无诊断。
- [Build 29 候选](output/release-v0.9.6/candidate-r4/FizzDeck.app) · [构建日志](output/release-v0.9.6/strict-build-r4.log) · [发现测试](output/release-v0.9.6/discovery-tests-r4.log) · [源码包](output/release-v0.9.6/macos-source.tar.gz) · [补丁](output/release-v0.9.6/review.patch)
- [Build 30 候选](output/release-v0.9.7/candidate-final-r2/FizzDeck.app) · [构建日志](output/release-v0.9.7/strict-build-final-r2.log) · [专项测试](output/release-v0.9.7/targeted-tests-final-r2.log) · [全量测试](output/release-v0.9.7/swift-test-final-r2.log) · [源码包](output/release-v0.9.7/macos-source.tar.gz) · [完整补丁](output/release-v0.9.7/review.patch) · [仅 Build 30 补丁](output/release-v0.9.7/review-build30.patch)
- 两份源码包 SHA-256 均为 `3bd958ca278705953e95ecee4eefa30335db7773a40af88e5d190cef9587c82e`。完整补丁和 Build 29＋30 拆分补丁都在 `HEAD` 的临时副本上重放，并逐字节匹配 337 个 `macos/` 文件。
- [Build 29 首启验收副本](output/release-v0.9.6/native-r4)与 [Build 30 信息页验收副本](output/release-v0.9.7/native-final-r2)已生成，均带独立 Bundle ID、临时 home、文件沙箱和 AppKit 窗口观察器。桌面当前锁定；实窗像素、浅暗、中英、键盘和交互走查尚未完成。
- `0.9.8 / 31` 将项目详情改为原生右侧 Inspector：主页面保留大卡片和数据，点击会话、文件、分支、提交、标记、服务或文档后再集中到操作区。宽度为 300–380pt、默认 336pt；1000pt 时项目头自动换行，切换项目或页签会清空操作区。
- Build 31 严格并发构建无诊断；全量 **444 项、443 通过、0 失败、1 项既有交互式规模压测跳过**。候选二进制与当前严格构建 SHA-256 一致。1000pt 浅色中文运行页最终版实拍已通过主内容、336pt 操作区、日志与服务操作的组合检查。
- [候选](output/release-v0.9.8/candidate/FizzDeck.app) · [构建日志](output/release-v0.9.8/strict-build.log) · [全量测试](output/release-v0.9.8/swift-test.log) · [源码包](output/release-v0.9.8/macos-source.tar.gz) · [完整补丁](output/release-v0.9.8/review.patch) · [仅 Build 31 补丁](output/release-v0.9.8/review-build31.patch) · [审核索引](output/release-v0.9.8/REVIEW.md)。源码包 SHA-256 为 `8e510fb084bb107562f94ea854662c0696e9cb612ec464570b2a6c1c2004ae56`。
- Build 31 的 `native-r2` 使用 5 个真实临时 Git 项目、15 条本地会话、独立 Bundle ID、临时 home、文件沙箱和窗口观察器。当前完成 1000pt 浅色中文运行页实拍；桌面锁屏期间，1320pt、暗色、英文、其余详情路径、键盘焦点和 Reduce Motion 尚未完成。

## v0.9.5 / Build 28 · 2026-11-29

- 独立复盘、单层分享、项目库玻璃批量岛、周历和侧栏 Peek 已实现。工作树与包含 agy 玻璃对比度调整的验收包一致。[审核索引](output/release-v0.9.5/REVIEW.md) · [发行说明](docs/releases/v0.9.5.md) · [相对 Build 27 的补丁](output/release-v0.9.5/review.patch)。
- 严格构建零诊断；简中、英文各 434/434，无跳过，千行表格 60.2 / 60.0 FPS。核对两种窗宽、浅暗、中英共 40 张原图，仅补拍一张复盘无遮挡图；另有两张前台指针触发实拍。隔离进程均已退出。
- 已合并 Build 27 随 Build 28 分发。[正式 Release](https://github.com/CClishan/Fizzdeck/releases/tag/v0.9.5)已设为 Latest，标签指向 `d5e2a0b`；[主分支 CI](https://github.com/CClishan/Fizzdeck/actions/runs/46232841722)和[标签打包](https://github.com/CClishan/Fizzdeck/actions/runs/46232903372)均通过。[公开 DMG 与 `.sha256`](output/release-v0.9.5/publish/public-verification.json)已匿名下载并校验。官网未部署。

## v0.9.4 / Build 27 · 2026-11-29

- 本地源码、[双语说明](docs/releases/v0.9.4.md)、[审核索引](output/release-v0.9.4/REVIEW.md)已备好。
- 严格并发构建无警告、无错误。解锁后，[简中](output/release-v0.9.4/test-zh.log)与[英文](output/release-v0.9.4/test-en.log)全量各 418/418、无跳过，千行前台表格 60.1 / 60.0 FPS。已取得并看过工作台 8 张原图，复拍替换两张误进详情页的浅色中文图；原件留在隔离记录。

## Build 13–16 · 2026-11-27

| 范围 | 证据 |
|---|---|
| Build 13 | `macos/dist/candidates/v0.7.5-build13/` 同目录有 DMG、SHA-256 和独立原生源码快照；原版与开发工作树分别测试。 |
| Build 16 | [GitHub Release](https://github.com/CClishan/Fizzdeck/releases/tag/v0.8.0) 对应 `3b6a846`；公开 DMG 为 6,726,887 字节，SHA-256 `4f9334184d0596a8fbc20a46e7ab074bd9f40562007900111801079fe8cf58cf`。下载复核见 `output/release-v0.8.0/public-verification.json`。 |
| 原生界面 | `src/assets/native-075-{workbench,progress,version,doctor}.webp` 是隔离项目的真机截图。开发阶段另测了 14/30 天、周报同意/取消及首个基线。 |
| 事件体检与端口 | 见 [云端检查](docs/QUIET_FETCH.md)、SwiftPM 中的 WorkspaceWatcher、QuietGitFetch、PortConflict、ProjectTrial 测试。 |
| 键盘与系统动作 | `output/integration-qa-2026-11-27/keyboard-ax.txt` 为真机键盘记录。`output/shortcut-signing-2026-11-27/results.json` 记录开发签名后的三项成功执行、剪贴板还原及最终页签标题。VoiceOver 朗读待验。 |
| CI 与规模 | [PR 托管检查](https://github.com/CClishan/Fizzdeck/actions/runs/46004663046)与分支检查均通过，macOS 完成编译、测试及 App 组装，Ubuntu 完成网页和 Shell 检查。千项目万会话压测见[集成记录](docs/SYSTEM_INTEGRATION.md)。 |
| 官网 | [公网样机版](https://koroo.top/fizzdeck)已显示 v0.8.0，截图仍标 Build 13；页面与 9 个依赖一致，官网提交 `896e08d`。 |

最终测试数量、发布条件和仍需真机核对的项目以 [HANDOFF](HANDOFF.md) 顶部为准。

## v0.8.1 / Build 17 · 2026-11-28

Wave 1 已在本地完成。证据在 `output/wave-081/`：`strict-build.log`、`swift-test.log`、`bundle-version.txt`，以及隔离组件的浅/暗快照和实际布局尺寸。新增 9 项测试均通过。

## v0.8.2 / Build 18 · 2026-11-28

Wave 2 本地实现和复测完成，审核通过。严格并发构建无警告，308 项测试中 307 通过、1 项既有压测默认跳过，`git diff --check` 通过。新增 3 项测试。构建日志、版本号与隔离记录在 `output/wave-082/`；32 张主页面截图及弹窗、全文搜索、批量选择证据在 `output/wave-082/final-qa/`。首次 QA 重连的隔离异常、影响范围和加固后的复测结果见 [HANDOFF.md](HANDOFF.md)。本波未发布。

## v0.8.3 / Build 19 · 2026-11-28

并行工作区闭环与三处视觉微调完成，审核通过。严格并发构建无警告，327 项测试中 326 通过、1 项既有压测默认跳过，新增 19 项均通过。只在无远端的临时仓执行写操作，已核对真实配置、安装包和任务仓 Git 元数据。证据在 `output/wave-083/`：`strict-build.log`、`swift-test.log`、`bundle-version.txt`、`native/qa-observations.txt`、`native/fixture-verification.txt`、`isolation-verification.txt` 与本波 `review.patch`。

## v0.8.4 / Build 20 · 2026-11-28

三种接力卡和 Cursor / OpenCode 本地会话接入完成，已审核并放行下一波。严格并发构建无警告；344 项测试中 343 通过、1 项既有压测默认跳过，新增 17 项均通过。隔离原生验收覆盖接力卡三场景、预览及复制脱敏、双工具时间线与中文搜索、文件反查和增量更新；1,839 个受检路径零变化。证据见 `output/wave-084/` 中的构建与单测日志、`bundle-version.txt`、`native/qa-observations.txt`、`isolation-verification.txt` 与本波 `review.patch`。

## v0.8.5 / Build 21 · 2026-11-28

四周期跨 Agent 复盘、OpenCode 瞬时读失败兜底、横版浅暗 PNG 和官网四张新图已完成。两张匿名 PNG 在分享专项中均实测复制并还原剪贴板；v0.5.3 与 v0.8.0 隔离升级通过。官网候选通过 390px / 1440px 中英文走查，未部署。

键盘修正后严格并发构建 0 警告 / 0 错误，361 项中 360 通过、1 项既有压测跳过。已在 Build 21 实测工作台、侧栏、对话真实搜索、项目库、体检、设置、四个项目页签、Worktree 新建取消与接力卡三场景。[焦点和选中证据](output/wave-085/native/keyboard-qa/keyboard-ax.txt) · [隔离核对](output/wave-085/native/keyboard-qa/isolation-verification.txt)。早两次各观察到六项真实缓存相关路径变化，未归因到写入 PID；最终有进程内防护的复测 1,839 项零变化。一次接力卡预览动作误触复制，系统剪贴板先前内容未能恢复。详见[交接](HANDOFF.md#v085--build-21本地已审核)。

[仅 Wave 5 的补丁](output/wave-085/review.patch)已验贴并获本地审核放行。VoiceOver 实际朗读、未抽查的原生菜单路径、签名版系统快捷指令与公证在线更新链仍待验。

## v0.8.6 / Build 22 · 2026-11-28

Build 21 审核通过后按[完整基线](output/wave-086/baseline-verification.txt)推进。四层色彩预算、工作台两列行动区与全宽周历、按复盘周期统计的费用构成和小基数涨幅守门已落地。最终严格并发构建无诊断，全量 365/365 通过（含真实窗口规模压测，0 跳过）。[构建](output/wave-086/strict-build.log) · [测试](output/wave-086/swift-test-verified.log) · [仅 Wave 6 的补丁与验贴](output/wave-086/review-verification.txt)。

[真机结果](output/wave-086/native/QA.md)：1000pt / 1320pt 浅暗四组打开复盘后都保持原宽；工作台四张、复盘三张可审核，1000pt 暗色复盘还缺原图。最终受控区间 1,839 项零变化；整波快照保留一次六项缓存变化，[两个区间分列](output/wave-086/isolation-verification.txt)。同期其他图标、色值和分享卡改动已从[冻结候选](output/wave-086/build22-source.tar.gz)中分开，并原样保留在共享工作树。公开仍为 v0.8.0 / Build 16，本地候选待审核。

## Wave 087 · 真机视觉验收与补丁 · 2026-11-28

工作树视觉候选沿用 0.8.6 / 22。[独立 App](output/wave-087/preview/FizzDeck.app)和[原图索引](output/wave-087/native/QA.md)已就绪：四张工作台、四张复盘、四份从界面切换后复制的匿名分享 PNG。精修玻璃侧栏次级文字、匿名图例撞色和波峰贴边；另实测长侧栏滚动与预览 App 的直接启动。

[严格构建](output/wave-087/strict-build.log)无警告错误，[368 项全量测试](output/wave-087/swift-test.log)全部通过，无跳过。真实配置、安装包与 Git 等 [1,839 项前后相同](output/wave-087/isolation-verification.txt)，剪贴板按表示核对已还原，临时实例均已退出注销。

[独立补丁](output/wave-087/review.patch)以封存的 Build 22 为底；[完整源码回贴校验](output/wave-087/review-verification.txt)含文件内容、模式及 SHA-256。旧波的[1000pt 暗色复盘](output/wave-086-retake/README.md)由原 Build 22 单独补拍，两个封存件未改。仅本地待审核，未触及伴生 Web 或发布链。

## v0.9.0 / Build 23 · 已发布 · 2026-11-28

四字重字体注册及逐字符混排、四组窄宽浅暗实拍、长名称排版和四张官网实机图均已完成。严格构建无诊断，372/372 全过。独立官网构建和导出后，Chrome 1440 / 390 的中英文四组标题全部两行；首屏 114,922 字节。[审阅清单与原图](output/release-v0.9.0/REVIEW.md)。随后已按确认发布为 [GitHub Latest](https://github.com/CClishan/Fizzdeck/releases/tag/v0.9.0)；[官网提交 `ce5ff35`](https://github.com/CClishan/koroo-blog/commit/ce5ff35e174c25b6b277e79d5c9bb8d9e17d4953) 已上线，HTML 与九个依赖从公网逐字节核对。

## v0.9.1 / Build 24 · 本地审核通过

基于 `main`（`35103ee`）。项目库四组浅暗宽度组合共量了 24 个头图，全部 64pt。全局复盘和单项目战报各导出八张 1280 × 800 原图，另验关闭品牌角标。[实拍、原图与文件清单](output/release-v0.9.1/REVIEW.md) · [发行说明](docs/releases/v0.9.1.md)。

严格并发构建无诊断，381 项全过、无跳过。剪贴板的三种表示逐字节还原；隔离快照仅真实 `.repodeck` 根的时间变化，73 条事件无法归因到写入进程，详见[核对记录](output/release-v0.9.1/isolation-verification.json)。Build 24 未发布，公开版及官网仍为 Build 23。

## v0.9.2 / Build 25 · 本地审核通过

菜单栏遥控器、临期标记按项目提醒与两处中文数字排版均已完成。正式构建零警告错误，395/395 通过。菜单三种复制均脱敏，主窗口始终最小化；进度页固定、工作台按批忽略、重启后新标记继续提醒均在隔离实例实测。发现并修正了状态栏反复重排和旧标记路径别名漏报。[实拍、原文、隔离核对与本轮差异](output/release-v0.9.2/REVIEW.md) · [发行说明](docs/releases/v0.9.2.md)。本轮无发布；Build 25 已审核通过，未单独发布。

## v0.9.3 / Build 26 · 已发布

原生界面语言与 Git 术语模式可独立切换；完成两种窗口宽度的英文走查、中英四页前台实拍、匿名分享 PNG 和官网双语四态验收。干净严格构建无诊断，410 项测试全部通过，无跳过。官网展示图按语言选取，实际响应字节与源 WebP 一致。[审核索引](output/release-v0.9.3/REVIEW.md) · [发行说明](docs/releases/v0.9.3.md)。审核已确认；复盘日期、表头与官网搜索文案随正式版本更新。

[正式 Release](https://github.com/CClishan/Fizzdeck/releases/tag/v0.9.3) 已设为 Latest；公开 DMG 与 `.sha256` 已匿名下载核对。[官网提交 `12642ec`](https://github.com/CClishan/koroo-blog/commit/12642ec0f456dad7845d1e79c26a22769f8b5a10) 已部署，HTML 与全部 13 个依赖通过生产域名复验。
