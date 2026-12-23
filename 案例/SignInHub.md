# 案例：SignInHub —— 每日签到中心

![SignInHub 运行时主界面](../images/案例/signinhub-1-main.png)

> 本机实际运行截图（`dist/SignInHub.exe`，主界面概览页）。

> 本地仓库：`D:\LenoCode\SignInHub`（19 个 `.leno` / `.ui` 文件 / 6,815 行）
> 包名：`SignInHub 0.1.0`

## 它是什么

把 **Trae** 与 **WorkBuddy** 两个签到工具合到一个 `.ui` 桌面程序里：统一查看账号状态、一键签到 / 自动签到、查看日志，并合成一个系统托盘图标；账号与历史仍沿用两个原工具的数据目录。

## 规模

| 项 | 数值 |
|---|---|
| 源码与界面文件 | **19** |
| 代码行 | **6,815** |
| 主要文件 | `ui/main.ui`（1,115 行，主界面布局）、`lib/wb/wb_auth.leno`（976 行）、`lib/wb/wb_growth.leno`（757 行）、`main.leno`（572 行，接线/页面切换） |
| 依赖 | `LenoSDL3 >=0.1.1`、`LenoWeb >=1.0.0`、`LenoCrypto >=1.1.0`、`LenoLog`、`LenoResult` |

## 功能

- Trae / WorkBuddy 两套账号状态与概览
- 一键签到、自动签到调度与重试、WorkBuddy 成长中心
- 统一日志视图（按来源筛选、刷新）
- 设置页（关闭到托盘、自动签到、开机自启等）
- 单托盘图标管理两个服务

## 怎么跑

```bat
D:\CLeno\Leno\build\leno.exe main.leno
```

## 打包

```bat
D:\CLeno\Leno\build\leno.exe -p --onefile main.leno
```

## 值得借鉴的几点

- **复用已有内核**：Trae 与 WorkBuddy 的签到核心分别复制到 `lib/trae/`、`lib/wb/`，界面层只做适配，不在一个文件里揉两套协议。
- **`.ui` 承载主界面**：`ui/main.ui` 集中放布局，`main.leno` 只写状态与页面切换。
- **多服务一个托盘**：`app/tray.leno` 把两个服务的托盘入口合并成一个图标。
- **日志独立成视图**：`app/log_view.leno` 只管聚合和筛选日志，不污染动作层。
