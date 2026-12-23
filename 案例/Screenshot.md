# 案例：Screenshot —— QQ 风格截图工具

![Screenshot 运行时截图](../images/案例/screenshot-1-main.png)

> 本机实际运行截图：`Ctrl+Shift+S` 呼出全屏选区，拖拽框选 LenoCode 目录后弹出标注工具栏。

> 本地仓库：`D:\LenoCode\Screenshot`（4 个 `.leno` / `.ui` 文件 / 2,127 行）
> 包名：`Screenshot 0.1.0`

## 它是什么

一个用 Leno 写的常驻截图小工具：`Ctrl+Shift+S` 呼出全屏选区，自带放大镜与 8 类标注工具，支持撤销/重做、复制到剪贴板与保存；说明框和退出确认框走 `.ui` 布局。

## 规模

| 项 | 数值 |
|---|---|
| 源码与界面文件 | **4** |
| 代码行 | **2,127** |
| 主要文件 | `screenshot_hotkey.leno`（1,634 行，交互/热键/剪贴板）、`screenshot_draw.leno`（337 行，纯绘制）、`ui/intro.ui`、`ui/exit.ui` |
| 依赖 | `LenoSDL3 >=0.1.0` |

## 功能

- 全屏拖拽选区，四角手柄可再调整大小
- 标注工具：箭头、画笔、文字、矩形、椭圆、直线、马赛克、荧光笔
- 6 种颜色、4 档字号、撤销/重做（最多 40 步）
- 复制到剪贴板、保存到桌面；`Ctrl+S` 保存、`Ctrl+C` 复制、`Ctrl+Z/Y` 撤销重做
- Windows 全局热键后台常驻（`Ctrl+Shift+Q` 退出）

## 怎么跑

```bat
D:\CLeno\Leno\build\leno.exe screenshot_hotkey.leno
```

## 打包

```bat
D:\CLeno\Leno\build\leno.exe -p --onefile screenshot_hotkey.leno
```

## 值得借鉴的几点

- **复杂交互自绘**：选区、放大镜、标注画布和浮动工具栏都在 `screenshot_draw.leno` 里自绘，控制精确、不依赖外部控件组合。
- **简单弹窗交给 `.ui`**：启动说明 / 退出确认直接用 `ui/intro.ui`、`ui/exit.ui` 声明式布局。
- **后台常驻**：Windows 侧用 `Win32` 读全局按键并轮询消息，后台运行无控制台。
