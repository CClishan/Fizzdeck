# FizzDeck 原生色彩规则

状态和项目身份都要有文字或图标，不能只靠颜色区分。用实机的浅色和暗色截图核对每屏的用色比例。

| 层 | 预算与用法 |
| --- | --- |
| 中性骨架 | 页面、卡片、侧栏和控件底色保持中性。两种外观都按页面、卡片、浮层逐级提亮。框体 `stroke` 与分割线 `hairline` 均为 1 个物理像素；浅色 `hairline` 为黑 5.5%、`stroke` 为黑 10%，暗色分别为白 6.5% 和 11%，分割线始终更淡且均低于 15%。悬停、选中和侧栏焦点靠底色与细描边区分。 |
| 重点与选中 | 主动作、复选框和开关使用 `controlInk`：浅窗炭黑，暗窗柔白；主动作与勾选标记使用反色，文字对比度至少 4.5:1。首启步骤、选中行、拓扑悬停线和键盘焦点使用中性底或描边。亮紫保留给手动扫描的目录图焦点与拖放目标。 |
| 语义状态 | 失败／阻塞取玫红，警告取橙，成功／运行中取草绿。用于状态图标、圆点或低透明度胶囊。小字从对应色与正文色混合取得对比度。 |
| 图标与数据 | 主侧栏、窗口工具栏和设置导航图标都用中性次级文字色；项目识别点保留。正文只保留核心语义：AI／对话用紫，运行／终端／健康／勾选用绿，日程／费用／提醒／实心星标用橙，首页／图表／活动用蓝，警告／失败用状态色；文件夹、文档、搜索、设置、网络等常规容器与工具图标统一收归 `secondaryInk`，空心星标保持 `controlInk`。活动分布和三组排行统一用亮蓝；复盘的对话数、时长、费用、Tokens 分别引用蓝、绿、橙和紫。项目和 Agent 堆叠图用六色区分系列。 |

| Token | 浅色 | 暗色 |
| --- | --- | --- |
| `page` | `#F8F9FB` | `#1E1E1F` |
| `recessedFill` | `#F3F5F8` | `#232324` |
| `cardFill` | `#FDFEFF` | `#29292A` |
| `elevatedFill` | `#FFFFFF` | `#333334` |
| `controlInk` | `#28282A` | `#EBEBED` |
| `secondaryInk` | `#535D6C` | `#B9C1CE` |
| `tertiaryInk` | `#616C7B` | `#9BA5B4` |
| 紫 `violet` | `#744CE8` | `#A88BFF` |
| 蓝 `blue` | `#2B6EF2` | `#6BA4FF` |
| 青 `teal` | `#0E9384` | `#35D8C0` |
| 绿 `green` | `#1D9A56` | `#4CE08A` |
| 橙 `amber` | `#D96218` | `#FF984F` |
| 玫红 `rose` | `#D9327A` | `#FF70B5` |

匿名分享卡的「项目 1–5」按贡献排名依次取不同项目色，避免相邻色带因路径散列得到相同颜色而混在一起。「其他」保持中性。显示项目名时沿用项目自身的颜色。两种分享样式只给实际数据着色，零值区保留底色。

工作台周历沿用 10–14% 不透明度的项目色，项目详情页的短识别条使用封面项目色。体检的负载和储存光栅只给已用部分上色：低于 60% 为草绿，60% 起为橙，85% 起为玫红。空轨保留中性，磁盘不足的提醒仍按原可用容量规则。体检的可清理目录用分组颜色对应类别行。热力图的圆点按活动量改变尺寸和颜色强度，零值保留小灰点。复盘卡底部仅连接相邻的已知值，缺记录的位置留空。空态与扫描纹理为 `Color.primary.opacity(0.10)`，不代表扫描进度或活动数量。

Git 与还原预览共用差异行：仅 `+` / `-` 代码文字区分增删，不给整行铺红绿底。手动项目标签只在项目图标角上显示色点；详情标题和列表选择态保持中性。标签绿色与成功／运行绿统一为 `green`；`teal` 保留给第 6 个项目散列色、体检临时文件、扫描分组和匿名 Top 5。

新增 RGB 定义只放在 `FizzTheme.swift` 中已声明的 Token；文件夹与机器人材质色单独收在 `FizzMaterial`，不与界面 Token 混用。视图、Toast 和共用样式不直接使用系统彩虹色或自定义亮紫；品牌 Logo 仍使用原有图形资源。`FizzDesignSystemTests` 验证浅暗 Token、项目色对比度以及源码里的色值与重点色白名单。更改白名单时同步说明具体交互和颜色的用途。

首启文件夹与机器人的固定材质色集中在 `FizzTheme.swift` 的 `FizzMaterial`，不进入中性或语义 Token。文件夹只用 4 色：`folderSpine`（`#333335`）、浅色背板 `folderBackTop`（`#C3C8D1`）／`folderBackBottom`（`#B0B6C1`），以及自适应前袋 `folderPocket`（浅 `#DDE2EA`／暗 `#373739`）；暗色背板继续用 `folderSpine` 与阴影，不保留未渲染的暗色背板值。机器人由 `mascotShell`（浅 `#333335`／暗 `#2C2D30`）、`mascotScreen`（浅 `#D8DADF`／暗 `#C2C6CC`）、统一的炭黑表情 `mascotInk`（`#26282C`）、舞台 `mascotStudio`（`#242528`）／`mascotStudioLift`（`#3C3E42`）、冷白补光 `mascotRim`（`#ECF3FF`）和哑光红天线 `mascotAntenna`（`#D9363E`）组成。表情统一用 `mascotInk`，没有双色 Ink 或独立辉光色。这些材质色不用于按钮、选中态或告警。

共用正文指定三档前景色。原生下拉会读取第三档作为按钮底，`FizzMenuPicker` 单独把它指定为轻量的 `selectedFill`，文字与箭头保持清楚。浅窗普通动作与菜单保留系统玻璃；暗窗的共用按钮、菜单触发器和已选分段使用 `elevatedFill` 加一物理像素的 `stroke`。图标菜单按外观用 `controlInk` 栅格化并缓存触发图标，原生菜单项保留系统行为。主动作保持中性反色对，窗口失焦时仍有对比。卡片内分割线用 `FizzSectionDivider`，原生菜单分隔仍由系统画。项目库原生表格保留系统中性行高亮与键盘选择。主侧栏、设置导航和窗口工具栏的图标按基础尺寸放大 10%，点击范围沿用原尺寸。中英文和数字使用系统苹方，指标数字保留等宽数字排版。

项目进度、全部会话、全局对话列表及高用量会话共用 `ConversationSessionIcon`。优先识别日志记录的模型；模型缺失或无法识别时，使用已记录的 Agent 标识，不补写模型数据。两者都认不出才显示通用对话图标。18 枚 [LobeHub Icons 透明 PNG](https://github.com/lobehub/lobe-icons/tree/05260484d9f4de68f90cc87a634ae68fa4043efd/packages/static-png/light)等比缩至 96px，与 [MIT 许可](../macos/Resources/Icons/Models/LICENSE-LobeHub.txt)一起打包。Codex 工具用透明单色轮廓，避免其彩色 App 图标的白色底板。单色标识随浅暗外观着色。

`WeeklyRecapMetric.ink` 是复盘、对话用量统计、项目会话概况和费用图表的共用指标色。项目活动左列费用用橙，右列提交用提交热力图的紫；工作台周历的对话与提交图标也分别使用对话蓝和提交紫，项目自身的颜色保留在识别条上。

项目进度页的会话进度条按指标取色：有时长记录用 AI 时长绿，只有 Tokens 时用 Tokens 紫；活动六边形、活跃天数和连续活跃沿用统计页活动分布的亮蓝层级，不再使用项目随机色或紫到橙的多色渐变。

普通界面图标优先用 [FizzDeck 产品图标](../macos/Resources/Icons/Product)，缺项依次查内置 [Kubai 图标](../macos/Resources/Icons/LICENSE) 和 Apple SF Symbols。SwiftUI 模板图标和网页侧栏的图标随前景色切换。体检 Agent 沿用 LobeHub 的 Claude、OpenAI、Gemini 标识。Git、Node.js 和 Python 用 [Simple Icons](https://github.com/simple-icons/simple-icons/tree/28241d80f8422eaed317ef968ad1e40b6d0d9163/icons) 的单色 SVG；随 App 附上游 CC0 声明和[各图标说明](../macos/Resources/Icons/Tools/NOTICE.md)，含 Git 图标的 CC BY 3.0 署名。
