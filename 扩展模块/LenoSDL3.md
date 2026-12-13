> 📦 **扩展模块**（非语言内置标准库）· 包名 `LenoSDL3` · import 名 "SDL3"
> 源 README：`Leno/build/leno_module/LenoSDL3/README.md`（本页是同步副本，改请改源）

# LenoSDL3 / lib 目录说明

| 文件 | 作用 |
|---|---|
| `SDL3.leno` | 模块入口（re-export 全部子模块） |
| `sdl_core.leno` | clib 声明、常量、`lib()` + **路径助手** `libDir()` / `libPath()` / `libBare()` |
| `sdl_*.leno` | 窗口 / 渲染 / 字体 / 图片 / 控件等 |
| `win/` `linux/` | SDL3 及其扩展库 |

## 库按平台分目录（2026-11-19 起）

```text
win/SDL3.dll / SDL3_ttf.dll
linux/SDL3.so / SDL3_ttf.so
```

> **2026-12-03 起不再依赖 SDL3_image**：图像加载/保存与 GIF 动画改走 **LenoImage**
> （`image_native.dll` 内含 stb_image + 自写 GIF + 静态 libwebp 解码）。
> `saveImageBMP` / `saveImageWEBP` 现在返回 false（LenoImage 不提供这两种编码）；
> `loadImage` / `loadImageTexture` / `loadAnim` 行为不变。

原来是平铺在 `lib/` 下。改成子目录是为了和 `LenoSqlite` / `LenoQR` / `LenoWeb` / `LenoMusic`
统一，也为将来可能带的 Android 产物（SDL3 的 Android 产物要走官方 Gradle/CMake 工程，
不是"丢个 .so 就行"）留位置。

### 路径算法只有一份

模块里有 4 个加载点：`sdl_core.lib()`、`sdl_font.ttfLib()`、`sdl_image.imgLib()`、
`sdl_filedialog._ensureLib()`。它们**都调用 `sdl_core` 导出的助手**，不要各写一份：

```leno
// 平台子目录优先，兜底裸名（打包后库被复制到 exe 同目录）
try { g_lib = ffi.load(libPath("SDL3_ttf")) }
catch e { g_lib = ffi.load(libBare("SDL3_ttf")) }
```

`libwebp` 系列命名不规则（`libwebp-7.dll` vs `libwebp.so.7`），用 `libDir()` 自己拼前缀。

## 注意

- **`mac` 键已移除**。原先写的是 `mac = "lib/SDL3.so"`，但那个 `.so` 是 Linux ELF ——
  `mac` 键只检查"文件存在"，于是变成**假通过**：打包能过、运行时 dlopen 必失败。
  要支持 macOS：取官方 dmg 里的 dylib 放进 `lib/mac/`，补 `mac = "lib/mac/SDL3.dylib"`，
  并在 `libPath()` 里加 mac 分支。
- 换库后跑 `build\leno.exe build\leno_module\run_all_tests.leno --only LenoSDL3`。
  `test_renderer_texbatch` 会真的建窗口并渲染 ⇒ 能证明库确实加载成功，不是只拼对了路径。

## API 总表（2026-12-13 由 tools/api_docs_gen.leno 从源码补记）

> 签名直接取自 `LenoSDL3/lib/*.leno` 的 `export func`（含默认值/可空/泛型），
> 说明取函数上方注释；**没有注释的留空，未编造语义**。人工补细节时直接改本表。

| 函数 | 签名 | 说明 |
|---|---|---|
| `createCalendar` | `createCalendar(Dict opts): Calendar` | 创建日历控件，opts 配置日期/配色/回调，返回 Calendar |
| `weekdayName` | `weekdayName(int y, int m, int d, Array[string] names): string` | 返回日期 y/m/d 对应的星期名，names 是 7 个星期名的数组 |
| `createPopMenu` | `createPopMenu(Dict opts): PopMenu` | 创建弹出菜单（右键/下拉），opts 配置菜单项与样式，返回 PopMenu |
| `menuFade` | `menuFade(): float` | 菜单（下拉/右键）弹出淡入的进度（0~1）—— 自测断言用（2026-11-27） |
| `createCheckBox` | `createCheckBox(Dict opts): CheckBox` | 创建复选框控件，opts 支持 checked/text/配色等，返回 CheckBox |
| `createButton` | `createButton(Dict opts): Button` | 创建按钮控件，opts 支持 text/on_click/配色等，返回 Button |
| `createLabel` | `createLabel(Dict opts): Label` | 创建文本标签控件，opts 支持 text/font_size/align/wrap 等，返回 Label |
| `edit_set_marks` | `edit_set_marks(Edit e, Array[int] ls)` | ★ 2026-12-11：行号栏书签（Edit 方法数已满 ⇒ 走模块级自由函数，见 sdl_edit 文件尾） |
| `edit_set_marks_color` | `edit_set_marks_color(Edit e, Color c)` | 设置 Edit 行号栏书签标记的颜色（模块级自由函数，等价 Edit.set_marks_color） |
| `edit_on_gutter` | `edit_on_gutter(Edit e, func(int, int):void cb)` | 注册 Edit 行号栏点击回调，cb 收到行号等参数（模块级自由函数） |
| `createEdit` | `createEdit(Dict opts): Edit` | 创建多行文本编辑框，opts 支持 text/multiline/line_numbers/gutter 等，返回 Edit |
| `createRadioButton` | `createRadioButton(Dict opts): RadioButton` | 创建单选按钮控件，opts 支持 checked/group/text 等，返回 RadioButton |
| `createToggle` | `createToggle(Dict opts): Toggle` | 创建开关（Toggle）控件，opts 支持 on/on_color/off_color 等，返回 Toggle |
| `createSlider` | `createSlider(Dict opts): Slider` | 创建滑块控件，opts 支持 min/max/value/vertical 等，返回 Slider |
| `createProgressBar` | `createProgressBar(Dict opts): ProgressBar` | 创建进度条控件，opts 支持 value/min/max/show_text 等，返回 ProgressBar |
| `createListBox` | `createListBox(Dict opts): ListBox` | 创建列表框控件，opts 支持 items/item_h/selected/scroll 等，返回 ListBox |
| `createComboBox` | `createComboBox(Dict opts): ComboBox` | 创建下拉组合框，opts 支持 items/selected/editable/popup_h 等，返回 ComboBox |
| `createPanel` | `createPanel(Dict opts): Panel` | 创建面板（容器）控件，opts 支持 bg_color/border/clip 等，返回 Panel |
| `createTabControl` | `createTabControl(Dict opts): TabControl` | 创建标签页（Tab）控件，opts 支持 tabs/active/tab_h 等，返回 TabControl |
| `createSpinBox` | `createSpinBox(Dict opts): SpinBox` | 创建数字微调框，opts 支持 min/max/step/value/decimals 等，返回 SpinBox |
| `createTable` | `createTable(Dict opts): Table` | 创建表格控件，opts 支持 headers/items/col_widths/frozen_cols 等，返回 Table |
| `closeContextMenus` | `closeContextMenus(Ptr[u8] hwnd)` | **不看宿主还在不在** ⇒ 宿主被换页/隐藏后菜单会继续留在屏幕上、还点不动 ✗ 传 null = 关掉所有窗口的（应用换页时最省事 ✓） |
| `createScrollView` | `createScrollView(Dict opts): ScrollView` | 创建滚动容器，opts 支持 items/bar_auto_hide/scroll_color 等，返回 ScrollView |
| `createVirtualGrid` | `createVirtualGrid(Dict opts): VirtualGrid` | 创建虚拟网格：只构建可见项，适合成千上万条的长列表/卡片墙，opts 支持 count/item_w/item_h/gap 等 |
| `createTreeView` | `createTreeView(Dict opts): TreeView` | 创建树形控件，opts 支持 items/checkable/show_lines/indent 等，返回 TreeView |
| `createBarChart` | `createBarChart(Dict opts): BarChart` | 创建柱状图，opts 支持 title/show_grid/show_values 等，返回 BarChart |
| `createLineChart` | `createLineChart(Dict opts): LineChart` | 创建折线图，opts 同柱状图（title/show_grid/show_points 等），返回 LineChart |
| `createPieChart` | `createPieChart(Dict opts): PieChart` | 创建饼图，opts 同柱状图，返回 PieChart |
| `createTray` | `createTray(Dict opts): Tray` | 创建系统托盘图标：opts 仅 icon（路径）+ tooltip（悬停提示）；失败返回 _ptr=null 的空壳，不抛错（托盘不可用不阻断启动） |
| `createImageView` | `createImageView(Dict opts): ImageView` | 创建图片显示控件，opts 支持 image_path/image_mode/overlay 等，返回 ImageView；同路径纹理共享缓存 |
| `imageCacheCount` | `imageCacheCount(): int` | 图片纹理共享缓存（2026-10-27 补）：同一路径的 ImageView 共用一个纹理， 整页重建后不必重新解码 ⇒ 不再"重建即闪" ✓ |
| `setImageCacheMax` | `setImageCacheMax(int n)` | 设置图片纹理共享缓存的容量上限（对应 tcx.setCap） |
| `imageCacheRefOf` | `imageCacheRefOf(Ptr[u8] t): int` | 查询纹理 t 在图片缓存中的引用计数（自测/诊断用） |
| `createSeparator` | `createSeparator(Dict opts): Separator` | 创建分隔线控件，opts 支持 dir/thickness/color/margin 等，返回 Separator |
| `createBadge` | `createBadge(Dict opts): Badge` | 创建徽标控件（小红点/数字角标），opts 支持 text/bg_color/radius 等，返回 Badge |
| `createAlert` | `createAlert(Dict opts): Alert` | 创建提示条控件（info/warn/danger/success），opts 支持 kind/text/icon 等，返回 Alert |
| `createSteps` | `createSteps(Dict opts): Steps` | 创建步骤条控件（竖向流程/横向概览），opts 支持 done_color/pending_color/dir 等，返回 Steps |
| `createScrim` | `createScrim(Dict opts): Scrim` | 创建遮罩层（半透明蒙版），opts 支持 color/alpha/visible，返回 Scrim |
| `createLinkButton` | `createLinkButton(Dict opts): LinkButton` | 创建链接样式按钮（带下划线/visited 配色），opts 支持 text/url/underline 等，返回 LinkButton |
| `createSpinner` | `createSpinner(Dict opts): Spinner` | 创建加载转圈动画，opts 支持 running/size/speed/track_color 等，返回 Spinner |
| `createRingProgress` | `createRingProgress(Dict opts): RingProgress` | 创建圆环进度条（idle/sweep/value 三态），opts 支持 value/mode/segments 等，返回 RingProgress |
| `createGroupBox` | `createGroupBox(Dict opts): GroupBox` | 创建分组框（带标题的容器），opts 支持 title/radius/bg_color 等，返回 GroupBox |
| `createGridLayout` | `createGridLayout(Dict opts): GridLayout` | 创建网格布局容器，opts 支持 cols/col_weights/gap/min_col_width 等，返回 GridLayout |
| `createCard` | `createCard(Dict opts): Card` | 创建卡片控件（图/标题/副标题/徽标），opts 支持 image_path/title/subtitle/badge 等，返回 Card |
| `createSplitter` | `createSplitter(Dict opts): Splitter` | 创建可拖动分隔条（两栏比例），opts 支持 ratio/orientation/min_first 等，返回 Splitter |
| `createDragHint` | `createDragHint(Dict opts): DragHint` | 创建拖拽提示控件，opts 支持 bg_color/offset_x/text_color 等，返回 DragHint |
| `createTitleBar` | `createTitleBar(Dict opts): TitleBar` | 创建自绘标题栏（含最小化/最大化/关闭按钮与图标），opts 支持 title/show_minimize 等，返回 TitleBar |
| `parseTitleBarActions` | `parseTitleBarActions(Array[Dict] src): Array[TitleBarAction]` | 标题栏「动作按钮」的两个纯函数也透出去（调用方/示例/测试都靠同一份判定 ✓，2026-10-07 ✓） |
| `is_builtin_icon` | `is_builtin_icon(string n): bool` | 判断字符串 n 是否为框架内置图标名（标题栏动作按钮用） |
| `createCanvas` | `createCanvas(Dict opts): Canvas` | 创建自绘画布容器（可自定义绘制），opts 支持 bg_color/clip/pad 等，返回 Canvas |
| `isTrayEntryChecked` | `isTrayEntryChecked(Ptr[u8] e): bool` | 查询托盘菜单条目 e 是否处于勾选态 |
| `isTrayEntryEnabled` | `isTrayEntryEnabled(Ptr[u8] e): bool` | 查询托盘菜单条目 e 是否可用 |
| `setTrayEntryEnabled` | `setTrayEntryEnabled(Ptr[u8] e, bool v)` | 设置托盘菜单条目 e 的可用状态为 v |
| `setTrayEntryLabel` | `setTrayEntryLabel(Ptr[u8] e, string l)` | 修改托盘菜单条目 e 的显示文字为 l |
| `setTrayEntryChecked` | `setTrayEntryChecked(Ptr[u8] e, bool v)` | 设置托盘菜单条目 e 的勾选态为 v |
| `clickTrayEntry` | `clickTrayEntry(Ptr[u8] e)` | 模拟点击托盘条目（同步执行其回调）—— 托盘应用的无头自测入口 ✓ |
| `interceptTrayClick` | `interceptTrayClick(): bool` | 先 createTray，再调本函数开拦截；**不要调 tray.getMenu()**（不建菜单 ⇒ SDL 永不开它的 模态菜单 ⇒ 画面不冻结 ✓）。之后在主循环里 pollTrayClick() 取"图标被点 + 光标位置" ✓ |
| `releaseTrayClick` | `releaseTrayClick()` | 释放托盘点击拦截（配合 interceptTrayClick 使用，结束拦截态） |
| `pollTrayClick` | `pollTrayClick(): Array` | 在主循环里取出"托盘图标被点 + 光标位置"的记录（配合 interceptTrayClick） |
| `clickTrayIcon` | `clickTrayIcon(int kind = 2): bool` | 模拟点击托盘图标（kind 指定点击类型，默认 2），返回是否成功 |
| `setTipDelay` | `setTipDelay(int ms)` | 设置提示气泡的悬停延迟（毫秒） |
| `tipReport` | `tipReport(string text, float ax, float ay)` | 手动指定提示气泡（2026-10-27 补）：给"进度条悬停显示时间"这类**内容随光标变化**的提示用 on_hover 拿到光标处的值 ⇒ 格式化后调 tipReport(text, x, y)；鼠标离开时 tipClear() ✓ |
| `tipClear` | `tipClear()` | 清除当前提示气泡（无条件；多人共屏时推荐用 tipClearEx 只清自己的） |
| `tipReportEx` | `tipReportEx(string owner, string text, float ax, float ay)` | 带**归属者**的版本（推荐）：气泡归 owner，别处清不掉，只受 'tipClearEx(owner)' 管 ✓ on_hover 这类"手动弹气泡"的回调必须用它 —— 用无条件 tipClear 会把别人的提示一起清掉 ✗ |
| `tipSetWindow` | `tipSetWindow(int wid)` | 应用**主动**弹气泡（如异步 LSP hover）时，没有真实 mouse motion 帮你设置窗口 ID ⇒ 要自己设， 否则 tipRender 因 'wid != _tipWindowId' 直接跳过绘制。真实 motion 时会由 Window 再设一遍。 |
| `tipClearEx` | `tipClearEx(string owner)` | 只清除归属 owner 的提示气泡（"有主"的气泡只由它自己的 owner 清） |
| `tipOwner` | `tipOwner(): string` | 返回当前提示气泡的归属者 owner（没有 ⇒ ""） |
| `tipVisible` | `tipVisible(): bool` | 诊断：提示气泡当前是否已显示 / 当前文本（排障"没弹出来"用 ✓） |
| `tipFade` | `tipFade(): float` | 返回当前提示气泡的淡入进度（0~1） |
| `tipText` | `tipText(): string` | 返回当前提示气泡的文本（没有 ⇒ ""） |
| `toast` | `toast(string text)` | 弹出一条文字提示（默认类型/时长/位置） |
| `toastKind` | `toastKind(string text, int kind)` | 弹出文字提示并指定类型 kind |
| `toastFull` | `toastFull(string text, int kind = 0, int ms = 2400, int pos = 0)` | 弹出文字提示，完整指定类型 kind、时长 ms（默认 2400）、位置 pos |
| `toastClear` | `toastClear()` | 清除当前文字提示 |
| `setToastDuration` | `setToastDuration(int ms)` | 设置文字提示的默认停留时长（毫秒） |
| `setToastMargin` | `setToastMargin(float px)` | 设置文字提示距屏幕边缘的边距（px） |
| `setToastMaxWidth` | `setToastMaxWidth(float px)` | 设置文字提示的最大宽度（px） |
| `setToastPosition` | `setToastPosition(int pos)` | 设置文字提示的默认显示位置 pos |
| `setToastFontSize` | `setToastFontSize(float px)` | 设置文字提示的字号（px） |
| `toastVisible` | `toastVisible(): bool` | 诊断（自检/排障）：分得清"没弹出来"与"弹了但被清/没画" ✓ |
| `toastCurrent` | `toastCurrent(): string` | 返回当前文字提示的文本（没有 ⇒ ""） |
| `frameId` | `frameId(): int` | 全局帧号（每帧 +1）：量实际帧率 / 判断动画是否在跑（≈ 帧数 ÷ 时间）✓ |
| `createHBox` | `createHBox(Dict opts): HBox` | 创建水平排列容器，opts 配置间距/子控件等，返回 HBox |
| `createVBox` | `createVBox(Dict opts): VBox` | 创建垂直排列容器，opts 配置间距/子控件等，返回 VBox |
| `createAnchorBox` | `createAnchorBox(Dict opts): AnchorBox` | 创建锚点布局容器（子控件按锚点贴边/拉伸），返回 AnchorBox |
| `createOverlayDialog` | `createOverlayDialog(Dict opts): OverlayDialog` | 创建浮层对话框（画在宿主窗口内，不新开 OS 窗口），opts 配置内容与样式 |
| `createDialogWindow` | `createDialogWindow(Dict style): Window` | 按样式字典 style 创建一个对话框窗口（模态用） |
| `createModelessDialog` | `createModelessDialog(Dict style): Window` | 按样式字典 style 创建一个非模态对话框窗口 |
| `runModal` | `runModal(Window win, any onEvent, any onRender): bool` | 'isRunLoopActive' 的说明）⇒ 异步路径下结果必须由按钮/关闭回调交出 ✓ 返回 bool：true = 真的阻塞跑完模态循环；false = 主循环已在跑、只注册了窗口（★ 2026-11-08） |
| `isRunLoopActive` | `isRunLoopActive(): bool` | 主循环是否已在运行（'runModal' 是否只是个"注册"动作） |
| `modState` | `modState(): int` | 但那里没有 Event 可问 —— 以前只能应用自己开 FFI 调 SDL_GetModState。 位口径与 Event.keyMod() 一致：LSHIFT=1 / RSHIFT=2 / LCTRL=64 / RCTRL=128 / LALT=256 / RALT=512。 |
| `dialogLabel` | `dialogLabel(string text, float fontSize, Color color = 0, int align = 0): Label` | 对话框布局辅助：创建带指定文字/字号/颜色/对齐的 Label（转发 sdl_dialog） |
| `dialogPropRow` | `dialogPropRow(string label, string value, float maxW): HBox` | 对话框布局辅助：生成"标签 + 值"一行（值为 Label），maxW 限制值宽 |
| `dialogButtonRow` | `dialogButtonRow(Array[Button] buttons, float spacing = 8.0): HBox` | 对话框布局辅助：把若干按钮排成一行，spacing 为间隔（默认 8） |
| `dialogSpacer` | `dialogSpacer(): Label` | 对话框布局辅助：生成一个空 Label 作占位间隔 |
| `testClickAt` | `testClickAt(int wid, float x, float y): bool` | 自测用：向某窗口注入鼠标事件（**客户区**坐标 ✓；详见 sdl_window 的同名函数） |
| `testRightClickAt` | `testRightClickAt(int wid, float x, float y): bool` | 自测用：向窗口 wid 客户区 (x,y) 注入一次右键点击 |
| `testMouseAt` | `testMouseAt(int wid, float x, float y, bool pressed): bool` | 自测用：向窗口 wid 客户区 (x,y) 注入鼠标按下/抬起（pressed 指定是否按下） |
| `testDblClickAt` | `testDblClickAt(int wid, float x, float y, int button = 1): bool` | ★ 2026-11-28：注入一次**双击**（四条事件：down/up clicks=1 + down/up clicks=2） 此前 'clicks' 写死 1 ⇒ Table/Canvas/TreeView/标题栏/Edit 的双击路径全都无法自动回归 ✗ |
| `testMoveAt` | `testMoveAt(int wid, float x, float y, int buttons = 0): bool` | 自测用：向窗口 wid 客户区 (x,y) 注入鼠标移动，buttons 为按键位掩码（0=未按下） |
| `testTouchDown` | `testTouchDown(int wid, float x, float y): bool` | ★ 2026-11-21：注入**手指**触点（自测用，与 Android 真实手指同一条代码路径 ✓） ⚠ 一帧一个事件：down → move ×N → up（同帧多条 motion 会被主循环合并成一条 ✗） |
| `testTouchUp` | `testTouchUp(int wid, float x, float y): bool` | 自测用：向窗口 wid 注入手指抬起触点 (x,y) |
| `testTouchMove` | `testTouchMove(int wid, float x, float y): bool` | 自测用：向窗口 wid 注入手指移动触点 (x,y) |
| `testWheelAt` | `testWheelAt(int wid, float x, float y, float dy, int mod = 0): bool` | ★ 2026-11-01：注入一次鼠标滚轮（'dy' 负 = 向下滚）—— 验"滚到底自动加载" ✓ |
| `testFocusLost` | `testFocusLost(int wid): bool` | 自测用：向窗口 wid 注入"失去焦点"事件 |
| `testKeyDown` | `testKeyDown(int wid, int scancode, int mod = 0): bool` | ★ 2026-10-13：注入一次按键（焦点链 Tab / Shift+Tab / Enter / Space 的自动回归要用 ✓） |
| `testGlobalEvent` | `testGlobalEvent(int evType): bool` | 这些在桌面上永远不会自然发生，却决定手机上会不会白烧电、离屏纹理会不悬空 ⇒ 要能自动化 ✓ 例：'testGlobalEvent(EventType.DID_ENTER_BACKGROUND)' |
| `isBackgrounded` | `isBackgrounded(): bool` | 当前是否处于"后台"（切出去后框架停止出帧 ✓） |
| `testFocusGained` | `testFocusGained(int wid): bool` | 自测用：向窗口 wid 注入"获得焦点"事件 |
| `testLastAppliedCursor` | `testLastAppliedCursor(): int` | ★ 2026-10-13：读**上一次真正应用**的光标 kind（-1 = 从未应用过 ✓）—— "悬停是手型、按下去不能变成箭头"这条回归要用 ✓（用法见 'leno_gui/自测/test_cursor_press.leno'） |
| `testLastAppliedReq` | `testLastAppliedReq(): int` | 诊断用：上一次应用光标时的**两个来源**（无人请求 / 被强制 ⇒ -1 ✓） |
| `testLastAppliedForce` | `testLastAppliedForce(): int` | 诊断用：上一次被强制（forceFrameCursor）设置的光标 kind |
| `dialogTitleBar` | `dialogTitleBar(Window dlg2, string title): TitleBar` | 为对话框 dlg2 生成标题栏（给定标题 title，转发 sdl_dialog） |
| `dialogTitleBarEx` | `dialogTitleBarEx(Window dlg2, string title, any style): TitleBar` | 可覆盖配色的版本（2026-11-27 反哺 Aria 登录窗白底标题栏；style = Dict 或 null） |
| `dialogFramePaint` | `dialogFramePaint(Renderer r, int w, int h)` | 对话框布局辅助：在渲染器 r 上画对话框边框/背景（尺寸 w×h） |
| `msgBox` | `msgBox(string title, Array[string] lines, string okText, string cancelText, bool danger, func():void onOk)` | ★ 回调式：onOk 在用户点主按钮之后触发（**不要**写成 'if msgBox(...) {}' —— 主循环已跑时 runModal 立即返回 ⇒ 那样恒判 false、点确认毫无反应 ✗，这是实测踩过的坑 ✓） |
| `msgBoxIn` | `msgBoxIn(Window parent, string title, Array[string] lines, string okText, string cancelText, bool danger, func():void onOk)` | ★ 2026-12-02：浮层版确认框 —— 画在 'parent' 窗口里（不开第二个 OS 窗口；参数/回调同 msgBox） |
| `pickColor` | `pickColor(Dict opts, func(Color):void onPick)` | ⚠ 别把回调塞进 Dict：'opts.get(...) as func(Color):void' 实测恒为 null（见 sdl_colorpicker 的注释） 面板：8 个常用色板 + R/G/B/A 滑杆 + 实时预览 + 十六进制值；取消 / ESC / ✕ 不回调 ✓ |
| `pickColorOverlay` | `pickColorOverlay(Window win, Dict opts, func(Color):void onPick)` | ★ 2026-12-06：**窗口内浮层**版取色（不新开 OS 窗口）—— 同一套面板挂在 OverlayDialog 上。 桌面应用里"点色块改颜色"应该用这个；pickColor 留给需要独立窗口的场合（或移动端）。 |
| `pickFontOverlay` | `pickFontOverlay(Window win, Dict opts, func(string, float):void onPick)` | pickFontOverlay(app.win, {font_path: 当前, font_size: 当前字号}, func(string path, float size) { ... }) |
| `font_files` | `font_files(): Array[string]` | 返回系统可用的字体文件路径数组 |
| `createFontBox` | `createFontBox(Dict opts): FontBox` | 字体框：显示用选中字体渲染的样例文字，点一下由应用弹 pickFontOverlay（与颜色色块同用法） |
| `schema_keys` | `schema_keys(string typ): Array[string]` | sdl_ui 的 .ui 加载、LenoIDE 设计器的属性行/默认值/中文名、文档 都从这里派生。 别在别处再抄一份键表/默认值 —— 那正是这次整治的"漂移"根源。 |
| `schema_has` | `schema_has(string typ, string key): bool` | 查询控件类型 typ 是否支持属性键 key |
| `schema_scope` | `schema_scope(string typ, string key): string` | 查询类型 typ 的属性键 key 的作用域 |
| `schema_def` | `schema_def(string typ, string key): string` | 查询类型 typ 的属性键 key 的默认值（文本形式） |
| `schema_typed_kind` | `schema_typed_kind(string typ, string key): string` | 按类型 typ 查询属性键 key 的类型标注（如 num/color/bool） |
| `schema_kind` | `schema_kind(string key): string` | 查询属性键 key 的类型标注（全局表，不区分控件类型） |
| `schema_label` | `schema_label(string key): string` | 查询属性键 key 的中文显示名（设计器属性面板用） |
| `schema_choices` | `schema_choices(string key): Array[string]` | 查询枚举型属性键 key 的候选值数组 |
| `schema_choice_labels` | `schema_choice_labels(string key): Array[string]` | 查询枚举型属性键 key 候选值的中文显示名数组 |
| `init` | `init(int flags = 32): bool` | 初始化 SDL（flags 默认 32=video 等），成功返回 true |
| `initVideo` | `initVideo(): bool` | 只初始化 SDL 视频子系统，成功返回 true |
| `quit` | `quit()` | 外部 bat 替换 exe 时文件被占用、连续 15 次 move 全失败（30 秒后写 aria_update.err）。 要退出程序请用 **'requestExit()'**（下面那个：置 _exitRequested，让 win.run 返回）。 |
| `exitApp` | `exitApp()` | ★ 2026-11-08：语义明确的退出入口 —— 名字直说"退出应用"，避免再有人误用 quit()。 等价于 requestExit()（deployd 那种"启动-停止"也走这个）✓ |
| `frameTotal` | `frameTotal(): int` | ★ 2026-11-08 诊断：累计渲染帧数 + 当前定时器明细（排查空闲 CPU 占用用） |
| `timerDump` | `timerDump(): string` | 返回当前定时器明细文本（各定时器的间隔/是否运行/归属窗口），排查空闲 CPU 用 |
| `getError` | `getError(): string` | 返回 SDL 最近一次错误的文本（SDL_GetError） |
| `getDisplayPixelDensity` | `getDisplayPixelDensity(): float` | 应用一般**不需要**自己调 —— 框架的 'Window.getSize()' / 'Renderer' 已按它换算 ✓ （'contentScale' 在 Android 上不可信：'SDL_GetWindowDisplayScale' 实测恒返回 1.0） |
| `delay` | `delay(int ms)` | 让当前线程休眠 ms 毫秒（SDL_Delay） |
| `getTicks` | `getTicks(): int` | 返回自 SDL 初始化以来的毫秒数（SDL_GetTicks） |
| `renderDrivers` | `renderDrivers(): Array[string]` | 本机可用的渲染驱动名（排查/自测用：看 SDL_RENDER_DRIVER 这类名字对应哪个真实驱动 ✓） |
| `startTextInput` | `startTextInput(Ptr[u8] w): bool` | 在窗口 w 启动文本输入（弹出软键盘/IME），成功返回 true |
| `stopTextInput` | `stopTextInput(Ptr[u8] w): bool` | 停止窗口 w 的文本输入，成功返回 true |
| `setTextInputArea` | `setTextInputArea(Ptr[u8] w, Ptr[u8] rect, int cursor): bool` | 设置窗口 w 的文本输入区域 rect 与光标位置 cursor（IME 候选框定位） |
| `getMouseState` | `getMouseState(): int` | 返回当前鼠标按键状态位掩码（SDL_GetMouseState） |
| `currentMousePos` | `currentMousePos(): [float, float]` | ★ 2026-12-06：拖放要"当前指针位置 + 左键是否还按着"（设计器把工具箱拖到预览上） |
| `load_ui` | `load_ui(string path): UiWindow` | ★ 2026-12-06：一个窗口一个 .ui —— 从 JSON 建窗口，行为在 .leno 里按 id 绑定 |
| `load_ui_overlay` | `load_ui_overlay(Window host, string path): UiWindow` | ★ 2026-12-08：浮层 .ui（kind: "overlay"）→ OverlayDialog，挂到 host 窗口；用法同 load_ui |
| `load_ui_dialog` | `load_ui_dialog(Window host, string path): UiWindow` | ★ 2026-12-08：同一份 .ui → **真对话框窗口**（独立 OS 弹窗，模态）；show() 弹出 / close() 关闭 |
| `ui_opts` | `ui_opts(Dict d): Dict` | ★ 2026-12-06：'.ui' 节点 → createXxx 的 opts（LenoIDE 设计器的真控件预览直接复用， 保证"设计器能改的键"和"运行时认的键"是**同一份表**，不会再各写一份然后漂移） |
| `ui_events` | `ui_events(string typ): Array[string]` | 控件支持的事件名（设计器双击弹窗列事件用；与运行时 bind 派发表同源） |
| `tipReportSpans` | `tipReportSpans(string owner, string text, Array[Array[TipSpan]] spans, float ax, float ay)` | 带颜色的气泡（LSP hover 用）：spans[i] 与 text 的第 i 行一一对应 |
| `tipReportSpansNow` | `tipReportSpansNow(string owner, string text, Array[Array[TipSpan]] spans, float ax, float ay)` | ★ 2026-12-08：立即显示的气泡（LenoIDE 输入参数提示用，详见 sdl_tooltip.tipReportSpansNow） |
| `mouseLeftDown` | `mouseLeftDown(): bool` | 当前鼠标左键是否按下 |
| `getGlobalMouseState` | `getGlobalMouseState(): int` | 返回全局（屏幕）鼠标按键状态位掩码（SDL_GetGlobalMouseState） |
| `getDisplayUsableAt` | `getDisplayUsableAt(int x, int y): [int, int, int, int]` | ⚠ 这里同样"先解构再 return"：直接转发在老版 leno.exe 上会报假的"类型不匹配" （2026-11-16 已在语言侧修好，详见 sdl_core.leno 里那段说明）⇒ 保留显式解构以兼容旧 VM ✓ |
| `getDisplayUsable` | `getDisplayUsable(int displayId): [int, int, int, int]` | 返回显示器 displayId 的可用区域 [x, y, w, h]（虚拟桌面坐标，可为负） |
| `showCursor` | `showCursor(): bool` | 显示系统鼠标光标，成功返回 true |
| `hideCursor` | `hideCursor(): bool` | 隐藏系统鼠标光标，成功返回 true |
| `cursorVisible` | `cursorVisible(): bool` | 当前系统鼠标光标是否可见 |
| `warpMouse` | `warpMouse(Ptr[u8] w, float x, float y): bool` | 把鼠标指针移动到窗口 w 内的 (x,y) |
| `setSystemCursor` | `setSystemCursor(int kind): Ptr[u8]` | 把系统光标设为 kind 指定的形状，返回光标句柄 |
| `showMessageBox` | `showMessageBox(string title, string msg, int flags = 0)` | 弹出一个原生消息框（标题 title、正文 msg、flags 指定按钮/图标） |
| `setPopupCapture` | `setPopupCapture(float x, float y, float w, float h)` | · 应用在事件回调里**直投**给浮层控件（如 'lb.process(ev)'）时没有上下文 ⇒ 落到"无窗口"槽 ⇒ 'inPopupCapture' 返回 false ⇒ 直投能正常生效 ✓（这正是自定义浮层要的 ✓） |
| `clearPopupCapture` | `clearPopupCapture()` | 清除所有已登记的弹层捕获区 |
| `inPopupCapture` | `inPopupCapture(float mx, float my): bool` | 判断屏幕坐标 (mx,my) 是否落在某个已展开的弹层捕获区内 |
| `setDispatchWindow` | `setDispatchWindow(int wid)` | 派发/渲染上下文（框架内部用；自检也用它来模拟"某个窗口"的判定 ✓） |
| `clearDispatchWindow` | `clearDispatchWindow()` | 清除当前派发/渲染窗口上下文（回到"无窗口"状态） |
| `dispatchWid` | `dispatchWid(): int` | ★ 2026-11-17：'markFrameRedraw()' 的归属就是看它 —— 有上下文 ⇒ 只脏那个窗口。 自测/诊断可用（断言"定时器回调里应当 -1 ⇒ 退回全局重绘" ✓） |
| `markFrameRedraw` | `markFrameRedraw()` | 标记当前帧需要重绘：有派发窗口时只脏那个窗口，否则全局重绘 |
| `requestRedraw` | `requestRedraw()` | 请求全局重绘一次 |
| `requestRedrawWindow` | `requestRedrawWindow(int wid)` | （实测：Aria 桌面歌词 20fps 时主窗口跟着全量重绘，CPU 3% → 10%）。 wid 取自 'win.getID()'；'Window.redraw()' 是同一件事的便捷写法 ✓ |
| `consumeRedrawRequest` | `consumeRedrawRequest(): bool` | 取出并清除"待重绘"标志（自检/诊断用：可断言"这一帧跑完后是否还欠一帧" ✓） 场景：动画控件必须在"动画未结束时"每帧再请求一帧，否则事件循环会挂起 ✗（见 sdl_scrollview.leno ✓） |
| `requestExit` | `requestExit()` | 请求主循环退出（销毁所有窗口并返回；托盘回调/定时器等非 onEvent 上下文用 ✓） |
| `getClipboardText` | `getClipboardText(): string` | 读取系统剪贴板文本，无内容返回空串 |
| `setClipboardText` | `setClipboardText(string t): bool` | 把文本 t 写入系统剪贴板，成功返回 true |
| `getPerfCounter` | `getPerfCounter(): int` | 返回 SDL 高精度性能计数器的当前值（SDL_GetPerformanceCounter） |
| `getPerfFrequency` | `getPerfFrequency(): int` | 返回性能计数器每秒的滴答数（SDL_GetPerformanceFrequency） |
| `getTicksNS` | `getTicksNS(): int` | 返回自 SDL 初始化以来的纳秒数（SDL_GetTicksNS） |
| `hasClipboardText` | `hasClipboardText(): bool` | 系统剪贴板当前是否有文本 |
| `createVirtualWindow` | `createVirtualWindow(Dict opts): Window` | 创建一个虚拟子窗口（没有 OS 句柄，ID 由框架合成；移动端多视图用） |
| `isVirtual` | `isVirtual(int wid): bool` | 该窗口 ID 是否是虚拟子窗口（虚拟窗口没有 OS 窗口句柄，'getID()' 是框架发的合成 ID ✓） |
| `setDensityOverride` | `setDensityOverride(float v)` | 典型 2.75），桌面恒 1.0（桌面 SDL 已给逻辑尺寸，再除会缩小界面 ✗）。 只有测试/调试需要"在桌面上跑 Android 的坐标换算路径"时才设它 ✓ |
| `getDensityOverride` | `getDensityOverride(): float` | 返回当前设置的像素密度覆盖值（0 = 未覆盖，用系统自动判定） |
| `createWindow` | `createWindow(Dict opts): Window` | 创建一个真实 OS 窗口，opts 配置标题/位置/尺寸/标志等，返回 Window |
| `setRoot` | `setRoot(Window win, Widget root)` | 把控件树 root 设为窗口 win 的根控件 |
| `setRootAt` | `setRootAt(Window win, Widget root, float ox, float oy)` | 把控件树 root 设为窗口 win 的根控件，并指定偏移 (ox,oy) |
| `pushModal` | `pushModal(int w)` | 把窗口 w 压入模态栈（成为当前模态窗口） |
| `popModalIfTop` | `popModalIfTop(int w)` | 若窗口 w 正好在模态栈顶则弹出它（非栈顶不动） |
| `dumpLayout` | `dumpLayout(Widget c)` | 布局调试：打印任意控件子树的布局（尺寸 + flex 参数 + 剩余空间诊断 ✓）；窗口用 win.dumpLayout() ✓ |
| `setModalWid` | `setModalWid(int w)` | 设置当前模态窗口 ID 为 w |
| `getModalWid` | `getModalWid(): int` | 返回当前模态窗口 ID（没有 ⇒ -1） |
| `createRenderer` | `createRenderer(Ptr[u8] w): Renderer` | 为 SDL 窗口 w 创建渲染器，返回 Renderer |
| `getBatchFillSubmits` | `getBatchFillSubmits(): int` | 批处理统计（转发自 sdl_renderer 模块级全局函数） |
| `getBatchFillBatched` | `getBatchFillBatched(): int` | 返回填充批（fill）本次实际合并的图元数 |
| `getBatchOutSubmits` | `getBatchOutSubmits(): int` | 返回描边批（out）本次的提交次数（draw call 数） |
| `getBatchOutBatched` | `getBatchOutBatched(): int` | 返回描边批（out）本次实际合并的图元数 |
| `getBatchLineSubmits` | `getBatchLineSubmits(): int` | 返回线条批（line）本次的提交次数 |
| `getBatchLineBatched` | `getBatchLineBatched(): int` | 返回线条批（line）本次实际合并的图元数 |
| `getBatchTexSubmits` | `getBatchTexSubmits(): int` | ★ 2026-12-11：文字/图片批（tex）的提交次数也要能读 —— 滚动卡顿定位时 "每帧多少个 draw call"是关键指标（Aria 发现页实测 ~140 次/帧 ✗） |
| `getBatchTexBatched` | `getBatchTexBatched(): int` | 返回文字/图片批（tex）本次实际合并的图元数 |
| `_dbgLinePtr` | `_dbgLinePtr(Renderer r): Ptr[f32]` | 调试：暴露行批处理缓冲（供坐标级回归测试读回 float 比对，验证后可删除） |
| `_dbgLineCount` | `_dbgLineCount(Renderer r): int` | 调试：行批处理缓冲中的 float 数量（配合 _dbgLinePtr） |
| `_dbgTexIdxPtr` | `_dbgTexIdxPtr(): Ptr[u8]` | 调试：文字批处理的索引缓冲（回归"每矩形 4k,4k+1,4k+2,4k,4k+2,4k+3"这个模式） |
| `_dbgTexIdxCount` | `_dbgTexIdxCount(): int` | 调试：文字批处理索引缓冲的元素个数（配合 _dbgTexIdxPtr） |
| `createEvent` | `createEvent(): Event` | 创建一个空 Event 对象（供自测注入事件用） |
| `createFont` | `createFont(string p, float s): Font` | 从字体文件 p 以字号 s 创建 Font |
| `createFontAuto` | `createFontAuto(float s): Font` | 用系统默认中文字体以字号 s 创建 Font |
| `acquireFont` | `acquireFont(string p, float s): Font` | 引用计数版字体获取/释放：acquire 时 +1，release 时 -1，归零才真正关闭并从池摘除， 避免共享字体被任一持有方直接 close 误关。控件内部统一使用此组 API。 |
| `acquireFontAuto` | `acquireFontAuto(float s): Font` | 引用计数版：用系统默认中文字体以字号 s 获取 Font（引用 +1） |
| `releaseFont` | `releaseFont(Font f)` | 归还字体 f（引用 -1，归零才真正关闭并移出字体池） |
| `setUIFontScale` | `setUIFontScale(float s)` | ★ 2026-12-02：全局 UI 字号缩放（0.8–1.2；控件按各自 font_size 请求，这里统一乘系数） |
| `setUiFont` | `setUiFont(string p)` | 按 face index 加载 ttc 里的第 n 个字面（0 = 第一个） 全局 UI 字体覆盖：应用可换成雅黑 Light / 等线 / 自带 ttf ✓ |
| `uiFontPath` | `uiFontPath(): string` | 返回当前全局 UI 字体的文件路径 |
| `defaultCjkFont` | `defaultCjkFont(): string` | 返回系统默认中文字体的文件路径（找不到 ⇒ ""） |
| `defaultCjkFontLight` | `defaultCjkFontLight(): string` | 返回系统默认中文细体（Light）的文件路径 |
| `createTextTexture` | `createTextTexture(Ptr[u8] ren, Font f, string t, int r, int g, int b): TextTexture` | 用字体 f 把文本 t 渲染成纹理（颜色 r,g,b），返回 TextTexture |
| `createTextTextureWrapped` | `createTextTextureWrapped(Ptr[u8] ren, Font f, string t, int r, int g, int b, int wrapW): TextTexture` | 同 createTextTexture，但按 wrapW 宽度自动换行 |
| `createGlyphTexture` | `createGlyphTexture(Ptr[u8] ren, Font f, int glyph, int r, int g, int b): TextTexture` | 用字体 f 把单个字形 glyph 渲染成纹理（颜色 r,g,b） |
| `createTextTextureSolid` | `createTextTextureSolid(Ptr[u8] ren, Font f, string t, int r, int g, int b): TextTexture` | 用 solid（无抗锯齿背景）模式渲染文本纹理 |
| `createTextTextureShaded` | `createTextTextureShaded(Ptr[u8] ren, Font f, string t, int fr, int fg, int fb, int br, int bg, int bb): TextTexture` | 用 shaded（带背景）模式渲染文本纹理：前景 fr/fg/fb，背景 br/bg/bb |
| `ttfInit` | `ttfInit(): bool` | 初始化 SDL_ttf 库，成功返回 true |
| `ttfQuit` | `ttfQuit()` | 关闭 SDL_ttf 库并释放资源 |
| `ttfLib` | `ttfLib(): sdl3_ttf` | 返回已加载的 SDL_ttf 原生库句柄（供直接 FFI 调用） |
| `loadAnim` | `loadAnim(Ptr[u8] renderer, string path, bool loop = true): Anim` | 返回 Anim：'a.tick(dt)' / 'a.drawTo(ren, x, y, w, h)' / 'a.destroySelf()' 静态图也能加载（1 帧）；无显示器/解码失败 ⇒ 'a.ok == false'（不抛） |
| `newAnim` | `newAnim(): Anim` | 空动画（手工组装帧用：'var a = SDL3.newAnim()' 后自己填 frames/delays） |
| `loadFramesAnim` | `loadFramesAnim(Ptr[u8] renderer, Array[string] paths, int delayMs): Anim` | PNG 序列动画（webm/gif 放不了时的通用替代：抽帧后用这个播） |
| `loadImage` | `loadImage(string path): Ptr[u8]` | 从文件加载图片为 SDL_Surface，失败返回 null |
| `loadImageTexture` | `loadImageTexture(Ptr[u8] ren, string path): Ptr[u8]` | 从文件加载图片并直接上传为渲染器 ren 的纹理，失败返回 null |
| `textureFromPixels` | `textureFromPixels(Ptr[u8] ren, int w, int h, Array[int] px): Ptr[u8]` | 像素直传（LenoImage 的 BGRA px → 纹理）；loadImageTexture 现在也走这条 |
| `setTextureScaleMode` | `setTextureScaleMode(Ptr[u8] tex, int mode)` | 放大后就是一圈白/脏边"描边"（《超级玛丽》的白边 ✓）。用法与理由见 sdl_image.leno ✓ 形参是 'int'（同框架既有 FFI 风格 ✓）；传 'ScaleMode.NEAREST' 照旧 ✓（枚举↔C 整型的静态检查问题已修 ✓） |
| `saveImagePNG` | `saveImagePNG(Ptr[u8] surface, string path): bool` | 把 surface 保存为 PNG 文件，成功返回 true |
| `saveImageJPG` | `saveImageJPG(Ptr[u8] surface, string path, int q = 90): bool` | 把 surface 保存为 JPG 文件，q 为质量（默认 90），成功返回 true |
| `saveImageBMP` | `saveImageBMP(Ptr[u8] surface, string path): bool` | 把 surface 保存为 BMP 文件，成功返回 true |
| `saveImageWEBP` | `saveImageWEBP(Ptr[u8] surface, string path, float q = 80.0): bool` | 把 surface 保存为 WEBP 文件，q 为质量（默认 80），成功返回 true |
| `imageVersion` | `imageVersion(): int` | 返回 SDL_image 库的版本号 |
| `createSurfaceFromRaw` | `createSurfaceFromRaw(int w, int h, int fmt, Ptr[u8] pixels, int pitch): Ptr[u8]` | 用原始像素缓冲 pixels（格式 fmt、每行字节 pitch）创建 w×h 的 surface |
| `destroySurface` | `destroySurface(Ptr[u8] surface)` | 销毁 surface 并释放其像素缓冲 |
| `createTextureFromSurface` | `createTextureFromSurface(Ptr[u8] renderer, Ptr[u8] surface): Ptr[u8]` | 由 surface 创建纹理（配合逐像素直写渲染：自己写 pixels 缓冲 -> CreateSurfaceFrom -> 这里上传） |
| `destroyTexture` | `destroyTexture(Ptr[u8] texture)` | 销毁纹理（配合逐像素直写渲染：createTextureFromSurface 用完即销毁） |
| `captureScreen` | `captureScreen(): Dict` | var shot = if Sys.isWindows() then Win32.captureScreen() else SDL3.captureScreen() 返回 '{w,h,fmt,pitch,pixels}'（与 Win32.captureScreen **同形** ✓，pixels 需调用方 ffi.free ✓） |
| `pngFileToPixels` | `pngFileToPixels(string path): Dict` | PNG 文件 → 像素（导出以便单测；也方便"先存盘再解码"的用法 ✓） |
| `showOpenFileDialog` | `showOpenFileDialog(Window win, any onResult, Dict opts)` | 在外部解析不到）。实测：LenoSDL3 自己的示例能跑、外部应用 'import "SDL3"' 后无入口。 回调签名与 sdl_filedialog 一致：func(Array[string] paths, int filter)，取消时 paths 为空。 |
| `showSaveFileDialog` | `showSaveFileDialog(Window win, any onResult, Dict opts)` | 打开"另存为"对话框；回调 onResult 收到选中路径（取消时为空） |
| `showOpenFolderDialog` | `showOpenFolderDialog(Window win, any onResult, Dict opts)` | 打开"选择文件夹"对话框；回调 onResult 收到选中目录（取消时为空） |
| `isDialogActive` | `isDialogActive(): bool` | 当前是否有文件对话框处于打开状态 |
| `getTheme` | `getTheme(): Theme` | 返回当前全局配色主题 Theme |
| `setTheme` | `setTheme(Theme t)` | 设置全局配色主题为 t |
| `darkTheme` | `darkTheme(): Theme` | 返回内置的深色主题 |
| `lightTheme` | `lightTheme(): Theme` | 返回内置的浅色主题 |
| `midnightTheme` | `midnightTheme(): Theme` | 返回内置的午夜（更暗）主题 |
| `brighten` | `brighten(Color c, int delta): Color` | 颜色工具：把颜色 c 的各 RGB 通道提亮 delta（0~255） |
| `darken` | `darken(Color c, int delta): Color` | 颜色工具：把颜色 c 的各 RGB 通道压暗 delta |
| `withAlpha` | `withAlpha(Color c, int a): Color` | 颜色工具：返回把颜色 c 的 alpha 通道设为 a 的新颜色 |
| `mixhl` | `mixhl(Color base, Color hl, float t): Color` | 高亮渐变（底色 → 高亮色，t=0..1）：底色透明时走 alpha 淡入，不会先混成黑色（2026-11-27） |
| `packColor` | `packColor(int r, int g, int b, int a = 255): Color` | 由 r/g/b/a（默认 255）四个通道打包出 Color |
| `colorR` | `colorR(Color c): int` | 取出颜色 c 的红色通道值 |
| `colorG` | `colorG(Color c): int` | 取出颜色 c 的绿色通道值 |
| `colorB` | `colorB(Color c): int` | 取出颜色 c 的蓝色通道值 |
| `colorA` | `colorA(Color c): int` | 取出颜色 c 的 alpha 通道值 |
| `loadFrames` | `loadFrames(Ptr[u8] renderer, Array[string] paths, int delayMs): Anim` | 再用它播 —— 帧时长由调用方统一给（视频是等间隔抽帧，所以固定值就对 ✓） ⚠ 与 load 一样：renderer 必须是"实际绘制它的那个"（见下方注释） |
| `load` | `load(Ptr[u8] renderer, string path, bool loop): Anim` | } （手动轮询模式没有这个问题：自己建 window + renderer，全程就一个渲染器 ✓） |
| `nativeHandle` | `nativeHandle(Ptr[u8] window): Ptr[u8]` | SDL 窗口 → 原生句柄（Windows: HWND；其他平台: null） 取不到（dummy 视频驱动 / 非 Windows）⇒ null，调用方按"不支持"处理 ✓ |
| `setClickThrough` | `setClickThrough(Ptr[u8] window, bool on): bool` | 2026-11-16 就是它"读回 true 但鼠标根本没穿过去"骗了一轮 ✓ 真判据：外部 'WindowFromPoint(窗口中心)' 是否仍命中本窗口（见本文件头的实测记录） |
| `isClickThrough` | `isClickThrough(Ptr[u8] window): bool` | 当前是否处于穿透状态（自检 / 托盘菜单打勾用） |
| `lastWindowId` | `lastWindowId(): int` | 返回最近创建/注册的窗口 ID |
| `libDir` | `libDir(): string` | 库所在的平台子目录：win / linux / android/<abi> |
| `libPath` | `libPath(string base): string` | 平台相对路径。传**不含前缀与扩展名**的基名（"SDL3" / "SDL3_image" / "SDL3_ttf"）。 libwebp 系列命名不规则（libwebp-7.dll vs libwebp.so.7），用 libDir() 自己拼。 |
| `libBare` | `libBare(string base): string` | 裸文件名：打包后库被复制到 **exe 同目录**（package_install.c 的 collector_add 只取 basename，子目录前缀会被剥掉）⇒ 那种场景下没有平台子目录可拼，只能按纯名字找。 |
| `lib` | `lib(): sdl3` | 返回已加载的 SDL3 原生库句柄（供直接 FFI 调用） |
| `textInputActive` | `textInputActive(Ptr[u8] window): bool` | 查询窗口 window 当前是否处于文本输入（IME）激活状态 |
| `setWindowParent` | `setWindowParent(Ptr[u8] child, Ptr[u8] parent): bool` | （**不是** HWND）—— 传错类型时 SDL 只返回 false、不报错（本轮踩过 ✓）。 返回 false = 后端未实现/参数无效 ⇒ 调用方保持原有行为，别当异常。 |
| `isWindowHidden` | `isWindowHidden(Ptr[u8] window): bool` | 窗口是否处于隐藏状态（收进托盘那种）。给"拥有者关系只在拥有者可见时建立"用 ✓ |
| `wheelSeq` | `wheelSeq(): int` | 返回全局滚轮事件序号（每处理一次滚轮 +1） |
| `noteWheelScroll` | `noteWheelScroll()` | 记录本帧发生了滚轮滚动（供"是否用过滚轮"判定） |
| `clearWheelUsed` | `clearWheelUsed()` | 清除"本帧用过滚轮"标记 |
| `wheelUsed` | `wheelUsed(): bool` | 本帧是否用过滚轮滚动 |
| `getGlobalMouse` | `getGlobalMouse(): [int, int]` | 注意：SDL_GetGlobalMouseState 写入 float*，必须用 SDL_FPoint (f32 字段)， 不能用 SDL_Point (i32 字段) |
| `getWindowPos` | `getWindowPos(Ptr[u8] window): [int, int]` | 一次 FFI 调用获取窗口位置 x, y |
| `getWindowSize` | `getWindowSize(Ptr[u8] window): [int, int]` | 一次 FFI 调用获取窗口尺寸 w, h |
| `getWindowDisplayScale` | `getWindowDisplayScale(Ptr[u8] window): float` | 返回的是**物理像素** ⇒ 不除这个数，1080×2400 的手机上 13px 的字只有 ~4dp（看不清）。 Android 上恒 > 0（3.0 左右）；桌面上开了系统缩放也会 > 0，取不到时返回 1.0 ✓ |
| `getPlatformDensity` | `getPlatformDensity(): float` | ③ 兜底 1.0（dummy 驱动 / 无显示器） ⚠ **不要**用 'SDL_GetWindowDisplayScale'：Android 后端没实现，实测恒返回 1.0 ✗ |
| `displayUsable` | `displayUsable(int id): [int, int, int, int]` | 返回 x, y, w, h（**虚拟桌面**坐标：副屏在主屏左边/上边时是负值 ⇒ 别假设 ≥ 0 ✓） 取不到（dummy 视频驱动 / 显示器刚拔掉）⇒ w/h 返回 0，调用方自己兜底 ✓ |
| `displayUsableAt` | `displayUsableAt(int x, int y): [int, int, int, int]` | 该 bug 已在语言侧修掉（Leno: src/type.c + codegen_stmt.c），但**旧版 leno.exe** （LenoVersion 里那几份）仍然会报 ⇒ 框架这里保持显式解构，谁拿旧 VM 都能编过 ✓ |
| `getWindowFlags` | `getWindowFlags(Ptr[u8] window): int` | 查询窗口状态标志（SDL_GetWindowFlags） SDL_WINDOW_MAXIMIZED = 0x80, SDL_WINDOW_MINIMIZED = 0x40, SDL_WINDOW_FULLSCREEN = 0x01 |
| `isWindowMaximized` | `isWindowMaximized(Ptr[u8] window): bool` | 查询窗口 window 是否处于最大化状态 |
| `resetFrameCursor` | `resetFrameCursor()` | 每帧事件处理开始前调用，清空本帧请求 |
| `markFrameMotion` | `markFrameMotion()` | 本帧确实发生了鼠标移动 —— **窗口**在派发 motion 事件时调用 ✓ （控件**不必**再自己调；保留此函数供"滚轮也改变了命中项"这类控件显式声明 ✓） |
| `globalMarkForced` | `globalMarkForced(): bool` | 本帧是否有过强制光标（forceFrameCursor）请求 |
| `requestCursor` | `requestCursor(int kind)` | ★ 2026-10-13：请求**自己**置 seen ⇒ "只在拖拽里请求"的控件（如 Table 列宽分割线） 不依赖 motion 也能被应用 ✓ |
| `forceFrameCursor` | `forceFrameCursor(int kind)` | 拖拽等场景强制光标：优先级高于所有 requestCursor 调用 解决：拖拽中 MOVE(9) 被 TreeView 的 POINTER(11) 覆盖的问题 |
| `applyFrameCursor` | `applyFrameCursor()` | ⚠ 'not _frameCursorSeen' 的早退**很重要**：按下 / 松开这种"没有请求的非 motion 帧" 必须**原样沿用**上一帧的光标（以前因为 markFrameRedraw 置位而错误地重算成箭头 ✗ → 光标帧语义 ✓） |
| `hasGlobalRedraw` | `hasGlobalRedraw(): bool` | 只看不消费：本帧有没有"全脏"请求（run 循环用 —— **必须等真出帧了才 consume**， 否则这次请求会被帧率节流吞掉：'consume' 把标志清了、帧却没画 ⇒ 那次重绘永久丢失 ✗） |
| `hasWindowRedraw` | `hasWindowRedraw(): bool` | run 循环入口用：有没有"某个窗口欠一帧" |
| `hasWindowRedrawFor` | `hasWindowRedrawFor(int wid): bool` | ★ 2026-11-18：run 循环要"先看有没有请求、再决定画不画"（不能先 take，否则被窗口级 动画节流挡下时那个请求就丢了）⇒ 补两个小接口：只看、画完再消费 ✓ |
| `dropWindowRedraw` | `dropWindowRedraw(int wid)` | 丢弃窗口 wid 的重绘请求标记（窗口销毁时清理用） |
| `setFrameGap` | `setFrameGap(int ms)` | 设置帧间最小间隔 ms（帧率节流：没到时间就让事件循环等） |
| `frameGap` | `frameGap(): int` | 返回当前帧间最小间隔（毫秒） |
| `takeWindowRedraw` | `takeWindowRedraw(int wid): bool` | run 循环逐窗口用：这个窗口这一帧要不要画（画完就把它的标记消掉） |
| `clearWindowRedraws` | `clearWindowRedraws()` | 帧末：本帧已经按"全脏"画过 ⇒ 窗口级标记也一并作废（它们已经被覆盖） |
| `advanceFrame` | `advanceFrame()` | 帧号递增：全局帧号 +1 并推进帧级状态（每帧结束由主循环调用） |
| `dropPopupCaptures` | `dropPopupCaptures(int wid)` | 窗口销毁时把它那一块清掉（否则残留在表里 ✗ —— 虽然不会再被命中，但会一直占着 ✓） |
| `hasPopupCapture` | `hasPopupCapture(): bool` | ★ 2026-12-06：当前派发窗口是否有**已展开的弹层**（= 上一帧 render 登记过捕获区）。 子控件路由（sdl_route）用它决定：弹层开着 ⇒ 保持广播，让弹层主人能收到"点外面"关掉菜单/下拉。 |
| `beginInlineEdit` | `beginInlineEdit()` | 开始一次就地编辑（标记当前有内联编辑器在激活态） |
| `endInlineEdit` | `endInlineEdit()` | 结束就地编辑（清除内联编辑激活标记） |
| `hasInlineEdit` | `hasInlineEdit(): bool` | 当前是否有就地编辑器正在激活 |
| `enableWindowShadow` | `enableWindowShadow(Ptr[u8] sdlWindow)` | DwmExtendFrameIntoClientArea 要的是 HWND，必须经 SDL_GetWindowProperties 取 "SDL.window.win32.hwnd"（直接传 SDL_Window* 会 E_INVALIDARG = 0x80070057，实测）。 |
| `restoreFocus` | `restoreFocus(int parentWid)` | 模态对话框关闭后恢复焦点到下层窗口（由事件循环在窗口销毁时调用） parentWid 为要恢复焦点的窗口 ID，-1 表示无指定窗口 |
| `set_marks` | `set_marks(Edit e, Array[int] ls)` | 应用通过 SDL3.edit_set_marks() / SDL3.edit_on_gutter() 调用，效果等价。 ★ 2026-12-13 起方法数上限已抬到 65535（u16）；这些自由函数**保留**，避免改已发布的 API。 |
| `set_marks_color` | `set_marks_color(Edit e, Color c)` | 设置 Edit 行号栏书签标记的颜色（sdl_edit 内部版，模块级入口是 edit_set_marks_color） |
| `parse_hex_at` | `parse_hex_at(string ln, int from, int cnt): Color` | ln[from] 起 6 位（RRGGBB）或 8 位（RRGGBBAA） |
| `ink_box` | `ink_box(Font f, float lineHeight): Array[float]` | 返回 [距行顶偏移, 高度]：按字体的 '#'/'F' 墨迹算，上下各留 1px |
| `scan_line` | `scan_line(Renderer r, Font f, string ln, int c0, int c1, float baseX, float ly, float lineHeight, int lineNo): Array[ColorHit]` | baseX = x + padX + gw - scrollX（文字区起点，含横向滚动） ly    = 本显示行的顶部 y |
| `hit_at` | `hit_at(Array[ColorHit] hits, float mx, float my): bool` | 鼠标是否落在某个色块上（悬停手型 / 点击命中共用） |
| `hsv` | `hsv(float h, float s, float v): Color` | HSV(0..360, 0..1, 0..1) → Color（拾色器用；纯函数，原来在 sdl_edit 里） |
| `layout` | `layout(float caretX, float caretY, float caretH, int n, float leftX, float topY, float rightX, float bottomY): PopupGeom` | 按光标矩形 + 编辑框可见区算弹层位置：优先光标下方，放不下翻到上方，再夹进编辑框 |
| `visible_count` | `visible_count(int n): int` | 计算补全弹层最多能显示几项（按 n 项总数与弹层高度） |
| `first_of` | `first_of(int sel, int n): int` | 选中项滚出可视区时，把首行下标挪一挪（返回新的 first） |
| `render` | `render(Renderer r, Font f, Array[CompletionItem] items, int sel, PopupGeom g, Color txtColor)` | 画弹层（sel = 当前高亮下标；first 由 layout/first_of 决定） |
| `build` | `build(Array[string] lines, Array[bool] oldCollapsed): FoldModel` | · 某行之后若接着"更深缩进"的连续行 ⇒ 这行可折叠 · 空行算块内（块中间的空行不会提前截断区间） |
| `chevron` | `chevron(Renderer r, float cx, float cy, bool down, Color c)` | 折角：down=true 画「∨」（可展开），false 画「›」（已折叠） |
| `draw` | `draw(Renderer r, Font f, Array[int] drLi, int drCount, int firstLine, int lastLineV, float x, float y, float pad, float gw, float scrollY, float lineHeight, bool foldArrows, Array[int] foldEnd, Array[bool] foldCollapsed, Color gutterText, Color txtColor, Array[int] marks, Color markColor)` | drLi / drCount  = 显示行 → 逻辑行映射；foldEnd/foldCollapsed = 折叠模型 x/y/pad/gw/scrollY/lineHeight = 编辑器几何 |
| `hex2u` | `hex2u(int v): string` | 0..255 → 两位大写十六进制 |
| `rect_sv` | `rect_sv(float px, float py): Array[float]` | SV 方块 / 色相条矩形（相对面板左上角固定偏移） |
| `rect_hue` | `rect_hue(float px, float py): Array[float]` | 取色面板色相条的矩形 [x, y, w, h]（相对面板左上角 px,py） |
| `open_xy` | `open_xy(float hitX, float hitY, float edX, float edY, float edW, float edH): Array[float]` | 面板该放哪：优先色块上方，放不下就下方；整体夹进编辑框内。返回 [x, y] |
| `hsv_from_rgb` | `hsv_from_rgb(Color c): Array[float]` | RGB → [h, s, v]（打开面板时把当前颜色换算成 HSV） |
| `sv_from_point` | `sv_from_point(float mx, float my, float px, float py): Array[float]` | 鼠标点 → SV 的 [sat, val] |
| `hue_from_point` | `hue_from_point(float my, float px, float py): float` | 色相条上按 y → 0..360 |
| `hit_region` | `hit_region(float mx, float my, float px, float py): int` | 命中：1 = SV 方块，2 = 色相条，0 = 都没点到 |
| `hex_text` | `hex_text(float hue, float sat, float val, Color base, int spanLen): string` | 写回文本用的 "#RRGGBB[AA]"（alpha 取原字面量：9 位色值才有 alpha） |
| `last_hit_before` | `last_hit_before(string ln, string needle, int limit): int` | 一行里 needle 的最后一次出现（起点 < limit）；-1 = 没有 |
| `next_hit` | `next_hit(Array[string] lines, string needle, int sl, int sc): Array[int]` | 从 (sl, sc) 之后找下一个命中（含回绕） |
| `prev_hit` | `prev_hit(Array[string] lines, string needle, int sl, int sc): Array[int]` | 从 (sl, sc) 之前找上一个命中（含回绕） |
| `leading_ws` | `leading_ws(string ln): int` | 行首空白（空格 / Tab）长度 |
| `last_sig_char` | `last_sig_char(string ln, int upto): string` | 行首最后一个非空白字符（没有 ⇒ ""）；upto 是搜索上界（不含） |
| `setGeometryOffset` | `setGeometryOffset(float dx, float dy, float s)` | 设置弹层/浮层的几何偏移 (dx,dy) 与缩放系数 s |
| `setPointerIsTouch` | `setPointerIsTouch(bool v)` | 设置当前指针是否为触摸输入（供光标/命中判定区分手指） |
| `clearDismissHandled` | `clearDismissHandled()` | 清除"本次关闭已被处理"标记 |
| `dismissHandled` | `dismissHandled(): bool` | 本次关闭/消隐是否已由某个控件处理 |
| `markDismissHandled` | `markDismissHandled()` | 标记本次关闭已被处理（避免重复响应） |
| `clearWheelHandled` | `clearWheelHandled()` | 状态放在 core 里（noteWheelScroll 也要置同一位 ⇒ 只能有一份） 这里只做薄封装，主循环每事件 clear |
| `wheelHandled` | `wheelHandled(): bool` | 本次滚轮事件是否已被控件消费 |
| `markWheelHandled` | `markWheelHandled()` | 标记本次滚轮事件已被消费（消费后不再向下传播） |
| `markSelfClose` | `markSelfClose(int wid)` | 标记窗口 wid 是"自己关闭"的（区别于用户点关闭按钮） |
| `takeSelfClose` | `takeSelfClose(int wid): bool` | 取走标记：命中 ⇒ 删除并返回 true（一次性语义，给 isUserClose 用 ✓） |
| `clearSelfClose` | `clearSelfClose(int wid)` | 清除窗口 wid 的"自关闭"标记 |
| `isSelfClose` | `isSelfClose(int wid): bool` | 查询窗口 wid 是否被标记为"自己关闭" |
| `mod_state` | `mod_state(): int` | 但那里没有 Event 可问 —— 以前只能应用自己开 FFI 调 SDL_GetModState。 位口径与 Event.keyMod() 一致：LSHIFT=1 / RSHIFT=2 / LCTRL=64 / RCTRL=128 / LALT=256 / RALT=512。 |
| `isActive` | `isActive(): bool` | 当前是否还有对话框在等待结果（可选轮询用） |
| `linux_font_find` | `linux_font_find(): string` | Linux 找一个可用的中文字体；找不到返回 "" |
| `set_ui_font_scale` | `set_ui_font_scale(float s)` | 设置全局 UI 字号缩放系数（setUIFontScale 的旧名/薄封装） |
| `invalidateRendererTextures` | `invalidateRendererTextures(Ptr[u8] renderer)` | 全局：某渲染器销毁时，使所有 Font 缓存中由它创建的纹理失效（避免命中失效纹理导致字体不显示）。 由 Renderer.destroy() 在 SDL_DestroyRenderer 之前调用。 |
| `loadTexture` | `loadTexture(Ptr[u8] renderer, string path): Ptr[u8]` | 从文件直接加载为 GPU 纹理（LenoImage 解码 → 像素直传） |
| `loadTextureAuto` | `loadTextureAuto(Ptr[u8] renderer, string path): Ptr[u8]` | 用 LenoImage 解码（PNG/JPG/GIF/BMP/TGA/WebP）→ 纹理 |
| `savePNG` | `savePNG(Ptr[u8] surface, string path): bool` | 把 surface 保存为 PNG（saveImagePNG 的别名），成功返回 true |
| `saveJPG` | `saveJPG(Ptr[u8] surface, string path, int quality): bool` | 把 surface 保存为 JPG，quality 指定质量，成功返回 true |
| `saveBMP` | `saveBMP(Ptr[u8] surface, string path): bool` | 把 surface 保存为 BMP，成功返回 true |
| `saveWEBP` | `saveWEBP(Ptr[u8] surface, string path, int quality): bool` | 把 surface 保存为 WEBP，quality 指定质量，成功返回 true |
| `version` | `version(): int` | 返回 SDL_image 库版本（imageVersion 的别名） |
| `add_layer` | `add_layer(PopupLayer l)` | 把一个弹层 l 加入弹层栈 |
| `remove_layer` | `remove_layer(PopupLayer l)` | 把弹层 l 从弹层栈移除 |
| `draw_layers` | `draw_layers(Renderer r, Ptr[u8] hwnd, int ww, int wh)` | 第二遍绘制：只画本窗口、且 open 的层；按 prio 升序（稳定） |
| `close_layers` | `close_layers(Ptr[u8] hwnd)` | 收起本窗口所有弹层（打开模态浮层时用；hwnd==null ⇒ 全部窗口） |
| `setExtraPassWindow` | `setExtraPassWindow(func(Widget, Ptr[u8], int, int):void cb)` | 注册"透传窗口句柄给子控件"的扩展回调（容器/自绘控件用） |
| `setExtraPassResize` | `setExtraPassResize(func(Widget, Ptr[u8], int, int):void cb)` | 注册"透传窗口尺寸变化给子控件"的扩展回调 |
| `setExtraApplyThemeChild` | `setExtraApplyThemeChild(func(Widget, Theme):void cb)` | 注册"把主题下钻应用到某类子控件"的扩展回调 |
| `applyThemeChild` | `applyThemeChild(Widget c, Theme t)` | 容器侧入口：把一个**内容控件**交给注册方下钻（未注册时安全 no-op ✓） |
| `passWindowHandle` | `passWindowHandle(Widget c, Ptr[u8] hwnd)` | 容器内的 Edit 收不到窗口句柄，IME 候选框位置始终在 (0,0)。 容器侧入口（只知道句柄 ✓）：尺寸按"未知"传 ⇒ 下游只拿到句柄 ✓（与老行为一致 ✓） |
| `passWindowHandleSized` | `passWindowHandleSized(Widget c, Ptr[u8] hwnd, int ww, int hh)` | 窗口里原来**自己写了两份类型表**（还漂移了：一份有 ListBox/GridLayout、另一份有 Card 却漏 ListBox ✗， 靠"每帧安全网"掩盖着 ✓）⇒ 两处都改成调这里，**类型判断只在本文件一处** ✓ |
| `passWindowResize` | `passWindowResize(Widget c, Ptr[u8] hwnd, int ww, int hh)` | 导出：供 sdl_window 的三个循环（主循环 / 模态窗 / 悬停弹层窗）统一调用 ✓ |
| `parseMenuItems` | `parseMenuItems(Array[Dict] src): Array[MenuItem]` | 把用户传入的 Array[Dict] 解析为 Array[MenuItem]（递归支持子菜单） |
| `registerContextMenu` | `registerContextMenu(MenuBar m)` | ★ 2026-12-08：右键菜单不再单独维护注册表 —— 直接进统一弹层栈（prio 240，盖住菜单下拉） |
| `createMenuBar` | `createMenuBar(Dict opts): MenuBar` | 工厂 |
| `take_log` | `take_log(): Array[string]` | 取出并清空已收集的警告（自测用 ✓；正常运行不需要它 ✓） |
| `_strict` | `_strict(): bool` | 返回是否处于严格键检查模式（STRICT：未知 opts 键加醒目前缀并报错） |
| `near` | `near(string k, Array[string] known): string` | 找"最像"的已知键（编辑距离 ≤ 2）⇒ 给"你是不是想要 xxx？"的提示 ✓ 实测价值最大的就是这条：'icon' ⇒ 'image' ✓（我为此读了一整天源码才定位到 ✗） |
| `format_line` | `format_line(string msg): string` | 自测也断言不到 ✗（'take_log()' 存的是**原文**、前缀只打在 stdout ✓） ⇒ 抽出来 ⇒ 自测可以**直接断言这个函数**（两种模式都对得上 ✓ 见 test_ui_opts_guard ⑦ ✓） |
| `warn_once` | `warn_once(string who, string key, string msg)` | 只报一次（同一 (who,key) ✓）；STRICT 时加醒目前缀 ✓ |
| `check` | `check(string who, Dict opts, Array[string] known)` | 对账：opts 里出现不在 known 里的键 ⇒ 警告 ✓（默认每个只报一次 ✓） |
| `barTrackColor` | `barTrackColor(Theme th): Color` | 默认配色（映射只写在这一处 ⇒ 两边不可能各调各的 ✓） |
| `barFillColor` | `barFillColor(Theme th): Color` | 返回主题 th 下进度条填充（已走部分）的颜色 |
| `barTextColor` | `barTextColor(Theme th): Color` | 返回主题 th 下进度条文本的颜色 |
| `drawBar` | `drawBar(Renderer r, float x, float y, float w, float h, float ratio, Color track, Color fill)` | 在渲染器 r 上画进度条：位置尺寸 x/y/w/h、进度 ratio（0~1）、轨道色 track、填充色 fill |
| `parseProgress` | `parseProgress(string s): float` | 每帧走一次异常"，在渲染循环里太重 ✗ ⇒ 还是先按码点自校验、再自己算数值更省也更明确 ✓ 'to_codepoints' 一趟取完 ⇒ O(n) 且不造临时串 ✓） |
| `fan_cap` | `fan_cap(Widget? head, Array[Widget] kids, Event ev, KidCapture cap)` | 主路由：head（可选，Panel 的布局子控件）+ kids（容器的子控件数组） |
| `fan_cap2` | `fan_cap2(Widget? a, Widget? b, Event ev, KidCapture cap)` | 两个子控件的便捷版（Splitter 这种固定两栏） |
| `spec_of` | `spec_of(string typ): ControlSpec?` | 查询控件类型 typ 的控制规格 ControlSpec（含键表/默认值等），未知类型返回 null |
| `keys_of` | `keys_of(string typ): Array[string]` | 返回控件类型 typ 支持的全部属性键名（全局键表的按类型入口） |
| `has_key` | `has_key(string typ, string key): bool` | 查询控件类型 typ 是否支持属性键 key（按类型查询，.ui 加载/属性页都用） |
| `key_scope` | `key_scope(string typ, string key): string` | 查询类型 typ 的属性键 key 的作用域（与 schema_scope 同源） |
| `key_def` | `key_def(string typ, string key): string` | 查询类型 typ 的属性键 key 的默认值（文本形式） |
| `typed_kind` | `typed_kind(string typ, string key): string` | 按类型 typ 查属性键 key 的类型标注（与 schema_typed_kind 同源） |
| `key_kind` | `key_kind(string k): string` | 查询属性键 k 的类型标注（全局表） |
| `key_label` | `key_label(string k): string` | 查询属性键 k 的中文显示名（设计器属性面板用） |
| `key_choices` | `key_choices(string k): Array[string]` | 查询枚举型属性键 k 的候选值数组（全局表，只记第一份） |
| `key_choices_for` | `key_choices_for(string typ, string k): Array[string]` | 旧的全局 key_choices 只记第一份 ⇒ RingProgress 的 "value" 映射不到，静默变 0 ✗。 .ui 解析必须按控件类型查，设计师枚举下拉也用这个口径 ✓ |
| `key_choice_labels` | `key_choice_labels(string k): Array[string]` | 查询枚举型属性键 k 候选值的中文显示名数组 |
| `setCap` | `setCap(int n)` | 缓存上限（0 = 不限制） |
| `count` | `count(): int` | 当前缓存条数（自测/诊断用） |
| `refOf` | `refOf(Ptr[u8] t): int` | 某张纹理当前的引用计数（自测用；-1 = 不在缓存里） |
| `acquire` | `acquire(Ptr[u8] r, string p): Ptr[u8]` | 借一张纹理：命中就 ref+1 直接给；没命中就解码后放进缓存（ref=1）✓ 返回 null = 路径空 / 解码失败（调用方按"没图"处理，不要当异常 ✓） |
| `release` | `release(Ptr[u8] t)` | 还一张纹理（控件销毁 / 换图时调）：只减引用，**不销毁** ⇒ 下次还能立刻复用 ✓ |
| `invalidateRenderer` | `invalidateRenderer(Ptr[u8] r)` | 渲染器销毁**之前**调用：把这个渲染器名下的纹理全部真销毁并清出缓存 ✓ |
| `mixbg` | `mixbg(Color c, Color bg, int ratio): Color` | **实心深块**，一眼看去像"已勾选"（2026-10-07 实测：音源行的禁用复选框 比勾中的还抢眼 ✗）。向背景混合在明暗两种主题下都是"往后退"的正确语义 ✓ |
| `registerTimer` | `registerTimer(Timer t)` | 注册定时器 t 到全局表（注册后才由主循环按间隔触发） |
| `unregisterTimer` | `unregisterTimer(Timer t)` | 从全局表注销定时器 t（不再触发） |
| `unregisterByWindow` | `unregisterByWindow(int wid): int` | 空闲 CPU 从 3% 涨到 10%（用户反馈）。 现在 Timer 记 ownerWid，窗口销毁时调这里一次清干净 ✓ |
| `timerCount` | `timerCount(): int` | 用来回答「空闲 CPU 是被定时器驱动的重绘吃掉的，还是别的原因」—— 'debugDump()' 会把每个定时器的间隔、是否运行、归属窗口列出来。 |
| `debugDump` | `debugDump(): string` | 返回定时器注册表明细文本（每个的间隔/是否运行/归属窗口），诊断用 |
| `tickAllTimers` | `tickAllTimers()` | 刚开始 len=3、中途变成 2，走到 i=2 就**越界崩掉** ✗ 正解：先**拷贝一份快照**再遍历；每项 tick 前确认它还在注册表里（快照里的已被移除就跳过） |
| `nextTimerMs` | `nextTimerMs(): int` | 返回所有运行中定时器的最近触发时刻（getTicks 毫秒），用于主循环动态计算 waitTimeout； 无运行定时器时返回 -1 |
| `appTitleIcon` | `appTitleIcon(): string` | 返回应用标题栏默认图标的资源路径 |
| `disposeToast` | `disposeToast()` | 模块卸载/进程收尾：归还字体（可选；不发也能被 ttfQuit 兜住） |
| `toastTick` | `toastTick(int wid)` | 每帧由 Window 在**首个窗口**上调用一次（与 tipTick 同位置）： ① 记录默认归属窗口  ② 到期清文本 |
| `toastNextEventMs` | `toastNextEventMs(): int` | 返回 16：正在淡入/淡出，按 ~60fps 推进 ✓ 返回 >16：停留期，一觉睡到淡出开始那一刻再醒（省 CPU，同 tooltip 的做法 ✓） |
| `toastAnimating` | `toastAnimating(): bool` | 是否处于淡入/淡出动画中（Window 用它请求连续重绘） |
| `toastRender` | `toastRender(Renderer r, float vw, float vh, int wid)` | 每帧由 Window 在 Tooltip 之前调用（所有控件与弹层之后 ⇒ 盖在它们上面） |
| `tipBeginMotion` | `tipBeginMotion()` | 改为：控件只上报（tipReport），不再自行 tipClear； 全部控件处理完后由 tipEndMotion 统一决定是否清除。 |
| `tipReported` | `tipReported(): bool` | 背景控件收不到"指针已离开"，它们用 'tipReportEx(owner,…)' 弹出的气泡没人清。 Window 在那里用这个查询补一次仲裁：模态自己没上报 ⇒ 清掉残留气泡 ✓ |
| `tipEndMotion` | `tipEndMotion()` | 每次鼠标运动事件处理后由 Window 调用：若无任何控件上报 tip 则清除。 ⚠ **有主的气泡不清**（见 _tipOwner）：它只由主人 'tipClearEx()' 结束 ✓ |
| `tipKeep` | `tipKeep(float ax, float ay)` | 而不会因鼠标在同一目标内微动而无限推迟，从而避免 tipWaiting() 持续为 true 导致窗口 60fps 空转重绘。 |
| `tipTick` | `tipTick()` | 每帧由 Window 调用：根据悬停时长决定是否可见。 |
| `tipWaiting` | `tipWaiting(): bool` | tooltip 是否正在等待延迟显示（Window 用来判断是否需要持续重绘） |
| `tipCurrent` | `tipCurrent(): string` | 返回当前提示气泡的文本（tipText 的别名） |
| `tipRemainingMs` | `tipRemainingMs(): int` | 返回 -1：无等待中的 tooltip（无文本或已可见），无需额外重绘。 返回 >0：仍在延迟等待中，Window 应将 poll 超时设为此值，到期后再唤醒渲染。 |
| `tipRender` | `tipRender(Renderer r, float vw, float vh, int wid)` | wid 为当前渲染的窗口 ID，仅当与 tip 上报的窗口一致时才绘制。 支持多行文本（以 \n 分隔）。 |
| `isEntryChecked` | `isEntryChecked(Ptr[u8] entry): bool` | 查询托盘菜单条目 entry 是否勾选（isTrayEntryChecked 的底层别名） |
| `isEntryEnabled` | `isEntryEnabled(Ptr[u8] entry): bool` | 查询托盘菜单条目 entry 是否可用 |
| `setEntryEnabled` | `setEntryEnabled(Ptr[u8] entry, bool e)` | 设置托盘菜单条目 entry 的可用状态为 e |
| `setEntryLabel` | `setEntryLabel(Ptr[u8] entry, string l)` | 修改托盘菜单条目 entry 的显示文字为 l |
| `setEntryChecked` | `setEntryChecked(Ptr[u8] entry, bool c)` | 设置托盘菜单条目 entry 的勾选态为 c |
| `clickEntry` | `clickEntry(Ptr[u8] entry)` | ⚠ 只是"回调被调了"的等价物，不经过真实的菜单/消息循环（勾选态等由 SDL 的 WM_COMMAND 分支切换，本函数不会替它切）⇒ 测试里请自行 setEntryChecked 保持状态一致 ✓ |
| `opts_of` | `opts_of(Dict d): Dict[string, any]` | 对外：'.ui' 节点 dict → createXxx 的 opts（LenoIDE 设计器预览复用同一份键表 ⇒ 不再漂移） |
| `load_overlay` | `load_overlay(Window host, string path): UiWindow` | ov.bind({...}) ov.show() |
| `load_dialog` | `load_dialog(Window host, string path): UiWindow` | 载入 .ui → 真对话框窗口（隐藏；show() 时才弹出） |
| `setLayoutCb` | `setLayoutCb(int wid, LayoutCallback cb)` | · 回调里**只置标记**（如 'resizePending = true'），不要当场重建控件树 —— 本帧已经画完，当场改树要等下一帧才生效，还容易和本帧的绘制状态打架 ✗ |
| `clearLayoutCb` | `clearLayoutCb(int wid)` | 清除窗口 wid 注册的布局变化回调 |
| `modalParentHandle` | `modalParentHandle(int wid): Ptr[u8]` | ④ 第一个**可见**的非虚拟窗口（跳过 HIDDEN 的辅助窗：拥有者隐藏会把对话框一起藏掉 ✗） 返回 null = 没有合适的父窗口（主窗口还没注册 / 收进托盘了 / Android 虚拟子窗口 ✓） |
| `setModalPendingParent` | `setModalPendingParent(int wid, Ptr[u8] ph)` | 为窗口 wid 预设备用父窗口句柄 ph（模态弹窗找不到前台父窗时用） |
| `raiseWindow` | `raiseWindow(int wid)` | 按 wid 提升窗口到前台（SDL_RaiseWindow） |
| `registerRun` | `registerRun(Ptr[u8] hdl, int wid, Renderer ren, EventHandler onEvent, RenderCallback onRender)` | '_runRends: Array[RenderCallback]' 冲突（v3.2.7 起"静态 any 不允许流进具体类型形参"）。 同文件的 'registerOnly(EventHandler, RenderCallback)' 本来就是**正确写法** ⇒ 对齐即可。 |