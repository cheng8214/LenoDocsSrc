> 📦 **扩展模块**（非语言内置标准库）· 包名 `LenoSys` · import 名 "Sys"
> 源：`Leno/build/leno_module/LenoSys/lib/Sys.leno`（本页是**手写**文档，不从 README 同步）

# LenoSys v0.2.0

跨平台的**系统信息与桌面集成**：进程、磁盘卷、回收站、通知、开机自启、已装软件。
Windows 走 Win32 API，Linux 走 `/proc` + 标准命令，**同一套 API 两个平台都能跑**。

```leno
import "Sys" as Sys
use Sys.(VolumeInfo, SysInfo)

SysInfo i = Sys.sysInfo()                       // OS / CPU / 内存 / 运行时长 / 是否管理员
for Sys.listVolumes() to v {                    // 每个盘/挂载点：卷标、文件系统、类型、容量
    print(v.root + "  " + v.label + "  " + v.fsType + "  剩余 " + _str(v.freeBytes))
}
```

> **与 `module_sys.md` 的分工**：那一页讲**内置全局函数**（`_os()` / `_env()` / `_exec()` / `_args()`…，
> 不需要 import）；本页讲**扩展模块** `import "Sys" as Sys` 提供的东西。两者不重叠。

---

## 平台与环境

| 函数 | 说明 |
|---|---|
| `os()` / `isWindows()` / `isLinux()` / `isMacos()` | 平台判定 |
| `env(name, def = "")` | 读环境变量（缺失给默认值；**不抛**） |
| `expandEnv(s)` | 展开 `%VAR%` / `$VAR` |
| `homeDir()` / `tempDir()` / `configDir()` / `dataDir()` / `cacheDir()` | 常用目录（按平台惯例） |
| `systemRoot()` / `pathSep()` / `joinPath(parts)` | 路径基建 |

## 进程

| 函数 | 返回 | 说明 |
|---|---|---|
| `listProcesses()` | `Array[ProcInfo]` | 全量进程（pid / name / 路径…） |
| `findProcess(name)` | `Array[ProcInfo]` | 按名字查 |
| `processExists(pid)` / `killProcess(pid, force=false)` | `bool` | 存在性 / 结束 |
| `processMemoryKb(pid)` / `processPath(pid)` | `int` / `string` | 内存与可执行路径 |
| `currentPid()` / `exePath()` | `int` / `string` | 自身 |
| `exec(cmd, timeoutMs = 30000)` | `Dict` | 跑一次命令（**默认超时**；返回 code/output/err） |

## 磁盘与卷（v0.2 起含 `listVolumes`）

| 函数 | 返回 | 说明 |
|---|---|---|
| `listDrives()` | `Array[string]` | 只要路径（`C:\` / `/`）；**保留兼容** |
| **`listVolumes()`** | `Array[VolumeInfo]` | 卷标 + 文件系统 + 类型 + 容量，一次取齐 |
| `diskSpace(path)` | `Dict{ok,total,free}` | 该路径所在卷的字节数 |
| `diskUsagePercent(path)` | `int` | 0..100；取不到 ⇒ `-1` |
| `volumeOf(path)` | `string` | 该路径属于哪个卷/挂载点（判不出 ⇒ `""`，不猜） |

`VolumeInfo` 字段：

```leno
struct VolumeInfo {
    string root = ""        // "C:\\" 或 "/" 或 "/media/u/U盘"
    string label = ""       // 卷标；Linux 给设备名（/dev/sda1 —— 没有统一卷标概念）
    string fsType = ""      // NTFS / FAT32 / exfat / ext4 …
    int serial = 0          // Windows 卷序列号；Linux 恒 0
    int driveType = 0       // Windows GetDriveTypeW 原值；Linux 恒 0
    string kind = ""        // removable / fixed / network / cdrom / ram / unknown
    int totalBytes = 0
    int freeBytes = 0
    bool ready = false      // 能否取到容量
}
```

**契约（踩过才知道）**：

- **`ready=false` 时 `totalBytes/freeBytes` 一定是 0**，但它的含义是「**未就绪**」而不是「空盘」：
  空的光驱、已拔出的 U 盘、无权限的网络盘都会这样。上层应显示"未就绪"，别画成 0/0 的进度条。
- **取不到就留空，绝不编**：卷标取不到给 `""`，不是 `"本地磁盘"` 之类猜出来的名字。
- **`listVolumes` 每次调用都会真查容量**（Windows: `GetDiskFreeSpaceExW`；Linux: 每个挂载点一次 `df -B1` 子进程）
  ⇒ 别每帧调，缓存到自己的状态里按需刷新。
- Linux 侧**过滤虚拟文件系统**（`proc` / `sysfs` / `tmpfs` / `cgroup*` / `squashfs` …），
  否则容器里能列出几十个无意义条目、白跑几十次 `df`。`kind` 按挂载点前缀推断
  （`/media/`、`/mnt/`、`/run/media/` ⇒ `removable`，其余 `fixed`）。
- ⚠ **Linux 分支未在真实机器上实测**（开发机只有 Windows）：`/proc/mounts` + `df` 的格式解析有单测
  （`parse_mounts_detail` / `parse_df`），但整条链路的实际输出请以你在 Linux 上跑 `test_sys_volumes` 为准。
- macOS 目前**复用 Linux 分支**（没有 `/proc`）⇒ `sysInfo()` 的多数字段会是空/0；
  `volumeOf` / `diskSpace` 走 `df` 仍可用（GNU/BSD 两版的 `df` 输出解析器都吃）。

## 实时资源（v0.2 起）

| 函数 | 返回 | 说明 |
|---|---|---|
| `memoryUsage()` | `MemUsage{totalKb, availKb, usedKb, percent}` | 当前内存用量 |
| `cpuUsage()` | `int` | CPU 使用率 0..100；**首次调用返回 -1** |

```leno
MemUsage m = Sys.memoryUsage()
int cpu = Sys.cpuUsage()          // 第一次 -1（无基准），之后才有意义
// GUI 里每 0.5~1 秒调一次，别每帧
```

**契约**：

- `memoryUsage()` 取不到时返回**全 0**，判 `totalKb == 0` 就是"未知"——**别当成 100% 占满**，
  否则告警页在没权限的机器上会一直报警。
- `cpuUsage()` **第一次返回 -1**（没有基准算不出差值），之后用"距上次采样的差值"算；
  **采样间隔不足（同一毫秒内连调）时返回上一次的结果**，不会在数字与 -1 之间反复横跳。
  建议 0.5~1 秒一次：间隔太短时时间片噪声会被放大（和 `top` 的刷新频率是同一个取舍）。
- 两个平台的累计值**单位不同**（Windows 毫秒 / Linux jiffies）⇒ 只做同平台内的差，
  不要拿绝对值跨平台比较。
- Windows 侧注意过两个坑（已在实现里处理）：`GetSystemTimes` 的 **kernel 时间包含 idle**；
  累计的 FILETIME 是 100 ns 单位，开机 162 天就会超过 int48 ⇒ 内部降到毫秒再存。
- Linux 侧：`total` 不含 `guest/guest_nice`（它们已计入 user/nice，重复计会让使用率偏低），
  `idle` 含 `iowait`；该分支未在真机实测。

## 文件图标（v0.2 起）

| 函数 | 返回 | 说明 |
|---|---|---|
| `fileIcon(path, small = false)` | `{ok, w, h, pixels}` | 文件/目录在资源管理器里显示的图标；`pixels` 是 RGBA 数组（行优先） |

```leno
var r = Sys.fileIcon("C:\\Windows\\notepad.exe")     // 32×32
if r["ok"] as bool {
    int w = r["w"] as int
    int h = r["h"] as int
    Array[int] px = r["pixels"] as Array[int]         // 每像素 R,G,B,A
}
Sys.fileIcon("C:\\Windows", false)                    // 目录 ⇒ 文件夹图标
Sys.fileIcon("C:\\Windows\\notepad.exe", true)         // 16×16
```

**契约（实测踩出来的）**：

- **存在的文件与目录都能取到**（目录给文件夹图标）；**不存在的路径** ⇒ `ok=false`
- ⚠ **不要加 `SHGFI_USEFILEATTRIBUTES`**（"按属性给通用图标"）：实测加了之后**目录反而拿不到
  图标**（`hIcon` 为空），不加才对
- 老图标没有 alpha 通道 ⇒ 该图标的 alpha 全补 255（不做 mask 合成，会略有锯齿）
- 位深不是 32 的图标直接 `ok=false`（Win10 的图标都是 32bpp，极少遇到）
- **Linux/macOS 未实现**（freedesktop 那边要走 icon theme 查找，工作量另算）⇒ `ok=false`
- 每次调用都要走一遍 Shell + GDI（取图标、建兼容 DC、`GetDIBits`）⇒ **别每帧调**，缓存结果

## 平台能力（v0.2 起）

`capabilities()` 返回一张能力表，用来**区分「这台机器没有」和「这个平台不会」**：

```leno
var c = Sys.capabilities()
if c["volumes"] as bool {
    for Sys.listVolumes() to v { /* 画磁盘列表 */ }
} else {
    // 该平台没有卷枚举能力（macOS）⇒ 隐藏这一块，别画一个空列表
}
```

| 键 | Windows | Linux | macOS |
|---|---|---|---|
| `volumes` / `memory` / `cpu` / `processes` | ✓ | ✓ | ✗ |
| `trash` / `startupItems` / `installedSoftware` / `recentFiles` | ✓ | ✓ | ✗ |
| `fileIcon` | ✓ | ✗ | ✗ |
| `watch`（轮询引擎） | ✓ | ✓ | ✓ |
| `watchNative` | ✓ | ✗（inotify 未实现） | ✗ |

**为什么需要**：macOS 既没有 `/proc` 也没有 Win32 API，那些探针函数会返回**空数组 / 全 0**。
`memoryUsage()` 这类带 `ok`、`totalKb` 字段的还能靠 `totalKb == 0` 判断，但 `listVolumes()`
返回的是**数组**（没有"查询是否成功"的字段）⇒ 空数组到底意味着"没挂盘"还是"不会枚举"，
上层分不出来。所以先问 `capabilities()`。

## 桌面集成

| 函数 | 说明 |
|---|---|
| `openWith(path)` | 用系统默认程序打开文件/目录/**URI**（`https://`、`mailto:` 也认） |
| `revealInFolder(path)` | 在文件管理器里定位并选中 |
| `notify(title, body = "")` | 系统通知（标题必填） |
| `isElevated()` | 是否 root / 管理员 |

## 回收站

| 函数 | 返回 | 说明 |
|---|---|---|
| `deleteToTrash(paths)` | `Dict` | 移入回收站（Windows: `SHFileOperationW`；Linux: freedesktop Trash 规范，**按文件所在分区**挑回收站） |
| `emptyTrash()` | `bool` | 清空（已空也算成功） |
| `listTrash()` | `Array[TrashItem]` | 列表 |

## 开机自启 / 已装软件 / 最近文件

| 函数 | 说明 |
|---|---|
| `listStartupItems()` / `getAutostart(id)` / `setAutostart(id, name, cmd)` / `removeAutostart(id)` | 自启项 |
| `listInstalledSoftware()` | 已装软件（Windows 读注册表 Uninstall；Linux 读包管理器） |
| `recentFiles(max = 100)` | 最近打开的文件 |
| `selfTest()` | 自检：实测磁盘/进程等几项调用，用于排查"模块被顶掉成旧版"（见下） |

## 口径与边界

- **绝不静默返回假数据**：取不到就是 `""` / `0` / `false`，并在注释里写清为什么取不到。
- **不过 shell 做能直连的事**：Windows 侧走 Win32 API（注册表 / Shell），只有必须的场合才起子进程；
  Linux 侧则大量依赖 `/proc` 与标准命令（`df`、`id`、`ps`），这是两个平台的现实差异。
- ⚠ **模块同名冲突**：`import Win32` 走全局搜索路径、**先到先得** —— 曾因别的模块下放着陈旧
  `Win32.leno` 副本而被顶掉（表现为"行为像旧版"）。遇到怪事跑 `Sys.selfTest()` 先确认拿到的是新实现。
- `ProcInfo` / `StartupItem` / `SoftwareItem` / `TrashItem` / `SysInfo` / `VolumeInfo` 都是脚本结构体，
  跨模块使用时按惯例 `use Sys.VolumeInfo`（或用 `var v = ...` 让编译器推断）。

## API 总表（2026-12-13 由 tools/api_docs_gen.leno 从源码补记）

> 签名直接取自 `LenoSys/lib/*.leno` 的 `export func`（含默认值/可空/泛型），
> 说明取函数上方注释；**没有注释的留空，未编造语义**。人工补细节时直接改本表。

| 函数 | 签名 | 说明 |
|---|---|---|
| `orDefault[T]` | `orDefault[T](func(): T f, T dflt): T` | （见 src/module/arrays/arrays.c 里 call_closure 的注释，那里是故意不吞的）。 用 Leno 的 try/catch 写，异常派发全在字节码层，安全 ✓ |
| `orNull[T]` | `orNull[T](func(): T f, T dflt): T` | 实测（2026-10-23）：T 为 int 时 'v == null' 也不报错（Leno 允许具体类型与 null 比较）， 所以这一个函数能覆盖数组 / 字符串 / 数字等全部类型，不必再为每种类型加 orXxx。 |
| `listOr[T]` | `listOr[T](func(): Array[T] f, Array[T] dflt): Array[T]` | 为真、'len()' 可用 ⇒ 作为兜底值完全够用 ✓ · 与 'orDefault' 同一个"为什么不用 native"的理由（异常派发必须在字节码层 ✓） |
| `capabilities` | `capabilities(): Dict` | · 'fileIcon'：只有 Windows（Shell API）；Linux 未实现 · 'watch'：全平台（轮询引擎与平台无关）；'watchNative'：只有 Windows（inotify 未实现） |
| `sysInfo` | `sysInfo(): SysInfo` | 取不到的字段 ⇒ 空 / 0（**不要**当成真的 0 ✗ —— 见 SysInfo 的注释 ✓） ⚠ 'elevated' 由这里统一填（内部就调 'isElevated()' ⇒ 只有一处实现 ✓） |
| `memInfo` | `memInfo(): Dict` | 物理内存（KB）：{ok, totalKb, availKb} —— /proc/meminfo（老内核缺 MemAvailable ⇒ 解析层降级到 MemFree ✓） |
| `cpuTimes` | `cpuTimes(): Dict` | CPU 累计时间（jiffies，开机以来）：{ok, idle, total} —— /proc/stat 第一行 ⚠ 与 Windows 侧单位不同（毫秒 vs jiffies）⇒ **只在同一平台内做差**，不要跨平台比较绝对值 |
| `tokens` | `tokens(string s): Array[string]` | 按空白切词（含制表符；丢弃空串）——df / proc stat / dpkg 都是空白分隔 ✓ |
| `split_lines` | `split_lines(string s): Array[string]` | 切成行（统一去掉 \r：Windows 侧文本常见 \r\n ✓；**不丢空行** ⇒ 调用方自行判定 ✓） |
| `last_index_of` | `last_index_of(string s, string ch): int` | （'find("abcabc", "a", 1) == 3' ✓）。我第一版误以为它没有起始位置参数、 手写了逐字符扫描 ✗ —— 那是本语言里不必要的手工活 ✓ |
| `at` | `at(Array[string] arr, int i): string` | 取第 i 个片段（越界 ⇒ ""，不抛 ✓ 解析时安全） |
| `is_digit_line` | `is_digit_line(string s): bool` | 该行是否以十进制数字开头（df 的**表头行**排除用 ✓） |
| `is_number` | `is_number(string s): bool` | 是否**纯十进制数字**（'"60%"' ⇒ false ✓ —— 靠这个把 df 的 Use% 列排除掉 ✓） |
| `first_int_in` | `first_int_in(string s, int def): int` | 从形如 "... 123 kB" 的文本里取**第一个整数**（找不到 ⇒ def） 用途：/proc/<pid>/status 的 'VmRSS:    1234 kB'；'df' 的兜底解析 ✓ |
| `parse_df` | `parse_df(string out): Dict` | · B 形态的 'Use%'（'60%'）带百分号 ⇒ 'is_number' 判 false ⇒ 自动排除 ✓ ⇒ 数字列 ≥3 个 ⇒ (nums[0], nums[2])；正好 2 个 ⇒ (nums[0], nums[1]) ✓ |
| `parse_proc_mounts` | `parse_proc_mounts(string text): Array[string]` | ⇒ 第 **1** 列就是挂载点（设备名的空格同样被转义 ⇒ 列号不会错位 ✓） ⚠ 只认以 '/' 开头的挂载点（排除 swap 之类不以路径挂载的条目 ✓）；输出去重（bind mount 会重复 ✓） |
| `parse_cpu_stat` | `parse_cpu_stat(string text): Dict` | · 'idle' = idle + iowait（iowait 期间 CPU 实际空闲 ✓） · 单位是 jiffies，两次采样求差即可；调用方只做比例，不需要换算成毫秒 |
| `parse_mounts_detail` | `parse_mounts_detail(string text): Array[Dict]` | · 只认以 '/' 开头的挂载点（排除 swap 之类）；同一挂载点只留第一条（bind mount 会重复 ✓） · device 也走 unescape_mount（设备名里同样可能有 '\040' ✓） |
| `unescape_mount` | `unescape_mount(string s): string` | ⚠ 非法转义（'\' 后不是 3 个八进制数字）⇒ **原样保留**（不静默丢字符 —— 宁可路径怪一点， 也不要"看起来对、其实少了个字符"的路径 ✗） |
| `mount_of` | `mount_of(Array[string] mounts, string path): string` | 取到较短的那个会把文件判到外层分区 ⇒ 回收站建错地方 ✗ ⚠ 空表 ⇒ 返回 ""（调用方按"判不出分区"处理，**不猜** ✓） |
| `path_under` | `path_under(string path, string mnt): bool` | ⇒ 那样"1000"与"10"会被当成父子关系，跨分区回收站就建错了 ✗ ⚠ 根挂载点 '/' 特殊处理：'"/" + "/"' 拼出 '//'（语义怪）⇒ 直接按"是绝对路径"判 ✓ |
| `parse_proc_stat` | `parse_proc_stat(string line): Dict` | 形如：'1234 (my proc) S 1 1234 ...'（第 2 段 comm 可能含空格/括号 ⇒ 按最后一个 ')' 切 ✓） 切完剩下的片段从**第 3 个字段**（state）开始 ⇒ state=t[0], ppid=t[1], rss=t[21]（第 24 字段 ✓） |
| `parse_proc_status_mem` | `parse_proc_status_mem(string text): int` | /proc/<pid>/status 里的常驻内存（VmRSS，单位 KB；找不到 ⇒ -1 ✓ 与 0 区分开） ⚠ 只认 'VmRSS:' 行：'VmSize'（虚拟）不是"占用"✗，两者差一个数量级 |
| `parse_desktop_entry` | `parse_desktop_entry(string text): Dict` | 认：'Name='（本地化 'Name[zh_CN]=' 跳过 ✗）、'Exec='、'Hidden=true'、'NoDisplay=true' 只认 '[Desktop Entry]' 段；'#' 起首是注释 ✓ |
| `parse_dpkg_status` | `parse_dpkg_status(string text): Array` | '/var/lib/dpkg/status' 是**空行分隔的键值块**；只取 'Status: install ok installed' 的包 ✓ ⇒ 每块含 Package / Version / Maintainer / Architecture（缺项给 "" ✓） |
| `parse_xbel_recents` | `parse_xbel_recents(string text, int max): Array[string]` | '<bookmark href="file:///home/u/a.txt" added=... modified=...>' ⇒ 取 href 里的本地路径 ✓ 只认 file:// 方案（http/https 等跳过 ✗）；去重（同一路径多次出现只留一次 ✓） |
| `parse_os_release` | `parse_os_release(string text): Dict` | 只剥成对的（'"' 与 ''' 都认）；不成对（畸形行）⇒ **原样** ✓ 不猜 ⚠ 只有 'ID'、没有 'PRETTY_NAME' ⇒ 拿 'ID' 顶上（是**真值**，不是编的 ✓） |
| `unquote` | `unquote(string s): string` | 剥掉两端**成对**的引号（'"x"' / ''x'' ⇒ 'x'；不成对 / 太短 ⇒ 原样 ✓） |
| `parse_cpuinfo` | `parse_cpuinfo(string text): Dict` | ⇒ ARM 上可能取不到型号（返回 ""）；但**核数照样数得对**（'processor' 行两边都有 ✓） ⚠ 多路 / 多核机器会**重复**同一串型号 ⇒ 取第一个即可（不必去重 ✓） |
| `parse_meminfo` | `parse_meminfo(string text): Dict` | ⚠ 老内核 / 部分容器**没有** 'MemAvailable' ⇒ 退回 'MemFree'（降级**但不缺席** ✓， 并用 'fallback' 如实标出来 —— 这两个数**口径不同**，调用方要能知道 ✗） |
| `parse_trashinfo` | `parse_trashinfo(string text): Dict` | ⚠ 只认 '[Trash Info]' 段（'[Desktop Entry]' 那类段一律跳过 ✓，与 parse_desktop_entry 同风格） ⚠ 缺 'Path' ⇒ 'ok=false'（**没账本就不猜路径** ✗ —— 调用方据此跳过该条目 ✓） |
| `percent_decode` | `percent_decode(string s): string` | 'char(228)+char(184)+char(173)' 拼出来就是合法 UTF-8 的 '中' ✓ ⇒ 直接按**字节**累加即可，不需要"字节数组 → 字符串"的转换 API ✓ |
| `percent_encode` | `percent_encode(string s): string` | '中 文/a b' ⇒ '%E4%B8%AD%20%E6%96%87%2Fa%20b'（只对**非 unreserved** 编码 ✓） 按**字节**遍历（'byte_len'/'byte' ✓）—— 多字节字符会被拆成 3 个 %XX ✓ 正是 URL 规范要求 |
| `file_uri_to_path` | `file_uri_to_path(string uri): string` | 'file:///home/u/a%20b.txt' ⇒ '/home/u/a b.txt'；'file:///C:/x' ⇒ 'C:/x' ✓ |
| `sh_quote` | `sh_quote(string s): string` | 单引号包裹（''' → ''\'''）⇒ 任意路径都能安全拼进 'sh -c' ✓ ⚠ 这是"防注入 + 防空格路径"的唯一正解；直接拼双引号会被 '$'/反引号穿透 ✗ |
| `build_kill_cmd` | `build_kill_cmd(int pid, bool force): string` | 'kill -TERM 123' / 'kill -KILL 123'（force=true ⇒ -9 ✓） |
| `parse_whoami_sid` | `parse_whoami_sid(string out): string` | ★ 判据 = "**以 'S-' 起首的那个空白分隔词**"（不去数列：表头/分隔线/域前缀都会变 ✓） ⚠ SID 从不是最后一行也不是固定列 ⇒ 按**前缀**找最稳 ✓；找不到 ⇒ '""'（不猜 ✓） |
| `parse_recycle_item` | `parse_recycle_item(string raw): Dict` | （老版没有长度字段；且被测机器的记录里长度含不含 NUL 有历史差异 ⇒ 不靠它切 ✓） 返回 {ok, version, sizeBytes, deletedAtSec, path}（ok=false = 结构不认识 ⇒ 调用方跳过 ✓） |
| `filetime_to_epoch` | `filetime_to_epoch(int ft): int` | ⚠ 这个常数必须写全（11644473600 秒 × 10^7）：少写几个 0 会静默得到**看似合理**的时间 ✗ ⚠ 早于 1970 的时间（不可能出现在删除记录里）⇒ 返回 0（不返回负数 ✓） |
| `decode_utf16le` | `decode_utf16le(Array[int] by, int from, int maxUnits): string` | ⚠ 全程按**字节**处理（'to_bytes' → 逐字节拼 'from_bytes' ✓）：UTF-16 是字节级格式， 拿 'strings.slice'（字符语义）切会把相邻两字节当成一个码点 ✗ |
| `driveRootOf` | `driveRootOf(string path): string` | 取 path 所在盘的根（'C:\Users\x' ⇒ 'C:\'）✓ 认不出 ⇒ SystemDrive 兜底 ✓ |