# LenoHw（硬件信息与传感器，import 名 `Hw`）

> 2026-12-13：这份文档原先**不存在**，API 检索里整个模块搜不到。现在先由
> `tools/api_docs_gen.leno` 从 `lib/*.leno` 抽签名成表（参数/默认值均为源码原文），
> 采集口径与平台差异待人工补写。

## 定位

读取本机硬件配置与实时传感器（温度 / 风扇 / CPU / 内存），数据来自 `hwcore` 原生库的真实采集。

## API 总表（2026-12-13 由 tools/api_docs_gen.leno 从源码补记）

> 签名直接取自 `LenoHw/lib/*.leno` 的 `export func`（含默认值/可空/泛型）；
> 说明按源码实际语义补齐（含返回与失败语义）。要改细节直接改本表。

| 函数 | 签名 | 说明 |
|---|---|---|
| `available` | `available(): bool` | 原生库 hw_native 是否可用（能加载并取到版本） |
| `libPath` | `libPath(): string` | 原生库 libPath 的平台子目录路径（开发/随源码树运行时用） |
| `libName` | `libName(): string` | 传给 ffi.load 的库文件名（平台子目录优先，兜底裸名） |
| `version` | `version(): int` | 0x0700 = 7.0 |
| `shutdown` | `shutdown(): int` | 停止并删除本次自动装载的驱动服务（WinRing0 / RwDrv） |
| `NO_TEMP` | `NO_TEMP(): float` | "不可用"温度哨兵值（-1000.0） |
| `staticInfo` | `staticInfo(): Dict` | 一次取齐所有静态硬件信息（机器/系统/CPU/内存/主板/显示器/磁盘/网络等） |
| `rawJson` | `rawJson(): string` | 底层采集的静态信息原始 JSON 串 |
| `machine` | `machine(): string` | 机器型号（如笔记本/主板型号） |
| `osName` | `osName(): string` | 操作系统名称与版本 |
| `cpu` | `cpu(): string` | CPU 型号名称 |
| `cpuLine` | `cpuLine(): string` | CPU 信息的单行简述（名称+核心数等） |
| `memory` | `memory(): string` | 内存总容量简述 |
| `memDevices` | `memDevices(): Array` | 内存条明细数组（每条的厂商/容量/频率等） |
| `memLine` | `memLine(): string` | 内存信息的单行简述（容量+条数） |
| `gpu` | `gpu(): string` | 显卡型号名称 |
| `board` | `board(): string` | 主板型号 |
| `bios` | `bios(): string` | BIOS 版本/厂商 |
| `monitorInfo` | `monitorInfo(): string` | 显示器信息（分辨率/型号） |
| `disk` | `disk(): string` | 磁盘信息简述 |
| `net` | `net(): string` | 网卡信息简述 |
| `audio` | `audio(): string` | 声卡信息简述 |
| `warnings` | `warnings(): string` | 采集过程中的警告信息串（读不到的项） |
| `summary` | `summary(): Array` | [[名称, 值], ...] 八行，直接喂界面表格 |
| `usedMs` | `usedMs(): int` | 上次采集耗时（毫秒） |
| `cpuTemp` | `cpuTemp(): float` | CPU 温度（摄氏度）；读不到返回 NO_TEMP |
| `cpuJson` | `cpuJson(): string` | CPU 传感器数据的 JSON 串 |
| `gpuCount` | `gpuCount(): int` | 检测到的显卡数量 |
| `gpuTemp` | `gpuTemp(int index): float` | 第 index 块显卡的温度；读不到返回 NO_TEMP |
| `gpuLoad` | `gpuLoad(int index): int` | 第 index 块显卡的负载（%） |
| `gpuFanSpeed` | `gpuFanSpeed(int index): int` | 第 index 块显卡的风扇转速（RPM） |
| `diskCount` | `diskCount(): int` | 检测到的磁盘数量 |
| `diskTemp` | `diskTemp(int index): float` | 第 index 块磁盘的温度；读不到返回 NO_TEMP |
| `diskHealth` | `diskHealth(int index): Dict` | 第 index 块磁盘的健康度 {ok, health, hours} |
| `diskDesc` | `diskDesc(int index): Dict` | ★ 2026-11-30：单块盘身份 {ok, name, bytes, isSsd, bus} |
| `cpuLoad` | `cpuLoad(): int` | ★ 2026-11-29：CPU 总占用 / 内存占用（%）；读不到 -1 |
| `memLoad` | `memLoad(): int` | 内存占用百分比（%）；读不到 -1 |
| `battery` | `battery(): Dict` | ★ 2026-11-29：电池 {ok, percent, ac}；无电池 ok=false |
| `platform` | `platform(): int` | ★ 2026-11-29：平台编号（0=Windows 1=Linux 2=macOS 3=其它） |
| `boardTempCount` | `boardTempCount(): int` | 主板级温度通道数量 |
| `boardTemp` | `boardTemp(int index): float` | 第 index 个主板级温度通道的温度；读不到 NO_TEMP |
| `boardTemps` | `boardTemps(): Array` | 所有主板级温度值数组 |
| `sioFanCount` | `sioFanCount(): int` | 超级 I/O 芯片风扇通道数量 |
| `sioFanSpeed` | `sioFanSpeed(int index): int` | 第 index 路 SIO 风扇转速（RPM） |
| `firstFanSpeed` | `firstFanSpeed(): int` | 第一个可用风扇的转速（RPM） |
| `sioInfo` | `sioInfo(): Dict` | SIO 芯片信息 {ok, chipId, revision, basePort} |
| `sioRawId` | `sioRawId(): Dict` | ★ 2026-11-29 诊断：{ok, chipId, revision} —— 白名单外的芯片也会报出探测到的原始 id |
| `sioDrvDiag` | `sioDrvDiag(): Dict` | ★ 2026-11-29 诊断：RwDrv 装载到哪一步 {stage, sysErr} |
| `boardTempNameId` | `boardTempNameId(int index): int` | ★ 2026-11-29 诊断：温度通道名编号（1=PECI_0 2=CPUTIN 3=SYSTIN 4..7=AUXTIN0..3；0=未知） |
| `sioModelId` | `sioModelId(): int` | ★ 2026-11-29：SIO 型号编号（0=未知；对照见 hw_native.sio_model_id 注释） |
| `voltCount` | `voltCount(): int` | ★ 2026-11-29：电压通道 |
| `volt` | `volt(int index): float` | 第 index 路电压值（伏）；读不到 -1 |
| `voltNameId` | `voltNameId(int index): int` | 第 index 路电压通道名编号 |
| `boardTempName` | `boardTempName(int index): string` | ★ 2026-11-30：**主板级通道名**（LHM 板级表；空串 = 这块板子没这条通道的名字） 同一颗芯片在不同厂商板子上通道含义不同，所以名字只能按板子查表 —— 见 hw_sio_boards.c |
| `sioFanName` | `sioFanName(int index): string` | 第 index 路 SIO 风扇通道名 |
| `voltName` | `voltName(int index): string` | 第 index 路电压通道名（无名字 ⇒ ""） |
| `sioBoardMatch` | `sioBoardMatch(): Dict` | ★ 2026-11-30 诊断：{hit, text} —— 是否命中 LHM 板级表（text 如 "IT8772E @ Gigabyte/Z68XP-UD3R"） |
| `snapshot` | `snapshot(): Dict` | 一次取齐：{cpu, gpu, gpuLoad, disk, board, board2, fan, sioOk, chipId} |
| `okTemp` | `okTemp(float v): bool` | 温度是否算拿到了（> -100） |
| `raw` | `raw(): string` | 原始 JSON 串（失败返回 ""） |
| `flags` | `flags(): int` | 底层采集时使用的标志位 |
| `lib_name` | `lib_name(): string` | 平台子目录路径优先（开发/随源码树运行时走这条，ffi.load 会把相对路径接到模块目录后） 兜底裸文件名（打包后库被复制到 exe 同目录时走这条，子目录前缀会被剥掉） |
| `bare_name` | `bare_name(): string` | 原生库的裸文件名（打包后库在 exe 同目录时用） |
| `lib` | `lib(): hwcore` | 返回已加载的 hw_native 原生库句柄（供直接 FFI 调用） |
| `path` | `path(): string` | 诊断用：实际传给 ffi.load 的库文件名 |
| `info_json` | `info_json(int cap): string` | 静态硬件信息输出为 JSON（cap 为缓冲容量字节，默认 16KB，不足按 -need 重试） |
| `cpu_json` | `cpu_json(int cap): string` | CPU 信息输出为 JSON（cap 缓冲容量） |
| `cpu_temp` | `cpu_temp(): float` | CPU 温度（cpuTemp 的下划线别名）；读不到返回 NO_TEMP |
| `gpu_count` | `gpu_count(): int` | 显卡数量（gpuCount 的下划线别名） |
| `gpu_temp` | `gpu_temp(int index): float` | 第 index 块显卡温度（gpuTemp 别名）；读不到 NO_TEMP |
| `gpu_load` | `gpu_load(int index): int` | 第 index 块显卡负载百分比（gpuLoad 别名） |
| `disk_count` | `disk_count(): int` | 磁盘数量（diskCount 的下划线别名） |
| `disk_temp` | `disk_temp(int index): float` | 第 index 块磁盘温度（diskTemp 别名）；读不到 NO_TEMP |
| `disk_health` | `disk_health(int index): Dict` | 健康度 + 通电小时：返回 {ok: bool, health: int, hours: int} |
| `disk_desc` | `disk_desc(int index): Dict` | ★ 2026-11-30：单块盘身份 {ok, name, bytes, isSsd, bus}（bus: 0=未知 17=NVMe …见 BusType） |
| `cpu_load` | `cpu_load(): int` | ★ 2026-11-29：CPU 总占用（%）；读不到 -1（PDH 需要两次采样，200ms 内的调用返回 -1） |
| `mem_load` | `mem_load(): int` | ★ 2026-11-29：内存占用（%）；读不到 -1（GlobalMemoryStatusEx，瞬时值） |
| `gpu_fan_speed` | `gpu_fan_speed(int index): int` | 显卡风扇转速（NVAPI tach）；桌面风扇请用 sio_fan_speed |
| `board_temp_count` | `board_temp_count(): int` | 主板级温度通道数（boardTempCount 的下划线别名） |
| `board_temp` | `board_temp(int index): float` | 第 index 个主板温度（boardTemp 别名）；读不到 NO_TEMP |
| `sio_volt_count` | `sio_volt_count(): int` | ★ 2026-11-29：电压通道数（EC 家族返回 0） |
| `sio_volt` | `sio_volt(int index): float` | ★ 2026-11-29：第 index 路电压（伏）；读失败返回 -1 |
| `sio_volt_name_id` | `sio_volt_name_id(int index): int` | ★ 2026-11-29：电压通道名编号（EC 家族 1..14；其它厂商 0 = 无名字） |
| `sio_volt_name` | `sio_volt_name(int index): string` | 第 index 路电压通道名（voltName 别名） |
| `sio_temp_name` | `sio_temp_name(int index): string` | 第 index 路温度通道名（boardTempName 的简写别名） |
| `sio_fan_name` | `sio_fan_name(int index): string` | 第 index 路风扇通道名（sioFanName 别名） |
| `sio_board_match` | `sio_board_match(): Dict` | ★ 2026-11-30：诊断 —— 0 = 命中 LHM 板级表；buf 里是 "IT8772E @ Gigabyte/Z68XP-UD3R" |
| `sio_fan_count` | `sio_fan_count(): int` | SIO 风扇通道数（sioFanCount 别名） |
| `sio_fan_speed` | `sio_fan_speed(int index): int` | 第 index 路 SIO 风扇转速（sioFanSpeed 别名，RPM） |
| `sio_info` | `sio_info(): Dict` | SIO 芯片信息：{ok: bool, chipId: int, revision: int, basePort: int} |
| `sio_raw_id` | `sio_raw_id(): Dict` | ok=false ⇒ 两对配置端口都没响应（多半是 RwDrv 没起来，看 sio_drv_diag()） ok=true 且 sio_info() 的 ok=false ⇒ 读到了芯片但**不在白名单**（把 chipId 报给维护者即可加支持） |
| `sio_temp_name_id` | `sio_temp_name_id(int index): int` | ★ 2026-11-29：温度通道名编号（1=PECI_0 2=CPUTIN 3=SYSTIN 4..7=AUXTIN0..3；0=未知） |
| `sio_model_id` | `sio_model_id(): int` | 6=NCT6792D 7=NCT6792DA 8=NCT6793D 9=NCT6795D 10=NCT6796D 11=NCT6796DR 12=NCT6797D 13=NCT6798D 14=NCT6799D 15=NCT6701D 16=NCT6683D 17=NCT6686D 18=NCT6687D） |
| `sio_drv_diag` | `sio_drv_diag(): Dict` | 6=驱动可用但配置口无响应（★ 2026-11-30 新增；补过 LPC 译码窗口之后仍读不到） sysErr: 对应 Win32 错误码（5=拒绝访问 / 577=签名校验失败 / 1058=服务被禁用 / 2=找不到设备） |