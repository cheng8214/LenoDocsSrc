> 📦 **扩展模块**（非语言内置标准库）· 包名 `LenoResult` · import 名 "Result"
> 源 README：`Leno/build/leno_module/LenoResult/README.md`（本页是同步副本，改请改源）

# LenoResult —— `Result[T]` / `Option[T]`（统一错误与空值契约，P2）

纯 Leno，无原生库。19 个导出：2 个泛型类型、2 个枚举相关、5 个构造、3 个组合、2 个严格解析、1 个码名转换。

```leno
import "Result" as res
use res.(Result, Option)
```

## 为什么是它（问题定义）

评估报告 §4.5.1 统计：标准库与四个项目里并存 **8 种错误表达**（`Dict{ok,err}` / `bool` /
`int -1` / typed `Result` struct / `error` 字段 / `throw` / `Result[T]` / `Response.ok()`）与
**4 类空值哨兵**（`null` / `""` / `0` / `[]`）。代价不是难看，是**无法判断**：

```leno
// 修前：NULL 和 0 完全一样
int n = stmt.column_int(3)     // NULL ⇒ 0，值就是 0 也是 0

// 修后：失败/缺值有各自的形态，判断依据只有一处
Result[int] r = res.parseInt(stmt.column_text(3))
```

## 三条规则

| 场景 | 用 |
|---|---|
| 可能失败的操作（IO / 网络 / 解析 / DB） | `Result[T]` —— `ok` / `code` / `msg` / `val` |
| 可能"没有值"但不算失败 | `Option[T]` —— `some` / `val` |
| 函数内部临时判空 | 继续用 `T?`（便宜；**跨模块边界**才换 Option） |

## 用法

```leno
Result[int] a = res.ok(42)
if a.isOk() { print(_str(a.val)) }

Result[int] b = res.parseInt("12a")            // PARSE: 不是整数（含非数字字符）：12a
print(b.errText())                              // "PARSE: 不是整数…"
print(_str(b.orElse(0)))                        // 默认值必须**显式**给（这就是不吃"静默 0"的关键）

// 组合：失败短路，code/msg 一路带过去
Result[string] s = res.mapResult(a, func(int v) { return _str(v) })
Result[int] c = res.flatMap(a, func(int v) { return res.ok(v + 1) })

// T 只在返回类型里出现 ⇒ 调用点写 [T]
Result[int] e = res.err[int](res.ErrCode.NOT_FOUND, "没有这一行")
Option[string] o = res.none[string]()
```

## 错误码

`ErrCode`：`OK / INVALID_ARG / NOT_FOUND / PARSE / IO / NET / DB / AUTH / CONFLICT / UNSUPPORTED / INTERNAL`。
码只回答"哪一类"，具体原因放 `msg`；`codeName(code)` 用于日志与响应体。

## 严格解析

`parseInt` / `parseFloat` 是**严格**的：不 trim、不认 `nan/inf`、不认全角、不认十六进制。
要宽松就在调用点 `strings.trim(s)` —— 别把宽松塞进解析器里。

`parseFloat` 还拒绝**语法合法但溢出 double** 的输入（如 `"1e999"` 会变成 `+inf`）——
与编译器拒绝超范围浮点字面量、`jsons.encode` 拒写 `inf/nan` 同一口径；
下溢成 `0.0` 的输入（如 `"1e-999"`）仍视为有限值放行。

| 输入 | `parseInt` | `parseFloat` |
|---|---|---|
| `"42"` / `"-7"` / `"+7"` / `"007"` | 42 / -7 / 7 / 7 | 42.0 / -7.0 / 7.0 / 7.0 |
| `"1.5"` | ❌ PARSE | 1.5 |
| `".5"` / `"1e3"` / `"2E-2"` | ❌ | 0.5 / 1000.0 / 0.02 |
| `" 12"` / `"12a"` / `"１２"` / `""` | ❌ | ❌ |

## 测试

```bat
build\leno.exe build\leno_module\LenoResult\test\test_result.leno
build\leno.exe build\leno_module\run_all_tests.leno --only LenoResult
```

## API 总表（2026-12-13 由 tools/api_docs_gen.leno 从源码补记）

> 签名直接取自 `LenoResult/lib/*.leno` 的 `export func`（含默认值/可空/泛型）；
> 说明按源码实际语义补齐（含返回与失败语义）。要改细节直接改本表。

| 函数 | 签名 | 说明 |
|---|---|---|
| `codeName` | `codeName(int code): string` | 错误码 → 名字（日志/HTTP 响应体里用；'"ERR_" + 数字' 那种没人看得懂） |
| `ok[T]` | `ok[T](T v): Result[T]` | ==================== 构造 ==================== T 能从实参推出来时直接写 'res.ok(42)'；推不出来（T 只在返回类型里）时写 'res.err[int](...)' |
| `err[T]` | `err[T](int code, string msg): Result[T]` | 构造失败 Result：指定错误码 code 与说明 msg（T 推不出来时写 err[int](...)） |
| `errText[T]` | `errText[T](string msg): Result[T]` | 最常见的一种失败：有话说、分类就是 INTERNAL 或者调用方懒得分类 |
| `some[T]` | `some[T](T v): Option[T]` | 构造"有值"的 Option，值为 v |
| `none[T]` | `none[T](): Option[T]` | 构造"无值"的 Option（空） |
| `mapResult[T, U]` | `mapResult[T, U](Result[T] r, func(T): U f): Result[U]` | 组合（失败短路，code/msg 一路带过去）：成功时对值套 f，失败原样传 |
| `flatMap[T, U]` | `flatMap[T, U](Result[T] r, func(T): Result[U] f): Result[U]` | 链式调用：'f' 自己也返回 Result；第一个失败就停，后面的 f 不会被调用 |
| `mapOption[T, U]` | `mapOption[T, U](Option[T] o, func(T): U f): Option[U]` | 有值时对值套 f 再包回 Option；无值则原样返回 none |
| `parseInt` | `parseInt(string s): Result[int]` | 把字符串解析为整数：成功 ok(v)，失败返回带原因的 Result.Err（不抛异常） |
| `parseFloat` | `parseFloat(string s): Result[float]` | 把字符串解析为浮点数，失败返回 Result.Err（不抛异常） |