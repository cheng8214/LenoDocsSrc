# LenoWin32（Windows 原生 API 直通，import 名 `Win32`）

> 2026-12-13：这份文档原先**不存在**，API 检索里整个模块搜不到。现在先由
> `tools/api_docs_gen.leno` 从 `lib/*.leno` 抽签名成表（参数/默认值均为源码原文），
> 句柄生命周期与权限要求待人工补写。

## 定位

对 Win32 的薄封装：窗口/消息、热键、屏幕捕获、注册表等。**能走 LenoSys 门面的优先用 LenoSys**，
这里只补门面没有的能力（见 README 的"平台能力选择顺序"）。

## API 总表（2026-12-13 由 tools/api_docs_gen.leno 从源码补记）

> 签名直接取自 `LenoWin32/lib/*.leno` 的 `export func`（含默认值/可空/泛型）；
> 说明按源码实际语义补齐（含返回与失败语义）。要改细节直接改本表。

| 函数 | 签名 | 说明 |
|---|---|---|
| `captureScreen` | `captureScreen(): Dict` | pixels 由 ffi.malloc 分配，调用者需 ffi.free() 释放 失败返回 {} |
| `setBitmap` | `setBitmap(Ptr[u8] pixels, int w, int h): bool` | 将 BGRA 像素数据以 DIB 格式写入剪贴板 pixels: BGRA 像素缓冲区, w/h: 图像尺寸 |
| `register` | `register(Ptr[u8] hwnd, int id, int mod, int vk): bool` | 注册全局热键（返回是否成功） hwnd: SDL 窗口句柄，id: 自定义热键 ID，mod: 修饰键组合，vk: 虚拟键码 |
| `unregister` | `unregister(Ptr[u8] hwnd, int id): bool` | 注销全局热键 |
| `isKeyDown` | `isKeyDown(int vk): bool` | ── GetAsyncKeyState（轮询热键，不受 SDL 消息泵干扰）── 返回值: 最高位 = 键当前按下; 最低位 = 上次调用后按过 |
| `allocMsg` | `allocMsg(): Ptr[u8]` | 分配一块 MSG 结构内存（供 getMessage/peekMessage 写入），用后须 freeMsg |
| `freeMsg` | `freeMsg(Ptr[u8] msg)` | 释放 allocMsg 分配的 MSG 结构内存 |
| `msgMessage` | `msgMessage(Ptr[u8] msg): int` | 读取 message 字段（offset 8, 4 字节 UINT） |
| `msgWParam` | `msgWParam(Ptr[u8] msg): int` | 读取 wParam 字段（offset 16, 低位 4 字节放热键 ID） |
| `getMessage` | `getMessage(Ptr[u8] msg): int` | ── 消息泵 ── 阻塞等待消息到达 |
| `peekMessage` | `peekMessage(Ptr[u8] msg, bool remove): int` | 非阻塞尝试取消息（remove=true: 取出; false: 只看不取） |
| `waitHotkey` | `waitHotkey(Ptr[u8] msg): int` | 仅等待 WM_HOTKEY（阻塞，其他消息照常分发） |
| `translateMsg` | `translateMsg(Ptr[u8] msg): bool` | 派发消息（非 WM_HOTKEY 消息需 Translate + Dispatch） |
| `dispatchMsg` | `dispatchMsg(Ptr[u8] msg): Ptr[u8]` | 派发 MSG 给窗口过程（DispatchMessage），返回其返回值 |
| `exePath` | `exePath(): string` | 注意：用 W 版 + ffi.utf16_to_utf8 —— …FileNameA 给的是系统 ANSI（GBK） ⇒ 按 UTF-8 读会乱码（路径里有中文时 ✗） |
| `getProcessMemory` | `getProcessMemory(int pid):Dict` | 获取进程内存信息（KB 单位） |
| `getCurrentPid` | `getCurrentPid():int` | 获取当前进程 PID |
| `errorToString` | `errorToString(int errorCode):string` | 将错误码转为可读字符串 |
| `openKey` | `openKey(any hKey, string subKey, int samDesired):OpenKeyResult` | 打开注册表键 |
| `createKey` | `createKey(any hKey, string subKey, int samDesired):CreateKeyResult` | 创建注册表键（如已存在则打开） |
| `closeKey` | `closeKey(Ptr hKey):int` | 关闭注册表键 |
| `deleteKey` | `deleteKey(any hKey, string subKey):int` | defer = 「所在块退出时执行」，所以 return 走哪个出口都会释放 ✓ 收益：省一层缩进、把"业务"和"清理"分开写，不用为了 finally 把整段逻辑缩进去 |
| `enumSubKeys` | `enumSubKeys(Ptr hKey):EnumSubKeysResult` | 枚举子键名称 |
| `enumValues` | `enumValues(Ptr hKey):EnumValuesResult` | 枚举值信息 |
| `readString` | `readString(Ptr hKey, string valueName):ReadStringResult` | 读取字符串值（REG_SZ） |
| `readExpandString` | `readExpandString(Ptr hKey, string valueName):ReadExpandStringResult` | 读取展开字符串值（REG_EXPAND_SZ），自动展开环境变量 |
| `readDword` | `readDword(Ptr hKey, string valueName):ReadDwordResult` | 读取 DWORD 值（REG_DWORD） |
| `readQword` | `readQword(Ptr hKey, string valueName):ReadQwordResult` | 读取 QWORD 值（REG_QWORD） |
| `readBinary` | `readBinary(Ptr hKey, string valueName):ReadBinaryResult` | 读取二进制值（REG_BINARY） |
| `readMultiString` | `readMultiString(Ptr hKey, string valueName):ReadMultiStringResult` | 读取多字符串值（REG_MULTI_SZ） |
| `writeString` | `writeString(Ptr hKey, string valueName, string value):int` | 写入字符串值（REG_SZ） |
| `writeExpandString` | `writeExpandString(Ptr hKey, string valueName, string value):int` | 写入展开字符串值（REG_EXPAND_SZ） |
| `writeDword` | `writeDword(Ptr hKey, string valueName, int value):int` | 写入 DWORD 值（REG_DWORD） |
| `writeQword` | `writeQword(Ptr hKey, string valueName, int value):int` | 写入 QWORD 值（REG_QWORD） |
| `writeBinary` | `writeBinary(Ptr hKey, string valueName, Array data):int` | 写入二进制值（REG_BINARY） |
| `writeMultiString` | `writeMultiString(Ptr hKey, string valueName, Array multiStrings):int` | 写入多字符串值（REG_MULTI_SZ） |
| `deleteValue` | `deleteValue(Ptr hKey, string valueName):int` | 删除值 |
| `setDefaultValue` | `setDefaultValue(Ptr hKey, string value):int` | 设置默认值 |
| `getDefaultValue` | `getDefaultValue(Ptr hKey):ReadStringResult` | 读取默认值 |
| `flushKey` | `flushKey(Ptr hKey):int` | 刷新键到磁盘 |
| `keyExists` | `keyExists(any hKey, string subKey):bool` | 检查键是否存在 |
| `valueExists` | `valueExists(Ptr hKey, string valueName):bool` | 检查值是否存在 |
| `deleteKeyRecursive` | `deleteKeyRecursive(any hKey, string subKey):int` | 递归删除键及其所有子键和值 |
| `diskSpace` | `diskSpace(string root): Dict` | ==================== 磁盘空间 ==================== root 形如 "C:\\"；返回 {ok:bool, total:int, free:int}（字节；free=当前用户可用额度） |
| `volumeInfo` | `volumeInfo(string root): Dict` | · 'kind'：removable / fixed / network / cdrom / ram / unknown（由 GetDriveTypeW 映射） · **容量不在这里**（那是 diskSpace 的事，门面再合并 —— 与既有分层一致） |
| `fileIcon` | `fileIcon(string path, bool small = false): Dict` | · 老图标没有 alpha 通道 ⇒ 该图标的 alpha 全补 255（不做 mask 合成） · bpp 不是 32 的图标直接返回 ok=false（Win10 的图标都是 32bpp，极少遇到） |
| `emptyRecycleBin` | `emptyRecycleBin(int flags = 7): bool` | 默认无确认、无进度 UI、无声音；root=null ⇒ 清空所有驱动器的回收站。 回收站已空也返回 true（E_UNEXPECTED 视作成功）。 |
| `deleteToRecycleBin` | `deleteToRecycleBin(Array[string] paths): Dict` | pFrom 要求「多串、每串 \0 结尾、整体再补一个 \0」——utf8_to_utf16 只带一个 null， 所以先 lstrlenW 量长，再 malloc 拼缓冲、write_int16 补齐双 null ✓ |
| `memoryKb` | `memoryKb(): Dict` | 物理内存（KB）——取不到 ⇒ ok=false（调用方按"未知"处理，**不当成 0 内存** ✗） |
| `uptimeSec` | `uptimeSec(): int` | 开机以来的秒数（⚠ 含睡眠时间 ⇒ 与 Linux uptime 口径略有差别 ✓）；取不到 ⇒ -1 |
| `cpuTimes` | `cpuTimes(): Dict` | 毫秒则 5.7 万年才到 —— 存累计值必须降精度 · 本函数只负责"读当前累计"，**差值/百分比由调用方算**（这样一次采样可以喂多个用点） |
| `computerName` | `computerName(): string` | 主机名（**由系统回答**，不是读环境变量 —— 环境变量谁都能改 ✗） |
| `userName` | `userName(): string` | 当前**登录用户名**（不含域；取不到 ⇒ ""） ⚠ 与 sys_win 里读 'USERNAME' 的区别：这条是系统 API 的回答（'id -un' 的等价位 ✓） |
| `foregroundWindowPid` | `foregroundWindowPid(): int` | 当前**前台窗口**属于哪个进程（0 = 取不到）—— 主要给"唤起已有窗口"的验证用： 调完 '_instance_activate()' 后问一句"前台窗口的 pid 是不是那个应用"，就能**机器判定** ✓ |
| `cpuCount` | `cpuCount(): int` | 逻辑处理器数；取不到 ⇒ 0（调用方可退回 NUMBER_OF_PROCESSORS ✓） |
| `isElevated` | `isElevated(): bool` | ★ 判据 = **令牌里的 TokenElevation**，不是"用户名是不是 Administrator" ✗ （账户名与"当前进程是否提权"是两件事：UAC 下管理员账户跑的程序默认也是**未提权**的 ✓） |
| `processPath` | `processPath(int pid): string` | 指定 pid 的 exe 全路径；取不到（进程已退出 / 权限不足 / 受保护进程）⇒ "" ⚠ 打不开就返回 ""，**不**退回"猜一个路径" ✗（LenoSys 侧据此如实报"读不到" ✓） |
| `shellOpen` | `shellOpen(string path): bool` | ⚠ 用 ShellExecuteW 而**不是** 'cmd /c start "" x'：start 对 '&'/'\|'/'^' 与引号有坑 ✗ ⚠ 返回值 > 32 才算成功（≤ 32 是错误码：文件找不到=2、没有关联程序=31 …✓） |
| `notify` | `notify(string title, string body): bool` | ⚠ 托盘图标会留到**本进程退出**（Windows 之后会在鼠标划过时清掉死图标）。 长驻应用别指望它消失：那属于"应用自己的托盘图标"该管的事（如 LenoSDL3 的 Tray ✓） |
| `_is_supported` | `_is_supported(): bool` | ── OS 守卫 ── |
| `registerHotKey` | `registerHotKey(int id, int mod, int vk): bool` | 注册全局热键（hwnd=null 时为线程级热键） |
| `unregisterHotKey` | `unregisterHotKey(int id): bool` | 注销全局热键 id（register 时给的自定义 ID），成功返回 true |
| `waitHotKey` | `waitHotKey(): int` | 等待热键（阻塞） |
| `copyToClipboard` | `copyToClipboard(Ptr[u8] pixels, int w, int h): bool` | 将 BGRA 像素数据以 DIB 格式写入剪贴板（可直接粘贴到微信/QQ/PS） |
| `listProcesses` | `listProcesses(): Dict` | 获取进程列表 |
| `findProcess` | `findProcess(string name): Dict` | 根据名称查找进程 |
| `terminateProcess` | `terminateProcess(int pid): Dict` | 终止进程 |
| `processExists` | `processExists(int pid):bool` | 检查进程是否存在 |
| `regOpenKey` | `regOpenKey(any hKey, string subKey, int samDesired): OpenKeyResult` | 打开注册表键 |
| `regCreateKey` | `regCreateKey(any hKey, string subKey, int samDesired): CreateKeyResult` | 创建注册表键 |
| `regCloseKey` | `regCloseKey(Ptr hKey):int` | 关闭注册表键 |
| `regDeleteKey` | `regDeleteKey(any hKey, string subKey):int` | 删除注册表键 |
| `regReadString` | `regReadString(Ptr hKey, string valueName): ReadStringResult` | 读取字符串值 |
| `regReadDword` | `regReadDword(Ptr hKey, string valueName): ReadDwordResult` | 读取 DWORD 值 |
| `regReadQword` | `regReadQword(Ptr hKey, string valueName): ReadQwordResult` | 读取 QWORD 值 |
| `regWriteString` | `regWriteString(Ptr hKey, string valueName, string value):int` | 写入字符串值 |
| `regWriteDword` | `regWriteDword(Ptr hKey, string valueName, int value):int` | 写入 DWORD 值 |
| `regWriteQword` | `regWriteQword(Ptr hKey, string valueName, int value):int` | 写入 QWORD 值 |
| `regDeleteValue` | `regDeleteValue(Ptr hKey, string valueName):int` | 删除值 |
| `regKeyExists` | `regKeyExists(any hKey, string subKey):bool` | 检查键是否存在 |
| `regValueExists` | `regValueExists(Ptr hKey, string valueName):bool` | 检查值是否存在 |
| `regDeleteKeyRecursive` | `regDeleteKeyRecursive(any hKey, string subKey):int` | 递归删除键 |
| `regEnumSubKeys` | `regEnumSubKeys(Ptr hKey): EnumSubKeysResult` | 枚举子键 |
| `regEnumValues` | `regEnumValues(Ptr hKey): EnumValuesResult` | 枚举值 |
| `regErrorToString` | `regErrorToString(int errorCode):string` | 错误码转可读字符串 |