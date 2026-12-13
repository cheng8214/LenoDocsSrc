# bytes 模块

二进制缓冲的**定宽读写**与**文本编解码**：一次 native 调用完成一次读/写，越界一律抛错。

```leno
import bytes
```

> **一句话定位**：`_u8/_u16/_u32` 这类 helper 以前在每个解析器里各抄一份（本机实测 4 份拷贝、
> 3 套越界口径：手抄版给 0 / `strings.byte` 给 null / 数组下标抛错）。`bytes` 把它们收成一个
> 标准模块：**载体统一**（`string` 或 `Array[int]`）、**越界统一**（抛错）、
> 而且读原语比"手写内联下标"**快 2.6 倍**（数组下标是 4 次 VM 指令，native 只要 1 次调用）。

---

## 载体：`string` 或 `Array[int]`

所有函数（除 `write_*` / `encode_*`）的第一个参数是"字节缓冲"，两种载体都吃，运行期按类型分派：

| 载体 | 推荐度 | 说明 |
|---|---|---|
| `string` | ✅ 首选 | `files.read` / `ffi.read_bytes` / `ole.stream` 直接产出，**不用再 `to_bytes()`**；每字节占 1 字节内存 |
| `Array[int]` | 兼容 | "边解析边 push"的代码本来就是这个形状；但每字节占 8 字节 Value，大块数据别用它当容器 |

两种载体的读结果完全一致（有断言用例逐条对照），所以迁移时只需要换函数名，不用换容器。

---

## API 总表

| 方法 | 签名 | 说明 |
|---|---|---|
| `bytes.read_u8(x, o)` | `(any, int) -> int` | 无符号 1 字节 |
| `bytes.read_u16(x, o)` | `(any, int) -> int` | 小端 2 字节 |
| `bytes.read_u32(x, o)` | `(any, int) -> int` | 小端 4 字节 |
| `bytes.read_u64(x, o)` | `(any, int) -> int` | 小端 8 字节（> int48 走装箱表示，对外仍是 int） |
| `bytes.read_i16(x, o)` / `i32` / `i64` | `(any, int) -> int` | 有符号，符号扩展 |
| `bytes.read_f32(x, o)` / `f64` | `(any, int) -> float` | IEEE-754，按位模式解 |
| `bytes.read_u16be(x, o)` / `u32be` / `u64be` | `(any, int) -> int` | 大端（网络字节序 / PNG / 部分字体） |
| `bytes.write_u8(out, v)` | `(Array[int], int) -> null` | 追加 1 字节 |
| `bytes.write_u16(out, v)` / `u32` / `u64` | `(Array[int], int) -> null` | 追加小端 2 / 4 / 8 字节 |
| `bytes.write_u16be(out, v)` / `u32be` / `u64be` | `(Array[int], int) -> null` | 追加大端 |
| `bytes.decode_utf16le(x, o, n)` | `(any, int, int) -> string` | UTF-16LE → 文本（`n` = 最多多少字节） |
| `bytes.decode_latin1(x, o, n)` | `(any, int, int) -> string` | 每字节一个码点（`0x80..0xFF` → `U+0080..U+00FF`） |
| `bytes.encode_utf16le(s)` | `(string) -> Array[int]` | 文本 → UTF-16LE 字节（无 BOM、无 NUL 结尾） |
| `bytes.len(x)` | `(any) -> int` | 字节长度（`string` 取**字节数**而非字符数） |
| `bytes.check(x, o, n)` | `(any, int, int) -> bool` | `o` 起 `n` 字节是否都在缓冲内（不抛错） |

---

## 越界口径（本模块最容易踩的一条）

**`read_*` 越界就抛错**，报错里带 `offset` / 需要多少字节 / 缓冲长度：

```leno
bytes.read_u32(buf, 6)   // 只剩 2 字节 ⇒ 抛错：
                         // bytes.read_u32: 偏移越界（offset=6, 需要 4 字节, 缓冲长度 8）
```

这与数组下标 `b[o]` 同口径，也和本项目的总原则一致：**坏数据要报出来，不要静默当成 0**
（"手抄版给 0"会把截断的记录读成幽灵单元格，正是最难查的一类解析 bug）。

要"先判再读"（比如解析可能被截断的记录）用 `check`，一次判定比 `try` / `catch` 便宜得多：

```leno
if bytes.check(buf, off, 10) {
    int rid = bytes.read_u16(buf, off)
    int len = bytes.read_u16(buf, off + 2)
    // …
}
```

`decode_*` 是**例外**，它按**流式**语义：`n` 是"最多多少字节"，超过缓冲剩余长度就按可用的
部分解码（截断的尾部不报错）。`off < 0` / `n < 0` / `off` 超出缓冲长度仍然抛错。

> ⚠ 与 `strings.byte(s, o)` 的差别：那个允许**负数下标**（`-1` = 最后一个字节），
> `bytes.read_*` 不允许（负数一律当越界）。二进制格式里的偏移都是算出来的，
> 负数只可能是 bug，让它响比让它"从末尾数"安全。

---

## 读写示例（BIFF8 / zip 这类小端格式）

```leno
import bytes
import files

string raw = files.read("book.xls")          // 字节串载体，不用 to_bytes()
Array[int] wb = bytes.encode_utf16le("A1")   // 写宽字符（无反函数时各项目都手抄过）

if bytes.read_u16(raw, 0) == 0x0809 {        // BOF 记录号，小端
    int len = bytes.read_u16(raw, 2)
    print("第一条记录长度 " + _str(len))
}

// 写一个 4 字节小端整数到 Array[int]
Array[int] out = []
bytes.write_u32(out, 0x04030201)
print(_str(out))                             // [1, 2, 3, 4]
```

## 解码 / 编码

```leno
// BIFF8 的宽字符串：先读 cch（字符数），再解码 cch*2 字节
int cch = bytes.read_u16(buf, off)
string s = bytes.decode_utf16le(buf, off + 2, cch * 2)

// 8 位压缩串：每字节一个码点
string t = bytes.decode_latin1(buf, off + 2, cch)

// 反向（写文件时）
Array[int] bytes_le = bytes.encode_utf16le("中文😀")   // 中文 2 字节/字，emoji 4 字节
```

口径：

- UTF-16 的**代理对会合并**（emoji 这类增补平面字符正确成一个字符）
- **孤立代理**（脏数据）→ `U+FFFD`（替换字符），**不抛错** —— 否则一个坏字符就让整份文件解析失败，
  而结果里出现 `�` 反而能直接看出"这里坏了"
- 奇数尾字节（UTF-16 只给了半个码元）丢弃
- `encode_utf16le` 输出**不带 BOM、不带 NUL**：写多长由调用方按格式决定
- 编码时遇到非法 UTF-8 序列 → 同样写 `U+FFFD`

---

## 性能（本机实测，单进程）

| 写法 | 耗时 |
|---|---|
| 手写内联 `b[o] \| b[o+1]<<8 \| …`（`Array[int]`，4 次下标） | 42 ns/次 |
| **`bytes.read_u32`（`Array[int]`）** | **16 ns/次** |
| `strings.byte` × 4（`string`，4 次 native 调用） | 88 ns/次 |
| **`bytes.read_u32`（`string`）** | **13 ns/次** |

> 测法：4KB 缓冲、热循环 51.2 万次读、扣掉空循环开销。
> 结论：**连"手写内联"都不划算了** —— 一次 native 调用比 4 次 VM 下标还快。
> 因此热循环里也不要再手抄 `_u32`。

编解码的收益更大（LenoXLSX 的 `_utf16` 实测）：

| | 耗时 |
|---|---|
| 手抄版（逐字符拼 `Array[int]` 再 `strings.from_bytes`） | 3010 ns / 30 字符 |
| 其中真正的 `from_bytes` | 318 ns |
| **`bytes.decode_utf16le`** | 与 `from_bytes` 同量级 |

那 90% 的开销是"每个输出字节一次 `arr.add`（8 字节 Value + 扩容）"。接入后 `.xls` 实测：
**全共享字符串的样例 721µs → 581µs（-19%）**、混合样例 918µs → 779µs（-15%）。

---

## 常见坑

1. **方法名不能写 `u8` / `u16` / `u32` / `f64`** —— 这些是**语言保留字**（C 布局类型名），
   写成 `bytes.u32(...)` 直接报语法错误。所以统一是 `read_*` / `write_*`。
2. **`Array[int]` 的元素必须在 `0..255`**，否则抛错（不是截断成低 8 位）。
   `strings.to_bytes()` 产出的就是合法字节数组。
3. **变量别取名 `bytes`**：`var bytes = …` 之后 `bytes.某方法()` 会被解析成对变量的实例方法调用，
   模块在本作用域就用不了了（`import bytes` 也救不回来）。编译器会发
   `WARN_BUILTIN_MODULE_SHADOWED` 提醒，换个名字（如 `buf`）即可。
4. `read_u64` 遇到 > int48 的值会走装箱表示 —— **对外仍然是一个 `int`**，可以正常比较/打印；
   要按位截断（只留低 64 位）时用 `write_u64` 的入参语义即可。
5. `bytes.len(x)` 对 `string` 给的是**字节数**（`"你好"` 是 6）；字符数用 `s.len()`。

---

## 版本记录

- **v1.0（2026-11-28）** 新增：`read_*`（u8/u16/u32/u64、i16/i32/i64、f32/f64、三种 be）、
  `write_*`（含 be）、`decode_utf16le` / `decode_latin1` / `encode_utf16le`、`len` / `check`。
  动机是同一天给内存压力测试提速时发现"字节读取 + 宽字符解码"在各模块里各有一份，
  且越界口径三套并存。回归：`assert/test_bytes.leno`。

## API 补充（2026-12-13）

> 总表里这几行是**合并写法**（`read_i16` / `i32` / `i64`），API 检索按全名索引，
> 这里补成一行一个全名，参数与越界口径和总表完全一致。

| 函数 | 签名 | 说明 |
|---|---|---|
| `read_i32(x, o)` | `(any, int) -> int` | 有符号小端 4 字节，符号扩展 |
| `read_i64(x, o)` | `(any, int) -> int` | 有符号小端 8 字节（超 int48 走装箱，对外仍是 int） |
| `read_f64(x, o)` | `(any, int) -> float` | IEEE-754 双精度，按位模式解 |
| `read_u32be(x, o)` | `(any, int) -> int` | 无符号大端 4 字节 |
| `read_u64be(x, o)` | `(any, int) -> int` | 无符号大端 8 字节 |
| `write_u32(out, v)` | `(Array[int], int) -> null` | 追加小端 4 字节 |
| `write_u64(out, v)` | `(Array[int], int) -> null` | 追加小端 8 字节 |
| `write_u32be(out, v)` | `(Array[int], int) -> null` | 追加大端 4 字节 |
| `write_u64be(out, v)` | `(Array[int], int) -> null` | 追加大端 8 字节 |
