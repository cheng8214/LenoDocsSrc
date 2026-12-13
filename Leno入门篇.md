# Leno 入门篇

> 《Leno 语言入门》共三篇：**入门篇** → **进阶篇** → **参考篇**。
> 本篇：先写出能跑的脚本：语法、类型、控制流、函数、数组 / 字典 / 字符串、模块。三篇可单独阅读，本篇不依赖其它篇。

下一篇：[进阶篇](Leno进阶篇.md) →

---

## Leno 的语言定位

> 一句话：**自举、跑在自研寄存器 VM 上、静态类型却保留脚本般手感的「应用层语言」**——
> 目标是让一个人能把桌面 GUI 与服务端应用，从语言到发布一条龙写出来。

### 它是什么

- **自举编译器 + 寄存器字节码 VM**：编译器用 C99 写成、能编译 Leno 自身；产物是 `.lenb`，
  带模块缓存、单文件打包（`-p --onefile`）与原生 C FFI。
- **数据建模向**：`struct`、带载荷 `enum`、`face`（接口）、`extend`、泛型（函数 / struct / 方法，
  显式与推断皆可）、`T?` 可空收窄、`Result` / `Option`、模式化 `switch`（`case is`、区间）、
  命名与默认参数、`mut` / `pri` 注解。
- **并发与内存**：`Channel` / `Thread` / `Future` / `Atomic` / `thread_local`，`Frozen` 零拷贝只读共享；
  `cstruct` / union 位域可直接对接 C 布局。
- **已用它写出真实软件**：桌面 GUI（SDL3 控件库）、HTTP 服务与爬虫、音乐客户端、CLI 工具等——
  不是玩具语言。

### 它像谁（但不是谁）

| 维度 | 大致对应 |
|---|---|
| 语法手感 | 像 Python / 脚本语言，但**静态类型** |
| 数据建模 | 像 C# / Swift：struct、带载荷 enum、interface、extension |
| 工程观 | 像 Go：小而全、编译快、内置并发原语 |
| 运行模型 | 更像早期 JVM / CLR：**寄存器 VM + GC**，非 AOT 原生 |

对标更接近 **Nim / Crystal / V / Zig** 这一档“有明确作者气质的中型语言”，而不是通用工业级的 Go / Rust / C#。

### 它最适合

- **一个人或小团队**想把一门语言配齐到能直接产出：桌面工具、GUI 客户端、内网服务、
  CLI / 脚手架、教学与技术探索。
- 看重 **“编译期不放过静默错误”**，愿意用少量生态规模换取“整门语言能被一个人完整理解”。

### 它不试图成为

- 通用工业生态里 Go / Rust / C# 的替代品，也不是 HPC、硬实时或嵌入式语言。
- “万物皆可、靠海量库堆出来”的大型多人协作平台语言。

### 设计信条

- **宁可编译期响亮报错，也不让程序编过再在运行期静默崩。**
- **单一事实来源**：缓存版本、分类表、注册表集中登记，避免多处漂移。
- **跨模块边界宁漏不误报**，但一旦判得了就拦住。
- **能力有意设边界**（如无 IANA 时区、face 不支持方法级泛型），换取可控与可维护。

---

**本篇目录**

- [基础语法](#基础语法)
- [变量与类型](#变量与类型)
- [运算符](#运算符)
- [控制流](#控制流)
- [函数](#函数)
- [数组](#数组)
- [字典](#字典)
- [字符串](#字符串)
- [模块系统](#模块系统)

---

## 基础语法

### Hello World

```leno
main() {
    print("Hello, Leno!")
}
```

### 语句结束

- 分号 `;` **可选**，换行即表示语句结束
- 使用 `,` 可以在同一行声明多个变量

```leno
main() {
    print("Hello")      // 无需分号
    print("World")      // 换行分隔

    var a = 1           // 分号可选
    var b = 2;          // 也可以使用分号
}
```

### 代码块

使用 `{}` 定义代码块：

```leno
main() {
    var a = 10
    if a == 10 {
        var a = 100     // 局部变量，遮蔽外部a
        print(a)        // 输出100
    }
    print(a)            // 输出10
}
```

### 注释

```leno
// 这是单行注释

/*
   这是多行注释
   可以跨多行
*/

/* 块注释**支持嵌套**（2026-11-02 起）：
   /* 内层 */
   所以"注释掉一段本身含块注释的代码"不会把后半段漏成代码 ✓
*/
```

### 输出函数

```leno
main() {
    // print: 输出并换行
    print("Hello")
    print(42)

    // printf: 格式化输出（不自动换行）
    printf("cs ")        // 输出 "cs "（不换行）
    printf("123\n")      // 输出 "123" 并换行
}
```

> **⚠️ 注意：`print`** **自动换行，`printf`** **不换行**
>
```leno
print("a")            // 输出 "a\n"
printf("a")           // 输出 "a"（无换行）
printf("a\n")         // 输出 "a\n"（手动换行）
```

***


## 变量与类型

### 快速口诀

| 场景 | 推荐 | 口诀 |
| -- | -------------------------- | ----------- |
| 变量 | `var x = 值` | "右边有值用 var" |
| 常量 | `const PI = 3.14` | "不变的用 const" |
| 参数 | `int x` / `Array[int] arr` | "参数写清楚" |
| 默认参数 | `int y = 10` | "默认值放末尾" |
| 返回 | `:int` / `:Array[int]` | "返回要声明" |

**⚠️ 重要：`var` 含义完全不同！**

| 场景 | 写法 | 实际类型 | 说明 |
| -------- | --------------- | ----- | ------------------------- |
| **变量声明** | `var x = 1` | `int` | ✅ 根据右边推断为具体类型 |
| **函数参数** | `func f(any x)` | `any` | ⚠️ 参数必须用 `any`，不推断！ |
| **函数返回** | `func f()` | `any` | 省略 `:type` 则返回 `any` |

**关键区别**：

- 变量 `var` = **推断模式**：右边是什么，`var` 就是什么
- 参数 `any` = **动态模式**：永远是 `any`，不根据调用推断（参数位置不允许用 `var`，必须用 `any`）
- `var` ≠ `any`：`var` 只能用在变量声明的**顶层**，不能作为复合类型的类型参数

```leno
var x = 1              // x 是 int（推断）
func test(any x) {     // x 是 any（不推断！）
    var y = x          // y 也是 any（因为 x 是 any）
}

test(1)                // 调用时 x 仍是 any，不会变成 int
test("hello")          // x 仍然是 any
```

**⚠️ `var` 不能用作类型参数**

`var` 的语义是"推断类型"，只能用在顶层位置。如果需要表示"任意类型"，请使用 `any`：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// ❌ 错误：var 不能用作类型参数
Array[var] pair = [1, "hello"]    // 编译报错：var 不能用作类型参数，请改用 any
Dict[string, var] m = {"a": 1}   // 编译报错：var 不能用作类型参数，请改用 any

// ✅ 正确：用 any 表示任意类型
Array[any] pair = [1, "hello"]    // 合法：any[] 可以承载异类元素
Dict[string, any] m = {"a": 1}   // 合法：值可以是任意类型
```

### 基本类型

| 类型       | 说明                | 示例                      |
| -------- | ----------------- | ----------------------- |
| `int`    | 整数（任意精度，自动溢出保护） | `int a = 10`            |
| `float`  | 浮点数（IEEE 754 双精度） | `float b = 3.14`        |
| `string` | 字符串               | `string s = "hello"`    |
| `bool`   | 布尔值               | `bool flag = true`      |
| `null`   | 空值                | `var a = null`          |
| `var`    | 类型推断              | `var x = 10`            |
| `Ptr`    | FFI 指针类型          | `Ptr p = ffi.malloc(8)` |

### 深入理解 int

Leno 的 `int` 是**任意精度**大整数，永远不会溢出。背后有一个巧妙的双层设计：

- **int48（48 位内联存储）**：值在 ±140 万亿（约 ±1.4×10¹⁴）范围内时，直接内联存储在 Value 中，性能极高，零开销。
- **BigInt（堆分配存储）**：值超出 int48 范围时，**自动升级**为堆分配的 BigInt 对象，精度无上限。

对外统一为 `int` 类型，`type()` 始终返回 `"int"`，用户无需关心底层存储形式。

```leno
main() {
    // int48 范围内：轻量级内联存储
    var a = 42                  // type(a) → "int"
    var b = 2000000000          // type(b) → "int"（在 int48 范围内）
    var c = b + b               // c = 4000000000，仍在 int48 范围内
    print(type(c))              // "int"

    // 超出 int48 范围：自动升级为 BigInt，对外仍是 int
    var big = 100000000000000000000  // type(big) → "int"
    print(type(big))                 // "int"

    // 运算溢出时自动升级
    var fib100 = 354224848179261915075  // 第 100 项斐波那契数
    print(type(fib100))                  // "int"（自动升级）

    // 任意精度整数运算完全透明
    var x = 1000000000000000     // 仍在 int48 范围内
    var y = x * x               // 结果超出 int48，自动升级
    print(type(y))              // "int"
    var z = y + 1               // 自动处理
}
```

> **💡 int48 范围有多大？**
>
> int48 的范围是 **-140,737,488,355,327 ~ 140,737,488,355,327**（约 ±140 万亿）。
>
> | 参考值 | 是否在 int48 内 |
> |--------|:---:|
> | 42 | ✅ |
> | INT32_MAX（约 21 亿） | ✅ |
> | 地球人口（约 80 亿） | ✅ |
> | 全球 GDP（约 100 万亿） | ✅ |
> | 100000000000000000000（100 垓） | ❌ → BigInt |
> | fib(100) ≈ 3.5×10²⁰ | ❌ → BigInt |

> **⚠️ 注意：`type()` 始终返回 `"int"`**
>
```leno
int a = 10
print(type(a))      // "int"（当前是 int48）

a = 100000000000000000000
print(type(a))      // "int"（底层自动升级，对外无变化）
```

变量声明为 `int`，底层运算自动处理溢出升级，`type()` 始终返回 `"int"`，对用户完全透明。

**🔧 int 自动升级的运算**

以下运算在结果超出 int48 范围时会**自动升级**为 BigInt：

```leno
// 加法、减法、乘法：自动检测溢出并升级
var a = 1000000000000000
var b = a + a                  // 自动升级
var c = a * a                  // 自动升级
var d = -140737488355328       // INT48_MIN 取负超出范围，自动升级

// 超过 int64 范围也能正确处理
var huge = 100000000000000000000 * 100000000000000000000
print(type(huge))              // "int"

// 除法规则
int / int → int                // 整数除法
int / float → float            // 浮点除法
```

从用户角度看，`int` 就是任意精度整数 — 你不需要关心底层细节，语言已经替你处理好了。

### 理解 var 类型推断

`var` 是 Leno 的类型推断关键字。编译器根据**初始值**推断类型：

```leno
main() {
    var x = 10          // 推断为 int
    var y = 3.14        // 推断为 float
    var s = "hello"     // 推断为 string
    var b = true        // 推断为 bool

    // var 推断的 int 同样享受自动溢出保护
    var a = 1000000000000000
    var result = a * a          // 结果超出 int48，自动升级
    print(type(result))         // "int"

    // var 多变量声明（用逗号分隔，每个变量独立赋值）
    var a1 = 10, b1, c1 = 1    // a1=10(int), b1=null, c1=1(int)
    int x1, y1, z1             // 三个 int 变量（均为 null）
    float f1, f2 = 3.14        // f1=null, f2=3.14
}
```

> **⚠️ 注意：`int` 声明 vs `var` 推断 — 行为一致**
>
> 无论你用 `int x = 10` 还是 `var x = 10`，运算溢出保护的行为完全相同：
>
```leno
int a = 2000000000
var b = 2000000000
print(a + b)        // 4000000000，正确
print(type(a + b))  // "int"（4000000000 仍在 int48 范围内）

// 更大的运算
var huge1 = 10000000000000 * 10000000000000
print(type(huge1))  // "int"（超出 int48 范围自动升级）
```

### 变量声明总结

```leno
main() {
    // 显式类型声明
    int a = 10
    float b = 3.14
    string name = "Leno"
    bool flag = true

    // 类型推断（使用 var）
    var x = 10          // 推断为 int（值为 10）
    var y = 3.14        // 推断为 float
    var s = "hello"     // 推断为 string

    // 大数值的 var 推断
    var big = 100000000000000000000   // 推断为 int（底层自动升级）
    print(type(big))                   // "int"
}
```

> **⚠️ 注意：变量类型一旦确定，终身不变**
>
```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
var a = 1        // a 永久是 int
a = 2            // ✅ 值改变，类型不变
a = "hello"      // ❌ 报错：无法将 string 赋值给 int
```

**⚠️ 注意：多变量声明中每个变量独立赋值，不是并行赋值**

```leno
var a = 10, b, c = 1    // a=10, b=null, c=1（各自独立）
// 不是：a=10, b=10, c=1
```

### const 常量声明

`const` 用于声明**不可变**的常量，必须在声明时初始化，之后不能再赋值：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
main() {
    // 类型推断（推荐写法）
    const PI = 3.14159         // 推断为 float
    const MAX_SIZE = 100       // 推断为 int
    const NAME = "Leno"        // 推断为 string

    // 显式类型
    const float E = 2.71828    // 显式指定 float
    const int PORT = 8080      // 显式指定 int

    print(PI)       // 3.14159
    print(MAX_SIZE) // 100

    // ❌ 编译报错：不能对 const 变量重新赋值
    PI = 3.14
}
```

> **⚠️ const 与 var 的区别**
>
> | 特性 | `var` | `const` |
> | -- | ----- | ------- |
> | 可重新赋值 | ✅ 可以 | ❌ 不可以 |
> | 必须初始化 | ❌ 可以不初始化（默认 null） | ✅ 必须初始化 |
> | 类型推断 | 支持 | 支持 |
> | 显式类型 | 支持 | 支持 |
> | 适用场景 | 可变变量 | 不可变常量 |

> **💡 最佳实践**：不会改变的值优先用 `const`，编译器会在赋值时保护你。

### 类型别名（alias）

使用 `alias` 为复杂类型起简短名字，减少重复书写：

```leno
alias IntList = Array[int]
alias StrDict = Dict[string, string]
alias Callback = func(int):bool

IntList nums = [1, 2, 3]    // 等价于 Array[int] nums
StrDict d = {"a": "hi"}     // 等价于 Dict[string, string] d
```

**别名链**——别名可以引用另一个别名：

```leno
alias A = int
alias B = A                 // B → A → int
func add(A x, B y):B { return x + y }
```

**模块导出别名链**——`export alias` 也支持链式引用：

```leno
// types.leno
export alias A = int
export alias B = A          // B → A → int

// main.leno
import "types.leno" as t
B val = 42                  // B 最终解析为 int
```

**与泛型配合**：

**嵌套别名**——支持任意深度组合：

```leno
alias IntMatrix = Array[IntList]           // Array[Array[int]]
alias NamedMap  = Dict[string, StrDict]    // Dict[string, Dict[string, string]]
```

**函数参数和返回值**：

```text
// 【签名示意】`{ ... }` 表示"实现略"，整块不能直接跑；
// 这一节要看的是 @optkeys 对**字典键**的校验。
alias IntList = Array[int]
func sum(IntList arr):int { ... }     // 参数
func make_list():IntList { ... }      // 返回类型
```

**泛型 struct 别名 + new 实例化**——别名可直接用于 `new`：

```leno
struct Cell[T] { T value }
alias IntCell = Cell[int]

var ic = new IntCell(value=42)
print(ic.value)     // 42

// 多参数泛型别名
struct Pair[K, V] { K key; V val }
alias StrIntPair = Pair[string, int]

var p = new StrIntPair(key="name", val=100)
print(p.key)        // name
```

**局部别名**——在函数体内定义，作用域限于该函数：

```leno
func test() {
    alias Words = Array[string]
    Words w = ["hello", "world"]
}
```

**与泛型配合**：

```leno
alias IntArr = Array[int]
var doubled = map(IntArr nums, double)   // 等价于 map(nums, double)
```

> **⚠️ 注意**：别名在编译期展开为实际类型，`type()` 返回的是展开后的真实类型而非别名。

### int/float 自动升级

`int` 是任意精度大整数，永远不会溢出。`float` 是 IEEE 754 双精度浮点数。

`int` 可以自动升级为 `float`（安全），但不能降级：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
main() {
    float x = 42        // ✅ int → float，自动升级
    int y = 3.14        // ❌ float → int，不允许降级

    var arr = [1, 2.0]  // ✅ 推断为 Array[float]（int 升级为 float）
}
```

> **⚠️ 注意：大整数转 float 可能丢失精度**
>
```leno
int a = 123456789123456789    // int 任意精度，精确存储
float f = a                    // 转为 float，丢失低位精度
print(a)                       // 123456789123456789（精确）
print(f)                       // 1.2345678912345679e+17（约 15-17 位有效数字）
```

这不是 Leno 的 bug，而是 IEEE 754 双精度浮点数的固有特性。

**float 输出规则**：

- float 值始终带小数点或科学计数法，不会和 int 混淆
- 整数值的 float 追加 `.0`：`50000000.0`
- 大数/极小数自动使用科学计数法：`5e+64`
- 保留 17 位有效数字（double 最大精度）

**字面量也支持指数写法**（2026-10-12 起 ✓）：`1e10` / `1.0e10` / `1.5e-3` / `2E+8`
—— 写成 float（`type(1e10)` = `"float"` ✓）。所以上面**打印出来的形式可以原样粘回源码** ✓
（此前只有 enum 成员值能吃指数、普通表达式报语法错 ⇒ 输出不可回读 ✗）。
⚠ `0x1E10` 不受影响（十六进制里的 `E` 是数字 ⇒ 仍是整数 `7696` ✓）；`1efoo` / `1e` / `1e1e1`
仍按语法错处理（`e` 后必须真跟数字）✓

**数字分隔符 `_`（2026-11-02 起）**：长数字可以按组加下划线，纯粹为了好读，
值完全不变。`_` 只能出现在**两个数字之间**：

```leno
int timeout = 3_600_000        // 3600000（毫秒）
int mask    = 0xFF_FF_00_00    // 0xFFFF0000
int bin     = 0b1010_1010      // 170
float ratio = 1_000.5          // 1000.5
float big   = 1_0e3            // 10000.0

int bad1 = 1_                  // ✗ 报「同一行出现标识符」（`_` 后面没有数字）
int bad2 = 1__0                // ✗ 同上（不能连续两个下划线）
int _1 = 42                    // ✓ 这是**变量名**（下划线开头的标识符），不是数字
```

**前导小数点 `.5`（2026-11-02 起）**：`var x = .5` / `var y = -.5` 与 `0.5` / `-0.5` 等价。
`.` 前面**刚结束一个表达式**时仍是成员访问（`p.x` / `arr[0].y` / `(p).x`），不受影响。

### null 类型

null 表示"没有值"。在 Leno 中，null 的赋值规则取决于目标类型是**值类型**还是**引用类型**。

#### 引用类型——可以赋值为 null

`string`、`Array`、`Dict`、`struct`、`face`、`func`、`Ptr` 等引用类型天然可以为 null：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
main() {
    string s = null         // ✅ string 是引用类型，可以为 null
    Dict d = null           // ✅ Dict 是引用类型，可以为 null
    Array a = null          // ✅ Array 是引用类型，可以为 null

    // 函数返回 null（引用类型返回 null 表示"不存在"）
    func findUser(int id): string {
        if id == 0 { return null }
        return "cheng"
    }

    // var 声明 null 后，第一次赋值锁定类型
    var x = null
    x = 42              // 锁定为 int
    // x = "hello"      // ❌ 报错：已锁定为 int

    // 清空变量
    var name = "cheng"
    name = null         // ✅ 允许
}
```

#### 值类型——不能赋值为 null

`int`、`float`、`bool`、`bigint` 是值类型，**不能直接赋值为 null**。如需允许 null，请使用**可空类型** `int?`、`float?` 等：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
main() {
    int a = null          // ❌ 编译错误：值类型不能赋值为 null
    int? b = null         // ✅ 可空类型可以赋值为 null
    float f = null        // ❌ 编译错误：值类型不能赋值为 null
    float? g = null       // ✅ 可空类型可以赋值为 null
}
```

> **⚠️ 注意：null 不能参与算术运算**
>
```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
int a = null          // ❌ 编译错误：int 不能赋值为 null
null + 1              // ❌ 编译错误：null 类型不能参与算术运算
null == null          // true
null == 0             // false
null == ""            // false
```

**⚠️ 注意：`var x = null`** **后类型未锁定，类似空数组**

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
var x = null        // 类型为 any（未锁定）
x = 42              // 锁定为 int
x = "hello"         // ❌ 已锁定为 int

var arr = []        // 类型为 Array（未锁定）
arr.add(1)          // 锁定为 Array[int]
arr.add("hello")    // ❌ 已锁定为 Array[int]
```

### 泛型类型

Leno 的泛型类型不仅支持内置的 `Array`、`Dict`、`Ptr` 等，还支持自定义 struct 的泛型类型注解：

```leno
struct Box[T] {
    T value
}

main() {
    // 泛型数组（大写 Array）
    Array[int] arr1 = [1, 2, 3]
    Array[float] arr2 = [1.1, 2.2, 3.3]
    Array[string] arr3 = ["a", "b", "c"]

    // 空数组声明（两种写法等价）
    Array[int] arr4        // 空的 Array[int]
    Array[int] arr5 = []   // 等同于上面，也是空的 Array[int]
    var empty = []         // 类型为 Array（未指定，添加元素后锁定）

    // 二维数组
    Array[Array[int]] arr2d = [[1, 2], [3, 4]]

    // 泛型字典（大写 Dict）
    Dict[string, int] dict1 = {"a": 1, "b": 2}
    Dict[int, string] dict2 = {1: "one", 2: "two"}
    Dict[string, int] dict3       // 空的 Dict[string, int]
    Dict[int, string] dict4 = {}  // 等同于上面，也是空的 Dict[int, string]

    // 自定义泛型 struct 类型注解（Box 定义见本段开头）
    Box[int] intBox = new Box[int](value=42)
    Box[string] strBox = new Box[string](value="hello")

    // 嵌套泛型 struct
    Box[Array[int]] nestedBox = new Box[Array[int]](value=[1,2,3])

    // 类型推断
    var inferred_arr = [1, 2, 3]      // 推断为 Array[int]
    var inferred_dict = {"x": 10}     // 推断为 Dict[string, int]
    var inferred_int_dict = {1: "一", 2: "二"}  // 推断为 Dict[int, string]

    // 字面量里的 null 不会把类型锁死（2026-11-03 起）
    Dict cfg = {"k": null}   // 值类型推成 any（不是 null）
    cfg["k"] = 6             // ✓ 后填 int
    cfg["k"] = "s"           // ✓ 换成 string

    Array slots = [null, null]   // 全 null 数组：元素类型是 null
    slots[0] = 1                 // ✓ 允许填任何值（"待填"的占位）
    slots[1] = "y"
}
```

> **⚠️ 注意：`var empty = []`** **和** **`Array[int] arr = []`** **含义不同**
>
```leno
var empty = []              // 类型为 Array（未锁定），添加元素后确定类型
empty.add(1)                // 锁定为 Array[int]

Array[int] arr = []         // 类型已确定为 Array[int]，等同于 Array[int] arr
arr.add(1)                  // ✅ 直接添加
```

**⚠️ 注意：泛型类型注解与类型擦除**

泛型参数在编译期完成类型检查，运行时保留类型参数信息用于 `type()` 反射：
- `type(intBox)` 返回 `"Box[int]"`，包含类型参数信息
- `Box[int]` 和 `Box[string]` 运行时共享同一个 struct 定义
- 泛型不会产生代码膨胀（无需为每种实例化生成独立代码）

### 文件级别变量

```leno
var a = 100     // 文件级别变量（在main函数外声明）

main() {
    print(a)    // 可以访问
}
```

文件级别也可以用 `const` 声明常量：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
const PI = 3.14159      // 文件级别常量
const MAX_CONN = 100    // 不可修改

main() {
    print(PI)           // 3.14159
    // PI = 3.14        // ❌ 编译报错
}
```

### 整数类型自动收窄 ✅ 已支持

cstruct 字段的 C 类型（`i32`/`u32`/`i16`/`u16`/`i8`/`u8`）**隐式转换为 `int`**，无需 `as int`：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// ✅ 自动 — cstruct 字段
int x  = pt.x           // i32 → int
int sc = e.scancode     // u16 → int
int s  = pt.x + pt.y    // 参与运算

// ❌ 仍需 as — clib 返回值 / float→int
int t = lib().getTicks() as int    // clib 返回
int r = 3.14 as int                // float → int

// ✅ Dict.get 带默认值时自动推断类型，无需 as 或 _xxx() 转换
int w = opts.get("w", 0)           // 默认值 0 → 推断返回 int
float f = opts.get("f", 0.0)       // 默认值 0.0 → 推断返回 float
string s = opts.get("name", "")    // 默认值 "" → 推断返回 string
bool b = opts.get("active", false) // 默认值 false → 推断返回 bool

// ✅ Array 泛型方法自动推断返回类型
Array[int] nums = [1, 2, 3]
Array[int] evens = nums.filter(func(any x, any i) { return x % 2 == 0 })   // 保持型 → Array[int]
Array[int] copy = nums.copy()                                                 // 保持型 → Array[int]
Array[string] strs = nums.map(func(any x, any i) { return _str(x) })         // 变换型 → Array[string]
Array[bool] flags = nums.map(func(any x, any i) { return x > 2 })            // 变换型 → Array[bool]
Array[float] halves = nums.map(func(any x, any i) { return _float(x) / 2 }) // 变换型 → Array[float]
```

### 类型转换

| 函数          | 用途        | 失败时   |
| ----------- | --------- | ----- |
| `_int(x)`   | 转为 int    | 运行时错误 |
| `_float(x)` | 转为 float  | 运行时错误 |
| `_bool(x)`  | 转为 bool   | 运行时错误 |
| `_str(x)`   | 转为 string | 运行时错误 |
| `_int32(x)` | 截断为 32 位有符号整数（环绕） | 运行时错误 |
| `_int64(x)` | 截断为 64 位有符号整数（环绕） | 运行时错误 |
| `_uint32(x)` | 转为 32 位无符号整数 | 运行时错误 |
| `_uint64(x)` | 转为 64 位无符号整数 | 运行时错误 |
| `_uint8(x)` | 转为 8 位无符号整数（0 ~ 255） | 运行时错误 |
| `_byte(x)` | `_uint8` 的别名，语义更清晰 | 运行时错误 |

```leno
main() {
    var s = "123"
    var n = _int(s)       // string → int
    var f = _float("3.14") // string → float

    var x = 3.14
    var i = _int(x)        // float → int（截断小数）
}
```

### int 固定位宽函数 `_int32()` / `_int64()` / `_uint32()` / `_uint64()` / `_uint8()` / `_byte()`

Leno 的 `int` 是任意精度大整数，永远不会溢出。但在加密算法、网络协议、文件格式等场景中，经常需要固定位宽的环绕运算（overflow wrapping）。`_int32()`、`_int64()`、`_uint32()`、`_uint64()`、`_uint8()`、`_byte()` 提供了这种能力。

**`_int32(x)`** — 截断为 32 位有符号整数（环绕语义）：

```leno
main() {
    // 正常值：不变
    _int32(42)            // 42
    _int32(0x12345678)    // 305419896

    // 超出 32 位：取低 32 位，解释为有符号数
    _int32(0x100000000)   // 0（高 32 位被截断）
    _int32(0x1FFFFFFFF)   // -1（低 32 位全 1 = 无符号 0xFFFFFFFF = 有符号 -1）

    // 加法环绕
    int big = 2147483647 + 1   // int32 最大值 + 1，Leno 自动提升为大整数
    _int32(big)                // -2147483648（环绕到 int32 最小值）

    // 负数
    _int32(-1)            // -1
}
```

**`_int64(x)`** — 截断为 64 位有符号整数（环绕语义）：

```leno
main() {
    // 正常值：不变
    _int64(42)            // 42
    _int64(0x123456789ABCDEF0)  // 1311768467463790320

    // 超出 64 位：取低 64 位，解释为有符号数
    _int64(0x1FFFFFFFFFFFFFFFF)  // -1（低 64 位全 1）
}
```

**`_uint32(x)`** — 将整数转为 32 位无符号整数（0 ~ 4294967295）：

```leno
main() {
    // 正数：不变
    _uint32(42)           // 42
    _uint32(0x7FFFFFFF)   // 2147483647

    // 负数转无符号（即按 32 位补码解释）
    _uint32(-1)           // 4294967295（= 0xFFFFFFFF）
    _uint32(-2147483648)  // 2147483648（= 0x80000000）

    // 超出范围：取低 32 位
    _uint32(0x100000000)  // 0
    _uint32(0x100000001)  // 1
}
```

**`_uint64(x)`** — 将整数转为 64 位无符号整数（0 ~ 18446744073709551615）：

```leno
main() {
    // 正数：不变
    _uint64(42)           // 42

    // 负数转无符号（即按 64 位补码解释）
    _uint64(-1)           // 18446744073709551615（= 0xFFFFFFFFFFFFFFFF）

    // 超过 INT64_MAX 的值自动转为 BigInt
    _uint64(0x8000000000000000)  // 9223372036854775808（BigInt）
}
```

**`_uint8(x)`** — 将整数截断为 8 位无符号整数（0 ~ 255）：

```leno
main() {
    // 正常值：不变
    _uint8(42)            // 42
    _uint8(0xFF)          // 255

    // 超出范围：取低 8 位
    _uint8(257)           // 1（257 & 0xFF = 1）
    _uint8(256)           // 0
    _uint8(-1)            // 255
}
```

**`_byte(x)`** — `_uint8` 的别名，语义更清晰：

```leno
main() {
    // _byte 与 _uint8 完全等价，但在字节操作场景下语义更明确
    _byte(0xFF)           // 255
    _byte(257)            // 1

    // 典型用法：提取字节
    int value = 0x12345678
    var b0 = _byte(value)           // 0x78（最低字节）
    var b1 = _byte(value >> 8)      // 0x56
    var b2 = _byte(value >> 16)     // 0x34
    var b3 = _byte(value >> 24)     // 0x12
}
```

> **💡 为什么需要 `_uint32()`？**
>
> Leno 的 `>>` 是算术右移（符号位扩展），位运算在 Leno 的大整数语义下可能出现非预期的符号扩展。`_uint32()` 将值转为无符号表示，确保位运算和右移按 32 位无符号语义执行。
>
```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// ❌ 不用 _uint32：算术右移高位补 1
int x = 0x80000000    // -2147483648
x >> 1                // -1073741824（高位补 1，仍是负数）

// ✅ 方法一：用 _uint32 转为无符号值
_uint32(0x80000000) >> 1    // 1073741824（高位补 0）

// ✅ 方法二：用 >>> 逻辑右移（推荐，语义更清晰）
(_int32(0x80000000) & 0xFFFFFFFF) >>> 1    // 1073741824（高位补 0）

// _uint32 在加密算法中简化位运算
_int32((_uint32(x) & _uint32(y)) | (_uint32(~x) & _uint32(z)))  // MD5 F 函数
```

`_uint32()` 等效于 `to_unsigned(_int32(x))` 的组合操作，一步完成"截断 32 位 → 转无符号"。

**⚠️ 注意：固定位宽函数与 `_int()` 的区别**

| 写法 | 语义 | 结果 |
|------|------|------|
| `_int(3.14)` | 强制类型转换 | `3`（截断小数） |
| `_int32(3.14)` | 截断为 32 位有符号整数 | `3` |
| `_int32(0x1FFFFFFFF)` | 32 位有符号环绕 | `-1`（低 32 位） |
| `_uint32(-1)` | 转为 32 位无符号整数 | `4294967295`（= 0xFFFFFFFF） |
| `_uint64(-1)` | 转为 64 位无符号整数 | `18446744073709551615`（= 0xFFFFFFFFFFFFFFFF） |
| `_uint8(257)` | 截断为 8 位无符号整数 | `1`（257 & 0xFF） |
| `_byte(-1)` | 等同于 `_uint8(-1)` | `255` |
| `_int(0x1FFFFFFFF)` | 保持原值 | `8589934591`（不截断） |

`_int()` 是类型转换，不改变数值；固定位宽函数是位宽截断，会环绕。

**超出 int64 的浮点也保持数值**（2026-11-11 起）：`_int(1e20)` ⇒ `100000000000000000000`
（内部自动用 bigint；以前会夹到 `INT64_MAX`，是静默错值）。浮点本身就是有限值，所以
输出的是**该 double 的精确十进制展开**：`_int(1e30)` ⇒ `1000000000000000019884624838656`
（不是 `10^30`）。`NaN` / `±Infinity` 无法转整数 ⇒ **运行时错误**。

**📊 固定位宽函数对比**

| 函数 | 返回范围 | 用途 |
|------|---------|------|
| `_int32(x)` | -2147483648 ~ 2147483647 | 32 位有符号运算结果 |
| `_uint32(x)` | 0 ~ 4294967295 | 32 位无符号位运算（&, \|, ^, >>>） |
| `_int64(x)` | -9223372036854775808 ~ 9223372036854775807 | 64 位有符号运算 |
| `_uint64(x)` | 0 ~ 18446744073709551615 | 64 位无符号位运算、FFI 交互 |
| `_uint8(x)` | 0 ~ 255 | 字节操作、协议解析、颜色值 |
| `_byte(x)` | 0 ~ 255 | `_uint8` 别名，语义更清晰 |

```leno
// 典型加密算法中的配合模式：
_int32(_uint32(x) ^ _uint32(y))      // 32 位无符号 XOR → 截断回有符号
_int32(_uint32(x) + _uint32(y))      // 32 位无符号 ADD → 截断回有符号
_int32(_int32(x) << c | ((_int32(x) & 0xFFFFFFFF) >>> (32 - c)))  // 32 位循环左移（用 >>>）
```

**典型应用：加密算法中的 32 位环绕运算**

```leno
// TEA 加密算法需要 32 位环绕运算
int DELTA = -0x61C88647
int sum = 0
for 32 {
    sum = _int32(sum + DELTA)   // 每轮累加后截断到 32 位
}

// 没有 _int32 时需要手动写：sum = sum + DELTA & 0xFFFFFFFF
// _int32 语义更清晰，且自动处理符号位
```

### as 安全类型转换

`as` 操作符提供类型转换，行为因目标类型不同：

- **Leno 原生类型**（int、float）：值转换，始终成功（int↔float 互转）
- **C 窄类型**（i8/u8/i16/u16/i32/u32/i64/u64/f32/f64）：**显式截断**，始终成功，丢弃超出位宽的高位
- **结构类型**（bool、struct、face、cstruct）：类型检查，匹配返回原值，不匹配返回 `null`
- **目标为 string**：int / float / bool / null 自动转成字符串表示（`100 as string` → `"100"`）
- **string → 数值**：`as` **不做解析**，`"12" as int` 现在是**编译期报错**，请用 `_int()` / `_int_or()` / `_float_or()`

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
main() {
    // 同类型：返回原值
    var x = 42
    var xi = x as int          // 42

    // int ↔ float 数值转换
    var f = 3.14
    var i = f as int           // 3（float→int 截断小数）
    var a = 10
    var b = a as float         // 10.0（int→float 自动升级）

    // C 窄类型截断（显式丢弃高位）—— 类型名在这里是**转换指令**，结果仍是 Leno int ✓
    var c1 = 255 as u8         // 255（范围内，不变）
    var c2 = 256 as u8         // 0（截断高位，256 & 0xFF = 0）
    var c3 = -1 as u8          // 255（位模式截断，0xFF）
    var c4 = 0x123456789 as i32  // 显式截断为 32 位
    // 64 位同族（2026-10-12 修：此前会被**静默截成 32 位** ✗）
    var c5 = 4294967296.0 as i64      // 4294967296（int64 全宽 ✓）
    var c6 = 281474976710657 as u64   // 281474976710657（超 int48 ⇒ 内部 BigInt，对外仍是 int ✓）

    // 不同类型：返回 null 或自动转换
    // ⚠ string → int/float 不是"转换"而是"解析"：as 会直接编译报错
    // var si = "hello" as int   // ❌ [语义错误] as 不做字符串解析
    var si = _int_or("12", 0)     // 12（宽容版：坏串返回默认值）
    var sf = _float_or("3.5", 0.0) // 3.5
    var n = 100
    var ns = n as string       // "100"（自动转换）

    // null 转换
    var na = null as int       // null
}
```

> **⚠ `as` 里的位宽类型名是「转换指令」，不是「可声明的类型」**（2026-10-12 明确口径 ✓）
>
> - `as i8 / u8 / i16 / u16 / i32 / u32 / i64 / u64`（以及 `f32` / `f64`）是**显式位宽转换**，
>   结果**仍然是 Leno `int`**（`type(4294967296.0 as i64)` = `"int"` ✓）⇒ 它们**没有**把
>   C 布局类型引进语言层：变量声明 / 函数参数里写 `i64 x = 5` **照旧报错**
>   「C 布局类型 'i64' 不能用于变量声明，请使用 Leno 类型（如 int/float/string）」
>   —— 这些名字只出现在 `as`、clib 声明、cstruct 字段、`Ptr[T]` 里 ✓。
>   （两者不矛盾：**在 `as` 里当指令用可以，当存储类型用不行** ✓）
> - 想要**函数式**写法（不写 `as`）：`_int32 / _uint32 / _int64 / _uint64 / _uint8 / _byte` ✓；
>   ⚠ `_int8 / _int16 / _uint16` **没有**（要 8 位有符号或 16 位就用 `as i8 / as i16 / as u16` ✓）。

**struct 和 face 类型：**

```leno
struct Dog {
    string name = ""
    func speak():string { return "Woof" }
}

struct Cat {
    string name = ""
    func speak():string { return "Meow" }
}

var dog = new Dog()
var d = dog as Dog       // Dog 实例（匹配）
var c = dog as Cat       // null（不匹配）

// face 向下转型（最常用场景）
face Shape {
    func area():float
}

func describe(Shape s) {
    var c = s as Circle
    if c != null {
        return "Circle: " + _str(c._radius)
    }
    var r = s as Rect
    if r != null {
        return "Rect: " + _str(r._width)
    }
    return "Unknown"
}
```

> **⚠️ 注意：`as`** **与** **`_int()`/`_float()`** **的区别**
>
> | 写法 | 语义 | 结果 |
> |------|------|------|
> | `42 as float` | 值转换 | `42.0`（int→float 转换） |
> | `_float(42)` | 强制类型转换 | `42.0`（int→float 转换） |
> | `256 as u8` | 截断 | `0`（丢弃高位） |
> | `_uint8(256)` | 截断 | `1`（256 & 0xFF） |
> | `"abc" as int` | 类型检查 | `null`（不可转换） |
> | `100 as string` | 自动转换 | `"100"`（int→string） |
> | `_int("abc")` | 强制类型转换 | 运行时错误（解析失败） |
>
> `as` 有三种行为：**值转换**（int↔float、int→string、float→string 等）、**截断**（窄类型丢弃高位）、**类型检查**（bool/struct/face 等不匹配返回 `null`）。
> `_int()`/`_float()` 等是**强制的**：转换失败会抛出运行时错误。

### & 取地址运算符

`&` 用于获取 cstruct 字段的内存地址（仅限 cstruct，普通 struct 字段无 C 稳定地址）：

```leno
import ffi

cstruct MyColor { u8 r; u8 g; u8 b; u8 a }

main() {
    var c = MyColor.malloc()
    var pr = &c.r     // → Ptr 指向 c 的 r 字段
    var pg = &c.g     // → Ptr 指向 c 的 g 字段
    var pb = &c.b     // → Ptr 指向 c 的 b 字段
    var pa = &c.a     // → Ptr 指向 c 的 a 字段

    // 每个 & 返回不同的指针（指向不同偏移）
    print(pr != pg)  // true
}
```

> **原理**：`&c.r` 编译为 `OP_GET_FIELD_ADDR`，运行时从 cstruct 定义表查找字段偏移量，返回指向该字段内存的 `ObjFFIPointer`。多字段调用（`&a.x, &a.y`）互不干扰，每个 `&` 独立计算偏移。

#### 两种 FFI 输出参数写法

**方式一：`&` 取地址（推荐，有对应 cstruct 时）**

用 `malloc` 分配 cstruct，`&` 获取字段指针传入 FFI，然后从 cstruct 读取结果：

```leno
// 获取渲染器颜色（匹配 SDL_Color cstruct）
func getColor(Ptr handle): Dict {
    var c = SDL_Color.malloc()
    lib.SDL_GetRenderDrawColor(handle, &c.r, &c.g, &c.b, &c.a)
    var d = {r: c.r, g: c.g, b: c.b, a: c.a}
    c.free(); return d
}

// 获取输出尺寸（匹配 SDL_Point cstruct）
func getOutputSize(Ptr handle): Dict {
    var pt = SDL_Point.malloc()
    lib.SDL_GetRenderOutputSize(handle, &pt.x, &pt.y)
    var d = {w: pt.x, h: pt.y}
    pt.free(); return d
}
```

**方式二：`ffi.malloc` + `ffi.read_*`（无对应 cstruct 或临时场景）**

当没有现成的 cstruct 匹配输出参数布局时，手动分配缓冲区：

```leno
// 5 个独立的 int 输出参数（无现成 cstruct，临时用 ffi.malloc 更直接）
func getGlyphMetrics(Ptr font, int glyph): Dict {
    var mx = ffi.malloc(4); var Mx = ffi.malloc(4)
    var my = ffi.malloc(4); var My = ffi.malloc(4)
    var adv = ffi.malloc(4)
    lib.TTF_GetGlyphMetrics(font, glyph, mx, Mx, my, My, adv)
    var r = {
        minX: ffi.read_int(mx, 0), ...
    }
    ffi.free(mx); ffi.free(Mx); ffi.free(my); ffi.free(My); ffi.free(adv)
    return r
}

// 或者：创建专用 cstruct 后用 &（推荐的做法）
cstruct SDL_GlyphMetrics { i32 minX; i32 maxX; i32 minY; i32 maxY; i32 advance }
// 然后即可用 &m.minX, &m.maxX ...
```

> **选择指南**：
> | 场景 | 推荐方式 |
> |------|---------|
> | 已有匹配的 cstruct | ✅ `&` 取地址 |
> | 多个独立参数，可新建 cstruct | ✅ 建 cstruct + `&` |
> | 临时一次性调用，参数少 | 两种皆可 |
> | 从预分配的缓冲区多次读取 | `ffi.read_*`（如 SDL 事件缓冲区） |

> **⚠️ 限制**：仅支持 cstruct 字段。普通 Leno struct 字段无固定 C 地址，不支持 `&`。多个 `&` 表达式互不干扰，各自独立计算偏移。

### type() 函数

`type()` 返回**运行时值的类型**（不是编译时声明的类型）：

```leno
main() {
    var x = 10
    print(type(x))          // "int"

    var big = 100000000000000000000
    print(type(big))        // "int"（值超出 int48 范围，底层自动升级为 BigInt）

    var arr = [1, 2, 3]
    print(type(arr))        // "Array[int]"

    var empty = []
    print(type(empty))      // "Array"

    var dict = {"a": 1}
    print(type(dict))       // "Dict[string, int]"

    var id_map = {1: "一"}
    print(type(id_map))     // "Dict[int, string]"

    int? b = null
    print(type(b))          // "null"（值是 null）
    b = 42
    print(type(b))          // "int"（值变成了 42）
}
```

> **⚠️ 注意：`type()`** **返回的是值的类型，不是变量的编译时类型**
>
```leno
int? a = null
print(type(a))    // "null"（因为当前值是 null）
a = 10
print(type(a))    // "int"（值变成了 10）
a = 100000000000000000000
print(type(a))    // "int"（值超出 int48，底层自动升级，对外不变）
```

**type() 对 int 始终返回 `"int"`**，无论底层是 int48 还是 BigInt 存储，对用户完全透明。

***


## 运算符

### 算术运算符

```leno
+   // 加法
-   // 减法
*   // 乘法
/   // 除法（根据操作数类型返回 int 或 float）
%   // 取模
```

> **⚠️ 注意：`/`** **根据操作数类型决定结果类型**
>
```leno
var a = 7 / 2       // int（3），整数除法
var b = 7 / 2.0     // float（3.5），浮点除法
var c = 7.0 / 2     // float（3.5），浮点除法
// 需要浮点除法：至少一个操作数是 float
```

**除法规则：**

| 操作数类型             | 结果类型     | 示例                     |
| ----------------- | -------- | ---------------------- |
| `int / int`       | `int`    | `5 / 2 = 2`            |
| `int / float`     | `float`  | `5 / 2.0 = 2.5`        |
| `float / int`     | `float`  | `5.0 / 2 = 2.5`        |

### 位运算符

```leno
&   // 按位与
|   // 按位或
^   // 按位异或
~   // 按位非
<<  // 左移
>  // 右移（算术右移，符号位扩展）
>> // 逻辑右移（无符号右移，高位补 0）
```

> **⚠️ 注意：`~`** **按位取反的返回值**
>
> `~x` 等价于 `-x - 1`，对任意精度整数都成立：
>
```leno
~5       // -6    （= -5 - 1）
~0       // -1    （= -0 - 1）
~(-1)    // 0     （= -(-1) - 1 = 1 - 1）
~(-6)    // 5     （= -(-6) - 1 = 6 - 1）
```

对于需要 32 位环绕取反的场景，使用 `_int32(~x)`：

```leno
_int32(~0xEFCDAB89)   // 0x10325476（32 位取反）
// 不用 _int32 时：~0xEFCDAB89 = -4023233418（64 位扩展）
```

**⚠️ 注意：`>>`** **是算术右移（符号位扩展）**

```leno
int x = 0x80000000    // 负数（最高位为 1）
x >> 1                // 算术右移，高位补 1，结果仍为负数
```

**`>>>`** **是逻辑右移（高位补 0）**

`>>>` 对 48 位值做无符号右移，高位始终补 0，不考虑符号位：

```leno
int x = -1            // 48 位全 1：0xFFFFFFFFFFFF
x >> 1                // 算术右移 → -1（高位补 1）
x >>> 1               // 逻辑右移 → 140737488355327（0x7FFFFFFFFFFF，高位补 0）

// 正数时 >>> 和 >> 结果相同
256 >>> 8             // 1
256 >> 8              // 1

// 负数时 >>> 和 >> 结果不同
(-256) >>> 8          // 1099511627775（高位补 0）
(-256) >> 8           // -1（高位补 1）
```

**💡 32 位逻辑右移的正确写法**

Leno 的 `int` 是 48 位有符号整数，`_int32()` 返回的负数会符号扩展到 48 位。
要实现 32 位逻辑右移，需要先 `& 0xFFFFFFFF` 截断为 32 位无符号值，再用 `>>>`：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// ❌ 错误：_int32 的负数符号扩展后 >>> 是 48 位逻辑右移
_int32(0x856d6974) >>> 8     // 结果不对

// ✅ 正确：先截断为 32 位无符号值，再逻辑右移
(_int32(0x856d6974) & 0xFFFFFFFF) >>> 8   // 8744297
```

**💡 32 位循环移位用 `>>>`**

```leno
// 循环左移 rotl32
func rotl32(int x, int n):int {
n = _int32(n) & 31
if (n == 0) { return _int32(x) }
return _int32((_int32(x) << n) | ((_int32(x) & 0xFFFFFFFF) >>> (32 - n)))
}

// 循环右移 rotr32
func rotr32(int x, int n):int {
return rotl32(x, 32 - (_int32(n) & 31))
}
```

`>>>` 在加密算法（TEA、XXTEA、Speck、RC5 等）中特别有用，替代了之前需要手写 `lshr32` 函数的写法。

### 复合赋值运算符

```leno
+=  -=  *=  /=  %=      // 算术复合赋值
&=  |=  ^=  <<=  >>=  >>>=  // 位运算复合赋值
++  --                  // 自增自减（前缀、后缀都行）
```

自增自减的两种写法（**语义与 C 族一致**：前缀取新值、后缀取旧值）：

```leno
int i = 1
++i        // 前缀当语句 ✓（i ⇒ 2）
--i        // ✓
int a = ++i   // 前缀当表达式：a = 3、i = 3（取**新值**）
int b = i++   // 后缀当表达式：b = 3、i = 4（取**旧值**）
arr[k++] = 9  // 下标里也常用 ✓
```

> ⚠ **后缀 `++` / `--` 不允许跨行**（同 JavaScript 的 restricted production）：
> 本语言语句尾部**不吃分号**，而后缀运算符优先级最高 ⇒ 若允许跨行，
> `int i = 1` 换行 `++i` 会被解析成 `1++`，把下一行整句吃掉 ✗。
> 所以要写"下一行自增"，就用**行首的前缀** `++i`（这是推荐的写法 ✓）。
> （2026-10-15 前这是个真 bug：`++i` 当语句会报「未定义的类型: i」这类指不到真因的错，
> 见 `assert/test_inc_dec.leno` ✓）

#### 赋值是表达式，但**实参位置不许裸写**（2026-11-02）

`=` 和复合赋值在表达式位置都是有值的（返回**写入后的值**），所以下面这些是合法的：

```leno
int a = 0
var b = (a = 5)        // b == 5、a == 5
var c = 1 or (a = 7)   // or 短路：右侧不执行（c == 1、a 仍是 5）
int d = 0
int e = d += 3         // e == 3、d == 3（复合赋值同样有值）
```

实参位置的 `名 = 值` 另有含义：**命名实参**（见下一节）。想真的在实参里赋值，
必须**显式加括号**：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
func f(int x, int y): int { return x * 10 + y }

int a = 0
f(a = 1, 2)      // ❌ 编译错误：f 没有名为 a 的形参（a 不是形参名，x/y 才是）
f((a = 1), 2)    // ✓ 加括号 = 明确表态"我知道这是赋值"（a 变成 1，结果 12）
```

> **为什么**：`=` 以前在实参里会**静默执行赋值**再把值当实参传（`f(a = 1, 2)`
> 曾得到 12 且 `a` 被改成 1），毫无提示；而同样长相的 `new Point(x = 10)` 里
> `x = 10` 却是**字段名** ⇒ 一个写法两种语义。现在：名字是形参 ⇒ 命名实参；
> 名字不是形参 ⇒ 报错并列出可用形参（顺带提示"想赋值就加括号 / 想比较写 `==`"）。

#### 命名实参 `f(b = 2, a = 1)`（2026-11-02）

调用本模块的脚本函数时，可以按**形参名**传参，顺序随意，也可以和位置实参混用
（位置实参必须写在前面）：

```leno
func draw(int x, int y, int w, int h): int { return x + y + w + h }

draw(10, 20, w = 100, h = 50)   // 位置 + 命名
draw(h = 50, w = 100, y = 20, x = 10)   // 全命名、顺序随意

// 配合默认参数：只覆盖想改的那几个
func box(int x, int y, int w = 200, int h = 100): int { return w * h }
box(0, 0, h = 50)               // w 用默认 200、h 覆盖成 50
box(0, 0, w = 300, h = 50)      // 中间的 w 也能跳过（有字面量默认值即可）
```

> **规则**
> - 位置实参**必须在**命名实参前面（`f(a = 1, 2)` 报错）；
> - 同一个形参不能既按位置又按名字给（报"被指定了两次"）；
> - 名字写错 ⇒ 报错并列出该函数的全部形参名；
> - 中间形参可以跳过，但被跳过的那一个必须有**字面量默认值**（`= 2` / `= ""` / `= false` / `= null`）；
> - **求值顺序按书写顺序**（`draw(h = f1(), w = f2())` 先算 f1 再算 f2），
>   不是按形参顺序 —— 有副作用的实参可以放心按阅读顺序写。
> **限制（第一版）**：只支持**本模块的脚本函数**；方法调用（`obj.m(x = 1)`）、
> 跨模块调用（`m.f(x = 1)`）、内置/native 函数（`maths.max(a = 1)`）暂不支持，
> 会直接报错。**实现上实参会按形参名重排以复用位置传参的链路**，但求值顺序
> 由独立的求值表保留（见 `Ast::call.arg_eval`），所以重排不会改变副作用顺序。

### 比较运算符

```leno
==  !=  <  >  <=  >=    // 比较运算符
```

### 逻辑运算符

`and`、`or`、`not` 是逻辑运算符，具有**短路求值**特性，且**返回实际值**（Python 风格）：

```leno
main() {
    // and: 两个都为真时返回最后一个值，否则返回第一个假值
    1 and 2               // 2
    1 and 0               // 0
    "" and "hello"        // "hello"（⚠ 空字符串是**真值**，不是假值）
    0 and "hello"         // 0（0 才是假值）
    null and "hello"      // null

    // or: 返回第一个真值，都为假时返回最后一个值
    1 or 0                // 1
    0 or "hello"          // "hello"
    "" or "default"       // ""（⚠ 空串为真，**不会**回退）
    null or "default"     // "default"

    // not: 返回 bool
    not true              // false
    not false             // true
    not 0                 // true（0 是假值）
    not 1                 // false（1 是真值）
}
```

> **⚠️ 注意：`and`/`or`** **返回的是实际值，不一定是 bool**
>
```leno
var result = 1 and 2    // result 是 2（int），不是 true
var x = 0 or "hi"       // x 是 "hi"（string），不是 true
```

**⚠️ 注意：`and`/`or`** **的返回类型由编译器推断**

- 常量折叠：`1 and 2` → 编译器知道结果是 2，推断为 `int`
- 常量传播：`var x = 1; x and 2` → 编译器追踪 x=1，推断为 `int`
- 不确定时：函数参数等无法追踪 → 回退为 `bool`

```leno
func test(any x) {
var r = x and 2     // r 推断为 bool（编译器不确定 x 的值）
}
```

### 短路求值

```leno
main() {
    func sideEffect(any msg) {     // ⚠ 形参**必须带类型**（无类型写法 `func f(msg)` 会报「期望参数名」✗）
        print("执行了: " + msg)
        return true
    }

    // and 短路：第一个为假时不再执行第二个
    false and sideEffect("and")   // 不会执行 sideEffect

    // or 短路：第一个为真时不再执行第二个
    true or sideEffect("or")      // 不会执行 sideEffect
}
```

### 运算符类型规则

> **⚠️ 重要：bool 和 null 不能参与算术运算**
>
```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
true + 1         // ❌ 编译错误：bool 类型不能参与算术运算
true - 1         // ❌ 编译错误
"hello" - "lo"   // ❌ 编译错误：string 类型不能参与减法
"hello" * 2      // ❌ 编译错误：string 类型不能参与乘法
null + 1         // ❌ 编译错误：null 类型不能参与算术运算
int? a = null
a + 1            // ⚠️ 编译警告：nullable 值类型参与运算，可能为 null
```

**`+`** **特殊规则：** 一边是 string 时，自动转为字符串拼接：

```leno
"hello" + " world"   // "hello world"
"hello" + 42         // "hello42"
42 + "hello"         // "42hello"
```

**`==`** **规则：** int 和 float 做数值比较，其他类型严格匹配：

```leno
1 == 1.0          // true（数值比较）
"1" == 1          // false（类型不同）
true == 1         // false（类型不同）
null == 0         // false
null == null      // true
```

**`<`** **`>`** **规则：** 禁止跨类型比较：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
1 < "2"           // ❌ 编译错误：无法比较 int 和 string
true < false      // ❌ 编译错误：bool 类型不能比较大小
1 < 2.0           // ✅ int 和 float 可以比较
"abc" < "def"     // ✅ 字典序比较
```

### 隐式类型转换规则

Leno 允许部分类型之间的**隐式转换**，规则如下：

| 转换方向 | 允许 | 说明 |
|---------|:---:|------|
| `int` → `float` | ✅ | 自动类型提升，无精度损失 |
| `int` ↔ `bigint` | ✅ | int48 与 BigInt 双向兼容 |
| `bigint` → `float` | ✅ | 自动提升 |
| `bool` → `int` | ✅ | `true` → `1`，`false` → `0` |
| `bool` → `float` | ✅ | `true` → `1.0`，`false` → `0.0` |
| `bool` → `bigint` | ✅ | `true` → `1`，`false` → `0` |
| `float` → `int` | ❌ | 需用 `_int()` 显式转换（截断小数） |
| `int` → `bool` | ❌ | 需用 `_bool()` 显式转换 |
| `string` → `int`/`float` | ❌ | 需用 `_int()` / `_float()` 显式转换 |

> **⚠️ bool 不能直接参与算术运算**
>
> bool 虽然可以隐式转为 int，但**不能直接参与算术运算**（`+`、`-`、`*`、`/` 等）。
> 如需运算，先赋值给 int 变量或用 `as int` / `_int()` 转换：
>
```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
true + 1           // ❌ 编译错误：bool 不能参与算术运算
int a = true       // ✅ 隐式转换，a = 1
a + 1              // ✅ 结果为 2
(true as int) + 1  // ✅ 显式转换后运算，结果为 2
_int(true) + 1     // ✅ 同上
```

**适用场景**：bool 隐式转 int 常用于赋值、传参、数组/字典初始化等场景：

```leno
int count = true          // count = 1
float ratio = false       // ratio = 0.0
Array[int] flags = [true, false, true]  // [1, 0, 1]
Dict[string, int] m = {"ok": true, "fail": false}  // {"ok": 1, "fail": 0}
```

### 成员检查运算符 (in / not in)

`in` 和 `not in` 用于检查成员关系：

```leno
main() {
    // 数组成员检查
    var arr = [1, 2, 3, 4, 5]
    if 3 in arr {
        print("3 在数组中")
    }
    if 10 not in arr {
        print("10 不在数组中")
    }

    // 字典成员检查（检查 key）
    var dict = {"a": 1, "b": 2}
    if "a" in dict {
        print("键 'a' 存在")
    }
    if "z" not in dict {
        print("键 'z' 不存在")
    }

    // int 键字典成员检查
    var id_map = {1: "张三", 2: "李四"}
    if 1 in id_map {
        print("键 1 存在")
    }

    // 字符串子串检查
    var str = "hello world"
    if "world" in str {
        print("包含 'world'")
    }
    if "xyz" not in str {
        print("不包含 'xyz'")
    }
}
```

### 安全访问运算符 `?.`

`?.` 用于安全地访问可空类型的字段或方法——当对象为 null 时，整个表达式返回 null 而不报错：

```leno
struct Font {
    int size = 14
    func set_size(int s) { size = s }
}

struct Widget {
    Font? _font
    string name = ""

    func try_set_size(int s) {
        // 旧写法：手动 null 检查
        // if _font != null { _font.set_size(s) }

        // 新写法：?. 安全调用
        _font?.set_size(s)          // _font 为 null 时跳过，不为 null 时调用
    }

    func try_get_size(): int {
        // 旧写法
        // if _font != null { return _font.size }

        // 新写法 A：?. + if 处理可空
        int? s = _font?.size        // _font 为 null 时 s = null，否则 s = 字段值
        if s != null { return s as int }
        return 0

        // 新写法 B：?. 配合 ?? 一步到位（推荐）
        // return _font?.size ?? 0
    }
}
```

#### 两种形式

| 形式 | 语法 | 返回类型 | 说明 |
|------|------|---------|------|
| 安全字段访问 | `expr?.field` | `FieldType?` | 访问字段，null 时返回 null |
| 安全方法调用 | `expr?.method(args)` | `ReturnType?` | 调用方法，null 时跳过并返回 null |

> **★ 可空性与接收者一致（2026-10-12 收敛，见 `待办与路线图.md` §T3）**：上表的 `?` 是
> **接收者可空时**的结果；接收者**非可空**时（如 `var w = new W()` 之后写 `w?.go()`），
> `?.` 等价于 `.`，结果**不带 `?`** ✓ —— 以前一律标成可空，会让"明明不可能为 null"的值
> 被当成可空而假报（典型：`asyncs.is_done(w?.go())` 报「可空值不能直接传」✗）。
> 一句话：**`a?.b` 可能为 null ⇔ `a` 可能为 null**（`b` 自身可不可空另算 ✓）。

#### 链式调用

`?.` 支持链式使用：

```leno
struct Config {
    Font? font
}

struct App {
    Config? cfg

    func get_font_size(): int {
        // 链式安全访问：cfg?.font?.size
        // 任何一环为 null 都安全返回 null
        int? s = cfg?.font?.size
        if s != null { return s as int }
        return 14
    }
}
```

#### 注意事项

> **⚠️ `?.` 返回可空类型**
>
> `expr?.method()` 的返回类型是 `ReturnType?`（可空），即使原方法返回非空类型。
> 如果需要非空值，推荐配合 `??`，也可用 `if != null`：
>
```leno
Font? f = _widget?._font        // 类型是 Font?，不是 Font
int? s = _font?.size            // 类型是 int?，不是 int

// 推荐：?? 直接出非空值
print(_font?.size ?? 0)

// 也可：if 检查后 as 转换
if s != null { print(s as int) }
```

**⚠️ `?.` 不适用于回调调用**

`?.` 仅支持字段访问和方法调用，不支持函数字段的可空调用：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
struct Button {
func(float):void? _onClick

// ❌ 不能用 _onClick?.(value)  —— 语法不支持
if _onClick != null { _onClick(value) }   // ✅ 正确写法
}
```

**⚠️ 复合条件仍需 `if`**

当 null 检查需要与其他条件组合时，`?.` 无法替代：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// ❌ 无法用 ?. 表达
if _font != null and _font.ok { fnt.releaseFont(_font) }

// ✅ 保持 if 写法
```

同理，`if x != null { x.method(); x = null }` 这种有副作用的模式也不能用 `?.` 简化。

#### 配合 `??` 一步到位

`?.` 返回可空类型，`??` 提供默认值，两者配合是最实用的组合：

```leno
struct SpinBox {
    Edit? _edit

    // 返回字符串：?. 获取值，?? 提供 null 时的默认值
    func get_text(): string {
        return _edit?.get_text() ?? ""
    }

    // 返回 bool：?. 获取值，?? false 保证非空
    func is_editing(): bool {
        return _edit?.is_focused() ?? false
    }
}
```

> **💡 一行替换两行**：传统写法需要 `if xxx == null { return "" }` 再 `return xxx.get_text()`，`?.` + `??` 一行搞定，且类型推断正确，无需 `as` 转换。

> **⚠️ `?.` 只对 struct/face 类型可靠**：对 `clib`（`ffi.Library`）用 `?.` 虽然**能编译**，
> 但运行期会报「类型 object 上不存在方法」。判断 `lib()` 是否加载成功仍需 `if` 守卫：
```leno
sdl3 l = lib()
if l == null { return false }  // clib 类型别用 ?.
return l.SDL_Init(flags)
```

### 空值合并运算符 `??`

`??` 是空值合并运算符：当左侧为 **null** 时返回右侧的值，左侧非 null 时返回左侧的值。它是短路求值的。

```leno
struct Font {
    int size = 14
}

struct Widget {
    Font? _font
    float _fontSize = 15.0

    func get_font(): Font {
        // 旧写法：手动 null 检查 + else
        // if _font != null { return _font as Font }
        // return acquireFontAuto(_fontSize)

        // 新写法：?? 一行搞定
        return _font ?? acquireFontAuto(_fontSize)
    }

    func get_size(): int {
        // 旧写法
        // var s = _font?.size
        // if s != null { return s as int }
        // return 14

        // 新写法：?. 配合 ??
        return _font?.size ?? 14
    }
}
```

#### 与 `or` 的区别

`or` 也会在左值为 null 时返回右值，但它对**所有假值**（0、0.0、false、""、null）都生效。`??` 只对 **null** 生效：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
float? val = 0.0

val or 1.0     // 1.0 —— ❌ 0.0 被当成假值，错误地回退
val ?? 1.0     // 0.0 —— ✅ 0.0 不是 null，保留原值

bool? flag = false

flag or true   // true  —— ❌ false 被当成假值，错误地回退
flag ?? true   // false —— ✅ false 不是 null，保留原值
```

> **💡 何时用 `or`，何时用 `??`？**
>
> | 场景 | 推荐 | 原因 |
> |------|------|------|
> | null fallback（如果为 null 就用默认值） | `??` | 只对 null 生效，0.0/false 不会被误判 |
> | 真值选择（第一个真值） | `or` | 需要 0 / 0.0 / false / null 也触发回退（⚠ 空串 / 空数组 / 空字典是**真值**，不会回退） |
> | `Dict.get("key", default)` | `get` | 已有内置默认值机制，无需 `??` |

#### 类型推断

`??` 的类型推断规则：

- `Type ?? Type` → `Type`（消除可空性）
- `Type? ?? Type` → `Type`（左侧可能为 null，右侧一定不为 null，结果一定不为 null）
- `Type? ?? Type?` → `Type?`（两侧都可能为 null，结果仍可能为 null）

```leno
Font? f = _font
Font  defaultFont = acquireFontAuto(15)

var result = f ?? defaultFont   // 类型推断为 Font（非空）
```

#### 运算符优先级

`??` 的优先级介于 `or` 和赋值之间：

```text
or        （最低）
??
= += -=   （赋值）
```

这意味着 `a ?? b or c` 解析为 `a ?? (b or c)`，而 `a = b ?? c` 解析为 `a = (b ?? c)`。

#### 注意事项

> **⚠️ `??` 是短路求值**
>
> 当左侧非 null 时，右侧**不会执行**：
>
```leno
// acquireFontAuto 只有在 _font 为 null 时才会被调用
var f = _font ?? acquireFontAuto(15)
```

**⚠️ `??` 不适用于回调调用**

`??` 用于值合并，不能替代回调的 null 检查：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
func(float):void? _onChange

// ❌ 不能用 _onChange ?? func(v) { }  —— 语义不对
if _onChange != null { _onChange(value) }   // ✅ 正确写法
```

#### 空值合并赋值 `??=`（2026-11-02）

`lhs ??= rhs` 是"**只在 lhs 为 null 时才写入**"的复合赋值：

```leno
int? a = null
a ??= 3
print(a)        // 3   —— 是 null，写入

int? b = 7
b ??= rhs()     // 非 null ⇒ 保持不变，且 **rhs 一次都不调用**
print(b)        // 7
```

- **等价于** `if lhs == null { lhs = rhs }`，**右侧惰性求值**（与 `??` 的短路一致）；
- **写完之后 lhs 视为非空**：同一路径上再拿它做算术，不会刷「nullable 值类型参与算术运算」
  的警告（2026-11-03 起）。一旦又被普通赋值覆盖（`a = 别的可空值`），警告照旧回来；
- 支持变量 / 顶层 `var` / 闭包捕获的变量 / struct 字段 / 下标（`d["k"] ??= 1`），
  且左值只求值一次（下标不会算两遍）；
- 用在**表达式位置**时返回写入后的值：`var e = (d ??= 11)` ⇒ `e == 11`；
- **目标必须可空**：`int a = 0; a ??= 1` 直接编译报错（恒不生效，100% 是笔误）。

> 典型用法：给"可能没传的参数/可能缺的配置项"补默认值
```leno
Dict opts = load_opts()
opts["w"] ??= 360
opts["h"] ??= 200
```

### 运算符示例

```leno
main() {
    // 算术运算
    var a = 10
    a += 1;  print(a)     // 11
    a -= 3;  print(a)     // 8
    a *= 2;  print(a)     // 16

    // 位运算
    var b = 5       // 二进制 101
    var c = 3       // 二进制 011
    print(b & c)    // 1  (001)
    print(b | c)    // 7  (111)
    print(b ^ c)    // 6  (110)
    print(~b)       // -6

    // 位移
    var d = 8       // 二进制 1000
    print(d << 2)   // 32 (100000)
    print(d >> 2)   // 2  (10)

    // 逻辑右移 >>>
    var neg = -1
    print(neg >> 1)    // -1（算术右移，高位补 1）
    print(neg >>> 1)   // 140737488355327（逻辑右移，高位补 0）

    // 复合赋值
    var x = 10;  x %= 3;  print(x)  // 1
    var y = 5;   y &= 3;  print(y)  // 1
    var z = 5;   z |= 2;  print(z)  // 7
    var w = -1;  w >>>= 8; print(w) // 1099511627775
}
```

***


## 控制流

### if 条件语句

```leno
main() {
    var score = 85

    if score >= 90 {
        print("优秀")
    } else if score >= 80 {
        print("良好")
    } else if score >= 60 {
        print("及格")
    } else {
        print("不及格")
    }
}
```

### eif 简写（else if 的简写）

`eif` 是 `else if` 的缩写，功能完全相同，可以混用：

```leno
main() {
    var a = 10

    if a == 11 {
        print(11)
    } eif a == 12 {         // eif 等同于 else if
        print(12)
    } else if a == 10 {     // 也可以继续用 else if
        print(10)
    } else {
        print("未知")
    }
}
```

### 类型守卫（Type Guard）

使用 `is` 检查类型，在 if 块内自动收窄：

```leno
main() {
    var a = 100     // a 是 int

    if a is int {
        print("进入 int 分支")
        int result = a + 100
        print("result = " + result)
    }

    // 否定类型守卫
    if a not is string {
        print("a 不是字符串")
    }

    // null 检查
    var b = null
    if b is null {
        print("b 是 null")
    }
}
```

> **⚠️ 注意：类型守卫只在 if 块内有效**
>
```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
func test(any x) {
if x is int {
int n = x     // ✅ 守卫内 x 是 int
}
int m = x        // ❌ 报错：离开 if 后 x 恢复为 any
}
```

**⚠️ 注意：`or`** **条件不收窄类型**

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
func test(any x, any y) {
if x is int or y is string {
int n = x      // ❌ 报错：or 条件下不收窄
}
}
```

**原因**：`or` 的短路语义意味着两侧条件不一定都成立，无法保证类型安全。
编译器检测到 `or` 条件中包含类型守卫时，会发出**编译警告**提醒不会触发收窄。

#### Dict 字段访问类型守卫

类型守卫支持对 Dict 字段进行收窄，语法为 `obj.field is Type`：

```leno
var s = {name: "张三", age: 25, scores: [85, 90, 78]}

// 单个字段守卫
if s.age is int {
    int age = s.age        // ✅ s.age 被收窄为 int
    print(age)
}

// 多个字段守卫（and 连接）
if s.name is string and s.age is int {
    string name = s.name   // ✅ s.name 被收窄为 string
    int age = s.age        // ✅ s.age 被收窄为 int
}

// 循环内的字段守卫
int totalAge = 0
for students to s {
    if s.age is int {
        totalAge = totalAge + s.age   // ✅ s.age 被收窄为 int
    }
}
```

**嵌套字段守卫**：对于嵌套字段（如 `data.inner.count`），需要通过中间变量逐层守卫：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// 注意：字典字面量会推出精确的嵌套类型（这里是 Dict[string, Dict[string, int]]），
// 所以 `data.inner.count` 本来就是 int，不需要守卫。
// 下面用 Dict[string, any] 模拟"值类型未知"的 JSON 场景：
Dict[string, any] data = {inner: {count: 5}}

// ❌ 不支持直接嵌套字段守卫（data.inner 是 any，再往下取 count 就报错）
if data.inner.count is int {
    int n = data.inner.count
}

// ✅ 使用中间变量逐层守卫
if data.inner is Dict {
    var inner = data.inner
    if inner.count is int {
        int count = inner.count   // ✅ 被收窄为 int
    }
}
```

**字段守卫收窄规则：**

| 写法 | 是否收窄 | 说明 |
|------|---------|------|
| `if x is int` | ✅ 收窄 `x` | 简单变量守卫 |
| `if s.age is int` | ✅ 收窄 `s.age` | Dict 字段守卫 |
| `if s.name is string and s.age is int` | ✅ 同时收窄 | 多字段守卫 |
| `if data.inner.count is int` | ❌ 不收窄 | 嵌套字段暂不支持（`data.inner` 为 `any` 时） |
| `if s.age is int or s.name is string` | ❌ 不收窄 | or 条件不收窄 |

#### 类型守卫的无效场景

以下场景中类型守卫**不会**收窄类型：

**1. `is` 表达式赋值给变量后不能收窄：**

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
func test(any b) {
    var is_int = b is int   // is_int 是 bool 变量
    if is_int {
        int n = b           // ❌ 无法收窄，b 仍是 any
    }
}
```

**2. 函数返回的 bool 不能用于收窄：**

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
func check_type(any x):bool {
    return x is string
}

func test(any c) {
    if check_type(c) {
        string s = c        // ❌ 无法收窄，c 仍是 any
    }
}
```

**3. 闭包内 any 参数保持 any（无守卫时不收窄）：**

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
func test(any x) {
    func inner() {
        print(type(x))      // "any"
        int a = x           // ❌ 错误：无法将 any 赋值给 int
    }
    inner()
}
test(42)
```

> **原因**：闭包捕获 `any` 参数时，如果没有类型守卫，`x` 保持 `any` 类型。

**4. struct 字段的类型守卫（已支持）：**

`if _content is HBox` 现在**会**把字段收窄为 `HBox`（2026-11-05 实测），可以直接调用 `HBox` 的方法：

```leno
struct ScrollView impl Widget {
    Widget _content
    // ...

    func _bind_window(Ptr[u8] hwnd) {
        if _content is HBox {
            _content._bind_window(hwnd)   // ✅ 字段已收窄为 HBox
        }
    }
}
```

> **⚠️ 收窄后别在同一个分支里改写这个字段**：编译器不会因为块内重新赋值就收回收窄
> （`_content = new HBox()` 之后仍按 `HBox` 检查）。需要"先确认、再替换"的场景，
> 仍建议先把字段取到局部变量，或用 `== null` 判空而不是类型守卫。

**旧版本（早期编译器）不收起 struct 字段**，需要先赋给局部变量；下面的写法仍然通用，也更好读：

```leno
func _bind_window(Ptr[u8] hwnd) {
    Widget c = _content         // 赋给局部变量
    if c is HBox {
        c._bind_window(hwnd)    // ✅ 局部变量收窄
    }
}
```

#### `is Array` 的特殊行为

`is Array` 匹配**所有数组类型**（包括 `Array[int]`、`Array[string]` 等），但**不会收窄类型**：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
var arr = [1, 2, 3]      // arr 是 Array[int]
if arr is Array {         // ✅ 匹配成功
    arr.add("hello")      // ❌ 错误：期望 int，传入 string
}
```

原因：`is Array` 只确认是数组，不确认元素类型，所以保持原类型 `Array[int]`。

**多分支数组类型守卫**（用泛型数组类型收窄）：

```leno
func process(any arr) {
    if arr is Array[int] {           // 检查是否为 int 数组
        arr.add(1)                   // ✅ 可以添加 int
    } else if arr is Array[string] { // 检查是否为 string 数组
        arr.add("hello")             // ✅ 可以添加 string
    } else {
        print("其他类型")
    }
}
```

#### 泛型收窄的取值类型差异

收窄成裸 `Array` / `Dict` 和带泛型参数的 `Array[int]` / `Dict[string, int]`，取出元素的类型**不同**：

| 收窄目标类型 | 取出元素/值的类型 | 是否能直接使用 |
|-------------|------------------|--------------|
| `Array`（裸） | `any` | ❌ 需再收窄或强转 |
| `Array[int]` | `int` | ✅ 可直接算术 |
| `Dict`（裸） | `any` | ❌ 需再收窄或强转 |
| `Dict[string, int]` | `int` | ✅ 可直接算术 |

```leno
// 裸 Array：arr[0] 是 any，需再收窄
if x is Array => arr {
    if arr[0] is int {
        return arr[0]        // ✅ arr[0] 已收窄为 int
    }
}

// Array[int]：arr[0] 直接是 int，可算术
if x is Array[int] => arr {
    return arr[0] + 1       // ✅ 无需再收窄
}

// 裸 Dict：d["a"] 是 any，需再收窄
if x is Dict => d {
    if d["a"] is int {
        return d["a"]       // ✅ d["a"] 已收窄为 int
    }
}

// Dict[string, int]：d["a"] 直接是 int，可算术
if x is Dict[string, int] => d {
    return d["a"] + 1       // ✅ 无需再收窄
}
```

> **⚠️ `Array[int]` 是运行时全元素检查**
>
> `x is Array[int]` 会检查数组的**每个元素**是否为 `int`，混入其他类型即为 `false`。
> 想只匹配"首个元素是 int"，应使用元素级收窄：`if x is Array => arr { if arr[0] is int { ... } }`

#### 数组/字典索引收窄

类型守卫支持对**数组索引**和**字典键**进行收窄，语法为 `arr[i] is Type`、`d["key"] is Type`：

```leno
var arr = [10, "hello", 3.14]

// 数组索引收窄
if arr[0] is int {
    int n = arr[0] + 1       // ✅ arr[0] 已收窄为 int，可算术
}

// 字典键收窄
var d = {"name": "张三", "age": 25}
if d["age"] is int {
    int age = d["age"]       // ✅ d["age"] 已收窄为 int
}
```

**支持的索引类型：**

| 索引形式 | 示例 | 守卫符号 |
|---------|------|---------|
| 数字常量 | `arr[0]`、`arr[10]` | `"arr[0]"`、`"arr[10]"` |
| 字符串常量 | `d["name"]` | `"d[name]"` |
| 变量索引 | `arr[i]` | `"arr[i]"` |

**多索引 + `and` 短路收窄：**

```leno
if x is Array => arr {
    // and 短路：两个索引同时收窄
    if arr[0] is int and arr[1] is int {
        return arr[0] + arr[1]   // ✅ 两个都已收窄为 int
    }
    // 大索引也支持
    if arr[10] is int {
        return arr[10] + 100     // ✅ arr[10] 已收窄为 int
    }
}
```

#### 连续索引收窄

类型守卫支持**连续索引**收窄，语法为 `a[0]["key"] is Type`，在 `if` 块内 `a[0]["key"]` 自动收窄为 `Type`：

```leno
var data = [{"name": "张三", "age": 25}]

// 连续索引收窄：a[0]["name"] is string
if data is Array and data[0] is Dict and data[0]["name"] is string {
    string name = data[0]["name"]   // ✅ data[0]["name"] 已收窄为 string
    print(name)
}

// 连续索引收窄为 int
if data is Array and data[0] is Dict and data[0]["age"] is int {
    int age = data[0]["age"]        // ✅ data[0]["age"] 已收窄为 int
    print(age)
}

// 连续索引 + and 链（同时收窄多个字段）
if data is Array and data[0] is Dict and data[0]["name"] is string and data[0]["age"] is int {
    print(data[0]["name"])          // ✅ string
    print(data[0]["age"])           // ✅ int
}

// 连续索引 + => 绑定
if data is Array => a and a[0] is Dict and a[0]["name"] is string {
    return a[0]["name"]             // ✅ 已收窄为 string
}

// 连续索引收窄传导到局部变量
if data is Array and data[0] is Dict and data[0]["age"] is int {
    var n = data[0]["age"]          // ✅ n 继承 int 类型
    return n + 100                  // ✅ 可算术
}
```

> **原理**：编译器在符号表中创建 `"a[0][key]"` 格式的守卫符号，类型推断访问 `a[0]["key"]` 时会查到该守卫符号并返回收窄后的类型。

### `=>` 绑定语法（类型守卫 + 变量绑定）

`=>` 是类型守卫的增强版，一次性解决三个问题：**临时变量泄漏**、**重复求值**、**冗余 `as` 转换**。

#### 基本语法

```leno
if expr is Type => var {
    // var 在块内就是 Type 类型，不需要 as
    // expr 只求值一次
    // var 只在 {} 内存在，外面访问不到
    use(var)
}
```

#### 写法对比

| 旧写法（不用 =>） | 新写法（用 =>） |
|---|---|
| `var a = expr`<br>`if a is Type {`<br>`&emsp;use(a as Type)`<br>`}` | `if expr is Type => a {`<br>`&emsp;use(a)`<br>`}` |

核心差异：
- `a` **只在 if 的 `{}` 里面存在**，外面看不到
- `expr` **只求值一次**，即使带副作用也安全
- `a` 的类型**已经是 Type**，不需要 `as`

#### 使用示例

**1. 函数返回 nullable 的解包：**

```text
// 【签名示意】`{ ... }` 表示"实现略"，整块不能直接跑；
// 这一节要看的是 @optkeys 对**字典键**的校验。
func selectOne(HtmlNode root, string selector): HtmlNode? { ... }

// 旧写法：临时变量 + as 强转
HtmlNode? opt = selectOne(root, "title")
if opt != null {
    return cleanText(opt as HtmlNode)
}

// 新写法：=> 绑定
if selectOne(root, "title") is HtmlNode => title {
    return cleanText(title)
}
```

**2. 泛型容器取值：**

```leno
// 旧写法
var val = queue.shift()    // 返回 T?
if val != null {
    process(val as Token)
}

// 新写法
if queue.shift() is Token => tok {
    process(tok)
}
```

**3. 数组遍历解包：**

```leno
var arr = [10, "hello", 3.14]
int sum = 0
for arr to item {
    if item is int => n {
        sum = sum + n     // n 已经是 int，不需要 as
    }
}
```

**4. 嵌套绑定：**

```leno
func process(any x): int {
    if x is int => a {
        if "hello" is string => b {
            print(a)       // a 是 int
            print(b)       // b 是 string
        }
    }
    return 0
}
```

**5. struct 类型绑定：**

```text
// 【签名示意】`{ ... }` 表示"实现略"，整块不能直接跑；
// 这一节要看的是 @optkeys 对**字典键**的校验。
struct Point {
    int x
    int y
}

func make_point(): any { ... }

if make_point() is Point => p {
    print(p.x)             // p 已经是 Point，直接访问字段
    print(p.y)
}
```

**6. 带 else 分支：**

```leno
func classify(any x): int {
    if x is int => n {
        return n           // 匹配 int，n 已绑定
    } else {
        return 0           // 不匹配，n 不存在
    }
}
```

#### 什么时候用 `=>`，什么时候不用

| 场景 | 是否适合 | 说明 |
|------|---------|------|
| 函数返回 `T?`，需要解包 | ✅ 适合 | `if parse() is HtmlNode => node` |
| 泛型容器取出 nullable | ✅ 适合 | `if queue.shift() is Token => tok` |
| 类型转换前先守卫 | ✅ 适合 | `if obj is Admin => admin` |
| 值判断（`> 0`、`== ""`） | ❌ 不适合 | `=>` 只管类型，不管值 |
| 需要在 else 里也用变量 | ❌ 不适合 | `=>` 绑定的变量在 else 里不存在 |
| 变量需要在 if 外面继续用 | ❌ 不适合 | 作用域只在 true 分支内 |

#### 容易踩的坑

**坑 1：else 里访问不到绑定变量**

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
if arr[i] is int => a {
    print(a)      // ✅ 可以
} else {
    print(a)      // ❌ 编译错误，a 不存在
}
print(a)          // ❌ 编译错误，a 不存在
```

**坑 2：和外层变量同名会遮蔽**

```leno
int a = 10
if x is int => a {       // 这里的 a 是新的，外面那个 a 被盖住了
    print(a)             // 输出的是 x 的值，不是 10
}
print(a)                 // 输出 10，外面的 a 还在
```

> **建议**：`=>` 后面的变量名尽量取有意义的名字，别偷懒用 `a`、`x`、`tmp`。

**坑 3：表达式只执行一次**

```leno
// 假设 getToken() 每次调用都推进游标
if getToken() is Token => t1 {
    // t1 是第一个 token
}

// 下面再调用 getToken() 拿到的是第二个 token
if getToken() is Token => t2 {
    // t2 是第二个 token，没问题
}
```

> 这其实是好处——`=>` 保证表达式不会偷偷多调用。

**坑 4：别在 `=>` 后面再 `as`**

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// 多此一举
if x is Admin => a {
    var b = a as Admin   // ❌ a 已经是 Admin 了
}
```

> **一句话总结**：看到 `is` + `as` 同时出现，或者 `?` 类型先判 null 再强转，就换成 `=>`。

#### `and` 链 + `=>` 绑定

`=>` 绑定可以和 `and` 守卫链配合使用，实现"先绑定容器，再收窄元素"的一步到位写法：

```leno
// ✅ => 绑定 + and 链：先绑定 Array，再收窄 arr[0] 为 float
if x is Array => a and a[0] is float {
    return a[0] + 0.1      // ✅ a 是 Array，a[0] 已收窄为 float
}

// ✅ 也支持 int、string 等
if x is Array => a and a[0] is int {
    return a[0] + 1        // ✅ a[0] 已收窄为 int
}

if x is Array => a and a[0] is string {
    return a[0] + "!"      // ✅ a[0] 已收窄为 string
}
```

**多条件 and 链（3 个以上条件）：**

`and` 链不限于两个条件，可以串联多个类型守卫，实现一步到位的多类型解包：

```leno
// ✅ 四条件 and 链：Array 绑定 + float + int + Dict 三种元素同时收窄
func test_multi_chain(any x): int {
    if x is Array => a and a[0] is float and a[1] is int and a[2] is Dict {
        var d = a[2]                    // ✅ d 继承 Dict 类型
        if d["val"] is int {
            return _int(a[0]) + a[1] + d["val"]   // ✅ 全部已收窄
        }
    }
    return -1
}

// ✅ Dict 多键 and 链：同时收窄多个字段
func test_dict_multi_key(any x): string {
    if x is Dict => d and d["name"] is string and d["age"] is int {
        return d["name"]                // ✅ d["name"] 已收窄为 string
    }
    return "NOT_FOUND"
}

// ✅ 三类型 and 链：int + string + float
func test_three_types(any x): string {
    if x is Array => a and a[0] is int and a[1] is string and a[2] is float {
        return a[1] + ":" + _str(_int(a[2]))  // ✅ 全部已收窄
    }
    return "FAIL"
}
```

**`and` 链短路语义：** 条件从左到右依次求值，任一条件为 `false` 则后续条件不再求值。因此可以安全地在右侧条件中引用左侧绑定的变量：

```leno
// a[0] 不是 float 时，后续条件不会执行
if x is Array => a and a[0] is float and a[1] is int {
    // 只有 a[0] 是 float 且 a[1] 是 int 时才进入
    return _int(a[0]) + a[1]
}
```

> **⚠️ `and` 链中 `=>` 绑定的变量只在 `and` 之后的条件和 if 块内有效**
>
> 绑定变量 `a` 在 `and` 之后的 `a[0] is float` 中就可以使用，无需先声明。
> 编译器会在处理 `and` 之前就创建绑定变量的临时作用域。

#### 收窄传导到局部变量

当索引已被守卫收窄后，将其赋值给局部变量，**局部变量会继承守卫类型**：

```leno
// 场景 1：arr[0] is Dict → var d = arr[0] → d 继承 Dict 类型
func test_dict(any a): string {
    if a is Array and a[0] is Dict {
        var d = a[0]        // ✅ d 继承 Dict 类型
        if d["name"] is string {
            return d["name"] // ✅ d["name"] 有守卫
        }
    }
    return "NOT_FOUND"
}

// 场景 2：arr[0] is int → var n = arr[0] → n 继承 int 类型
func test_int(any a): int {
    if a is Array and a[0] is int {
        var n = a[0]        // ✅ n 继承 int 类型
        return n + 100      // ✅ n 可算术
    }
    return -1
}

// 场景 3：d["items"] is Array → var arr = d["items"] → arr 继承 Array 类型
func test_nested(any a): int {
    if a is Dict and a["items"] is Array {
        var arr = a["items"] // ✅ arr 继承 Array 类型
        if arr[0] is int {
            return arr[0] + 1 // ✅ arr[0] 有索引守卫
        }
    }
    return -1
}
```

> **原理**：类型推断在访问 `arr[0]` 时会查到守卫符号 `"arr[0]"` 并返回收窄后的类型，
> 所以 `var d = arr[0]` 中 `d` 的类型自动继承为守卫类型。

### 三元表达式

使用 `if ... then ... else`：

```leno
main() {
    var a = 10
    var b = 20

    // 基本用法
    var max = if a > b then a else b
    print("max = " + max)       // max = 20

    // 带括号
    var min = if (a < b) then a else b
    print("min = " + min)       // min = 10

    // 嵌套
    var c = 15
    var middle = if a > b then (if a > c then a else c) else (if b > c then b else c)

    // 在表达式中使用
    var score = 85
    var grade = if score >= 90 then "A" else (if score >= 80 then "B" else "C")
    print("grade: " + grade)    // grade: B
}
```
<!-- end:三元基础 -->

#### 多分支：`if-eif-else`

三元表达式支持 `eif` 链式分支，类似语句版 `if-eif-else`，但返回一个值：

```leno
var score = 89

// if-eif-else 三元：按区间匹配等级
var grade = if score >= 90 then "A"
            eif score >= 80 then "B"
            eif score >= 60 then "C"
            else "F"
print(grade)  // B
```

> **💡 `then` 是三元表达式的专属标记**：语句版 `if` 不需要 `then`，三元表达式必须写 `then`（包括每个 `eif` 分支）。

**类型规则**：

- 如果 `then` 和 `else` 分支类型相同，返回该具体类型
- 如果类型不同，返回 `any`

```leno
var x = if true then 1 else 2          // ✅ int
var y = if true then 1 else "hello"    // ⚠️ any（类型不同）
int z = if flag then 2 else 1          // ✅ 可直接赋值给 int
```

### switch 多分支

```leno
main() {
    var name = "cc"
    var b = 10

    switch name {
        case "ch", "cc" {       // 多值匹配
            print("ok")
            b = 100
        }
        case "c4" {
            print("c4")
        }
        default {
            print("error")
        }
    }
    print(b)        // 输出100
}
```

> **`break` / `continue` 在 switch 里的语义（2026-11-11 明确并钉住）**：
> - switch **自己是一个 break 目标**：`case` 里写 `break` ⇒ **离开该 switch**
>   （case 本来就不穿透，break 主要用于"提前离开"；循环体里 switch 之后的语句照常执行，
>   循环继续）。与 C 的 switch 一致。
> - `continue` **跳过 switch**，作用于外层循环（switch 不是循环）。
> - 不在循环、也不在 switch 里写 `break` ⇒ 编译期报错（`continue` 同理，只认循环）。
> - 回归用例：`assert/test_switch_control_flow.leno`。

### switch 区间 case `case 1:3`

区间 case 用 **`:`** 表示**闭区间**（两端都含）—— 与切片 `arr[2:8]`、
范围表达式 `x in 0:9` 是**同一个符号、同一个口径**。可以和单值 case、逗号多值 case 混用：

```leno
func grade(int score): string {
    switch score {
        case 0:59 { return "F" }      // 含 0 和 59
        case 60:69 { return "D" }
        case 70:79 { return "C" }
        case 80:89 { return "B" }
        case 90:100 { return "A" }
        default { return "?" }
    }
}

// 混用：单值 / 区间 / 逗号多值
switch v {
    case 1 { print("one") }
    case 2:4 { print("few") }
    case 5, 6 { print("range") }
    default { print("many") }
}

// float 区间同样支持
switch ratio {
    case 0.0:0.5 { print("low") }
    case 0.51:1.0 { print("high") }
    default { print("out") }
}
```

> **为什么是 `:` 而不是别的词**：Leno 里"区间"本来就只有一个符号 —— 切片是
> `arr[2:8]`、范围是 `x in 0:9`，两者都是闭区间。case 头用同一个符号，
> 既省一个关键字，也不用记"这里该用 `to` 还是 `:`"。
> （更早的临时写法 `case 1 to 3` 已废弃，写了会提示改成 `:`。）
>
> 实现上就是比较链里两条比较（`>= 下界` 且 `<= 上界`），另有一条 `OP_IS_NUM` 守卫：
> switch 值是字符串/数组等非数值时**跳过**区间 case（否则 `"hi" < 1` 会抛运行期错误）。

### switch `case is` 类型匹配

`case is` 可以在 switch 中按类型匹配分支，类似 if 类型守卫但在 switch 中更简洁：

```leno
main() {
    var x = "hello"

    switch x {
        case is int {
            print("是整数: " + x)
        }
        case is string {
            print("是字符串: " + x)    // 匹配此分支
        }
        case is float {
            print("是浮点数: " + x)
        }
        case is bool {
            print("是布尔值")
        }
        default {
            print("未知类型")
        }
    }
}
```

**值匹配和类型匹配可以混合使用：**

```leno
func process(any x) {
    switch x {
        case 0 {
            print("零")
        }
        case 1, 2, 3 {
            print("小数字")
        }
        case is int {
            print("其他整数: " + x)
        }
        case is string {
            print("字符串: " + x)
        }
        default {
            print("其他类型")
        }
    }
}
```

**支持的类型：** `int`、`float`、`string`、`bool`、`null`、struct 类型、face 类型等。

```leno
face Shape {
    func area():float
}

struct Circle impl Shape {
    float _radius = 1.0
    func area():float { return 3.14159 * _radius * _radius }
}

struct Rect impl Shape {
    float _width = 1.0
    float _height = 1.0
    func area():float { return _width * _height }
}

func describe(any s) {
    switch s {
        case is Circle {
            print("圆形，面积: " + s.area())
        }
        case is Rect {
            print("矩形，面积: " + s.area())
        }
        case is Shape {
            print("其他形状，面积: " + s.area())
        }
        default {
            print("不是形状")
        }
    }
}
```

> **⚠️ 注意：`case is` 匹配成功后变量类型会被收窄**
>
> `case is` 匹配成功后，变量类型在分支内自动收窄为匹配的类型，可以直接访问 struct 字段、调用 face 方法：
>
```leno
Shape s = new Rect(w=3.0, h=4.0)
switch s {
case is Rect {
// s 被收窄为 Rect，可直接访问 .w .h 字段
print("宽: " + s.w + " 高: " + s.h)
}
case is Circle {
print("半径: " + s.radius)  // 收窄为 Circle
}
default {
print("其他形状")   // 未收窄，s 仍为 Shape
}
}
```

**支持的类型：** `int`、`float`、`string`、`bool`、`null`、`Array`、`Dict`、struct、face、enum 等。

```leno
enum Color { red; green; blue }

main() {
var c = Color
switch c {
case is Color { print("是 Color 枚举") }   // 匹配 enum 定义对象
default { print("其他类型") }
}
}
```

#### `case is` 解构

在 `case is Type` 匹配 struct 类型时，可以在类型名后加括号提取字段值到变量：

```leno
struct Point {
    float x
    float y
}

main() {
    var p = new Point(x = 3.0, y = 4.0)
    switch p {
        case is Point(a, b) {
            // a 获取 x 字段值，b 获取 y 字段值
            print(a)  // 3.0
            print(b)  // 4.0
        }
        default {}
    }
}
```

**解构变量按字段声明顺序对应**：第一个变量对应第一个字段，第二个变量对应第二个字段，依此类推。

解构变量的类型自动推断为对应字段的类型（上例中 `a` 和 `b` 均为 `float`）。

用 `_` 跳过不需要的字段：

```leno
switch p {
    case is Point(_, y_val) {
        // 只提取 y 字段，跳过 x
        print(y_val)  // 4.0
    }
    default {}
}
```

> **提示：** 解构可以和类型收窄结合使用——在 `case is Point(a, b)` 分支中，变量 `p` 同时被收窄为 `Point` 类型，可以直接访问 `p.x`、`p.y`。

#### switch 性能现状（2026-11-02 更正）

**当前 codegen 一律展开成"比较链 + 跳板"**（`gen_switch`）：每个 case 一次比较，命中就跳到对应 case 体。
这里**没有**二分查找，也没有 `OP_SWITCH_LOOKUP` 指令参与（那条约等于空指令，且 codegen 早就不再发它了 ——
之前本节写的"case ≥ 4 自动二分、O(log n)"与实测不符，已删除）。

```leno
// 6 个 int case 的真实字节码（--debug 反汇编）：
// 0008 OP_EQ  A=3 B=1 C=2
// 0020 OP_EQ  ...
// ... 共 6 条 OP_EQ，然后才是跳板区
```

**实践建议**：case 特别多（几十上百）且命中集中在末尾时，比较链是 O(n)。
需要 O(1)/O(log n) 时可以自己写：
- 值域连续 ⇒ 直接 `if v < 10 then table[v] else …`（数组下标）；
- 稀疏但有序 ⇒ 先粗分档（`if v < 100 … eif v < 200 …`）再细分。

> `switch` 的**语义**与优化无关：按「值 + 类型」匹配、命中即跳出、无 fallthrough。

### while 循环

```leno
main() {
    var i = 0
    while i < 10 {
        i++
        if i == 5 {
            break           // 跳出循环
        }
        print(i)
    }
    print("out:" + i)       // out:5
}
```

### for 循环（多种形式）

Leno 的 `for` 循环支持多种遍历形式，包括数字范围遍历、数组遍历、字符串遍历和字典遍历。

**重要规则**（两套端点是**有意设计**，不是疏漏 —— 别去"统一"它们）：
- 范围语法中，`:` 表示**包含**结束值
- `for 10` → 0 到 9（不包含10）
- `for :10` → 0 到 10（包含10）

> **为什么保留两种**：单界（`for N`）是"跑 N 次 / 遍历全部下标"的**安全写法** ——
> `for arr.len() to i` 恰好给出 `0 .. len-1`；双界（`for A:B`）给的是**明确的区间**（两端都含），
> 与切片 `s[a:b]`、数组切片 `arr[a:b]` 的口径一致 ✓。两者互补，所以都留着。
>
> ⚠ **唯一要小心的地方**：双界的上界**别写 `.len()`** —— `for 0 : arr.len() to i` 会多跑一轮
> （`i == len`），体内若用 `arr[i]` 就**必然越界报错**。实测踩过两次，都在
> `leno_gui/系统/screenshot_hotkey.leno`（`_getFont`、以及双击编辑时的字号索引恢复）——
> 两处都写了"没匹配上的兜底"，但兜底根本到不了（越界先报错）。要遍历全部下标就用**单界**形式。
> （这条的编译期提示已在 `docs/Leno语言改进建议.md` 立项，尚未实施。）

#### 基本数字循环

```leno
main() {
    // 循环 n 次，i 从 0 开始到 n-1
    for 5 {
        print("cs")  // 输出 5 次 "cs"
    }

    // 带变量名：循环 5 次，num 从 0 到 4
    for 5 to num {
        print(num)  // 输出: 0 1 2 3 4
    }
}
```

#### 范围循环

**不包含结束值（默认）**：

```leno
// 从 0 到 4（不包含 5）
for 5 to num {
    print(num)  // 输出: 0 1 2 3 4
}
```

**包含结束值（使用冒号）**：

⚠️ 重要：在 Leno 中，`:` 表示范围包含结束值

```leno
// 包含语法：从 0 到 5（包含 5）
for :5 to num {
    print(num)  // 输出: 0 1 2 3 4 5
}

// 完整写法：从 0 到 5（包含 5）
for 0:5 to num {
    print(num)  // 输出: 0 1 2 3 4 5
}

// 从 2 到 5（包含 5）
for 2:5 to num {
    print(num)  // 输出: 2 3 4 5
}
```

**使用变量作为范围**：

```leno
var a = 5
var b = 10

// 从 a 到 b（包含 b）
for a:b to i {
    print(i)  // 输出: 5 6 7 8 9 10
}
```

#### 带步进值的循环

```leno
// 正序步进：从 0 到 5，步进 2（包含 5）
for 0:5:2 to num {
    print(num)  // 输出: 0 2 4
}

// 小数步进：从 0 到 1，步进 0.1（包含 1）
for 0:1:0.1 to num {
    print(num)
    // 输出: 0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0
}
```

#### 倒序遍历

倒序必须显式指定负步进 `-1`。无显式步长时编译器只按**正向**执行（step=+1）；若起始值大于结束值（如 `for 5:0`），循环将**为空、不执行**。因此反向遍历务必写明步长：

```leno
// 倒序：从 5 到 0（包含 0），必须显式写步长 -1
for 5:0:-1 to num {
    print(num)  // 输出: 5 4 3 2 1 0
}

// 指定负步进：从 5 到 0，步进 -2（包含 0）
for 5:0:-2 to num {
    print(num)  // 输出: 5 3 1
}
```

> ⚠️ 注意：`for 5:0 to num`（无步长）在新规则下不会执行（空循环），想要倒序请写 `for 5:0:-1`。

#### 遍历数组

```leno
main() {
    var arr = [1, 2, 3, 4, 5]

    // 遍历元素
    for arr to a {
        print(a)
    }

    // 带索引遍历（第二个变量是索引）
    for arr to item, index {
        print($"{index}: {item}")
    }
}
```

在排序算法中使用：

```leno
func bubble_sort(any arr) {
    var n = arr.len()
    for n - 1 to var i {
        for n - i - 1 to var j {
            if arr[j] > arr[j + 1] {
                var temp = arr[j]
                arr[j] = arr[j+1]
                arr[j+1] = temp
            }
        }
    }
    return arr
}
```

#### 遍历字符串

```leno
main() {
    var str = "cheng8214"

    // 遍历字符
    for str to a {
        print(a)
    }

    // 带索引遍历（第二个变量是索引）
    for str to char, index {
        print($"{index}: {char}")
    }

    // Unicode 字符串遍历（按字符，非按字节）
    var cn = "你好世界"
    for cn to ch {
        print(ch)        // 依次输出：你、好、世、界
    }
}
```

#### 遍历字典

```leno
main() {
    var dict = {name: "cheng", age: 25}

    // 遍历 key
    for dict to key {
        print(key)
    }

    // 遍历 key 和 value（第二个变量是 value）
    for dict to key, value {
        print($"{key}: {value}")
    }
}
```

**int 键字典遍历**：

```leno
main() {
    var id_map = {1: "张三", 2: "李四", 3: "王五"}

    for id_map to id, name {
        print($"{id}: {name}")
    }
    // 输出顺序: 1:张三, 2:李四, 3:王五（按插入顺序）
}
```

**带类型注解的字典遍历**：

```leno
Dict[string, string] d = {id: "11", name: "23"}

for d to key, value {
    // key 类型: string
    // value 类型: string
    string s = value  // 类型安全
    print($"{key}: {s}")
}
```

> **⚠️ 注意：双变量遍历时，第二个变量的含义取决于类型**
>
> - 数组/字符串：第二个变量是**索引**（int）
> - 字典：第二个变量是**值**（value）
>
```leno
for arr to item, index    // index 是 int 索引
for str to char, index    // index 是 int 索引
for dict to key, value    // value 是键对应的值
```

**⚠️ 注意：遍历 any 类型（常见陷阱）**

当遍历对象的类型在编译期未知（`any` 类型）时，`for X to y` 可能**静默不迭代**（不报错也不循环）：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// ❌ 可能静默失败：files 是 any 类型
for files to f { }  // 如果 files 是 any，不会迭代

// ✅ 通用修复：用索引循环替代 for-each
int n = _int(files.len())
for 0 : n - 1 to i {
var f = _str(files[i])
}
```

#### 遍历容器与自定义类型（`impl Iterable`）

`for 结构体 to k, v` 原本是**遍历字段**（k = 字段名）。容器（`LenoContainers` 的 Stack / Queue / LRU…）
想被 `for` 直接遍历元素，靠的是一个**声明**：

```leno
import "Containers" as ct

export face Iterable { func each(): Array }        // 模块里声明的普通 face

export struct Stack[T] impl Iterable {
    func each(): Array[T] { return items }         // 返回什么数组，for 就遍历什么
}

// 使用方
for st to v { }            // impl 了 Iterable ⇒ 遍历元素
for st to v, i { }         // 第二个变量仍是下标
for b to f { }             // 没 impl Iterable 的 struct ⇒ 遍历字段（f = 字段名）
```

`Iterable` 是**语言保留的 face 名**（地位和 `main` 一样：不是关键字，但语言认它）。它的形状固定为
「恰好 1 个方法、无参数、返回 `Array`」，写歪了**编译期报错**；实现别的 face（哪怕形状一样）
**不会**被当成可遍历。

> **⚠️ 遍历中不要修改容器**：`for st to v { st.push(x) }` 在视图路径下会"边加边遍历"
> （实测 5 项能跑到 20 次），`pop` 会跳过元素。要边遍历边改：先把要处理的元素收进临时数组，
> 循环后统一改，或者用游标 `var it = st.iter(); while it.has_next() { … }`。

#### for 循环快速参考表

| 语法 | 说明 | 包含 | 示例输出 |
|------|------|------|---------|
| `for 5` | 循环5次，i从0到4 | 不含 | 0 1 2 3 4 |
| `for 5 to i` | 循环5次，i从0到4 | 不含 | 0 1 2 3 4 |
| `for :5 to i` | i从0到5 | ✅ 包含 | 0 1 2 3 4 5 |
| `for 2:5 to i` | i从2到5 | ✅ 包含 | 2 3 4 5 |
| `for 0:5:2 to i` | i从0到5，步进2 | ✅ 包含 | 0 2 4 |
| `for 5:0:-1 to i` | i从5到0（倒序，需显式步长-1） | ✅ 包含 | 5 4 3 2 1 0 |
| `for arr to item` | 遍历数组 | — | 数组元素 |
| `for arr to item, idx` | 遍历数组带索引 | — | 元素+索引 |
| `for str to char` | 遍历字符串 | — | 每个字符 |
| `for str to char, idx` | 遍历字符串带索引 | — | 字符+索引 |
| `for dict to key` | 遍历字典（键） | — | 每个键 |
| `for dict to key, value` | 遍历字典（键值对） | — | 键+值 |

***


## 函数

### 定义位置与调用顺序

模块级的函数**可以在调用之后定义**：

```leno
var LOG = makeLog()          // 调用写在前面

func makeLog(): Dict {       // 定义写在后面，没问题
    return {"level": 0}
}
```

类型也是精确的 —— 上面 `LOG` 的静态类型就是 `Dict`，可以直接赋给具体类型：

```leno
func makeInt(): int { return 41 }

var G = makeInt()

main() {
    int x = G          // ✅ 通过（G 是 int，不是 any）
}
```

**为什么能这样**：函数定义只是**注册**（编译期登记函数体，不执行），
所以编译器可以先把所有函数排到前面、再执行模块顶层的其他语句。

⚠ **但变量之间不行** —— 变量初始化是**立即执行**的语句，严格按源码顺序：

```leno
var B = A + 1      // ✗ 运行时 A 还是 null
                   //   报「加法运算: null 不能参与运算」

var A = 10
```

想用前面的变量，把声明顺序调过来：`var A = 10` 写在 `var B = A + 1` 之前。

### 函数定义

```leno
// 基本函数（推荐：参数写具体类型）
func add(int a, int b):int {
    return a + b
}

// 带返回类型（推荐）
func multiply(int a, int b):int {
    return a * b
}

// 无返回值
func printHello() {
    print("Hello")
}

main() {
    var result = add(1, 2)
    print(result)
}
```

> **⚠️ `return` 的**换行**规则（2026-11-15 起）**：`return` 后面**同一行**没有表达式，就是**裸 return**
> —— 下一行的内容不会再被吞成返回值。此前 `return` 换行后会继续找表达式，于是
> `return` + `h()` 静默变成 `return h()`（后续代码全成不可达）、`return` + `defer …`
> 报成「期望表达式」✗。多行表达式不受影响：只要表达式**从 `return` 那一行开始**就行。
>
```leno
// ✅ 多行表达式：从 return 行开始
return a +
b

// ✅ 裸 return；后面的语句会被报「不可达代码」
return
print("不会执行")
```

**⚠️ 注意：参数尽量写具体类型，避免裸 `any`**

```leno
// ✅ 推荐：写具体类型
func add(int a, int b):int { return a + b }

// ⚠️ 不推荐：裸 any 参数不做类型检查，运行时可能出错
func add(any a, any b) { return a + b }    // add("a", "b") 不会编译报错，但运行时可能异常

// ✅ 如果必须用 any，请加类型守卫
func add(any a, any b) {
if a is int and b is int { return a + b }
return 0
}
```

`any` **参数永远是** **`any`，不会根据调用推断类型**：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
func test(any x) {
int a = x    // ❌ 报错：any 不能赋给 int
}
test(1)           // x 内部仍然是 any，不是 int
```

### 前向引用

函数可以先调用后定义：

```leno
main() {
    var a = 10
    test()      // 先调用

    func test() {
        print(a)
        test1()     // 也可以嵌套调用
        func test1() {
            print(100)
        }
    }
}
```

struct 也可以前向引用——函数定义在 struct 之前，仍能正常访问字段：

```leno
// ✅ struct 在后，函数在前——编译器预注册字段信息
func makePixel(int r, int g, int b): Pixel {
    var p = new Pixel()
    p.r = r
    p.g = g
    p.b = b
    return p
}

struct Pixel { int r; int g; int b }

main() {
    var p = makePixel(255, 128, 64)
    print(p.r)  // 255
}
```

> **原理**：编译器在语义分析阶段预扫描所有 struct 定义，将字段名和类型提前注册到作用域。函数体内通过 `scope_resolve` 查找类型符号时，能获取已注册的字段信息，从而正确解析字段索引。

### 默认参数

```leno
main() {
    // 基本默认参数
    func add(int x, int y = 10):int {
        return x + y
    }
    print(add(1))       // 11
    print(add(1, 20))   // 21

    // 多个默认参数
    func test(int x, int y = 10, string z = "hi"):string {
        return $"x={x} y={y} z={z}"
    }
    print(test(1))            // x=1 y=10 z=hi
    print(test(1, 20))        // x=1 y=20 z=hi
    print(test(1, 20, "hey")) // x=1 y=20 z=hey
}
```

> **⚠️ 默认参数规则：**
>
> 1. 默认参数必须在必选参数**后面**
> 2. 默认值支持**字面量常量**（int、float、string、bool、null）和**编译期常量表达式**（enum 成员引用、全局变量引用、算术/位运算表达式）
> 3. 默认值类型必须**匹配参数类型**（遵循升级不降级规则）
> 4. `var a` 无默认值时类型为 `any`，`var b = 0` 推断为 `int`
>
```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
func bad(int x = 10, int y) { }      // ❌ 默认参数不能在必选参数前面
func bad2(int x, int y = 3.14) { }   // ❌ float 不能赋给 int（降级）

func ok(any a, any b = 10) {
a         // 编译期 any（无默认值，不推断）
b         // 编译期 int（从默认值 10 收窄）
}
```

**✅ 新特性：默认参数支持常量表达式和全局变量引用**

默认值不再局限于字面量，还支持以下形式：

```leno
enum Flags { ALL = 0xFF; NONE = 0x00 }
int GLOBAL_MAX = 100

func f(int x, int y = Flags.ALL):int { return x + y }       // enum 常量
func g(int x, int y = 10 + 20):int { return x + y }         // 常量表达式
func h(int x, int max = GLOBAL_MAX):int { return x + max }  // 全局变量
func k(int x, int y = Flags.ALL, int z = 5 * 2):int { return x + y + z }  // 混合
```

局部函数（定义在 `main` 或其他函数内部的函数）同样支持这些默认值形式。

### var 速查：变量 vs 参数

**`var` 和 `any` 在不同场景含义完全不同：**

| 场景 | 写法 | 实际类型 | 说明 |
|------|------|------|------|
| **变量声明** | `var x = 1` | `int` | ✅ 根据右边推断具体类型 |
| **函数参数** | `func f(any x)` | `any` | ⚠️ 参数必须用 `any`，不推断！ |
| **函数返回** | `func f()` | `any` | 省略 `:type` 则返回 `any` |

**选择口诀：**

| 场景 | 推荐 | 口诀 |
|------|------|------|
| 变量 | `var x = 值` | "右边有值用 var" |
| 参数 | `int x` / `Array[int] arr` | "参数写清楚" |
| 默认参数 | `int y = 10` | "默认值放末尾" |
| 返回 | `:int` / `:Array[int]` | "返回要声明" |

**any 参数 vs 具体类型参数：**

| 特性 | 具体类型 | any |
|------|:---:|:---:|
| 类型检查 | 编译期 | 运行期 |
| 字段访问 | ✅ | ❌（需 `is` / `as` 收窄） |
| 方法调用 | ✅ | ❌（需 `is` 收窄） |
| 索引访问 | ✅ | ❌（需先收窄到 `Array` / `Dict`） |
| `==` / `!=` 比较 | ✅ | ✅ |
| `<` `>` 大小比较 | ✅ | ❌（需先收窄为具体数值类型） |

需要访问 struct 字段或调用方法 → 具体类型或 `is` 收窄。只需打印/比较 → 可用 any，但仍建议写具体类型更安全。

**`any` 的编译时 vs 运行时：**

`any` 类型的关键区别——**编译时检查赋值，运行时检查运算**：

| 场景 | 代码 | 结果 | 说明 |
|------|------|:--:|------|
| `any` 直接运算 | `n - 2` | ✅ | 运行时检查，数值可运算 |
| `any` 赋给 `int` | `int a = n` | ❌ | 编译时检查，any 不能隐式转 int |
| `any` 运算后赋给 `int` | `int a = n - 2` | ❌ | 运算结果还是 any |
| `any` 显式转换后赋值 | `int a = _int(n)` | ✅ | 显式转换通过编译 |
| `any` 调用方法 | `x.add(1)` | ❌ | 编译时检查，any 不能调用方法 |
| `any` 收窄后调用 | `if x is Array { x.add(1) }` | ✅ | `is` 守卫收窄后可用 |

```leno
func fib(any n) {        // n 是 any，但运行时实际是 int
    if n <= 1 {          // ✅ 可以比较，运行时检查
        return n
    }
    return fib(n-2) + fib(n-1)  // ✅ 可以算术运算
}
fib(10)  // 正常工作，返回 55
```

### 类型决策流程

写函数时问自己两个问题：

```text
1. 参数类型确定吗？
   → 确定：写 int/string/Array[int] 等
   → 不确定：用 var，但内部要处理

2. 返回类型重要吗？
   → 重要：写 :int/:string
   → 不重要：省略，但后续需要转换
```

### 常见错误及修复

#### ❌ 错误 1：any 参数直接赋给具体类型

```leno
func test(any c) {
    int a = c    // 报错：any 不能赋给 int
}
```

**✅ 修复方案：**

```leno
// 方案1：显式转换（确保你知道 c 是什么）
func test(any c) {
    int a = _int(c)
}

// 方案2：参数写类型（推荐，安全）
func test(int c) {
    int a = c
}
```

#### ❌ 错误 2：省略返回类型导致后续麻烦

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
func getValue() {      // 返回 any
    return 42
}

int x = getValue()     // ❌ 报错：any 不能赋给 int
int y = _int(getValue())  // ✅ 每次调用都要转换
```

**✅ 修复：声明返回类型**

```leno
func getValue():int {  // 返回 int
    return 42
}

int x = getValue()     // ✅ 直接可用
```

#### ❌ 错误 3：any 类型不能直接调用方法

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
func process(any obj) {
    obj.add(1)           // ❌ 报错：不能在 any 类型上调用方法 'add'
    obj.len()            // ❌ 报错：不能在 any 类型上调用方法 'len'
}
```

**✅ 修复方案：**

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// 方案1：使用 is 类型收窄（推荐，安全）
func process(any obj) {
    if obj is Array[int] {
        obj.add(1)       // ✅ 守卫内 obj 是 Array[int]
    }
    if obj is string {
        print(obj.len()) // ✅ 守卫内 obj 是 string
    }
}

// 方案2：参数直接写具体类型（更简洁）
func process(Array[int] obj) {
    obj.add(1)           // ✅ 编译时已知类型
}

// 方案3：使用 _ 显式转换（临时方案，不推荐）
func process(any obj) {
    _int(obj)            // 只转值，不改变类型
    // obj.add(1)         // ❌ obj 仍是 any
}
```

> **为什么这么严格？** 旧版编译器会全局搜索同名方法、猜测类型、找到第一个就返回。
> 这导致模块加载顺序不同就产生不同行为，极难调试。新版强制要求显式收窄，
> 让类型路径**可见、可审计、可预期**。

### 最佳实践

**核心原则**：**边界明确，内部简洁**。

- **边界明确**：函数参数、返回类型 = 显式声明（对外接口清晰）
- **内部简洁**：局部变量 = `var` 推断（代码简洁）

```leno
// ✅ 最佳实践：函数签名写清楚
func add(int a, int b):int { return a + b }

// ✅ 内部变量用 var（简洁）
func process(Array[int] arr):int {
    var total = 0        // 推断为 int
    for arr to item {    // item 推断为 int
        total += item
    }
    return total
}

// ✅ 字典遍历：支持 key, value 双变量（键类型自动推断）
func process_dict(Dict[string, int] d) {
    for d to key, value {      // key 推断为 string，value 推断为 int
        print($"{key}: {value}")
    }
}
```

**for 循环类型推断速查表：**

| 遍历类型 | 变量1类型 | 变量2类型 | 示例 |
|---------|----------|----------|------|
| `Array[T]` | `T`（元素） | `int`（索引） | `for arr to item, idx` |
| `string` | `string`（字符） | `int`（索引） | `for str to char, idx` |
| `Dict[string, V]` | `string`（键） | `V`（值） | `for dict to key, value` |
| `Dict[int, V]` | `int`（键） | `V`（值） | `for dict to id, name` |
| `Dict[any, V]` | `any`（键） | `V`（值） | `for dict to key, value` |

**核心原则总结：**

> **从确定到不确定，必须显式跨过边界**
>
> **编译时检查赋值与方法调用，运行时检查运算**
>
> - 赋值：`int x = any_value` ❌ 需要 `_int()` 转换
> - 调用：`any_value.method()` ❌ 需要 `if x is Type { }` 收窄
> - 运算：`any_value + 1` ✅ 运行时自动处理

| 方向 | 示例 | 是否需要显式处理 |
| -------- | ----------- | ------------- |
| 确定 → 确定 | `int → int` | ❌ 不需要 |
| 确定 → 不确定 | `int → var` | ❌ 不需要 |
| 不确定 → 确定 | `var → int` | ✅ 需要 `_int()` |
| `any` 调方法 | `any.add(1)` | ✅ 需要 `if x is Array { }` |

### 函数作为值

Leno 支持函数作为一等公民，可以像普通值一样赋值给变量、传递给参数、作为返回值：

```leno
// 函数赋值给变量
func add(int a, int b) { return a + b }
func mul(int a, int b) { return a * b }

var my_add = add       // 函数赋值给变量
print(my_add(3, 4))    // 7

// 函数作为参数（高阶函数）
func apply_operation(int x, int y, any operation) {
    return operation(x, y)
}

print(apply_operation(5, 3, add))   // 8
print(apply_operation(5, 3, mul))   // 15

// 函数作为返回值
func get_operation(any op_name) {
    if op_name == "add" {
        return add
    } else if op_name == "mul" {
        return mul
    }
    return null
}

var op = get_operation("add")
print(op(10, 20))      // 30

// 函数存储在数组中
func func1() { return 1 }
func func2() { return 2 }

var func_array = [func1, func2]
for func_array to f {
    print(f())         // 1, 2
}

// 函数存储在字典中
func greet_en() { return "Hello" }
func greet_cn() { return "你好" }

var greetings = {"en": greet_en, "cn": greet_cn}
print(greetings["cn"]())   // 你好
```

### 匿名函数

Leno 支持匿名函数（Lambda 表达式），可以在需要函数的地方直接定义：

```leno
// 基本匿名函数
var f = func() { return 42 }
print(f())              // 42

// 带参数的匿名函数
var add = func(int a, int b) { return a + b }
print(add(1, 2))        // 3

// 匿名函数作为参数（高阶函数）
func apply(any f, any x) {
    return f(x)
}

print(apply(func(any x) { return x * 2 }, 5))   // 10

// 匿名函数作为返回值
func make_adder(int n) {
    return func(int x) { return x + n }
}

var add5 = make_adder(5)
print(add5(10))         // 15
print(add5(100))        // 105

// 立即执行匿名函数 (IIFE)
var result = func() { return 100 }()
print(result)           // 100

// 匿名函数存储在数组中
var funcs = [
    func() { return 1 },
    func() { return 2 },
    func() { return 3 }
]
print(funcs[0]())       // 1
print(funcs[1]())       // 2

// 匿名函数存储在字典中
var ops = {
    "double": func(int x) { return x * 2 },
    "triple": func(int x) { return x * 3 }
}
print(ops["double"](5)) // 10
```

#### 箭头函数（匿名函数的简写，2026-11-02）

单表达式的小闭包可以写成箭头函数，**它就是匿名函数的语法糖**
（`x => e` 等价于 `func(参数) { return e }`，AST / 闭包 / 类型推断完全一样）：

```leno
// 单参：免括号
var inc = x => x + 1
print(inc(41))              // 42

// 零参
var answer = () => 42
print(answer())             // 42

// 多参（省略类型 ⇒ any）
var add = (a, b) => a + b
print(add(2, 3))            // 5

// 带类型（想传给形参签名明确的函数时必须写）
var mul = (int a, int b) => a * b
print(mul(3, 4))            // 12

// 体可以是 if 表达式，也能捕获外层变量
var v = 5
var pick = (int x) => if x > v then x else v
print(pick(3))              // 5

// 柯里化：箭头可以套箭头
var make = (int a) => (int b) => a + b
print(make(1)(2))           // 3
```

> **三个口径**：
> - **体只能是单个表达式**，不能写 `{ … }`（`x => { x + 1 }` 会报错）。
>   要写多条语句请改回 `func(参数) { … }`；也不能写返回类型（`(int x): int => …` 同样报错）。
> - **省略类型的参数是 `any`**（与 `func(any x)` 同）。函数类型是**按完整签名**比较的，
>   所以 `func(any):any` 传不进 `func(int):int` 的形参 —— 这种位置要写 `(int x) => …`。
> - `if` / `while` 的条件、`switch` 的 `case` 值**不接受**箭头函数
>   （`x => e` 求值出来是函数值：条件恒真、case 永不命中）⇒ 编译期直接报错。
>   `=>` 在 if 头另有一套既有含义（类型绑定，见下节 `if x is T => v`），两者在
>   **不同位置**，互不干扰。

#### 泛型匿名函数

匿名函数也支持泛型类型参数，与命名函数语法一致：

```leno
// 泛型匿名函数
var id = func[T](T x): T { return x }
print(id[int](42))        // 42
print(id[string]("hi"))   // hi

// 多类型参数
var pair = func[K, V](K k, V v): Pair[K, V] {
    return new Pair[K, V](key=k, val=v)
}
```

> **⚠️ 注意**：泛型匿名函数调用时必须显式指定类型参数（如 `id[int](42)`），编译器不会自动推断匿名函数的类型参数。

### 泛型函数（Generic Functions）

Leno 支持函数级泛型，通过在函数名后添加 `[T, U, ...]` 声明类型参数：

> **💡 类型参数命名**
>
> 类型参数名是**任意标识符**，可以自由命名，没有语法限制。常见的命名习惯：
>
> | 名称 | 含义 | 示例 |
> |------|------|------|
> | `T` | Type（通用类型） | `func id[T](T v): T` |
> | `U` | 第二个通用类型 | `func map[T, U](Array[T] arr, func(T):U fn): Array[U]` |
> | `K` | Key（键类型） | `struct Pair[K, V] { K key; V val }` |
> | `V` | Value（值类型） | `func get[K, V](Dict[K, V] d, K k): V` |
> | `R` | Return/Result（返回类型） | `func cast[T, R](T v): R` |
>
> 你也可以用 `A`、`X`、`Item`、`Element` 等任意名称：
>
```text
// 【签名示意】`{ ... }` 表示"实现略"，整块不能直接跑；
// 这一节要看的是 @optkeys 对**字典键**的校验。
func swap[A, B](A a, B b): Pair[B, A] { return new Pair[B, A](key=b, val=a) }

struct List[Item] { Item data; List next }

func select[Src, Dst](Src input): Dst { ... }
```

**类型参数名只在定义作用域内有效**，不同函数/struct 之间互不影响。

#### 自动推断类型参数

编译器会根据调用时的实参**自动推断**具体类型：

```leno
// === 单类型参数 ===
func identity[T](T val):T {
    return val
}

print(identity(42))        // 42（T 推断为 int）
print(identity("hello"))   // hello（T 推断为 string）

// === 多类型参数 ===
func pair[T, U](T a, U b) {
    print(a)
    print(b)
}
pair(42, "hello")  // 42, hello
```

#### 显式指定类型参数

当自动推断不够准确时（如参数为 `null`），可以用 `funcName[类型](args)` 显式指定：

```leno
func identity[T](T v): T {
    return v
}

// 显式指定类型参数
var a = identity[int](42)           // T = int
var b = identity[string]("hello")   // T = string

// 多个类型参数
func first[T, U](T a, U b): T {
    return a
}

var r1 = first[int, string](1, "x")    // T=int, U=string → 返回 1
var r2 = first[string, float]("pi", 3.14)  // T=string, U=float → 返回 "pi"
```

> **💡 何时使用显式类型参数？**
>
> - 参数为 `null` 时，编译器无法推断类型，必须显式指定
> - 需要确保返回值的具体类型时
> - 代码可读性要求高的场景
>
```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
func coalesce[T](T a, T b): T {
if a != null { return a }
return b
}

// ❌ coalesce(null, 42) — 无法推断 T
// ✅ 必须显式指定：
var val = coalesce[int](null, 42)    // T = int
```

#### 泛型函数接受泛型 struct 参数

泛型函数的参数类型可以是泛型 struct，实现类型安全的容器操作：

```leno
struct Box[T] {
    T value
}

// 从 Box 中提取值
func unbox[T](Box[T] b): T {
    return b.value
}

var intBox = new Box[int](value=42)
var strBox = new Box[string](value="hello")

assert_eq(unbox[int](intBox), 42)
assert_eq(unbox[string](strBox), "hello")

// 创建 Box
func makeBox[T](T v): Box[T] {
    return new Box[T](value=v)
}

var boxed = makeBox[int](100)
assert_eq(boxed.value, 100)
```

#### 泛型函数与比较操作

泛型参数支持 `==`、`!=`、`>=`、`<=`、`>`、`<` 等比较操作：

```leno
func max[T](T a, T b): T {
    if a >= b {
        return a
    }
    return b
}

assert_eq(max[int](3, 5), 5)
assert_eq(max[string]("abc", "xyz"), "xyz")
```

#### 泛型约束（T: Face）

泛型参数可以用 `T: FaceName` 语法约束为必须实现某个 face 的类型，从而在函数体内调用 face 定义的方法：

```leno
face Comparable {
    func compare(Comparable other): int
}

func maxBy[T: Comparable](T a, T b): T {
    if a.compare(b) >= 0 { return a }
    return b
}
```

**struct 实现 face 后即可作为约束类型参数使用：**

```text
// 【续上例】本块接在上一个代码块后面写，face 在上文定义，
// 单独编译会报"未定义的 face"，这是预期结果。
struct IntBox impl Comparable {
    int value
    func compare(Comparable other): int {
        var o = other as IntBox
        if self.value < o.value { return -1 }
        if self.value > o.value { return 1 }
        return 0
    }
}

struct StrBox impl Comparable {
    string value
    func compare(Comparable other): int {
        var o = other as StrBox
        if self.value < o.value { return -1 }
        if self.value > o.value { return 1 }
        return 0
    }
}

main() {
    var a = new IntBox(value=10)
    var b = new IntBox(value=20)
    var r = maxBy(a, b)
    var ri = r as IntBox
    print(ri.value)           // 20

    var s1 = new StrBox(value="apple")
    var s2 = new StrBox(value="banana")
    var rs = maxBy(s1, s2)
    var ris = rs as StrBox
    print(ris.value)          // banana
}
```

**泛型约束也可用于 struct 定义：**

```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
struct SortedBox[T: Comparable] {
    T value
}

struct Pair[K, V: Comparable] {
    K key
    V val
}
```

> **💡 泛型约束要点**
>
> - `T: Face` 要求传入的类型必须**显式 `impl`** 该 face
> - 约束后可在函数体内调用 face 定义的方法（如 `a.compare(b)`）
> - 多个类型参数可以分别约束：`[K, V: Comparable]`
> - 未约束的泛型参数（如 `K`）仍可接受任意类型

**具体类型约束（`T: string` / `int` / `float` / `bool`）：**

约束名除了 face，也可以直接写**内置具体类型** —— 表示"这个类型参数只接受这一种类型"。
它解决的实际问题：函数体里要把 `T` 喂给**具体类型形参**（典型是一个 native 调用）时，写清约束就**意图明确**，
且编译器能在**定义处**判定相容性：

```leno
import strings

// T 只能是 string ⇒ 函数体里可以直接把 T 交给 strings.to_hex
func hexit[T: string](T x): string {
    return strings.to_hex(x)
}

main() {
    print(hexit("中"))     // e4b8ad ✓
    // print(hexit(42))    // ✗ 编译期：类型 'int' 不满足约束 'string'（该泛型参数被约束为具体类型）
}
```

约束与函数体写法**不相容**时，**定义处**就报错（不必等到调用点）：

```leno
import strings

// ✗ 报错在第 2 行，即**定义处**：
//   泛型参数 'T' 约束为 'int'，但 strings.to_hex 的第 1 个参数期望 'string' —— 两者不相容
func bad[T: int](T x): string {
    return strings.to_hex(x)
}
```

struct 的类型参数同理，违约在**实例化处**报：

```leno
import strings

struct Cell[T: string] {
    T value
    func hex(): string { return strings.to_hex(self.value) }
}

main() {
    Cell[string] c = new Cell[string](value="ab")
    print(c.hex())                          // 6162 ✓
    // Cell[int] bad = new Cell[int](value=1)
    // ✗ 类型 'int' 不满足约束 'string'（struct 'Cell' 的类型参数 'T' 被约束为具体类型）
}
```

> **💡 三种写法怎么选**
>
> | 写法 | 含义 | 何时用 |
> |---|---|---|
> | `[T: Face]` | 只要求实现该 face（多态） | 函数体里调 face 声明的方法 |
> | `[T: string]` | 只接受这一个**具体类型** | 函数体里要把 `T` 交给具体类型形参（如 `strings.to_hex`） |
> | `[T]`（不写） | 任意类型 | 只做搬运、比较等通用操作 |
>
> - 具体约束支持 `string` / `int` / `float` / `bool`
> - 写了具体约束 ⇒ 定义处即可判定；**不写**约束 ⇒ 由"需求推断"在**调用点**判定（能在编译期拦住 `func hexit[T](T x){ return strings.to_hex(x) }` + `hexit(42)` 这类错误）
> - `[T: int]` 也接受 bigint 实参（bigint 对外统一显示为 `int`）
> - 约束名不写 face、也不写内置类型名时，按"未知约束"处理（不做校验）

**多 face 实现：**

一个 struct 可以同时实现多个 face，用逗号分隔：

```leno
face Comparable {
    func compare(Comparable other): int
}

face Hashable {
    func hash(): int
}

struct Key impl Comparable, Hashable {
    int id
    func compare(Comparable other): int {
        var o = other as Key
        return self.id - o.id
    }
    func hash(): int { return self.id }
}

func maxBy[T: Comparable](T a, T b): T {
    if a.compare(b) >= 0 { return a }
    return b
}

func getHash[T: Hashable](T item): int {
    return item.hash()
}

main() {
    var k1 = new Key(id=10)
    var k2 = new Key(id=20)
    var r = maxBy(k1, k2)     // Key 实现了 Comparable，可以作为 T: Comparable
    var ri = r as Key
    print(ri.id)               // 20
    print(getHash(k1))         // 10
}
```

**编译期约束校验：**

如果传入的类型没有实现约束 face，编译器会报错：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
struct NotComparable {
    int value
}

main() {
    var a = new NotComparable(value=1)
    var b = new NotComparable(value=2)
    var r = maxBy(a, b)    // ❌ 编译错误：类型 'NotComparable' 不满足约束 'Comparable'
}
```

**约束方法作为值传递（方法引用）：**

泛型约束的方法可以作为值传递，返回绑定方法的函数类型：

```leno
face Printable {
    func format(): string
}

struct Named impl Printable {
    string name
    func format(): string { return "Name: " + self.name }
}

func getFormatter[T: Printable](T item): func():string {
    return item.format    // 方法引用，返回绑定方法
}

main() {
    var n = new Named(name="Leno")
    var fmt = getFormatter(n)
    print(fmt())           // Name: Leno
}
```

> **⚠️ 注意事项**：
> 
> 1. **类型推断在调用时发生**：编译器从实参类型自动推断，无需手动指定 `T=int`
> 2. **显式类型参数优先**：如果调用时写了 `funcName[int](args)`，则使用显式指定的类型，不再推断
> 3. **泛型参数可用于参数和返回类型**：`Array[T]`、`Box[T]`、`Dict[K, V]` 等均可
> 4. **泛型参数是编译期的**：用 `T` 声明的变量在编译期完成类型替换和检查，运行时无额外开销
> 5. **编译期校验**：传入未实现约束 face 的类型会在编译期报错，而非运行时
> 6. **方法引用返回绑定方法**：`item.method` 返回已绑定 `self` 的函数，调用时无需再传 self
> 7. **运算符约束建议**：无约束的泛型参数用于算术/比较运算时，编译器会输出 stderr 警告（不阻塞编译）。建议使用 `T: FaceName` 约束代替直接运算符，或忽略警告（运行时检查）


### 三种参数模式对比

Leno 提供三种参数声明方式，按需选择：

| 模式 | 语法 | 类型检查 | 适用场景 |
|------|------|:---:|------|
| **any** | `func f(any x)` | ❌ 编译期不检查 | 任意类型输入，运行时自行处理 |
| **泛型 [T]** | `func f[T](T x)` | ✅ 调用时推断 | 多类型但需类型安全 |
| **具体类型** | `func f(int x)` | ✅ 编译期严格 | 确定类型，无须多态 |

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// any: 完全动态，接受任何类型
func print_any(any x) {
    print(type(x))           // 运行时才能知道类型
}
print_any(42)                // int
print_any("hello")           // string

// [T]: 类型安全 + 多态
func id[T](T val):T {
    return val               // T 在函数体内保持类型一致
}
print(id(42))                // 42，返回值也是 int
print(id("world"))           // world，返回值也是 string

// 具体类型: 最严格的类型检查
func add(int a, int b):int {
    return a + b
}
add(3, 4)                    // ✅ OK
add("x", "y")                // ❌ 编译错误
```

> **💡 选择口诀**
>
> - **"什么类型都可能"** → 用 `var`
> - **"类型要安全，但不止一种"** → 用 `[T]`
> - **"就这个类型，别的不接受"** → 用具体类型


Leno 支持闭包，内部函数可以访问外部函数的变量：

```leno
// 创建计数器闭包
func make_counter(int start) {
    int count = start
    
    func increment() {
        count = count + 1
        return count
    }
    
    return increment
}

main() {
    var counter = make_counter(10)
    print(counter())   // 11
    print(counter())   // 12
    print(counter())   // 13
    
    // 每个闭包有独立的变量
    var counter2 = make_counter(100)
    print(counter2())  // 101
    print(counter())   // 14 (counter 不受影响)
}
```

> **⚠️ 闭包注意事项：**
>
> - 内部函数可以是命名函数或匿名函数
> - 匿名函数可以捕获外部变量形成闭包
> - 闭包可以修改外部变量（upvalue）
> - 多个闭包可以共享同一个外部变量

> **⚠️ 函数类型规则：**
>
> - 相同类型可以赋值：`func():int → func():int` ✅
> - 具体 → 通用可以赋值：`func(int):int → func` ✅
> - 通用 → 具体不能赋值：`func → func():int` ❌
> - 不同具体类型不能赋值：`func():int → func():string` ❌
> - 非函数值不能赋给函数变量：`a = 10` ❌
> - 函数类型一旦赋值就不能改变：`var f = foo; f = 10` ❌

### 多返回值函数

Leno 支持函数返回多个值，避免了将多个结果包装成数组或字典导致的类型丢失。

#### 基本语法

用 `[T1, T2, ...]` 声明多返回值类型，`return a, b` 返回多个值：

```leno
// 声明返回两个值：int 和 string
func get_user(): [int, string] {
    return 42, "Alice"
}

// 声明返回三个值
func get_record(): [int, string, float] {
    return 1, "admin", 99.9
}
```

#### 解构接收

用 `var[T1, T2](a, b) = func()` 从多返回值中提取各个值：

```leno
func get_user(): [int, string] {
    return 42, "Alice"
}

main() {
    var[int, string](id, name) = get_user()
    print(id)      // 42
    print(name)    // Alice
}
```

#### 带键名的多返回值类型

可以用 `{"key": Type}` 形式给每个返回值命名（键名仅用于文档，不影响功能）：

```leno
func parse_http(): {"code": int, "msg": string} {
    return 200, "OK"
}

var{"code": int, "msg": string}(code, msg) = parse_http()
print(code)    // 200
print(msg)     // OK
```

#### 类型转换

槽位类型与返回值类型不同时，自动进行安全转换（如 `int → float`）：

```leno
func get_dims(): [int, int] {
    return 800, 600
}

// int 返回值自动转为 float
var[float, float](w, h) = get_dims()
print(w)    // 800.0
print(h)    // 600.0
```

`any` 槽位可以接收任何类型的返回值：

```leno
func get_data(): [int, string, float] {
    return 1, "hello", 3.14
}

var[any, any, any](a, b, c) = get_data()
```

#### 部分接收

接收的变量数可以少于返回值数（多余的返回值自动丢弃）：

```leno
func get_full(): [int, string, float] {
    return 1, "admin", 99.9
}

// 只接收前两个
var[int, string](id, name) = get_full()
print(id)      // 1
print(name)    // admin
```

接收的变量数也可以多于返回值数（多余的变量补 `null`）：

```leno
func get_pair(): [int, string] {
    return 100, "ok"
}

// 第三个变量补 null
var[int, string, any](a, b, c) = get_pair()
print(c)    // null
```

#### 普通调用

不解构时，多返回值函数只取**第一个返回值**，其余自动弹出：

```leno
func get_user(): [int, string] {
    return 42, "Alice"
}

var id = get_user()       // id = 42，"Alice" 被丢弃
print(id)                 // 42

// 也可以直接作为表达式语句
get_user()                // 所有返回值被丢弃
```

多返回值函数也可以在算术运算、条件判断和函数参数中使用，自动取第一个返回值：

```leno
func get_info(): [int, string, float] {
    return 42, "hello", 3.14
}

var y = get_info() + 1        // y = 43（42 + 1，丢弃 "hello" 和 3.14）
if get_info() > 0 {           // 42 > 0 = true
    print("positive")
}

func add(int a, int b): int { return a + b }
var result = add(get_info(), 10)  // add(42, 10) = 52
```

#### 嵌套调用

多返回值函数内部可以调用其他多返回值函数：

```leno
func inner(int x): [int, int] {
    return x + 1, x + 2
}

func outer(int x): [int, int, int] {
    var[int, int](a, b) = inner(x)
    return a, b, a + b
}

main() {
    var[int, int, int](r1, r2, r3) = outer(10)
    print(r1)    // 11
    print(r2)    // 12
    print(r3)    // 23
}
```

#### 在条件分支中返回

多返回值函数可以在 `if` 分支中返回不同结果：

```leno
func classify(int x): [int, string] {
    if x > 0 {
        return 1, "positive"
    }
    if x < 0 {
        return -1, "negative"
    }
    return 0, "zero"
}

main() {
    var[int, string](code, msg) = classify(5)
    print($"{code}: {msg}")    // 1: positive
}
```

#### 跨模块调用

跨模块调用多返回值函数时，返回类型信息通过模块符号表传递，解构同样有效：

```leno
// module: data.leno
export func get_config(): [string, int, bool] {
    return "localhost", 8080, true
}
```

```leno
// main.leno
import data

var[string, int, bool](host, port, debug) = data.get_config()
print(host)     // localhost
print(port)     // 8080
print(debug)    // true
```

#### 错误检测

编译器会检查多返回值的数量和类型：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// ❌ 返回值数量不匹配
func bad(): [int, string] {
    return 1, "ok", 42    // 错误：声明 2 个，返回了 3 个
}

// ❌ 返回值类型不匹配
func wrong(): [int, string] {
    return "not_int", 42   // 错误：第一个应为 int，给了 string
}

// ❌ 解构槽位类型不匹配
var[string, int](a, b) = get_user()   // 错误：槽位 string 与返回值 int 不兼容
```

> **⚠️ 注意事项：**
>
> - 多返回值函数始终走真实函数调用路径（⚠ 2026-10-02 注：寄存器式编译器的**函数内联器**在
>   `0f0cf52` 中被删且**尚未移植** ⇒ 当前**所有**脚本函数调用都是真调用，不只是多返回值函数）
> - 多返回值最多支持 **16 个**返回值
> - 在非解构上下文中（算术运算、条件判断、函数参数等），自动取第一个返回值，丢弃其余
> - 闭包返回多返回值函数时，类型信息可能退化为 `any`

***


## 数组

### 数组创建

```leno
main() {
    // 基本数组
    var arr1 = [1, 2, 3, 4, 5]

    // 泛型数组
    Array[int] arr2 = [1, 2, 3]
    Array[string] arr3 = ["a", "b", "c"]

    // 空数组（两种写法等价）
    var empty = []             // 类型为 Array（未指定，添加元素后锁定）
    Array[int] arr4            // 空的 Array[int]
    Array[int] arr5 = []       // 等同于上面

    // 二维数组
    Array[Array[int]] matrix = [[1, 2], [3, 4]]
}
```

> **⚠️ 注意：混合类型数组推断为** **`Array[any]`**
>
```leno
var arr = [1, 2, 3]           // Array[int]
var arr2 = [1, 2.0]           // Array[float]（int 升级为 float）
var arr3 = [1, "hello"]       // Array[any]（混合类型，可以添加任何类型）
```

**数组类型推断规则：**

| 数组形式 | 推断类型 | 说明 |
| -------------------- | ------------ | ----------- |
| `[]` | `Array` | 空数组，元素类型未指定 |
| `[1, 2, 3]` | `Array[int]` | 同类型元素数组 |
| `[1, "hello", true]` | `Array[any]` | 混合类型数组 |

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// 空数组：类型为 Array（未指定）
var arr = []
print(type(arr))    // "Array"
arr.add(1)          // 添加 int 后变为 Array[int]
print(type(arr))    // "Array[int]"
arr.add("hello")    // ❌ 错误：期望 int，传入 string

// 混合类型数组：类型为 Array[any]
var mixed = [1, "hello", true]
print(type(mixed))  // "Array[any]"
mixed.add(42)       // ✅ 可以添加 int
mixed.add("world")  // ✅ 可以添加 string
print(type(mixed))  // "Array[any]"（保持 any 类型）
```

**重要区别**：

- `Array`（空数组）：添加第一个元素后**更新**为具体类型
- `Array[any]`（混合数组）：保持 `any` 类型，**可以添加任何类型**

**建议**：尽量初始化时就明确元素类型：

```leno
var arr = [1,2,3]   // ✅ 明确为 Array[int]

// 或者直接声明空数组类型
Array[int] arr      // ✅ 空的 Array[int]
Array[int] arr2 = []   // ✅ 等同于上面
```

**数组类型检查覆盖：**

所有**修改**数组元素的操作都会进行类型检查：

| 操作 | 示例 | 类型检查 |
| -------- | ------------------ | -------- |
| `add` | `arr.add(1)` | ✅ 检查元素类型 |
| `insert` | `arr.insert(0, 1)` | ✅ 检查元素类型 |
| 索引赋值 | `arr[0] = 1` | ✅ 检查元素类型 |

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
var arr = []
arr.add(1)           // ✅ 类型变为 Array[int]
arr.insert(0, 2)     // ✅ 正确
arr[0] = 3           // ✅ 正确
arr.add("bad")       // ❌ 报错：期望 int
arr[0] = "bad"       // ❌ 报错：期望 int
```

**只读操作**（如 `len()`, `pop()`, `remove()`, `has()`, `copy()`）不影响类型检查。

#### Array 与 Array[any] 的区别

`Array`（无类型参数）和 `Array[any]`（显式 any）**语义不同**：

| 目标类型 | 接受 `Array[int]`? | 接受 `[]`? | 语义 |
|----------|:---:|:---:|------|
| `Array` | ✅ | ✅ | "我不关心元素类型，只要是数组就行" |
| `Array[any]` | ❌ | ✅ | "我要求元素类型是 any" |
| `Array[int]` | ✅ | ✅ | 相同元素类型 |

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
var arr = [1, 2, 3]        // arr 是 Array[int]
Array[int] bb = arr        // ✅ 相同类型

Array any_arr = arr        // ✅ 允许：Array 是通配符，接受任何数组
Array[int] arr2 = []       // ✅ 允许：空数组可以赋值给任何元素类型的 Array
Array[any] any_arr2 = arr  // ❌ 错误：Array[int] 不能赋给 Array[any]
```

> **设计意图**：`Array`（裸类型）放弃元素类型信息，接收任意数组用于通用操作（遍历、长度等）；`Array[any]` 是明确要求元素为 any 类型，拒绝具体类型数组以防止类型约束丢失。

### 数组访问与修改

```leno
main() {
    var arr = [1, 2, 3]

    // 索引访问
    print(arr[0])       // 1
    print(arr[1])       // 2

    // 修改元素
    arr[1] = 25
    print(arr)          // [1, 25, 3]

    // 交换元素（并行赋值）
    var arr2 = [10, 20]
    arr2[0], arr2[1] = arr2[1], arr2[0]
    print(arr2)         // [20, 10]
}
```

> **⚠️ 注意：数组是引用类型，赋值不会复制**
>
```leno
var a = [1, 2, 3]
var b = a          // b 和 a 指向同一个数组
b[0] = 99
print(a[0])        // 99（a 也被修改了）

// 需要独立副本请使用 .copy()
var c = a.copy()
c[0] = 0
print(a[0])        // 99（a 不受影响）
```

### 数组方法

```leno
main() {
    var arr = [1, 2, 3]

    // add: 添加元素到末尾
    arr.add(4)
    print(arr)          // [1, 2, 3, 4]

    // insert: 在指定位置插入
    arr.insert(1, 99)   // 在索引1处插入99
    print(arr)          // [1, 99, 2, 3, 4]

    // remove: 删除并返回指定位置的元素
    var removed = arr.remove(1)
    print(removed)      // 99
    print(arr)          // [1, 2, 3, 4]

    // pop: 弹出最后一个元素
    var last = arr.pop()
    print(last)         // 4

    // len: 获取长度
    print(arr.len())    // 3

    // has: 检查是否包含元素
    print(arr.has(2))   // true
    print(arr.has(99))  // false

    // copy: 复制数组（深拷贝）
    var arr2 = arr.copy()
    arr.add(100)
    print(arr)          // [1, 2, 3, 100]
    print(arr2)         // [1, 2, 3]（不受影响）

    // clear: 清空数组
    arr.clear()
    print(arr)          // []

    // map: 映射转换（返回新数组）
    // ⚠ 回调参数写具体类型：写 any 时不能做 > / < 大小比较
    var nums = [1, 2, 3, 4, 5]
    var doubled = nums.map(func(int x, int i) { return x * 2 })
    print(doubled)      // [2, 4, 6, 8, 10]

    // filter: 过滤元素（返回新数组）
    var evens = nums.filter(func(int x, int i) { return x % 2 == 0 })
    print(evens)        // [2, 4]

    // reduce: 累积计算（初始值可省略，省略时取第一个元素作初值）
    var sum = nums.reduce(func(int acc, int x, int i) { return acc + x }, 0)
    print(sum)          // 15

    // flatten: 压平一层（Array[Array[T]] → Array[T]，2026-10 新增）
    var nested = [[1, 2], [3, 4], [5]]
    print(nested.flatten())     // [1, 2, 3, 4, 5]

    // 链式调用
    var result = nums.filter(func(int x, int i) { return x > 2 })
                     .map(func(int x, int i) { return x * 10 })
    print(result)       // [30, 40, 50]
}
```

### 数组切片

```leno
main() {
    Array[int] arr = [1, 2, 3, 4, 5, 6, 7, 8]

    // 切片语法: arr[start:end]（包含end，闭区间）
    print(arr[2:8])     // [3, 4, 5, 6, 7, 8]

    // 从开头切片
    print(arr[:3])      // [1, 2, 3]

    // 切到末尾
    print(arr[5:])      // [6, 7, 8]

    // 负数索引（从末尾计数）—— ⚠ 负下标只对**起点**生效
    print(arr[-3:])     // [6, 7, 8]
    print(arr[:-3])     // []（负终点恒为空，编译期会给 [切片负终点] 警告）

    // 完整切片（复制数组）—— 双侧全省略 arr[:] 合法（2026-11-02 起）
    var copy = arr[:]
}
```

### 数组比较

数组可以使用 `==` 和 `!=` 进行比较：

```leno
main() {
    // 相等比较
    print([1, 2, 3] == [1, 2, 3])     // true
    print(["a", "b"] == ["a", "b"])   // true
    print([] == [])                    // true

    // 不相等比较
    print([1, 2, 3] == [1, 2, 4])     // false（值不同）
    print([1, 2, 3] == [1, 2])        // false（长度不同）
    print([1, 2, 3] != [1, 2, 4])     // true
}
```

> **⚠️ 注意：数组比较会比较每个元素**
>
```leno
var a = [1, 2, 3]
var b = [1, 2, 3]
print(a == b)       // true（内容相同）
print(a == [1, 2])  // false（长度不同）
```

### 多维数组

```leno
main() {
    // 二维数组
    Array[Array[int]] matrix = [
        [1, 2, 3],
        [4, 5, 6],
        [7, 8, 9]
    ]

    // 访问元素
    print(matrix[0][0])     // 1
    print(matrix[1][2])     // 6

    // 遍历二维数组
    for matrix to row {
        for row to element {
            print(element)
        }
    }

    // 三维数组
    Array[Array[Array[int]]] cube = [
        [[1, 2], [3, 4]],
        [[5, 6], [7, 8]]
    ]
    print(cube[0][1][0])    // 3
}
```

***


## 字典

### 字典创建

```leno
main() {
    // 基本字典（string 键）
    var dict = {name: "cheng", age: 25}

    // int 键字典
    var id_map = {1: "张三", 2: "李四", 3: "王五"}

    // 复杂字典（嵌套数组和字典）
    var user = {
        id: 1001,
        name: "张三",
        age: 25,
        email: "zhang@test.com",
        vip: true,
        tags: ["活跃", "高价值"],
        address: {
            city: "北京",
            street: "朝阳路"
        }
    }
}
```

**字典类型推断规则：**

| 字典形式 | 推断类型 | 说明 |
| -------- | -------- | ---- |
| `{}` | `Dict` | 空字典，键/值类型未指定 |
| `{"a": 1, "b": 2}` | `Dict[string, int]` | 字符串键，同类型值 |
| `{"a": 1, "b": "hello"}` | `Dict[string, any]` | 字符串键，混合类型值 |
| `{1: "one", 2: "two"}` | `Dict[int, string]` | 整数键，同类型值 |
| `{1: 100, "a": 200}` | `Dict[any, int]` | 混合键，同类型值 |

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// 空字典：类型为 Dict（未指定）
var dict = {}
print(type(dict))    // "Dict"
dict.set("key", 1)   // 添加 string 键后变为 Dict[string, int]
print(type(dict))    // "Dict[string, int]"
dict.set("key2", "hello")  // ❌ 错误：期望 int，传入 string

// 混合类型字典：类型为 Dict[string, any]
var mixed = {"a": 1, "b": "hello", "c": true}
print(type(mixed))   // "Dict[string, any]"
mixed.set("d", 42)   // ✅ 可以添加 int
mixed.set("e", "world")  // ✅ 可以添加 string
print(type(mixed))   // "Dict[string, any]"（保持 any 类型）

// int 键字典：类型为 Dict[int, string]
var int_keys = {1: "one", 2: "two"}
print(type(int_keys))  // "Dict[int, string]"
int_keys.set(3, "three")   // ✅ 可以添加 int 键
int_keys.set("4", "four")  // ❌ 错误：期望 int 键，传入 string
```

**重要区别**：

- `Dict`（空字典）：添加第一个值后**更新**为具体类型
- `Dict[string, any]`（混合字典）：保持 `any` 类型，**可以添加任何类型值**

**建议**：尽量初始化时就明确键和值类型：

```leno
var dict = {"a": 1, "b": 2}      // ✅ 明确为 Dict[string, int]
var id_map = {100: "张三", 200: "李四"}  // ✅ 明确为 Dict[int, string]

// 或者直接声明空字典类型
Dict[string, int] dict           // ✅ 空的 Dict[string, int]
Dict[int, string] id_map2 = {}   // ✅ 空的 Dict[int, string]
```

**字典类型检查覆盖：**

所有**修改**字典值的操作都会进行类型检查：

| 操作 | 示例 | 类型检查 |
| ---- | ---- | -------- |
| `set` | `dict.set("key", 1)` | ✅ 检查值类型 |
| 索引赋值 | `dict["key"] = 1` | ✅ 检查值类型 |
| 点号赋值 | `dict.key = 1` | ✅ 检查值类型 |

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
var dict = {}
dict.set("a", 1)     // ✅ 类型变为 Dict[string, int]
dict["b"] = 2        // ✅ 正确
dict.c = 3           // ✅ 正确（点号访问）
dict.set("d", "bad") // ❌ 报错：期望 int
dict["e"] = "bad"    // ❌ 报错：期望 int
```

**只读操作**（如 `len()`, `has()`, `keys()`, `copy()`）不影响类型检查。

### 字典访问与修改

```leno
main() {
    var user = {
        name: "张三",
        age: 25
    }

    // 索引访问
    print(user["name"])             // 张三

    // 点号访问
    print(user.name)                // 张三

    // 索引修改（也可以添加新键）
    user["age"] = 26
    user["email"] = "test@test.com"

    // 点号修改
    user.name = "李四"

    // set 方法
    user.set("city", "上海")
}
```

**int 键字典：**

```leno
main() {
    // 创建 int 键字典
    var id_map = {1: "张三", 2: "李四", 3: "王五"}

    // 索引访问（int 键）
    print(id_map[1])        // 张三
    print(id_map[2])        // 李四

    // 索引修改
    id_map[1] = "张三丰"
    id_map[4] = "赵六"      // 添加新键

    // set 方法
    id_map.set(5, "孙七")

    // has 检查
    print(id_map.has(3))    // true
    print(id_map.has(99))   // false

    // remove 删除
    id_map.remove(2)

    // 遍历 int 键字典
    for id_map to id, name {
        print($"{id}: {name}")
    }
}
```

> **⚠️ 注意：`[]`** **和** **`.`** **都可以添加新键**
>
```leno
var d = {name: "cheng"}
d["age"] = 25         // ✅ 添加新键
d.email = "a@b.com"   // ✅ 添加新键
// 不需要先检查键是否存在，直接赋值即可
```

**⚠️ 注意：字典保持插入顺序**

```leno
var dict = {c: 3, a: 1, b: 2}
for dict to key, value {
print($"{key}: {value}")
}
// 输出顺序: c:3, a:1, b:2（按插入顺序，不是按字母排序）
```

### 类型化字典（`Dict[K, V]`）✅

无类型字典 `Dict` 的值全是 `any`，每次读取都要 `is string` / `is int` 等运行时判断。**类型化字典** `Dict[string, bool]` 把键值类型固定下来，值类型由编译器检查，读取时不再需要收窄判断：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
main() {
    // 类型化字典：键是 string，值是 bool
    Dict[string, bool] visited = {}

    // 赋值（类型检查：只能存 bool）
    visited["a"] = true
    visited["b"] = false
    // visited["c"] = 42        // ❌ 编译报错：不能给 Dict[string,bool] 存 int

    // 读取：下标返回 bool
    bool v1 = visited["a"]      // true
    print(v1)

    // 直接用于条件判断，无需 is bool
    if visited["b"] {
        // ...
    }
}
```

**⚠️ 下标读取不存在的键返回 `null`（不是该类型的默认值）：**

```leno
Dict[string, bool] d = {}
bool v = d["nonexist"]      // ⚠️ 返回 null，不是 false！
```

**✅ 用 `.get(key, default)` 安全读取，键不存在时返回指定的默认值：**

```leno
Dict[string, bool] visited = {}
visited["a"] = true

bool vExist   = visited.get("a", false)     // true   （键存在，返回实际值）
bool vMissing = visited.get("zzz", false)   // false  （键不存在，返回默认值 false）
bool vOther   = visited.get("zzz", true)    // true   （默认值也可以是 true）
```

`.get()` 的类型也由默认值推断：

```leno
Dict[string, int] counters = {}
int n = counters.get("hits", 0)         // 默认值 0 → int
Dict[string, string] names = {}
string nm = names.get("user", "")       // 默认值 "" → string
```

**类型化字典非常适合作为 struct 字段**，让对象的键值集合也有强类型：

```leno
struct Cache {
    Dict[string, bool] visited        // 已访问标记
    Dict[string, string] attrs        // 属性表
}
```

> **推荐**：当字典的值语义固定（如标记/属性/计数）时，用 `Dict[string, bool]` / `Dict[string, int]` / `Dict[string, string]` 替代无类型 `Dict`，可消除大量 `is X` 运行时判断，让类型错误在编译期暴露。

### 字典方法

```leno
main() {
    var dict = {name: "cheng", age: 25}

    // has: 检查键是否存在
    print(dict.has("name"))     // true
    print(dict.has("email"))    // false

    // keys: 获取所有键
    var keys = dict.keys()
    print(keys)                  // [name, age]

    // values: 获取所有值
    var values = dict.values()
    print(values)                // [cheng, 25]

    // len: 获取长度
    print(dict.len())           // 2

    // remove: 删除键值对，**返回被删掉的值**（键不存在 ⇒ null，类型 any）
    var age = dict.remove("age")   // age == 25
    print(dict)                  // {name: "cheng"}

    // copy: 复制字典
    var dict2 = dict.copy()

    // clear: 清空字典
    dict.clear()
    print(dict)                  // {}
}
```

> **⚠️ 注意：字典也是引用类型**
>
```leno
var a = {name: "cheng"}
var b = a          // b 和 a 指向同一个字典
b.name = "li"
print(a.name)      // "li"（a 也被修改了）
// 需要独立副本请使用 .copy()
```

### `set()` 与 `d[key] = value` 性能对比

| 特性 | `d.set(key, value)` | `d[key] = value` |
|------|:---:|:---:|
| 性能（10万次） | ~150ms | **~100ms**（快 1.5 倍） |
| 推荐 | - | ✅ 更快更直观 |

**建议**：优先用 `d["key"] = value`，性能更好且直观。`set()` 主要用于方法引用场景。

### 嵌套类型

数组和字典可以互相嵌套，类型精确推断：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// 数组包含字典
var arrDict = [{"name": "a"}, {"name": "b"}]
print(type(arrDict))  // Array[Dict[string, string]]

// 字典包含数组
var dictArr = {"items": [1, 2, 3]}
print(type(dictArr))  // Dict[string, Array[int]]

// int 键字典包含数组
var id_items = {1: [10, 20], 2: [30, 40]}
print(type(id_items))  // Dict[int, Array[int]]

// 深层嵌套字典
var deep = {"level1": {"level2": {"level3": "value"}}}
print(type(deep))     // Dict[string, Dict[string, Dict[string, string]]]

// 显式声明嵌套类型
Dict[string, Dict[string, int]] nested = {
    level1: {a: 1, b: 2}
}
nested.set("level2", {c: 3})     // ✅ 正常
nested.set("level3", {d: "bad"}) // ❌ 错误：期望 Dict[string, int]
```

***


## 字符串

### 字符串基础

```leno
main() {
    // 字符串声明
    var s1 = "Hello, Leno!"

    // 字符串拼接
    var greeting = "Hello" + " " + "World"

    // 字符串插值（使用 $"..."）
    var name = "Leno"
    var version = 1.0
    print($"Welcome to {name} version {version}!")

    // 访问单个字符（Unicode 字符索引）
    var str = "cheng8214"
    print(str[0])           // "c"
    print(str[4])           // "8"

    // Unicode 字符串索引
    var cn = "你好世界"
    print(cn[0])            // "你"
    print(cn.len())         // 4（4个字符）
    print(cn.byte_len())    // 12（4个中文字×3字节）

    // 遍历字符
    for str to a {
        print(a)        // 逐个输出字符
    }
}
```

> **Unicode 索引说明**：Leno 字符串按 **Unicode 字符** 索引，而非 UTF-8 字节。`len()` 返回字符数，`byte_len()` 返回字节数。这与 Python 3、Java 等现代语言一致。

#### 易错点：$ 只作用于紧跟它的字面量

⚠️ **插值不是"整行生效"的**，它只修饰 `$` 后面紧跟的那个 `"..."`。一旦你把它和 `+` 拼接混用，
**后面的普通字符串里的 `{...}` 不会被替换，而是原样输出**：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
main() {
    var cnt = 100
    var total = 500

    // ❌ 错误：只有第一个字面量是插值字符串，第二个是普通字符串
    print($"共 {cnt} 个  " + total + "ms 结果:{total}\n")
    // 输出: 共 100 个  500ms 结果:{total}        ← {total} 没有替换！

    // ✅ 写法 1（推荐）：整段都放进一个 $"..." 里
    print($"共 {cnt} 个  {total}ms 结果:{total}\n")

    // ✅ 写法 2：拼接时显式转换
    print($"共 {cnt} 个  " + _str(total) + "ms 结果:" + _str(total) + "\n")
}
```

> **为什么特别容易误判**：`{cnt}` 生效了、`+ total +` 那段的数字也"看着正常"，
> 于是很容易以为插值工作正常。其实前者是插值、后者是 `+` 的**自动转字符串**（`OP_STRING_ADD`），
> 唯独最后那个普通字面量里的 `{total}` 是死的。
>
> **口诀**：**同一个输出里，要么整段放在一个 `$"..."` 内，要么对每个变量显式写 `_str(x)`。**
> 两种都合法：仓内代码**两种都有**（存量多为逐段 `+ _str(x)`）—— 看到 `+ _str(x)` 不等于"这里没有插值可用"；
> 新代码两种任选，但**别混用**。
> 另外注意：普通字符串里出现 `{` 不报错（它就是个普通字符），所以**编译器不会提醒你**，
> 只能靠这条习惯规避。
>
> **插值里可以写任意表达式**（含运算符和空格）：`$"总耗时 {t2 - t1}ms"` 是合法的。
>
> **三种前缀别混**（2026-10-20 补齐第三种）：
>
> | 写法 | 转义 | `{x}` |
> |---|---|---|
> | `"..."` | 处理 `\` | **原样**（不插值） |
> | `$"..."` | 处理 `\` | 插值 |
> | `@"..."` | **不处理**（`""` 才是一个引号） | **原样**（不插值） |
> | `$@"..."` | **不处理**（同上） | 插值 |

### 字符串切片

与数组切片类似，字符串也支持 `[start:end]` 切片语法，**结束索引为包含**（闭区间），索引按 **Unicode 字符** 计算，正确处理中文：

```leno
main() {
    var s = "Hello,World"

    // 切片语法: str[start:end]（包含end，闭区间）
    print(s[0:4])      // "Hello"（字符索引 0,1,2,3,4）

    // 从开头切片
    print(s[:3])       // "Hell"

    // 切到末尾
    print(s[6:])       // "World"

    // 单字符切片
    print(s[0:0])      // "H"

    // 中文切片（按字符索引，非字节）
    var cn = "你好，世界"
    print(cn[0:1])     // "你好"（字符索引 0,1）
    print(cn[3:4])     // "世界"（字符索引 3,4）
    print(cn[3:])      // "世界"

    // 中英混合
    var mix = "Hi你好"
    print(mix[0:1])    // "Hi"
    print(mix[2:3])    // "你好"
}
```

> **⚠️ `str[start:end]` 与 `str.slice(start, end)` 的口径（2026-10-10 起完全一致）**
>
> | 写法 | 结束索引 | 示例 | 结果 |
> |------|---------|------|------|
> | `str[start:end]` | **包含** end（闭区间） | `"abc"[0:1]` | "ab" |
> | `str.slice(start, end)` | **包含** end（闭区间） | `"abc".slice(0,1)` | "ab" |
>
> 两者都是**闭区间（含 end）**，与数组切片 `arr[start:end]` 同一口径 —— `slice()` 此前是
> "不含 end"（左闭右开），2026-10-10 已统一成闭区间（全仓 248 处调用点同步改写完成）。
>
> 残留差异只在**负索引**上（这是有意的，不是遗漏）：
>
> | | 起点为负 | 终点为负 |
> |---|---|---|
> | `str[start:end]` | 钳到 0 | 钳到 0 |
> | `str.slice(start, end)` | **从末尾数**（`slice(-2, 5)` = 倒数第二个起） | **返回空串**（闭区间下 `-1` 会与"最后一个字符"混淆 ⇒ 宁空不错）|
>
> ⇒ "到末尾"一律写 `x.len() - 1`（或更大的值，会被钳到最后一个字符 ✓）。

### 字符索引 vs 字节索引（重要）

Leno 字符串内部使用 UTF-8 编码，但对外提供**两套 API**：按字符操作和按字节操作。理解这个区别对正确处理中文和二进制数据至关重要。

#### 字符级 API（日常使用）

以下方法按 **Unicode 字符** 工作，适合处理文本：

| 方法 | 说明 | 示例 |
|------|------|------|
| `len()` | 返回字符数 | `"你好".len()` → 2 |
| `str[i]` | 按字符索引 | `"你好"[0]` → "你" |
| `str[start:end]` | 按字符位置切片（**包含** end） | `"你好世界"[0:1]` → "你好" |
| `slice(start, end)` | 按字符位置切片（**包含** end） | `"你好世界".slice(0,1)` → "你好" |
| `take(start, n)` | 按字符位置取 n 个（**长度**口径，与上面两个不同） | `"你好世界".take(1,2)` → "好世" |
| `reverse()` | 按字符反转 | `"你好".reverse()` → "好你" |
| `find(sub)` | 返回字符位置 | `"你好世界".find("世界")` → 2 |

#### 字节级 API（二进制数据处理）

以下方法按 **UTF-8 字节** 工作，适合处理加密、协议等二进制数据：

| 方法 | 说明 | 示例 |
|------|------|------|
| `byte_len()` | 返回字节数 | `"你好".byte_len()` → 6 |
| `byte(i)` | 获取某字节的值(0-255) | `"A".byte(0)` → 65 |
| `byte_slice(start, end)` | 按字节位置切片（**包含** end） | `"你好".byte_slice(0,2)` → "你" |

#### 何时用 `slice` 何时用 `byte_slice`

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
main() {
    var text = "你好世界"

    // ✅ 处理文本：用 slice（按字符，闭区间：含 end）
    print(text.slice(0, 1))        // "你好"
    print(text.take(1, 2))         // "好世"（take 是长度口径，不是区间）

    // ✅ 处理二进制数据：用 byte_slice（按字节，闭区间：含 end）
    // 例如：加密解密后去除 PKCS7 填充
    string padded = "hello___"      // 假设是解密结果（尾部 3 个下划线示意 PKCS7 填充）
    int pad_len = 3
    var unpadded = padded.byte_slice(0, padded.byte_len() - pad_len - 1)   // "hello"

    // ❌ 错误示范：对二进制数据用 slice
    // 二进制数据中可能包含多字节字符的片段，用字符索引会出错
    // padded.slice(0, padded.len() - pad_len - 1)  // 可能截断到字符中间！
}
```

#### 注意事项

1. **ASCII 字符串无区别**：纯英文/数字时，`len()` == `byte_len()`，`slice()` == `byte_slice()`，用哪个都行。

2. **中文等多字节字符**：一个中文字符占 3 个 UTF-8 字节，`len()` 和 `byte_len()` 结果不同：
   ```leno
   var s = "你好ab"
   print(s.len())       // 4（4个字符）
   print(s.byte_len())  // 8（2×3 + 2×1 = 8字节）
   print(s[0])          // "你"
   print(s[2])          // "a"
   ```

3. **加密/解密等二进制操作必须用字节级 API**：加密算法操作的是原始字节，填充长度、偏移量都是字节数，必须使用 `byte_len()`、`byte_slice()`、`byte()`。

4. **`for str to ch` 遍历按字符**：遍历字符串时，每次迭代得到一个完整的 Unicode 字符，不是字节。

5. **`strings.char()` 创建单字节字符**：`strings.char(65)` 创建 "A"，`strings.char(0xE4)` 创建单个字节，适合构造二进制数据。

### 转义字符

Leno 支持以下转义字符，可在普通字符串和插值字符串中使用：

| 转义 | 含义 | ASCII 值 | 示例 |
|------|------|----------|------|
| `\n` | 换行 | 0x0A | `"line1\nline2"` |
| `\t` | 制表符 | 0x09 | `"col1\tcol2"` |
| `\r` | 回车 | 0x0D | `"text\r\n"` |
| `\\` | 反斜杠 | 0x5C | `"path\\file"` |
| `\"` | 双引号 | 0x22 | `"say\"hi\""` |
| `\0` | 空字符 | 0x00 | `"\0"` |
| `\b` | 退格 | 0x08 | `"ab\bcd"` |
| `\f` | 换页 | 0x0C | `"page1\fpage2"` |
| `\xHH` | 十六进制字节 | 自定义 | `"\x41"` → `"A"` |
| `\uHHHH` | Unicode BMP 字符 | 自定义 | `"\u4E2D"` → `"中"` |

```leno
main() {
    // 基础转义
    print("hello\nworld")    // 换行
    print("a\tb")            // 制表符
    print("path\\file")      // 反斜杠

    // \xHH 十六进制字节转义
    print("\x41")            // A（0x41 = 65）
    print("\x20")            // 空格（0x20 = 32）
    print("\x01".len())      // 1（SOH 控制字符，1个字符）

    // \uHHHH Unicode 转义
    print("\u4E2D")          // 中（U+4E2D）
    print("\u00A9")          // ©（U+00A9）
    print("\u4E2D\u6587")    // 中文

    // \x01 用作缓存分隔符（不可见字符，避免与用户文本冲突）
    var key = $"renderer\x01pt\x01text"
    print(key.has("\x01"))   // true

    // \b 退格 和 \f 换页
    print("\b".byte(0))      // 8
    print("\f".byte(0))      // 12
}
```

> **`\xHH` 与 `\uHHHH` 的区别**：`\xHH` 产生原始字节（0x00-0xFF），适合构造二进制数据和分隔符；`\uHHHH` 产生 Unicode 字符并编码为 UTF-8，适合表示中文等 Unicode 字符。
>
> **容错处理（都会给 `WARN_BAD_ESCAPE` 警告）**：`\x` 后不是两位十六进制、`\u` 后不是四位
> 十六进制时，反斜杠保留原样不做转义，例如 `"\x1"` 保持为字面量 3 个字符、`"\u12"` 是 4 个字符。
> （2026-11-15 起 `\u` 这一条才补上警告 —— 此前它静默保留，而同类的 `\x` / `\q` 都会警告 ✗）
>
> **代理区不能单独表示字符**：`\uD800`–`\uDFFF` 是 UTF-16 代理区码点，按 3 字节编出来是
> **非法 UTF-8**（实测 `"\uD800"` ⇒ `ED A0 80`）⇒ 编译期给 `WARN_BAD_ESCAPE` 警告。
> emoji / 增补平面字符请**直接写字面量**（`"🙂"`）或用 `strings.from_codepoint(128578)`
> （后者对代理区与超范围值**抛错**）。

### 原始字符串

使用 `@"..."` 创建原始字符串，不处理转义：

```leno
main() {
    var test_code = @"x = 90;
y = 20;
sum = x - y;
print(sum);
print(""Hello, TinyLang!"");"

    print(test_code)
}
```

> 规则：`\` 原样保留（`@"C:\temp"` 就是三个字符 `C:` `\` `temp`）；`""` 表示**一个**字面引号。

### 原始 + 插值：`$@"..."`（2026-10-20）

`@"..."` 不插值、`$"..."` 里引号要写 `\"` —— 写 HTML 时两头都难受。组合写法把两者并起来：

```leno
var name = "Leno"
var card = $@"<div class=""card"">
  <p>hello {name}</p>
</div>"
```

规则（`@"..."` 的全部规则 + 插值）：

| 写法 | 含义 |
|---|---|
| `\` | **原样**（不转义） |
| `""` | 一个 `"` |
| `{expr}` | 插值（任意表达式） |
| `{{` | 一个字面 `{` |
| `}}` | 一个字面 `}` |

⇒ HTML 属性引号直接写 `class=""card""`，不用逐个 `\"`；也支持跨行。

```leno
// 内联样式/脚本不再需要退回 @"..." + 拼接
var page = $@"<style>.card{{padding:8px}}</style>"
var js   = $@"if (x) {{ alert(""{msg}"") }}"
```

> ⚠ 插值**不会自动转义** HTML（`{user_input}` 原样插入）。用户输入请 `esc(...)`，
> 或用 `http.render(tpl, vars)`（占位符默认转义）。
>
> 💡 2026-12-13 起 `{{` / `}}` 就是字面花括号（与 C# / Python 插值串同口径），
> 内联 CSS/JS 可以直接写；`@"..."`（非插值）里不做折叠，`{{` 仍是两个字符。

### 插值里的格式说明符（2026-11-02）

`{表达式:说明符}` 可以就地指定格式，等价于 `format("...", 表达式)`：

```leno
float pi = 3.14159
int n = 255
string name = "leno"

$"pi={pi:.2f}"        // "pi=3.14"     ← 保留 2 位小数（最常用）
$"pi={pi:.0f}"        // "pi=3"
$"n={n:d}"            // "n=255"
$"h={n:x}"            // "h=ff"        小写十六进制（:X 大写）
$"s={name:s}"         // "s=leno"
$"half={(pi / 2):.3f}" // "half=1.571"  ← 表达式 + 说明符
$"pct={pi:%.2f}"      // "pct=3.14"    ← 直接写 % 开头也行
$"ratio={(pi / 2) * 100:.1f}%"  // 百分号写在 `}` **外面**（只写一个 %）
```

支持的说明符就是 `format` 的转换子集：`.Nf` / `f` / `e` / `g` / `d` / `x` / `X` / `s`，
也允许自己写 `%` 开头。说明符里不能为空、不能含 `}` 或引号。

> **百分号**：想输出字面 `%` 请写在 `}` **外面**，并且**只写一个**（如 87.0% 写成
> `$"{ratio:.1f}%"`）。说明符里单独写 `%` 会被编译期拦下（它不消费表达式、数字会被丢掉）；
> 写 `%%` 虽然合法，但同样只输出 `%`、忽略表达式，不要用它来格式化数字。

> **为什么值得用**：以前要么 `format("%.2f", x)`（格式串和参数分离，容易错位），
> 要么 `_str(_round(x))`（还得自己补 0）——UI/日志里"保留 N 位小数"是头号需求。

### 字符串方法

```leno
main() {
    var s = "Hello World"

    // 长度（字符数）
    print(s.len())           // 11（字符数）
    print(s.byte_len())      // 11（字节数，纯ASCII时与len相同）

    // Unicode 字符串长度
    var cn = "你好世界"
    print(cn.len())          // 4（4个字符）
    print(cn.byte_len())     // 12（4个中文字×3字节）

    // 大小写转换
    print(s.to_upper())     // HELLO WORLD
    print(s.to_lower())     // hello world

    // 修剪空白（⚠ 只认 ASCII 空白：空格 / \t / \n …）
    var s2 = "  hello world  "
    print(s2.trim())        // 'hello world'
    print(s2.trim_start())  // 'hello world  '
    print(s2.trim_end())    // '  hello world'

    // Unicode 空白修剪（2026-11-03 新增）：额外认全角空格 U+3000、NBSP U+00A0 等
    var cn2 = "\u3000你好\u3000"        // 两端是全角空格
    print(cn2.len())              // 4 —— 4 个字符，全角空格也算一个
    print(cn2.trim().len())       // 4 ← trim 不认识全角空格，原样返回
    print(cn2.trim_unicode())     // '你好'  ← 裁掉两端
    print(cn2.trim_start_unicode())   // '你好　'
    print(cn2.trim_end_unicode())     // '　你好'

    // 包含检查
    var s3 = "hello.txt"
    print(s3.starts_with("hello"))  // true
    print(s3.ends_with(".txt"))     // true

    // 替换
    var s4 = "hello world hello"
    print(s4.replace("hello", "hi"))    // hi world hi

    // 子串提取（字符索引；slice 是闭区间 —— 含 end）
    var s5 = "hello world"
    print(s5.slice(0, 4))       // hello
    print(s5.take(0, 5))        // hello（take 是长度口径）
    print(s5.take(6, 5))        // world

    // Unicode 子串提取
    var cn2b = "你好世界hello"
    print(cn2.slice(0, 1))       // "你好"
    print(cn2.take(2, 2))       // "世界"

    // 字节级切片（用于二进制数据处理；同样是闭区间）
    var bin = "你好"
    print(bin.byte_slice(0, 2))  // "你"（取前3个字节=1个中文字符）
    print(bin.byte_slice(3, 5))  // "好"（取第3-5字节=第2个中文字符）
}
```

***


## 模块系统

### 导入模块

```leno
// 基本导入
import io
import times

// 带别名导入
import times as ti
import rands

main() {
    // 使用别名
    var start = ti.ms()
    // ... 执行代码
    var end = ti.ms()
    print($"耗时: {end - start}ms")

    // 使用随机数模块
    var arr = rands.int_array(1, 100)
}
```

### 创建和导出模块

```leno
// math_utils.leno
export const PI = 3.14156      // 导出常量（不可修改）

export func add(int a, int b):int {
    return a + b
}

// 未导出的函数（模块私有）
func helper() {
    return "内部使用"
}
```

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// main.leno
import "math_utils.leno" as math

main() {
    print(math.PI)
    print(math.add(1, 2))
    // math.PI = 3.14    // ❌ 编译报错：不能对 const 变量重新赋值
}
```

> **💡 提示**：模块中不会改变的值应使用 `export const`，既有语义保护，也方便阅读者理解意图。
>
> **⚠ 导出项上限**：单个模块最多 **4096** 个导出项（函数 / 变量 / 类型 / 别名…）。
> 超过时导入方只会看到前 4096 个（多出的调用会报「模块中没有方法」），编译器会打一行
> `[警告] 模块 '...' 的导出项超过上限 4096` —— 请拆成多个模块。
> （2026-11-04 之前这个上限是 512 且**完全静默**，600 个导出项就会莫名报「没有方法」✗）
>
> **⚠ 导出名长度**：导出名缓冲支持到 **1024** 字节。此前只有 128 字节，300 字符的
> 合法标识符会被**静默截断**、导入方报「没有方法」且报错里还是完整名字（像拼错 ✗）。
> 1024 对真实代码足够；再长就当"名字本身该改短"。

### 导出类型别名（export alias）

可以用 `export alias` 在模块中导出类型别名，调用方导入后可直接用别名声明变量：

```leno
// types.leno
export alias Size = int
export alias IntList = Array[int]
export alias StrDict = Dict[string, string]
```

```leno
// main.leno
import "types.leno" as t
import types

main() {
    Size s = 100              // Size 即 int
    IntList arr = [1, 2, 3]   // IntList 即 Array[int]
    StrDict d = {"k": "v"}    // StrDict 即 Dict[string,string]
}
```

**use 导入 alias**：也可以通过 `use` 将 alias 导入当前作用域：

```leno
// types.leno
export alias MySize = Dict[string,int]

export func makeSize(int w, int h): MySize {
    return {w: w, h: h}
}
```

```leno
// main.leno
import "types.leno" as t
import types
use t.MySize       // use 导入别名

main() {
    MySize s = {w: 100, h: 200}   // ✅ 直接使用 MySize 类型名
    var sz = t.makeSize(50, 75)   // 也可以通过模块调用
}
```

**alias 作为跨模块函数返回类型**：

```leno
// wrapper.leno
import "types.leno" as t
use t.MySize

export func createSize(int w, int h): MySize {   // ✅ MySize 作为返回类型
    return t.makeSize(w, h)
}
```

```leno
// main.leno
import "wrapper.leno" as w

main() {
    var s = w.createSize(100, 200)   // s 推断为 MySize (即 Dict[string,int])
    print(s.w)                       // ✅ 可直接访问字段
}
```

### 使用 use 导入类型

`use` 可以将模块中的 struct/clib/face/enum 类型和导出函数导入当前作用域，之后直接用类型名或函数名：

```leno
// shape.leno
export struct Point {
    int x = 0
    int y = 0
}

// main.leno
import "shape.leno" as shape
use shape.Point

main() {
    Point p = new shape.Point(x = 3, y = 4)
    print(p.x)    // 3
}
```

`use` 的类型可以**跨模块链式传导**，A→B→C→D 都能用到最底层 D 定义的类型，无需每层手动重导出。

`use` 也支持 **face 类型**导入：
```leno
// shape.leno
export face Shape {
    func area():float
}

// main.leno
import "shape.leno" as sm
use sm.Shape

func print_area(Shape s) {  // use 之后可直接用 face 名
    print(s.area())
}
```

**use 与 import 的区别：**

| 特性 | `import` | `use` |
|------|----------|-------|
| 作用 | 导入模块，通过模块名访问内容 | 将模块中的 struct/cstruct/clib/face/alias/enum/func 导入当前作用域 |
| 语法 | `import "路径" as 别名` | `use 别名.名称` 或 `use 别名.(A, B, C)` |
| 适用范围 | 模块中的所有导出内容 | struct、cstruct、clib、face、alias、enum 类型，以及 export func |
| 访问方式 | `别名.func()`、`new 别名.Struct()` | 直接使用类型名 `StructName` 或函数名 `funcName` |

> **重要说明：**
> - `use` 可以导入 **struct**、**cstruct**、**clib**、**face**、**alias**、**enum** 类型和 **export func** 函数
> - **alias** 是类型别名，`use` 导入后可直接作为类型名使用（如 `MySize s = ...`）
> - clib 类型需要模块中存在**返回该 clib 类型的导出函数**
> - enum 导入后可直接用 `EnumName.Member` 访问成员值
> - **var**/const 必须通过模块名访问（如 `module.PI`）
> - struct 实例可用 `new module.Struct()` 或 `new module.Struct[Type]()`（无需 `use`）
> - 使用 `use` 后可直接用 `new StructName()` 实例化（更简洁）

**批量 use 导入：**

当需要从同一模块导入多个类型时，可以使用圆括号批量导入，更加紧凑：

```leno
import "shape.leno" as shape

// 批量导入：等价于 use shape.Point + use shape.Circle + use shape.Rect
use shape.(Point, Circle, Rect)

main() {
    Point p = new shape.Point(x = 3, y = 4)
    Circle c = new shape.Circle(r = 5)
    Rect r = new shape.Rect(w = 100, h = 50)
}
```

也支持尾逗号（方便多行书写）：

```leno
use shape.(
    Point,
    Circle,
    Rect,
)
```

> **💡 跨模块 `new`：短名和模块限定名都行**（旧版本曾要求 `use` 后只能用短名）：
```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
import "animal.leno" as a
Dog d1 = new a.Dog()     // ✅ 不用 use 也能写模块限定名
use a.Dog
Dog d2 = new Dog()       // ✅ use 后用短名
a.Dog d3 = new a.Dog()   // ✅ use 之后仍可写模块限定名
```

**use 导入的类型可作为 export func 返回类型：**

`use` 导入的 struct/face 类型可以直接作为 `export func` 的返回类型，调用方能正确推断：

```leno
// item.leno
export struct Item {
    int id = 0
    func describe(): string { return "Item(" + id + ")" }
}
export func makeItem(int id): Item { return new Item(id = id) }
```

```leno
// wrapper.leno
import "item.leno" as item
use item.Item

export func createItem(int id): Item {   // ✅ Item 作为返回类型
    return item.makeItem(id)
}
```

```leno
// main.leno
import "wrapper.leno" as w

main() {
    var it = w.createItem(1)    // it 推断为 Item，不是 any
    print(it.describe())         // ✅ 可调用 Item 方法
}
```

face 类型同理——`use` 导入的 face 作为返回类型时，调用方正确识别为 face 类型并可调用其方法。

### clib 类型跨模块使用

`use` 支持跨模块链式传递 clib 类型，适用于 FFI 库的多模块拆分：

```leno
// sdl_base.leno - 底层定义 clib
import ffi
clib renderer_lib {
    i32 do_something(i32 x)
}
renderer_lib g_r = null
export func loadRenderer(): renderer_lib {
    if g_r == null { g_r = ffi.load("mylib.dll") }
    return g_r
}
```

```leno
// sdl_wrapper.leno - 中间层 use 并重新导出
import "sdl_base.leno" as base
use base.renderer_lib
export func getRenderer(): renderer_lib {
    return base.loadRenderer()
}
```

```leno
// main.leno - 最终使用端
import "sdl_wrapper.leno" as sdl
use sdl.renderer_lib

main() {
    renderer_lib r = sdl.getRenderer()          // ✅ 类型正确推断
    var v = r.do_something(42) as int            // ⚠️ C 类型需 as int 转换
}
```

> **⚠️ 注意**：clib 函数返回的是 C 类型，参与 Leno 运算时**必须**用 `as int` / `as float` 显式转换。
> 但 **cstruct 字段**（如 `pt.x`、`e.scancode`）已支持整数自动收窄，无需 `as int`。

**链式调用与编译期检查：**

`use` 导入 clib 类型后，编译器会从源模块复制完整的函数签名，实现**编译期参数检查**（函数名、参数数量、参数类型）。同时支持链式调用——通过模块函数返回的 clib 对象直接调用方法：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
import "sdl_base.leno" as base
use base.renderer_lib

main() {
    // 方式1：声明变量后调用
    renderer_lib r = base.loadRenderer()
    r.do_something(42)

    // 方式2：链式调用（直接对返回值调用方法）
    base.loadRenderer().do_something(42)

    // 编译期检查：参数数量不匹配会报错
    // r.do_something(1, 2)  // ❌ 期望 1 个参数，实际 2 个

    // 编译期检查：函数名不存在会报错
    // r.non_exist()         // ❌ clib 'renderer_lib' 没有声明函数 'non_exist'
}
```

> **⚠️ 注意**：链式调用前必须先 `use` 导入 clib 类型，否则编译器无法识别返回类型的 clib 方法。

clib 类型也可用于 **struct 字段**：

```leno
import "sdl_base.leno" as base
use base.renderer_lib

struct Holder {
    renderer_lib r = null
    string name = ""
}

main() {
    var h = new Holder(r = base.loadRenderer(), name = "a")
    var v = h.r.do_something(10) as int
}
```

### enum 跨模块使用

`use` 也支持导入其他模块定义的 `enum` 类型，导入后可直接用枚举名和成员：

```leno
// levels.leno
export enum Level {
    Low = 0
    Mid = 1
    High = 2
}
```

```leno
// main.leno
import "levels.leno" as lv
use lv.Level

main() {
    var a = Level.Low     // 0
    var b = Level.High    // 2
}
```

> **⚠️ 注意**：`use` 导入的 enum 使用 `EnumName.Member` 访问（成员不注册到全局作用域）。

### use 导入函数

`use` 不仅支持导入类型，还支持直接导入模块的 `export func`，之后可像本地函数一样调用：

```leno
// math_utils.leno
export func add(int a, int b): int {
    return a + b
}

export func greet(string name): string {
    return "hello " + name
}
```

```leno
// main.leno
import "math_utils.leno" as mu
use mu.add
use mu.greet

main() {
    int result = add(3, 4)        // 直接调用，等价于 mu.add(3, 4)
    string s = greet("leno")      // 直接调用，等价于 mu.greet("leno")

    // 模块名调用仍然有效
    int r2 = mu.add(10, 20)
}
```

批量导入也支持：

```leno
use mu.(add, greet)
add(1, 2)       // ✅
greet("world")  // ✅
```

> **💡 提示**：`use` 导入函数后，调用等价于 `module.func()`，编译器会自动转换为模块调用。函数名和参数类型都在编译期检查。
>
> **⚠️ 注意**：只能导入 `export func`，非导出函数无法通过 `use` 导入。

### 子目录导入

支持从子目录导入模块，`use` 同样生效：

```leno
import "sub/lib_shared.leno" as sub
use sub.math_lib

main() {
    var m = sub.loadMath()
    print(m.abs(-5) as int)
}
```

> **⚡ 性能说明**：模块拆分**不会带来运行时代价**。Leno 编译器对同一路径的 `import` 会去重——`sdl_window.leno` 和 `sdl_renderer.leno` 都 `import "sdl_core.leno"` 时，它们共用同一个模块实例，`g_lib` 全局变量只初始化一次，不会重复加载 DLL。所有函数调用直接走 FFI，实测拆分后的 SDL3 烟花效果与原始单文件版性能完全持平（~150 FPS）。

> **⚠️ 常见陷阱**：只有用 `export` 显式导出的变量/函数才能在外部模块通过 `use` 访问。如果引用未导出的符号，编译器**不报错**，但运行时读到的是未定义值（有时是 0 甚至垃圾值），导致难以排查的逻辑错误。例如 SDL3 库拆分为多个子模块后，入口模块 `SDL3.leno` 必须逐一手动 `export var` 需要对外暴露的每个常量，遗漏任何一个都会出现"Dict 莫名只有 3 个 key"这样的问题。**经验法则**：拆分模块时，把所有子模块的 `export` 逐条检查，确保入口模块完整 re-export。

### face 方法的返回类型

`face` 的方法返回类型支持 `clib` 类型（如需要返回 FFI 句柄的接口）：

```leno
import ffi

clib handle_lib { i32 do_sth(i32 x) }

export face Handleable {
    func getHandle(): handle_lib
}

export struct Holder impl Handleable {
    handle_lib _h = null
    func getHandle(): handle_lib { return self._h }
}
```

### cstruct 跨模块使用

`use` 也支持导入其他模块定义的 `cstruct` 类型：

```leno
// cs_def.leno
import ffi
export cstruct TT {
    u32 id
    u32 value
}
```

```leno
// main.leno - use 导入后直接用类型名
import "cs_def.leno" as cs
use cs.TT

main() {
    var t = TT.malloc()        // ✅ 直接使用 TT 类型名
    t.id = 1; t.value = 100
    t.free()
}
```

也可以不 `use`，通过模块路径访问：`var t = cs.TT.malloc()`。

### 导入泛型 struct 并调用方法

模块中导出的泛型 struct 可以通过 `use` 导入类型，然后直接实例化和调用方法：

```leno
// container.leno
export struct Box[T] {
    T value

    func get(): T {
        return self.value
    }

    func add(T v): T {
        return self.value + v
    }
}
```

```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
// main.leno
import "container.leno" as cm
use cm.Box

var intBox = new Box[int](value=42)
print(intBox.get())        // 42
print(intBox.add(8))       // 50

// 链式方法调用
var outer = new Box[Box[int]](value=intBox)
print(outer.get().get())   // 42

// type() 正确显示泛型类型
print(type(intBox))        // Box[int]
print(type(outer))         // Box[Box[int]]
```

> **💡 泛型 struct 方法调用要点**
>
> - `use` 导入泛型 struct 后，可以直接用 `new Box[int](...)` 实例化
> - 方法调用时，编译器会根据实例化的类型参数正确推断方法返回类型
> - 链式调用（如 `outer.get().get()`）每一步的返回类型都能正确推断
> - `type()` 返回带类型参数的名称（如 `"Box[int]"`），嵌套泛型也能正确显示

### io 模块使用

```leno
import io

main() {
    print("Hello LenoLang")     // 全局 print
    print("通过io模块访问")   // 模块方式访问
}
```

### times 时间模块

```leno
import times
import times as ti  // 常用别名

main() {
    // 获取当前时间戳（毫秒）
    var start = ti.ms()

    // 执行一些代码...
    for 1000000 {}  // 模拟耗时操作

    var end = ti.ms()
    print($"耗时: {end - start}ms")
}
```

### rands 随机数模块

```leno
import rands

main() {
    // 生成 0-1 之间的随机小数
    var r1 = rands.om()

    // 生成指定范围内的随机整数 [min, max]
    var dice = rands.ints(1, 6)       // 掷骰子：1-6

    // 生成指定范围内的随机小数
    var r2 = rands.floats(0.0, 100.0)

    // 随机布尔值（指定概率）
    var coin = rands.bools(0.5)       // 50% 概率为 true

    // 从数组中随机选择元素
    var arr = ["苹果", "香蕉", "橙子"]
    var fruit = rands.choice(arr)

    // 从数组中随机采样 n 个元素
    var numbers = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
    var sample = rands.sample(numbers, 3)  // 随机选3个

    // 随机打乱数组（返回新数组）
    var shuffled = rands.shuffle(numbers)

    // 生成指定长度的随机字符串
    var code = rands.str(8, "abcdef123456")  // 8位随机字符

    // 生成指定范围的随机排列（1到n的随机排列）
    var permutation = rands.int_array(1, 10)  // [1..10] 的随机排列

    // 设置随机种子（用于可重复的随机序列）
    rands.seed(12345)
    var seq1 = rands.ints(1, 100)
    rands.seed(12345)  // 重置种子
    var seq2 = rands.ints(1, 100)  // seq1 == seq2
}
```

### maths 数学模块

```leno
import maths

main() {
    // 基本运算
    print(maths.sqrt(16))       // 4.0 - 平方根
    print(maths.abs(-5))        // 5 - 绝对值
    print(maths.pow(2, 3))      // 8 - 幂运算

    // 取整函数
    print(maths.round(3.7))     // 4 - 四舍五入
    print(maths.ceil(3.2))      // 4 - 向上取整
    print(maths.floor(3.8))     // 3 - 向下取整
    print(maths.trunc(3.9))     // 3 - 截断小数

    // 三角函数（弧度制）
    print(maths.sin(0))         // 0.0
    print(maths.cos(0))         // 1.0
    print(maths.tan(0))         // 0.0
    print(maths.asin(0))        // 0.0 - 反正弦
    print(maths.acos(1))        // 0.0 - 反余弦
    print(maths.atan(0))        // 0.0 - 反正切
    print(maths.atan2(1, 1))    // 0.785... - 四象限反正切

    // 对数和指数
    print(maths.log(2.718))     // 自然对数
    print(maths.log10(100))     // 2 - 常用对数
    print(maths.exp(1))         // 2.718... - e^x

    // 工具函数
    print(maths.max(3, 7, 2))   // 7 - 最大值
    print(maths.min(3, 7, 2))   // 2 - 最小值
    print(maths.deg(3.14159))   // 180 - 弧度转角度
    print(maths.rad(180))       // 3.14159... - 角度转弧度
    print(maths.sign(-5))       // -1 - 符号函数

    // 常量
    print(maths.pi())           // 3.14159...
    print(maths.e())            // 2.71828...

    // 数字实例方法（无需导入 maths）
    var num = 16
    print(num.sqrt())           // 4.0
    print((-5).abs())           // 5
    print(2.pow(3))             // 8
    print(3.7.round())          // 4
    print(3.2.ceil())           // 4
    print(3.8.floor())          // 3
}
```

**更多常用函数**（完整列表与精度/开销说明见 [module_maths.md](module_maths.md)）：

| 分类 | 常用函数 |
|---|---|
| 限幅/插值 | `clamp(v,lo,hi)`、`lerp(a,b,t)`、`saturate(v)`、`smoothstep(t)`、`smootherstep(t)` |
| 整数版（GUI/像素首选） | `roundi`、`absi`、`mini`、`maxi`、`clampi`、`mod(a,b)`（正取模） |
| 区间/环形 | `remap(v,inLo,inHi,outLo,outHi)`、`inverse_lerp`、`wrap(v,lo,hi)` |
| 缓动 | `ease_in_quad`、`ease_out_quad`、`ease_in_out_quad`、`ease_out_cubic`、`ease_out_back` |
| 角度 | `angle_delta`、`lerp_angle`、`wrap_angle` |
| 浮点小工具 | `fract`、`step`、`snap`、`approx_eq`、`dist`、`hypot`、`rsqrt`、`sin_fast`/`cos_fast` |

> `abs/clamp/min/max/lerp/smoothstep/saturate/fract/roundi/clampi/mini/maxi/mod`
> 这几个会被编译期内联成一条 `OP_MATH_FAST` 指令，调用比手写还快（实测见模块文档）。

### files 文件操作模块

```leno
import files
import dirs

main() {
    // ⚠ 示例一律在**临时目录**里操作：用相对路径会在你自己的项目根读写，
    //   而文档示例是会被真跑的（本站的文档代码校验就是这么干的）。
    var dir = dirs.join(_tmpdir(), "leno_files_demo")
    if not dirs.exists(dir) {
        dirs.mkdir(dir)
    }
    var p = dirs.join(dir, "data.txt")

    // 简单读写（适合小文件）
    files.write(p, "Hello, World!")
    print(files.read(p))          // Hello, World!
    print(files.exists(p))        // true

    // 打开文件写（模式: "r"读, "w"写, "a"追加, "rb"二进制读, "wb"二进制写）
    var f = files.open(p, "w")
    f.write("Line 1\n")
    f.write("Line 2\n")
    f.close()

    // 读回全部内容
    var f2 = files.open(p, "r")
    var text = f2.read()
    f2.close()
    print(text)

    // 文件大小（字节；文本模式下 \n 会写成 \r\n，所以是 16 不是 14）
    var f3 = files.open(p, "rb")
    print(f3.len())               // 16
    f3.close()

    // 用完删掉（返回是否成功）
    print(files.delete(p))        // true
}
```

输出：

```text
Hello, World!
true
Line 1
Line 2

16
true
```

> **⚠️ 注意：文件操作后必须调用 close()**
>
```leno
var f = files.open("data.txt", "w")
f.write("content")
f.close()  // 不要忘记关闭
```

### jsons JSON 模块

```leno
import jsons
import dirs
import files

main() {
    // 解析 JSON 字符串
    var obj = jsons.decode('{"name": "Leno", "version": 1.0}')

    // ⚠ decode 返回 any：不能直接 obj.name / obj["name"]
    //   取值用 jsons.get_* 或 jsons.dig（见下），或先 as 成具体容器
    var name = jsons.get_str(obj, "name", "")
    print(name)                                  // Leno
    var version = jsons.get_float(obj, "version", 0.0)
    print(version)                               // 1.0
    print(jsons.dig(obj, "name"))                // Leno（按路径取值）

    // 解析数组：先收窄到 Array[any] 才能下标
    var arr = jsons.decode('[1, 2, 3]') as Array[any]
    print(arr[0])                                // 1

    // 编码为 JSON
    var data = {name: "测试", count: 42}
    var json_str = jsons.encode(data)
    print(json_str)         // {"name":"测试","count":42}

    // 美化输出
    var pretty = jsons.encode_pretty(data)
    print(pretty)
    // {
    //   "name": "测试",
    //   "count": 42
    // }

    // 文件操作：read_file 同样返回 any，取值方式与 decode 一致
    //   ⚠ 写临时目录，不要用相对路径（会在你的项目根留下 data.json）
    var jp = dirs.join(_tmpdir(), "leno_data.json")
    jsons.write_file(jp, data)
    var loaded = jsons.read_file(jp)
    print(jsons.get_str(loaded, "name", ""))      // 测试
    print(files.delete(jp))                       // true
}
```

**常用取值助手**（`get_str/int/float/bool` 返回**对应具体类型**，`get_obj` 返回 `any`；缺失/类型不符时返回默认值或 `null`）：

| 函数 | 说明 |
|---|---|
| `jsons.get_str(obj, key, default)` | 取字符串 |
| `jsons.get_int(obj, key, default)` | 取整数 |
| `jsons.get_float(obj, key, default)` | 取浮点数 |
| `jsons.get_bool(obj, key, default)` | 取布尔值 |
| `jsons.get_obj(obj, key)` | 取嵌套对象（`any`，缺失返回 `null`） |
| `jsons.dig(obj, path)` | 按路径逐层取值，任一层缺失即 `null`（2026-11-03 新增） |
| `jsons.keys(obj)` | 取对象的所有键 |

`dig` 的路径两种写法等价，数组下标用 `int` 或"整串数字"的段：

```leno
var data = jsons.decode('{"user":{"name":"A","tags":["x","y"]}}')

print(jsons.dig(data, "user.name"))            // A
print(jsons.dig(data, ["user", "tags", 0]))     // x
print(jsons.dig(data, "user.tags.0"))           // x
print(jsons.dig(data, "user.nope"))             // null（不会崩）
```

### sockets 网络模块

```leno
import sockets
import io

main() {
    // TCP 连接到服务器
    Socket conn = sockets.connect("www.example.com", 80)

    if conn != null {
        // 发送 HTTP 请求
        var request = "GET / HTTP/1.0\r\nHost: www.example.com\r\n\r\n"
        conn.send(request)

        // 接收响应
        var response = conn.recv(1024)
        print(response)

        // 关闭连接
        conn.close()
    }
}
```

#### 异步 socket 配合 arecv/aaccept

配合 `async`/`await` 和 `asyncs` 模块，可以实现非阻塞的多客户端并发服务器：

```text
// 【服务端示例】需要真实客户端连接，单跑会一直阻塞等数据。
import sockets
import asyncs
import io

async func handle_client(Socket client, int id) {
    print($"[#{id}] 客户端已连接")
    while true {
        var data = await client.arecv(1024)
        if data == null { break }
        client.send("Echo: " + data)
        if data == "DISCONNECT" {
            client.close()
            return
        }
    }
    client.close()
}

async func echo_server(int port) {
    var server = sockets.listen("127.0.0.1", port)
    if server == null { return }
    var client_id = 0
    while true {
        var client = await server.aaccept()
        if client == null { break }
        client_id = client_id + 1
        handle_client(client, client_id)
    }
    server.close()
}

main() {
    echo_server(8080)
    asyncs.run()  // 事件循环会自动等待 I/O 完成，无需保活协程
}
```

> 详见 [module_sockets.md](module_sockets.md) 的"异步 IO"章节。

### dirs 目录操作模块

```leno
import dirs

main() {
    // 获取当前工作目录
    var cwd = dirs.cwd()
    print(cwd)
    
    // 检查路径是否存在
    if dirs.exists("data.txt") {
        print("文件存在")
    }
    
    // 判断是文件还是目录
    print(dirs.is_file("data.txt"))     // true/false
    print(dirs.is_dir("/tmp"))          // true/false
    
    // 获取文件信息（返回结构体 DirInfo，字段类型编译期已知 ⇒ 直接用字段 ✓）
    var info = dirs.stat("data.txt")
    print(info.size)            // 文件大小（int）
    print(info.mtime)           // 修改时间（int）
    print(info.is_dir)          // 是否是目录（bool）
    print(info.exists)          // 是否存在（bool）
    
    // 创建和删除目录
    dirs.mkdir("new_folder")
    dirs.rmdir("new_folder")
    
    // 列出目录内容
    var entries = dirs.listdir(".")
    for entries to entry {
        print(entry)
    }
    
    // 路径操作
    print(dirs.sep())                   // 路径分隔符 (\ 或 /)
    print(dirs.join("a", "b", "c"))     // a/b/c
    print(dirs.basename("/home/user/file.txt"))  // file.txt
    print(dirs.dirname("/home/user/file.txt"))   // /home/user
    print(dirs.extname("file.txt"))              // .txt
}
```

### strings 字符串处理模块

```leno
import strings

main() {
    // 字符串反转
    print(strings.reverse("abc"))       // cba
    
    // 重复字符串
    print(strings.rep("ha", 3))         // hahaha
    
    // 获取字符 ASCII 码
    print(strings.byte("Hello", 0))     // 72 (H)
    print(strings.byte("Hello", -1))    // 111 (o, 负数索引)
    
    // 从 ASCII 码创建字符串
    print(strings.char(72, 101, 108, 108, 111))  // Hello
    
    // 查找子串位置（0-indexed 字符索引，未找到返回 -1）
    var text = "Hello, World! Hello!"
    print(strings.find(text, "Hello"))      // 0
    print(strings.find(text, "Hello", 1))   // 14 (从位置1开始找)
    print(strings.find(text, "xyz"))        // -1 (未找到)

    // Unicode 字符串查找
    var cn = "你好世界"
    print(strings.find(cn, "世界"))         // 2（字符索引）
    print(strings.len(cn))                   // 4（字符数）
    print(strings.byte_len(cn))              // 12（字节数）

    // 字节级切片（用于二进制数据处理）
    print(strings.byte_slice(cn, 0, 2))     // "你"（取前3个字节；闭区间含 end）
    print(strings.byte_slice(cn, 3, 5))     // "好"（取第3-5字节）
}
```

#### format 格式化函数

`format()` 是全局函数，无需导入模块即可使用，支持类似 C 语言 printf 的格式说明符。

**基本语法**：`format(格式字符串, 参数1, 参数2, ...)`

格式字符串中的 `%X` 称为**格式占位符**，每个占位符按顺序对应后面的一个参数。

##### 格式说明符一览

| 说明符 | 说明 | 示例 |
|--------|------|------|
| `%s` | 字符串 | `format("Hello %s", "World")` → `"Hello World"` |
| `%d` / `%i` | 整数 | `format("Age: %d", 25)` → `"Age: 25"` |
| `%u` | 无符号整数 | `format("%u", 42)` → `"42"` |
| `%f` | 浮点数 | `format("Pi = %f", 3.14)` → `"Pi = 3.140000"` |
| `%e` / `%E` | 科学计数法 | `format("%e", 1234.5)` → `"1.234500e+03"` |
| `%g` / `%G` | 自动选择 %f 或 %e | `format("%g", 1234.5)` → `"1234.5"` |
| `%c` | 字符（ASCII码） | `format("Char: %c", 65)` → `"Char: A"` |
| `%x` / `%X` | 十六进制 | `format("Hex: %x", 255)` → `"Hex: ff"` |
| `%o` | 八进制 | `format("Oct: %o", 8)` → `"Oct: 10"` |
| `%b` | 二进制 | `format("Bin: %b", 10)` → `"Bin: 1010"` |
| `%t` | 布尔值（true/false） | `format("Flag: %t", true)` → `"Flag: true"` |
| `%%` | 百分号（转义） | `format("100%%")` → `"100%"` |

##### 宽度与对齐

在 `%` 和格式字母之间插入数字，可以控制输出的最小宽度：

```leno
main() {
    // 右对齐（默认），宽度10
    format("%10s", "hi")      // "        hi"
    
    // 左对齐，用 - 标志
    format("%-10s", "hi")     // "hi        "
    
    // 数值右对齐
    format("%5d", 42)         // "   42"
    
    // 数值左对齐
    format("%-5d", 42)        // "42   "
    
    // 零填充（仅数值类型）
    format("%05d", 42)        // "00042"
}
```

##### 精度控制

用 `.数字` 控制浮点数的小数位数或字符串的截取长度：

```leno
main() {
    // 浮点数保留2位小数
    format("%.2f", 3.14159)   // "3.14"
    
    // 浮点数保留0位小数
    format("%.0f", 3.14159)   // "3"
    
    // 宽度 + 精度组合
    format("%8.2f", 3.14)     // "    3.14"
    
    // 字符串截取前3个字符
    format("%.3s", "Hello")   // "Hel"
    
    // 科学计数法精度
    format("%.2e", 1234.5)    // "1.23e+03"
}
```

##### 标志位

| 标志 | 含义 | 示例 |
|------|------|------|
| `-` | 左对齐（默认右对齐） | `format("%-10s", "hi")` → `"hi        "` |
| `0` | 零填充（数值类型） | `format("%05d", 42)` → `"00042"` |
| `+` | 显示正号 | `format("%+d", 42)` → `"+42"` |
| ` ` | 正数前加空格 | `format("% d", 42)` → `" 42"` |
| `#` | 替代形式 | `format("%#x", 255)` → `"0xff"` |

`#` 标志的替代形式：
- `%#x` → 加 `0x` 前缀（如 `0xff`）
- `%#X` → 加 `0X` 前缀（如 `0xFF`）
- `%#o` → 加 `0` 前缀（如 `010`）
- `%#b` → 加 `0b` 前缀（如 `0b1010`）

##### 完整格式语法

格式占位符的完整语法为：

```text
%[标志][宽度][.精度]格式字母
```

例如 `%+08.2f` 表示：显示正号(`+`)、零填充(`0`)、最小宽度8、保留2位小数(`.2`)、浮点数(`f`)。

```leno
main() {
    format("%+08.2f", 3.14)   // "+0003.14"
    format("%-10.3s", "Hello")  // "Hel       "
    format("%#010x", 255)     // "0x000000ff"
}
```

##### 类型自动转换

`%s` 可以接受非字符串参数，会自动转换：

```leno
main() {
    format("Value: %s", 42)      // "Value: 42"（int → string）
    format("Value: %s", 3.14)    // "Value: 3.14"（float → string）
    format("Value: %s", true)    // "Value: true"（bool → string）
}
```

如果类型不匹配（如 `%d` 传入字符串），输出 `<type_error>`；参数不足时输出 `<missing>`。

##### 常见用法示例

```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
main() {
    // 对齐表格
    print(format("%-10s %5d", "Apple", 5))
    print(format("%-10s %5d", "Banana", 12))
    // Apple         5
    // Banana        12
    
    // 格式化金额
    var price = 9.99
    print(format("Price: $%.2f", price))   // Price: $9.99
    
    // 进制转换
    var num = 255
    print(format("Dec: %d", num))          // Dec: 255
    print(format("Hex: %x", num))          // Hex: ff
    print(format("Oct: %o", num))          // Oct: 377
    print(format("Bin: %b", num))          // Bin: 11111111
    
    // 布尔值
    var active = true
    print(format("Status: %t", active))    // Status: true
    
    // 百分号转义
    print(format("Progress: %d%%", 85))    // Progress: 85%
}
```

### 模块高级用法

#### 循环依赖

Leno 支持模块间的循环依赖：

```leno
// module_a.leno
import "module_b.leno" as b

export var a_value = 10
export func a_func() {
    return "A calling B: " + b.b_func()
}
```

```leno
// module_b.leno
import "module_a.leno" as a

export var b_value = 20
export func b_func() {
    return "B (a_value=" + a.a_value + ")"
}
```

#### 同名不同路径的模块

可以同时导入不同路径的同名模块：

```leno
import "folder1/utils.leno" as u1
import "folder2/utils.leno" as u2

main() {
    print(u1.get_info())   // utils from folder1
    print(u2.get_info())   // utils from folder2
}
```

#### 模块重复导入

同一个模块被多个模块导入时，只会加载一次：

```leno
// shared.leno
export var init_count = 0
export func init() {
    init_count = init_count + 1
    return init_count
}
```

```leno
// main.leno
import "module_a.leno" as ma  // module_a 也导入 shared
import "module_b.leno" as mb  // module_b 也导入 shared
import "shared.leno" as direct

main() {
    print(ma.use_shared())      // count=1
    print(mb.use_shared())      // count=2 (同一个 shared 模块)
    print(direct.get_count())   // 2
}
```

#### 相对路径导入

支持使用相对路径导入上级目录的模块：

```leno
// sub/folder/test.leno
import "../../root_module.leno" as root
import "./sibling.leno" as sib

main() {
    print(root.get_value())
    print(sib.get_value())
}
```

#### 特殊字符路径

支持中文路径、空格路径等：

```leno
import "中文文件夹/模块.leno" as cn
import "folder with spaces/module.leno" as sp
import "folder-with-dashes/module.leno" as dash

main() {
    print(cn.say_hello())
    print(sp.get_value())
    print(dash.get_value())
}
```

#### 导入别名限制

别名不能使用关键字或内部模块名称：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
import "myfile.leno" as io       // ❌ 错误：io 是内部模块
import "myfile.leno" as if       // ❌ 错误：if 是关键字
import "myfile.leno" as mymod    // ✅ 正确
```

### 模块放进数组会变成什么（2026-12-01 实测重写）

**一句话**：模块可以放进容器，但放进去之后它是个**不透明的值** —— 不能按字典取字段，也不能在元素上 `.方法()`。

```leno
import maths
import strings

main() {
    var modules = [maths, strings]
    print(type(modules))        // "Array[any]"（不是 Array[Dict[...]]）
    print(type(modules[0]))     // "null"  ← 模块值本身没有可观测类型
    print(_str(modules[0]))     // "null"
}
```

要调模块里的函数，**只能直接写模块名**：

```leno
print(_str(maths.fmod(5.5, 2.0)))    // 1.5 ✓
```

下面两种"想动态挑一个模块方法来调"的写法都**编不过**：

```text
modules[0].sqrt(4.0)                  // ✗ [语义错误] 类型 'Dict' 没有方法 'sqrt'
var ops = [maths.fmod, maths.pow]     // ✗ [语义错误] 模块 'maths' 中没有常量 'fmod'
```

**原因**：模块是「命名空间」而不是「数据」；模块方法**不是一个能被取出来的值**
（`maths.fmod` 只能被调用，不能当函数对象传走）。所以"把模块或模块方法塞进容器再挑一个调"这条路本身不通。

**想动态选择能力，用这三种写法（都实测能跑）：**

```leno
import maths

// ① 把**本文件函数**放进数组 —— 函数是一等值，可存、可传、可调
func myMod(float a, float b): float { return maths.fmod(a, b) }
func myPow(float a, float b): float { return maths.pow(a, b) }

main() {
    var ops = [myMod, myPow]
    print(_str(ops[0](5.5, 2.0)))      // 1.5
}
```

```leno
// ② 用 struct 包一层方法（最推荐：有类型、能补参数、可读性最好）
import maths

struct MathOps {
    func mod(float a, float b): float { return maths.fmod(a, b) }
    func power(float a, float b): float { return maths.pow(a, b) }
}

main() {
    var ops = [new MathOps()]
    print(_str(ops[0].mod(5.5, 2.0)))      // 1.5
    print(_str(ops[0].power(2.0, 10.0)))   // 1024.0
}
```

③ 干脆不存：用 `switch` / `if` 按用途分支，直接写模块名调用 —— 模块数量有限时最省事。

> **设计原则**：需要动态选择能力时，把**函数**或 **struct 方法**放进容器，而不是把模块本身放进去。
> （`struct` 字段也不能声明成 `any` 或 `func(...)`：前者报「struct 字段不能使用 any」，后者不是合法类型写法。）

***

