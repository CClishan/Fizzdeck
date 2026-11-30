# FizzDeck 原生色彩规则

状态和项目身份都要有文字或图标，不能只靠颜色区分。用实机的浅色和暗色截图核对每屏的用色比例。

| 层 | 预算与用法 |
| --- | --- |
| 中性骨架 | 页面、卡片、侧栏和控件底色保持中性。两种外观都按页面、卡片、浮层逐级提亮。框体 `stroke` 与分割线 `hairline` 均为 1 个物理像素；分割线更淡。悬停、选中和侧栏焦点靠底色与细描边区分。 |
| 重点 | 每个操作区只突出一个主动作，使用 `FizzActionButton(prominence: .primary)` 的蓝色玻璃。紫色 `accent` 用于首次发现的当前步骤、目录图焦点和拖放目标。 |
| 语义状态 | `statusDanger` 表示失败或阻塞，`statusWarning` 表示需要关注，`statusSuccess` 表示成功或运行中。用于状态图标、6pt 圆点或 10–12% 透明度的轻胶囊。正文和大面积提示底保持中性；原生确认对话框保留系统的 destructive 语义。 |
| 图标与数据 | `FizzIcon` 以用途决定颜色：导航和信息用蓝或蓝灰，执行和通过用绿，目录和时间用暖橙，对话与 AI 用紫，错误与破坏性动作用状态色。浅色使用较深的色阶，暗色使用较亮的色阶。复盘的对话数、时长、费用、Tokens 依次用蓝、绿、橙、紫；活跃日历和小时分布沿用对话蓝，提交圆点用紫。`ProjectAccentColor` 仍用于项目身份、周历和项目趋势。 |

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
| `primaryButtonTint` | `#3458A2` | `#394E7E` |
| `primaryButtonInk` | `#F7FAFF` | `#F0F4FF` |
| `slateInk` | `#526982` | `#98ACC6` |
| `blueInk` | `#365EB2` | `#85A6FF` |
| `greenInk` | `#227457` | `#65CDA3` |
| `amberInk` | `#995B22` | `#EDA965` |
| `violetInk` | `#7851A9` | `#BD94FA` |
| `accent` | `#66518F` | `#9A88BA` |
| `accentSoft` | `#66518F`，10% | `#9A88BA`，16% |
| `statusDanger` | `#A6404B` | `#D98D97` |
| `statusWarning` | `#97551F` | `#CCA172` |
| `statusSuccess` | `#3C7259` | `#83B39D` |

匿名分享卡的「项目 1–5」按贡献排名依次取不同项目色，避免相邻色带因路径散列得到相同颜色而混在一起。「其他」保持中性。显示项目名时沿用项目自身的颜色。两种分享样式只给实际数据着色，零值区保留底色。

工作台周历沿用 10–14% 不透明度的项目色，项目详情页的短识别条使用封面项目色。磁盘不足时容量条用警告色；体检的可清理目录用分组颜色对应类别行。热力图的圆点按活动量改变尺寸和颜色强度，零值保留小灰点。复盘卡底部仅连接相邻的已知值，缺记录的位置留空。空态与扫描纹理为 `Color.primary.opacity(0.10)`，不代表扫描进度或活动数量。

Git 与还原预览共用差异行：仅 `+` / `-` 代码文字区分增删，不给整行铺红绿底。手动项目标签只在项目图标角上显示色点；详情标题和列表选择态保持中性。

新增 RGB 定义只放在 `FizzTheme.swift` 中已声明的 Token。视图、Toast 和共用样式不直接使用系统彩虹色或自定义亮紫；品牌 Logo 仍使用原有图形资源。`FizzDesignSystemTests` 验证浅暗 Token、项目色对比度以及源码里的色值与重点色白名单。更改白名单时同步说明具体交互和颜色的用途。

共用正文指定三档前景色。原生下拉会读取第三档作为按钮底，`FizzMenuPicker` 单独把它指定为轻量的 `selectedFill`，文字与箭头保持清楚。主按钮失焦时用普通字色，配合系统玻璃退色。主侧栏、设置导航和窗口工具栏的图标按基础尺寸放大 10%，点击范围沿用原尺寸。中英文和数字使用系统苹方，指标数字保留等宽数字排版。

项目进度、全部会话、全局对话列表及高用量会话共用 `ConversationSessionIcon`。优先识别日志记录的模型；模型缺失或无法识别时，使用已记录的 Agent 标识，不补写模型数据。两者都认不出才显示通用对话图标。18 枚 [LobeHub Icons 透明 PNG](https://github.com/lobehub/lobe-icons/tree/05260484d9f4de68f90cc87a634ae68fa4043efd/packages/static-png/light)等比缩至 96px，与 [MIT 许可](../macos/Resources/Icons/Models/LICENSE-LobeHub.txt)一起打包。Codex 工具用透明单色轮廓，避免其彩色 App 图标的白色底板。单色标识随浅暗外观着色。

`WeeklyRecapMetric.ink` 是复盘、对话用量统计、项目会话概况和费用图表的共用指标色。项目活动左列费用用橙，右列提交用提交热力图的紫；工作台周历的对话与提交图标也分别使用对话蓝和提交紫，项目自身的颜色保留在识别条上。

普通界面图标优先用 [FizzDeck 产品图标](../macos/Resources/Icons/Product)，缺项依次查内置 [Kubai 图标](../macos/Resources/Icons/LICENSE) 和 Apple SF Symbols。SwiftUI 模板图标和网页侧栏的图标随前景色切换。体检 Agent 沿用 LobeHub 的 Claude、OpenAI、Gemini 标识。Git、Node.js 和 Python 用 [Simple Icons](https://github.com/simple-icons/simple-icons/tree/28241d80f8422eaed317ef968ad1e40b6d0d9163/icons) 的单色 SVG；随 App 附上游 CC0 声明和[各图标说明](../macos/Resources/Icons/Tools/NOTICE.md)，含 Git 图标的 CC BY 3.0 署名。
