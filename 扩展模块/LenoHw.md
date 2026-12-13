# LenoHw（硬件信息与传感器，import 名 `Hw`）

> 2026-12-13：这份文档原先**不存在**，API 检索里整个模块搜不到。现在先由
> `tools/api_docs_gen.leno` 从 `lib/*.leno` 抽签名成表（参数/默认值均为源码原文），
> 采集口径与平台差异待人工补写。

## 定位

读取本机硬件配置与实时传感器（温度 / 风扇 / CPU / 内存），数据来自 `hwcore` 原生库的真实采集。

## API 总表（2026-12-13 由 tools/api_docs_gen.leno 从源码补记）

> 签名直接取自 `LenoHw/lib/*.leno` 的 `export func`（含默认值/可空/泛型），
> 说明取函数上方注释；**没有注释的留空，未编造语义**。人工补细节时直接改本表。

| 函数 | 签名 | 说明 |
|---|---|---|
| `available` | `available(): bool` | ==================== 库状态 ==================== |
| `libPath` | `libPath(): string` |  |
| `libName` | `libName(): string` |  |
| `version` | `version(): int` | 0x0700 = 7.0 |
| `shutdown` | `shutdown(): int` | 停止并删除本次自动装载的驱动服务（WinRing0 / RwDrv） |
| `NO_TEMP` | `NO_TEMP(): float` | "不可用"温度哨兵值（-1000.0） |
| `staticInfo` | `staticInfo(): Dict` | ==================== 静态信息 ==================== |
| `rawJson` | `rawJson(): string` |  |
| `machine` | `machine(): string` |  |
| `osName` | `osName(): string` |  |
| `cpu` | `cpu(): string` |  |
| `cpuLine` | `cpuLine(): string` |  |
| `memory` | `memory(): string` |  |
| `memDevices` | `memDevices(): Array` |  |
| `memLine` | `memLine(): string` |  |
| `gpu` | `gpu(): string` |  |
| `board` | `board(): string` |  |
| `bios` | `bios(): string` |  |
| `monitorInfo` | `monitorInfo(): string` |  |
| `disk` | `disk(): string` |  |
| `net` | `net(): string` |  |
| `audio` | `audio(): string` |  |
| `warnings` | `warnings(): string` |  |
| `summary` | `summary(): Array` | [[名称, 值], ...] 八行，直接喂界面表格 |
| `usedMs` | `usedMs(): int` |  |
| `cpuTemp` | `cpuTemp(): float` | ==================== 传感器（每硬件一个） ==================== |
| `cpuJson` | `cpuJson(): string` |  |
| `gpuCount` | `gpuCount(): int` |  |
| `gpuTemp` | `gpuTemp(int index): float` |  |
| `gpuLoad` | `gpuLoad(int index): int` |  |
| `gpuFanSpeed` | `gpuFanSpeed(int index): int` |  |
| `diskCount` | `diskCount(): int` |  |
| `diskTemp` | `diskTemp(int index): float` |  |
| `diskHealth` | `diskHealth(int index): Dict` |  |
| `diskDesc` | `diskDesc(int index): Dict` | ★ 2026-11-30：单块盘身份 {ok, name, bytes, isSsd, bus} |
| `cpuLoad` | `cpuLoad(): int` | ★ 2026-11-29：CPU 总占用 / 内存占用（%）；读不到 -1 |
| `memLoad` | `memLoad(): int` |  |
| `battery` | `battery(): Dict` | ★ 2026-11-29：电池 {ok, percent, ac}；无电池 ok=false |
| `platform` | `platform(): int` | ★ 2026-11-29：平台编号（0=Windows 1=Linux 2=macOS 3=其它） |
| `boardTempCount` | `boardTempCount(): int` |  |
| `boardTemp` | `boardTemp(int index): float` |  |
| `boardTemps` | `boardTemps(): Array` |  |
| `sioFanCount` | `sioFanCount(): int` |  |
| `sioFanSpeed` | `sioFanSpeed(int index): int` |  |
| `firstFanSpeed` | `firstFanSpeed(): int` |  |
| `sioInfo` | `sioInfo(): Dict` |  |
| `sioRawId` | `sioRawId(): Dict` | ★ 2026-11-29 诊断：{ok, chipId, revision} —— 白名单外的芯片也会报出探测到的原始 id |
| `sioDrvDiag` | `sioDrvDiag(): Dict` | ★ 2026-11-29 诊断：RwDrv 装载到哪一步 {stage, sysErr} |
| `boardTempNameId` | `boardTempNameId(int index): int` | ★ 2026-11-29 诊断：温度通道名编号（1=PECI_0 2=CPUTIN 3=SYSTIN 4..7=AUXTIN0..3；0=未知） |
| `sioModelId` | `sioModelId(): int` | ★ 2026-11-29：SIO 型号编号（0=未知；对照见 hw_native.sio_model_id 注释） |
| `voltCount` | `voltCount(): int` | ★ 2026-11-29：电压通道 |
| `volt` | `volt(int index): float` |  |
| `voltNameId` | `voltNameId(int index): int` |  |
| `boardTempName` | `boardTempName(int index): string` | ★ 2026-11-30：**主板级通道名**（LHM 板级表；空串 = 这块板子没这条通道的名字） 同一颗芯片在不同厂商板子上通道含义不同，所以名字只能按板子查表 —— 见 hw_sio_boards.c |
| `sioFanName` | `sioFanName(int index): string` |  |
| `voltName` | `voltName(int index): string` |  |
| `sioBoardMatch` | `sioBoardMatch(): Dict` | ★ 2026-11-30 诊断：{hit, text} —— 是否命中 LHM 板级表（text 如 "IT8772E @ Gigabyte/Z68XP-UD3R"） |
| `snapshot` | `snapshot(): Dict` | 一次取齐：{cpu, gpu, gpuLoad, disk, board, board2, fan, sioOk, chipId} |
| `okTemp` | `okTemp(float v): bool` | 温度是否算拿到了（> -100） |
| `raw` | `raw(): string` | 原始 JSON 串（失败返回 ""） |
| `flags` | `flags(): int` |  |
| `lib_name` | `lib_name(): string` | 平台子目录路径优先（开发/随源码树运行时走这条，ffi.load 会把相对路径接到模块目录后） 兜底裸文件名（打包后库被复制到 exe 同目录时走这条，子目录前缀会被剥掉） |
| `bare_name` | `bare_name(): string` |  |
| `lib` | `lib(): hwcore` |  |
| `path` | `path(): string` | 诊断用：实际传给 ffi.load 的库文件名 |
| `info_json` | `info_json(int cap): string` | ==================== JSON 输出 ==================== cap 默认 16KB（本机全量 JSON 约 1.1KB，留足余量）；不足时按 -need 重试一次 |
| `cpu_json` | `cpu_json(int cap): string` |  |
| `cpu_temp` | `cpu_temp(): float` | ==================== 传感器薄包装 ==================== |
| `gpu_count` | `gpu_count(): int` |  |
| `gpu_temp` | `gpu_temp(int index): float` |  |
| `gpu_load` | `gpu_load(int index): int` |  |
| `disk_count` | `disk_count(): int` |  |
| `disk_temp` | `disk_temp(int index): float` |  |
| `disk_health` | `disk_health(int index): Dict` | 健康度 + 通电小时：返回 {ok: bool, health: int, hours: int} |
| `disk_desc` | `disk_desc(int index): Dict` | ★ 2026-11-30：单块盘身份 {ok, name, bytes, isSsd, bus}（bus: 0=未知 17=NVMe …见 BusType） |
| `cpu_load` | `cpu_load(): int` | ★ 2026-11-29：CPU 总占用（%）；读不到 -1（PDH 需要两次采样，200ms 内的调用返回 -1） |
| `mem_load` | `mem_load(): int` | ★ 2026-11-29：内存占用（%）；读不到 -1（GlobalMemoryStatusEx，瞬时值） |
| `gpu_fan_speed` | `gpu_fan_speed(int index): int` | 显卡风扇转速（NVAPI tach）；桌面风扇请用 sio_fan_speed |
| `board_temp_count` | `board_temp_count(): int` |  |
| `board_temp` | `board_temp(int index): float` |  |
| `sio_volt_count` | `sio_volt_count(): int` | ★ 2026-11-29：电压通道数（EC 家族返回 0） |
| `sio_volt` | `sio_volt(int index): float` | ★ 2026-11-29：第 index 路电压（伏）；读失败返回 -1 |
| `sio_volt_name_id` | `sio_volt_name_id(int index): int` | ★ 2026-11-29：电压通道名编号（EC 家族 1..14；其它厂商 0 = 无名字） |
| `sio_volt_name` | `sio_volt_name(int index): string` |  |
| `sio_temp_name` | `sio_temp_name(int index): string` |  |
| `sio_fan_name` | `sio_fan_name(int index): string` |  |
| `sio_board_match` | `sio_board_match(): Dict` | ★ 2026-11-30：诊断 —— 0 = 命中 LHM 板级表；buf 里是 "IT8772E @ Gigabyte/Z68XP-UD3R" |
| `sio_fan_count` | `sio_fan_count(): int` |  |
| `sio_fan_speed` | `sio_fan_speed(int index): int` |  |
| `sio_info` | `sio_info(): Dict` | SIO 芯片信息：{ok: bool, chipId: int, revision: int, basePort: int} |
| `sio_raw_id` | `sio_raw_id(): Dict` | ok=false ⇒ 两对配置端口都没响应（多半是 RwDrv 没起来，看 sio_drv_diag()） ok=true 且 sio_info() 的 ok=false ⇒ 读到了芯片但**不在白名单**（把 chipId 报给维护者即可加支持） |
| `sio_temp_name_id` | `sio_temp_name_id(int index): int` | ★ 2026-11-29：温度通道名编号（1=PECI_0 2=CPUTIN 3=SYSTIN 4..7=AUXTIN0..3；0=未知） |
| `sio_model_id` | `sio_model_id(): int` | 6=NCT6792D 7=NCT6792DA 8=NCT6793D 9=NCT6795D 10=NCT6796D 11=NCT6796DR 12=NCT6797D 13=NCT6798D 14=NCT6799D 15=NCT6701D 16=NCT6683D 17=NCT6686D 18=NCT6687D） |
| `sio_drv_diag` | `sio_drv_diag(): Dict` | 6=驱动可用但配置口无响应（★ 2026-11-30 新增；补过 LPC 译码窗口之后仍读不到） sysErr: 对应 Win32 错误码（5=拒绝访问 / 577=签名校验失败 / 1058=服务被禁用 / 2=找不到设备） |