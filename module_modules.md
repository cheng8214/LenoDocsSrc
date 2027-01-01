# modules 模块 —— 运行期动态加载模块包（`.lenm`）

2026-12-30 新增。把「加载一个已编译模块包 → 初始化 → 按名字调导出函数」开放给脚本：
用于插件、热更新（如 LenoMusic 音源包）等**编译期不知道导出名**的场景。

```leno
import modules
```

## 生成模块包（编译器侧）

```text
leno -m path/to/module.leno
leno -m --module-version=1.2.3 path/to/module.leno   # 写入版本号（modules.version 读回）
```

- 与 `import` 走同一条模块编译路径（模块模式语义分析 + `codegen_module`），依赖模块递归内联进同一个包；
- 输出 `<module>.lenm`，文件头为 `LENM` + 版本三元组（包格式 / 字节码/序列化版本 / 模块 ABI）
  + **body 校验和**（v3 起，2027-01-01）+ **版本字符串**（v2 起），后接一个完整 `ObjModule` 序列化体（globals / exports / native_imports / init_chunk / export_mappings）；
- 包内模块的 `source_path` 自动加 `bundle://<id>/` 命名空间，避免与宿主同名模块/类型冲突；
- **旧 `.lenm` 与运行时版本不一致时会拒载**（fail-closed），升级 LenoLang 后需重新 `-m`。
  包格式 v3（2027-01-01）在 header 加了 **8 字节 FNV-1a64 body 校验和**（覆盖版本串 + body 全部字节），
  截断 / 磁盘损坏 / 中间字节翻转的包在 `verify` / 任何加载入口都会被拒
  （报「模块包校验和不符」）—— 压测发现无校验和时这类损坏能被静默接受 ✗。
  包格式 v2（2026-12-31）加了 header 版本字符串 ⇒ **v1 / v2 的 `.lenm` 都需用新编译器重编**（fail-closed）。

## API 总表

| 方法 | 签名 | 说明 |
|---|---|---|
| `modules.load_bytes(data)` | `(string) -> any` | 从内存字节反序列化模块包并初始化，返回模块句柄。**必须在主线程调用**（见下方约束） |
| `modules.load_file(path)` | `(string) -> any` | 从磁盘 `.lenm` 文件加载并初始化，返回模块句柄。**必须在主线程调用** |
| `modules.load_pkg(name, dir, version_req)` | `(string, string, string) -> any` | 在 `dir` 里按 `<name>@<version>.lenm` 挑版本加载（见下方「load_pkg」节）。**必须在主线程调用** |
| `modules.verify(data)` | `(string) -> bool` | 只校验格式/版本/字节码，不注册进 `loaded_modules`、不执行初始化 |
| `modules.call(mod, name, args)` | `(any, string, Array[any]) -> any` | 调用导出函数；成功返回其返回值，失败抛错（可 `try/catch`）；可在工作线程调用。**运行期校验实参数量与标量类型**（见约束） |
| `modules.get(mod, name)` | `(any, string) -> any` | 读导出常量/变量/函数值；不存在给 `null` |
| `modules.has(mod, name)` | `(any, string) -> bool` | 是否导出且值非空（会确保模块已初始化） |
| `modules.exports(mod)` | `(any) -> Array[string]` | 导出名列表（已初始化后的非空导出） |
| `modules.meta(mod)` | `(any) -> Dict[string,any]` | 导出签名 manifest：`{name, version, exports: [签名串…]}`。函数导出形如 `add(int, int): int`，值导出形如 `ANSWER = int`（供 IDE / 静态检查 / 未来 `load_pkg` 用） |
| `modules.version(mod)` | `(any) -> string` | `.lenm` header 里的版本字符串（`-m --module-version=X` 写入）；旧包 / 未传版本给 `""` |
| `modules.unload(mod)` | `(any) -> bool` | 从缓存移除并解除 GC 根引用；之后同字节再 load 会重新反序列化（全新模块、状态重置）。命中返回 `true`，未命中返回 `false`。卸载前会先调用模块的 `_unload()` 钩子（见下） |
| `modules.abi()` | `() -> int` | 当前运行时的模块 ABI 版本（`LENO_MODULE_ABI_VERSION`，当前 1） |

## 约束与语义

- **加载/初始化只能在主线程**：模块 `init_chunk` 走 `vm_run_chunk`（内部使用全局 VM）。
  加载完成后，`modules.call` 可在任意线程调用。
- **实参校验**：`modules.call` 是运行期调用边界（编译期查不到），会对 Leno 函数导出做
  **精确 arity 校验**（实参数量 ≠ 形参数量即抛错）和**标量类型校验**（int/float/bool/string/
  bigint/array/dict；与 `call()` 的隐式转换同口径）。第三参数必须是 `Array[any]`，传 `null`/非数组抛错。
- **线程安全契约**：模块**全局变量**是同一份共享可变状态，`modules.call` 本身不加锁——
  多线程并发调同一个「会写全局变量」的导出存在数据竞争。约定导出函数应是**纯函数或只读全局**；
  确需跨线程共享可变状态，请在模块内自行用 `Atomic` / 锁保护。
- **模块句柄不要经 `threads.start` 参数传递**（跨线程值白名单不含 `OBJ_MODULE`）；
  需要跨线程使用时把句柄存进某个**模块级全局**（模块全局各线程共享），线程内经 getter 读取。
- **缓存**：同一份字节按 FNV-1a 64 哈希缓存，重复 `load_bytes`/`load_file` 返回同一个已初始化模块
  （模块级状态不会重置）。缓存里的模块被 GC 标成根 ⇒ 只要不 `unload`、进程不结束就一直在；
  长驻进程热更新要释放旧版本请显式 `modules.unload(mod)`。
- **同名类型隔离**：模块包内的 struct/enum/face/cstruct 若与宿主同名，两份**共存**（不覆盖宿主、
  不报跨模块同名冲突）；运行期类型查找按 `owner` 限定优先，各用各的定义。
- **异常**：`load_*` 遇到坏包/版本不符/ABI 不符抛错；`call` 调未导出项、实参不匹配或函数内部抛错
  均正常冒泡，可被 `try/catch` 捕获，捕获后 VM 状态正常。
- **签名 manifest 的粒度（`modules.meta`）**：签名里的类型是**顶层 kind**（`int` / `string` / `array` /
  `struct` …），不带聚合细节（如 `Array[int]` 只显示 `array`）——因为运行期 `ObjFunction.param_types /
  return_types` 只存 `TypeKind`，完整类型文本在编译期 AST 侧。要完整类型文本需另存 manifest（见
  `待办与路线图.md` 的「导出接口元数据」待办）。
### 卸载钩子 `_unload`（★ 2027-01-01）

模块导出了 `_unload()` 时，`modules.unload(mod)` 会**先调用它**再做缓存移除：

```leno
// 插件里：清理 listener / 线程 / 临时文件
export func _unload() {
    listener.close()
    files.delete(dirs.join(_tmpdir(), "my_plugin_state.json"))
}
```

- 钩子抛错**不阻断卸载**（异常会被清掉继续）：坏插件的清理失败不能卡死宿主的资源回收；
- 反过来，钩子是同步调用 —— 不要在钩子里做强同步等待（尽快返回）；
- 没导出 `_unload` 的模块行为不变（直接卸载；持有 socket 等资源的靠 GC 终结器兜底）。

- **字节码校验（2026-12-31 起更严）**：每个 chunk 的最后一条指令必须是终止类
  （`return` / `OP_TAIL_CALL` / `OP_THROW` / 无条件跳转 `OP_JMP`、`OP_FIN_GOTO`），
  否则 `verify` / 加载直接拒绝（把末尾 `return` 改掉的损坏包不会再通过校验后在执行时越过
  chunk 末尾）。正常 `-m` 产物不受影响。
- **函数元数据校验（2026-12-31）**：反序列化时校验 `arity ≤ 255`，且 `param_count` /
  `ret_type_count` / `pgn_count` / `pgeneric_count` 与 `arity`、`return_count` 自洽
  （不匹配即拒载）；`has_try` / `is_ctor` / `is_async` 只接受 0/1。防止畸变包让
  `modules.meta`、GC 释放或调用路径按错长度遍历数组（实测 1 字节变异把 arity 改成 14 亿、
  把普通函数标成 async 均被拒）。运行期对非法操作数类型（如移位运算遇到非 int/bigint）
  一律报可捕获的运行期错误而不是崩溃。
- **失败路径安全**：坏包 / 初始化抛错 / 实参不符一律抛可 `try/catch` 的明确错误，
  不崩进程、不污染缓存；模块 `init_chunk` 里的异常正常回传到 `load_*` 调用方的 catch，
  不会越过宿主边界破坏调用方的帧。反序列化中途失败留下的半成品对象会安全交由 GC 回收；
  首次初始化期间模块自身受 GC 根保护（`init` 里的分配触发 GC 不会回收自己）。

## load_pkg：按包名 + 版本在目录里选 `.lenm`

把多个版本命名为 `<name>@<version>.lenm` 放在同一个目录，运行时按版本要求挑一个加载：

```leno
var m = modules.load_pkg("sources", "/path/to/pkgs", "")         // 最新
var m = modules.load_pkg("sources", "/path/to/pkgs", "1.2.3")    // 精确
var m = modules.load_pkg("sources", "/path/to/pkgs", ">=1.2.0")  // 最低
```

- 文件命名 `<name>@<version>.lenm`（如 `sources@1.2.3.lenm`），`version` 取 `@` 与 `.lenm` 之间。
- `version_req`：`""` / `"*"` = 最新；`"1.2.3"` = 精确；`">=1.2.3"` = 不低于。版本比较是**数字点分**
  （`1.10 > 1.9`），预发布后缀（`-alpha`）不参与数值比较。
- 加载后会核对 `modules.meta(mod).name` == 包名、`modules.version(mod)` == 文件名版本，任一不符即抛错
  （fail-closed，防文件名/内容错配）。
- 找不到包 / 无匹配版本 / header 版本与文件名不符，都抛**可 `try/catch` 的明确错误**。
- 版本比较是**数字点分**的，预发布后缀 `-alpha` 不参与数值比较（`1.0-beta == 1.0`）。
  版本串含其它非数字字符时（如文件名 `pkg@1.a.lenm`）按剩余串字典序定序、不再死循环；
  数字段过大时饱和到 1e14（避免溢出）。

## 示例

```leno
import modules
import files

main() {
    // 先编译：leno -m add.leno   （add.leno 里 export func add(int a, int b): int）
    var m = modules.load_file("add.lenm")
    print(modules.call(m, "add", [2, 3]))    // 5
    print(modules.has(m, "add"))             // true
    print(modules.exports(m))                // ["add"]
}
```

回归用例：`assert/test_modules_load.leno`（编译 / verify / 坏包拒绝 / 缓存 / 依赖内联 / 原生模块 /
struct / 模块全局 / 工作线程调用 / 未导出项报错）、`test_modules_gc.leno`（句柄丢弃 + GC 重载 /
20 包不串号 / unload）、`test_modules_isolate.leno`（跨 bundle 同名 struct 隔离 / 反序 / 并发）、
`test_modules_edge.leno`（实参数/类型校验 / 导出 throw 后状态 / init 失败 / 非句柄参数）、
`test_modules_pkg.leno`（load_pkg 版本选择 / 数字序 / 无匹配 / 名/版本不符）、
`test_modules_pkg_stress.leno`（多版本选择 + 100 次缓存命中 + unload 循环）。
