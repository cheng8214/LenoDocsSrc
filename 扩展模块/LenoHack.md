# LenoHack（内存/进程工具，import 名 `GameHelper`）

> 2026-12-13：这份文档原先**不存在**，API 检索里整个模块搜不到。现在先由
> `tools/api_docs_gen.leno` 从 `lib/*.leno` 抽签名成表（参数/默认值均为源码原文），
> 使用场景与注意事项待人工补写。

## 定位

面向进程内存读写、按键注入、窗口查找这类"外部程序交互"能力；只在 Windows 上有意义。

## API 总表（2026-12-13 由 tools/api_docs_gen.leno 从源码补记）

> 签名直接取自 `LenoHack/lib/*.leno` 的 `export func`（含默认值/可空/泛型），
> 说明取函数上方注释；**没有注释的留空，未编造语义**。人工补细节时直接改本表。

| 函数 | 签名 | 说明 |
|---|---|---|
| `attach` | `attach(string processName): GameBot` | 附加到进程（按名称） |
| `attachPid` | `attachPid(int pid): GameBot` | 附加到进程（按 PID） |
| `lastError` | `lastError(): int` | 获取最后的系统错误码 (GetLastError) |
| `errorString` | `errorString(int errorCode): string` | 将常见 Windows 错误码转为可读字符串 覆盖外挂开发中最常见的错误码 |
| `lastErrorString` | `lastErrorString(): string` | 获取并格式化最后的系统错误 |
| `loadConfig` | `loadConfig(string path): OffsetConfig` | 加载偏移配置（便捷入口） |
| `keyDown` | `keyDown(int vk): bool` | 按下按键 |
| `keyUp` | `keyUp(int vk): bool` | 释放按键 |
| `keyPress` | `keyPress(int vk): bool` | 按一下按键（按下+释放） 优化: 1 次 SendInput 发送 2 个事件（原子插入），零 malloc |
| `keyPressDelay` | `keyPressDelay(int vk, int delayMs): bool` | 按一下按键并等待间隔（毫秒） 注意: 因为中间有 sleep，不能批量发送，只能分两次 |
| `keyCombo` | `keyCombo(Array[int] keys): bool` | 组合键（如 Ctrl+C: 按下Ctrl → 按下C → 释放C → 释放Ctrl） 优化: 1 次 SendInput 发送 2n 个事件（原子插入），零 malloc |
| `keyRepeat` | `keyRepeat(int vk, int count, int intervalMs): bool` | 连续按键（连按 N 次） |
| `leftClick` | `leftClick(): bool` | 鼠标左键单击 优化: 1 次 SendInput 发送 2 个事件（原子插入），零 malloc |
| `leftDoubleClick` | `leftDoubleClick(): bool` | 鼠标左键双击 |
| `rightClick` | `rightClick(): bool` | 鼠标右键单击 优化: 批量发送 |
| `middleClick` | `middleClick(): bool` | 鼠标中键单击 优化: 批量发送 |
| `leftDown` | `leftDown(): bool` | 鼠标左键按下 |
| `leftUp` | `leftUp(): bool` | 鼠标左键释放 |
| `moveRelative` | `moveRelative(int dx, int dy): bool` | 鼠标相对移动 |
| `moveAbsolute` | `moveAbsolute(int x, int y, int screenW, int screenH): bool` | 鼠标绝对移动（0-65535 范围） screenW/screenH 为屏幕分辨率，x/y 为像素坐标 |
| `mouseWheel` | `mouseWheel(int delta): bool` | 鼠标滚轮滚动 delta: 正值向上滚, 负值向下滚, 通常 ±120 |
| `mouseHWheel` | `mouseHWheel(int delta): bool` | 鼠标水平滚轮 delta: 正值向右滚, 负值向左滚, 通常 ±120 |
| `isKeyDown` | `isKeyDown(int vk): bool` | 检查按键是否按下 |
| `areKeysDown` | `areKeysDown(Array[int] keys): bool` | 检查组合键是否同时按下 |
| `open` | `open(int pid): MemoryHandle` | 打开进程内存句柄（按 PID） |
| `openByPid` | `openByPid(int pid): MemoryHandle` | mem.close() } |