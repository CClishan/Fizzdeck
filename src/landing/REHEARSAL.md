# FizzDeck 官网 · v0.9.3 / Build 26

## 2026-11-29 · 首屏与 Showcase 动态舞台

首屏 Studio Display 屏幕内不再叠放 `native-090-workbench.webp`，改用 `src/landing/stages/HeroStage.jsx` 的 760 × 495 stageshow 场景。一次播放的脚本在 1.7 秒后把 Studio Atlas 的旧对话换成“对话前先留个标记”，时间滚成“刚刚”，并展开“已留标记”胶囊；停顿 2.8 秒后停在完成态。`poster` 就是完成态，减弱动效直接显示结果，不播等待。

首屏屏幕在 1440 页宽、页面未滚动时为 344 × 224（外层缩放 0.77），减弱动效为 447 × 291；390 页宽为 140 × 91。两侧文案由 `src/landing/i18n.js` 的 `hero.stage` 提供，切换语言后标题、时间与标记同步；中文 `aria-label` 和图注改为“动态界面示意”，`landing.html` 的 no-JS 画面不再引用旧实拍。

`section#views` 不再加载进度、版本、体检三张原生截图，改为 `src/landing/stages/ShowcaseStages.jsx` 的三个 540 × 352 stageshow 场景。三张共用同一 macOS 窗口、侧栏、项目头部和页面页签，只替换中间内容：

- **记得住。** 搜索“工作台”，选中一条 Studio Atlas 对话；其余会话用占位条保留时间线密度。
- **回得去。** 显示 1 个未存版本、`src/landing/Landing.jsx` 的文件级 Diff、按文件还原和存个版本。
- **跑得起。** Node、Git 身份、`.env` 保护通过；`:4770` 被占用时给出“释放并启动”，底部保留上次运行。

三列时每张 336 × 219；`<=960px` 单列用 `fill` 放大到 912 × 594；390px 单列 358 × 233。中英文文案由 `src/landing/i18n.js` 的 `showcase.scenes` 提供，图片容器用 `role="img"` 和本地化 `aria-label` 隐藏内部示意文字。

本地 `npm run build` 通过；导出到 koroo 后 `/fizzdeck?lang=zh`、`?lang=en` 与语言切换均返回 200。Chrome 在 1440 / 390 宽度验证首屏完成态、英文文案、语言切换和减弱动效；无横向溢出、控制台错误或资源失败。三张 Showcase 舞台可见，单列不出现舞台外衬底。下载仍指向 `releases/latest`。

FizzDeck 源码提交 `038c426`，koroo-blog 发布提交 `048afd8` 已上线。正式域名 `/fizzdeck` 的 HTML 与本地 SHA-256 同 `ddee7957e2cc4f7e881e1312470c3257fa6e765c2c1a60339b852febe3a4471d`；入口 JS、运行时与 CSS 三个资源也与本地逐字节一致。页面版本仍为 v0.9.3 / Build 26，未改下载版本。

## v0.9.0 / Build 23 历史记录

四张亮色图都取自本版 1320 × 860pt 的原生 macOS 窗口，使用隔离项目。工作台、进度、版本、体检的源图与 WebP 一一对应；体检使用较长的样例项目列表，未把本机监听进程拍进官网。下载仍指向 GitHub `releases/latest`。本地候选不改变公开官网或下载。

用只含网页输入的独立目录执行 `npm ci` 和 `npm run build`；不要把 `output/`、`macos/` 或 Swift 缓存带进 Tailwind 的扫描范围。运行 `node script/export_landing.mjs <独立的官网候选目录>`，只导出 `landing.html` 和 9 个资源。此目录需要有官网的 `app/fizzdeck/route.ts`。发布后再验证公网实际返回的字节。

- Studio Display 机身 53,770 字节，工作台 WebP 61,152 字节；首屏共 **114,922 字节**，两张图各请求一次。窗口贴在原 2400 × 1610 样机的 `(622, 280, 1156, 753)`。其余三张按需加载。
- Chrome 158 在 1440 × 900、390 × 844 的中英文四个组合下，按实际字形位置统计 hero、showcase、grid、shortcut、FAQ。**20 组主副句全部正好两行**，无裁切、横向溢出或控制台错误，灰色标题最低对比度 4.95:1。放大网页后允许自然换行。
- 核对四张图实际传输字节与源文件 SHA-256、下载链接、切换语言后刷新、键盘跳到正文、FAQ 展开和无 JS 下载。真实项目数据、伴生 Web 工作台和 QA 素材不进官网导出包。

本机[浏览器记录及八张截图](../../output/release-v0.9.0/REVIEW.md)、[窗口原图与 WebP 对照](../../output/release-v0.9.0/native/web-photos.json)。可运行 `bash output/release-v0.9.0/web-work/verify.sh` 在新的独立目录复验；该工作脚本及审阅资料由 Git 忽略。
