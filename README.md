# LenoDocsSrc —— Leno 文档的**唯一所在**

> md 源 + 生成好的 HTML 站点都放这里；代码仓库 `D:\CLeno\Leno` **不再带文档**。

## 目录

```text
LenoDocsSrc/
├── *.md                ← 166 篇文档源（**只改这里**）
├── INDEX.md            ← 历史索引：每篇的「一句话描述 + 状态」（生成器读它取描述）
├── archive/            ← 已归档的源（JIT 等，5 篇）
├── images/             ← 文档图片源（生成时拷进 site/images/）
├── build_html.leno     ← 生成器（纯 Leno + LenoMarkdown，2026-11 起取代 build_html.py）
├── _tpl/               ← 页面骨架与分类表（site_data.leno 是分类唯一事实来源）
├── site/               ← ★ 生成好的 HTML 站点（入口 site/index.html）
│   ├── index.html          ← 门户：两条主路径 + 7 类导航 + 全文搜索（按 / 聚焦）
│   ├── INDEX_raw.html      ← INDEX.md 的原文页
│   ├── <每篇 md 一个>.html
│   ├── archive/            ← 归档页
│   ├── assets/             ← style.css / app.js / search-index.js(≈4.5 MB)
│   └── images/
└── README.md           ← 本文件（生成器会跳过它）
```

## 怎么生成

```bat
cd /d D:\CLeno\LenoDocsSrc
d:\CLeno\Leno\build\leno.exe build_html.leno                     :: 默认输出 ./site
d:\CLeno\Leno\build\leno.exe build_html.leno D:\some\where       :: 或指到别处先检查
```

不需要 Python、也不需要 `markdown` 包：渲染走 Leno 仓的
`build/leno_module/LenoMarkdown`（`_build_vendor/` 是旧 py 版留下的隔离安装目录，已可删）。

> ⚠ `site/` 是**产物**：生成器**先把旧 site 改名备份、成功后再整体换目录**
> （旧 py 版是 `rmtree` 先删后建，中途一崩站点就全没了）。要改内容请改 md，别手改 html
> （手改的内容下次生成就没了，且搜索索引与正文会不一致）。

## 加 / 改一篇文档

1. **改**：直接改 `*.md`，跑一次生成即可。
2. **加**：在根目录（或 `archive/`）放 `.md` 即可 —— 生成器按 `_tpl/site_data.leno` 里的
   分类表自动归类；要到 `INDEX.md` 补一行「一句话描述 + 状态」让门户卡片有说明。
   新文档默认落进第 ⑦ 类（性能 · 排查 · 历史），要进前几类就在 `site_data.leno` 里加文件名规则。

生成完如果要让代码仓库那边有更新，只需 `cd D:\CLeno\Leno && git status` 看有没有
需要跟着改的（正常情况下**没有**——文档不在代码仓库里）。

## 硬性规定：每个模块必须写 MD API 文档（2026-12-13 起）

新增/改动模块时，**导出函数必须先写文档再算完成**。口径：

1. **每个 `export func` 都要有一条记录**，二选一：
   - 逐函数标题：`#### \`函数名(参数)\`` + 说明 / 参数 / 返回 / 示例；
   - 或在模块文档的「API」表里一行：`| \`函数名(参数)\` | 签名 | 说明 |`。
2. 参数要写**名字、类型、默认值、必填**；返回写**类型与失败语义**（抛错 / `Result` / `null`）。
3. 文件位置：内置模块 `module_<模块>.md`，扩展模块 `扩展模块/Leno<模块>.md`
   （`import 名 ` HTTP`` 那一行决定索引里的模块名）。
4. 改了代码就要同步改文档，然后重建索引：

```bat
build\leno.exe tools\api_docs_check.leno      :: 覆盖检查：哪些导出还没文档（exit 1 = 有缺口）
build\leno.exe tools\api_index.leno           :: 重建 docs.db（API 检索页的数据源）
```

`tools/api_docs_check.leno` 只判「有没有记录」，不判参数写没写全 —— 后者靠评审。
当前基线（2026-12-13 首跑）：**1811 个导出 / 562 个已记（31%）**，缺口集中在
`LenoSDL3 443`、`LenoWeb 229`、`LenoHw 95`、`LenoWin32 86`、`LenoCrypto 80`、
`LenoImage 51`、`LenoHTTP 46`、`LenoSys 41`、`LenoQR 32`；功能模块（`LenoSqlite` 等）
按模块逐个补齐，**不追求一次补完，但新写的不许再缺**。

> 为什么定成硬规定：`docs.db` 只索引 Markdown —— 文档没写的函数，API 检索页永远搜不到，
> 于是"模块能跑但没人知道怎么调"。这条不是文档洁癖，是可发现性问题。

## 约定（都是踩过的坑）

- **页面文件名 = md 名**（`module_regexs.md` → `site/module_regexs.html`）。
  别改名，代码注释里有几百处 `LenoDocsSrc/site/xxx.html` 引用。
- 门户是 `index.html`、原始索引页是 `INDEX_raw.html`。
  **别把后者叫 `INDEX.html`**：Windows 文件名不区分大小写，两者会互相覆盖
  （实测只剩一个，而且"查看原始索引全文"链接指回自己）。
- **分类在 `_tpl/site_data.leno`**（8 类，⑥⑦ 首页默认折叠）；
  `INDEX.md` 的一~八节是 2026-10-02 旧分组，只用来取每篇的描述/状态，**不再是首页分类**。
  别把两者混淆；要调首页分类改 `site_data.leno`，不要改 `INDEX.md` 的 `## 一、…` 标题。
- **文档不物理移动**：原有 md 的路径被 Leno 代码仓按名引用，移动会断引用。
  归类只在生成器里做，文件名与路径保持不变。
- **扩展模块文档是同步副本**：`扩展模块/*.md` 来自 `Leno/build/leno_module/<模块>/README.md`，
  由 `import_module_docs.leno` 复制并改写链接。源 README 改了要重跑：
  ```bat
  d:\CLeno\Leno\build\leno.exe import_module_docs.leno    :: 同步扩展模块 README
  d:\CLeno\Leno\build\leno.exe build_html.leno           :: 再生成站点
  ```
  总览页 `扩展模块/_总览.md` 手工维护，不会被同步脚本覆盖。无 README 的 3 个模块
  （Hack / Sys / Win32）只在总览表里列出。注意**包名 ≠ import 名**（`LenoFS` → `"FS"`、
  `LenoSqlite` → `"sqlite3"`、`LenoHack` → `"GameHelper"`、`LenoWeb` → 四入口）。
- 同步脚本还会把 `LenoSDL3/docs/` 里的 `SDL3常用API与易踩坑速查.md`、`SDL3控件优化清单.md`
  复制成 `扩展模块/LenoSDL3_*.md`（归到「05 GUI·平台」分类，不是扩展模块）。
  控件实战教程 `LenoSDL3_控件实战教程.md` 是手写的，取自 Aria 与 examples 的真实用法，不会被覆盖。
- 文档里引用**模块自带**的文档（`build/leno_module/*/docs/*.md`）要写 `.md`，
  它们没有被转到站点里。
- 引用别的文档写 `LenoDocsSrc/site/<名字>.html`（这是代码仓库里统一的写法）。
- **搜索索引 ≈4.5 MB**（2026-12：166 篇 → 4563 KB）：每次生成都会整份变，所以它是一个"大文件"。如果要托管到静态站点，
  建议后续改成按需加载（现在为了 `file://` 直接双击可用，才用 `script src` 内联全量）。

## 社区与论坛（服务端）

同一份代码既是静态文档站，也是社区论坛：`lenodocs.leno` 起 LenoHTTP 服务，
静态页走 `site/`，`/forum`、`/resources`、`/me`、`/admin` 等动态路由走 `server/`。
依赖只有 Leno 自带模块（HTTP / Sqlite / Markdown / FS / Crypto），**没有第三方包**。

```text
server/
├── site_config.leno   ← 环境变量与路径唯一事实来源（data/ storage/ backups/ 都在它这里定）
├── db.leno            ← 建表 + 迁移（SCHEMA_VERSION，逐版迁移、每版一个事务、迁移前自动备份）
├── auth.leno          ← 会话 / CSRF / 角色 / 限流 / 安全事件流
├── accounts.leno      ← 注册登录、个人中心、签到、邀请、通知中心
├── forum.leno         ← 论坛：列表 / 详情 / 发帖 / 回复 / 编辑 / 点赞 / 举报 / 版主操作 / RSS
├── comments.leno      ← 资源评论与举报（论坛讨论不叠加评论层）
├── admin.leno         ← 后台：审核、举报、用户（禁言/封禁）、板块、邀请码、审计、备份
├── views.leno         ← 页面骨架与真实状态码（403/404 不再一律 200）
├── media.leno         ← 站内图片与附件（只认生成的形状，防目录穿越）
├── icons.leno         ← 内联 SVG 图标表（40 个 24×24 描边图标 + 10 枚等级勋章，按需注入）
├── resources.leno     ← 资源中心（官方包 + 用户投稿）
├── global_search.leno ← 全站搜索（文档 / 论坛 / 用户）
├── docs_search.leno   ← 文档搜索索引
└── maintenance.leno   ← create-admin / backup 等运维命令
```

启动与常用命令：

```bat
d:\CLeno\Leno\build\leno.exe lenodocs.leno                 :: 默认 8080，可按 端口 主机 线程数 覆盖
d:\CLeno\Leno\build\leno.exe lenodocs.leno 8123 0.0.0.0 4  :: 端口、监听地址、worker 数
echo 密码 | d:\CLeno\Leno\build\leno.exe lenodocs.leno create-admin root
d:\CLeno\Leno\build\leno.exe lenodocs.leno create-admin admin 密码   :: 也可把密码作为第二个参数（无人值守部署用）
d:\CLeno\Leno\build\leno.exe lenodocs.leno delete-user 用户名 -purge    :: 删号并删内容（不加 -purge 时，有内容会拒绝）
d:\CLeno\Leno\build\leno.exe lenodocs.leno delete-user 用户名 -reassign 新作者 :: 保内容、只删账号
d:\CLeno\Leno\build\leno.exe lenodocs.leno backup          :: 在线备份（VACUUM INTO + integrity_check）
```

环境变量（都有默认值，一般不用设）：`COMMUNITY_DB`、`DOCS_DATA_DIR`、`DOCS_STORAGE_DIR`、
`DOCS_BACKUP_DIR`、`DOCS_PUBLIC_ORIGIN`、`DOCS_PRODUCTION`、`DOCS_COOKIE_SECURE`、
`DOCS_TRUST_PROXY`、`DOCS_TRUSTED_IP_HEADER`。

测试：

```bat
pwsh -NoProfile -ExecutionPolicy Bypass -File tests\e2e_community.ps1   :: 端到端 233 项
pwsh -NoProfile -ExecutionPolicy Bypass -File tests\ops_drill.ps1       :: 备份恢复 + 多线程并发
```

> ⚠ 写 e2e 时的两个实测坑：① `curl.exe` 发中文表单会按 ANSI 码页（GBK）编码，入库成 `B6CB…`
> 字节、页面显示 `???`，中文必须自己拼 UTF-8 multipart；② PowerShell 7.6 在上一请求是
> multipart 之后，会把 multipart 的 `Content-Type`（连旧 boundary）带到下一个 urlencoded 请求上，
> 服务端按 multipart 解析 ⇒ 表单全空 ⇒ 所有写操作 CSRF 失败。所以 `Post-Form` 必须显式给
> `-ContentType 'application/x-www-form-urlencoded'`。

## 版本控制建议

```bat
git init
echo _build_vendor/ > .gitignore
git add -A && git commit -m "docs: 从 Leno 仓库拆出（md 源 + site 成品）"
```

`site/` 建议一起提交：这样只 clone 这个仓库就能直接双击 `site/index.html` 阅读，
不需要装 Python 与 markdown。
