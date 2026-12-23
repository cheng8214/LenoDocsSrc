# 案例：CacheSweep —— 缓存清理工具

![CacheSweep 运行时主界面](../images/案例/cachesweep-1-main.png)

> 本机实际运行截图（`dist/CacheSweep.exe`，扫描结果为空时的主界面）。

> 本地仓库：`D:\LenoCode\CacheSweep`（5 个 `.leno` / `.ui` 文件 / 1,291 行）
> 包名：`CacheSweep 0.1.0`

## 它是什么

清理 Leno 工程里的编译产物与单文件缓存：递归扫描目录下的 `.lenb` 与 `.lenocache` 文件夹，也能扫描单文件 exe 解包后留下的释放缓存，表格勾选后 4 线程并行删除。

## 规模

| 项 | 数值 |
|---|---|
| 源码与界面文件 | **5** |
| 代码行 | **1,291** |
| 主要文件 | `main.leno`（660 行，扫描/清理逻辑）、`ui/main.ui`（487 行，界面布局）、`ui/overlays/confirm.ui`（68 行，确认浮层） |
| 依赖 | `LenoSDL3 >=0.1.0` |

## 怎么跑

```bat
D:\CLeno\Leno\build\leno.exe main.leno
```

## 打包

```bat
D:\CLeno\Leno\build\leno.exe -p --onefile main.leno
```

## 值得借鉴的几点

- **布局与行为分家**：界面全在 `ui/main.ui`，`main.leno` 只管扫描/清理状态机。
- **异步不卡界面**：扫描/删除走 `threads` + `Channel`，主线程 50ms 轮询回信更新进度。
- **危险操作有二次确认**：清理前弹 `ui/overlays/confirm.ui` 浮层，不直接删。
