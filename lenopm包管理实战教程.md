# lenopm 包管理实战教程（从零到发布与安装）

> **新旧变化（2026-12-20）**：旧的 `leno --install`（`git clone` 仓库 / 复制本地目录到缓存）已移除。
> 新的包管理由**用 Leno 写的 `lenopm` 客户端** + **官网注册表接口 `/api/pm/*`** 组成：
> 注册表负责搜索、版本列表、归档下载与权限，`lenopm` 负责打包、校验、安装与依赖解析。
>
> 本文是一份**从注册登录 → 创建包 → 发布多版本 → 搜索安装 → 项目依赖 → 撤回卸载 → 本地私有注册表**的完整实战教程，
> 命令均可直接复制。字段与规则速查见 [`包管理与安装使用指南.md`](包管理与安装使用指南.md)，CLI 全部选项见文末速查表。

## 0. 你需要准备什么

| 东西 | 说明 |
| --- | --- |
| `leno.exe` | Leno 编译器/运行器（假定已在 PATH；没有就写完整路径，如 `D:\CLeno\Leno\build\leno.exe`） |
| `lenopm.exe` | 包管理 CLI 单文件版，和 `leno.exe` 放在同一目录即可直接执行 `lenopm`；源码在独立目录/仓库 `lenopm`（入口 `lenopm.leno` + `lib/*.leno`，纯 Leno 实现） |
| 网络 | 能访问官网注册表 `https://s4.v100.vip:19416`（或你自己的本地注册表） |
| 官网账号 | 在官网注册一个账号（发布包需要登录；搜索/安装不需要登录） |

> 下文命令直接使用 `lenopm ...`（单文件 `lenopm.exe` 已与 `leno.exe` 同目录并在 PATH 中）。
> 若从源码运行，用 `leno lenopm\lenopm.leno ...` 等价替代；重新打包单文件：
> `cd lenopm && leno -p --onefile lenopm.leno`，产物是 `dist\lenopm.exe`，复制到 `leno.exe` 同目录即可。
> 官网已有账号可直接 `login`；没有的话打开 <https://s4.v100.vip:19416/register> 注册。

`lenopm` 的整体结构：

```text
lenopm CLI（lenopm.leno + lib/*.leno，纯 Leno；单文件 lenopm.exe 与 leno.exe 同目录）
   │  HTTP JSON / multipart / 下载 tar.gz
   ▼
官网服务端（LenoDocsSrc/server/pm.leno，路由 /api/pm/*）
   │  SQLite（pm_packages / pm_versions）+ storage/pm/<包名>/<版本>.tar.gz
   ▼
安装缓存：~/.leno/pkgs/<包名>/（leno 的 import 搜索路径直接扫描这里）
```

先确认客户端能跑、服务可达：

```bat
lenopm --version
lenopm ping
```

预期输出：

```text
lenopm 0.1.0
OK  https://s4.v100.vip:19416  service=leno-pm  version=1
```

---

## 1. 登录与账号状态

### 1.1 登录

```bat
lenopm login alice
```

会提示 `Password: ` 输入密码（不回显保护由终端决定；也可以把密码写在第二个参数里，或用环境变量 `LENO_PM_PASSWORD` 避免交互）。

```bat
:: 方式二：密码走环境变量（适合脚本/CI）
set LENO_PM_PASSWORD=你的密码
lenopm login alice

:: 方式三：密码作为参数（注意命令历史里会留下）
lenopm login alice 你的密码
```

登录成功后：

- token 保存在 `<LENO_HOME>\pm_auth.json`（默认 `%USERPROFILE%\.leno\pm_auth.json`，**按注册表地址分别保存**）
- 服务端 token 有效期 30 天；退出登录或服务端吊销后失效
- 登录态只在 `publish` / `yank` / `whoami` / `logout` 时需要，`search` / `info` / `install` 是公开接口

查看当前登录身份：

```bat
lenopm whoami
```

```text
alice (role=user, id=2) @ https://s4.v100.vip:19416
```

退出登录（会请求服务端吊销当前 token，并清除本地记录）：

```bat
lenopm logout
```

> 本地测试注册表与官网的 token 互不影响：它们分别以 `http://127.0.0.1:8095`、`https://s4.v100.vip:19416` 为键存进同一个 `pm_auth.json`。

---

## 2. 创建你的第一个包

### 2.1 生成骨架

```bat
leno --init hello-pkg
cd hello-pkg
```

`--init` 保留不变，会生成 `leno.toml`、`lib/hello-pkg.leno`、`src/main.leno`、`test/smoke.leno`、`examples/`、`native/`、`AGENTS.md`。

打开 `leno.toml`，发布相关的字段是这些：

```toml
[package]
name = "hello-pkg"          # 包名：2–64 位小写字母/数字/_/-，首字符字母或数字
version = "0.1.0"           # 版本：major.minor.patch，可带 -pre/+build
description = "A Leno package"
authors = ""
license = "Apache-2.0"
leno_version = ">=0.1.0"

[dependencies]              # 依赖的其他注册表包（可选）

[modules]
root = "lib"
```

### 2.2 写模块代码

把 `lib/hello-pkg.leno` 改成：

```leno
export var VERSION = "0.1.0"

export func greet(string who): string {
    return "Hello, " + who + "!"
}

export func add(int a, int b): int {
    return a + b
}

// 没有 export = 模块私有
func helper(): string { return "internal" }
```

先自检（不产出文件，只做解析 + 语义检查）：

```bat
leno --check lib/hello-pkg.leno
```

```text
编译检查通过: lib\hello-pkg.leno（未产出 .lenb）
```

---

## 3. 发布第一个版本

仍在包目录 `hello-pkg\` 下：

```bat
lenopm publish
```

实际流程：读取当前目录 `leno.toml` → 把目录打成 `tar.gz`（跳过 `.git`/`.lenocache`/`dist`/`build`/`node_modules` 等）→ 上传到 `/api/pm/publish`。

预期输出：

```text
打包 hello-pkg@0.1.0 ...
  归档 351 字节，2 个文件
上传到 https://s4.v100.vip:19416 ...
发布成功：hello-pkg@0.1.0
  sha256=...  size=351
```

规则先记住三条：

1. **谁先发布某个包名，谁就是所有者**；之后只有所有者或管理员能给它发新版本（其他人发布返回 403）。
2. **已发布版本不可覆盖**：同一个包同一个版本号再发布返回 409，必须改 `version`。
3. 服务端会校验包名、版本号、归档大小（默认 4MB 上限）、gzip 魔数，并计算 sha256 入库；归档存放在服务端 `storage/pm/<包名>/<版本>.tar.gz`。

### 3.1 发一个新版本

改 `leno.toml` 的 `version = "0.2.0"`，同时给 `lib/hello-pkg.leno` 加点内容：

```leno
export var VERSION = "0.2.0"

export func greet(string who): string {
    return "Hello, " + who + "!"
}

export func add(int a, int b): int { return a + b }
export func mul(int a, int b): int { return a * b }
```

再发布一次：

```bat
lenopm publish
```

```text
发布成功：hello-pkg@0.2.0
```

如果你不改版本号直接重发，会得到明确拒绝：

```text
发布失败：版本已存在，不能覆盖：hello-pkg@0.2.0
```

---

## 4. 搜索与查看包

```bat
lenopm search hello
```

```text
名称        最新版本   描述
----        --------   ----
hello-pkg   0.2.0      A Leno package

共 1 个包
```

不带关键词（`search`）会列出注册表里的全部包（默认最多 50 条）。

查看详情与所有版本：

```bat
lenopm info hello-pkg
```

```text
hello-pkg 0.2.0
A Leno package
作者/所有者：alice  许可证：Apache-2.0  下载：0

版本：
  0.2.0  2026-12-20 21:00
    size=351  sha256=...
  0.1.0  2026-12-20 20:58
    size=344  sha256=...
```

`info` 会列出每个版本的大小、sha256、发布时间与描述；被撤回的版本标记 `[已撤回]`。

### 4.1 官网包页面与下载量（2026-12-31 新增）

官网也可以直接浏览包、看下载量：

- **包广场 `/packages`**：搜索包名/描述，可切换排序（最近更新 / 按下载量 / 按名称）；每项显示最新版本、作者、总下载次数、更新时间。
- **包详情 `/packages/<包名>`**：描述、作者、许可证、更新时间，安装命令（`lenopm install <包名>`），总下载 / 今日 / 近 7 天，以及全部版本（版本号、大小、各版本下载量、发布时间、`已撤回` 标记）。
- **我的包 `/me/packages`**（登录后）：只列出你发布的包，以及每个包和各版本的**总下载 / 今日 / 近 7 天**；用户主页 `/u/<id>` 也会公开显示"发布的包"。
- **接口**：`GET /api/pm/mine`（`Authorization: Bearer <token>`，也接受网页登录 Cookie）返回
  `{ok, user_id, username, role, packages:[{name, updated_at, download_count, today_downloads, week_downloads, versions:[{version, yanked, download_count, today_downloads, week_downloads, ...}]}]}`；
  `/api/pm/search` 与 `/api/pm/packages/<name>` 也带 `download_count` / `today_downloads` / `week_downloads`，`/api/pm/search?sort=downloads` 可按下载量排序。

**下载量怎么算**：

- 只有 `GET` 下载归档才计数（`HEAD` 探测不计）；
- 能识别客户端 IP 时（反代开启信任并带 `X-Forwarded-For`），**同 IP + 包 + 版本 + 同一天只记 1 次**，自己反复 `install` 不会把数字刷上去；看不到客户端 IP 时不去重（避免反代后全站被压成每天 1 次）；
- 每次计数同时写入按天统计（今日 / 近 7 天）；2026-12-31 之前的历史计数只计入总量（`download_count`）。

---

## 5. 安装并在代码里使用

### 5.1 安装

```bat
lenopm install hello-pkg
```

```text
正在安装 hello-pkg ...
已安装 hello-pkg@0.2.0 → C:/Users/<你>/.leno/pkgs/hello-pkg
```

安装做了什么：

1. 查询 `/api/pm/packages/hello-pkg`，在**未撤回**版本里选满足条件的最高版本（不写版本 = 任意版本）；
2. 下载 `/api/pm/download/hello-pkg/0.2.0` 的 tar.gz 字节；
3. 计算 sha256 与注册表元数据比对，不一致直接失败；
4. 安全解包到 `~/.leno/pkgs/hello-pkg.installing/`（拒绝 `..`、绝对路径、盘符、反斜杠等非法条目）；
5. 校验包内 `leno.toml` 存在且 `name` 一致；
6. 写入 `.lenopm.json`（版本、sha256、来源注册表、安装时间）；
7. 先装完该包的 `[dependencies]`（见第 6 节），全部成功后才替换正式目录；依赖失败会清理临时目录，**不会留下半装包**。

查看已安装列表：

```bat
lenopm list
```

```text
名称        版本    注册表
----        ----    ------
hello-pkg   0.2.0   https://s4.v100.vip:19416
```

### 5.2 在程序里 import

Leno 运行时的模块搜索路径会扫描 `~/.leno/pkgs/<包名>/lib/`，所以新建一个使用方脚本即可直接导入。

新建 `use_demo\main.leno`：

```leno
import "hello-pkg" as hello_pkg

main() {
    print(hello_pkg.greet("Leno") + "\n")
    print("1 + 2 = " + _str(hello_pkg.add(1, 2)) + "\n")
}
```

运行：

```bat
leno use_demo\main.leno
```

```text
Hello, Leno!
1 + 2 = 3
```

> 包名含连字符（如 `hello-pkg`）时，模块别名必须是合法标识符 ⇒ 用 `import "hello-pkg" as hello_pkg`，
> 之后写 `hello_pkg.greet(...)`。包名本身全小写+下划线（如 `hello_pkg`）时可直接 `import "hello_pkg"` 后使用。

### 5.3 安装指定版本 / 升级

```bat
:: 精确安装 0.1.0（覆盖本地当前版本）
lenopm install hello-pkg@0.1.0
lenopm list

:: 再切回最新可用版本
lenopm install hello-pkg
```

本地缓存按包名只保留**一个**版本：`~/.leno/pkgs/hello-pkg/`。需要换版本就重新 `install <包名>@<版本>`。

---

## 6. 依赖其他包：`[dependencies]` 与 `leno.lock`

### 6.1 创建依赖方包

```bat
leno --init hello-app
cd hello-app
```

改 `hello-app\leno.toml`：

```toml
[package]
name = "hello-app"
version = "0.1.0"
description = "Demo app depending on hello-pkg"
license = "Apache-2.0"

[dependencies]
hello-pkg = ">=0.2.0"

[modules]
root = "lib"
```

改 `lib/hello-app.leno`：

```leno
import "hello-pkg" as hello_pkg

export func compute(int x): int {
    return hello_pkg.mul(x, 10)
}

export func label(): string {
    return "hello-app + " + hello_pkg.greet("world")
}
```

自检并发布：

```bat
leno --check lib/hello-app.leno
lenopm publish
```

### 6.2 项目里一键安装依赖

新建任意项目目录，放一个 `leno.toml`：

```toml
[package]
name = "my-project"
version = "0.1.0"

[dependencies]
hello-app = ">=0.1.0"
```

在该目录下运行：

```bat
lenopm install
```

实际过程：读取 `./leno.toml` 的 `[dependencies]` → 对每个依赖按版本约束选最高未撤回版本 → 下载安装 → 读包内 `leno.toml` 的 `[dependencies]` **递归安装传递依赖** → 写 `leno.lock`。

输出示例：

```text
从 leno.toml 解析到 1 个依赖
  [安装] hello-app >=0.1.0 ...
  [完成] hello-app@0.1.0
完成：共 2 个包，已写入 leno.lock
```

生成的 `leno.lock`（与 C 层 `lockfile_parse` 格式兼容）：

```toml
# Leno lock file - auto-generated, do not edit
[lock]
leno_version = "0.1.0"

[[packages]]
name = "hello-app"
version = "0.1.0"
source = "registry:https://s4.v100.vip:19416"
sha256 = "..."

[[packages]]
name = "hello-pkg"
version = "0.2.0"
source = "registry:https://s4.v100.vip:19416"
sha256 = "..."
```

两个容易踩的点：

- **已安装且满足约束的依赖会被跳过**（不会自动升级）；要升级就先 `lenopm install <包名>`（显式安装会重新下载并替换）。
- `[dependency-sources]`（旧的 Git 源配置）**不再使用**；依赖只从注册表解析，版本约束写在 `[dependencies]` 里即可。

### 6.3 版本约束写法

| 写法 | 含义 |
| --- | --- |
| `"*"` 或 `""` | 任意版本（取最高未撤回） |
| `"1.2.3"` 或 `"=1.2.3"` | 精确版本 |
| `"~1.2.3"` | `>=1.2.3` 且 `<1.3.0` |
| `">=1.2.3"` | 最低版本 |
| `">=1.0.0, <2.0.0"` | 范围（下界 `>=`/精确，上界 `<`/`<=`） |

> 不支持 `^`、单独的 `>`、`<=` 作为唯一约束；写了不认识的约束会导致找不到匹配版本。

---

## 7. 撤回版本与卸载

### 7.1 撤回（yank）

```bat
lenopm yank hello-pkg@0.1.0
```

- 只有包所有者或管理员可以撤回（否则 403）；
- 撤回是幂等标记：`info` 里显示 `[已撤回]`，下载接口返回 410，安装时的版本选择跳过它；
- 撤回后注册表会自动重算 `latest_version`（取剩余未撤回版本中语义化版本最高者）；
- 目前没有 unyank 命令，撤回前想清楚（发布新版本是正常做法）。

验证撤回效果：

```bat
lenopm info hello-pkg
lenopm install hello-pkg@0.1.0
```

```text
安装失败：找不到满足条件的版本：hello-pkg@0.1.0
```

### 7.2 卸载

```bat
lenopm uninstall hello-pkg
```

只会删除本地缓存目录 `~/.leno/pkgs/hello-pkg`，不会影响注册表上的已发布内容。

---

## 8. 进阶：本地/私有注册表

官网注册表默认地址是 `https://s4.v100.vip:19416`。想在本地调试、或在团队内网自建，直接用 `LenoDocsSrc` 的官网服务即可——`/api/pm/*` 路由已经集成在 `lenodocs.leno` 里。

### 8.1 本地起服务（临时库）

在 `D:\CLeno\LenoDocsSrc` 下（PowerShell 示例；cmd 用 `set` 等价）：

```powershell
$env:COMMUNITY_DB = 'D:\CLeno\LenoDocsSrc\data\_pm_local.db'
$env:DOCS_STORAGE_DIR = 'D:\CLeno\LenoDocsSrc\data\_pm_local_storage'
$env:DOCS_BACKUP_DIR = 'D:\CLeno\LenoDocsSrc\data\_pm_local_backups'
$env:DOCS_DATA_DIR = 'D:\CLeno\LenoDocsSrc\data\_pm_local_data'
$env:DOCS_COOKIE_SECURE = '0'
```

创建一个本地管理员（也可以起服务后在浏览器 `/register` 注册）：

```powershell
& d:\CLeno\Leno\build\leno.exe lenodocs.leno create-admin admin 'LocalPass12345!'
```

启动服务：

```powershell
& d:\CLeno\Leno\build\leno.exe lenodocs.leno 8095 127.0.0.1 2
```

另开一个终端验证：

```bat
lenopm ping --registry http://127.0.0.1:8095
lenopm login admin LocalPass12345! --registry http://127.0.0.1:8095
lenopm publish D:\path\to\hello-pkg --registry http://127.0.0.1:8095
lenopm install hello-pkg --registry http://127.0.0.1:8095
```

也可以用环境变量省掉每次都写 `--registry`：

```bat
set LENO_PM_REGISTRY=http://127.0.0.1:8095
lenopm ping
lenopm search
```

优先级：`--registry <URL>` / `--registry=<URL>` > 环境变量 `LENO_PM_REGISTRY` > `<LENO_HOME>\pm_config.json` 的 `registry` 字段 > 默认官网地址。

### 8.2 隔离缓存：`LENO_HOME`

`LENO_HOME` 决定 `lenopm` 的本地根目录（默认 `%USERPROFILE%\.leno` / `$HOME/.leno`）：

```text
<LENO_HOME>/pkgs/<包名>/        已安装的包
<LENO_HOME>/pm_auth.json        各注册表的登录 token
<LENO_HOME>/pm_config.json      CLI 配置（可选 {"registry": "..."}）
<LENO_HOME>/tmp/                发布打包的临时归档
```

⚠ 注意：`leno.exe` 运行时的全局包搜索路径固定是 **`%USERPROFILE%\.leno\pkgs\`**（Windows）或 **`$HOME/.leno/pkgs/`**（Linux）。如果为了测试改了小写：把 `LENO_HOME` 指到别处，还要让运行时的 home 指向同一处，否则 `lenopm install` 装好了但 `leno main.leno` 找不到包。例如：

```bat
set LENO_HOME=D:\tmp\leno-user\.leno
set USERPROFILE=D:\tmp\leno-user
```

### 8.3 注册表 API 一览（服务端 `LenoDocsSrc/server/pm.leno`）

| 方法 | 路径 | 鉴权 | 说明 |
| --- | --- | --- | --- |
| GET | `/api/pm/ping` | 否 | 服务探测 |
| GET | `/api/pm/search?q=&limit=` | 否 | 按名称/描述搜索（`LIKE`，`%`/`_` 已转义） |
| GET | `/api/pm/packages` | 否 | 同 search |
| GET | `/api/pm/packages/:name` | 否 | 包详情 + 全部版本 |
| GET | `/api/pm/packages/:name/:version` | 否 | 指定版本详情 |
| GET | `/api/pm/download/:name/:version` | 否 | 下载 tar.gz（撤回版本 410） |
| POST | `/api/pm/login` | 否 | `{username, password}` → `{token}` |
| POST | `/api/pm/logout` | Bearer | 吊销当前 token |
| GET | `/api/pm/whoami` | Bearer | 当前用户 |
| POST | `/api/pm/publish` | Bearer | multipart：`archive` 文件 + 元数据字段 |
| POST | `/api/pm/yank` | Bearer | `{name, version}` 撤回版本 |

数据库：`community.db` 的 `pm_packages` / `pm_versions` 表（迁移 v8，服务启动自动迁移并先备份）。
归档文件：`storage/pm/<包名>/<版本>.tar.gz`。

---

## 9. 从旧 `leno --install` 迁移

旧的 Git 仓库安装方式已从 C 层删除，`leno --install` 现在只会打印迁移提示并返回 64。对应关系：

| 旧用法 | 新用法 |
| --- | --- |
| `leno --install my-pkg`（本地目录复制到缓存） | `lenopm publish` 发布到注册表，再 `lenopm install my-pkg` |
| `leno --install gitee:user/my-pkg` | 把仓库里的包用 `publish` 发布一次（包所有者），之后任何人 `install my-pkg` |
| `leno --install`（按 `leno.toml` 的 `[dependencies]` + `[dependency-sources]`） | `lenopm install`（按 `[dependencies]` 版本约束从注册表安装并写 `leno.lock`） |
| 重复 `--install` 覆盖同名包 | 发布新版本（版本号不可重复）；本地用 `install <包名>` 升级，或用 `install <包名>@<版本>` 切版本 |
| `[dependency-sources]` 配 Git 源 | 不再需要；删掉即可，依赖只写 `[dependencies]` |
| `leno --init my-pkg` | 保留不变 |

---

## 10. 常见报错与排查

| 现象 | 原因 / 处理 |
| --- | --- |
| `错误: --install 已移除...` | 用 `lenopm install ...` 替代（见第 9 节） |
| `包名不合法（2–64 位小写字母/数字/_/-...）` | 包名只能小写字母/数字/`_`/`-`，且首字符是字母或数字 |
| `版本号不合法（需为 major.minor.patch...）` | 改成 `0.1.0` 这样的三段数字（可带 `-pre`/`+build`） |
| `该包由其他用户所有...` | 包名被占用或不是你的包：换包名，或让所有者发新版本 |
| `版本已存在，不能覆盖` | 改 `leno.toml` 的 `version` 后重新 `publish` |
| `未登录或 token 无效，请先运行 lenopm login` | token 过期/被吊销/换了注册表地址：重新 `login`（登录按注册表地址分别保存） |
| `找不到满足条件的版本` | 用 `info <包名>` 看可用版本；确认约束写法（第 6.3 节）且目标版本没被撤回 |
| `install` 后不是最新版本 | 已安装且满足约束的依赖会被跳过；显式运行 `lenopm install <包名>` 强制更新 |
| `校验和不匹配` | 下载内容与注册表记录不一致（网络/文件被改），重试；持续失败联系注册表管理员 |
| `归档超过允许大小` / 413 | 服务端默认单包上限 4MB（可调到 8MB）：清理 `build/`、`dist/`、大文件后重发 |
| 已更新包但程序还跑旧代码 | 删掉项目目录的 `.lenocache\` 再运行，强制重新编译入口与模块 |
| 装好了但 `import` 找不到包 | 是否改了 `LENO_HOME`（见 8.2）；确认包目录下有 `lib/<包名>.leno` 且用 `list` 能看到 |
| 想连本地注册表 | 加 `--registry http://127.0.0.1:8095` 或设 `LENO_PM_REGISTRY`；登录也要用同一个地址 |

---

## 11. 命令 / 选项 / 环境变量速查

**命令**（完整用法见 `lenopm --help`）：

```text
ping                              探测注册表服务
login <用户名> [密码]             登录并保存 token
logout                            退出登录（吊销 token）
whoami                            查看当前登录用户
search <关键词...>                搜索包
info <包名>                       查看包详情与所有版本
install <包名>[@版本]             安装指定包（含传递依赖）
install                           按 ./leno.toml 的 [dependencies] 安装并写 leno.lock
publish [目录]                    打包并发布当前目录（或指定目录）的包
yank <包名>@<版本>                撤回已发布版本
uninstall <包名>                  从全局缓存删除
list                              列出已安装的包
```

**选项**（可写在任意位置）：

| 选项 | 说明 |
| --- | --- |
| `--registry <URL>` / `--registry=<URL>` | 指定注册表地址 |
| `--token <TOKEN>` / `--token=<TOKEN>` | 临时指定 token（不读本地登录态） |
| `-h, --help` | 显示帮助 |
| `-v, --version` | 显示 `lenopm` 版本 |

**环境变量**：

| 变量 | 作用 |
| --- | --- |
| `LENO_PM_REGISTRY` | 默认注册表地址 |
| `LENO_PM_PASSWORD` | `login` 省略密码参数时使用 |
| `LENO_HOME` | 本地配置/缓存根目录（默认 `%USERPROFILE%\.leno` 或 `$HOME/.leno`） |

---

## 12. 自己练一遍（建议顺序）

1. 注册官网账号 → `login` → `whoami`
2. `leno --init demo-lib` → 写 `lib/demo-lib.leno` → `publish` 0.1.0 → 改 0.2.0 再发
3. `search demo` / `info demo-lib`
4. `install demo-lib` → 写一个 `main.leno` 用 `import "demo-lib" as demo_lib` 调它的函数
5. 建 `demo-app`，在 `leno.toml` 写 `[dependencies] demo-lib = ">=0.2.0"`，发布 `demo-app`
6. 新目录写 `leno.toml` 依赖 `demo-app`，运行 `lenopm install`，检查生成的 `leno.lock`
7. `yank demo-lib@0.1.0` → `info` 看 `[已撤回]` → `install demo-lib@0.1.0` 应失败
8. `uninstall demo-lib` / `list` 确认缓存变化
9. 用第 8 节起一个本地注册表，重复第 2~4 步（全程加 `--registry http://127.0.0.1:8095`）

完成这一遍，你就掌握了 Leno 包管理的全部日常用法。更偏"字段定义 / 目录结构 / 设计约束"的参考请转到
[`包管理与安装使用指南.md`](包管理与安装使用指南.md)。
