# FizzDeck 交接文档

更新：2026-12-06。原生产品仓库 `CClishan/Fizzdeck`，官网仓库 `CClishan/koroo-blog`。请先区分本地构建、官网部署和 GitHub Latest。

## 原生端 · 欢迎页与工作台接入 Avatar Lab 小电视 · 2026-12-06 · 已发布 v0.9.19

- [DiscoveryScanLogo.swift](macos/Sources/FizzDeck/Views/DiscoveryScanLogo.swift) 从 SceneKit USDZ 小机器人改为 SwiftUI Canvas 原生小电视，几何、六套姿态、注视、呼吸、眨眼和点击弹跳对齐 [FizzAvatar.jsx](src/avatar/FizzAvatar.jsx)。保留原 `DiscoveryScanLogo` API，欢迎页 [FirstRunTopology.swift](macos/Sources/FizzDeck/Views/FirstRunTopology.swift) 与工作台 [WorkbenchActionMap.swift](macos/Sources/FizzDeck/Views/WorkbenchActionMap.swift) 自动接入，并沿用 [FizzMacNode.swift](macos/Sources/FizzDeck/Views/FizzMacNode.swift) 的 Mac 坐骑位与接触阴影。
- [FizzTheme.swift](macos/Sources/FizzDeck/Support/FizzTheme.swift) 新增 `FizzAvatarTheme`：机身 `#19191C`、奶油屏幕 `#FFFDF8 → #F7ECD5 → #E3D5B9`、眼睛 `#17171A`；紫色天线底座复用 `FizzMaterial.mascotAntenna` 的 `#6438FF`。
- 验证：`swift test --package-path macos` 通过 634 个、跳过 1 个、失败 0 个；`FIZZDECK_DIST_DIR=/tmp/fizz-avatar-dist macos/script/build_and_run.sh --build-only` 通过。隔离 `FIZZDECK_STATE_DIR` 实际启动后，欢迎页和工作台均显示小电视、奶油屏、双竖眼、天线球、紫色底座和接触阴影。渲染测试在内存里检查不透明像素与奶油屏颜色，不写 `/tmp`。
- 本机换装：`/Applications/FizzDeck.app` 已从 `0.9.18 / 58` 换成 `0.9.18 / 59`，主窗口从新路径启动并显示工作台小电视；真实 `~/.repodeck/` 未改。旧包回退于 [FizzDeck-0.9.18-build58-rollback.zip](output/local-avatar-tv-20261206/install/FizzDeck-0.9.18-build58-rollback.zip)（SHA-256 `a8fe68adbf5008b96b45d89d6d4671202720d4ea326798d6aa034c924590d819`），安装记录在同目录 `installed.json`。
- 发布准备：版本升到 `0.9.19 / 59`，README、macos/README、构建默认值和 [v0.9.19 发行说明](docs/releases/v0.9.19.md) 已同步。本地 `package_dmg.sh --skip-finder-layout` 预检包为 8,776,104 字节，SHA-256 `3116119db3faf0d5437deb36baced2b55fc39aa0431caa724750b7de7f3b5bf7`，`hdiutil verify`、`shasum -c` 和 `codesign --verify --deep --strict` 通过；ad-hoc 签名，无 Team ID。
- 发布：实现与版本提交 `5cc3cb8`，标签 `v0.9.19` 指向同一提交；[GitHub Release](https://github.com/CClishan/Fizzdeck/releases/tag/v0.9.19) 已设为 Latest，tag 工作流 [47650321681](https://github.com/CClishan/Fizzdeck/actions/runs/47650321681) 全绿。公开 DMG 为 9,128,829 字节，SHA-256 `b2876720db573c258cedcb2e72c70e1a9f5dbe3dc359b5b4315305771304ed71`；重新下载校验通过，包内为 `0.9.19 / 59`、`com.a003.fizzdeck`、ad-hoc 签名、无 Team ID、未公证。
- `Skipped:` 未做 Developer ID 签名或公证；官网未改；本机 `/Applications/FizzDeck.app` 仍是验收版 `0.9.18 / 59`，未切换到公开发布包；旧 mascot USDZ/PNG 资源保留未删。
- `Add when:` 需要替换应用内其他旧形象入口或清理旧资源时，再统一迁移。

## Avatar Lab 第九版 · 五形状真实 3D 与参考动效 · 2026-12-05 · 已发布 Web

- 形象库只保留小电视、章鱼和 `sphere / cloud / square / sparkle / clover` 五个 Grok 形状，共 7 个；电视和章鱼未改。快捷区同步为这 7 个，数量读取 `FORM_CATALOG.length`。
- [shape3d.js](src/avatar/shape3d.js) 按参考 `t4 / tQ` 重做几何：extrusion 的 `faceZ` 是真正的 halfDepth，`bevel` 单独计算；square 的 `faceZ 31.02 / bevel 18.93`，cloud 的 loft 为 `depth 61.43 / rh 0.72 / 16 层`。眼睛通过 `surfaceZFromOutline()` 和法线落座，不再套正面 2D 轮廓。
- [ShapeAvatar.jsx](src/avatar/ShapeAvatar.jsx) 每帧生成环、旋转、叉积求面法线，剔除 `nz <= 0` 的背面；可见面按 10 个亮度桶合并 path，再按平均深度从远到近绘制，同色细描边补面片缝。extrusion 正面只在 `matrix3[8] > 0.03` 时显示眼睛，没有永久置顶的正面轮廓。
- 眼睛由参考表情中轴生成：happy 是拱形、surprised 拉长竖线、calm 是填充椭圆，过渡 0.28s 且带 dip。extrusion 用 `front` seat；sphere / loft 逐点取曲面高度和法线，裁掉背面段，stroke 按朝向衰减。随机扫视只动眼睛，鼠标进入才转头部。
- 动作对齐参考：`blink` 0.26s；`nod` 0.5s / 16°；`bounce` 0.62s；`spin` 时长 `0.9 + 0.4 × (turns - 1)`，公式 `180 × turns × (1 - cos πt)`。bridge 旋转先吸附到最短等价角；state clip 按 `stateId + cycle` 确定性洗牌，同一轮不抖、每轮顺序变化。导出包升到 version 8，包含 `kind / viewHalfSize`、extrusion 的 `faceZ / bevel`、loft 的 `depth / rh` 和真实眼睛。
- 修复「复制给 Agent」：`navigator.clipboard.writeText` 被浏览器拒绝时回退到 textarea + `execCommand('copy')`，不再直接报复制失败。
- 验证：`npm run build` 通过，`public/assets/avatar-_PDkYwaF.js` 158.08 kB / gzip 56.78 kB，avatar CSS 49.50 kB / gzip 9.56 kB。五个形状 idle 均有 2 条有效眼睛；cloud / square / sparkle / clover 各 10 条有效 mesh path，sphere 走球体。square 转圈背面 23 帧眼睛全隐藏、无正面残影；cloud / sphere 只在刚过 90° 和 270° 前保留朝向相机的一侧眼睛。四种表情形态不同；1440 / 390 / 320 无横向溢出；150 帧平均 16.59ms（约 60.3 FPS）、P95 18.7ms；控制台 0 错误。生产 `server.mjs` 4770 上 7 张卡、眼睛 / mesh、复制提示和导出 version 8 + 两类 primitive 元数据均通过，控制台 0 错误。
- 截图在 [output/avatar-lab-v9-20261205/](output/avatar-lab-v9-20261205/)：形象库、方糖四表情、球体/云朵开心、方糖/云朵转圈 15 帧、390/320 响应式。
- 限制：还没接参考的身体 morph 交叉淡化；图片表面仍用当前 SVG 多边形，不做真实 UV；其余 20 个 Grok 形状已从本轮形象库移除。
- 发布：页面已迁到 [https://koroo.top/avatar](https://koroo.top/avatar)，旧地址 `/fizzdeck/avatar` 308 到 `/avatar`；FizzDeck landing 的中英文首屏和滚动导航都已移除 Avatar Lab 入口。官网首页 Lab 为 4 张卡，桌面三列、390/320 两列，Avatar Lab 排第一。生产验证 16 项 Playwright 全过；线上 7 个形象切换、连续 3D mesh、资源 200、控制台 0 错误和无横向溢出均通过。
- `Skipped:` 未接 13 种 body morph、剩余 20 个形状和图片 UV；未改电视、章鱼、真实数据和原生端。
- `Add when:` 五个形状稳定后，再接参考的 13 种身体 morph 和剩余 20 个形状。

## Avatar Lab 第八版 · 25 个形状接入通用动效 · 2026-12-05 · 本地未部署

- [ShapeAvatar.jsx](src/avatar/ShapeAvatar.jsx) 不再只做静态表情和通用弹跳，而是和章鱼、小电视共用 `sampleState()` 动效数据：逐帧读取位置、三轴旋转、挤压、缩放和眼睑，状态切换走 0.35s bridge。3D 旋转在 2D 轮廓上映射为横向缩放、翻转、倾斜、旋转和挤压，保留轮廓与两只原始眼睛路径。
- 25 个 Grok 形状现在都跟鼠标看、随机眨眼/扫视，并分别响应眨眼、点头、弹跳、转圈。形状缩略图按 `shape.id` 错开起始相位，避免一整墙同步晃动；`prefers-reduced-motion` 或「减少动态」时停在静帧。
- 形象库说明和 Agent 导出提示改为真实能力；快捷区与完整库仍为「小电视 + 章鱼 + 25 个形状」共 27 张。
- 验证：临时 `vite build` 通过；27 张卡中的 25 个形状都有逐帧 `transform`，状态「庆祝」可看到连续 3 帧不同姿态；眨眼、点头、弹跳、转圈产生不同结果，转圈结束后恢复原位；1440/390 均无横向溢出，390 舞台 342×400；25 个形状卡同时可见时实测平均帧间隔 16.67ms、P95 16.7ms；减少动态时连续采样静帧一致；页面错误 0。头像 JS 121.39 kB / gzip 41.00 kB，CSS 49.50 kB / gzip 9.56 kB。
- 限制：25 个 Grok 形状仍是 2D 投影轮廓，转身、翻转和滚动是仿 3D 变换，不是章鱼那种真实放样几何。
- `Skipped:` 未提交、推送、发布或部署；未改真实数据和原生端。

## Avatar Lab 第七版 · 动态首屏与真实投影轮廓 · 2026-12-05 · 本地未部署

- 官网首屏的小电视从静态 WebP 换成 [FizzAvatar.jsx](src/avatar/FizzAvatar.jsx)，保留呼吸、随机眨眼、扫视和系统减少动态；桌面端尺寸与原来的首屏摆位一致，1020px 以下仍隐藏。[Landing.jsx](src/landing/Landing.jsx) 只新增动态组件和对应的限定样式，没有把 Avatar Lab 的整份 CSS 带进官网。
- 25 个 Grokbot 形象不再使用正面轮廓和 2–4 层平移伪厚度，改为参考实现中真实的投影外框、两只眼睛路径和统一坐标变换；方糖、蛋、胖心、六角星、胶囊等形状的眼睛不再被统一成同一条正面竖条。眼睛路径保留各自被压扁、倾斜和错位的结果，呼吸、眨眼、点击弹跳和上传图片表面继续可用。
- 形状数据拆到 [shape-presets.json](src/avatar/shape-presets.json)，由 [shape-presets.js](src/avatar/shape-presets.js) 补中文标签；[ShapeAvatar.jsx](src/avatar/ShapeAvatar.jsx) 只画一层真实轮廓、渐变和高光。Squircle 也改走同一套 Grokbot 几何，不再混用另一套 3D 方圆形。旧的伪体积滑块不再出现在形状上。
- 顶部统计、底部统计、调试摘要和形象/状态标题里的数量文案都已移除；保留功能入口和白话操作提示。导出包升到 version 7，形状几何从旧的 `path/box/eye` 改为 `transform/body/eyes`，Agent prompt 同步给出轮廓、眼睛和坐标变换。
- 修复：上一轮重做形象库时漏掉章鱼入口；现在恢复「章鱼 3D」到完整形象库和快捷入口，保留原体积滑块和 `octopus-3d` 导出类型。形象库共 27 张，其中 25 个 Grok 形状。
- 验证：临时 `vite build` 通过；1440/390/320 无横向溢出，27 张形象卡齐全，25 个 Grok 形状均为两只眼睛和 `projected` 体积；胖心、蛋等切换及图片填充正常；导出 JSON 可解析并确认 version 7、2 条眼睛路径、无旧 `path/box/eye`；官网 1440/1024/390 正常，首屏 SVG 轮廓随时间变化，控制台 0 错误。构建体积：avatar JS 116.86 kB / gzip 39.57 kB，landing JS 117.21 kB / gzip 39.23 kB，FizzAvatar 共用块 18.49 kB / gzip 6.03 kB。
- 限制：9 种表情目前是在真实中性眼睛上做缩放、位移和轻微旋转，不是参考实现另一套完整表情网格。圆球的投影提取被原引擎的挖空路径干扰，已改为原版圆形加原始眼睛路径。
- `Skipped:` 未提交、推送、发布或部署；未改真实数据和原生端。

## Avatar Lab 第六版 · 形象库、换色与交付 · 2026-12-05 · 本地未部署

- 页眉按 `https://koroo.top/classic-shells` 对齐：1224px 版心、48px 高、13px 导航和 44px 标题；窄屏保留同一层级，不额外加标签。
- 导入 Grokbot 的 25 个轮廓，加 FizzDeck 章鱼共 26 个形象。轮廓被压成 171×171 的 48 点轻量路径，保留眼睛位置、随机眨眼、呼吸和点击弹跳；完整形象库可直接点选并同步到主预览。数据在 [shape-presets.js](src/avatar/shape-presets.js)，渲染在 [ShapeAvatar.jsx](src/avatar/ShapeAvatar.jsx)。
- 设置抽屉的第一项改为「形象」，提供 6 个快捷形象和完整形象库入口。颜色支持随主题、8 个预设色、自定义主色和眼睛色。
- 支持上传 PNG/JPG/WebP（最大 12 MB）作为轮廓表面；本地裁成 1024px WebP，不上传。章鱼没有可贴图的轮廓，选择图片时会切到圆球并明确提示；切换其他轮廓会保留图片，清除后恢复纯色。
- 形象确认区新增「导出动画包」「下载 SVG」「复制给 Agent」。动画包是自包含 JSON：2D 轮廓带 `path/box/eye`，图片表面带 WebP data URL；SVG 使用当前实时 DOM 内联样式，独立打开即可显示。若带图片的圆角方被切换为 2D 表面，导出会正确标成 `shape-svg`。
- 验证：临时构建通过；1440/860/520/390/320 无横向溢出，抽屉可开合；真实 PNG 上传、换形状保留、清除、JSON/SVG 下载和剪贴板提示均通过；导出 JSON 可解析，SVG 通过 `xmllint` 和 Quick Look 渲染；控制台无报错。未写入 `public/`，未部署。
- 限制：25 个 Grokbot 轮廓目前是 2D SVG 轮廓加分层伪厚度，不是原版完整 3D 几何；完整 3D 仍只有章鱼和 Squircle。上传图片只作为表面，不会自动生成新角色。

## Avatar Lab 第五版 · 大预览与设置抽屉 · 2026-12-05 · 本地未部署

- `/fizzdeck/avatar` 首屏参照 `https://koroo.top/classic-shells`：大预览占满宽度，设置默认收起；桌面端从右侧滑出 310px 抽屉，移动端落在预览下方。舞台顶部保留返回、当前状态和设置入口，舞台底部保留调节按钮。动作库、表情库和实时数据不再单独占第二个大预览卡，而是收进同一外壳底部的「高级调试」，默认收起，并明确标注改动会同步到上方预览。
- 文案从引擎术语改为日常表达：「动作与播放 → 动作、表情和当前播放」「Clip bank → 动作库」「Face bank → 表情库」「Frame telemetry → 播放详情 / 正在播放」；状态卡标签同步改为「表情：…」「自动转…」等中文说明。
- MCP 文档入口移除前置文档图标，只保留文字链接。
- 验证：`vite build` 通过；1440/860/520/390/320 无横向溢出；设置开合、状态切换、Esc 收起正常；控制台无错误。未写入 `public/` 构建产物，未部署。
- 坑：移动端自动高度容器里用 `0fr` 折叠固定高度抽屉不会归零，改用显式 `0` 与固定行高。

## Avatar Lab 第四版 · 表情几何 morph 与 13 类形变装饰 · 2026-12-04 · 已发布 Web

- 表情从 0.28s 截止换型改为逐点几何 morph：[motion.js](src/avatar/motion.js) 新增 `blendExpressionPresets()`，与 bridge 同时起跑，沿 `[0.4,0.06,0.18,1]` 缓动混合 offset、线宽和 8 个眼型点；两个形象共用该过渡，`calm` 的 oval 与折线无法直接同构，改为闭眼 dip 后换型。主舞台 14 次采样得到 14 个不同中间路径，过渡区间约 0.28s，并暴露 `data-face-morphing` 供核对；bridge 缓动同步为参考页的 `dx`。
- 接入参考页的 13 类环境装饰映射：`thinking→dots`、`orbit→orbit`、`radar→radar`、`progress/loading→progress`、`spawning→gather`、`dictating→wave`、`sending→send`、`receiving→receive`、`uploading→dock`、`writing→pencil`、`alerting→bang`、`bouncing→ball`、`powering-down→standby`。[MorphDecor.jsx](src/avatar/MorphDecor.jsx) 用程序化 SVG + CSS keyframes，不引动画库；装饰切换 360ms 交叉淡化，非形态状态时身体缩至 0.84 让位，减少动态时全部静止。
- 主舞台已接装饰，帧读数新增 `morph → kind`，页头改为 13 种形变。1440/860/520/390/320 均无横向溢出；320px 下装饰宽 258px、控制台 0 错误；陈列馆缩略图仍只跑身体与表情。
- `npm run build` 通过：avatar JS 79,359 字节、gzip 22,413 字节；avatar CSS 36,828 字节、gzip 7,458 字节。生产 `server.mjs` 的 `/avatar` 与依赖资源均返回 200，页面无横向溢出或控制台错误。截屏与状态证据在 [output/avatar-lab-v4-20261204/](output/avatar-lab-v4-20261204/)。
- 官网已发布为 [https://koroo.top/fizzdeck/avatar](https://koroo.top/fizzdeck/avatar)，landing 顶部新增 `Avatar Lab` 入口，380px 以下自动换行。官网提交 [`2c47e97`](https://github.com/CClishan/koroo-blog/commit/2c47e97e89351ba715fc17e5f7ace40cb0632510)，Vercel 生产成功；线上 HTML 与本地逐字节一致，全部 5 个资源 200，1440/320 无溢出、控制台 0 错误。
- 发布包由 [export_avatar.mjs](script/export_avatar.mjs) 独立导出，只复制 Avatar 的 Vite 依赖图；未带入工作区未提交的 hero mascot，也未发布 dashboard 的 `server.mjs` 或项目数据。
- `Skipped:` 未把装饰铺到 56px 陈列馆缩略图，避免图元压住眼睛。`Add when:` 缩略图提升到 80px 以上，再做 compact 装饰版本。Web 版已发布；未改真实数据或原生端。

## Avatar Lab 第三版 · 53 状态、clip 与表情直达 · 2026-12-04 · 本地未提交

- `/avatar` 补齐 53 个状态、5 个分组、28 条 clip 与 9 个表情：主舞台可切精选状态、单条 clip 循环或强制表情，新增当前 clip、轨道值、序列进度和分组状态陈列馆。数据在 [states.js](src/avatar/states.js)，采样与伪状态入口在 [motion.js](src/avatar/motion.js)。
- 状态切换加入 0.35s bridge：从切换前当前帧混到新状态，表情在 0.28s 截止时换型。`next + holdSeconds` 自动转移已接：`waking` 1.6s、`finished` 5.5s、`blocked` 120s；减少动态时暂停自动转移。
- 坑：引擎实例的 CSS 宽度小于组件 `size` 时，`overflow: hidden` 会先裁掉眼睛；陈列馆缩略图最终用 56px 引擎和 62×72 容器，不要只缩容器。
- `npm run build` 通过；生产 `server.mjs` 的 `/avatar` 返回 200，avatar JS 70,890 字节、gzip 20.52 KB。默认「生命周期」17 张实时卡片，53/28/9 计数与分组总数一致；bridge 经 `data-bridging` 核对约 350ms，`waking` 与 `finished` 自动回 `idle`。1440/860/520/390/320 无横向溢出，控制台无错误。截屏在 [output/avatar-lab-v3-20261204/](output/avatar-lab-v3-20261204/)。
- 表情目前是 0.28s 截止换型，不是逐点几何 morph；morph 装饰图元仍未接。
- 未 commit、未部署；未改真实数据和原生端。

## v0.9.18 / Build 58 · 四页签、浏览器伴生舞台与公开 Release · 2026-12-02

- Web 项目详情由 6 页签收敛为「进度 / 运行 / 版本 / 项目信息」，会话结束、Git fetch/checkout、永久删除执行入口移除；Git 改为只读查看并复制终端命令，清理只复制 `rm -rf` 命令。
- 删除 `ProjectPage.jsx`、30 个 `components/ui/*` 文件、`lib/utils.js` 与对应 `@base-ui/react`、CVA、clsx、tailwind-merge、kubai 依赖；网页主 CSS 从 178,305 字节降至 63,127 字节，主 JS 从 130,079 字节降至 127,065 字节。
- `<dialog>` 的 `showModal()` 会把焦点放到首个可聚焦控件，`autoFocus` 不够；危险确认必须用 `data-autofocus` 在 `showModal()` 后的 rAF 中把焦点放回「取消」。Safari 无 `closedby` 时，用 dialog 边界内的 `pointerdown` + `pointerup` 判断遮罩关闭，不能只看 `event.target`。
- 官网新增 [WebCompanionStage.jsx](src/landing/stages/WebCompanionStage.jsx) 浏览器伴生场景，`fa768dc` 修正窗口边界；1440px 宽舞台 1080 × 528、390px 窄版 358 × 360，中英文文案、FAQ 和页面元描述同步。
- `npx -y modern-web-guidance@latest legacy-scan src --json` 为 **0**（123 个文件、38 份指南、52 条规则）；`npm run build` 通过，共 2190 modules，主 CSS gzip 11.14 KB、landing JS gzip 39.58 KB；`/api/*` 未改。
- [GitHub Release v0.9.18](https://github.com/CClishan/Fizzdeck/releases/tag/v0.9.18) 于上海时间 22:45 发布为 Latest。标签对象 `e6b820afaa5b5a8f205c10186ef581176f6d9f69`，指向 `f7067722fe61d53085cb323bed6beb8a5fe5ef30`；后续舞台修正为 `fa768dc38be59bc4184618322de9b025228bbfb7`。
- [arm64 DMG](https://github.com/CClishan/Fizzdeck/releases/download/v0.9.18/FizzDeck-0.9.18-arm64.dmg) 为 8,610,762 字节，SHA-256 `35a36d464482240309e5314201ccc11df19815e29da5edd64a2be8cb35ce7709`；只读挂载核对 `0.9.18 / 58`、`com.a003.fizzdeck`、arm64、macOS 26.0 起，`hdiutil verify` 与 `codesign --verify --deep --strict` 通过。ad-hoc 签名，无 Team ID，未经 Apple 公证；匿名重下与 draft 资产逐字节一致。首次 `dmg` 作业因 macOS runner 排队被取消，rerun 后工作流 [46898012341](https://github.com/CClishan/Fizzdeck/actions/runs/46898012341) 全部通过。
- 官网发布提交 [`ae51069`](https://github.com/CClishan/koroo-blog/commit/ae51069cdc7840460ef9929010ddd67bd54d0278)；[线上 `/fizzdeck`](https://koroo.top/fizzdeck) HTML 3,730 字节、SHA-256 `7cbd4a67846383f33a401a9e0cebab1612f3ad43932260683965e7fc1f06929a`，与本地出口逐字节一致。7 个引用资源均 200，1440/390 中英文无横向溢出或控制台错误，下载入口 302 到 v0.9.18。
- 未替换 `/Applications/FizzDeck.app`，未修改真实 `~/.repodeck/` 数据。工作区原有 macOS 测试改动与四张 `native-085-*.webp` 保持未提交。

## v0.9.17 / Build 57 · 能力分组技术栈、网站文案同步与 Release 筹备 · 2026-12-02

- 项目技术栈按能力分组整理（框架与界面 Frameworks / 语言与构建 Languages & Build / 数据与存储 Data & Storage / 部署与运行 Deploy & Infra / 业务与能力 Capabilities），同步官网与 README 文案，发布 GitHub `v0.9.17`（Build 57）。
- 汇总 Build 50–56 原生性能、体积与交互打磨：工作台新增 `WorkbenchSnapshotMemo` 快照缓存与更紧凑的 26 周热力图行距，Release 构建启用 `-Xlinker -dead_strip` 与 `strip -x` 维持约 15 MB 轻量体积；项目库等高磨砂玻璃文件夹支持空格键 Quick Look 预览及卡片/表格平滑变形切换；悬停速览可展开为右侧可视化接力卡（支持脱敏 Markdown 与 2x PNG 导出）；`⌘K` 支持双栏预览，键盘焦点框仅在键盘导航时显示，并移除外部工具栏冗余搜索按钮。
- 官网文案更新（[src/landing/i18n.js](src/landing/i18n.js)、[landing.html](landing.html)）：仅更新文本、不调整配图/舞台数据/图标键；Hero 版本行统一为 `Apple Silicon · macOS 26+`（按 [REHEARSAL.md](/Users/a003/Documents/ChatGPT/koroo-blog/app/fizzdeck/REHEARSAL.md) 规则），移除旧 `v0.7` 徽标并同步 12 项核心能力与 FAQ。
- 版本脚本与文档对齐至 `0.9.17 / Build 57`：[build_and_run.sh](macos/script/build_and_run.sh)、[package_dmg.sh](macos/script/package_dmg.sh)、[v0.9.17 发行说明](docs/releases/v0.9.17.md)、[README.md](README.md)、[README.zh-CN.md](README.zh-CN.md)、[macos/README.md](macos/README.md)。未改动 `koroo-blog`，未 git commit；待与 `v0.9.17` 源码校验一并打标签发布。

## 厚立体 Cube、工作台互动与原生细节 · `02992dc` 之后 · 已实窗复核，仅本地提交

- 3D 机器人定型为厚立体 Cube（`0.88 × 1.04 × 1.56`，左前上方 3/4 视角）。外壳是黑半透磨砂，屏幕是浅灰半透磨砂宽眼，天线球为哑光朱红 `0xD9363E`，灯光压低反光。浅色/暗色实窗截图在 [output/grok-v3-review-20261201/](output/grok-v3-review-20261201/)。
- 首启：项目吸入结束后播放 `.celebrating` 欢呼和星点粒子；树形引导线与悬停底、分隔线对齐；权限卡片去掉左侧图标；远景文件夹标题保持单行；主目录显示 `~/ · 主目录`。
- 工作台：3D 机器人停在正中 Mac mini 上方，悬停左右卡片会转头，表情跟随 AI 对话和待处理状态，点击有轻震、跳跃和磨砂短句气泡。左侧连线按端口总线分口并带细光晕，「接着做」卡片悬停提亮。
- 其他原生修复：星标使用实心琥珀金；侧边栏去掉「7 天内活跃（自动）」且分组默认折叠；费用来源弹层「正在对账…」不再被顶起；分享卡不写「未计价」；体检详情可「交给 Agent 处理」，生成脱敏提示词后复制，并唤醒 Codex、Claude 或终端。
- `swift test --package-path macos` **525 项通过、1 项既有压测跳过、0 失败**；`swift build --package-path macos` 通过。未推送、未换装 `/Applications/FizzDeck.app`，未改 `~/.repodeck/`。网页改动留在工作区。

## v0.9.16 / Build 49 · 首启环绕舞台、磨砂文件夹与 3D 机器人 · 已换装并本地提交

- 接入 [DiscoveryScanLogo.usdz](macos/Resources/DiscoveryScanLogo.usdz)（117,339 字节、8,956 面），按浅/暗外观切换机器人外壳材质：浅色模式使用磨砂阳极氧化红（`0xC23D45`），暗色模式使用喷砂深空金属灰（`0x555B63`），搭配深烟熏有色发光玻璃屏与红色天线球；隔离浅色实窗截屏（[light-mode-red-mascot.png](output/local-build49-20261201/light-mode-red-mascot.png)）已核对。
- 左侧舞台改为围绕本机的三档景深磨砂玻璃文件夹与细线微光晕连线，支持左右双向悬停/勾选/定位联动与「加入项目」磁吸收纳入机动画；右侧面板收窄至 320–380pt 并按目录深度缩进，全应用去除系统深蓝选中态并修复暗色位图菜单图标。
- `swift test --package-path macos` **515 项通过、1 项既有性能压测跳过、0 失败**；已生成 [FizzDeck-0.9.16-arm64.dmg](output/release-v0.9.16/FizzDeck-0.9.16-arm64.dmg)（10,160,291 字节，SHA-256 `403ebaac9ef5dce89ce38d20abeb7a777a14b59f36b0dc8dfa3854cb76cf8061`，`hdiutil verify` 有效，ad-hoc 签名）；本机 `/Applications/FizzDeck.app` 已从 `0.9.13 / 46` 换装为 `0.9.16 / 49`，回退包保留于 [FizzDeck-0.9.13-build46-rollback.zip](output/local-build49-20261201/FizzDeck-0.9.13-build46-rollback.zip)。

## 首启环绕舞台与中性色控件 · 2026-12-01 本地候选

- USDZ 已登记 SwiftPM 与 App 打包，缺失模型时回退到 SceneKit 几何体。`HeadRoot` 保留底面支点，在挂点下移 0.61。磨砂白屏独立于炭黑表情层，避免 PBR 高光把眼睛和嘴洗掉；红球在扫描、发现和点击时短脉冲。
- 首启舞台最多显示 12 个独立文件夹，连线从 Mac 对应边缘接入文件夹本体。还原左右勾选、父子项目互斥和滚动定位；保留扫描顺序，右侧按实际目录深度缩进。减少动态效果时直接显示文件夹和连线，不播放模型、红球或弹入动效。舞台没有持续运行的连线动画，表格只处理当前可见行。
- 共享主动作使用炭黑／柔白底和反色文字。原生玻璃失焦会压掉暗窗的浅色底，主动作改用显式反色对；普通按钮和菜单继续用系统玻璃。`Table` 忽略 SwiftUI tint，保留原生选择，改用系统中性的行高亮。[色彩规则](docs/COLOR_RULES.md)
- [验收](progress.md#首启环绕舞台与中性色控件--2026-12-01)含浅暗实窗、16 个隔离样本和 511 项 Swift 测试，0 失败、1 项既有压测跳过。隔离预览停在暗色发现页；未提交、发布或换装。

## 首扫 3D Logo · 模型交付

- [DiscoveryScanLogo.usdz](macos/Resources/DiscoveryScanLogo.usdz) 为 117,339 字节、8,956 个三角面，无灯光、相机或表情贴图。`HeadRoot` 在机身底面中心（`Y=0`），`VisorScreen` 面向 `+Z`；`AntennaOrb` 位于 `AntennaRoot` 下。SceneKit 读到全部节点，四点贴图与原 `SCNPlane` 对齐，原 OLED 绘制器的 7 态均已离屏渲染。
- 接入时，沿用原相机需把加载位置的基线下移 `0.61`，保留模型自身的底面支点。SceneKit 本机导入未带入 USD 的清漆量；给 `Chassis` 材质设置 `clearCoat.contents = 0.62`、`clearCoatRoughness.contents = 0.16`。预览用较低灯光强度，接入后复核实窗曝光和停靠。
- 原始交付只包含模型；产品接入和打包见上节。原始模型两次独立 SceneKit 加载约 39–43 ms，未测 App 首帧。

## v0.9.15 / Build 48 · 首次扫描的仓库卡片、连线和 Logo · 本地候选

- 首次引导的左侧按实际发现顺序轻弹入列，从本机机型图逐条画线；Logo 沿用原轮廓，在扫描时眨眼、发现后抬起、完成时微笑。系统减少动态效果时直接显示卡和线，Logo 保持静止。
- 快速扫描可能只送达最后一批进度，进度快照必须保留遍历顺序，结果报告继续按原有规则排序。仅左栏按 95ms 间距排入场，大批量时将启动积压压在约 0.62 秒内；右栏结果不用等待。取消清理所属扫描的卡片，后续手动导入仍使用既有地图。
- [实窗及回归](progress.md#首次项目扫描动效--build-48)逐帧读到左栏 1→8，核对取消、选择保存和暗色空结果。Build 48 本地候选已构建，本机仍安装 Build 46。

## v0.9.14 / Build 47 · 玻璃悬停、工作台和运行反馈 · 本地候选

- SwiftUI 原生 `Menu` 会提取底层 `NSImage`，触发布局时忽略 SwiftUI 的图标外框。共享控件缓存按 12/14pt 定尺寸的模板图；文字菜单继续用系统箭头。普通菜单和按钮保留系统玻璃材质，悬停只加淡中性色，主按钮保留系统强调样式。
- 工作台待处理小卡片去掉前置图标、调浅底色；待处理、本周活动、提交热力图、运行与健康的标题使用导航图标灰。
- 测试、开发服务、脚本和试跑右栏共用状态、计时和光带。服务只在核对到本项目的监听后显示就绪，无法核对端口不显示成功；计时冻结后不继续轮询启动日志。试跑的失败、通过和主动停止在摘要里都有独立状态。
- [验收](progress.md#玻璃悬停工作台和运行反馈--build-47)覆盖真实隔离进程、菜单与工作台，严格回归 499 通过、1 项既有跳过。Build 47 候选可运行；本机当前仍为 Build 46。

## v0.9.13 / Build 46 · 玻璃按钮、网关费用和项目备注 · 已换装本机

- 普通按钮用原生 `.glass`，主要动作使用 `.glassProminent`；常规 28pt、紧凑 24pt。SwiftUI `Menu` 只套 `.buttonStyle(.glass)` 仍会画自己的灰底。共享菜单移除这层底，再用系统 `.regular.interactive()` 玻璃，原生菜单选项保留。「复制连接配置」与「添加文档」已在实窗核对。
- 「项目信息 → 简介与备注」直接显示已保存内容，只有编辑时才展开输入。落盘成功即收起，失败保留草稿。隔离实窗核对编辑、切项目和重启；安装版已确认原项目里的旧备注回显。
- 「统计 → 费用来源」可手动对账本机 Magpie。按会话和分支对齐逐请求用量，优先保留已有金额，订阅单列，不定时请求网关。实际回填后，同一份近 30 天的 160 次会话由 81 次未计价降至 26 次：53 次补入约 $511.54 网关估算，另识别 2 次订阅。费用估算不是扣款账单。
- 上海时间 16:09 从 Build 45 换装；安装包与候选一致，项目目录、设置和 Agent 授权校验一致。[验收](progress.md#玻璃按钮网关对账与项目备注--build-46) · [换装记录](output/local-build46-20261201/installed.json) · [Build 45 回退包](output/local-build46-20261201/FizzDeck-0.9.12-build45-rollback.zip)。仅本机换装，未提交或发布。

## 工作台首屏与体检工具 · 2026-12-01 本地

- 宽窗把工作台标题、项目卡和本机连线区扩到首屏约一半；窄窗保留自然堆叠。本机图加高仅应用于工作台，开发监听沿用原大小。
- 体检的负载和磁盘光栅按已用比例分色，数字和告警口径保持。开发工具链的「环境」按使用搭配排列，Agent 独立；每项可点开 Logo、检测状态/版本和简短用途。没有新增探测、依赖或定时器。
- [接入前的只读复核](output/workbench-doctor-20261201/magpie-readonly-audit.json)表明 Magpie 可按真实会话与分支对账。回填以 Build 46 的最新同批结果为准。
- 图 4 按钮在 Build 46 随全局原生玻璃规则统一。前批布局见[实窗和回归](progress.md#工作台首屏体检读数与按钮方向--2026-12-01)，已随 Build 46 换装本机。

## 测试详情动效与费用覆盖 · 2026-12-01 本地

- 「运行」里的普通测试命令在执行前也可打开详情。右栏以实际进程状态驱动图标、计时和光带；失败后重跑保留上一轮的红色标记。主动停止单列，日志没有明确测试数时只显示命令结果。计时每秒只更新右栏的数字，减少动态效果时不扫光或滚动数字。
- 统计费用卡的「未计价」可点开看原因。近 30 天 156 次对话（含 69 次归档）中，补算一条此前因更换入口被判为多模型的归档：两个 ID 都已确认指向 DeepSeek Flash 1017。未计价 78 → 77，估价多计入约 $1.88。未知路由仍留空，不能从别名推实际型号或账单。
- 只为有用量且缺型号的旧归档缓存补读一次；迁移旧 rollout ID 时保留该检查标记，避免下次误重扫。[实窗、复算与严格回归](progress.md#测试详情动效与费用覆盖--2026-12-01)通过。未替换 Build 45，未提交或发布。

## v0.9.12 / Build 45 · 会话滚动、运行按钮与周费用 · 已公开并换装

- Codex 分支 rollout 的 `session_id` 可以沿用父会话，文件自己的身份取 `id`。旧索引优先取 `session_id`，本机复现 19 条记录中 9 条共用一个 ID，导致「全部会话」滚动出现整屏空白。索引、归档统计和授权原文核验现共用同一规则；已有缓存只读一次首行来校正 ID，复用原统计。会话分隔线归入各自的懒加载行。
- 开发服务侧栏操作统一为 24pt 单行，运行时保留预览图标。「这周做了什么」新增美元费用列，按同一近 7 天的会话汇总；`~` 为估算，`+` 表示部分未计价，无可用价格用 `—`，来源记录零费用用 `$0`。
- [功能验收](progress.md#会话滚动运行按钮与周费用--build-45)覆盖同一批 25 条会话的旧版复现、新版滚动、缓存迁移和隔离服务操作。中英文严格回归和托管回归均为 491 通过、1 项既有压测跳过、0 失败。
- 上海时间 14:26，[GitHub Latest](https://github.com/CClishan/Fizzdeck/releases/tag/v0.9.12) 切到 Build 45。[arm64 DMG](https://github.com/CClishan/Fizzdeck/releases/download/v0.9.12/FizzDeck-0.9.12-arm64.dmg) 为 9,897,853 字节，SHA-256 `707e728439ac604dea62b847217dba1670a0f35bb1e73c2fc5ae1f8eaa95949c`。只读挂载核对 171 个资源、六个 MCP 工具和三个 App Intents。ad-hoc 签名，无 Team ID，未公证。匿名重下的 DMG 和校验文件与草稿逐字节一致。[验包](output/release-v0.9.12/publish/verified-draft.json) · [匿名下载](output/release-v0.9.12/publish/public-verification.json)。
- 上海时间 14:26，用同一份公开 DMG 从 Build 44 换装到 Build 45。主窗口已打开，项目目录、设置、Agent 授权校验一致；原项目 19 条会话对应 19 个独立 ID，旧版只有 11 个。窗口采集无法读取安装版画面，滚动和费用列的视觉验收以已验候选为准。[换装记录](output/release-v0.9.12/publish/installed.json) · [窗口与索引复核](output/release-v0.9.12/publish/installed-ui.json) · [Build 44 回退包](output/release-v0.9.12/publish/FizzDeck-0.9.11-build44-rollback.zip)。
- 原生实现与标签指向 [`156398f`](https://github.com/CClishan/Fizzdeck/commit/156398f3587bc85f5a961e4b55372cd161a64305)。[源码 CI](https://github.com/CClishan/Fizzdeck/actions/runs/46587935206)和[标签 CI](https://github.com/CClishan/Fizzdeck/actions/runs/46588674011)均通过。官网未部署，工作区原有网页修改保留。

## v0.9.11 / Build 44 · 机型图与开发工具 Logo · 已换装本机

- 工作台和开发监听共用机型识别及 macOS 自带图标。本机识别为 Mac mini（`Mac18,5`）；没有对应图标时用系统符号。连线锚在裁掉透明边距的机器图边缘，悬停只提亮对应支线。
- 工作台移除右上角近 7 天摘要和「接着做」标题，三张项目卡统一，继续会话与复制接力卡收进 `···`。待处理项只显示项目与原因，点击直达对应项目页签。
- 开发监听移到体检首块，去掉拓扑外层背景；开发环境新增 Swift、Xcode、pnpm、Docker 等工具标识。
- 上海时间 13:30 从 Build 43 换装。安装包与已验候选一致，项目目录、设置和 Agent 授权校验一致；已在安装版打开工作台、项目「运行」和体检。后台操作不能移动系统指针，悬停移入与移出仍待手验。[验收](progress.md#机型图与开发工具-logo--build-44) · [换装记录](output/mac-topology-20261201/installed.json) · [Build 43 回退包](output/mac-topology-20261201/FizzDeck-0.9.10-build43-rollback.zip)。

## v0.9.10 / Build 43 · 工作台接线、统计与工具链 · 已换装本机

- 工作台用本机节点连接项目卡与待处理 Bento；「运行与健康」宽窗分类和项目按可用宽度分两列。「这周做了什么／提交热力图」与统计「活跃节奏／按小时」共用列宽规则：正文净宽 690pt 起扣 12pt 间距等分，窄窗叠放。
- 「复盘」导航与页标题改成「统计」。Agent 周趋势和估算费用在 760pt 起并排；会话明细一项目一行，点开右栏，可切项目和周期。归档仍只进入统计，不进入会话明细、搜索、恢复或 MCP。此次换装也包含此前留在本地的菜单栏 Logo／卡片改版。
- 体检原只查三个 Agent CLI，漏了 `/Applications/DeepSeek Harness.app`。现在验证 App 包内可执行项、终端命令和本机会话记录，分别展示安装与记录证据。开发监听同端口合卡；进程身份、工作目录与配置端口吻合才标为外部项目监听，该匹配不授予受管预览或停止权限。拓扑复用单次 `lsof`，没有轮询计时器。
- 上海时间 12:42 换装 `0.9.10 / 43`，新主窗口已打开，已安装版实读 DeepSeek Harness `0.2.2-rc.5`。项目根、设置与 Agent 授权校验一致。见[验收](progress.md#工作台接线统计与工具链--build-43)、[换装记录](output/native-layout-install-20261201/installed.json)和 [Build 42 回退包](output/native-layout-install-20261201/FizzDeck-0.9.9.9-build42-rollback.zip)。无提交、推送或公开发版。

## 归档统计与工作台周摘要 · 随 Build 43 换装

- Codex 归档只有工作目录与已入库项目精确匹配，才在后台读取统计。单独监听归档目录，避免归档写入触发普通会话索引；未变文件复用统计缓存。按会话 ID 去重，有未归档记录时优先采用；日期取日志最后活动时间，文件修改时间只用于缓存失效。累计 Tokens 不叠加中间快照。
- 归档只纳入复盘汇总、趋势和排行，不进会话明细、搜索、恢复或 MCP。数据来自本机日志，不直接填入网关的计量结果；缺可信模型或用量时按现有规则留空。
- 工作台「这周做了什么」按项目列近 7 个自然日的 Git 提交与对话，点一行进入项目进度。Git 沿用作者过滤，对话只读未归档会话；没有完成索引时用 `—`。AI 版沿用「复盘 → AI 润色」和单次同意，只发送汇总数字。
- [实窗与严格回归](progress.md#归档统计与工作台周摘要--2026-12-01)验证近 7 天、全部历史、增量更新与搜索隔离。未重算网关对账值。

## 菜单栏 Logo 与快捷卡片 · 随 Build 43 换装

- macOS 菜单栏用单色 FizzDeck Logo，待处理数为零时不显示数字。把 SVG 的 `NSImage` 复制为 16pt 模板图；只约束 SwiftUI frame 会让系统按 SVG 原始尺寸排版，使用 `Label` 则可能省略数字，保留 `HStack`。
- 展开为原生窗口样式，四张卡直达项目进度、工作台、运行中的项目和复盘。复用已索引的数据，展开时不发起额外扫描。`···` 保留项目、接力卡、体检和服务操作；底部可直接进入「关于」检查更新。
- [原生验收](progress.md#菜单栏-logo-与快捷卡片--2026-12-01)：深浅菜单栏 Logo 已实拍；四张卡和检查更新在隔离的原生面板点通。严格全量 476 通过、1 项既有压测跳过。

## v0.9.9.9 / Build 42 · 复盘、六色和模型标价 · 本机版

- 原生有彩色统一引用亮紫、亮蓝、青绿、草绿、橙和玫红。主侧栏、设置导航及窗口工具栏使用同一中性图标色；项目识别点仍按项目取色。[色彩规则](docs/COLOR_RULES.md)
- 「按小时／按星期」都取会话最后活动的本地时间，星期从周一开始。Agent 周趋势只统计有轮次记录的提问，周轴标在各柱中央并显示周一日期。Agent、项目、模型可分别切会话、提问、Tokens；活跃节奏右栏收窄。
- [公开价表与来源](docs/MODEL_PRICING.md)以官方标价优先，用固定版本的 LiteLLM 补充，运行时离线。刷新估价复用已有的用量缓存；来源金额含明确的 $0 优先。自动路由缺少可信上游映射、无法判断档位或计量不完整时留空。
- 归档建议另接历史统计：先按已入库项目的精确工作目录筛选，按 Codex 会话 ID 去重，使用最后活动日期并增量缓存；不把原文送进搜索、恢复入口或 MCP。直接并入现有索引会扩大范围，本轮没有启用。
- [验证与本地构建](progress.md#复盘六色和模型标价--build-42)：严格全量 476 通过、1 项既有压测跳过、0 失败；隔离的深浅原生窗口验证通过。本机版使用 Release 优化的 App 构建，不走 DMG 发布或额外签名流程。换装证据与 Build 41 回退包见验收记录。GitHub Latest 和官网仍使用公开的 Build 41。

## v0.9.9.8 / Build 41 · 项目详情与端口顺延 · 已公开并换装

- 「做到哪了」只放项目 AI 总结，缺少总结时放最新一次会话。时间线保留按天分组、标题和关键指标；单会话总结、最新请求和错误移入右栏。运行与版本左侧保留状态和条目，右侧沿用原动作及确认；日志随右栏宽度折行。浅色和暗色的底色与卡片各提亮一档，细线不加重。
- 受管启动从配置端口起找空位，最多尝试其后 32 个端口。只给能接收端口的命令传入新值。保留原配置；只有核对到本次进程的监听才开放预览，停止也使用同一监听的 PID。Mac 的 `SO_REUSEADDR` 可让临时绑定误判已有监听，分配前先检查 IPv4/IPv6 的回环监听，再做独占绑定检查。进程未退出前保留分配记录，扫描不会用默认端口覆盖它。
- [实窗及严格测试](progress.md#项目详情与端口顺延--build-41)：两个同端口 Vite 项目各自响应；单独停止的回归验证原服务仍在。中英文严格测试与托管测试均为 468 通过、1 项既有压测跳过、0 失败。
- 上海时间 01:17，[GitHub Latest](https://github.com/CClishan/Fizzdeck/releases/tag/v0.9.9.8) 切到 Build 41。[arm64 DMG](https://github.com/CClishan/Fizzdeck/releases/download/v0.9.9.8/FizzDeck-0.9.9.8-arm64.dmg) 为 9,679,591 字节，SHA-256 `67753807b499948439004c17eeb86411a75d789cc16027cd75971332e1b0724a`。已核对只读挂载、签名、154 个资源、六个 MCP 工具和三个 App Intents。采用 ad-hoc 签名，无 Team ID，未经公证。[草稿验包](output/release-v0.9.9.8/publish/verified-draft.json) · [公开下载复核](output/release-v0.9.9.8/publish/public-verification.json)。
- 上海时间 01:18，用同一份公开 DMG 将 `/Applications/FizzDeck.app` 从 Build 40 换到 Build 41。主窗口已正常打开，项目根、设置和 Agent 授权文件的校验值一致。[安装记录](output/release-v0.9.9.8/publish/installed.json) · [Build 40 回退包](output/release-v0.9.9.8/publish/FizzDeck-0.9.9.7-build40-rollback.zip)。
- 原生实现与标签指向 [`70b435b`](https://github.com/CClishan/Fizzdeck/commit/70b435b1ee1164b611d0856705130d3b64ab888a)。[源码 CI](https://github.com/CClishan/Fizzdeck/actions/runs/46468660507)与[标签打包 CI](https://github.com/CClishan/Fizzdeck/actions/runs/46469549204)均通过。官网生产提交 [`701c1aa`](https://github.com/CClishan/koroo-blog/commit/701c1aa836cf431a2868e1c58d18297cc92c3c7d)；[线上验收](output/release-v0.9.9.8/publish/live-site-verified.json)核对 Landing、7 个 Vite 资源和 4 个文档资源。

## MCP 官网文档 · 已上线

- [Landing](https://koroo.top/fizzdeck) 标示 `v0.9.9.8 · Build 41`，首屏、浮动导航和页脚都有文档入口。[中文 MCP 文档](https://koroo.top/fizzdeck/docs/mcp) · [English MCP docs](https://koroo.top/fizzdeck/docs/mcp/en)。MCP 从 v0.9.9.7 起可用，Build 41 说明了运行时端口的口径。
- 从临时 Vite 输出目录运行 `script/export_landing.mjs <官网目录> <vite-output-dir>`，只导出 Landing 资源，避免覆盖现有 `public/` 的工作。Vercel 生产部署 `8173014707` 成功。两份文档均为静态路由；只有复制配置需要客户端交互，没有新增远程 API 或依赖。Landing 的入口脚本约 35.8 KB gzip，样式约 12.2 KB gzip。[线上验收](output/release-v0.9.9.8/publish/live-site-verified.json)。

## v0.9.9.7 / Build 40 · Agent 项目上下文 · 已公开并换装

- 六个只读 MCP 工具。[接入指南](docs/AGENT_CONTEXT_MCP.md)说明精确根路径、消息分页和授权范围。项目枚举只列已授权项；查询 `cwd` 时，最深的受管项目未授权便拒绝。原文单独开启，仅保存 Codex 与 Claude Code 的用户和助手可见文本。项目记忆只复制手选文档，重新添加会替换副本；关闭整个项目会撤销全部访问。
- App 只在原文授权开启、索引更新时读取受支持的源文件。单项目最多 30 条原文、2 MiB 文本；最终分页按 Unicode 码位。新授权使用独立 ID，撤销先更新授权再删副本，避免已连接客户端继续读旧数据。会话来源需核对 ID 与 CWD；项目记忆选择禁止越过已入库的子项目。
- [验收](progress.md#v0997--build-40-agent-上下文)确认中英文严格回归各 466 通过、1 项既有压测跳过，官方 MCP SDK 实测 22 页重组 Codex 原文、Claude Code 原文、两项目枚举、项目记忆分页和独立撤销。Build 34–39 的原生改动一并进入此版。
- 第一次托管回归只失败于原有监听器测试：用 20 ms 睡眠模拟突发事件，在 runner 调度延迟下跨过了 150 ms 防抖窗口。改为在同一主线程轮次提交八个事件，等定时回调后断言只收到一次；运行逻辑和检查范围不变。
- 上海时间 23:39，[GitHub Latest](https://github.com/CClishan/Fizzdeck/releases/latest) 切到 [v0.9.9.7](https://github.com/CClishan/Fizzdeck/releases/tag/v0.9.9.7)。[arm64 DMG](https://github.com/CClishan/Fizzdeck/releases/download/v0.9.9.7/FizzDeck-0.9.9.7-arm64.dmg) 为 9,524,639 字节，SHA-256 `2d87cf9a6b765892789ad2c0054c0dff1b23634f1dda1538cf68046406138dcd`。只读挂载确认 macOS 26.0 起、154 个随包资源、六个 MCP 工具和三个 App Intents；ad-hoc 签名，无 Team ID，未公证。[草稿验包](output/release-v0.9.9.7/publish/verified-draft.json) · [匿名下载核验](output/release-v0.9.9.7/publish/public-verification.json)。
- 上海时间 23:38，本机从 Build 37 换成同一份 Build 40，主窗口正常启动，项目根、设置和 Agent 授权一致。[换装记录](output/release-v0.9.9.7/publish/installed.json) · [Build 37 回退包](output/release-v0.9.9.7/publish/FizzDeck-0.9.9.4-build37-rollback.zip)。未开启真实项目授权或修改 MCP 客户端设置。
- 实现提交 [`008433c`](https://github.com/CClishan/Fizzdeck/commit/008433c4e0e492b325be7068f54bcc16577fd933)，标签指向含监听测试修正的 [`ffff4b6`](https://github.com/CClishan/Fizzdeck/commit/ffff4b684b68974f477608011a2856752541568a)。[源码 CI](https://github.com/CClishan/Fizzdeck/actions/runs/46448045853)和[标签打包 CI](https://github.com/CClishan/Fizzdeck/actions/runs/46449453575)均通过；[交接提交 CI 记录](output/release-v0.9.9.7/publish/handoff-ci.json)。官网未部署。

## v0.9.9.6 / Build 39 · Agent 项目上下文 · 本地候选

- 在「项目信息 → Agent 访问」按项目开启，默认关闭。App 合并已有的索引、Git、Doctor、端口和标记更新，在 `~/.repodeck/agent-context/` 写入权限为 `0600` 的脱敏快照；目录为 `0700`。每个项目最多最近 120 条，单次最多返回 30 条。`fizzdeck-mcp` 由客户端经 `stdio` 按需启动；不读取会话原文、SQLite 或运行日志，不执行项目操作。撤销先更新授权再删旧快照，重新开启使用新的授权 ID。
- `fizzdeck_list_sessions`、`fizzdeck_search`、`fizzdeck_get_project_status` 已接通。[接入指南](docs/AGENT_CONTEXT_MCP.md)包含 Codex / Claude Desktop 配置。只有带同一项目归属的 AI 总结缓存才会导出。缺数据、部分体检和过期各有独立状态；端口有监听与 App 跟踪到的启动进程分别记录。
- 路径按 `realpath` 与 `pwd -P` 对齐。Foundation 在临时目录可能输出 `/tmp`，终端输出 `/private/tmp`；配置菜单可复制查询接受的物理根路径。提取 App Intents 时，Xcode 驱动把模块放在可执行文件同级，SwiftPM 原生驱动放在 `Modules`，两条路径都传给元数据编译器。
- [本地候选](output/agent-context-20261130/candidate/FizzDeck.app)保留原有三个 App Intents。[验收](progress.md#agent-项目上下文--build-39-本地候选)记录 462 项通过、1 项既有压测跳过，官方 MCP SDK、原生授权开关、同一连接即时拒绝和历史协议回退均已验证。本机安装仍为 Build 37；未修改真实授权或客户端配置，未提交、推送或公开发版。

## v0.9.9.5 / Build 38 · 项目进度与会话统一 · 本地候选

- 「做到哪了」上方取已启用的项目 AI 总结，有缓存时保留建议；否则取按活动时间最新的真实对话，优先显示其中最后一条用户消息。下方列其余近期对话与项目状态，各行可进入原有详情。项目活动左列是费用、右列是提交，共用 14/30 天选择。
- 时间线、全部会话和全局对话共用模型优先、Agent 兜底的标识。复盘、对话统计和项目会话复用相同指标色；工作台周历的项目识别色保留。Codex 的彩色资源带白色 App 底板，改用同一上游的透明单色标识。费用图的一般说明应挂在未计价图例；挂到整列会盖住每一天的悬停读数。隔离验收的摘要缓存键使用 Foundation 实际返回的标准路径，macOS 的 `/tmp` 可能与 Python `resolve()` 得到的 `/private/tmp` 不同。
- [原生实窗与全量回归](progress.md#项目进度与会话统一--build-38-本地候选)：457 通过、1 跳过、0 失败。[本地候选](output/project-progress-20261130/candidate/FizzDeck.app)通过构建时版本覆盖生成；[包核对](output/project-progress-20261130/candidate.json)确认 18 枚图标与源码逐字节一致、原安装仍为 Build 37。没有提交、推送或公开发版。
- [同端口的现有行为](docs/CAPABILITIES_AND_ROADMAP.md#7-项目库git服务与安全边界)：临时本机监听验证第二个同端口项目被启动前检查拦下，原进程继续运行。常规端口徽章只反映是否有监听。未更改启动、停进程或端口分配策略。

## v0.9.9.4 / Build 37 · 深浅配色、复盘与本机换装 · 2026-11-30

- 原生下拉会把第三层前景色作为按钮底。在 `FizzMenuPicker` 内显式指定三层样式并保留原生选项和勾选；单改 `.buttonStyle` 仍会得到暗色亮底、浅色深底。设置横竖分割线共用单物理像素的 `FizzSectionDivider`，「完成」使用蓝色主按钮。功能图标走随外观切换的语义色，主侧栏、设置导航和窗口工具栏的图标放大 10%。
- 复盘的蓝、绿、橙、紫四张指标卡在底部画真实趋势，缺记录断开。活跃节奏左侧为日历和天数，右侧为摘要，最近 7 天横向一排。提交热力图的嵌入卡、完整视图和图例共用圆点，选日期仍进入项目库。
- 严格编译无诊断，455 项通过、1 项既有交互压测跳过。用独立 App 和数据目录验证深浅实窗、对话筛选、复盘周期与键盘读数、完整热力图及日期筛选。19:06（上海时间）换装到 `/Applications/FizzDeck.app` 并确认主窗口。项目库记录、项目设置和首选外观核对一致。[验收索引](progress.md#v0994--build-37-深浅配色复盘与本机换装--2026-11-30) · [安装记录](output/local-v0.9.9.4/install/installed.json) · [Build 36 回退包](output/local-v0.9.9.4/install/FizzDeck-0.9.9.3-build36-rollback.zip)。只做本机换装，未提交、推送、公开发版或部署。

## v0.9.9.3 / Build 36 · 品牌、设置与本机安装 · 2026-11-30

- 原生的关于、首次发现和复盘分享使用新黑白标志，菜单栏空闲态用同一轮廓。两套 SVG 都是 SwiftPM 资源，不依赖当前目录。`FizzDeck.icon` 由 `bundle_icons.sh` 调 `actool` 编译；`Assets.car` 保存系统外观变体，`FizzDeck.icns` 用于系统回退和 DMG 卷图标。启动后从已安装的 App 直接读取并核对系统图标。
- 26 枚随包界面 SVG 优先于 Kubai，缺项仍由旧图标兜底。设置右侧列表移除图标，标题 12.5pt、说明 11pt；首次发现的权限页保留图标。XCTest 独立进程无 UserNotifications 应用标识；窗口验收只在隔离拷贝屏蔽该查询，不进生产。Chrome 核对 1440px 中文、390px 英文的横版 Logo，官网本地导出包含同一 HTML 和 7 个依赖。
- 上海时间 18:20 从 `0.9.9.2 / 35` 换到 `0.9.9.3 / 36`，验证已安装 App 的新进程和主窗口。DMG 为本地 ad-hoc 签名。[验收索引](progress.md#v0993--build-36-品牌与设置--2026-11-30) · [安装记录](output/branding-v0.9.9.3/install/installed.json) · [Build 35 回退包](output/branding-v0.9.9.3/install/FizzDeck-0.9.9.2-build35-rollback.zip)。本轮改动保留在本地，未提交、发版或部署官网。

## v0.9.9.2 / Build 35 · 深炭灰与本机安装 · 2026-11-30

- 暗色页底用中性深炭灰 `#1B1B1B`，卡片 `#252525`，浮层 `#303030`；浅色和原有强调色沿用。合入前两轮原生候选的体检、项目详情 Bento、工作台分类、复盘和字体调整。[深色实窗与验收](progress.md#v0992--build-35-深炭灰与本机换装--2026-11-30)
- 上海时间 17:31，从 `0.9.9.1 / 34` 换装至 `0.9.9.2 / 35`。重新启动后核对实装可执行文件和主窗口。[本机安装记录](output/local-v0.9.9.2/install/installed.json) · [Build 34 回退包](output/local-v0.9.9.2/install/FizzDeck-0.9.9.1-build34-rollback.zip)。
- [arm64 DMG](output/local-v0.9.9.2/install/FizzDeck-0.9.9.2-arm64.dmg)共 7,885,881 字节，SHA-256 `73f6396aa02f7feb5905281917c3e0262490a7df861753e5d25dd13bfc405f4a`。只读验包通过，采用 ad-hoc 签名，无 Team ID，未公证。只做一次本地版本提交；未推送、打标签或公开发版。

## 深浅外观、体检和工作台候选 · 2026-11-30

- 深色页底用灰蓝，正文用灰白；浅色用灰白页底和近白卡片。常规卡片、浮层各提亮一档，共用外框为一个物理像素。主按钮使用柔和紫色。玻璃按钮失焦或禁用时会失去染色，文字也要随状态切换，否则浅色下会出现浅字叠浅底。中英文字、数字统一系统苹方。Obel Mono 不再注册或随包分发。
- 体检顶部两卡等宽，内部共用三列与光栅。当前负载读 CPU、估算内存和本机驱动 GPU 利用率；有效 `0%` 与缺值「—」分开，只在体检场景活跃时后台采样。工具链分环境与 Agent；图标来源及许可见[色彩规则](docs/COLOR_RULES.md)。SwiftPM 与独立 App 两种包分别放置品牌资源，核验时都要检查。
- 工作台「运行与健康」先按类型陈列，再展示关联的项目行；程序停止和预览入口保留。磁盘不足是本机级告警。原生测试用隔离项目与两个本机监听进程；点击分段时应取文字子串的边界，OCR 有时把整排控件识别成一行。
- [本轮验收](progress.md#深浅外观体检和工作台--2026-11-30) · [本地候选](output/appearance-doctor-20261130/candidate/FizzDeck.app)。沿用 `0.9.9.1 / Build 34`；没有新版提交或替换本机安装。

## v0.9.9.1 / Build 34 · 项目详情与本机安装 · 2026-11-30

- 项目详情沿用 Doctor 的 24pt 页边距、12pt 卡距、16pt 卡内距。页头缩成图标、名称、路径与操作。进度并排近期摘要和活动，时间线按日期分组；运行并排服务和试跑，阻塞检查仍在上面；版本并排状态和提交，改动紧跟其下；项目信息并排备注与储存，文档整行。卡片区可用宽度达 680pt 时并排；空间不足自动纵排。右侧详情复用对话页的框体，与正文分别滚动。
- 开右栏后不能用系统默认焦点框自动跟随收窄，继续用行内描边。配对卡片以容器宽度判断；比较子视图回报的精确宽度，会让英文宽窗的进度卡误落单列。文档摘要和右栏可能显示相同原句，验收应在右栏的坐标范围确认预览。[验收索引](progress.md#v0991--build-34-项目详情与本机安装--2026-11-30)
- 文件右栏的双向滚动曾能读到增删计数，却没渲染正文。改成纵向滚动，代码长行按右栏宽度折行，保留惰性列表。用临时 Git 改动的[实际窗口](output/project-bento-20261130/1320-diff/diff-window.png)确认增删正文均可读。
- 从 `0.9.9 / 33` 换成合并了 Doctor 和项目详情的 `0.9.9.1 / 34`；`16:33`（上海时间）换上含 Diff 修复的最终包，校验 `/Applications/FizzDeck.app` 的可执行文件及新主窗口。[安装记录](output/project-bento-20261130/install/installed.json) · [Build 33 回退压缩包](output/project-bento-20261130/install/FizzDeck-0.9.9-build33-rollback.zip)。本地包采用 ad-hoc 签名，无 Team ID，未公证。没有 Git 提交、推送、发版或部署；公开 GitHub Latest 仍为 `v0.9.9`。
- [Wake 五个 MCP 接口逐项对照](docs/CAPABILITIES_AND_ROADMAP.md#wake-mcp-能力对照2026-11-30)。建议先开放授权项目的近期会话与脱敏摘要，然后补 FizzDeck 专有的只读项目状态；运行与体检的部分数据目前只在 App 内存里，需要快照才可提供。本版未接入 MCP。

## v0.9.9.1 / Build 34 · 体检与复盘候选记录 · 2026-11-30

- 从 `0.9.9.1` 起，每次版本提交只给末段加 1，`1.0` 留给完全准备好的版本。构建脚本和标签校验支持四段版本；应用内更新按整数逐段比较，`0.9.9.10` 晚于 `0.9.9.2`。[初版候选](output/doctor-recap-20261130/candidate/FizzDeck.app)实读 `0.9.9.1 / 34`，当时仅供验收。安装以本节上方的合并版记录为准。
- 体检首页的 Bento 先展示当前负载、储存空间和开发工具链。负载只在体检页和场景活跃时采样，稳定后每 3 秒一次，用系统 CPU、估算物理内存和散热状态；储存空间读本地可写卷和系统卷，不遍历目录。清理依赖、构建缓存及产物、临时文件、历史归档按类汇总；确认仅作用于当前类和当前项目已列出的目录，仍使用系统废纸篓。重新读取目录期间暂停处理入口。
- 项目体检按依赖与运行时、配置与密钥、端口冲突、版本保护查看涉及的项目和处理动作；保留闲置项目的密钥风险与原试跑入口。体检右栏与对话页一样直接并排，左右可分别滚动。独立挂载时系统 Inspector 只有选中态，右栏未出现；并排后，系统焦点框曾保留收窄前的宽度，改用共用的行内焦点描边。
- 监听宽窗画本机到真实监听进程的线，窄窗直接列卡，沿用原有的监听探测、预览和停进程确认。端口号按原样显示，避免系统数字本地化插入千位分隔符。提交热力图加大格子和笔画；复盘保留 Bento，加入按本地最后活动时间的 24 小时分布，工具榜保留未计价和报错率。
- [验收索引](progress.md#v0991--build-34-体检与复盘--2026-11-30) · [Wake 能力对照](docs/CAPABILITIES_AND_ROADMAP.md#wake-mcp-能力对照2026-11-30)。建议下一轮 MCP 专项先做按项目查最近对话和脱敏摘要，只接现有索引。MCP、全文分页、全局记忆均未接入。

## v0.9.9 / Build 33 · 已公开并替换本机 · 2026-11-30

- [GitHub Latest](https://github.com/CClishan/Fizzdeck/releases/latest) 于 14:19（上海时间）切换至 v0.9.9。Build 29–32 合并随本版发布。[双语发行说明](docs/releases/v0.9.9.md)涵盖首次发现、会话统计和右侧详情、模型图标、深色修复及工作台热力图。
- [arm64 DMG](https://github.com/CClishan/Fizzdeck/releases/download/v0.9.9/FizzDeck-0.9.9-arm64.dmg)共 8,450,876 字节，SHA-256 为 `41d5fb2e61e22cc9ed2e9e731d7662e0b4923cd5f45e4a3bc510979c64f50121`。只读挂载核对版本、macOS 26.0 起、120 个资源（含 12 枚模型图标和许可）及三个 App Intents。ad-hoc 签名，无 Team ID，未经 Apple 公证。[草稿校验](output/release-v0.9.9/publish/verified-draft.json) · [公开附件匿名重下载](output/release-v0.9.9/publish/public-verification.json)；两个附件都与草稿一致。
- `/Applications/FizzDeck.app` 从 Build 32 换为上述同一份 DMG，Build 33 主窗口已打开。换装仅替换应用包；[安装记录](output/release-v0.9.9/publish/installed.json)及[Build 32 回退压缩包](output/release-v0.9.9/publish/FizzDeck-0.9.8-build32-rollback.zip)保存在本机。
- 发布标签指向源码提交 [`2b7d77d`](https://github.com/CClishan/Fizzdeck/commit/2b7d77d4ee4482bc79f6de7f01677d0a6672be75)。[源码 CI](https://github.com/CClishan/Fizzdeck/actions/runs/46363709446)和[标签打包 CI](https://github.com/CClishan/Fizzdeck/actions/runs/46364286670)通过。本机中英文各 454/454，托管 453 通过、1 项桌面压测跳过。Landing 未修改或部署，其现有下载按钮指向 Latest。[验收索引](progress.md)

## 深色字色与会话模型标识 · 2026-11-30

- 同一源码在深色实窗和离屏导出得到不同字色：离屏玻璃没有提供正常的标签前景，部分控件回退为黑色。共用按钮、选中分段、侧栏和工作台入口显式使用随外观切换的前景色。以后核对玻璃效果时，区分实际窗体截图和离屏渲染。
- 会话列表按日志里的模型 ID 显示 LobeHub 标识；路由和工具名不能决定品牌。未识别的模型用通用图标。渐变 SVG 在 AppKit 可成功解码却只画出部分路径，改用同一上游提交的透明 PNG。12 枚图标连同许可随 App 打包，不需要联网加载。
- 单会话详情移除缓存读取，摘要标题只显示 `Tokens`；总量和整体缓存统计沿用原口径。验证用同时含总量与缓存读数的隔离数据，安装中的 `0.9.8 / Build 32` 不变。[验收索引](progress.md)

## 原生细描边与卡片布局 · 2026-11-30

- 自绘框体统一 0.5pt 描边，浅色 10% 黑、暗色 10% 白，去掉额外阴影。会话列表有连续外框，同一天的行靠留白区分，仅跨本地活动日画分隔线。悬停和选中用中性灰底；主侧栏和会话列表保留灰色键盘焦点。复盘四项指标共用外框，窄窗排成两行。
- 详情标签固定 84pt，右列左对齐。长文件名从中间省略，完整路径留在辅助功能和悬停提示中。项目库封面外圆角、内距、内图圆角分别为 20、10、10pt。
- 工作台把提交热力图从周历中拆出，正文宽 960pt 起同排。卡片和完整热力图共用 26 周／12 个月设置，日期跳到项目库的提交日筛选。首次发现用浅灰对勾、当前弧环、待办虚线环和 1pt 细轨。项目运行页的服务与试跑、版本页的状态与提交，在卡片区宽 760pt 起尝试并排；日志、改动列表和展开的操作表单保留整行。
- [严格构建](output/native-chrome-20261130/strict-build.log)通过，[原生全量测试](output/native-chrome-20261130/swift-test.log) 451 通过、1 项既有交互压测跳过、0 失败。桌面锁屏，离屏画面缺少部分系统玻璃效果，勿将其视为前台截图。1000pt 浅色和 1320pt 深色均通过 300 条会话的切换和滚动检查。已安装的 `0.9.8 / Build 32` 未替换。[详情离屏图](output/native-chrome-20261130/1000-light-render/detail-files.png) · [验收索引](progress.md)。

## Build 32 · 本机安装 · 2026-11-30

- 已用下方实窗验收对应的源码构建 `0.9.8 / Build 32`，替换 `/Applications/FizzDeck.app`，并确认新进程从该路径启动、主窗口已打开。Build 32 仅供本机验收。[安装记录](output/local-install-20261130/build-32/installed.json) · [Build 31 回退压缩包](output/local-install-20261130/build-32/FizzDeck-0.9.8-build31-rollback.zip)。临时应用副本已移除。

## 对话详情外框与精简列表 · 2026-11-30

- 对话详情与主内容共用页面背景。右侧用一条连续的圆角线包住标题、关闭钮和可独立滚动的正文。详情框宽 312pt，右侧和底部留 24pt。项目子页仍用原生 Inspector。
- 最近对话只显示标题、项目和最近活动时间。工具和异常状态用图标提示，搜索结果同一行附命中摘要。单条会话的模型、Tokens 和费用在详情里查看；用量统计仍有汇总和排行。
- 首次展开时列表会收窄。系统焦点框可能保留旧宽度并伸进留白，因此用行内焦点线。强调色只用于当前有键盘焦点的行。
- 300 条隔离会话验证通过：[1000pt 浅色](output/conversations-frame-20261130/1000-light-verified/inspector.png) · [1320pt 深色](output/conversations-frame-20261130/1320-dark-verified/inspector.png) · [背景与外框取样](output/conversations-frame-20261130/layout-pixels.json)。点行尾空白可切换会话，右侧可独立滚动，收起前后列表均停在 288pt。也核对了 Esc、搜索排除、统计页入口和跳转项目。临时构建已移除，安装的 Build 31 可执行文件哈希未变。
- [严格构建](output/conversations-frame-20261130/native-qa-build.log)无诊断，[原生全量测试](output/conversations-frame-20261130/swift-test-complete.log) 452 通过、1 项既有交互压测跳过、0 失败。

## 上一轮对话右侧详情与文案 · 2026-11-30

- 点击最近对话的任一行，或统计页的一条高用量会话，打开和项目子页相同的原生右侧详情。左侧仍是原列表。点击另一行切换详情，可用关闭按钮或 Esc 收起。筛选或搜索排除当前会话后收起详情。通过详情里的「在项目中查看」进入对应项目的进度页。
- 两处共用会话信息、用量、错误及改动文件。窄窗打开详情时，统计摘要自动换成两行。当时列表仍显示总 Tokens 和费用。
- 文案检查覆盖原生中英文界面、网页版、README 和现行使用指南。统一「右侧详情」「接力卡」「AI 工作时长」；依赖、AI 总结和授权文案说明具体动作与数据。网页版的 `git fetch` 叫「获取远端更新」，滚动七天的指标叫「近 7 天提交」。官网及演示仅检查，原发布内容不变。
- 300 条隔离会话测试通过。1000pt 浅色中文和 1320pt 深色英文窗口的详情列均为 336pt，关闭前后列表滚动位置均为 288pt。已核对切换选中、费用列可点、Esc 收起、搜索排除选中项、高用量会话及跳转项目。[窄窗](output/conversations-inspector-20261130/1000-final/inspector.png) · [宽窗](output/conversations-inspector-20261130/1320-final/inspector.png) · [统计页](output/conversations-inspector-20261130/1000-final/statistics-inspector.png) · [清理记录](output/conversations-inspector-20261130/cleanup.json)。安装的 Build 31 未改。
- [严格构建](output/conversations-inspector-20261130/strict-final.log)无诊断，[原生全量测试](output/conversations-inspector-20261130/swift-test-final.log) 452 通过、1 项既有压测跳过、0 失败。网页版临时构建和服务端语法检查通过。

## 上一轮对话页统计与性能 · 2026-11-30

- 「对话」默认打开近 30 天，顶部可切 7/30/90 天或全部，工具、项目、模型和状态共用筛选。最近列表展现标题、项目、工具、模型、用量及费用；按行尾箭头可看会话 ID、分项用量、错误和选中会话的恢复操作。标题保留跳到项目进度的入口。
- 「用量统计」以对话数、原始总 Tokens、已记录的缓存读取、本地费用及 AI 工作时长为摘要；提供多指标趋势、项目及模型排行、记录到的对话轮次分布和高用量会话。缺值留空，费用显示未计价覆盖；整条会话按最后活动归期，不把缓存再加进总 Tokens。模型使用本机日志记录的模型。未接网关，也未引入归档历史或未记录的技能与工具调用。
- 旧页在刷新时重复排序、分组并一次性构建全部会话卡片。新版从索引版本生成后台快照，最近列表按需排版，图表只在打开统计时生成。连续输入时保留同范围的上次结果；FTS、短词 LIKE 和内存后备先按范围筛选再限额。索引重建期间后台搜索最新快照；扫描按工作目录批量归属会话，匹配符号链接时只解析一次同路径。
- 实窗验证覆盖展开会话、点击模型排行并回到筛选后的最近列表，输入搜索后仅显示一条命中，清除搜索仍保留模型筛选。分段按钮分别保留自身的辅助功能名称，外层标签会覆盖所有子项，不能用于命名分段组。[最近列表](output/conversations-20261130/perf/new/1000-pictures/recent.png) · [用量统计](output/conversations-20261130/perf/new/1320-pictures/statistics.png) · [轮次与高用量会话](output/conversations-20261130/perf/new/1320-pictures/statistics-bottom.png) · [会话详情](output/conversations-20261130/perf/new/1000-interactions/detail-expanded.png)。
- 同机、同批 300 条会话原生窗口对照：1000 / 1320pt 的前三行同屏从 988 / 1042ms 降到 165 / 201ms；模拟滚动的最长主线程间隔从 198 / 185ms 降到 32 / 32ms。旧版各三轮取中位数，最终版各一轮；测试挂载前已载入会话，不衡量全应用启动或扫描。[实测报告](output/conversations-20261130/perf/RESULTS.md) · [隔离与清理](output/conversations-20261130/perf/isolation.json)。
- [严格构建](output/conversations-20261130/strict-build-final.log)无诊断，[全量测试](output/conversations-20261130/swift-test-final.log) 452 通过、1 项既有交互压测跳过、0 失败。改动只在本地源码，现有安装及真实会话数据未动。

## Build 31 · 本地界面修订 · 2026-11-30

- **项目页头。** 原生 Inspector 紧贴工具栏时，860pt 的窗口只有 808pt 可用，项目标题和关闭钮却被排进了上面的 52pt；正文滚动救不回固定页头。把原本在标题卡里的顶部留白移到 `.inspector` 外侧，并去掉窄布局的硬性最小宽度，保留系统分栏。1000pt 和 1320pt 下，四个页签的标题均在工具栏下约 24pt，打开 336pt 操作区后关闭钮完整可见。进度正文滚下约 250pt 后可回顶。[窗口坐标与滚轮记录](output/native-layout-20261130/final-layout-proof.json) · [窄窗实拍](output/native-layout-20261130/project-inspector-verified.png)。
- **设置与页底。** 移除设置窗口里重复的「设置 / ×」，保留系统标题栏和底部「完成」。浅色页面向底部渐变到 `#F4F5F7`；暗色不叠加渐变。[设置实拍](output/native-layout-20261130/settings-verified.png) · [暗色项目页](output/native-layout-20261130/project-dark-verified.png)。
- **首次发现。** 用 `hw.model` 匹配系统声明的 Mac 设备图：本机 `Mac18,5` 对应 Mac mini、Apple M6；无对应资源只显示通用符号和实际型号。设备连到所选目录，扫描后分支显示该目录发现的项目。节点使用 Finder 图标和真实目录名，点击复用 `SystemActions.reveal`。图只使用现有的扫描结果，不额外遍历目录。[首次选择](output/native-layout-20261130/raw/final-discovery-places.png) · [扫描结果](output/native-layout-20261130/discovery-verified.png)。
- **验收与范围。** [严格构建](output/native-layout-20261130/strict-build.log)无诊断，[最终全量](output/native-layout-20261130/swift-test.log) 446 项、445 通过、1 项既有交互压测跳过、0 失败。同步进行另一轮窗口操作时匿名分享卡像素断言曾失败一次，随后[单项](output/native-layout-20261130/png-test.log)和全量复跑均通过。验收只用临时目录；[临时 App 已移除](output/native-layout-20261130/cleanup.json)，安装的 Build 31 仍为原包。没有发布、打开用户的 Finder 目录或更改真实项目库。

## Build 31 · 本机用量对账与旧包清理 · 2026-11-30

- 对账先统一自然日和是否含缓存。Magpie「用量 → 概览」按网关请求统计，排除本地拒绝；「请求」页还可看会话日志。FizzDeck 复盘按已加入项目的本机会话汇总，整个会话归最后修改日。不要把两边相加；同一网关会话 ID 可能对应多个本地 rollout，要先分组再比较。
- 两个已实证的问题：Build 31 的 Codex 索引只扫 `.codex/sessions`，归档后即使属于原项目也会退出复盘；路由别名无法命中模型价格时，tokens 仍计入、费用留空。本次只诊断，未改统计代码。窗口、聚合数字与按 ID 核对结果见仅存本机的[对账记录](output/local-audit-20261130/usage.json)。
- 清理后只保留了 `/Applications/FizzDeck.app`（当时为 `0.9.8 / 31`）。包内容与原候选逐项核对，已从新位置启动并读回原项目库。旧 App、临时 QA 副本及独立安装包已移至废纸篓；下文早期候选和安装包路径是历史位置。源码包、截图、日志和发布记录保留。[原路径与恢复清单](output/local-audit-20261130/cleanup-result.json)。本次未发布新版本。

## v0.9.6 / v0.9.7 / v0.9.8 · 本地候选待实窗验收 · 2026-11-29

准备这些候选时，公开版及 GitHub Latest 为 `v0.9.5 / 28`。当时未提交、推送、签名、公证、发布或部署；没有改官网，也没有覆盖 `/Applications/FizzDeck.app`。

- **Build 29 首次发现。** [候选](output/release-v0.9.6/candidate-r4/FizzDeck.app)实读 `0.9.6 / 29`。首启按位置、发现、权限三步工作；常用目录按需扫描，多选结果可筛选并入库，目录级失败可恢复，根配置原子追加且不覆盖损坏文件。首启默认不关联本机 AI 对话、不申请通知；两项之后可从权限页或设置开启。
- **读权限状态修正。** 最新实现让 `walk` 返回根目录是否实际读取成功，而不是只判断路径仍为目录。新增边界：无可读项目的空目录计入“已读取”，整目录拒绝不计入；按目录重试后仍保留原勾选并只自动选择新增确定工程。[发现专项](output/release-v0.9.6/discovery-tests-r4.log) **15/15** 通过。
- **Build 30 信息呈现与字体。** [候选](output/release-v0.9.7/candidate-final-r2/FizzDeck.app)实读 `0.9.7 / 30`。复盘改为紧凑指标带、按项目堆叠趋势、构成条、图内选择和会话明细；扫描报告增加三段构成与图例；工作台和项目库压缩页头、邻近筛选与结果数。界面标题、说明、按钮和中文正文使用系统字体，中文回落苹方；代码、路径、分支、命令、端口、快捷键、日志和指标读数使用 Obel Mono。
- **Build 31 右侧操作区。** [候选](output/release-v0.9.8/candidate/FizzDeck.app)实读 `0.9.8 / 31`。项目子页继续先展示大卡、指标和列表；点击会话、文件、分支、提交、AI 标记、服务或文档后，主页面轻微收窄，右侧原生 Inspector 展示详情和操作。宽度 300–380pt、默认 336pt；项目头在窄窗自动换成两行。选择身份使用稳定 ID，标记固定状态变化不会清除主卡选中态；切换项目或页签清空操作区。
- **构建与测试。** [Build 29 严格构建](output/release-v0.9.6/strict-build-r4.log)、[Build 30 严格构建](output/release-v0.9.7/strict-build-final-r2.log)和 [Build 31 严格构建](output/release-v0.9.8/strict-build.log)均 0 诊断；Build 31 [全量](output/release-v0.9.8/swift-test.log) **444 项、0 失败、1 项既有交互式图形压测跳过**，候选可执行文件与当前严格构建 SHA-256 相同。`git diff --check` 通过。
- **审核材料。** [Build 29 源码包](output/release-v0.9.6/macos-source.tar.gz)与 [补丁](output/release-v0.9.6/review.patch)；[Build 30 源码包](output/release-v0.9.7/macos-source.tar.gz)、[完整补丁](output/release-v0.9.7/review.patch)与[仅 Build 30 补丁](output/release-v0.9.7/review-build30.patch)；[Build 31 审核索引](output/release-v0.9.8/REVIEW.md)、[源码包](output/release-v0.9.8/macos-source.tar.gz)、[完整补丁](output/release-v0.9.8/review.patch)与[仅 Build 31 补丁](output/release-v0.9.8/review-build31.patch)。Build 31 源码包 SHA-256 为 `8e510fb084bb107562f94ea854662c0696e9cb612ec464570b2a6c1c2004ae56`。
- **隔离副本。** [Build 31 的 r2](output/release-v0.9.8/native-r2)使用 5 个真实临时 Git 项目、15 条本地会话、1 个可还原标记，以及独立 Bundle ID、临时 Foundation home、文件沙箱和窗口观察器。已取得 [1000pt 浅色中文运行页操作区实拍](output/release-v0.9.8/native-r2/raw/1000-light-zh-run-inspector.png)，确认主内容、336pt 操作区、日志和服务操作同时可见。桌面随后锁定；1320pt、暗色、英文、其余详情路径、键盘焦点和 Reduce Motion 尚未完成，因此本轮不能标记为可发布。

## 官网动态工作台 · 2026-11-29 · 已部署

[FizzDeck 提交 `038c426`](https://github.com/CClishan/Fizzdeck/commit/038c42639ce76f15a05a497aab015e4945ff6b40) · [koroo-blog 提交 `048afd8`](https://github.com/CClishan/koroo-blog/commit/048afd80fe9e6fd7e3b4cb53524ab99c5d5d7c88)。

- 首屏 Studio Display 屏幕改为 760 × 495 的 stageshow 工作台：1.7 秒后 Studio Atlas 换成“对话前先留个标记”，时间滚到“刚刚”，展开“已留标记”，停在完成态；减弱动效直接显示结果。`section#views` 的三张原生截图同时换成三个 540 × 352 的 stageshow 场景。
- 中英文文案由 `src/landing/i18n.js` 提供，语言切换同步工作台内部标题、时间和标记；图注与元数据改为“动态界面示意”，no-JS 不再引用旧实拍。导出资源从 13 项降到 5 项，首屏只保留 Studio Display 机身与动态界面脚本。
- FizzDeck `npm run build` 通过。线上 `/fizzdeck` 的 HTML SHA-256 为 `ddee7957e2cc4f7e881e1312470c3257fa6e765c2c1a60339b852febe3a4471d`，与本地一致；`landing-B_4m4VVz.js`、`landing-Ckczdvfr.css` 和 `jsx-runtime-CoGCbfok.js` 也与本地逐字节相同。
- Chrome 线上验收覆盖 1440 / 390、中英文、语言切换与减弱动效；工作台动效前后状态正确，无横向溢出、控制台错误或 404。页面版本仍为 v0.9.3 / Build 26，下载仍指向 `releases/latest`，本次没有发布新的原生版本。

## v0.9.5 / Build 28 · 已公开（历史版本）

[GitHub Release](https://github.com/CClishan/Fizzdeck/releases/tag/v0.9.5) · [双语发行说明](docs/releases/v0.9.5.md) · [审核索引](output/release-v0.9.5/REVIEW.md)。2026-11-29 14:30（上海时间）公开。Build 27 合并随 Build 28 分发，没有单独发布。官网未部署。

- **公开安装包。** [FizzDeck-0.9.5-arm64.dmg](https://github.com/CClishan/Fizzdeck/releases/download/v0.9.5/FizzDeck-0.9.5-arm64.dmg) 为 **7,909,296 字节**，[SHA-256 文件](https://github.com/CClishan/Fizzdeck/releases/download/v0.9.5/FizzDeck-0.9.5-arm64.dmg.sha256)记录 `f73ebd924f3ec834b251c31a4c70e78e097f262d632a9b50d6d6fa104a5a68ff`。只读挂载核对 `0.9.5 / 28`、arm64、macOS 26 起、双语资源、Obel Mono 四个字重及三个 App Intents；DMG 与代码签名完整性均验证通过。ad-hoc 签名，无 Team ID，未经 Apple 公证。公开后[匿名重新下载两个附件](output/release-v0.9.5/publish/public-verification.json)，字节与[草稿验收](output/release-v0.9.5/publish/verified-draft.json)一致；网页和 API 的 Latest 均指向 v0.9.5。GitHub 草稿的浏览器下载地址使用 `untagged-*`，核对时应按资产 ID 下载；公开传输超时可续传，最终以完整包摘要为准。
- **提交与 CI。** 实现提交 [`6c447c9`](https://github.com/CClishan/Fizzdeck/commit/6c447c9dd36122141b8fee7cd7d70e061d66ca69)，正式 tag 指向同步英文构建指南后的 [`d5e2a0b`](https://github.com/CClishan/Fizzdeck/commit/d5e2a0bc6b3fb13f566041334ddffc06f8af3b7c)，265 个生产构建输入逐项相同。[从提交归档的严格构建](output/release-v0.9.5/publish/source-clean-strict.log)零警告、零错误。[主分支 CI](https://github.com/CClishan/Fizzdeck/actions/runs/46232841722)与[标签打包](https://github.com/CClishan/Fizzdeck/actions/runs/46232903372)均通过；托管原生 CI 为 433 通过、1 跳过、0 失败，跳过项是已在本机两种语言实跑的交互表格压测。仅验证包和公开下载，未改已安装应用或真实数据；四张用户素材按原 SHA 保留。

- 增加独立复盘路由与 `⌘4`；工作台、对话页与侧栏共享入口。1000pt 的四项指标为两列，1320pt 为四列，只有「分享卡」使用 Sheet。项目库批量岛与分段控件使用原生玻璃标识；减弱动效时批量岛淡变。周历和展开侧栏的浮卡使用同窗浮层与内存数据，保留直接点击和键盘回焦；复制在点击时按标准路径脱敏。
- 保留 agy 的玻璃合成调整：分段和批量岛将玻璃直接应用于内容，浮卡的中性色底提高正文与控件的可读性。当前 265 项生产源码、资源及脚本等与[实拍包源码指纹](output/release-v0.9.5/native/source-proof.json)一致。[严格并发构建](output/release-v0.9.5/strict-build.log)无诊断；[简中](output/release-v0.9.5/test-zh.log)与[英文](output/release-v0.9.5/test-en.log)各 **434/434，无跳过**，千行表格 **60.2 / 60.0 FPS**。
- 40 张隔离窗口原图逐张核对，含两个窗宽、浅暗、中英下的复盘、单层分享卡、批量岛与两处浮卡。审图拼图曾指向旧文件；已从新的原图重建。[1320pt 暗色简中复盘](output/release-v0.9.5/native/raw/recap-1320pt-dark-zh-Hans.png)首拍被偶发侧栏浮卡遮住会话表，仅替换这一格。单靠 AX 已存在预览不等于像素已合成，浮卡和批量岛都额外核对原图文字。
- [前台指针补测](output/release-v0.9.5/native/spot-check/pointer/result.json)：侧栏和周历目标停留后显示、移开消失，窗口和键盘焦点均保持；浮卡打开时直接点周历活动仍进入详情。此组与通过辅助功能动作打开的矩阵分开。所有隔离进程已退出，真实应用及真实数据未访问。VoiceOver 实际朗读、系统减动效动画和真实外部动作仍留作手测。

## v0.9.4 / Build 27 · 审核基线，改动随 v0.9.5 发布

[审核索引](output/release-v0.9.4/REVIEW.md) · [双语发行说明](docs/releases/v0.9.4.md) · [本地补丁](output/release-v0.9.4/review.patch)。基于 Build 26 发布后的 `main`（`d152032`），未单独发布。

- 光栅落地侧栏磁盘和 AI 状态、AI 费用、空间构成、两张热力图、详情页头。周历用六条细线分七天，保留项目色细边和淡底；行尾次要动作仅在悬停或聚焦时显影，首条主推动作常显。空态纹理均为静态中性色。新增 Obel Mono 30pt 大数字及双语 10pt 顶标，保留四层色彩和减动效规则。
- [严格并发构建](output/release-v0.9.4/strict-build.log)无诊断。桌面解锁后，[简中](output/release-v0.9.4/test-zh.log)、[英文](output/release-v0.9.4/test-en.log)全量各 **418/418，无跳过**，千项目表格滚动分别为 **60.1 / 60.0 FPS**。首轮设置中文 CLI locale 暴露 Git 上游错误的英文匹配缺陷；对需要分类的 Git 调用固定诊断语言，应用消息仍跟随界面语言。
- [隔离验收](output/release-v0.9.4/native/EVIDENCE.md)：解锁后补齐工作台 8/8 原图，逐张核对了通透周历、磁盘条及中英文文案。另拍热图、项目头、空工作台与 Tab 显影；尚无真实 CLI 活态或 VoiceOver 朗读证据。两张浅色中文首拍误入详情页，从矩阵剔除后按实际屏幕像素重拍。隔离窗口用应用自证、前台 PID、WindowServer 窗口号与遮挡互相核对：Launch Services 对直接启动的隔离副本可能返回空 Bundle ID。
- 组装的[原样包](output/release-v0.9.4/native/stock-proof.json)和[取证包](output/release-v0.9.4/native/build-proof.json)均实读 `0.9.4 / 27`，两包对应同一源码指纹。编译阶段采用独立 Foundation home，运行时再用 GUI 文件沙箱；直接用 GUI 的严格文件策略套住 SwiftPM，构建服务会在写临时状态时被拒。双语 XCTest 的 locale 参数随测试目标链接，隔离子进程不继承父进程自定义变量。
- 已有[原生 SwiftUI 离屏样张](output/release-v0.9.4/component-proofs/README.md)。固定 520pt 的样张曾压缩周历长名；按实际纵向滚动区不限制高度后，浅中、暗英两张的四行名称都在活动块内。[离屏 AX 对照](output/release-v0.9.4/focus-proof/README.md)读到静止态按钮及菜单，AX 激活成功，程序化聚焦首帧按钮完整显现；真实 Tab 和窗口帧率已复验；菜单选择和 VoiceOver 朗读仍留作手测。[隔离包与续拍步骤](output/release-v0.9.4/native/RESUME.md)。

## v0.9.3 / Build 26 · 已公开，官网已部署

[审核索引](output/release-v0.9.3/REVIEW.md) · [中英文 App 与官网原图包](output/release-v0.9.3/FizzDeck-v0.9.3-Build26-review.zip) · [本轮文件清单](output/release-v0.9.3/git-files.txt) · [发行说明](docs/releases/v0.9.3.md)。Build 24–26 合并随 v0.9.3 分发。审核后修正复盘趋势的英文日期和表头，官网两处搜索文案统一为 `English & Chinese search`。

- **原生语言。** 设置 → 通用支持跟随系统、简体中文和 English。界面与 `Plain English` / `Git Terms` 分开选择。实点选择 English 后，已打开的设置和工作台即时更新；再次启动同一隔离 Bundle ID，没有传入语言参数，仍为英文。[重启记录](output/release-v0.9.3/native/language-restart.json)。保留用户数据、CLI 和扫描键；窗口、后台操作、菜单和导出使用当前界面语言。四个 [Obel Mono 字重](output/release-v0.9.3/native/font-proof.json)均来自当前包。
- **实际界面。** [1000pt 浅色工作台](output/release-v0.9.3/native/1000-light-en-workbench-checked.png)与 [1320pt 暗色 Git 页](output/release-v0.9.3/native/1320-dark-en-pro-version-checked.png)均取自前台。窄窗首次复核发现周复盘挤掉主标题，改成空间不够时独占下一行；缩短项目库搜索提示，完整搜索范围保留在悬停说明里。十列表格保留原生横向滚动，两种宽度按真实列标题测量。重新核对工作台、详情四页签、库、表头、设置、⌘K、接力与分享。菜单、匿名复盘和项目战报均为英文。四张真实分享 PNG 均为 1280 × 800，[每次复制后立即还原原剪贴板](output/release-v0.9.3/native/clipboard.log)。
- **本地官网候选。** 英文页的 Workbench、Progress、Version、Doctor 来自 Build 26 的隔离前台窗口；中文页继续用已发布的 Build 23 中文照片并标明来源。静态 HTML 只预载显示器机身，避免英文页重复下载中文屏幕图。独立网页目录构建并导出 HTML + 13 个资源。Chrome 1440/390px × 两种语言共 20 组主副标题均两行；零溢出、零控制台错误。英文首屏两图 127,946 字节，中文 114,922 字节。[浏览器记录](output/release-v0.9.3/web-final/verification.json)。
- **验证。** [全新严格并发构建](output/release-v0.9.3/strict-final-clean.log)零警告、零错误；[全量 XCTest](output/release-v0.9.3/swift-test.log) 与 [英语偏好复验](output/release-v0.9.3/en-host-test.log)均为 **410/410、无跳过**。千项目万会话检索 P95 为 0.58ms；千行表格 180 帧 / 3.01 秒（59.8 FPS）。[独立原样二进制](output/release-v0.9.3/native/stock-binary-smoke.json)实读 0.9.3/26，运行文件与组装文件 SHA-256 相同。
- **隔离。** GUI 在业务代码运行前进入内核沙箱，测试使用独立且已核实的 Foundation home。三个受保护根只从父目录读取根元数据。安装包、封存 Wave 086 均零事件且根元数据不变。17 项快照中 16 项一致，真实 `.repodeck` 根目录时间变动，两个验收时段合计记录 24 条 FSEvents 通知；事件不提供写入 PID。没有打开、读取、回写真实配置文件。验收进程均已退出。[隔离记录](output/release-v0.9.3/isolation-verification.json)。
- **验收踩坑。** 不要把翻译后的占位词写成真实进程名或 SQLite 会话标题，否则已显示结果切语言时会固化旧文案；保留原始空值，到展示时翻译。锁屏不能证明前台外观，千行测试也曾拿到零帧；正式官网四图和上述完整测试均在桌面解锁后重取。浏览器复验在切换语言后等待新图解码再刷新，仍检查所有网络失败。

- **发布复核。** 在中文 macOS 上实拍英文复盘，横轴依次为 `Nov 23`、`Nov 25`、`Nov 27`、`Nov 29`；`Agent time` 列实测 94pt，标题完整。[复盘原图](output/release-v0.9.3/publish/recap-en-zh-host.png)。Chrome 复验两处搜索文案在 390/1440px 的段落高度与改前相同。英文 XCTest 的独立子进程曾因硬编码中文断言失败，现依实际界面语言校验同一个云端领先数。
- **公开安装包。** [v0.9.3 / Build 26](https://github.com/CClishan/Fizzdeck/releases/tag/v0.9.3) 已设为 [GitHub Latest](https://github.com/CClishan/Fizzdeck/releases/latest)，非草稿、非预发布。`FizzDeck-0.9.3-arm64.dmg` 为 **7,690,646 字节**，SHA-256 `3f4b95ef467cc18f836aa20be43365e2afcec11c2030c707b5a8832bd5ed306f`。从草稿下载后只读挂载，验证版本 0.9.3/26、arm64、两套语言资源、四个字体和三个快捷指令；严格签名、DMG 校验均通过。应用为 ad-hoc 签名，无 Team ID，未经 Apple 公证。公开后再次[匿名下载并逐字节核对](output/release-v0.9.3/publish/public-verification.json)。
- **提交与构建。** tag 指向 [`cd336e1`](https://github.com/CClishan/Fizzdeck/commit/cd336e183d4cca360b8030b80e0868d4b3dc7eca)，自上次发布后主分支的 158 个路径已核对。[从 tag 源码空缓存严格构建](output/release-v0.9.3/publish/tag-clean-strict.log)无诊断；中英环境全量各 **411/411，无跳过**。[主分支 CI](https://github.com/CClishan/Fizzdeck/actions/runs/46168310575) 和 [tag 打包](https://github.com/CClishan/Fizzdeck/actions/runs/46168868141) 均通过。托管 tag 测试：411 项中 410 通过、1 跳过、0 失败；需要交互式 WindowServer 的压测已在本机两种语言全跑。
- **官网生产验收。** [官网提交 `12642ec`](https://github.com/CClishan/koroo-blog/commit/12642ec0f456dad7845d1e79c26a22769f8b5a10) · [Vercel 部署](https://vercel.com/cclishans-projects/koroo-me/HuL5Pd6YyPeqPGC7pPE42dkZMfBD)。[正式域名](https://koroo.top/fizzdeck)的 HTML 与 13 个依赖均与审核产物逐字节相同，页面 SHA-256 `7fb9033d46260f8d134041c3af0bc637b21b4fe43a8db78a8a31a0d23e518787`。Chrome 在 1440/390px 验证中英四态，20 组标题均两行，无横向溢出、无控制台错误；两个搜索段落未增加高度。中英桌面的下载按钮均实点直达本版 Release。[线上四态实拍](output/release-v0.9.3/publish/browser/verification.json)。
- **本次发布隔离。** 只从父目录取元数据；有变化的根：/Users/a003/.repodeck，无法据此归因。未使用剪贴板，验收 GUI 已退出。[快照](output/release-v0.9.3/publish/release-isolation.json)。

## v0.9.2 / Build 25 · 本地审核通过，未单独发布

[审核索引与实拍](output/release-v0.9.2/REVIEW.md) · [发行说明](docs/releases/v0.9.2.md) · [相对 Build 24 的差异](output/release-v0.9.2/review.patch)。起步时核对了已审核 Build 24 的 12 个文件指纹。本轮未提交、发布或更改官网；公开版仍为 v0.9.0 / Build 23。该工作树已通过审核，作为 Build 26 的基线。

- 菜单栏最多列三个关注项目，AI 正在工作者优先，再看最近真实对话。可直接在终端继续最近可恢复的会话、打开项目、查看该项目体检，或一键复制默认接力卡；「其他接力卡」有报错和交接说明两种。只使用已有索引和内存状态；标签在已知期限到达时才唤醒。[实测](output/release-v0.9.2/native/copy-verification.json)：主窗口最小化时复制三种卡均有状态栏反馈，分别遮盖 2、1、1 处测试凭据；五个隔离项目的 20 个工作文件和 Git 引用未变。
- 进度时间线在未固定的快照过期前 1–4 天显示天数，可就地固定。工作台按关注项目汇总仍可回退的重要标记，忽略只作用于本批标记 ID。[重启复验](output/release-v0.9.2/native/mark-verification.json)：固定状态及对应 Git 引用保留，已忽略的标记不再提醒，同项目新标记仍提醒且可直接固定。相对时间与紧凑数量统一为 `16 分钟前`、`25 万 tokens`。
- [严格并发构建](output/release-v0.9.2/strict-build.log)零警告、零错误；[395 项测试](output/release-v0.9.2/swift-test.log)全部通过、无跳过。万会话检索 P95 0.66ms，千行表格 59.9 FPS。独立[原样二进制冒烟](output/release-v0.9.2/native/stock-binary-smoke.json)实读 `0.9.2 / 25`。未通过日常终端实际打开 AI 会话；菜单可用状态、选择与 CLI 路由另有测试。
- 真机发现并修复两处单测最初未暴露的问题：菜单栏标签在布局时反复更新当前时间，触发 AppKit 状态项反复重排；改为等到明确的过期时间再唤醒，[一次前台观测](output/release-v0.9.2/native/menu-responsive.json)从按下状态项到可见菜单为 0.182 秒（含探针开销）。旧标记里的 `/private/tmp` 与项目索引里的 `/tmp` 曾导致工作台漏报；按项目统一的路径规则匹配和归组后，两条提醒都在原生工作台出现。
- [隔离核对](output/release-v0.9.2/isolation-verification.json)：验收 GUI 使用启动前沙箱；全套测试使用独立、经 Foundation 核实的 home。三个受保护目录只从父目录取根元数据。安装包和封存 Wave 086 均无事件或根元数据变化；16 个快照项中 15 个一致，真实 `.repodeck` 的目录时间变动，实时观察到 36 条通知，含扫描和会话缓存活动。FSEvents 不提供写入 PID，未查读或回写其中任何文件。[剪贴板](output/release-v0.9.2/native/clipboard.log)原有三种表示已逐字节还原，验收实例均已退出注销。

## v0.9.1 / Build 24 · 本地审核通过，未单独发布

[审核索引：项目库实拍与 16 张分享卡原图](output/release-v0.9.1/REVIEW.md) · [发行说明](docs/releases/v0.9.1.md) · [本轮 Git 文件清单](output/release-v0.9.1/git-files.txt)。基于 Build 23 发布后的 `main`（`35103ee`）；公开版本及官网仍为 Build 23。本轮未提交或发布。

- 项目库打开「封面」后，有图项目保留原图，无图项目按稳定项目色及近七天的提交、对话绘制光栅。六个样例中有两张自定义封面、三个活跃项目和一个空闲项目。1000pt 两列、1320pt 三列，浅暗四组的 24 个头图外框[实测均为 64pt](output/release-v0.9.1/native/gallery-verification.json)；关闭封面仍为紧凑卡。
- 项目「进度」可分享所选目录最近七天的战报。复盘与单项目共用一个渲染器：默认匿名、彩色、带右下角 `fizzdeck`，可选 Mono 或关闭角标。点分日期保留跨年年份，非零 ASCII 尾段可见；带未计价副行时三项指标相邻基线实测都是 41pt。[16 张导出](output/release-v0.9.1/native/share-verification.json)均为 1280 × 800。验收发现只对 SwiftUI 视图去色仍有最多 5 级 RGB 通道差，改为单通道灰度编码后八张 Mono 的通道差全部为零。
- [严格并发构建](output/release-v0.9.1/strict-build.log)零警告、零错误；[完整测试](output/release-v0.9.1/swift-test.log) **381/381，无跳过**。千项目、万会话检索 P95 0.78ms。锁屏时千行表格压测拿不到 WindowServer 帧；桌面恢复后重新全跑，3.01 秒采到 181 帧（60 Hz），四张正式项目库图也均取自前台窗口。[独立启动冒烟](output/release-v0.9.1/native/stock-binary-smoke.json)实读 `0.9.1 / 24`，运行中的可执行文件与组装包 SHA-256 相同。
- [隔离核对](output/release-v0.9.1/isolation-verification.json)：GUI 在业务启动前启用内核沙箱，测试另用经 Foundation 核实的临时 home。只从父目录读取三个受保护根的元数据。安装包与封存的 Wave 086 未见事件或根元数据变化；15 个快照项中 14 个一致，真实 `~/.repodeck` 的目录时间有变化。全时段监测到该目录 73 条通知，可辨认出扫描、会话及提交缓存等活动。FSEvents 不提供写入 PID，未读取真实文件内容或回写缓存。验收实例均已退出；[剪贴板](output/release-v0.9.1/native/clipboard.log)的一个项目、三种表示最终与原始备份逐字节一致。

## v0.9.0 / Build 23 · 已公开，官网已部署

[GitHub Release](https://github.com/CClishan/Fizzdeck/releases/tag/v0.9.0) · [官网](https://koroo.top/fizzdeck) · [发行说明](docs/releases/v0.9.0.md) · [本机验收原图](output/release-v0.9.0/REVIEW.md)。tag 源码 [`a62b2f7`](https://github.com/CClishan/Fizzdeck/commit/a62b2f73f6c3b57a32c1216f0b9391db2df17764) 与 231 个审核文件的指纹逐一核对。

- 原生包的四字重 Obel Mono 共 823,012 字节，从 OTF 读到正式 PostScript 名称与 SIL OFL 1.1。App / SwiftPM 使用各自随包资源。CoreText 逐字符验证 Latin、数字和 `⌘` 用 Obel，中文与全角标点用同字重系统中文字体。泛用系统级联可能把 Bold 配成 Semibold；取系统实际的中文 UI 字体作为首个后备，保留系统后备。字体 OFL 和 Kubai MIT 原文均已入包。
- [严格并发构建](output/release-v0.9.0/strict-build.log)零警告、零错误；[全套 372 项](output/release-v0.9.0/swift-test.log)通过，未跳过，含 25 项设计系统、10 项分享测试。最终千项目万会话检索 P95 0.61ms，千行原生表格 59.0 FPS（60 Hz，3 秒）。[包内检查](output/release-v0.9.0/bundle.json)：arm64、版本 0.9.0/23、四个字体、94 个图标、三个系统动作。
- [1000 / 1320pt 浅暗实拍](output/release-v0.9.0/native/QA.md)：长英文名在展开侧栏和窄行动区提前省略，现按可用宽度换行或将状态胶囊另起一行；周历、复盘和光栅/ASCII 分享卡均实拍。取 WindowServer 窗口 ID 和前台状态，另作[不含验收代码、二进制哈希相同的隔离冒烟](output/release-v0.9.0/native/stock-binary-smoke.json)。未启动或检查已安装 App，不读取真实 `.repodeck`，也未读写封存的 Wave 6 目录。
- [官网浏览器结果](output/release-v0.9.0/web-work/latest-final-build23/verification.json)：四张本版亮色真机图、双语精简文案；Chrome 四组合共 20 组主副句全为两行，零溢出、零控制台错误。首屏两图 114,922 字节，另三图延迟加载。独立无 Swift 缓存目录构建后，用产品仓 `public/` 的清单与导出脚本在隔离官网目录复验，[HTML 与九个依赖逐字节相同](output/release-v0.9.0/site-manifest.json)。保留伴生工作台既有入口和资产。
- 验收踩坑：全套测试若整体再套系统文件沙箱，回环 SSH 和独立 CLI 进程识别用例会受影响；[额外沙箱尝试](output/release-v0.9.0/swift-test-extra-sandbox.log)有失败。正式全跑先以 `realpath` 核对 Foundation 的隔离 home，再采用 SwiftPM 常规测试环境，所有用例均通过。GUI 的启动前沙箱保持生效。网页扫描只带所需网页输入。
- **托管 CI：** 发布测试 372 项中 371 通过、0 失败，跳过需要 WindowServer 的千行压测（本机已通过）。[分支 CI](https://github.com/CClishan/Fizzdeck/actions/runs/46141685209) 初次在依赖真实睡眠的防抖突发测试失败；相同 tag 测试通过，本机隔离定向连跑六次通过，分支原生作业在同一提交重跑成功。
- **发布验收：** [tag 流水线](https://github.com/CClishan/Fizzdeck/actions/runs/46141685248) 生成两项资产。草稿只读挂载后实读 `0.9.0 / 23`、`com.a003.fizzdeck`、macOS 26.0、arm64，严格签名和 DMG 校验通过；四个字体、对应许可、94 个图标及三个动作元数据均匹配。公开后[匿名重新下载](output/release-v0.9.0/publish/public-verification.json)，两份文件与草稿逐字节一致。
- **公网验收踩坑：** DMG 首次下载的 35 秒时限不足，完整重下后与草稿及旁置 SHA 一致。Chrome 会在锚点和语言 URL 改变后重新请求站点图标；连续导航可取消上一次请求。等待在途请求完成再发起下一步，[正式域名四组复测](output/release-v0.9.0/publish/browser/verification.json)无请求失败，保留了全部错误检查。

| 项目 | Build 23 发布时状态（历史） |
|---|---|
| 公开安装包 | [v0.9.0 / Build 23](https://github.com/CClishan/Fizzdeck/releases/tag/v0.9.0) 已设为 [Latest](https://github.com/CClishan/Fizzdeck/releases/latest)，非草稿、非预发布。`FizzDeck-0.9.0-arm64.dmg` 为 **7,394,979 字节**，SHA-256 `8c857280db865fe472721dedb640538c528c0c153d1e1021d02869a04ffe4ee2`；内含 App 为 ad-hoc 签名，无 Team ID，未经 Apple 公证。 |
| v0.8.0 / Build 16 | 公开 `FizzDeck-0.8.0-arm64.dmg` 为 **6,726,887 字节**，SHA-256 `4f9334184d0596a8fbc20a46e7ab074bd9f40562007900111801079fe8cf58cf`。草稿时只读挂载实读 `0.8.0 / 16`、`com.a003.fizzdeck`、arm64、macOS 26.0、三个动作元数据，严格签名校验通过；公开后匿名重新下载两个资产，字节与草稿一致。签名为 ad-hoc，无 Team ID、未公证。本机带 Finder 排布的候选 SHA `bda4dc4de6d764d57498fed2aa86d648b174e1c0a196c866a07401990283b0db` 不适用于公开包。[发行说明](docs/releases/v0.8.0.md)。 |
| v0.7.5 / Build 13 | 从原有未提交功能冻结独立源码，在其上升级版本：`macos/dist/FizzDeck-0.7.5-Build13-native-source.tar.gz`。源码归档 SHA-256 `414db0f4a29602463b68aa7a6443a020a6d1b79c2e8fee9915a00d83e646ed5c`。独立 `swift test` **264 项通过**。安装包 `macos/dist/FizzDeck-0.7.5-arm64.dmg`，SHA-256 `5378cbc78c863d019961e04c517ee5108af629430431f81d7afeb6bd59fbf844`，挂载后实读 `0.7.5 / 13`，`codesign --verify --deep --strict`、DMG 和旁置 SHA 校验均通过。未公证。 |
| 阶段版本 | v0.7.6 的体检、v0.7.7 的趋势与保护、v0.8.0 的系统集成均随 Build 16 分发。独立 Build 13 安装包、校验和源码仍在 `macos/dist/candidates/v0.7.5-build13/`；不要用 Build 16 源码重建 Build 13。 |
| 官网 | [koroo.top/fizzdeck](https://koroo.top/fizzdeck) 已上线 Build 23。官网[提交 `ce5ff35`](https://github.com/CClishan/koroo-blog/commit/ce5ff35e174c25b6b277e79d5c9bb8d9e17d4953) · [Vercel 生产部署](https://vercel.com/cclishans-projects/koroo-me/HQyr5FnRrYSjvM5GAcfcmnpUThde)；公网页面 SHA-256 `19984fd10b9e47263eab3069a84bedb158f96226d54353f750a73d0d2b10cdf2`。HTML 和九个依赖均与审阅版逐字节一致。Chrome 1440/390px × 中英文复验 20 组主副句皆为两行，无横向溢出或控制台错误。 |
| 本机开发签名 | 已用有效的 Apple Development 身份签好 `macos/dist/development-signed/FizzDeck.app`（`0.8.0 / 16`，原产品 Bundle ID）。严格签名校验通过；同构建的隔离副本在系统「快捷指令」中跑通了全部三项。 |
| 外部验收 | 已实际用 Git 和 `gh` 推送源码、触发 CI 并发布。当前只有 Apple Development 测试身份，缺 Developer ID Application 与 `NOTARY_PROFILE`。v0.5.3 和 v0.7.4 的原地升级及状态保留、完整 VoiceOver 朗读尚未实测。 |

**前版官网样机（Build 16 历史）：** 原 Studio Display 与 Mac Studio 中展示真实 Build 13 工作台；其余三张为进度、版本和体检。此前已在 390px / 1440px 核对贴图、中英文和下载；WebP 边缘是 `#f6f6f6`，与展台背景同色。Build 16 文案沿用这组图片并标明截图来源。[本地预览](http://127.0.0.1:52020/landing.html)；其下载入口与公网均使用 `releases/latest`。已在 Latest 更新后部署新版文案。坐标见[官网验收](src/landing/REHEARSAL.md)。

Build 16 发布准备时再次用 Chrome 在 1440px / 390px 各点击切换中英文，核对下载地址、版本、截图来源和屏幕贴图位置，四种组合均无横向溢出。官网导出仍为 HTML + 9 个依赖，8 个依赖与线上相同；部署只需替换 HTML 并新增带内容哈希的文案脚本。对应补丁在 `output/release-v0.8.0/koroo-fizzdeck-0.8.0.patch`，浏览器记录在 `output/playwright/fizzdeck-v0.8.0/`。不要将 Swift 编译和测试的临时目录混入 Tailwind 的网页构建目录；本次网页产物从独立、无编译缓存的源码目录生成。

## Wave 087 视觉验收（0.8.6 / Build 22，独立本地审核）

[本机隔离预览 App](output/wave-087/preview/FizzDeck.app) · [实拍与分享原图](output/wave-087/native/QA.md) · [相对 Build 22 的独立补丁](output/wave-087/review.patch) · [验贴与哈希](output/wave-087/review-verification.txt)。预览使用同目录树的 `preview-data/`，保留当前位置即可双击。默认五个样例项目；没有读取日常项目或会话。

- 94 个 Kubai 模板在 10、12、14pt 均有有效墨迹。纯白工作台的两列行动卡与周历保留细描边；1320pt 浅／暗实拍展开 236pt，1000pt 两种外观都实点折叠至 58pt。四个组合均打开并拍到无遮挡的 900 × 700pt 复盘。
- 初拍发现玻璃侧栏的未选项目偏灰。只提高中性前景，文字实拍对比度由浅色 2.86、暗色 3.22 提至 **7.16:1 / 7.57:1**。29 个隔离目录的长列表滚到底部，页脚固定，行不越过圆角。匿名分享卡用贡献排名分配互异的项目盘颜色；具名卡保留原项目色。两种波形左右留 36pt、底部留 8pt，移除光栅的装饰色雾。实际切换并复制的四份 PNG 均为 **1280 × 800**，默认不含项目名。
- [干净严格构建](output/wave-087/strict-build.log) 0 警告、0 错误；[全量测试](output/wave-087/swift-test.log) **368/368，通过且无跳过**，含设计系统 21 项与分享 10 项。千项目／万会话查询 P95 0.76ms，窗口压测 60.0 FPS。`git diff --check` 通过。补丁只包含原生视觉、图标依赖、设计规范和本轮交接，用封存源码在临时目录验贴后逐文件核对内容和权限。
- [隔离核对](output/wave-087/isolation-verification.txt)：整轮选取的 1,839 个受保护路径零变化；复制过 PNG 的阶段按类型逐字节还原剪贴板。临时实例已退出、注销，日常进程保留。预览可执行文件与最终实拍的可执行文件 SHA-256 相同。
- 踩坑：在仓库内持久保留隔离预览目录时，`realpath` 也需要读取祖先目录元数据。首个探针在业务启动前退出，未连接 AX；只增加对指定祖先目录的元数据读取后验证通过，真实配置、安装包和 Git 仍不可读写。截图使用精确窗口 ID 及 `-a` 排除附着窗口，同时核对顶层标题、窗口列表和 PNG 的实际内容。
- Wave 6 原先缺失的[1000pt 暗色复盘补拍](output/wave-086-retake/README.md)使用原冻结可执行文件和旧图标，单独归档。其原文保留下方历史状态；`output/wave-086/build22-source.tar.gz` 与 `output/wave-086/review.patch` 哈希均未变。未改 `src/`，未提交、推送、打 tag、签名、发版或部署。

## v0.8.6 / Build 22（本地候选，待审核）

- Build 21 已审核。开始 Wave 6 前封存[完整源码](output/wave-086/build21-source.tar.gz)，527 个路径与审核版[逐字节一致](output/wave-086/baseline-verification.txt)。公开 [Latest](https://github.com/CClishan/Fizzdeck/releases/latest) 仍为 v0.8.0 / Build 16。
- [四层色彩规则](docs/COLOR_RULES.md)统一浅暗重点色、语义状态和六个项目色。导航与分段用灰阶，反馈用小圆点或轻胶囊，项目手动标签保留色点。移除背景、分享卡及详情头部光晕；Git 和还原共用差异行，只给增删文字着色。工作台标题下直接并排放「接着做」和「需要你看一下」，周历铺满一行，运行／健康无内容时不占位。
- 点击近七天摘要打开复盘。费用随周期切换；按工具只有一类时显示金额与占比、不画环。指标折线为灰阶，趋势和表头改中文。上期对话不足 3 次、估算费用不足 $0.50，或增长超过 200% 时隐藏相应涨幅；保留的百分比取整。
- 干净[严格并发构建](output/wave-086/strict-build.log) 0 警告、0 错误；[全量测试](output/wave-086/swift-test-verified.log) **365 项全过、0 跳过**。千项目／万会话检索 P95 0.61ms，原生表格实测 60.0 FPS。额外对测试及其子进程施加文件沙箱时，回环 SSH 与临时 CLI 进程识别两例失败；最终以独立测试主目录重跑全部用例。这不改变下述真机 App 从构造阶段生效的隔离。
- [原生截图与走查](output/wave-086/native/QA.md)：摘要由同一窗口根部呈现复盘。修复前 1000pt 主窗被撑到 1308pt；修复后两种宽度、两种外观均保持原宽，复盘 900 × 700pt。窄窗周历完整显示 `Boreal Lab`、`Field Notes` 和 `Rendu Process — Cinematic Timeline`。八张必需截图中七张有效；1000pt 暗色复盘已打开并核对表头和窗宽，但原图被分享卡遮挡，补拍时 macOS 已锁屏。单分类与多分类费用各有额外实拍，不计入这八张。
- [隔离核对](output/wave-086/isolation-verification.txt)：最终构建验证及四组真机走查前后 **1,839 项零变化**。整波起点至结束另有六个真实缓存相关路径在 16:04:48 发生变化，写入方未证实；真实 `roots.json`、`state.json`、安装包、Git 元数据未变，没有回写缓存。所有 QA 副本均已退出、注销，保留用户日常进程。每次先备份剪贴板；1320pt 浅色结束时实际还原，其余无需写入，逐项字节均已核对。
- 隔离踩坑：早两次启动前预检未进入业务。Foundation 可能把临时 home 返回成 `/tmp`，需用 `realpath` 与 `/private/tmp` 比较。只连接有当前 PID 与防护标记的唯一 Bundle ID。截取指定 sheet 仍可能包含附着的子弹窗；应核对前后可见窗口列表和 PNG 内容。锁屏时即使 WindowServer 还列出窗口、录屏已有授权，也不能作为已拍到界面的证据。
- 共享工作树在构建完成后出现了另一组图标、较亮色值与光栅／ASCII 分享卡修改。未覆盖这些工作。本波交付以[冻结的 Build 22 完整源码](output/wave-086/build22-source.tar.gz)为准，含 `#6E5CA8 / #9B89D9` 和原有图标；请勿把共享工作树的新外观用作本波验收依据。 封存副本另做[干净严格构建](output/wave-086/frozen-strict-build.log)；[复跑](output/wave-086/frozen-swift-test.log) 364 通过、0 失败，锁屏时仅跳过先前已通过的窗口压测。139 个 App 源文件的[编译器索引](output/wave-086/compiler-index-verification.txt)与实拍构建逐项一致。
- [本波审核补丁](output/wave-086/review.patch)以完整 Build 21 为底[验贴](output/wave-086/review-verification.txt)，不含旧波次、伴生 Web 或官网改动。仍在本地审核点。

## v0.8.5 / Build 21（本地，已审核）

- 跨 Agent 复盘支持 `7d / 30d / 90d / All`。前三档按本机自然日和上一段等长周期比较；All 无上期。四张等高指标卡、按项目显隐的堆叠趋势、活跃热力图、连续活跃、按工具费用与报错率，以及逐条会话明细均使用本机记录。时长、轮数和测试结果按日志证据显示；缺失留空，未计价会话单独计数。
- 分享卡按审核时补充的参考图改为横版：顶部品牌与周期，左侧放大 AI 干活时长，右侧列估算费用、Tokens、对话数，底部为项目色堆叠面积图。完整保留复盘的逐段数据，最多显示五层，小项目可合为「其他」；全期无时长时明确改画对话趋势。浅／暗两款均由 SwiftUI `ImageRenderer` 输出 1280 × 800 PNG，默认隐藏项目名，仅复制到本机剪贴板。Markdown 与单次同意的纯数字 AI 润色保留。
- OpenCode 数据库暂时忙或短暂读不到时，源文件仍在则沿用上一份快照；源文件不存在时才从索引移除。隔离 SQLite 锁回归覆盖这两种情况。
- 键盘修正后[严格并发构建](output/wave-085/native/keyboard-qa/strict-build.log) **0 警告 / 0 错误**；[全量测试](output/wave-085/native/keyboard-qa/swift-test.log) **361 项，360 通过、0 失败、1 项既有交互压测默认跳过**，比 Wave 4 多 17 项。[分享专项](output/wave-085/share-tests.log) 8 项全过，覆盖浅暗尺寸、匿名像素、路径与密钥脱敏，以及同时间桶的真实分层。
- [隔离原生走查](output/wave-085/native/final-share/qa-observations.txt)覆盖四个周期、三种 Agent、项目筛选、测试胶囊和复盘快捷键。`⌘⇧C` 复制 Markdown，`⌘⇧S` 打开分享卡，Tab 到复制按钮后回车，Esc 返回复盘。该次走查从界面复制的 [浅色 PNG](output/wave-085/native/final-share/share-light.png) 与 [暗色 PNG](output/wave-085/native/final-share/share-dark.png) 均默认匿名，剪贴板各只有一项 PNG，该次原内容逐字节还原。
- [本次键盘实测](output/wave-085/native/keyboard-qa/keyboard-ax.txt)：Tab 和空格打开工作台复盘及切换侧栏；对话可筛选、全文搜索并用回车打开命中项；项目库 `⌘F` 搜索，卡片墙用方向键和回车打开项目；体检可聚焦并发起重新检查；设置可切到「关于」并用「完成」关闭。`⌥⌘←/→` 可循环切换四个项目页签。Worktree 新建弹窗可用键盘打开并取消，未执行 Git 写操作；接力卡从菜单进入预览，三个场景均可键盘切换。VoiceOver 实际朗读与未抽查的原生菜单路径仍待验。
- [旧版升级](output/wave-085/native/upgrades-final.log)：核对 `v0.5.3 / 11` 与 `v0.8.0 / 16` 原 DMG 的 SHA-256 和签名。两条路径都用对应旧版的安装助手替换已暂存的隔离副本并重启到横版分享卡构建 `0.8.5 / 21`；项目、星标、备注、分组保留，`roots.json` 与 `state.json` 逐字节一致。Build 21 包内已核对三个 App Intents 的动作元数据；本机仅有 Apple Development 身份，缺 Developer ID Application 与 `NOTARY_PROFILE`。签名版系统快捷指令与公证在线更新链未验证。
- [官网候选](output/wave-085/landing/site-candidate/)沿用导出脚本，换了工作台、进度、版本与体检四张亮色真机图。[Chrome 记录](output/wave-085/landing/browser-verification.json)覆盖 390px / 1440px 中英文及四图实载字节，未见横向溢出或页面错误。首屏两图 115,222 字节；公开下载仍指向 v0.8.0。旧六页签伴生 Web 工作台保持不动，官网候选未部署。
- 键盘 QA 的两次隔离异常发生在 **15:00:59**（旧辅助功能连接重启旧副本）及 **15:05:30**（另一个包装启动方案未获识别期间）。两次都只观察到真实 `~/.repodeck` 目录、扫描/会话缓存和搜索 SQLite/SHM/WAL 共六项变化，无法确认写入 PID。`roots.json`、`state.json`、已安装 App 和任务仓 Git 元数据未变。旧副本已注销并移开；最终 QA 将防护链接进实际 App，业务启动前由该 PID 验证受保护文件读写均被拒绝，退出后注销并移开副本。[最终受控复测](output/wave-085/native/keyboard-qa/isolation-verification.txt)前后 1,839 项零变化。后续只连接仍在运行、具备当次 PID 证明的唯一 Bundle ID，退出后丢弃绑定。
- 键盘 QA 尝试用 Option 加辅助功能点击打开接力卡时，实际触发了普通复制，系统剪贴板被写入隔离样例接力卡；这一步前没有备份，未能恢复先前内容。后续改从明确的「预览接力卡…」菜单项进入。剪贴板不在文件快照范围内；后续对可能触发复制的验收先保存剪贴板。
- Wave 5 [审查补丁](output/wave-085/review.patch)已纳入键盘修正，以审核通过的 Build 20 工作区快照为底，在独立临时目录[验贴并逐字节核对](output/wave-085/review-verification.txt)。已有修改保留，本地停在审核点，未暂存、提交、推送、打 tag、签名或发布。

## v0.8.4 / Build 20（本地，已审核）

- 接力卡可切换「换工具接着做」「丢给 AI 修报错」「写交接说明」。分别整理目标、改动与 Git 状态，最新可核对的本地或会话报错，以及项目背景和运行说明。预览与复制前脱敏，不写项目文件。底栏 28pt 主动作「复制并打开终端」，菜单可只复制或打开已安装的编辑器。原有 AI 润色仍仅在同意后主动选择，报错原文不进入润色请求。
- Cursor 只读导入已明确归属或经 `workspace.json` 唯一匹配的本地 JSONL 对话；仅在没有导入真实对话时保留同工作区的摘要。OpenCode 只读导入默认位置的 SQLite 对话，消息和片段单独更新也会使缓存失效。两者都进入时间线、中文 FTS5、按文件反查和会话统计，无用量和费用的记录保持空值。Windsurf 保留工作区识别，不接默认 Cascade 历史或自动配置 Hook。格式与其他边界见 [macOS README](macos/README.md#local-agent-conversation-sources-build-20)。
- 严格并发构建 **0 警告 / 0 错误**；全量 **344 项，343 通过、0 失败、1 项既有交互压测默认跳过**。本波新增 17 项，20 项专项回归全通过。`git diff --check`、打包脚本语法均通过；本地 App 包实读 `0.8.4 / 20`。
- 隔离真机走查覆盖三种卡、实际失败输出、脱敏剪贴板、终端按钮与 Xcode 菜单、双工具时间线、中文搜索和文件反查。只向临时 OpenCode 库追加一轮，保持 `session.time_updated` 不动，无需重启或手动扫描即可搜到。未启动外部终端或编辑器，未读取真实工具历史。详见 [原生验收](output/wave-084/native/qa-observations.txt)。
- 本波踩坑：LaunchServices 会覆盖额外传入的 `HOME`。守卫在连界面前即停止首次 QA 副本；后两次以探针验证 `CFFIXED_USER_HOME` 导向临时 Foundation home，再核对各自真实 PID 的临时 `ZDOTDIR`、禁 Git 传输和 npm 配置。npm 的用户与全局配置必须用两个不同的空文件。QA 副本已退出并注销，剪贴板已还原；[前后快照](output/wave-084/isolation-verification.txt)显示 1,839 个受检路径零变化。只留本地改动与 [本波审查补丁](output/wave-084/review.patch)，停在审核点后获得下一波放行，未暂存、提交、推送、打 tag、签名或发布。

## v0.8.3 / Build 19（本地，已审核）

- 版本页新增「并行工作区（Worktree）」：在 `<主仓目录名>-wt/<slug>` 创建独立分支及目录，拒绝覆盖，显示未提交以及相对主分支的领先和落后。右上新建和行尾操作使用 24pt 控件。刷新由进入页面、Git 写入完成或手动触发。
- 合并要求主仓已检出主分支，两侧干净且没有未完成的 Git 操作；拒绝覆盖主仓同名的忽略文件。冲突只尝试中止本次合并，并提供主仓终端和可用编辑器入口。移除前检查该目录及子目录里的进程和 FizzDeck 受管任务；发现未提交或忽略文件时要求第二次确认。确认后内容再变会失效，移除始终保留分支。
- 三处视觉微调已完成：接力卡两个分段组共用主题紫；「自动整理」放在「做到哪了」正文；项目库开关显示「封面」。在隔离原生浅色和暗色 1320pt 窗口走查，实际完成新建、两父提交合并、冲突撤回、脏目录二次确认与取消，以及运行中目录的拦截。冲突样例核对主仓 HEAD、未合并条目和文件内容；Swift 样例展示了 Xcode 菜单项。实际移除由 UUID 临时仓单测执行。[原生记录](output/wave-083/native/qa-observations.txt) · [Git 结果](output/wave-083/native/fixture-verification.txt)。
- 严格并发构建 **0 警告 / 0 错误**；全量 **327 项，326 通过、0 失败、1 项既有交互压测默认跳过**；Worktree 共 21 项，新增 19 项，全通过。`git diff --check`、新文件空白检查、两个打包脚本语法均通过。临时 App 的 Info.plist 实读 `0.8.3 / 19`。
- 本波踩坑：macOS `libproc` 返回 `/private/var`、`/private/tmp` 的实际路径，Foundation 可能去掉 `/private`；检测进程时用 `realpath` 再比较。XCTest 在异步恢复后同步 `waitUntilExit()` 会卡死，改用带超时的退出回调。完全禁止 Git 传输会拦住旧测试的临时 `file` 远端与回环 HTTP/SSH；只给全量测试开放这三种协议，QA 副本和 Worktree 服务仍禁用 Git 传输。
- 两个 QA 副本各有独立 Bundle ID，先验证 LaunchServices 与实际 PID 环境再连接，退出后均注销。临时仓无远端。[隔离核对](output/wave-083/isolation-verification.txt) 比对 1,839 个受检路径，真实 FizzDeck 配置/缓存、已安装 App 和任务仓 Git 元数据无变化。此波未暂存、提交、推送、打 tag、签名或发布，审核通过后进入 v0.8.4。

## v0.8.2 / Build 18（本地，已审核）

- 工作台使用四张等高指标卡，按真实本地会话与 Git 记录显示近 7 天、上期对比与趋势；缺计价或用量时留空，改动文件按项目和路径去重。「接着做」和「需要你看一下」在首屏并排。侧栏、时间线、费用图例与对话行共用项目色。
- 项目库、对话、体检、详情四签和七个弹窗/浮层已迁移。页眉动作 28pt，行尾和项目 Hero 24pt，次要操作收进带可访问名称的原生菜单。项目库保留唯一的「完成选择」；详情重新扫描只在工具栏；设置窗的「×」与「完成」都只关闭设置。移除旧 `FizzIcon` 数字重载并启用源码守门测试，零新依赖。
- 严格并发构建 0 警告 / 0 错误，`git diff --check` 和两个打包脚本语法检查通过。全量 308 项：307 通过、0 失败、1 项既有交互压测默认跳过；本波新增 3 项均通过。临时 App 的 Info.plist 实读 `0.8.2 / 18`。仍在本地未暂存，公开版仍为 v0.8.0。
- 使用 5 个临时 Git 项目和 10 条本地会话记录，在实机测得 `1000×996pt` 和 `1320×860pt`。四组主页面截图：[1000pt 浅色](output/wave-082/final-qa/1000-light-overview.jpg) · [1000pt 暗色](output/wave-082/final-qa/1000-dark-overview.jpg) · [1320pt 浅色](output/wave-082/final-qa/1320-light-overview.jpg) · [1320pt 暗色](output/wave-082/final-qa/1320-dark-overview.jpg)。样本中的操作区无横向裁切，指标与同排项目卡等高；记录了菜单全选、对话全文搜索、命令面板键盘打开项目、设置关闭，以及临时标记的 `README.md` 差异。对比只预览，未执行还原。原始截图和辅助功能记录见 `output/wave-082/final-qa/`。
- **隔离异常（12:20）**：自动化重用了已退出的旧 App 连接，LaunchServices 不带上次命令行的临时 home 重启了旧副本。真实 `~/.repodeck` 的扫描、会话和提交活动缓存及会话搜索索引被刷新；`roots.json`、`state.json` 和 `/Applications/FizzDeck.app` 的大小及修改时间未变。旧副本登记了 6 个真实仓库的后台远端检查；检查 408 项 Git 元数据，只有本仓库 `refs/remotes/origin` 目录时间戳落在异常时段，未发现引用文件、HEAD、暂存区或对象包在该时段更新。未回写真实数据。
- **复测方式**：退出并注销旧副本，把 `CFFIXED_USER_HOME` 和隔离 Git 配置写入新 QA 副本的 `Info.plist` `LSEnvironment`。先用无业务代码的探针确认系统启动会注入，再核对实际 App PID 环境，只连接这个正在运行的 Bundle ID。退出最终副本后，与加固复测前快照相比，10 个受检状态项均未变。留存 [Git 元数据核对](output/wave-082/isolation-incident-git-audit.txt)、`launchservices-preflight.log`、`guarded-environment.log` 和两份状态快照。后续 QA 启动必须先验证 PID 环境；退出后不要重用旧连接。
- 本地结果通过审核后进入 v0.8.3，三处视觉反馈已随下一波落地。未提交、推送、打 tag、签名或部署。

## v0.8.1 / Build 17（本地，已进入下一波）

- 新增 4 档图标、6 档正文/标题字号与 2 档等宽字体、28/24pt 控件、按项目标识稳定分配的浅/暗双色调色板。共用层已提供原生玻璃按钮、页面标题、等高指标卡和微折线；`Panel` 与二级子卡使用统一圆角及留白。
- 设置中 2 处旧突出按钮已迁移；清理 15 处非进度控件的 `.mini`。源码守门测试只允许 `.mini` 直接跟在 `ProgressView(...)` 后。原生玻璃样式在 28/24pt 控件分别补 8/6pt 纵向尺寸，设置标签高度时须扣除这部分。
- 隔离 SwiftUI 组件预览在浅/暗模式量得按钮 28/24pt、图标按钮为同尺寸正方形；指标区域宽 670 和 1000pt 时，四卡均高 128pt。快照见 `output/wave-081/`，用于组件验收；全页面真机验收留到 v0.8.2。
- 严格并发构建 0 警告 / 0 错误；305 项测试中 304 通过、1 项既有图形压测按默认配置跳过、0 失败，新增 9 项全部通过；`git diff --check` 通过。临时 App 的 Info.plist 实读 `0.8.1 / 17`。真实 `~/.repodeck` 与已安装 App 的检查项未变，未提交、推送、签名或发布。
- 收到「继续先推进」后进入 v0.8.2，验收结果见上文。

## v0.8.0 真机与回归

- 合并提交第一次 CI 的提示条测试在固定等待 260 毫秒后过早断言，原提交重跑通过。后续测试改为观察队列实际变动，再验证只移除目标提示；不改发布 App 的行为。

- macOS 26 托管 CI 中，旧的结束会话测试以 `yes` 充当 CLI；该版本的 `yes` 会改写参数，`ps` 看到的 `resume` 与会话 ID 不再是两个参数。测试改用同名可执行文件 `cat` 阻塞读取名为 `resume` 的 FIFO，每次生成独立会话 ID，并核对测试子进程的 PID 后才测试停止。保留应用的精确匹配规则。

最后一笔 Swift 改动后，使用 `-strict-concurrency=complete` 复测：**296 项，295 通过、1 项图形压测默认跳过、0 失败、0 编译警告**；该压测另行在解锁桌面通过。用同一份源码重建开发 App，实读 `0.8.0 / 16`，包含快捷指令元数据。Build 13 的 264 项属于单独源码快照。两个 workflow 通过 actionlint v1.7.12，所有 Shell 脚本通过语法检查，干净 `npm ci` + `npm run build` 通过。[PR CI](https://github.com/CClishan/Fizzdeck/actions/runs/46004663046)、[合并提交 CI](https://github.com/CClishan/Fizzdeck/actions/runs/46005782077) 与 [tag 工作流](https://github.com/CClishan/Fizzdeck/actions/runs/46005894773) 均通过。打包与压测日志在 `output/roadmap-qa-2026-11-27/`，键盘、快捷指令、最终构建与公网校验在 `output/integration-qa-2026-11-27/`，均不入 Git。

- L0 按产品设计跟踪前 8 个关注项目的根目录输入，文件变化仅重检该项目。L1 首扫后覆盖全部关注 Git 项目，串行、单项目 24 小时一次；应用重新激活会补排已到期项。HTTPS 与非交互 SSH 的支持边界见 [云端体检](docs/QUIET_FETCH.md)。L2 只有点击才运行，日志和停止状态跨页共享。端口释放重新核对身份，只发一次 `SIGTERM`；工作台、菜单与命令面板的旧入口不再按端口批量终止进程。
- L1 启动回归全程停留在工作台：10 个手动关注项目均完成检查，实测并发峰值为 1。跨进程复测用真实目录和符号链接：跨午夜不重置，第 86,399 秒仍限流，第 86,400 秒放行。刚挂载的 FSEvents 流可能补送旧 `HEAD` / `index` 事件；现在先核对文件状态，回放旧事件不会触发多余刷新。

- Build 13 独立 bundle + 临时 home：逐个点进「进度 / 运行 / 版本 / 项目信息」，确认选中状态；体检显示 fixture 的缺依赖问题；本周回顾显示 3 个项目并提供复制 Markdown；`⌘K` 搜索获焦。临时项目生成的四张真实截图已用于官网。桌面 1440px、手机 390px，切中英文、图片加载、下载目标、横向溢出与 JS 错误均检查通过。
- 键盘（开发版）：系统「键盘导航」关闭时，旧版本页反复 Tab 仍只会选中提交框。修复后，在有改动的隔离项目中，Tab 依次到文件 Diff、暂存按钮、页签，Shift-Tab 可返回；实际用方向键展开/收起 Diff，空格暂存、回车取消暂存，Git 暂存区恢复为空。干净项目可在输入框和原生分段页签间双向循环。左右方向键切换四页，辅助功能树的选中项与内容一致。`⌘1/2/3` 切换工作台/项目库/体检，`⌘K` 搜索打开项目、Esc 返回均已实测。最终签名构建在进度与版本页的辅助功能树中都只出现一次「项目页签」，版本选中值为 1。VoiceOver 实际朗读、其他页面与弹窗的完整焦点链待验。
- 深链：系统进程投递 `fizzdeck://open` 与 `fizzdeck://handoff`，应用日志确认进入 `run` 和打开接力卡；未受管路径未产生路由。快捷指令：ad-hoc 包可被检索，但运行体检时报 `LinkDaemon.ProcessRegistry.Errors 0`，日志为 `Unable to get teamId`。换 Apple Development 签名后，系统编辑器成功打开指定项目、返回两个项目各自的体检状态，并返回接力卡。返回的 251 字节 Markdown 与剪贴板完全一致。试后还原剪贴板和原有 20 条快捷指令。证据：`output/shortcut-signing-2026-11-27/results.json`。
- 签名排查：开发证书未过期，匹配的私钥也在，但 `codesign` 找不到连接证书与 Apple Root CA 的 WWDR G3。只把系统已验证的 G3 公共中间证书加入登录钥匙串后，Apple Development 即成为有效身份；未更改信任设置。开发签名的[复测步骤](docs/SYSTEM_INTEGRATION.md)不使用公证凭据。临时流程用 `shortcuts run --output-path` 时没有写出文件，因此复制动作的验收取系统编辑器的实际返回文本，与剪贴板逐字节比对。
- 进度图在隔离原生窗口从 14 天（约 $0.20 / 1 次提交）切到 30 天（约 $4.95 / 2 次提交）。周报取消同意无请求，同意后本地测试端点仅收到数字汇总；失败回退。首次基线需保留带 BOM 的 `.gitignore` 首条规则；实测 Git GC 后还原仍可用、暂存区字节不变。
- 压测：1,000 项目 / 10,000 会话，FTS P95 **0.96 ms**；真实表格 **60.1 FPS**，测试进程峰值 **118.8 MiB**。测量方法及样本边界见[复测说明](docs/SYSTEM_INTEGRATION.md)。
- 官网构建从 `public/.vite/manifest.json` 递归导出 landing 依赖，不会把伴生工作台或本机数据推到公开网站。仅需 `npm run build` + `node script/export_landing.mjs /path/to/koroo-blog`。此前截图版首屏 62,644 字节；已部署样机版首屏两张 WebP 共 116,414 字节（旧样机 PNG 为 1,184,186 字节），其余三张延迟加载。伴生 Web UI 保留既有六页签和已有操作，未改为只读。
- 本地构建曾在快捷指令元数据提取失败时提前移走 `macos/dist/FizzDeck.app`；已补回完整 Build 13，并改成先在临时目录组装成功再替换。验收新版使用 `FIZZDECK_DIST_DIR` 指向专用目录，不要退出用户其他副本或写入 `/Applications`。真实 `~/.repodeck/roots.json`、`state.json` 和已安装 App 的 mtime 前后相同。
- ad-hoc 和开发签名验收用的 QA 进程均已退出，临时安装副本已从 LaunchServices 注销并移除。真实 `roots.json`、`state.json` 与已安装 v0.5.3 的修改时间均未变。隔离项目保留一处未暂存的 README 改动，供后续 VoiceOver 走查。

## 继续工作

公开版仍为 v0.8.0，DMG 校验记录留在 `output/release-v0.8.0/public-verification.json`。Build 21 已审核；Build 22 停在本地，待补一张 1000pt 暗色复盘截图并审核。后续补全 App 键盘与 VoiceOver 朗读。取得 Developer ID Application 和公证凭据后，再验公证分发、系统的三个快捷指令和完整在线更新链。

## 网页版对齐 macOS（2026-11-26，本地未提交）

### 视觉

- 建立与原生一致的浅色 / 低饱和炭黑 / 跟随系统三态外观，统一页面、侧栏、卡片、描边、选中填充和玻璃控件 Token；外观保存到浏览器并在刷新后保持。
- 侧栏改为 236px 悬浮卡片与 58px 图标栏双态，星标、分组、运行中状态、磁盘余量和设置入口保持；折叠状态刷新后保持。
- 工作台对齐原生总览：顶部 KPI、继续工作、待处理队列与分类过滤、本周活动时间线、提交热力图、费用构成、运行与健康；待处理项可直达项目页签。
- 项目页对齐紧凑 Header、六页签、项目封面/介绍/技术栈、四项微柱 KPI、服务、日志、最近活动和备注；项目库提供卡片/表格、筛选、闲置折叠、批量工具条；可清理页按项目汇总目录与复制命令。
- 弹窗统一为 macOS 风格：添加项目（根目录、手动路径、系统选文件夹、1–4 层扫描、候选批量加入、移除根目录但保留文件）、命令面板、设置、Toast；移除多余说明和视觉噪声。
- 已验证修复：添加项目根目录文字重叠、详情四项指标被压成 3+1、表格选择态全部行同时选中、命令面板 420px 高度截断、日志 ANSI 控制字符、`favicon.ico` 404、单面板活动区占满整行。

### 能力

- 状态每 20 秒刷新，页面重新可见时立即刷新；端口运行状态每次读取重新探测，避免旧缓存。
- 项目启动/停止轮询、测试运行/轮询、AI 会话继续/结束、星标/分组/重扫/Finder/移除项目、批量星标/分组/同步远程/复制清理命令。
- 命令面板支持项目名、路径、分支、技术栈、分组和动作搜索；`⌘K`、`⌘1/2/3/0`、`⌘R`、`⌃⌘S`、`⌘,` 快捷键。
- 详情页支持 Git 状态/远程/分支/拉取、文档读取、会话过滤与恢复命令、dev/test 日志、测试输出、清理目录；项目封面自动发现并通过 `/api/artwork` 展示。
- 主要文件：`src/App.jsx`、`src/index.css`、`src/components/{Sidebar,Fizz,Dialogs}.jsx`、`src/views/`、`src/lib/`、`server.mjs`、`index.html`、`public/`。

### 本轮验证

- `node --check server.mjs`：通过；`npm run build`：Vite 8.3.8 构建通过，产物写入 `public/`。
- Playwright CLI：`1320×900` 与 `720×700`；浏览器控制台 0 error / 0 warning；`720px` 下 `scrollWidth == clientWidth`，无横向溢出。
- 外观：设置中切换 `浅色 / 暗色 / 跟随系统` 均即时生效；`light`、`dark` 刷新后保持；`system` 在媒体模拟 light/dark 时正确切换；侧栏 `236 ↔ 58` 且刷新后保持。
- 命令面板：输入 `pixloading` 得到单条项目结果，`Enter` 打开项目详情。
- 详情：四项指标同一 `top=408` 一排展示；日志读取到真实 dev 日志，ANSI `ESC` 计数为 `0`。
- 添加项目：扫描 `/Users/a003/dsh-workspace` 发现 1 个 `repo-dashboard`，正确标记「已在看板」，未执行加入或移除。
- 项目库：表格 16 行；选择模式点击首行后只有该行复选框选中，批量工具条显示「已选 1」；可清理页显示 10 个项目、35 个目录、7.11 GB。
- 截图：`/tmp/fizz-qa/workbench-light-final.png`、`workbench-dark-final.png`、`detail-light-final.png`、`detail-dark-final.png`、`add-scan-dark-final.png`、`cleanup-dark-final.png`、`settings-light-final.png`、`palette-search-final.png`、`table-one-selected-final.png`、`workbench-720-dark-final.png`。

### 边界

- 本地验证服务：`http://127.0.0.1:4770`；旧验证服务 `4780` 与用户自己的 `5173` 未改动。
- 未执行真实启动/停止、测试运行、会话继续/结束、星标/分组/同步远程/删除、实际加入根目录或系统文件夹选择器；只验证了对应 UI、扫描与只读状态。
- 未验证低于 720px 的布局；网页不承担 macOS 菜单栏、系统通知、登录时启动、默认终端/编辑器选择和 Developer ID/公证等系统级能力。
- 本轮未 commit、未 push、未部署，也未改动已发布 landing。

## 已发布改造（`v0.3.0`，2026-11-25/26）

### Round 2 · Batch C4：双主题矢量 Logo 与浅色纯色背景（2026-11-26）

- `FizzAsset` 新增 `logo(for:)`：浅色加载 `FizzDeck_logo_light.svg`，暗色加载 `FizzDeck_logo_dark.svg`；`Bundle.main` → `Resources/` → `macos/Resources/` 三路查找，静态缓存，SVG 缺失时回退旧 `FizzDeck_logo.png`。
- 两份原始 SVG 从 `fizzdeck_{light,dark}.svg` 更名为 `FizzDeck_logo_{light,dark}.svg`，并移除自带的白色/黑色整块 `<rect>` 底板，改为真正透明底；`FizzLogo` 用 `scaledToFit()` 直接渲染，不再加 `logoPlate`、白底或描边，18/32/64pt 均无裁切。
- `FizzBackground` 浅色只渲染 `FizzTheme.page`（`#F8F8F7`），不再叠加 `warmGlow` / `coolGlow` 的 `RadialGradient`；暗色保持两处 `0.06` 微光。新增静态 `glowOpacity(for:)` 便于断言。
- `build_and_run.sh` 同时复制浅/暗 SVG 到 `$APP_RESOURCES/`，保留 PNG 兜底。
- 验证：`swift test --package-path macos` 142/142 通过（新增 SVG 双主题加载与浅色无光晕断言）；`swift build --package-path macos --build-path /tmp/fizzdeck-c4-build -Xswiftc -strict-concurrency=complete` 干净构建 0 warning / 0 error；`git diff --check` 通过。
- 隔离 GUI 验收：独立 bundle `com.a003.fizzdeck.c4audit` + 临时 `CFFIXED_USER_HOME`，路径 `/tmp/fizzdeck-c4-audit-o28LNa`，截图前缀 `/tmp/fizzdeck-c4-`。浅色首页与详情页背景为均匀纯色，无粉/紫渐变；浅/暗关于页分别为透明黑线/白线 Logo，无底板方块；浅/暗 `AddProjectsSheet` 的 18pt Logo 清晰、无裁切。验收后已退出 audit app、注销 LaunchServices 注册，无残留进程或 5199 监听。
- 隔离边界：真实 `~/.repodeck` 与 `/Applications/FizzDeck.app` mtime 未变；截图与临时 bundle 未纳入版本控制。C4 只做本地提交，未 push、未提 PR、未发版、未签名/公证/部署。

### Round 2 · Batch C3：P2 微瑕收口与本地分支提交（2026-11-26）

- `CommandPaletteView`：新增 `Support/CommandPaletteLayout.swift`，把行高 43、分区标题 28、列表内边距 12 与最大高度 420 固化为同一套常量；可见高度只落在完整行末尾，空间不足时不渲染末尾孤立的分区标题。默认场景下「命令」分组要么至少露出 1–2 条，要么整组隐藏；新增 3 例布局单测。
- `Formatting.bytes`：小于 1000 字节统一输出 `N B`，与 `WorkbenchMetrics.splitBytes` 对齐；首页 `82 B` 与详情 KPI 不再混用 `82 bytes`。新增 2 例格式单测。
- `FizzLogo`：浅色与暗色都使用圆角 App Icon 底板；暗色为 `white 0.95` + 黑色 10% 描边，浅色为 `white 0.99` + `FizzTheme.stroke` 细描边，「关于」页双态对称且黑线清晰。
- 验证：`swift test --package-path macos` 140/140 通过；`swift build --package-path macos --build-path /tmp/fizzdeck-c3-clean-build -Xswiftc -strict-concurrency=complete` 干净构建 0 warning / 0 error；`git diff --check` 通过。
- 隔离 GUI 验收：独立 bundle `com.a003.fizzdeck.c3audit` + 临时 `CFFIXED_USER_HOME`，路径 `/tmp/fizzdeck-c3-audit-zFibD9`，截图前缀 `/tmp/fizzdeck-c3-`。暗色 `⌘K` 在 420pt 上限处停在项目行末尾，「命令」标题不再孤立出现；浅/暗关于页 Logo 底板对称；暗色详情页真实启动 `npm run dev` 后显示绿色「1 运行中」，「预览」「停止」对比度正常；首页 fixture 显示 `82 B`。验收后已停止 dev 服务（5199 释放）并退出 audit app。
- 隔离边界：真实 `~/.repodeck` 与 `/Applications/FizzDeck.app` mtime 未变；未执行 commit 前的构建产物、临时 fixture 或截图未纳入版本控制。C3 只做本地分支提交，未 push、未提 PR、未发版、未签名/公证/部署。

### Round 2 · Batch C2：C1 审核收口与玻璃可读性精修（2026-11-26）

- C1 漏网清零：`OverviewTabView` 的 `WorkbenchMetricCard` 15、`AppSettingsView` 的 `SettingsCard` 14、`AttentionQueueView` 16 全部改为 `FizzRadius.card` / `FizzRadius.panel`；`AddProjectsSheet`「只添加当前文件夹」、`AppSettingsView`「前往下载」、`ProjectRemovalSheet`「取消」补齐 `.buttonStyle(.glass)`。
- `ProjectLogsPanel`：新增 `Support/ProjectLogSourcePolicy.swift`，用 `ProjectLogContext` + `resolve(current:previous:selected:)` 纯逻辑记录上一项目路径与 `testRun.startedAt`；只有同一项目产生新的测试运行才自动切 `.test`，切项目时重置并按 `testActive` / 可用日志归一化。日志文本的 10pt 内边距与 `log-bottom` 锚点分离，末行不再被日志视口底部裁切。
- 批量选择：复选框移入 `ProjectFolderCard` 头部右侧并替换端口徽章，删除 `.overlay(.topTrailing)`，不再遮挡；`batchBar` 的「完成」使用 `.glassProminent` + `.tint(FizzTheme.accent)` + `.controlSize(.regular)`，其余按钮逐个 `.glass`。GUI 验收发现外层 `.buttonStyle(.glass)` 会吞掉内层 prominent 样式，已改为逐个按钮设置，聚焦窗口下「完成」呈真实紫色。
- 玻璃可读性：`AddProjectsSheet` 用近实底 `elevatedFill`（暗 0.97 / 浅 0.94）+ 低透明玻璃 tint + 1pt 描边，遮罩加深到暗 0.55 / 浅 0.32；关闭 `×` 移到顶部统一栏右侧。`CommandPaletteView` 同样改为近实底（暗 0.97 / 浅 0.92）+ 加深遮罩，分区标题顶部间距 7→12、结果高度补偿 27→32，暗色下不再透出底层 KPI 白字。
- 暗色细节：`FizzLogo` 在暗色下增加浅色圆角底板与 1pt 黑描边，「关于」页图标清晰；`serviceButton` 明确 `.primary` 前景与 11pt medium，暗色下不再像禁用；`ProjectLogsPanel` 的 `dev / test` 从分段 Picker 改为与 Sessions/ProjectDetail 一致的紧凑胶囊切换器（`elevatedFill` 高亮 + glass 外壳）。
- 文案与语义：详情页 `Services → 服务`、`Logs → 日志`、`N running → N 运行中`，命令标识 `dev / test` 保留；`PortStatusBadge` 的 `.stopped` 改为中性 `.secondary`，橙色只留给未提交改动与待处理告警；项目详情工具栏返回图标 `xmark → chevron.left`，文案「返回总览」。
- 测试：新增 `ProjectLogSourcePolicyTests` 6 例（切项目不误切 test、新 test run 切 test、已有 test run 保持选择、初始来源、不可用回退）；`FizzDesignSystemTests` 增加 `PortStatusBadge` 色调/文案断言。`swift test --package-path macos` 135/135 通过；`swift build --package-path macos --build-path /tmp/fizzdeck-c2-clean-build -Xswiftc -strict-concurrency=complete` 干净构建 0 warning / 0 error；`git diff --check` 通过；`rg` 核查无 `.menuStyle(.borderlessButton)`、无 `.buttonStyle(.bordered/.borderedProminent)`、无数字 `cornerRadius:`、无数字 `.fizzCard(radius:)`，裸 `.shadow(` 仅 `FizzAdaptiveShadowModifier` 内部 1 处。
- 隔离 GUI 验收：独立 bundle `com.a003.fizzdeck.c2audit` + 临时 `CFFIXED_USER_HOME`，截图前缀 `/tmp/fizzdeck-c2-`；覆盖浅/暗首页、暗色批量选择（复选框不遮挡）、浅/暗详情与 `npm run test` 日志末行、浅/暗 `⌘K`、浅/暗 `AddProjectsSheet`、暗色关于页（Logo 可见）、浅色 settings `.glassProminent` 紫色、`port = 0` fixture 仅显示「启动/运行」无「预览」、临时 fixture 永久删除确认红色 destructive 按钮（已取消，未删除）。焦点态截图使用 `osascript activate` + `screencapture -l <windowId>` 获取，避免后台截图把 `.glassProminent` 拍成灰色。
- 窄窗：系统辅助权限拒绝 AX 设置窗口尺寸，CUA 拖拽也未改变尺寸；用临时 audit build 加 `.windowResizability(.contentSize)` + 1000pt 内容宽完成 1000pt 直测，Header/侧栏无裁切，截图后源码已恢复 `defaultSize(1320, 860)` 并重新构建。
- 隔离边界：真实 `~/.repodeck` 未写入，`roots.json`（Nov 25 11:35）、`scan-cache.json`（Nov 26 10:54）、`state.json` 的 mtime 未变；`/Applications/FizzDeck.app` 未触碰，真实 FizzDeck 未启动。一次误用 LaunchServices 启动曾在隔离 profile 中读到真实 roots，已重建隔离 `roots.json`/`scan-cache.json` 并清除 audit domain 的 recentProjects，未修改真实文件。
- 未直测：VoiceOver 顺序、纯键盘全路径、真实终端启动与菜单栏/通知 banner。C2 当轮未提交；后续已在 C3 统一本地分组提交，仍未 push/发版。

### Round 2 · Batch C1：设计 Token + 原生 Liquid Glass 控件层（2026-11-26）

- `FizzTheme.swift` 新增 `FizzRadius`：`frame` / `panel` 16、`card` 14、`inset` 10、`control` 8、`micro` 4；新增 `FizzSpacing`：`page` 24、`section` 20、`panel` 16、`grid` 12、`row` 8；新增 `FizzElevation`（`.subtle` / `.raised` / `.floating`）与 `fizzAdaptiveShadow(...)`。浅色保留克制柔和阴影；暗色收紧圆角半径与位移，主要用 `cardFill` / `elevatedFill` / `recessedFill` 明度差和 1pt `FizzTheme.stroke` 建立纵深。`fizzCard` 默认圆角改为 `FizzRadius.panel`。
- 圆角与阴影收敛：清理 `7 / 9 / 15 / 17 / 28` 等散落数值，统一到 Token；`AddProjectsSheet` 外框 28 → `FizzRadius.frame`（16），内部选中行 7 → `control`。全站硬编码 `.shadow(color: .black...)` 替换为 `fizzAdaptiveShadow(.subtle/.raised/.floating)`；当前源码只剩 `FizzAdaptiveShadowModifier` 内部的一次 `.shadow(`。
- 原生玻璃控件层：项目详情顶栏 6 个页签包进 `GlassEffectContainer(spacing: 2)` + `.glassEffect(.regular.interactive(), in: Capsule())`，保留 `.help(...)` 与 `accessibilityAddTraits(.isSelected)`；`⌘K` 面板外壳改为 `.glassEffect(.regular.tint(FizzTheme.elevatedFill.opacity(0.65)), in: RoundedRectangle(cornerRadius: FizzRadius.frame, style: .continuous))`，移除 `.thickMaterial` 与黑阴影；`CleanupTabView` 和 `SessionsTabView` 中只包裹哑光数据卡片的 `GlassEffectContainer` 已删除，Sessions 工具筛选等真正玻璃控件组保留。
- 按钮层级：全站 `.buttonStyle(.bordered)` → `.glass`，`.borderedProminent` → `.glassProminent` + `.tint(FizzTheme.accent)`；永久删除确认保留 `role: .destructive` + `.tint(.red)`。菜单按钮继续统一 `.menuStyle(.button)` + `.buttonStyle(.plain)` / `.glass`，无 `.menuStyle(.borderlessButton)`。
- UI-3/UI-4 收口：`WorkbenchMetrics.splitBytes` 在四舍五入达到 1000 且仍有更大单位时进位（`999_960 → 1 MB`、`999_999_999 → 1 GB`），`OverviewWorkbenchTests` 新增边界断言；`ProjectServicesPanel.devRow` 的「预览」仅在 `run.port > 0` 时出现；新的 `testRun.startedAt` 变化且测试日志存在/运行中时，`ProjectLogsPanel` 自动把 `source` 切到 `.test`，面板首次因测试运行出现时也默认 `.test`。
- 测试：新增 `FizzDesignSystemTests`（圆角/间距 Token、浅/暗阴影收敛断言）；C1 当轮 `swift test --package-path macos` 128/128 通过（C2 后总计 135 例）；`swift build --package-path macos --build-path <tmp> -Xswiftc -strict-concurrency=complete` 干净构建 0 warning / 0 error；`git diff --check` 通过；`rg` 核查无 `.menuStyle(.borderlessButton)`、无 `.buttonStyle(.bordered/.borderedProminent)`、无数字 `cornerRadius`、视图层无裸 `.shadow(`（仅保留 `FizzAdaptiveShadowModifier` 内部实现）。
- 隔离 GUI 验收：独立 bundle `com.a003.fizzdeck.c1audit` + 临时 `CFFIXED_USER_HOME`，fixture 项目真实执行 `npm run test`（3 passed），Logs 自动从 `dev` 切到 `test` 并显示输出；浅/暗截图统一前缀 `/tmp/fizzdeck-c1-`，含 home、home-batch、palette、detail、detail-test、settings、sheet 的 light/dark（home-batch 仅暗色）。真实 `~/.repodeck` 与 `/Applications/FizzDeck.app` 进程未触碰，验收后临时进程已退出、5199 端口无监听。
- 未直测：dev 启动/预览按钮的 `port = 0` 异常场景、永久删除红色确认弹窗、VoiceOver 顺序与低于 1000pt 最小窗口。C1 当轮未提交；C2/C3 已补测并统一本地提交。

### UI-1：语义化浅/暗双主题 Token 与外观设置（2026-11-26）

- `FizzTheme` 的 page / sidebar / card / 描边 / 选中填充全部改为 `Color(nsColor: NSColor(name: nil) { … })` 动态语义 Token：浅色保持原 Liquid Glass 层级，暗色使用低饱和炭黑（page `#111315`、sidebar `#16181A`、card `#1B1D20`、recessed `#131517`、elevated `#25282C`）；新增 `recessedFill`、`elevatedFill`。`FizzBackground` 在暗色下把 warmGlow/coolGlow 透明度降到 0.06。
- 新增 `AppAppearance`（system / light / dark）与 `AppearancePreferences`，UserDefaults key 为 `fizzdeck.appearance`，默认跟随系统；`FizzDeckApp` 与设置窗口用 `@AppStorage` 同步 `.preferredColorScheme`，AppDelegate 启动时应用 `NSApp.appearance`，不再写死 aqua / light。
- 设置通用页新增「外观」选择器，切换后立即作用于主窗口与设置窗口。
- 清理首页视图模式胶囊、会话工具胶囊、⌘K 面板、筛选 chip 和项目页 tab hover 的浅色硬编码；保留模态半透明遮罩与主题色按钮上的白字。
- 同步 README、README.zh-CN、macos/README 的双主题描述，移除“固定浅色”旧说明。
- 验证：`swift test --package-path macos` 105/105；`swift build --package-path macos -Xswiftc -strict-concurrency=complete` 0 warning；`git diff --check` 通过。当轮未做真实窗口截图，浅/暗双态截图已在 UI-2 验收中补齐。

### UI-2：双态悬浮圆角侧栏与项目品牌微图标（2026-11-26）

- UI-1 收口：`AddProjectsSheet` 的 `.regular.tint` 由 `.white.opacity(0.22)` 改为 `FizzTheme.elevatedFill.opacity(0.22)`，暗色模式弹窗不再泛白。
- 新增 `macos/Sources/FizzDeck/Views/ProjectBadgeIcon.swift`：`ProjectBadgeKind.resolve(stacks:kind:)` 为纯数据映射，优先级 Next.js → Nuxt → Svelte → Astro → Vue → React → Vite，再到 Swift → Flutter → Unity/Godot/Unreal → Go → Rust → Python → Docker → Cloudflare，最后按 `ProjectKind` 回退（macApp / flutter / game / cli / miniProgram / web / other）。徽章混用 SF Symbol 与单字母，颜色走系统语义色，暗色下自动提亮。
- `ProjectBadgeIcon(project:size:framed:)`：`framed == true` 用 `elevatedFill` 圆角底板 + 1px `stroke`，供星标瓷砖、折叠态置顶卡和后续项目 Header 使用；`framed == false` 为无底框轻量图标，供侧栏行、折叠态普通项目与首页卡片使用。
- `HomeDashboardView` 删除 `FolderBadge`，首页卡片与批量选择工具条统一改为 `ProjectBadgeIcon(framed: false)`。
- `SidebarView` 重写为悬浮圆角卡片：外留 9pt、radius 16、`FizzTheme.sidebar` 填充 + `FizzTheme.stroke` 描边；展开 236pt / 折叠 58pt，`@AppStorage("fizzdeck.sidebarCollapsed")` 持久化，切换动画走 `FizzMotion.resolved(reduceMotion, FizzMotion.standard)`。
- 展开态三段式：内凹搜索框（放大镜 + 「搜索」+ 等宽 ⌘K，触发 `store.toggleCommandPalette()`）；总览/有改动/可清理三行指标（运行中数量绿色、脏项目数等宽、可回收空间 `Format.bytes`）；星标 3 列瓷砖（右上 5pt 运行绿点）；下方「正在运行」按 `:port` 展示，再按工作区分组（标题行 `+` 调 `store.addRoot()`），行内只有品牌图标 + 名称；底部磁盘余量 + SettingsLink。
- 折叠态：圆角搜索按钮、总览/有改动/可清理三个图标按钮（状态绿点 + `.help` + `accessibilityLabel`）、星标 36×36 图标卡、普通项目无底框小图标、底部设置齿轮。右键菜单、tooltip、`accessibilityLabel` 与 selected trait 全部保留。
- `ContentView` 移除 `NavigationSplitView`，改为 `FizzBackground` + `HStack(悬浮侧栏, 详情)`；工具栏在红黄绿旁新增 `sidebar.left` 折叠按钮（含 tooltip / accessibilityLabel）；`FizzDeckApp` 用 `CommandGroup(replacing: .sidebar)` 提供“显示/隐藏侧栏”（⌘⌃S）。⌘K、⌘0、⌘R、⌘⇧T、⌘, 与 `WindowFrameGuard` 行为不变。
- 新增 `ProjectBadgeIconTests` 9 例：框架优先级、Vite 单栈、SwiftUI/macApp、Flutter、游戏引擎、语言、基础设施、CLI/kind 回退、每个 kind 都有字形。
- 验证：`swift test --package-path macos` 114/114；`swift build --package-path macos -Xswiftc -strict-concurrency=complete` 干净构建 0 warning；`git diff --check` 通过；`rg` 无 `.menuStyle(.borderlessButton)`、无 `FolderBadge`、无新增纯白/纯黑背景（仅保留模态遮罩与主题色按钮白字）。
- 隔离 GUI 验收：独立 bundle `com.a003.fizzdeck.ui2audit` + 临时 `CFFIXED_USER_HOME`，浅色/暗色 × 展开/折叠四套截图确认悬浮卡片、236/58 双态、星标瓷砖、`:5199` 运行行、品牌图标与暗色对比度正常；未触碰真实 `~/.repodeck` 与用户正在运行的 FizzDeck。
- 未直测：右键菜单各项真实点击、纯键盘全路径、VoiceOver 顺序；低于 1000pt 最小窗口下的折叠态未单独截图。

### UI-3：紧凑自适应项目 Header 与封面缩略图（2026-11-26）

- `ProjectHero` 移除 300pt 全幅封面、`0.88` 黑色渐变叠底与 `fallbackArtwork`，改为 `.fizzCard(radius: 18)` 紧凑 Header：42pt `ProjectBadgeIcon(framed: true)` + 20pt 项目名（运行绿点）+ 11pt 等宽路径复制 + 分组 / 分支 / 改动 / 最近 AI 工具 / test 标签；右侧独立列放 `ProjectHeroActions` 与 `SessionContinueButton(.prominent)`，窄窗口只压缩标题，不裁切按钮。外层 `24pt` 横向、`8pt` 顶部留白，内边距 17pt，高度由内容决定（未写死）。
- `SessionContinueButton.prominentControls` 反馈条由黑底白字改为 `FizzTheme.elevatedFill` + `FizzTheme.stroke` 1pt + `.primary`，前置橙色警告图标；“复制命令”“自动化设置”按钮保留。
- 方案 A：`OverviewTabView.projectSummaryPanel` 在 `project.artwork != nil` 时展示 176×99（16:9）、圆角 10 的封面缩略图，占位底 `FizzTheme.recessedFill` + `FizzTheme.stroke`；`.task(id: path)` 在 `Task.detached(priority: .utility)` 读取 `Data`，回主线程解码 `NSImage`（避免 NSImage 跨 actor），读取前后检查取消；无封面时完全不渲染、不占位，点击调用 `SystemActions.open`。

### UI-4：总览工作台：微柱 KPI + Services + 内嵌 Logs（2026-11-26）

- 新增 `Support/OverviewWorkbench.swift` 纯函数：7 天窗口按日对齐、`SessionRecord` 按日聚合、微柱归一化与峰值强调、清理项占比、字节数值/单位拆分、日志尾部读取（最多 16 KB、UTF-8 边界修剪、最后 40 行）。
- 顶部 KPI 改为自适应网格（最小 205pt）：本周提交（大数字 `次` + 近 7 日提交柱 + branch 底注）、磁盘占用（拆分数值与 KB/MB/GB 单位 + 清理项占比柱 + 可清理大小/目录数）、AI 会话（会话数 + 近 7 日会话柱 + 完整 `aiDetail`）、最近活动；移除独立 `weeklyPanel` 与旧 `WeeklyBars`，预览端口收敛到 Services。
- 新增 `Views/ProjectServicesPanel.swift`：`Services` 面板展示 dev/test 两行真实命令与状态；dev 运行态绿点、`:port`、预览/停止，未运行启动；test 显示运行中/通过/失败 + 耗时与运行/停止；启动/停止中用 mini `ProgressView` 并禁用对应动作；底部单行反馈来自 `actions.messages` / `testMessages`。
- `ProjectDetailView` 的总览页不再挂 `ProjectActionDock`（仅测试页且存在 test 命令时保留），避免浮条与 Services 重复并遮挡 Logs。
- 新增内嵌 `Logs` 面板：dev/test 日志存在或运行中时展示；双日志提供 dev/test 切换、折叠、打开完整日志；视口 `recessedFill` + `stroke` + radius 10，11pt 等宽、210pt 高、支持文本选择并自动滚到底部。运行中（或启动/停止中）每 1.2 秒异步刷新，折叠/切项目/切页/销毁自动取消；test 有内存输出时优先读内存。
- 保留备注编辑、200 字计数、最近活动时间线；顺序为 项目摘要 → KPI → Services → Logs → 备注 → 最近活动。
- 新增 `OverviewWorkbenchTests` 10 例：7 天日期对齐、会话按日聚合、全 0/单峰归一化、峰值强调、清理柱补齐、字节拆分、日志缺失/空文件/40 行截断/16 KB 截断/多字节 UTF-8 边界。
- 验证：`swift test --package-path macos` 124/124；`swift build --package-path macos -Xswiftc -strict-concurrency=complete` 干净构建 0 warning；`git diff --check` 通过；`rg` 无 `.menuStyle(.borderlessButton)`、无新增硬编码浅/暗背景。
- 隔离 GUI 验收：独立 bundle `com.a003.fizzdeck.ui3audit` + 独立 home，真实启动 5199 静态服务、真实执行 `npm run test`（通过 0.2–0.5s）；浅/暗截图保存在 `/tmp/fizzdeck-ui3-light-atlas.png`、`/tmp/fizzdeck-ui3-dark-atlas.png`、`/tmp/fizzdeck-ui3-dark-services-test.png`、`/tmp/fizzdeck-ui3-light-rust.png`，覆盖有/无封面、Services 运行态、test 通过、Logs 展开/折叠与来源切换；未触碰真实 `~/.repodeck` 与用户正在运行的 FizzDeck。
- 未直测：1000pt 极限宽度逐像素、VoiceOver 顺序、超长日志持续滚动帧率、test 失败态截图。

### 阶段 4：质量与性能收口（2026-11-26）

- 修复首页批量选择清理：`HomeDashboardView` 重新监听 `visibleProjects.map(\.path)`，应用分组/颜色/工具筛选后不会残留不可见项目的选择；切换首页分类仍会清空选择。
- 修复 Git 监听精确性：`WorkspaceWatcher` 现在检查 FSEvents 事件路径，只接受当前项目 `.git/HEAD` 与 `.git/index`；`.git/config`、`packed-refs` 等不触发 `refreshGit`。新增真实 FSEvents 测试：写 `config` 不触发，写 `index` 仍触发。
- 修复 FSEvents context 生命周期：删除回调里多余的 `release()`，避免 `stop()`/切换项目时对 sink 过度释放导致崩溃；8 例监听测试全部通过。
- 修复扫描取消：`ProjectDiscovery.discoverStreaming` 的 `Task.detached` 现在通过 `withTaskCancellationHandler` 传递取消，取消后约 28ms 返回，不再在后台继续遍历。
- 性能基线（本机 macOS 27.2，Apple Silicon，debug 测试构建）：50 个项目扫描冷启动 `18.2–18.5ms`、`scan-cache.json` 热读 `1.1–1.2ms`；50 个项目会话索引冷启动 `21.8–22.9ms`、热启动 `2.1–2.2ms`、单文件失效刷新 `2.7–2.9ms`；150 个项目 × 20 轮排序 `8.0–8.4ms`；扫描取消响应 `25–30ms`。数据由 `PerformanceBaselineTests` 输出，未使用 Instruments。
- 可访问性：`FirstRunScanView` 的扫描目录行补充标签/勾选值/提示，扫描状态使用组合描述，“一键开始扫描”为默认动作，“取消扫描/返回重选目录”绑定 Esc；`ScanReportView` 的筛选 chip 补选中状态，候选行和复选框补标签/值/提示；`SessionContinueButton` 与 `SessionsTabView` 的继续/菜单/复制/结束按钮补标签和提示。
- 长列表检查：`HomeDashboardView`、`SessionsTabView`、`ScanReportView` 的 `body` 内没有 `FileManager` I/O；首页筛选/排序为纯内存计算，150 项基线仍在 60fps 预算内。
- 验证：`swift test --package-path macos` 96/96；`swift build --package-path macos --build-path /tmp/fizzdeck-clean-build` 与干净 test 构建均 0 warning；额外以 `-Xswiftc -strict-concurrency=complete` 构建源码和测试，均 0 warning；`git diff --check` 通过；`rg` 无 `.menuStyle(.borderlessButton)`、无调试 `print`、无新增个人路径。
- 隔离 GUI 验收：独立 bundle `com.a003.fizzdeck.stage4` + 临时 `CFFIXED_USER_HOME` 启动 8 秒，未触碰真实 `~/.repodeck` 和用户正在运行的 `FizzDeck.app`；`scan-cache.json` / `session-cache.json` 正常生成并命中会话 fixture，无错误日志，退出后无残留进程。菜单栏截图显示 `(!) 2`，与两个脏项目的首页待处理队列一致。
- 未直测：真实 Terminal 自动化权限弹窗、已有 tab 聚焦与 `-1743` 降级；菜单栏 60 秒静默到期（等待期间屏幕锁定，无法继续截取）；通知 banner 点击回跳；VoiceOver 顺序与 Instruments 长列表帧率；Gemini / Cursor / Trae / Windsurf 真实本机样本。

### P1-A：终端适配层与继续偏好（2026-11-26）

- 新增 `TerminalLauncher.swift`：`terminal` / `iterm2` / `ghostty` / `warp` 四种终端，按 Bundle ID + 应用路径检测已安装项，偏好写入 `UserDefaults`，未安装时回退 Terminal。
- Terminal 复用按 TTY 精确聚焦和 `-1743` 降级；iTerm2 按 TTY 聚焦 session，启动时优先新建 tab；Ghostty 用 AppleScript `new window with configuration` 打开项目目录并执行启动脚本；Warp 只打开项目目录。
- Ghostty / Warp 运行中不假装支持标签定位，统一降级为激活应用 + 提示。Warp 没有命令执行接口，继续时返回可复制的恢复命令。
- 设置页新增“默认终端”“Codex 默认继续方式（自动 / 优先 CLI / 优先 Codex Desktop）”“自动化权限”三项；自动化状态记录最近一次 AppleScript 结果，不冒充实时 TCC 状态。
- `SystemActions.openTerminal` 与 `SessionResumeService` 统一走 `TerminalLauncher`；启动脚本写入 `~/.repodeck/launchers`，创建前清理超过 24 小时且匹配 `resume-*.command` 的旧脚本。
- 移除 `SessionContinueButton` 和 `AttentionQueueView` 中已废弃的 `.menuStyle(.borderlessButton)`。
- 验证：`swift test --package-path macos` 77/77、`swift build --package-path macos`、`git diff --check` 通过。新增 11 例覆盖四种终端脚本/URL 生成与转义、终端检测回退、24 小时清理和偏好读写。
- 本机检测到 Terminal 与 Ghostty；生成的 Terminal 启动/聚焦、Ghostty 启动 AppleScript 均通过 `osacompile` 语法检查。iTerm2 未安装，只验证了脚本生成与转义；未实际点击“继续”以免触发自动化权限弹窗和真实进程。

### P2-B：轻量后台文件监听（2026-11-26）

- 新增 `WorkspaceWatcher.swift`：会话根目录（`~/.codex/sessions`、`~/.claude/projects`、`~/.grok/sessions`、`~/.gemini/tmp`）使用 FSEvents 递归监听；当前项目 `.git` 目录单独监听。监听只触发 `SessionIndex.build()` 增量刷新或 `store.refreshGit(for:)`，不触发 `du`、Git 全量扫描或项目重排。
- 防抖 2 秒；`WorkspaceDebouncer` 合并短时间内的 sessions/git 事件，只回调一次。事件里不改 `recent`、不重排 `projects`，首页卡片不会因监听跳动。
- `ProjectDetailView` 进入时把当前项目路径交给 watcher，离开时清除；切换项目只重建 `.git` 监听，不碰其他项目源码树。
- 前后台：`didResignActive` 暂停所有流，`didBecomeActive` 重建并合并执行一次增量刷新；后台启动的进程在首次激活前保持监听，避免“从未激活 → 永远暂停”。新增 15 秒轻量检查，仅用 `stat` 处理首次出现的新会话目录。
- 资源释放：`stop()` 取消防抖、计时器、观察者并释放 FSEvents 流；FSEvents context 使用配对 retain/release，回调只保留弱引用，流释放后不会访问已释放 watcher。
- 验证：新增 7 例监听单测（防抖合并、取消、生命周期、`.git/HEAD` 变更、会话目录写入、git 路径匹配）；`swift test` 90/90、`swift build`、`git diff --check` 通过。隔离 `CFFIXED_USER_HOME` + `LSEnvironment` 前台启动验收：新增 Gemini 会话文件后 6 秒内 `session-cache.json` 自动包含 `watch-gemini`，无需手动重扫。

### P2-A：Gemini CLI 与 IDE 工作区会话适配（2026-11-26）

- `SessionIndex.swift` 新增 Gemini 读取：按官方 `~/.gemini/tmp/<projectSlug>/chats/*.jsonl` 结构解析首条 metadata（`sessionId` / `startTime` / `directories`），cwd 优先取 `~/.gemini/projects.json` 的绝对路径映射，回退 `.project_root`；最近用户消息跳过 `<...>` 上下文和 `/` 斜杠命令；`tokens.input/output/cached/thoughts/total` 与 `model` 进入现有用量展示，因价目表无 Gemini 价格，费用保持 `nil`。
- Gemini 恢复命令为 `gemini --resume <sessionId>`；CLI 可用时走 `TerminalLauncher`，不可用时提示安装并保留 `cd '<cwd>' && gemini --resume <id>` 复制兜底；进程匹配支持 `--resume <id>`、`-r <id>`、`--resume=<id>`，不把 `--session-id` 当恢复。
- IDE 工作区摘要：只读读取 `~/Library/Application Support/{Cursor,Trae,Windsurf}/User/workspaceStorage/*/workspace.json`，生成 `kind = workspaceSummary` 的会话记录；`state.vscdb` 以 `SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX` + `sqlite3_busy_timeout(120ms)` 打开，仅查 `ItemTable` 已知键，损坏、被占用或 schema 变化时静默降级为工作区标题，不崩溃、不阻塞扫描。
- IDE 记录不生成 `resumeCommand`；`SessionContinueButton` 的菜单新增“在 Cursor / Trae / Windsurf 中打开项目”，复用 `SystemActions.open(_:in:)`，只对本机已安装且项目有该工具痕迹的 IDE 显示；只有 IDE 痕迹、没有可恢复 CLI 会话时按钮显示“打开 <IDE>”。
- `ProjectEditor` 新增 Trae / Windsurf 的 bundle ID 与 `/Applications` 回退路径；`SessionsTabView` 的筛选从固定枚举改为按当前项目实际出现的工具动态渲染，切换项目重置为“全部”。
- `session-cache.json` 版本升到 3；Gemini chat 与 IDE 工作区都按 `mtime + fileSize` 增量缓存，IDE 缓存键为 `ide:<tool>:<workspaceHash>`，最多扫描每个 IDE 300 个工作区。轻量 cwd 索引只读 `workspace.json`，不碰 SQLite。
- 验证：新增 3 例 Gemini/IDE fixture（含真实 SQLite `ItemTable` 与损坏数据库降级）、1 例 Gemini 进程匹配、1 例 Gemini 工具证据、2 例 IDE 编辑器元数据；`swift test` 84/84、`swift build`、`git diff --check` 通过。隔离 `CFFIXED_USER_HOME` 启动验收生成了 Gemini 会话与 Cursor 工作区记录，应用运行 10 秒无崩溃。
- 本机未安装标准 Gemini CLI，也没有 Cursor / Trae / Windsurf 的 workspaceStorage；Gemini schema 来自官方仓库格式，IDE 结构来自 VS Code 系真实目录格式，均未在本机真实样本上直测。

### P0-A：首次启动发现、快扫/补全与缓存

- 移除个人目录、项目名和端口硬编码；`roots.json` 缺失时进入首次扫描，不再自动写入个人路径。
- 新增范围勾选、流式发现、权限拒绝恢复、工具/类型 chip 与分组选择；扫描取消不写 `roots.json`。
- 新增确定性项目类型识别（网页、macOS、小程序、Flutter、游戏、CLI、其他）和工具证据识别（Codex、Claude、Grok、Cursor、Trae、Windsurf、Gemini CLI）。
- 首屏读取 `scan-cache.json`，随后依次补全 Git、会话和目录体积；`du` 并发受限，并复用 `CleanupScanner` 已算体积。
- 新增 `session-cache.json`，按 `mtime` / `fileSize` 增量解析会话。

### P0-B：一键回到现场

- 新增运行中会话检测、TTY/cwd 匹配、Terminal 聚焦和“继续”按钮；多选时隐藏。
- 未运行时按工具能力路由到一次性 `.command` 启动脚本或桌面端 URL；失败时保留 `cd '<cwd>' && <cmd>` 复制兜底。
- 结束会话仍只终止明确带 `session.id` 的 CLI 进程，不碰 `codex app-server`。

### 会话用量与 Grok

- 新增 `PricingCatalog`，只对已知模型估算费用；未知模型只显示 token，不编造价格。
- 解析 Codex `token_count` / `turn_context.model`、Claude `message.usage` / `cost-state`、Grok `updates.jsonl` 的 `_meta.totalTokens`。
- 会话页新增 token/费用/模型展示；总览新增“最近活动”时间线。
- Grok 支持 `grok -r <id>` 恢复、CLI 进程匹配和 `~/.grok/sessions` 读取；Grok 桌面端不支持直达。

### 验证与限制

- 隔离 GUI 验收：用 `CFFIXED_USER_HOME` 指向临时目录，启动独立 bundle `com.a003.fizzdeck.acceptance`，未触碰真实 `~/.repodeck`，也未关闭用户正在运行的 `FizzDeck.app`。
- 首启默认只勾选 `~/Projects`；主目录、桌面/文稿/下载和外置卷默认不选。扫描报告正确显示 Codex/Grok 工具、网页/Mac 应用类型和项目多选。
- 加入 2 个临时项目后，缓存重开直接进入总览；“跳过，稍后添加”进入空状态并写入 `onboarding.json`（`skipped: true`）；空状态可重新打开扫描视图。
- Codex 会话显示 1.6K tokens、`~<$0.01` 估算和 `gpt-5.1`；Grok 显示 2.3K tokens、未知模型不显示价格；过滤、复制恢复命令、运行中徽章、结束会话和 10 秒进程轮询均已实测。
- 验收中发现并修复：Grok 会话目录未被工具索引识别；结束会话后“仍在退出”提示不会随进程消失而清除；小于 1 KB 的目录显示为 `0 KB`。
- `swift test --package-path macos`：66/66 通过。
- `swift build --package-path macos -c release`：通过。
- `git diff --check`：通过。
- 未点击真实 Terminal 启动（会触发 macOS 自动化权限弹窗）；真实 Grok 桌面端不支持直达；未提交、未发版。

## 项目是什么

FizzDeck 是一个本地优先的 macOS 项目管理器。原生版是主入口，纯 SwiftUI，不需要 Node.js；网页版保留在 `src/` 和 `server.mjs`，两者共用 `~/.repodeck` 本地状态。

用户已确认的方向：

- 原生 macOS 是主推版本，网页版是快速方案。
- 左侧导航保持清爽，信息尽量少。
- 支持浅色与低饱和炭黑暗色双模式，不做吉祥物。
- 默认中文、结论先行、短句。
- 生产代码禁止 Mock。
- 本轮已授权合并、部署和打包；后续版本、Developer ID、公证仍需明确确认。

## 已完成（P0）

### 1. 待处理队列

- 首页总览新增“待处理 N 个项目 / N 项”。
- 汇总五类问题：测试失败、落后远端、未推送提交、未提交文件、可回收空间。
- 排序：测试失败 → 落后远端 → 未推送 → 未提交 → 清理。
- 默认展示 4 项，可展开全部。
- 点击条目直接打开对应项目页签：改动 / 测试 / 清理。
- Git 扫描新增 ahead / behind；读取 `@{upstream}...HEAD`。

相关文件：

- `macos/Sources/FizzDeck/Models/ProjectAttention.swift`
- `macos/Sources/FizzDeck/Views/AttentionQueueView.swift`
- `macos/Sources/FizzDeck/Services/GitService.swift`
- `macos/Sources/FizzDeck/Services/RepositoryScanner.swift`
- `macos/Sources/FizzDeck/Models/Models.swift`
- `macos/Sources/FizzDeck/Views/HomeDashboardView.swift`

### 2. ⌘K 命令面板

- `⌘K` 打开/关闭。
- 搜索项目名、路径、分支、技术栈和动作。
- 项目页显示“快捷操作”：Terminal、Finder、编辑器、启停服务、运行测试、复制 AI resume。
- “命令”区包含：打开总览、重新扫描、添加目录、收藏当前项目。
- 支持上下键、回车、Esc、点击；单条结果自动收紧高度。
- 面板使用更实的玻璃背景，避免下层文字透出干扰。

相关文件：

- `macos/Sources/FizzDeck/Views/CommandPaletteView.swift`
- `macos/Sources/FizzDeck/Views/ContentView.swift`
- `macos/Sources/FizzDeck/Stores/RepositoryStore.swift`
- `macos/Sources/FizzDeck/App/FizzDeckApp.swift`

### 3. Finder / Terminal / 编辑器快捷动作

- 统一 `ProjectQuickActions`，已接入首页卡片右键、列表右键、侧栏右键、详情页头部和概览运行面板。
- Finder：定位并选中项目目录。
- Terminal：在项目目录打开新 Terminal 窗口。
- 编辑器：自动检测 Cursor、VS Code、Zed、Antigravity、JetBrains 系列和 Xcode；Xcode 支持顶层与最多 3 层的嵌套 workspace、project 或 `Package.swift`。
- 复制项目完整路径。
- `⌘⇧T` 在当前项目打开 Terminal。

相关文件：

- `macos/Sources/FizzDeck/Support/SystemActions.swift`
- `macos/Sources/FizzDeck/Views/Components.swift`
- `macos/Sources/FizzDeck/Views/ProjectDetailView.swift`
- `macos/Sources/FizzDeck/Views/OverviewTabView.swift`
- `macos/Sources/FizzDeck/Views/SidebarView.swift`

### 4. 顺手修复

- 页签的辅助功能“已选中”状态会残留：已用 `accessibilityRemoveTraits` 修正。
- 窗口恢复时会沿用屏幕外的旧坐标，导致界面被裁：新增启动时可见性校正。

相关文件：

- `macos/Sources/FizzDeck/Support/WindowFrameGuard.swift`
- `macos/Sources/FizzDeck/Views/ProjectDetailView.swift`

### 5. 文档

- `README.md`
- `README.zh-CN.md`
- `macos/README.md`

## 已完成（P1）

### 1. 队列条目直接操作

- 待处理行按类型显示图标动作：推送提交、拉取远端、运行测试、复制清理命令。
- 点击行本身仍打开对应项目页签；动作按钮不改变导航。
- 推送和拉取都会二次确认；拉取使用 `git pull --ff-only`。
- 拉取前检查 `git status --porcelain -uall`，有未提交文件时直接拦截。
- 动作完成后只刷新当前项目的 Git 摘要；失败结果显示在该行，复制成功显示绿色勾。

相关文件：

- `macos/Sources/FizzDeck/Services/GitSyncService.swift`（新增）
- `macos/Sources/FizzDeck/Views/AttentionQueueView.swift`
- `macos/Sources/FizzDeck/Stores/RepositoryStore.swift`
- `macos/Sources/FizzDeck/Models/Models.swift`
- `macos/Sources/FizzDeck/Views/CleanupTabView.swift`

### 2. 队列忽略 / 稍后

- 行右键可稍后提醒：1 小时后、明天 9:00；也可无限期忽略该项目的此类提醒。
- 规则按项目路径 + 提醒类型保存到共享 `state.json` 的 `attention` 字段，网页版读写元数据时会保留该字段。
- 被静默的提醒从队列和计数中移除；标题栏显示铃铛图标和静默数量。
- 铃铛菜单可逐条恢复或全部恢复。
- 队列每 60 秒刷新一次当前时间，稍后到期后无需重扫项目即可重新出现。

相关文件：

- `macos/Sources/FizzDeck/Models/ProjectAttention.swift`
- `macos/Sources/FizzDeck/Models/Models.swift`
- `macos/Sources/FizzDeck/Services/RootStore.swift`
- `macos/Sources/FizzDeck/Stores/RepositoryStore.swift`
- `macos/Sources/FizzDeck/Views/AttentionQueueView.swift`

### 3. Git 快捷同步

- “改动”页状态面板右上角提供紧凑的 fetch、pull、push 图标组，使用浅色 Liquid Glass，不增加文字标签。
- 三个动作都会先弹确认框；执行期间显示进度并禁用整组按钮。
- pull 使用 `git pull --ff-only`；执行前检查 `git status --porcelain=v1 -uall`，有未提交文件时直接拦截。
- fetch 只更新远端引用，不修改工作区；push 只推送已提交内容。
- 成功和失败结果都在状态面板内回显；成功后刷新项目 Git 摘要、提交列表、分支和文件状态。
- 所有 Git 命令设置 `GIT_TERMINAL_PROMPT=0`，避免凭据提示卡住后台执行。

相关文件：

- `macos/Sources/FizzDeck/Services/GitSyncService.swift`
- `macos/Sources/FizzDeck/Views/GitTabView.swift`
- `macos/Sources/FizzDeck/Views/ProjectDetailView.swift`
- `macos/Sources/FizzDeck/Views/Components.swift`
- `macos/Sources/FizzDeck/Stores/RepositoryStore.swift`

### 4. 菜单栏常驻与本地通知

- 新增 `MenuBarExtra`，菜单栏标签显示待处理项数量；数量跟随扫描、测试结果和静音规则更新，每 60 秒重算一次到期静默。
- 菜单提供打开总览、重新扫描、最近 6 个项目和退出。
- 打开项目时优先恢复已有主窗口，没有窗口时通过 `WindowGroup(id: "main")` 新建；主窗口保留关闭按钮。
- 开发服务从启动到端口就绪时发送“开发服务已就绪”通知；测试进程非用户停止且退出码非 0 时发送“测试失败”通知。
- 主动停止测试不会触发失败通知。
- 前台时通过通知中心 delegate 显示 banner 和声音；首次启动请求通知授权。
- 本地测试用 `./macos/script/build_and_run.sh --sign-local` 生成 ad-hoc 签名；默认 `run` / `--verify` 不签名。用户已授权通知，通知中心已收到“测试失败”和“开发服务已就绪”两条记录。

相关文件：

- `macos/Sources/FizzDeck/App/FizzDeckApp.swift`
- `macos/Sources/FizzDeck/Views/MenuBarView.swift`（新增）
- `macos/Sources/FizzDeck/Support/LocalNotifications.swift`（新增）
- `macos/Sources/FizzDeck/Services/ProjectActions.swift`

### 5. 信息架构收敛（图 2 / 图 3）

- 首页布局切换改为单个浅色玻璃分段控件，选中态用 `matchedGeometryEffect` 跟随，不再出现三组独立菜单。
- 排序、颜色、AI 工具收进一个原生“筛选”菜单；按钮使用 `.menuStyle(.button)` + `.buttonStyle(.glass)`，由系统提供玻璃外观和菜单指示器，活动筛选以可移除 chip 显示在控件下方。
- 项目头部收成“星标 + 打开方式 + 更多”三段玻璃控件；Finder、Terminal、编辑器、复制路径在“打开方式”内。
- localhost / 端口状态从项目头部移除，统一留在概览的“预览端口”卡片和“运行与测试”面板。
- 新增 `FizzMotion` 统一 `quick` / `standard` / `panel` 三档节奏；原生视图统一接入 `accessibilityReduceMotion`，星标切换使用可关闭的 symbol transition。
- 打开方式菜单合并辅助功能子元素，读屏只暴露一个“打开方式”控件。

相关文件：

- `macos/Sources/FizzDeck/Support/FizzTheme.swift`
- `macos/Sources/FizzDeck/Views/HomeDashboardView.swift`
- `macos/Sources/FizzDeck/Views/ProjectDetailView.swift`
- `macos/Sources/FizzDeck/Views/ContentView.swift`
- `macos/Sources/FizzDeck/Views/SidebarView.swift`
- `macos/Sources/FizzDeck/Views/AttentionQueueView.swift`
- `macos/Sources/FizzDeck/Views/CommandPaletteView.swift`

### 6. 命令面板增强

- 空查询显示“最近 / 快捷操作 / 项目 / 命令”；最近项目与最近动作写入 `UserDefaults`，重启后保留。
- 支持多词模糊匹配，覆盖标题、副标题和关键词；连续命中、词首和靠前位置得分更高。
- 置顶命令“打开总览”“重新扫描项目”始终排在命令区前面。
- 后台用最多 4 个并发读取各项目 `origin` 并缓存；`⌘K` 可直接搜 SSH / HTTPS 远程地址。
- 选中项目后显示“在浏览器中打开远程仓库”“复制远程地址”；已确认无 `origin` 时显示禁用的“没有远程仓库”。

相关文件：

- `macos/Sources/FizzDeck/Views/CommandPaletteView.swift`
- `macos/Sources/FizzDeck/Stores/RepositoryStore.swift`

### 7. 远程仓库动作

- 新增 `GitRemote`：识别 `git@host:path`、`ssh://`、`git://` 和 HTTPS 远程，生成浏览器地址时去掉 `.git` 后缀和 HTTPS 内嵌凭据。
- 项目“更多”菜单和“改动”页远程区都能打开浏览器或复制原始 remote；只读 `git config`，不发起网络写操作。
- 无 `origin`、本地路径和空 remote 不生成浏览器地址；复制动作仍保留原始 remote。

相关文件：

- `macos/Sources/FizzDeck/Services/GitService.swift`
- `macos/Sources/FizzDeck/Views/ProjectDetailView.swift`
- `macos/Sources/FizzDeck/Views/GitTabView.swift`

### 8. Git 错误文案

- `ShellOutput` 增加 `timedOut`，超时后不再只显示退出码。
- `GitSyncService` 将常见失败映射为可操作文案：无 upstream、凭据不可用、SSH 密钥不可用、非快进、非 Git 仓库、远端不可达、超时。
- 所有同步命令继续使用 `GIT_TERMINAL_PROMPT=0`，避免后台等待凭据输入。

相关文件：

- `macos/Sources/FizzDeck/Services/Shell.swift`
- `macos/Sources/FizzDeck/Services/GitSyncService.swift`

## 已完成（P2）

### 0. 总览与项目页收口

- 项目概览把“简介”和“技术栈”合并为一张“项目”卡片，删除原独立技术栈与“运行与测试”面板。
- 运行与测试收进底部居中的 Liquid Glass 悬浮操作区，显示运行/测试状态，并提供启动/停止、测试/停止、Terminal、复制命令、预览、日志等动作；所有项目页共用。
- 总览只保留卡片墙和极简列表；删除没有实际差异的横向画廊，旧的 `viewMode=gallery` 会自动回退到卡片墙。
- 总览顶部改为左右两栏：待处理卡片固定约半宽，右侧四项汇总卡片按 2×2 并排；窗口变窄时仍保持并排。
- 原生筛选菜单保持 `Menu` + `.menuStyle(.button)` + `.buttonStyle(.glass)`；移除全局黑色 tint，避免 Liquid Glass 按钮在活动窗口变成黑底。

### 1. 分组筛选与批量操作

- 分组默认按路径关键词自动分类；项目右键/详情“更多”可移动到已有分组、新建分组，或恢复自动分类。自定义分组写入共享 `state.json`，侧栏和筛选菜单自动出现。
- 自定义分组颜色用稳定哈希从固定色板选取，跨启动不变。
- 首页筛选菜单新增分组子菜单，分组数量会叠加当前颜色和 AI 工具条件；活动分组显示为可移除 chip。
- 右上批量选择按钮进入选择模式；卡片和列表都支持选中态、全选、取消全选、清除和退出。
- 批量重扫只读取选中目录并替换对应项目，保留其他项目顺序和状态；所选项目的 remote 缓存会失效。
- 批量复制按项目加注释，一次复制合并后的清理命令；没有可清理项的项目会跳过并回显数量。
- 批量操作不提供删除，不自动执行 `rm`；单点选择、全选和部分无清理项都有独立结果反馈。
- 选中态用项目色描边或底色加勾选图标；辅助功能会暴露“选择 / 取消选择”和已选 traits。

相关文件：

- `macos/Sources/FizzDeck/Services/RepositoryScanner.swift`
- `macos/Sources/FizzDeck/Support/ProjectGrouping.swift`
- `macos/Sources/FizzDeck/Stores/RepositoryStore.swift`
- `macos/Sources/FizzDeck/Views/HomeDashboardView.swift`
- `macos/Sources/FizzDeck/Views/Components.swift`
- `macos/Sources/FizzDeck/Views/SidebarView.swift`

### 2. 编辑器覆盖

- 保留 Cursor、VS Code、Zed 和 Xcode，新增 Antigravity 与 JetBrains 系列：IntelliJ IDEA、WebStorm、PyCharm、GoLand、RustRover、CLion、PhpStorm、RubyMine、DataGrip。
- JetBrains 同时识别 Ultimate / Community 的 bundle ID，并保留 `/Applications` 回退路径；只显示已安装的编辑器。
- Xcode 目标不再只看顶层：优先顶层 workspace / project / `Package.swift`，否则在最多 3 层目录内找嵌套 workspace、project 或 `Package.swift`。
- 嵌套搜索跳过 `node_modules`、`Pods`、`build`、`dist`、`DerivedData`、`vendor`、隐藏目录和符号链接，避免扫描生成目录。

相关文件：

- `macos/Sources/FizzDeck/Support/SystemActions.swift`
- `macos/Sources/FizzDeck/Views/Components.swift`
- `macos/Sources/FizzDeck/Views/CommandPaletteView.swift`

### 3. Swift 测试基线

- 新增 SwiftPM `FizzDeckTests` target，可直接运行 `swift test --package-path macos`。
- 覆盖待处理队列的五类优先级、最近项目 tie-break、1 GB 清理阈值和静默到期判断。
- 覆盖 Git tracking 的 behind/ahead 解析、缺失 upstream、格式异常和 SSH remote 转换。
- 覆盖编辑器嵌套 Xcode 目标：嵌套 workspace、顶层优先、嵌套 Package 回退、生成目录跳过。
- 覆盖会话排序分组、cwd 规范化、恢复命令和跨分块反向扫描；已补充分组、删除、Git 错误路径、通知路由、项目发现、Grok/Gemini/IDE 会话、进程匹配、工具索引、token 费用、终端脚本、后台监听、50 项目扫描/会话缓存、取消响应、项目品牌徽章映射、7 天 KPI/会话聚合、字节拆分与日志尾部安全读取测试、设计 Token、浅/暗阴影收敛、日志来源决策与端口徽章语义、命令面板高度、小于 1 KB 字节格式、双主题 SVG 加载与浅色背景光晕，当前共 142 例。

相关文件：

- `macos/Package.swift`
- `macos/Tests/FizzDeckTests/ProjectAttentionQueueTests.swift`
- `macos/Tests/FizzDeckTests/GitServiceTests.swift`
- `macos/Tests/FizzDeckTests/ProjectEditorTests.swift`
- `macos/Tests/FizzDeckTests/SessionIndexTests.swift`

### 4. AI 会话管理

- 会话页展示当前项目匹配到的全部会话，按修改时间倒序、同一时间按稳定 ID 排序。
- 会话过滤改为按当前项目实际出现的工具动态生成“全部 / Codex / Claude / Grok / Gemini / IDE”原生玻璃分段；无匹配时显示对应空态，切换项目会重置过滤。
- 每行显示工具、相对时间、最后一条用户需求、token/费用（可用时）和可复制的 `codex resume` / `claude --resume` / `grok -r` / `gemini --resume` 命令；IDE 工作区摘要不显示恢复命令，只提供“在 IDE 中打开项目”。
- Codex 解析兼容现代 `event_msg/item_completed` 下的 `UserMessage` 和旧式 `payload.role == "user"`；Claude 从文件尾部反向读取。
- 会话文件反向分块扫描最多 8 MiB，单次读取 128 KiB，能处理跨分块的行；不再受原先 256 KiB tail 限制。
- 新增“结束会话”：仅匹配命令行首段（或 `env` / `node` / `bun` / `deno` 启动器之后）明确包含 `codex resume <id>` / `claude --resume <id>` 的独立 CLI 进程，确认后发送 SIGTERM。
- Codex Desktop 的共享 `codex app-server` 不含单个会话 ID，永远不会被结束；找不到独立进程时不显示结束按钮，并提示在对应客户端处理。
- 结束动作会二次确认；完成后回显 PID 结果，并刷新 CLI 进程列表。单元/集成测试覆盖精确匹配、Desktop app-server 排除、伪造 grep 排除和真实 SIGTERM。

相关文件：

- `macos/Sources/FizzDeck/Models/Models.swift`
- `macos/Sources/FizzDeck/Services/SessionIndex.swift`
- `macos/Sources/FizzDeck/Services/FileTools.swift`
- `macos/Sources/FizzDeck/Views/SessionsTabView.swift`
- `macos/Tests/FizzDeckTests/SessionIndexTests.swift`

### 5. 原生删除

- 项目“更多”菜单新增“移入废纸篓…”和“永久删除…”。
- 删除前要求输入目录名；名称不匹配、非受管目录、过浅或受保护路径、开发服务运行中、测试运行中、启停处理中都会拒绝。
- 废纸篓使用 `FileManager.trashItem`；永久删除先复制到 `~/.repodeck/trash/<名称>-<时间>`，成功后删除原目录。
- 删除成功后同步移除 roots、metadata、项目缓存和最近项目记录；失败时原目录保持不变。

相关文件：

- `macos/Sources/FizzDeck/Services/ProjectRemovalService.swift`
- `macos/Sources/FizzDeck/Views/ProjectDetailView.swift`
- `macos/Sources/FizzDeck/Stores/RepositoryStore.swift`
- `macos/Tests/FizzDeckTests/ProjectRemovalTests.swift`

## 2026-11-25 页签选中态与操作栏分流

- 搜索保留独立 `ToolbarItem`，六个页签合并到另一个 `ToolbarItem`；系统渲染为两个胶囊。六个页签分开提交时，选中态会停在第一个页签，内容切换后视觉不跟随。
- 选中页签使用 `FizzTheme.accent` 实心底、白字；辅助功能树显示 `(selected)`。
- 底部操作栏只在「概览 / 测试」出现：概览显示启动服务、Terminal、复制命令、启动日志；测试显示运行测试、测试日志、复制测试；其他页签不显示。
- 底栏保留整条玻璃底衬与阴影；状态为上方纯文字，操作按钮保持独立玻璃胶囊。
- 截图中底部大块遮挡来自内容区预留的 `96pt` 底部 padding，不是玻璃胶囊。移除后内容延伸到操作栏后方，操作栏只占自身内容高度。
- 测试页中间区移除「跑测试 / 日志」按钮，只保留状态和输出；启动与测试消息分开保存，避免串到另一页签。
- 修复 `git status --porcelain` 首字符被吞：原 `Shell.output` 会去掉行首空格，导致 ` HANDOFF.md` 显示成 `ANDOFF.md`；状态读取改用保留前缀空格的专用路径，并加回归测试。
- Git 错误路径新增 7 个本地集成/单元测试：无 upstream、HTTP 401、SSH 公钥拒绝、断开本地端口、脏工作区拉取拦截和超时终止。
- 本地通知写入 `projectPath` / `tab`，点击通知会回到对应项目页签；主窗口关闭时会先恢复主窗口。新增 2 个通知路由解析测试。
- 验证：`swift build`、`swift test`（47 例）、`./macos/script/build_and_run.sh --verify` 通过；CUA 实测概览/测试页底栏动作、玻璃底衬、阴影和内容延伸。
- 真实项目只读回归：`repo-dashboard` 的 `HANDOFF.md` 首字符正确；`video-tem` 无 upstream、16 个改动；`shipany-template-two` 268 个改动、概览与测试底栏分流正确。未执行真实同步。

## 2026-11-25 添加项目自动发现

- 工具栏“文件夹”打开文件夹面板：左侧列出已加入文件夹，点击可直接打开；底部提供“添加文件夹…”和层级控制，右侧显示新父目录的扫描结果。
- “添加文件夹…”从面板内打开系统目录选择器；文件夹扫描层级为 1–10，默认 3，可恢复默认，扫描结果按层级即时刷新。
- 按文件特征发现项目：`.git`、`package.json`、`pnpm-workspace.yaml`、Gradle/Maven、Cargo、Go、Python、Ruby、PHP、Elixir、Swift Package、`*.xcodeproj`、`*.xcworkspace`。
- `CLAUDE.md` / `Claude.md` 大小写不敏感；同时识别 `AGENTS.md`、`SKILL.md`。
- 跳过隐藏目录、`node_modules`、构建产物、缓存、虚拟环境和其他常见生成目录；不跟随符号链接。
- 候选行使用文件夹图标，显示名称、`~` 路径、识别特征和 Git 标记；已在看板的项目显示“已加入”且不可重复勾选。
- 默认只勾选顶层项目；勾选子项目会自动取消父目录，勾选父目录会取消其子项目；“全选”也只保留顶层，避免重复添加重叠目录。
- 无候选时可只添加当前文件夹；最多显示 200 个候选，添加后统一写入 roots 并重新扫描一次。
- 面板不再使用系统 sheet：macOS 的 sheet 窗口背板会压住 `.glassEffect`，`NSGlassEffectView` 也无法跨窗口采样，最终改为主窗口内原生 Glass 覆盖层。
- 面板使用 14% 深色遮罩、28pt 连续圆角、native Liquid Glass 与 22% 白色 tint；点击面板外、关闭按钮或取消可退出，已加入文件夹点击后会打开项目并关闭面板。
- 验证：`ProjectDiscoveryTests` 5 例通过，覆盖嵌套发现、跳过生成/隐藏目录、层级限制、默认选择和父子互斥；全量 47 例通过。
- CUA 用临时父目录验证：左侧已加入列表正确显示、从面板内选择文件夹、发现 4 个候选、`node_modules` 被跳过、父子互斥、实际添加一个子项目后看板从 23 增至 24、左侧计数更新为 24、再次扫描显示“已加入”。测试后已恢复原 `~/.repodeck/roots.json` 并重启应用，当前仍为 23 个项目。
- 玻璃终验：激活窗口截图中可透出后方项目卡片与模糊文字，侧栏、扫描结果、底部操作均保持可读；`swift test` 47 例通过，`./macos/script/build_and_run.sh --verify` 通过。Escape 快捷关闭已挂到 `onExitCommand`，CUA 无法稳定前台聚焦，未单独实测。

相关文件：

- `macos/Sources/FizzDeck/Services/ProjectDiscovery.swift`
- `macos/Sources/FizzDeck/Views/AddProjectsSheet.swift`
- `macos/Sources/FizzDeck/Stores/RepositoryStore.swift`
- `macos/Sources/FizzDeck/Views/ContentView.swift`
- `macos/Tests/FizzDeckTests/ProjectDiscoveryTests.swift`

## 验证记录

已通过：

```sh
swift build --package-path macos
./macos/script/build_and_run.sh --verify
```

P1 行内操作：

- 临时 bare remote 实测：`GitSyncService` 推送成功、fast-forward 拉取成功。
- 脏工作区实测：工作区有未提交文件时，拉取返回 `blocked`，远端新文件未进入工作区。
- CUA 实测：待处理行显示推送/复制清理图标；推送按钮打开确认框；取消后不执行。
- CUA 实测：点击清理复制图标后变为绿色勾；剪贴板内容为多行 `rm -rf '<absolute path>'`。
- CUA 实测：点击行正文仍进入对应项目的“改动”页。

P1 忽略 / 稍后：

- CUA 实测：右键“8 个提交未推送”行，选择“1 小时后”，队列从 24 项变为 23 项，标题栏出现铃铛和 1 项静默。
- 重启应用后该行仍保持隐藏，确认 `state.json` 持久化生效。
- 从铃铛菜单恢复后，队列回到 24 项。
- CUA 实测：“忽略此提醒”同样隐藏该行；`state.json` 中记录 `muted: true`。
- 测试结束后已用测试前快照恢复 `state.json`，当前没有残留静默规则。

P1 Git 快捷同步：

- 临时 bare remote 实测：fetch 只推进 `origin/main`，工作区保持干净且远端文件未落盘。
- 临时 bare remote 实测：pull fast-forward 成功；有未提交文件时返回 `blocked`，HEAD 和工作区都未改变。
- 临时 bare remote 实测：push 后远端 `main` 与本地 HEAD 一致。
- CUA 实测：状态面板右上角三个图标无文字标签，不遮挡指标；fetch、pull、push 均弹出确认框。
- CUA 实测：在用户现有项目上逐一点击三个动作并取消，没有执行任何同步。
- CUA 实测：临时项目 fetch、pull、push 成功，分别回显“已获取远端”“已拉取”“已推送”，提交列表同步刷新。
- CUA 实测：临时项目有未提交文件时执行 pull，回显红色“有 1 个文件未提交，先处理后才能拉取”。
- 测试用临时项目已从 `roots.json` 移除；测试前后 `roots.json` 与 `state.json` 哈希一致。

P1 菜单栏与通知：

- `swift build --package-path macos` 与 `./macos/script/build_and_run.sh --verify` 通过。
- CUA 实测：应用启动后主窗口正常，`WindowGroup(id: "main")` 保留关闭按钮，窗口识别为 `main-AppWindow-1`。
- CUA 实测：临时项目启动 `npm run dev` 后端口 6199 就绪，界面显示“已启动 npm run dev · localhost:6199”。
- CUA 实测：临时项目运行失败测试后显示“失败 · 0.6s”，首页待处理从 25 项变为 26 项。
- 通知授权状态为 `authorized`；通知中心数据库确认收到“测试失败 / project · npm run test”和“开发服务已就绪 / project · localhost:6199”两条记录。
- 临时项目已移除，测试用 node 进程已停止；`roots.json` 与 `state.json` 已恢复到测试前哈希。
- 当前开发产物由 `--sign-local` 做 ad-hoc 签名，`Info.plist` 已绑定 `com.a003.fizzdeck`；该模式只用于本地测试，不参与默认构建。
- CUA 无法读取系统菜单栏中的 `MenuBarExtra` 项，菜单栏图标、数字和菜单点击未直接自动化验证；代码路径和编译通过。

P1 信息架构收敛：

- `swift build --package-path macos` 通过；`./macos/script/build_and_run.sh --sign-local` 本地启动成功。
- CUA 实测：首页只保留布局分段控件和一个“筛选”菜单；排序、颜色、AI 工具均可从该菜单进入。
- CUA 实测：筛选按钮改为原生 `Menu` + `.menuStyle(.button)` + `.buttonStyle(.glass)`，菜单指示器由系统绘制；辅助功能树只暴露一个“筛选”菜单按钮。
- CUA 实测：从原生菜单选择“产品站”后显示 `5 / 23` 个项目并生成活动 chip；点击“清除”恢复 23 个项目。
- CUA 实测：选择紫色颜色后出现“紫 ×”chip 和“清除”，项目数变为 0；清除后恢复 23 个项目。
- CUA 实测：卡片墙、极简列表两种布局切换正常；横向画廊已删除。
- CUA 实测：项目头部只剩星标、打开方式、更多三个控件；打开方式包含 Finder、Terminal、复制路径，星标可切换并恢复。
- CUA 实测：辅助功能树中“打开方式”只出现一次，不再拆成 folder 和 chevron 两个控件。
- CUA 实测：概览“预览端口 4317”保留端口状态；原“运行与测试”面板已移到底部悬浮操作区，项目头部不显示 localhost。
- `npm run build` 通过；本地 `/landing` 返回 200，landing 的 JS、CSS、logo 资源均返回 200。

P1 命令面板 / 远程仓库 / Git 错误：

- `swift build --package-path macos` 通过。
- 本地 Swift 校验：`GitRemote` 15 个输入通过，覆盖 SSH、`ssh://`、`git://`、HTTPS、内嵌凭据剥离、`.git` 去除、自定义 HTTPS 端口、SSH 单段主机别名，以及空值和本地路径拒绝。
- 本地 Swift 校验：模糊匹配 9 个输入通过，覆盖中英文、大小写/变音、URL 片段和无匹配。
- CUA 实测：`⌘K` 空查询显示“最近 / 快捷操作 / 项目 / 命令”；执行“复制远程地址”后剪贴板为 `https://github.com/CClishan/Fizzdeck.git`，重开面板出现“最近 / 复制远程地址”。
- CUA 实测：输入 `CClishan/Fizzdeck` 同时命中项目 repo-dashboard 和远程动作；选中项目显示“打开远程仓库 / 复制远程地址”。
- CUA 实测：项目“更多”菜单和“改动”页远程区均有打开/复制图标；未实际打开浏览器，避免打断当前会话。
- 临时仓库脚本编译实际 `Shell.swift` + `GitSyncService.swift`，6 项通过：push 成功、无 upstream、脏工作区 pull 拦截、非快进 pull、不可达远端 fetch、Shell 超时标记。
- 未实测：无 `origin` 项目的禁用态没有在 CUA 中实际切换确认；代码路径已覆盖。

P2 分组筛选与批量操作：

- `swift build --package-path macos` 与 `git diff --check` 通过。
- CUA 实测：筛选菜单显示 6 个分组及数量；“产品站”筛出 5 / 23 个项目，活动 chip 数量与汇总指标同步，移除 chip 后恢复 23 个。
- CUA 实测：进入批量模式后卡片和列表都有勾选图标和选中描边；选中 2 个项目时批量栏显示“已选 2 个”。
- CUA 实测：批量复制得到 zoopfizz 与 pixloading 两组清理命令，`pbpaste` 内容包含项目注释和绝对路径；未执行任何命令。
- CUA 实测：对 2 个选中项目重扫后回显“已重新扫描 2 个项目”，其他 21 个项目仍在看板中；首页时间和体积汇总刷新。
- CUA 实测：全选从 2 个变为 5 个，再次点击取消全选回到 0 个；“完成”退出后选择状态清空。
- CUA 实测：最终构建中选中卡片在辅助功能树显示 `(selected)`，批量按钮显示“退出批量选择”。
- 批量操作前后 `~/.repodeck/roots.json` 与 `state.json` 的 SHA-256 与操作前快照一致。
- 未实测：所选目录不存在、部分目录在扫描前消失的提示未用真实缺失目录触发；代码会在重扫前过滤非目录并回显数量。

P2 编辑器覆盖：

- `swift build --package-path macos` 通过。
- 单测覆盖嵌套 workspace、顶层目标优先、嵌套 `Package.swift` 回退、`node_modules` 跳过。
- CUA 实测：repo-dashboard 的快捷操作同时出现“用 Xcode 打开”和“用 Antigravity 打开”。
- CUA 实测：项目详情“打开方式 → 在编辑器中打开”列出 Xcode 与 Antigravity；未实际启动编辑器。
- JetBrains 系列当前机器未安装，仅完成 bundle ID / 路径映射与编译验证，未做真机打开。

P2 Swift 测试基线：

- `swift test --package-path macos` 通过，32 例 0 失败。
- `GitServiceTests` 5 例：behind/ahead 顺序、零值、无 upstream、异常格式、SSH remote URL。
- `ProjectAttentionQueueTests` 4 例：五类优先级、最近项目 tie-break、1 GB 阈值、静默到期。
- `ProjectEditorTests` 6 例：嵌套 workspace、顶层目标优先、顶层/嵌套 Package 回退、嵌套 workspace 优先于 Package、生成目录跳过。
- `SessionIndexTests` 4 例：排序分组与稳定 ID、cwd 规范化、恢复命令、跨分块反向扫描。
- `ProjectGroupingTests` 3 例：自动分类、默认分组排序、自定义分组颜色稳定。
- `ProjectRemovalTests` 6 例：非受管、确认名错误、测试运行中、开发服务运行中、过浅路径、永久删除先备份。
- `SessionProcessTests` 4 例：精确 resume 匹配、Desktop app-server 排除、grep 伪匹配排除、真实 CLI 进程 SIGTERM。

P2 AI 会话管理：

- CUA 实测：repo-dashboard 会话页显示 2 个 Codex 会话，最新一条需求为当前对话文本，不再显示“未读取到最后一条用户消息”。
- CUA 实测：切换到 Codex 保留 2 条；切换到 Claude 显示“没有 Claude 会话”；切回“全部”恢复两条。
- CUA 实测：点击“复制恢复命令”后 `pbpaste` 为 `codex resume 01a20cb9-cfa6-7e42-be3a-5f1072992852`。
- 集成测试：临时启动一个名为 `codex` 的独立进程并带 `resume <session-id>`，`SessionProcessService.end` 发送 SIGTERM 后进程退出；Codex Desktop 共享 app-server 不匹配。
- CUA 实测：会话页“会话总数 / 最近会话”卡片和工具过滤保持正常，Desktop 会话不会出现“结束”按钮。
- 未实测：真实 Claude 项目会话列表和恢复命令；本机匹配项目当前只有 Codex 会话，Claude 空态已验证。

P2 总览 / 项目页 / 分类 / 删除：

- `swift build --package-path macos` 通过。
- CUA 实测：总览顶部待处理卡片约半宽，四项汇总卡片在右侧 2×2 并排；窗口变窄后仍保持并排。
- CUA 实测：项目概览“项目”卡片同时显示简介和技术栈；原“运行与测试”面板不再出现。
- CUA 实测：项目页底部悬浮操作区为原生 Liquid Glass，包含状态、启动/停止、测试/停止和更多菜单；移除全局黑色 tint 后按钮为浅色玻璃、深色图标。
- CUA 实测：项目右键“移动到分组”列出默认分组；新建“测试分组”后项目立即移动到新分组，侧栏和详情标签同步；选择“恢复自动分类”后回到“产品站”。
- 分组测试后已用测试前快照恢复 `state.json`，哈希与操作前一致。
- CUA 实测：打开“移入废纸篓…”确认框，输入错误名称时按钮禁用，输入目录名 `video-tem` 后启用；点击取消，`video-tem` 与 `roots.json` / `state.json` 均未变化。
- 未实测：真实执行移入废纸篓或永久删除的 UI 路径；服务层永久删除先备份已由 `ProjectRemovalTests` 覆盖。

CUA 实测：

- 首页队列显示 18 个项目 / 24 项。
- 第一项为未推送提交，符合优先级。
- 点击队列项进入项目“改动”页；展开后点击清理项进入“清理”页。
- `⌘K` 输入 `converter` 回车打开 `Converter-tools`。
- 上下键移动选择、Esc 关闭、单条结果紧凑高度均正常。
- `⌘⇧T` 打开 Terminal，窗口标题为 `Converter-tools — -zsh`。
- Finder 定位并选中 `Converter-tools`。
- 窗口完整落在屏幕可见区域内。

未实测或未覆盖：

- “测试失败”行内操作没有用真实失败项触发；执行逻辑复用测试页的运行按钮。
- 推送和拉取只在临时仓库执行，没有对用户现有项目实际推送或拉取。
- Git 同步成功路径和可模拟错误路径已在临时 remote 验证；真实 GitHub 凭据失效、SSH 密钥失效和真实网络中断仍未在用户仓库触发。
- 本地 remote 执行过快，“运行中”进度态没有被稳定截图；按钮禁用逻辑复用同一 `runningAction` 状态。
- 菜单栏待处理数字与菜单点击未直接验证；`MenuBarExtra` 标签的 60 秒静默到期刷新没有等待实际到期。
- 本地通知已验证授权与通知中心落库；banner 视觉、声音和点击跳转未逐项截图验证。
- 稍后提醒没有实际等待 1 小时到期；到期重算依赖每 60 秒时间刷新。
- “全部恢复”未单独触发；逐条恢复已验证。
- 编辑器未实际启动：Xcode 与 Antigravity 只在菜单中确认，未点击打开；JetBrains 系列、Cursor、VS Code 和 Zed 未安装，未做真机打开。
- 失败测试、清理命令实际执行仍依赖用户确认，原生版不自动删除。

## 本轮 UI 收口（2026-11-24）

- 总览：布局切换、筛选、批量选择实际落在标题行右端，不再单独占一行；布局只保留卡片墙/极简列表，改用原生 `Picker(.segmented)`；筛选使用原生 `Menu` + `.buttonStyle(.glass)`；批量选择使用原生玻璃按钮。
- 项目页：hero 改为全宽 300，新增 `ProjectArtwork` 自动扫描（≥20 KB、≥640×300、宽高比 ≥1.2，优先 og/cover/home/hero）；标题、路径、标签叠在底部暗色渐变上；六个页签改为独立 `ToolbarItem(.principal)`；搜索保持独立图标；项目子页工具栏只保留退出、重扫、搜索。
- 概览：项目简介与技术栈合并为同一张卡片并横向分栏；备注与本周提交同排。
- 底部运行/测试操作区：启动/测试及 7 个操作项全部带名字，统一 66×24，使用原生 `.buttonStyle(.glass)`；状态在左，保留外层胶囊玻璃。
- 踩坑：macOS 26 + `.toolbar(removing: .title)` 下，`ToolbarItemGroup(.confirmationAction)`、`.primaryAction` 和 `ToolbarSpacer(.flexible)` 没有把子视图操作项稳定推到右侧；最终改用内容标题行 `HStack`，不要再盲目试 placement。
- 验证：`swift test --package-path macos` 32/32；`swift build --package-path macos -c release`；CUA 实测卡片墙/极简列表切换、项目页 hero、六页签、底部七项操作区；`git diff --check` 通过。
- 分发：`FizzDeck-0.2.1-arm64.dmg`，Release 二进制，ad-hoc 签名，SHA-256 `5b0b4e2da4636c1e93416cf8317ecf9db55f35ec57f0b89af0a79b53abe14de7`；已上传 GitHub Release，未做 Developer ID/公证。

## 设置与图标收口（2026-11-25）

- 设置入口位于侧栏最下方，另有 `⌘,`；通用页包含登录时启动、通知权限和完整磁盘访问，关于页包含版本、手动检查更新、主页、关注 `@koroo` 和 GitHub。
- 图标来源改为 IconMCP `https://iconmcp.com/mcp`，共 59 个 SVG；统一 outline、16px 基准、stroke 1.3、radius 2，运行时按 template tint 并统一放大约 12%。
- `FizzIcon` 优先加载 bundle 内 `Resources/Icons`，开发态回退仓库路径；未覆盖的动态符号回退到 `.semibold` SF Symbol。构建脚本已复制整个 `Icons` 目录。
- 已移除项目 folder、汇总指标、设置页、命令面板和待处理行的图标色块底板；操作区胶囊、卡片和玻璃容器保持不变。
- 项目总览右上角视图切换改为 `GlassEffectContainer` + `.glassEffect` 的分段胶囊；筛选保留原生 `Menu`，外层显式使用 Liquid Glass。
- 验证：`swift test --package-path macos` 49/49；`swift build --package-path macos -c release` 通过；CUA 检查主界面、设置/关于和命令面板；bundle 内 59 个 SVG 可加载。
- 已发布：`v0.2.3`（build 5），Release DMG、landing 和线上下载验收已完成；签名仍为 ad-hoc，未公证。

## 发布记录

- v0.7.4：`https://github.com/CClishan/Fizzdeck/releases/tag/v0.7.4`（Latest）
- v0.7.4 安装包：`FizzDeck-0.7.4-arm64.dmg`，5,982,222 bytes，Apple Silicon，ad-hoc 签名，未公证；asset ID `799518355`
- v0.7.4 校验文件：`FizzDeck-0.7.4-arm64.dmg.sha256`，91 bytes；asset ID `799518339`
- v0.7.4 SHA-256：`bf91a21fefc4524b59af1c437e687a5251d1aef08cc487142825c61f5b077931`
- v0.7.4 校验：`swift test` 252/252、`swift build` 0 warning、`codesign --verify --deep --strict`、`hdiutil verify` 通过
- v0.7.4 发布提交：`fbbc21f Release FizzDeck 0.7.4 with vibe-coder workflows`；tag object `6127b3e`
- v0.7.4 线上验收：`releases/latest` 指向 v0.7.4；重新下载 DMG 的 GitHub digest 与 `.sha256` 一致，`hdiutil verify` 通过
- v0.3.0：`https://github.com/CClishan/Fizzdeck/releases/tag/v0.3.0`（Release ID `459028876`，DMG asset ID `794574637`，Latest）
- v0.3.0 安装包：`FizzDeck-0.3.0-arm64.dmg`，3,143,502 bytes，Apple Silicon，ad-hoc 签名，未公证
- v0.3.0 SHA-256：`6db40472c6cbf16844d11af1ec1a5af564a854560eab66f68f8156b6567d7eb6`
- v0.3.0 源码提交：`d9610c9 Merge pull request #2 from CClishan/feat/macos-ui2-and-sessions` + `4f1cea6 Release FizzDeck 0.3.0`
- v0.3.0 校验：`codesign --verify --deep --strict`、`hdiutil verify`、`swift test`（142/142）与 GitHub Release digest 一致性校验全部通过；`koroo.top/fizzdeck` landing 本次未改
- v0.2.3：`https://github.com/CClishan/Fizzdeck/releases/tag/v0.2.3`（Release ID `457653656`，asset ID `790049637`）
- v0.2.3 安装包：`FizzDeck-0.2.3-arm64.dmg`，2,283,542 bytes，Apple Silicon，ad-hoc 签名，未公证
- v0.2.3 SHA-256：`582377bef15d25527e1660fb13fbd66527d670f0ba8c46f0583015df9e404c9a`
- v0.2.3 源码提交：`b36d8b8 Release FizzDeck 0.2.3`
- v0.2.3 landing 提交：`2a74a0b feat: update FizzDeck download to 0.2.3`
- v0.2.3 线上验收：`https://koroo.top/fizzdeck` 显示“原生版 v0.2.3”；`releases/latest` 302 到 v0.2.3；重新下载的 DMG SHA-256 与 Release asset 一致，`hdiutil verify`、`codesign --verify --deep --strict` 和 app 内版本检查通过；Vercel deployment `AtRZisvNnbLw4AQz7QupdgWuiwDU` 状态 `success`
- v0.2.2：`https://github.com/CClishan/Fizzdeck/releases/tag/v0.2.2`（Release ID `457609467`）
- v0.2.2 安装包：`FizzDeck-0.2.2-arm64.dmg`，2,306,016 bytes，Apple Silicon，ad-hoc 签名，未公证
- v0.2.2 SHA-256：`d3ee8ae51ede416a65cccc450fb0374db4949e54919d520eeebae78144a2e0ee`
- v0.2.2 源码提交：`5446002 Release FizzDeck 0.2.2`
- v0.2.2 landing 提交：`bdd22fe feat: update FizzDeck download to 0.2.2`
- v0.2.2 线上验收：`https://koroo.top/fizzdeck` 显示“原生版 v0.2.2”；`releases/latest` 302 到 v0.2.2；重新下载的 DMG SHA-256 与 Release asset 一致，`hdiutil verify`、`codesign --verify --deep --strict` 和 app 内版本检查通过
- v0.2.1：`https://github.com/CClishan/Fizzdeck/releases/tag/v0.2.1`
- v0.2.1 安装包：`FizzDeck-0.2.1-arm64.dmg`，2,135,011 bytes，Apple Silicon，ad-hoc 签名，未公证
- v0.2.1 SHA-256：`5b0b4e2da4636c1e93416cf8317ecf9db55f35ec57f0b89af0a79b53abe14de7`
- v0.2.1 源码提交：`b2ae507 Polish overview, project hero, and action dock` + `577d7e7 Release FizzDeck 0.2.1`
- v0.2.1 landing 提交：`4c1a938 feat: update FizzDeck download to 0.2.1`
- v0.2.1 线上验收：`https://koroo.top/fizzdeck` 返回 200，显示“原生版 v0.2.1”；`releases/latest` 302 到 v0.2.1；下载文件 SHA-256 与 Release asset 一致，`hdiutil verify` 通过
- FizzDeck PR #1：`https://github.com/CClishan/Fizzdeck/pull/1`，已合并为 `a93c096`
- FizzDeck 推送：`origin/main`，`680f842..a93c096`
- 原生 Release：`https://github.com/CClishan/Fizzdeck/releases/tag/v0.2.0`
- 安装包：`FizzDeck-0.2.0-arm64.dmg`，Apple Silicon，ad-hoc 签名，未公证
- 安装包 SHA-256：`efb77fe2907c4b4adee24f36845e83d5d61b7c2f0f963487a5976901c6a78460`
- 安装包验证：下载后的文件大小 2,120,985 bytes、SHA-256 一致、`hdiutil verify` 通过、`codesign --verify --deep --strict` 通过；`spctl` 因未公证被拒绝
- 本轮会话 / 筛选提交：`55c0a20 Add AI session list and native filter menu`
- 分支 `codex/p1-palette-remote` 起始提交：`732ef39 Add remote repository actions and palette search`
- Landing 主入口：`https://koroo.top/fizzdeck`
- koroo 路由提交：`f4a1b4f feat: mount FizzDeck landing at /fizzdeck`
- koroo 下载入口提交：`089168d feat: add FizzDeck macOS download`
- Vercel 生产部署：deployment `8026894649`，状态 `success`
- 旧入口：`https://fizzdeck.pages.dev/` 仍返回 200；未做 301 重定向
- 线上验收（v0.2.0 历史）：`/fizzdeck` 返回 200；HTML 含“下载 macOS 版”、`releases/latest` 和“原生版 v0.2.0”
- 分发限制：前端仍使用 ad-hoc 签名，未做 Developer ID 签名、公证或自动更新。

## 工作区现状（重要）

- 当前发布分支是 `main`；`v0.7.4` 已推送并发布为 GitHub Latest。
- `~/.repodeck` 的 `roots.json`、`state.json` 未因打包或 GUI 验收改动。
- 当前运行中或本机安装目录 `/Applications/FizzDeck.app` 未在本次发版中被改动，仍可能为旧版本。
- 最新可分发包是 `macos/dist/FizzDeck-0.7.4-arm64.dmg`；`.app` 已按 ad-hoc 方式签名并通过校验（本机钥匙串无 Developer ID 证书，未公证）。
- `src/landing/i18n.js` 与静态官网已指向 `v0.7.4`；`releases/latest` 已指向 v0.7.4，外部部署仍需单独执行。
- 不要回滚 `server.mjs`、`vite.config.js`、`public/`、`landing.html`、`src/landing/`、`src/stageshow/` 的已发布内容；需要修改时单独开任务。

## 待增加能力（移交清单）

### 发布与交付

- [x] `v0.7.4` GitHub Release：`main` 与 tag 已推送，DMG 与 `.sha256` 已上传，`releases/latest` 与下载哈希已复核。
- [ ] 应用内更新：分别从 `v0.5.3` 和 `v0.7.3` 实机更新到 `v0.7.4`，核对版本、Build、SHA-256、项目状态与重启行为。
- [ ] 正式签名与公证：提供 Developer ID 与 `NOTARY_PROFILE` 后运行 `./macos/script/package_dmg.sh --notarize`，并在干净 Mac 上安装验收。
- [ ] 旧域名收敛：把 `https://fizzdeck.pages.dev` 301 到 `https://koroo.top/fizzdeck`，保留 Cloudflare Pages 项目作为回滚。验收：旧路径 301、canonical/OG 不重复、静态资源不丢。
- [x] 文档同步：README、`README.zh-CN.md`、`macos/README.md`、官网与发布 Checklist 已对齐 `v0.7.4`。

### P1（收尾）

- [x] 命令面板增强：最近项目、最近动作、模糊匹配、置顶命令，以及“打开远程仓库 / 复制远端地址”。相关文件：`CommandPaletteView.swift`、`RepositoryStore.swift`、`GitService.swift`。验收：`⌘K` 可搜项目、分支、远端 URL 和动作；无远端时明确不可用；上下键、回车、Esc 不回归。
- [x] 远程仓库动作：从项目读取 `origin`，支持浏览器打开和复制 URL，不发起网络写操作。相关文件：`GitService.swift`、`ProjectDetailView.swift`。验收：有/无 origin、SSH/HTTPS 两种 URL 都正确。
- [ ] Git 真实错误路径（本地可模拟部分已完成）：已用本地 HTTP 401、SSH 公钥拒绝和关闭端口覆盖凭据/网络失败，7 个测试通过；真实 GitHub 凭据失效尚未在用户仓库触发。相关文件：`GitSyncService.swift`、`GitTabView.swift`、`AttentionQueueView.swift`。验收：命令不挂起，`GIT_TERMINAL_PROMPT=0` 生效，错误就地回显，工作区不变。
- [ ] 菜单栏与通知直测：全屏截图确认菜单栏显示待处理数字 `23`，与首页队列一致；通知点击回项目的路由代码和解析测试已完成，真实 banner 点击与 60 秒静默到期尚未直测。相关文件：`MenuBarView.swift`、`LocalNotifications.swift`、`FizzDeckApp.swift`、`AppRouting.swift`。验收：系统菜单栏可读、到期刷新、banner/click 路径有记录。

### P2（产品能力）

- [x] 原生删除项目：对齐网页版的备份、移入废纸篓、浅路径保护、目录名确认和测试运行时拦截。相关文件：`RepositoryStore.swift`、`ProjectDetailView.swift`、`ProjectRemovalService.swift`。验收：不自动永久删除；失败不改变目录；备份可恢复；6 例单测和确认框已验收。
- [x] 批量操作：批量重扫、批量复制清理命令、按组筛选。相关文件：`HomeDashboardView.swift`、`RepositoryStore.swift`、`RepositoryScanner.swift`。验收：选择态清晰、部分失败可回显、无误触破坏性操作；目录存在性预检和数量回显已实现。
- [x] 编辑器覆盖：JetBrains 系列、Antigravity、嵌套 Xcode 工程。相关文件：`SystemActions.swift`、`CommandPaletteView.swift`、`Components.swift`。验收：安装/未安装、工程/普通目录分别显示正确；本机已验证 Xcode 与 Antigravity，JetBrains 映射待安装后直测。
- [x] 测试基线：新增 Swift test target，覆盖 `ProjectAttentionQueue` 排序和 `GitService` ahead/behind 解析。相关文件：`macos/Package.swift`、`macos/Tests/`。验收：`swift test` 可独立运行，当前 142 例通过。
- [x] AI 会话管理：会话列表、按工具过滤、恢复命令和精确 CLI 进程结束已完成；Desktop app-server 永不终止。相关文件：`SessionIndex.swift`、`SessionProcessService.swift`、`SessionsTabView.swift`。验收：Codex/Claude/Grok 会话、无会话空态、复制命令正确；结束只在明确匹配时出现。

### 质量与性能

- [ ] 长列表 60fps：150 项排序/筛选基线已记录，I/O 已排除；真实滚动帧率仍需 Instruments 实测。
- [ ] 可访问性：标签、提示、选中状态、默认/取消快捷键和减少动态效果已补代码；VoiceOver 顺序和纯键盘全路径仍未直测。
- [x] 大目录扫描：50 个项目扫描冷启动 `18.2–18.5ms`、缓存热读 `1.1–1.2ms`、单文件会话缓存失效 `2.7–2.9ms`、取消响应 `25–30ms`；数据来自 `PerformanceBaselineTests`，未用 Instruments。
- [x] 真实项目回归：用 `repo-dashboard` 脏工作区、`video-tem` 无 upstream、`shipany-template-two` 268 项改动核对了改动列表、概览与测试底栏；只读，没有同步或删除。

### 建议接手顺序

1. 先跑基线：`swift build --package-path macos`、`swift test --package-path macos`。`./macos/script/build_and_run.sh --verify` 会先杀掉同名 app；用户正在用 FizzDeck 时改用独立 bundle + `CFFIXED_USER_HOME` 验收。
2. 首启/缓存/Grok/token/进程结束已验收；下一步补真实 Terminal 启动（会触发自动化权限）、真实凭据失效/网络中断和菜单栏/通知直测。
3. P2 已完成；删除只可用临时目录验证，不要对真实项目点击确认。
4. `v0.2.3` 已发布；下一版再做 Developer ID 签名、公证和自动更新，旧域名 301 仍需单独确认。

### 不做

- 不做高饱和暗色主题；暗色只用低饱和炭黑层级，支持浅色与暗色双模式。
- 不做吉祥物。
- 不在原生版自动执行破坏性删除。
- 不为了“完整”重写网页版已有能力；按日常使用频率补齐。

## 关键实现提示

- 共享状态目录是 `~/.repodeck`，不要改路径，旧安装依赖它。
- 原生版刻意不开启 App Sandbox，需要访问任意用户目录和执行项目脚本。
- `RepositoryStore.requestedTab` 用于从首页跳转到项目页签；`ProjectDetailView` 消费后清空。
- `RepositoryStore.isCommandPalettePresented` 控制覆盖层；菜单和视图共用。
- `RepositoryStore.loadRemotes` 以最多 4 个并发读取 `origin`，缓存缺失结果；项目页和命令面板共用。
- `GitRemote` 只负责把 remote 转成浏览器地址，不改变原始 remote；打开/复制都不发起网络写操作。
- `ShellOutput.timedOut` 是 Git 同步超时文案的依据；新增后台命令时不要只看退出码。
- `GitService.summary` 多跑一次 `git rev-list --count --left-right @{upstream}...HEAD`；无 upstream 时返回 0/0。
- `GitService.trackingCounts` 是 ahead/behind 的唯一解析入口，输出顺序是 behind、ahead；新增调用不要重复解析。
- `ProjectEditor.available` 只返回已安装且能定位打开目标的编辑器；Xcode 嵌套搜索最多 3 层，并跳过生成目录。
- `FizzDeckTests` 直接依赖 executable target；新增可测逻辑保持 internal，不要为了测试改成 public。
- 首页队列只在总览、无搜索、无筛选时显示。
- 队列的 `ProjectAttentionKind.priority` 是唯一排序来源，新增类型时改这里。
- 窗口可见性校正只在窗口不可达时触发，不会强行覆盖用户正常摆放。
- 原生动效统一走 `FizzMotion`，新增动画先复用它，并接 `accessibilityReduceMotion`。
- koroo 的 landing 路由是 `app/fizzdeck/page.tsx`；`fizzdeck.css` 只在 `.fizzdeck-page` 下生效。若 koroo 工作区有其他未完成改动，用干净 `HEAD` 临时副本验证。
- 新增公开路由时同步 `public/llms.txt`，避免机器可读索引与页面入口脱节。

## CUA 验证提示

- 键盘名用 xdotool 风格：`Return`、`Down`、`Up`、`Escape`。
- `pressKey("return")`、`pressKey("down")` 会报 `keyNotFound`；用 `Return` / `Down`。
- 打开命令面板：`await app.pressKey("cmd+k")`。
- 点击 AX 行前先确认 FizzDeck 是前台；可用 `osascript` 设置 `frontmost of process "FizzDeck"`。
- 窗口坐标异常时先看 `CGWindowList`；不要根据截图白边判断应用崩溃。

## 常用命令

```sh
cd /Users/a003/dsh-workspace/repo-dashboard

swift build --package-path macos
swift test --package-path macos
./macos/script/build_and_run.sh --verify
./macos/script/build_and_run.sh --sign-local
./macos/script/build_and_run.sh --logs
```

用 Xcode 调试时打开 `macos/Package.swift`。产物在 `macos/dist/FizzDeck.app`。
