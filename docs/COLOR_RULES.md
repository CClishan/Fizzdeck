# FizzDeck 原生色彩规则

状态和项目身份都要有文字或图标，不能只靠颜色区分。用实机的浅色和暗色截图核对每屏的用色比例。

| 层 | 预算与用法 |
| --- | --- |
| 中性骨架 | 约 85–90%。页面、卡片、侧栏、次要动作和类型徽章使用中性色。两种外观都按页面、卡片、浮层逐级提亮。共用自绘框体用 `stroke`：1 个物理像素，浅色 8.5% 黑、暗色 11% 白。用底色和极淡描边区分层级；同一组靠留白区分，跨组用更淡的 `hairline`。悬停、选中和侧栏焦点沿用中性色。 |
| 重点 | 小于 5%。每个操作区只有一个主动作，优先用 `FizzActionButton(prominence: .primary)`；同屏有「继续对话」时，复盘入口和其他动作保持中性。紫色可用于首次发现的当前步骤、目录图焦点和拖放目标。常规导航、KPI 折线和装饰图标不使用重点色。 |
| 语义状态 | `statusDanger` 表示失败或阻塞，`statusWarning` 表示需要关注，`statusSuccess` 表示成功或运行中。限 6pt 圆点或 10–12% 透明度的轻胶囊。正文和大面积提示底保持中性；原生确认对话框保留系统的 destructive 语义。 |
| 项目与数据 | `ProjectAccentColor` 是唯一多色盘，供项目、用户指定颜色和分组的识别点，以及项目图表使用。同屏只给一块图表使用项目色：工作台用在周历，复盘用在项目趋势。其余折线、活跃节奏、费用构成及工作台上的提交热力图卡片用灰阶。单独打开的提交热力图使用 `accent` 的透明度梯度。 |

| Token | 浅色 | 暗色 |
| --- | --- | --- |
| `page` | `#F5F7F9` | `#1B1B1B` |
| `sidebar` | `#EDF0F4` | `#222222` |
| `recessedFill` | `#EDF0F4` | `#1F1F1F` |
| `cardFill` | `#FCFDFE` | `#252525` |
| `elevatedFill` | `#FFFFFF` | `#303030` |
| `controlInk` | `#262C35` | `#DEE2E8` |
| `secondaryInk` | `#535D6C` | `#AFB7C5` |
| `tertiaryInk` | `#616C7B` | `#9BA5B4` |
| `primaryButtonTint` | `#66518F` | `#655078` |
| `primaryButtonInk` | `#F8F6FC` | `#EEEBF3` |
| `accent` | `#66518F` | `#9A88BA` |
| `accentSoft` | `#66518F`，10% | `#9A88BA`，16% |
| `statusDanger` | `#A6404B` | `#D98D97` |
| `statusWarning` | `#97551F` | `#CCA172` |
| `statusSuccess` | `#3C7259` | `#83B39D` |

匿名分享卡的「项目 1–5」按贡献排名依次取不同项目色，避免相邻色带因路径散列得到相同颜色而混在一起。「其他」保持中性。显示项目名时沿用项目自身的颜色。两种分享样式只给实际数据着色，零值区保留底色。

光栅沿用同一预算。工作台周历用不透明度为 10–14% 的项目色作底，项目详情页的短识别条使用封面项目色。磁盘容量、费用、复盘活跃节奏和 AI 声波用中性色；磁盘不足时容量条用警告色。体检的可清理目录是独立于磁盘容量的构成条，用分组颜色对应类别行。热力图加宽笔画并保留笔画间距；有活动的格子同时变高、变深。空态与扫描纹理为 `Color.primary.opacity(0.10)`。装饰纹理不代表扫描进度或活动数量。

Git 与还原预览共用差异行：仅 `+` / `-` 代码文字区分增删，不给整行铺红绿底。手动项目标签只在项目图标角上显示色点；详情标题和列表选择态保持中性。

新增 RGB 定义只放在 `FizzTheme.swift` 中已声明的 Token。视图、Toast 和共用样式不直接使用系统彩虹色或自定义亮紫；品牌 Logo 仍使用原有图形资源。`FizzDesignSystemTests` 验证浅暗 Token、项目色对比度以及源码里的色值与重点色白名单。更改白名单时同步说明具体交互和颜色的用途。

共用的正文样式指定三档前景色。主按钮玻璃单独搭配紫色底与灰白字；次要按钮、分段和侧栏可在暗色下用 `controlInk` 指定前景，避免离屏渲染时回退为黑字。中英文和数字使用系统苹方，指标数字保留等宽数字排版。

会话列表只为日志识别到的模型显示品牌图标。图标采用 [LobeHub Icons 的透明 PNG](https://github.com/lobehub/lobe-icons/tree/05260484d9f4de68f90cc87a634ae68fa4043efd/packages/static-png/light)，等比缩至 96px，与 [MIT 许可](../macos/Resources/Icons/Models/LICENSE-LobeHub.txt)一起放在 App 内。部分渐变 SVG 在 AppKit 中无法完整绘制；单色标识随外观着色，原版局部在深色下不够清楚的标识也使用单色。

普通界面图标由 `FizzIcon` 优先加载内置 [Kubai 图标](../macos/Resources/Icons/LICENSE)，缺项回退到 Apple SF Symbols。体检 Agent 沿用 LobeHub 的 Claude、OpenAI、Gemini 标识。Git、Node.js 和 Python 用 [Simple Icons](https://github.com/simple-icons/simple-icons/tree/28241d80f8422eaed317ef968ad1e40b6d0d9163/icons) 的单色 SVG；随 App 附上游 CC0 声明和[各图标说明](../macos/Resources/Icons/Tools/NOTICE.md)，含 Git 图标的 CC BY 3.0 署名。
