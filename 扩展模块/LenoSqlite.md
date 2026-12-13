> 📦 **扩展模块**（非语言内置标准库）· 包名 `LenoSqlite` · import 名 "sqlite3"
> 源 README：`Leno/build/leno_module/LenoSqlite/README.md`（本页是同步副本，改请改源）

# LenoSqlite / lib 目录说明

这个目录里的东西**分两种**：

| 文件 | 作用 |
|---|---|
| `sqlite3.leno` | 模块入口（对外 API：`open` / `queryAll` / `Database` / `Statement`） |
| `sqlite3_core.leno` | clib 声明、常量、`lib()` 选库逻辑 |
| `win/` `linux/` `android/` | 各平台的 SQLite 动态库 |

## API

> 2026-12-13 补齐：此前这份文档只讲「库怎么换、怎么打包」，**一个 API 都没记**，
> 所以 API 检索页里 LenoSqlite 是空的。下面按「模块函数 / Database 方法 / Statement 方法」三块列全。

### 模块函数

| 函数 | 签名 | 说明 |
|---|---|---|
| `lib()` | `() -> sqlite3` | 取 clib 句柄（已按平台选好 dll/so）；加载失败返回 `null` |
| `libversion()` | `() -> string` | SQLite 版本串（如 `3.53.4`） |
| `libversionNumber()` | `() -> int` | 版本号数字（如 `3053004`），做版本门槛判断用它 |
| `initialize()` | `() -> int` | 初始化 SQLite（`sqlite3_initialize`），返回结果码 |
| `shutdown()` | `() -> int` | 反初始化；一般不用，进程退出时自然释放 |
| `errstr(int)` | `(int) -> string` | 结果码 → 固定英文描述（`sqlite3_errstr`） |
| `open(path)` | `(string) -> Database` | 打开/创建（READWRITE｜CREATE）。**失败不抛错**：用 `db.isOk()` 判，原因看 `errmsg()` |
| `openReadonly(path)` | `(string) -> Database` | 只读打开（文件必须已存在）；查备份、查别人的库用这个 |
| `openMemory()` | `() -> Database` | 打开内存库（`:memory:`），测试/临时表用 |
| `quickExec(path, sql)` | `(string, string) -> int` | 打开→执行→关闭，返回结果码；不适合热路径（每次开关库） |
| `queryAll(path, sql)` | `(string, string) -> Array[Dict]` | 打开→查询→关闭。**值不压平**：int/float/string/Ptr(BLOB)/`null` 保留原类型 |
| `integrity_ok(db)` | `(Database) -> bool` | `PRAGMA integrity_check` 是否 `ok` |
| `backup(db, dest)` | `(Database, string) -> bool` | `VACUUM INTO` 在线备份；**dest 必须不存在**，成功后打开备份库再查一次完整性，失败抛错 |

### Database 方法

| 方法 | 说明 |
|---|---|
| `isOk()` / `errmsg()` | 连接是否有效 / 最近一次错误原文 |
| `errcode()` / `extendedErrcode()` | 原生结果码 / 扩展结果码 |
| `open(path)` / `openReadonly(path)` / `close()` | 底层开关连接（一般用模块级 `open()` 即可） |
| `exec(sql)` | 执行 SQL（无参数绑定），返回结果码；DDL 用这个 |
| `execResult(sql)` | 同上但返回 `Result[int]`（成功后 `val` = 受影响行数），失败带 SQLite 原话 —— **新代码用这个** |
| `prepare(sql)` / `prepareResult(sql)` | 预编译语句 → `Statement`（带参数/多行用它） |
| `query(sql)` / `queryWithParams(sql, params)` | 一次拿全部行（`Array[Dict]`），后者带 `?` 绑定 |
| `begin()` / `commit()` / `rollback()` | 显式事务；嵌套/并发场景自己保证成对 |
| `getAutocommit()` | 是否处于自动提交模式（排查"忘了 commit"） |
| `changes()` / `totalChanges()` / `lastInsertRowid()` | 上一条改了几行 / 连接累计 / 刚插入的 rowid |
| `busyTimeout(ms)` | 锁等待上限（默认 0 ⇒ 立刻 `SQLITE_BUSY`；服务端建议 5000） |
| `insert(table, rec)` / `insertMany(table, recs)` | 按 **struct 字段名**生成列名插入（2026-11-24），带类型校验 |
| `getHandle()` | 裸 `sqlite3*`（需要调未封装的 C API 时用） |

### Statement 方法

| 方法 | 说明 |
|---|---|
| `step()` | 执行一步：`ROW` / `DONE` / 错误码 |
| `columnCount()` / `columnName(i)` / `columnDeclType(i)` / `columnType(i)` | 列数与列元信息 |
| `column_int(i)` / `column_int64(i)` / `column_double(i)` / `column_text(i)` / `column_blob(i)` / `column_bytes(i)` | 按类型取值 |
| `column_is_null(i)` / `column_value(i)` | 是否 NULL / 按实际类型取（int/float/string/Ptr/null） |
| `bind` 系列：`bind_int` / `bind_int64` / `bind_double` / `bind_text` / `bind_blob` / `bind_null` | 按位置（1 起）绑定 |
| `bind_int_by_name` / `bind_text_by_name` / `bind_double_by_name` | 按 `:name` 具名绑定 |
| `bind(i, value)` / `bindParameterCount()` | 按值自动判类型绑定 / 参数个数 |
| `reset()` / `clearBindings()` / `finalize()` | 复用语句 / 清绑定 / 释放（必须调，否则泄漏） |
| `forEach(fn)` | 逐行回调（等价 `while step()==ROW`） |
| `getHandle()` / `isOk()` | 裸指针 / 语句是否有效 |

## 库按平台分目录（2026-11-18 起）

```text
win/sqlite3.dll                  Windows 64 位
linux/sqlite3.so                 Linux 桌面（x86_64）
android/arm64-v8a/libsqlite3.so  Android arm64
android/x86_64/libsqlite3.so     Android x86_64（模拟器）
```

原来是平铺在 `lib/` 下，只有两个文件。改成子目录的原因很实际：
**Android 的库必须按 ABI 各带一份**，而平铺目录只能占一个文件名 —— 两份会互相覆盖。
Windows 的 dll 与 Linux 的 so 也本就不同格式，混放只会互相踩。

`sqlite3_core.leno` 的 `lib()` 按 `_os()` 选目录、按 `_arch()` 选 ABI，逐级降级：

- Windows：`win/sqlite3.dll` → `sqlite3.dll`（旧布局）
- Android：`android/<abi>/libsqlite3.so` → `libsqlite3.so`（**APK 里真正生效的那条**）
- 其他 POSIX：`linux/sqlite3.so` → `sqlite3.so` → `libsqlite3.so.0` → `libsqlite3.so`

## 怎么换 SQLite 版本

三个平台的库要一起换，否则会出现"桌面 3.53、设备 3.46"这种版本不一致。

**桌面（Windows / Linux）** —— 下载官方 amalgamation（`sqlite3.c` + `sqlite3.h`）：

```bash
# Linux
gcc -shared -fPIC -O2 -o linux/sqlite3.so sqlite3.c -lpthread -ldl -lm

# Windows（MSYS2 / MinGW-w64）
gcc -shared -O2 -o win/sqlite3.dll sqlite3.c -Wl,--out-implib,libsqlite3.a
```

**Android** —— 用 NDK 交叉编译（`-O2` 之外只关掉用不上的扩展加载，省体积）：

```bash
NDK=/path/to/android-ndk
for ABI in arm64-v8a x86_64; do
  case $ABI in
    arm64-v8a) TRI=aarch64-linux-android ;;
    x86_64)    TRI=x86_64-linux-android  ;;
  esac
  $NDK/toolchains/llvm/prebuilt/*/bin/${TRI}21-clang \
      -shared -fPIC -Os -std=c99 \
      -DSQLITE_OMIT_LOAD_EXTENSION -DSQLITE_THREADSAFE=1 \
      -o android/$ABI/libsqlite3.so sqlite3.c -lm
  $NDK/toolchains/llvm/prebuilt/*/bin/llvm-strip --strip-unneeded android/$ABI/libsqlite3.so
done
```

## Android 打包怎么用

`android/build_android.sh` 会优先读 `lib/android/<abi>/` 打进 APK 的 `lib/<abi>/`，
不需要手工往 `app/jniLibs/` 拷贝。裸文件名 `libsqlite3.so` 是刻意的 —— Android linker
按裸名在自己 lib 目录里找，拼绝对路径反而会被 namespace 拒绝。

系统自带的 `/system/lib64/libsqlite.so` **不能用**：那是另一个库名，而且不在
`public.libraries.txt` 白名单里，`dlopen` 必被拒。

## 注意

- `leno.toml` 的 `[native-libs.sqlite3]` 只声明 `win` / `linux` 两个键。
  Android **不写进去**：一个平台键只能指一个路径，装不下两个 ABI，写了反而会让
  `leno pack` 把某一 ABI 的库复制到 exe 目录。Android 侧一律走 `build_android.sh`。
- 换完库记得跑一次 `leno.exe build/leno_module/run_all_tests.leno`（要用**编译器**跑，
  不是 VM），52 个用例里包含 SQLite 的 NULL 语义、事务回滚、坏 SQL 报错等契约。

## 记录写入：`insert` / `insertMany`（2026-11-24）

`Database` 现在能直接吃**有字段名的记录**（struct）：列名由 `reflect.fields(rec)` 生成，
不用再在调用点手抄列名 / `?` 个数 / bind 序号三处 —— 漏改其中一个就是"值塞进错的列"，
**不报错**，只是数据悄悄错位。

```leno
struct Song {
    int id = 0
    string name = ""
    float dur = 0.0
    bool liked = false
}

var d = sqlite3.open("music.db")
// 列 = 字段名（声明顺序）；id 是自增主键 ⇒ skip 掉
var r = d.insert("song", new Song(name = "晴天", dur = 269.0), ["id"])
if r.isOk() {
    print("rowid=" + _str(r.get()))
} else {
    print("失败：" + r.msg)
}

// 批量：同一个事务，要么全进、要么全不进
Array[any] many = [new Song(name = "七里香"), new Song(name = "稻香")]
var rm = d.insertMany("song", many, ["id"])
```

口径：

- 列名 = 字段名，按**声明顺序**；表名由调用方给（不做转义 —— 别把用户输入拼进来）
- 值走 `bind()` 自动分派 `int` / `float` / `string` / `null`；**`bool` 存 0/1**
- 失败一律 `Result.err` 并带 SQLite 原话（表不存在、列数不匹配可以分开看）
- 返回值：`insert` 给 `lastInsertRowid()`，`insertMany` 给成功条数

> 只适合"手里已经有 struct 记录"的场景（模型直接落库）。如果数据本来就是
> HTTP 请求里的 `Dict`，`db.run(sql, [params])` 那条路更直接 —— 不要为了用它多绕一层。
