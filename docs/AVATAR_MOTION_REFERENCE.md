# Grok Bot 头像动效参考

两份参考各自解决不同问题：

- [SkyWT 解析](https://skywt.cn/blog/grok-bot-avatar-animation-analysis) 给出引擎分层：25 个身体、9 个表情、28 条 clip、13 种 morph、53 个状态，以及 clip / state / morph 的组合方式。
- [grokbot.yin.wiki](https://grokbot.yin.wiki/index.html) 是反混淆后的可运行还原；`js/vendor/grok-player.js` + `grok-recipes.json` 可以逐帧核对状态机、bridge、眨眼、注视、poke 和球面眼睛。`shapes.html` 补充 25 个形状的生成器、轮廓算法、seat 和 3D 环结构。

## 参考引擎的分层

1. **身体几何**：不是 25 张平面图，而是参数化 3D。`sphere` 单独处理；其余主要是 `revolve`、`extrusion`、`loft`、球链和超椭圆。静止时用正交投影把 3D 轮廓投到 SVG。
2. **眼睛落座**：`front` 贴正面，`wrap` 沿曲面，`wrapX` 沿横向曲面，`loft` 贴放样面。眼睛不是简单跟着身体缩放，而是先按表情构造中心线，再映射到对应表面；所以转头时会被压扁、弯曲、遮挡。
3. **clip**：28 条，每条只描述 `position` / `rotation` / `squash` / `zoom` / `lids` / `expression` 六类 track。track 用关键帧和三次贝塞尔求值。
4. **state**：53 个，每个状态组合 clip、固定表情、morph、`next` 和 `holdSeconds`。clip 列表会按状态和种子洗牌，避免每轮完全一样。
5. **bridge**：状态切换不是硬切。先用当前帧生成一条 0.35s bridge clip，旋转按最短角度、位置/挤压/zoom/眼睑分别插值，再进入新状态。
6. **gaze**：指针位置先变成 ±1 的注视向量，头部按 `-14°~-19°` 俯仰、`18°~26°` 偏航转过去，同时有极小的位置偏移；眼睛再做剩余偏移。不是只有眼珠在动。
7. **poke**：`blink` 0.26s；`nod` 0.5s、约 16°；`bounce` 0.62s，带 8% 横向/10% 纵向挤压；`spin` 1.3s，`180° × (1 - cos(πt))` 转满一圈。
8. **morph**：13 种身体替换/环境图元。它和表情、clip 是三条独立轨道，状态可以只换身体而不换动作。
9. **reduced motion**：暂停在 settle 后的静帧，不启动 rAF。

## 我们原来的问题

- `ShapeAvatar` 用的是正面轮廓 + 横向缩放/skew 模拟转身。90° 时缩到 0.14 再镜像，看起来像翻纸片，不是转立体。
- 眼睛只是把两条竖线整体缩放。cloud 的曲面、square 的正面厚度、sparkle/clover 的凹形都没有参与投影。
- 注视只移动眼睛几个像素，头不转；点头、弹跳、转圈的时长和曲线也和参考不一致。
- 表情没有真正换成参考的 happy 拱形、surprised 放大等中心线，只是压扁中性眼。
- 状态 clip 没有洗牌，bridge 只混姿态，没有最短角度和分层处理。

## 五个形状的真实几何

本轮只保留 `sphere` / `cloud` / `square` / `sparkle` / `clover`。

### extrusion：square / sparkle / clover

参考的 `tQ(size, path)` 实际等于 `tj(size, path, 0.36, 0.22)`：

- `0.36` 是 `halfDepth`，不是“半厚加倒角”。
- `0.22` 是倒角半径。
- 每侧 5 个环，从一个端面走到另一侧端面。
- `z = ±(halfDepth - bevel + bevel × sin(p))`。
- `scale = 1 - bevel / minHalfExtent × (1 - cos(p))`。
- 因此最大宽度在中间厚度，端面略收小；眼睛的 `faceZ` 就是最大半厚。

这解释了旧实现为什么会纸片化：之前把 `faceZ + bevel` 当成半厚，正面又被直接盖在最上层，侧环没有参与遮挡。

### loft：cloud

参考 `tH(..., depth = 0.72, rh = 0.72)`：

- 17 个环，角度从 `-π/2` 到 `π/2`。
- `z = depth × sin(a)`。
- `scale = cos(a) ^ rh`。
- 轮廓以包围盒中心缩放，赤道最宽，上下收成尖点。
- 眼睛 seat 的 `surfaceZ(x, y)` 由轮廓向外发射线求边界，再用同一个 `depth / rh` 公式得到曲面高度。

`faceZ` 和 `depth` 都按当前 `shape.transform` 反算回局部坐标，避免先缩放再算厚度造成比例错误。

### sphere

球体不生成环，身体始终是圆；眼睛逐点取 `z = sqrt(R² - x² - y²)`，再用同一套旋转和挤压投影。球转到背面时，眼睛按法线裁掉。

## 面片渲染

SVG 里不是“所有侧环拼成一张暗色 path”。每个四边形面片分开计算：

1. 轮廓先按当前形状整理成一致绕序，再做一次 Chaikin 平滑细分。
2. 每个环的顶点先乘环缩放，再乘三轴旋转矩阵。
3. 面法线由旋转后的三个顶点叉积得到。
4. `nz <= 0` 的面剔除；extrusion 的端面和 loft 的侧面使用同一规则。
5. 亮度 `shade = 0.18 + 0.82 × max(0, normal · light)`，`light = normalize([-0.5, 0.6, 0.62])`。
6. 可见面先按亮度桶聚合；桶再按平均深度从远到近绘制，每个桶合并成一个 path。
7. path 用同色细描边补上相邻面片之间的抗锯齿缝。

当前每帧最多更新 10 条 mesh path；五个形状在 60 Hz 下实测稳定。没有逐面独立 DOM，也没有引入 WebGL 或动画库。

## 眼睛 seat

眼睛先由表情生成中轴形状，再落座；不是先把两条中性竖线缩放。

参考比例：

- `widthScale = eye.width / 0.26`
- `offsetScale = eye.height / 0.57`
- `gapScale = eye.gap / 0.64`
- 中心横向 `±(0.32 + offX) × gapScale`
- 中心纵向 `sin(shiftY) - offY × offsetScale`，统一换算到当前形状的局部坐标
- 点位 `x = c + side × (px cosθ - py sinθ) × widthScale`
- 点位 `y = d + (px sinθ + py cosθ) × widthScale × lid`

当前实现：

- `extrusion`：`front` seat，平面在 `z = faceZ`；正面法线 `nz > 0.03` 才显示。
- `sphere` / `loft`：每个点取曲面高度和法线，逐点裁掉背面段；stroke 宽度再乘朝向衰减，避免接近侧脸时留下粗白线。
- `happy` 是真实拱形，`surprised` 是拉长竖线，`calm` 是填充椭圆；三种形态走同一条 0.28s 表情混合。
- 随机扫视只移动眼睛；鼠标进入后才转头部，离开后头部回正。

## 动作参数

- `blink`：0.26s。
- `nod`：0.5s，`pitch = 16° × sin²(πt)`。
- `bounce`：0.62s，横向 8%、纵向 10% 起跳前挤压，回弹拉伸。
- `spin`：`duration = 0.9 + 0.4 × (turns - 1)`，`yaw = 180° × turns × (1 - cos(πt))`。
- 头部注视：约 16.4° 俯仰、21.3° 偏航；眼睛再做少量残余位移。
- `bridge`：0.35s；旋转目标先吸附到离当前角最近的等价角：
  `targetAdjusted = target + 360 × round((current - target) / 360)`。
- state 的 clip 列表按 `stateId + cycle` 做确定性洗牌；同一轮不抖动，每轮顺序会变。

## 本轮边界

- 没跟参考接身体 morph；`Rotation_*` 和 `Bodymoves_*` 不会把五形状临时换成 cloud/clover。
- 裸眼贴图（图片表面）仍使用当前 SVG 多边形和同一投影，不另做 UV。
- 电视和章鱼保持原实现；本轮只改五个 Grok 形状。
