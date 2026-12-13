> 📦 **扩展模块**（非语言内置标准库）· 包名 `LenoMusic` · import 名 "Music"
> 源 README：`Leno/build/leno_module/LenoMusic/README.md`（本页是同步副本，改请改源）

# LenoMusic / lib 目录说明

| 文件 | 作用 |
|---|---|
| `Music.leno` | 模块入口（对外 API） |
| `music_core.leno` | clib 声明、常量、`find_dll()` 选库逻辑 |
| `win/` `linux/` | 各平台的 miniaudio 动态库 |

## 库按平台分目录（2026-11-19 起）

```text
win/miniaudio.dll        Windows 64 位（src/build_dll.bat 产出）
linux/miniaudio.so       Linux 桌面（src/build_so.sh 产出）
```

原来是平铺在 `lib/` 下。改成子目录是为了和 `LenoSqlite` / `LenoQR` / `LenoWeb` / `LenoSDL3`
统一，也为将来可能带的 Android 产物（miniaudio 在 Android 上走 AAudio/OpenSL，
且要按 ABI 各一份）留位置。

`music_core.leno` 的 `find_dll()` 逐级降级：

- 每个候选根目录下先试 **平台子目录**（`win/miniaudio.dll`），再试 **裸文件名**（`miniaudio.dll`）
- 候选根目录：`~/.leno/pkgs/LenoMusic/lib` → CWD → `lib/` → `../../lib/` → 入口脚本目录及其 `../../lib/`

## 怎么重编

```bat
cd src
build_dll.bat            :: Windows → ..\lib\win\miniaudio.dll
```

```bash
cd src
./build_so.sh            # Linux → ../lib/linux/miniaudio.so
```

`src/` 里**只放源码**（`miniaudio.h` / `miniaudio_dll.c` / 两个构建脚本）。
构建产物不再同时往 `src/` 和 `lib/` 各放一份 —— 那 1.6MB 的重复副本已于 2026-11-19 移出版本库。

## 注意

- 换库后跑一次 `build\leno.exe build\leno_module\run_all_tests.leno --only LenoMusic`
  （要用**编译器**跑，不是 VM）。注意现有用例只覆盖 `music_tag` 的纯字节读写，
  **不加载 miniaudio**；要验库是否真能加载，跑一句 `Music.getVersion()` 看返回值是否 > 0。
- `leno.toml` 的 `[native-libs.miniaudio]` 只声明 `win` / `linux`。macOS 不列键：
  `lib/linux` 里那个 `.so` 是 Linux ELF，macOS dlopen 必失败，写上去只会让
  "文件不存在就报错"的检查变成假通过。

## API 总表（2026-12-13 由 tools/api_docs_gen.leno 从源码补记）

> 签名直接取自 `LenoMusic/lib/*.leno` 的 `export func`（含默认值/可空/泛型）；
> 说明按源码实际语义补齐（含返回与失败语义）。要改细节直接改本表。

| 函数 | 签名 | 说明 |
|---|---|---|
| `init` | `init(string dll): bool` | 核心：加载 miniaudio 原生库 dll 并初始化引擎，成功返回 true（dll 路径可为空走默认查找） |
| `uninit` | `uninit()` | 关闭引擎并释放原生库资源（进程收尾用） |
| `getVersion` | `getVersion(): int` | 返回 miniaudio 库版本号 |
| `hasVorbis` | `hasVorbis(): bool` | 当前构建是否支持 Vorbis/Ogg 解码 |
| `createSound` | `createSound(string p): Sound` | 播放器：从文件路径 p 创建一个 Sound（可 play/stop/seek） |
| `createEngine` | `createEngine(): Engine` | 创建一个音频引擎实例（管理播放与混音） |
| `quickPlay` | `quickPlay(string p, int sec): bool` | 便捷播放：播放文件 p 的前 sec 秒（sec≤0 播放整段），成功返回 true |
| `createSfx` | `createSfx(string p, int n, float v): Sfx` | ==================== SFX (音效池) ==================== 预建多实例轮转，避免连续触发同一音效被吞。详见 music_sfx.leno |
| `createSpectrum` | `createSpectrum(string p, int nBands = 32, int fftSize = 2048): Spectrum` | ==================== Spectrum（频谱可视化：每帧 update(getPosition())，取 0~1 柱高）==================== 详见 music_spectrum.leno 顶部说明（旁路解码 + 自写 FFT，不打扰播放线程） |
| `createDecoder` | `createDecoder(string p): Decoder` | Decoder：从文件 p 创建解码器（可逐帧读 PCM） |
| `getInfo` | `getInfo(string p)` | 读取音频文件 p 的信息（时长/采样率/声道等） |
| `readTag` | `readTag(string p): TagInfo` | · 支持 MP3(ID3v2.3) / FLAC(VorbisComment+PICTURE)；其它格式：read 返回 ok=false、write 返回原因 · FLAC 有 padding 时**原地只改头部**（55MB 文件 0ms）；没有则整文件重写并顺手留 16KB padding |
| `writeTag` | `writeTag(string p, string title, string artist, string coverPath, string lyricText): string` | 写标签：返回 "" = 成功，否则是给用户看的原因 |
| `createWaveform` | `createWaveform(int f, int c, int s, int t, float a, float fr): Waveform` | Generator：生成波形（频率 f/声道 c/采样率 s/类型 t/振幅 a/...），返回 Waveform |
| `createNoise` | `createNoise(int f, int c, int t, int s, float a): Noise` | 生成噪声源（频率 f/声道 c/类型 t/采样率 s/振幅 a），返回 Noise |
| `createLPF` | `createLPF(int f, int c, int s, float cf, int o): LPF` | Filter：创建低通滤波器（f/c/s 为音频参数，cf 截止频率，o 阶数） |
| `createHPF` | `createHPF(int f, int c, int s, float cf, int o): HPF` | 创建高通滤波器（参数同 createLPF：cf 截止频率、o 阶数） |
| `rel_path` | `rel_path(): string` | （本包目前只有 win/linux 两份产物，android/ 目录留给将来 —— 没有就不列 toml 键。） 导出：诊断用（和 LenoQR 的 lib_name() 一个用途 —— 打印"到底会去哪儿找库"） |
| `bare_name` | `bare_name(): string` | 裸文件名：打包后库被复制到 **exe 同目录**（package_install.c 的 collector_add 只取 basename，子目录前缀会被剥掉）⇒ 那种场景下没有平台子目录可拼，只能按纯名字找。 |
| `lib` | `lib(): miniaudio` | 返回已加载的 miniaudio 原生库句柄（供直接 FFI 调用） |
| `write_tag` | `write_tag(string path, string title, string artist, string coverPath, string lyricText): string` | ==================== 对外入口 ==================== 写标签：返回 "" = 成功；否则是给用户看的原因 |
| `read_tag` | `read_tag(string path): TagInfo` | 读标签：认不出的格式返回 ok = false（上层据此决定"跳过/提示" ✓） |