# modules 模块 —— 运行期动态加载模块包（`.lenm`）

2026-12-30 新增。把「加载一个已编译模块包 → 初始化 → 按名字调导出函数」开放给脚本：
用于插件、热更新（如 LenoMusic 音源包）等**编译期不知道导出名**的场景。

```leno
import modules
```

## 生成模块包（编译器侧）

```text
leno -m path/to/module.leno
```

- 与 `import` 走同一条模块编译路径（模块模式语义分析 + `codegen_module`），依赖模块递归内联进同一个包；
- 输出 `<module>.lenm`，文件头为 `LENM` + 版本三元组（包格式 / 字节码/序列化版本 / 模块 ABI），
  后接一个完整 `ObjModule` 序列化体（globals / exports / native_imports / init_chunk / export_mappings）；
- 包内模块的 `source_path` 自动加 `bundle://<id>/` 命名空间，避免与宿主同名模块/类型冲突；
- **旧 `.lenm` 与运行时版本不一致时会拒载**（fail-closed），升级 LenoLang 后需重新 `-m`。

## API 总表

| 方法 | 签名 | 说明 |
|---|---|---|
| `modules.load_bytes(data)` | `(string) -> any` | 从内存字节反序列化模块包并初始化，返回模块句柄。**必须在主线程调用**（见下方约束） |
| `modules.load_file(path)` | `(string) -> any` | 从磁盘 `.lenm` 文件加载并初始化，返回模块句柄。**必须在主线程调用** |
| `modules.verify(data)` | `(string) -> bool` | 只校验格式/版本/字节码，不注册进 `loaded_modules`、不执行初始化 |
| `modules.call(mod, name, args)` | `(any, string, Array[any]) -> any` | 调用导出函数；成功返回其返回值，失败抛错（可 `try/catch`）；可在工作线程调用 |
| `modules.get(mod, name)` | `(any, string) -> any` | 读导出常量/变量/函数值；不存在给 `null` |
| `modules.has(mod, name)` | `(any, string) -> bool` | 是否导出且值非空（会确保模块已初始化） |
| `modules.exports(mod)` | `(any) -> Array[string]` | 导出名列表（已初始化后的非空导出） |
| `modules.abi()` | `() -> int` | 当前运行时的模块 ABI 版本（`LENO_MODULE_ABI_VERSION`，当前 1） |

## 约束与语义

- **加载/初始化只能在主线程**：模块 `init_chunk` 走 `vm_run_chunk`（内部使用全局 VM）。
  加载完成后，`modules.call` 可在任意线程调用（模块函数/全局按 Leno 既有共享口径工作）。
- **模块句柄不要经 `threads.start` 参数传递**（跨线程值白名单不含 `OBJ_MODULE`）；
  需要跨线程使用时把句柄存进某个**模块级全局**（模块全局各线程共享），线程内经 getter 读取。
- **缓存**：同一份字节按 FNV-1a 64 哈希缓存，重复 `load_bytes`/`load_file` 返回同一个已初始化模块
  （模块级状态不会重置）。
- **同名类型隔离**：模块包内的 struct/enum/face/cstruct 若与宿主同名，两份**共存**（不覆盖宿主、
  不报跨模块同名冲突）；运行期类型查找按 `owner` 限定优先，各用各的定义。
- **异常**：`load_*` 遇到坏包/版本不符/ABI 不符抛错；`call` 调未导出项或函数内部抛错均正常冒泡，
  可被 `try/catch` 捕获，捕获后 VM 状态正常。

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
struct / 模块全局 / 工作线程调用 / 未导出项报错）。
