# Leno 进阶篇

> 《Leno 语言入门》共三篇：**入门篇** → **进阶篇** → **参考篇**。
> 本篇：语言特性：struct / face / enum、注解、解构声明、异常与 defer。三篇可单独阅读，本篇不依赖其它篇。

← 上一篇：[入门篇](Leno入门篇.md) · 下一篇：[参考篇](Leno参考篇.md) →

**本篇目录**

- [注解（@）](#注解)
- [结构体（Struct）](#结构体-struct)
- [face（接口）](#face-接口)
- [枚举（Enum）](#枚举-enum)
- [解构声明](#解构声明)
- [异常处理（try-catch-finally）](#异常处理-try-catch-finally)
- [defer（延迟执行）](#defer-延迟执行)

---

## 注解（@）

注解是**编译期元数据**：写在声明前面，告诉编译器“关于这个声明的一些信息”。
它**不产生任何字节码**，运行时完全看不见。

### 语法

```leno
@名字                              // 无参
@名字("字符串")                     // 一个字符串
@名字(42)                           // 数字
@名字(true)                         // 布尔
@名字(["a", "b", "c"])              // 字符串数组（最常用）
```

- 只对**紧随其后的那一个声明**生效（写在 `export` 前面也认，会穿透到里面的 `func`/`struct`）
- 参数**只能是字面量**：字符串 / 数字 / `true` / `false` / 字符串数组。
  不能写表达式、不能引用变量 —— 注解是“编译期数据”，一旦允许求值就要设计
  “求值失败怎么办、按什么顺序求”，不值得
- 可以叠加（语法上允许写多条注解；**目前只有 `@optkeys`**，所以暂时用不到叠加）：

```text
// 【签名示意】`{ ... }` 表示"实现略"，整块不能直接跑；
// 这一节要看的是 @optkeys 对**字典键**的校验。
@optkeys(["w", "h"])
export func createHBox(Dict opts): HBox { ... }
```

> ⚠ `@deprecated` 这类注解**尚未实现**（parser 会报「不认识的注解」）——
> 想标废弃请在函数注释里写明，不要把 `@deprecated` 写进代码（会编译失败）。

> 相邻的两个函数**互不影响**：`@optkeys` 只属于它下面那一个声明，
> 后面没写注解的函数照旧不检查。

### 目前唯一的注解：`@optkeys`

**它解决什么问题**：LenoSDL3 的控件都用 `Dict` 传选项，键名写错（`tip` 打成 `tilp`、
`pad_x` 打成 `pad_xx`）以前是**运行时静默丢弃** —— 界面少个提示、看着一切正常，只能靠肉眼比对。

`@optkeys` 把“这个构造函数认哪些键”告诉编译器 ⇒ **编译期**就报出来：

```text
// 【签名示意】`{ ... }` 表示"实现略"，整块不能直接跑；
// 这一节要看的是 @optkeys 对**字典键**的校验。
@optkeys(["x", "y", "w", "h", "pad_x", "spacing", "bg_color"])
export func createBox(Dict opts): HBox { ... }

main() {
    var b = createBox({w: 100, pad_xx: 4})
    //                       ^^^^^^
    //  编译期：[警告] createBox 的 opts 不认识键 'pad_xx'
    //          提示: 你是不是想要 'pad_x'？
}
```

**框架里已经全部写好了**，你直接写代码就能享受到：

```leno
var btn = SDL3.createButton({text: "确定", tilp: "提示"})
//   [警告] createButton 的 opts 不认识键 'tilp'
//          提示: 你是不是想要 'tip'？
//          提示: 接受的键见 …\LenoSDL3\lib\SDL3.leno 里该函数的 @optkeys
```

LenoSDL3 的 **48 个** `createXxx` 都带注解，跨模块调用同样生效。

### 三条规则（都是为了不误伤）

| 规则 | 说明 |
|---|---|
| **只查字面量** | `createBox({w: 1})` 会查；`createBox(opts)`（传变量）**一律放行** —— 静态不可知，宁漏勿误报 |
| **`@optkeys("*")` = 不查** | 某个构造函数确实接受任意键时这么写 |
| **只警告，不中断编译** | 不会让编译失败，`--check` 仍算通过 |

### 键值类型检查：`@optkeys(["visible:bool"])`

键名写错只是“选项不生效”；**值类型写错是逻辑静默走反**。最典型的坑是多写一对引号：

```leno
createLabel({text: "你好", visible: "false"})
```

`"false"` 是非空字符串，在真假判定里是**真** ⇒ 界面行为反了，而编译不报、运行也不报
（`?? false` 只做空值兜底，不会把字符串转成 bool）。

键名后面加 `:类型` 就能在编译期拦住：

```text
// 【签名示意】`{ ... }` 表示"实现略"，整块不能直接跑；
// 这一节要看的是 @optkeys 对**字典键**的校验。
@optkeys(["visible:bool", "w:num", "tip:string", "headers:Array", "align"])
func createBox(Dict opts): HBox { ... }
```

| 类型词 | 接受的实参 |
|---|---|
| `int` | 整数 |
| `float` | 浮点**和整数**（int→float 是本语言允许的隐式转换） |
| `num` | **数字**：int / float 都收（`x / y / w / h` 这类尺寸键用它最贴切） |
| `bool` | `true` / `false` |
| `string` | 字符串 |
| `Array` | 数组（`Array[int]` / `Array[Array[int]]` 只认外层，元素类型暂不检查） |
| 不写 | 不查（默认，占绝大多数） |

口径与键名检查一致，都是为了不误伤：

- 只查**字面量和已知类型的变量**；函数调用结果、`null` 一律放行
- 只**警告**，不中断编译
- 类型词拼错（写成 `bolean`）⇒ 退化成“不查”，不报错
- 报错文案显示你写的**原词**（写 `num` 就报“期望 num”）

> LenoSDL3 的 48 个 `createXxx` 已标注 637 处（`num 238 / bool 157 / float 104 / string 82 / int 38 / Array 18`），
> 你在应用里写错类型，编译期就会看到警告。

### 给自己的函数加注解

```text
// 【签名示意】`{ ... }` 表示"实现略"，整块不能直接跑；
// 这一节要看的是 @optkeys 对**字典键**的校验。
// 你的框架/工具函数也可以声明白名单
@optkeys(["title", "width", "color"])
export func makeCard(Dict opts): Card { ... }
```

> ⚠ 键表要**覆盖实现里真正会读的每一个键**。少写一个，调用方传那个键时就会误报；
> 多写一个只是“合法但不检查”，无害 —— 所以**宁可多、不可少**。

### 不认识的注解会报错

```leno
@optkey(["w"])        // 拼错了
// 编译期：[语法错误] 不认识的注解 '@optkey'
//          提示: 你是不是想要 '@optkeys'？
```

这条很重要：注解拼错等于没写，而且代码看着完全正常，比任何错误都难发现。

***


## 结构体（Struct）

Leno 的 struct 不仅是数据结构，还支持面向对象编程：字段、方法、类型守卫等。

**快速入门：**

```leno
// 定义一个 struct
struct Point {
    int x = 0
    int y = 0
}

// 创建实例
main() {
    var p = new Point()    // 创建 Point 实例
    p.x = 10            // 访问字段
    p.y = 20
    print(p)            // 输出: Point{x=10, y=20}
}
```

### 定义结构体

```leno
struct Point {
    int x
    int y
}

// 带默认值
struct Rectangle {
    int x = 0
    int y = 0
    int width
    int height
}
```

> **⚠️ 同一行写多个字段时必须用 `;` 分隔（2026-11-15 起编译期报错）**
>
> 换行就是分隔；**同一行只写空格不算分隔**。方法、`const` 关联常量与字段之间同理。
>
```leno
struct P { int x; int y }      // ✓
struct P { int x int y }       // ✗ 同一行的 struct 成员之间必须用 ';'（或者换行）
```

**💡 方法里自引用写 `self`（不是 `this`）**

```leno
struct Box {
int v = 0
func bump(): void { self.v = self.v + 1 }   // ✓ self
func me(): Box { return self }              // ✓ 返回的就是该对象本身（引用语义）
}
```

`this` 是 C++ / Java / C# 的习惯 ✗ —— Leno 里**没有这个关键字**，写它会报
「未定义的变量: this」（现在会**顺带提示**改 `self` ✓）。

**💡 建议：使用有意义的默认值**

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// ✅ 好的设计：合理的默认值
struct ServerConfig {
string host = "localhost"
int port = 8080
int timeout = 30
bool enableLog = true
}

// ❌ 不推荐：所有字段都是 0/空值
struct ServerConfig {
string host = ""
int port = 0
int timeout = 0
bool enableLog = false
}
```

### 创建结构体实例

```leno
// 命名参数创建（推荐）
var p1 = new Point(x = 10, y = 20)
var rect = new Rectangle(x = 0, y = 0, width = 100, height = 50)

// 空参数创建（字段使用默认值）
var p2 = new Point()        // x = null, y = null
var rect2 = new Rectangle() // x = 0, y = 0, width = null, height = null
```

> **⚠️ 注意：struct 创建必须使用** **`new`** **关键字和命名参数形式**
>
```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
var p = new Point(10, 20)      // ❌ 错误：必须使用 new Point(x = 10, y = 20)
var p = new Point(x = 10, y = 20)  // ✅ 正确
```

### 访问和修改字段

```leno
var p = new Point(x = 10, y = 20)

// 使用点号访问（推荐，O(1) 直接索引）
print(p.x)      // 10
print(p.y)      // 20

// 修改字段
p.x = 100
p.y = 200
print(p.x)      // 100

// 使用索引访问（等价于点号，但较慢，O(n) 字符串查找）
var x2 = p["x"]
var y2 = p["y"]
```

> **💡 性能提示**：优先使用 `obj.field` 而不是 `obj["field"]`。点号访问在编译期确定字段索引，运行时直接定位；索引访问需要运行时字符串查找。

### null 默认值与编译时警告

**⚠️ 重要：默认值为 null 的字段，访问其成员会有编译时警告**

```text
// 【演示错误】对不支持索引的对象取下标会报错，这里正是演示它。
struct Container {
    Dict? data = null      // 默认 null
    Array? items = null    // 默认 null
}

struct Outer {
    Container? inner = null
}

main() {
    var c = new Container()

    // ✅ 获取 null 本身 - 不警告
    var d = c.data

    // ⚠️ 访问 null 字段的成员 - 编译时警告（不阻断编译）
    var v = c.data["key"]     // [空值链式访问] 字段 'c.data' 默认值为 null...
    var item = c.items[0]     // [空值链式访问] 字段 'c.items' 默认值为 null...

    // ⚠️ 链式访问 null 字段
    var o = new Outer()
    var x = o.inner.data      // [空值链式访问] 字段 'o.inner' 默认值为 null...
}
```

> **注意**：从 2026-07-12 起，null 字段链式访问从**编译错误**改为**编译警告**。编译会通过，但运行时如果字段确实为 null 则会报错。建议先检查非 null 再访问。

**在方法中访问 null 字段**：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
struct LinkedList {
    Node head = null

    func getFirst():int {
        // ❌ 编译时警告：访问可能为 null 的字段
        return head.value
    }

    func safeGetFirst():int {
        // ✅ 先检查再访问
        if (head != null) {
            return head.value
        }
        return 0
    }
}
```

---

### 可空类型 `Type?`（推荐方案）

**`Type?`** 是可空类型语法——在类型名后加 `?`，表示该字段/变量**可以为 null**。这是解决上面 null 默认值问题的**推荐方案**。

#### 基本用法

```leno
struct Font {
    int size = 15
    string path = ""
}

struct Widget {
    Font? _font           // 可空 Font，默认为 null（不递归分配）
    string name = ""      // 非 nullable，有默认值
    int x = 0             // 非 nullable int
}

main() {
    var w = new Widget()
    print(w._font == null)    // true —— 可空字段默认 null
    print(w.name)             // "" —— 非 nullable 字段正常

    w._font = new Font(size=20)  // 赋值后不为 null
    print(w._font != null)       // true
}
```

#### `Type?` vs 非 nullable struct 的区别

| 声明方式 | 默认值 | `== null` | 编译警告 |
|---------|--------|-----------|---------|
| `Font _font` | 递归分配 Font 实例 | 永远为 false ⚠️ | struct == null 会警告 |
| `Font? _font` | null | null 时为 true ✅ | 无警告 |
| `Font _font = null` | null | null 时为 true | 无警告 |

#### 用 `is` 进行类型窄化

可空类型访问成员前，用 `is` 检查并窄化类型：

```leno
struct Widget {
    Font? _font

    func get_font_size(): int {
        if _font is Font {
            return _font.size    // is 窄化后，_font 视为 Font 访问
        }
        return 0
    }
}
```

`switch case is` 同样支持窄化：

```leno
switch _font {
    case is Font {
        print(_font.size)    // 窄化后安全访问
    }
}
```

#### 用 `?.` 安全访问（推荐简化写法）

对于「null 就跳过」的场景，`?.` 比 `if is` 更简洁：

```leno
struct Widget {
    Font? _font

    // 旧写法：手动 null 检查
    func old_set_size(int s) {
        if _font != null { _font.set_size(s) }
    }

    // 新写法：?. 一行搞定
    func new_set_size(int s) {
        _font?.set_size(s)
    }

    // 安全字段访问返回可空类型
    func get_size(): int {
        int? s = _font?.size      // _font 为 null 时 s = null
        if s != null { return s as int }
        return 0
    }

    // 链式安全访问
    func get_name_len(): int {
        string? n = _font?.name       // _font 为 null 时 n = null
        if n != null { return n.len() }
        return 0
    }
}
```

> **详见**：[安全访问运算符 `?.`](#用-安全访问-推荐简化写法)

#### 各种类型的 `Type?`

`?` 可用于任何类型：

```leno
struct Example {
    int? count           // 可空 int，默认 null
    float? ratio         // 可空 float，默认 null
    string? label        // 可空 string，默认 null
    bool? flag           // 可空 bool，默认 null
    Array[int]? items    // 可空数组，默认 null（不是空数组！）
    Dict[string, int]? data  // 可空字典，默认 null（不是空字典！）
    Point? origin        // 可空 struct，默认 null
}
```

> **注意**：`Array[int]?` 默认为 **null**，而 `Array[int]` 默认为**空数组** `[]`。同样 `Dict[K,V]?` 默认为 **null**，`Dict[K,V]` 默认为**空字典** `{}`。

#### 可空类型函数参数和返回值

```leno
// 可空参数
func greet(string? name): string {
    if name is string {
        return name         // is 窄化后作为 string 返回
    }
    return "world"
}

// 可空返回类型
func find_user(int id): User? {
    if id > 0 {
        return new User(id=id)
    }
    return null            // 返回 null 合法
}
```

#### 可空类型局部变量

```leno
func process() {
    Point? p = null        // 声明可空局部变量
    p = new Point(x=10)
    if p is Point {
        print(p.x)        // 窄化后安全访问
    }
    p = null              // 可重新赋 null
}
```

#### 可空值类型与算术运算

当可空值类型（`int?`、`float?`、`bool?`、`bigint?`）参与算术运算时，编译器按**能否在编译期断定它一定是 null** 分两档（2026-09-30 实测）：

| 情形 | 表现 |
| --- | --- |
| **能断定**（声明为 `null`、此后未赋值，**且不在 `if a != null` 窄化分支内**） | **编译错误** ✗（下例） |
| **不能断定**（如结构体字段还没赋过值） | 编译**通过**、**运行时**才报 `null 不能参与运算`（**不再有**"编译警告"这一档 ✓） |

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
main() {
    int? a = null
    int b = a + 1         // ❌ 编译错误：'a' 声明为 null 且此后未赋值 ⇒「null 不能参与算术运算」
    print(b)
}
```

**正确的写法**——先做 null 检查，在 `if` 分支内编译器会自动窄化类型：

```leno
main() {
    int? a = null
    if a != null {
        int b = a + 1     // ✅ 窄化后 a 视为 int，安全运算
        print(b)
    }
}
```

> 注：`if a != null` 分支内编译器会把 `a` 的**空窄化**考虑进去，不再判为"值确定为 null"
> ⇒ 上面这段写法从 2026-09-30 起可正常编译（此前版本有一处误报，见 `docs/待办与路线图.md` 的
> **T27**，已修复）。

> **规则总结**：
> - `null + 1`、`null - 1` 等 → **编译错误**（null 字面量直接参与运算）
> - `int? a = null; a + 1` → **编译错误**（编译期能断定 a 一定是 null ⇒ 2026-09-30 起不再是"警告"）
> - `if a != null { a + 1 }` → ✅ 安全（空窄化后 `a` 视为非空，可正常编译运算）
> - `string? s = null; s + "x"` → ✅ 安全（string 拼接天然处理 null）

#### 类型兼容规则

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
Point normal = new Point(x=1)
Point? opt = normal      // ✅ Type → Type? 兼容（非空赋给可空）

Point? opt2 = null
Point p2 = opt2          // ❌ Type? → Type 不兼容（可能为 null，不安全）
```

#### 非常量默认值限制

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
struct Bad {
    Point? pt = new Point(x=99)   // ❌ 编译错误：new 不是常量表达式
}

struct Good {
    Point? pt                      // ✅ 默认 null，在构造器或方法中赋值
}
```

> `Type?` 字段默认值仅支持**常量表达式**（数字、字符串、bool、null、数组字面量、字典字面量）。`new` 表达式需要在构造器或方法中初始化。

---

**⚠️ 重要：值类型字段必须指定默认值**

在 Leno 中，`float`、`int`、`bool` 等**值类型**字段如果不指定默认值，初始值是 **null** 而不是 0 或 false。这会导致算术运算产生**编译警告**或运行时错误：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
struct Counter {
    float value           // ❌ 初始值是 null，不是 0.0
    int count             // ❌ 初始值是 null，不是 0
    bool active           // ❌ 初始值是 null，不是 false
    // string name       // string 是引用类型，默认 null 合法
}

struct Counter {
    float value = 0.0     // ✅ 显式指定默认值
    int count = 0         // ✅ 显式指定默认值
    bool active = false   // ✅ 显式指定默认值
    string name = ""      // ✅ 显式指定默认值
}
```

**常见陷阱**：如果方法在 `set()` 初始化之前被调用，null 字段参与运算会产生警告或运行时错误：

```leno
struct Widget {
    float x; float y      // 没有默认值 → null

    func set(Dict opts) {
        x = opts.get("x", 0.0)   // 默认值 0.0 → 推断返回 float
        y = opts.get("y", 0.0)   // 无需 _float() 转换
    }

    func move(float dx, float dy) {
        // ⚠️ 如果 move() 在 set() 之前调用，x 和 y 是 null
        //（编译期**无法断定** ⇒ 编译通过，运行时才报错 —— 2026-09-30 实测，不再有编译警告这一档）
        // 运行时报错："null 不能参与运算"
        x = x + dx
        y = y + dy
    }
}
```

> **建议**：所有可能参与运算的**值类型**字段（`int`、`float`、`bool`、`bigint`），都应显式指定默认值，避免 null 导致的**运行时错误**（`null 不能参与运算`）。引用类型（`struct`、`string`、`Array`、`Dict` 等）默认就是 null，不需要写 `= null`。

### 结构体方法

在 struct 内部定义 func，实现面向对象编程：

```leno
struct Point {
    int x
    int y
    
    // 打印坐标
    func print_coord() {
        print("Point(" + x + ", " + y + ")")
    }
    
    // 计算到原点的距离
    func distance_to_origin():float {
        return maths.sqrt(x * x + y * y)
    }
    
    // 计算到另一个点的距离
    func distance_to(Point other):float {
        int dx = other.x - x
        int dy = other.y - y
        return maths.sqrt(dx * dx + dy * dy)
    }
    
    // 移动点（修改字段）
    func move(int dx, int dy) {
        x = x + dx
        y = y + dy
    }
}

// 使用方法
var p1 = new Point(x = 0, y = 0)
var p2 = new Point(x = 3, y = 4)

p1.print_coord()                    // Point(0, 0)
print(p1.distance_to_origin())      // 0.0
print(p1.distance_to(p2))           // 5.0

p1.move(10, 20)
p1.print_coord()                    // Point(10, 20)
```

**方法调用其他方法**：

```leno
struct Calculator {
    int value = 0

    func add(int n) {
        value = value + n
    }

    func double() {
        add(value)    // 调用同 struct 的其他方法
    }
}
```

> **⚠️ 注意：struct 字段仅在方法内部可直接访问**
>
> Leno 有**前向声明**——函数可以调用后面定义的函数，struct 可以引用后面定义的 struct。但 **struct 字段访问有作用域限制**：
>
> - **✅ 方法内部**：可以直接用 `field_name` 或 `self.field_name` 访问字段
> - **✅ 外部通过实例**：`obj.field_name` 可以访问
> - **❌ 外部函数的局部变量**：即使该变量的类型是某个 struct，也不能用 `new StructName()` 后直接 `.field` 赋值
>
```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
struct Point {
int x
int y

// ✅ 方法内直接访问字段
func move(int dx) {
x = x + dx       // 等价于 self.x = self.x + dx
}
}

// ✅ 外部通过实例访问
var p = new Point(x = 1, y = 2)
print(p.x)               // 1

// ❌ 外部函数中 new 出来的 struct 不能直接 .field 赋值
func makePoint(): Point {
var pt = new Point()
// pt.x = 100         // ❌ 编译错误："无法确定字段索引"
return new Point(x = 100, y = 200)  // ✅ 用构造参数
}
```

**解决方案**：把需要操作字段的逻辑放到 struct 的**方法**里。

```leno
struct Point {
int x; int y
func createFrom(int v): Point {     // ✅ 方法内可以操作字段
x = v; y = v; return self
}
}
```

**使用插值字符串输出 struct**：

推荐使用 `$"..."` 来格式化输出，比字符串拼接更简洁：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
struct Point {
    int x = 0
    int y = 0
}

main() {
    var p = new Point()
    p.x = 10
    p.y = 20

    // ❌ 字符串拼接，需要显式转换
    print("(" + _str(p.x) + ", " + _str(p.y) + ")")

    // ✅ 插值字符串，自动转换
    print($"({p.x}, {p.y})")   // 输出: (10, 20)

    // 也可以使用 format（原生模块的 import 可以就近写；源码模块的 import 必须在文件顶层）
    import strings
    print(strings.format("坐标: (%d, %d)", p.x, p.y))   // 坐标: (10, 20)
}
```

### self 关键字

方法内可以使用 `self` 显式引用当前实例：

```leno
struct Counter {
    int count = 0
    
    func increment() {
        self.count = self.count + 1    // 使用 self
    }
    
    func get_count():int {
        return self.count
    }
    
    func reset() {
        self.count = 0
    }
}

var c = new Counter()
c.increment()
c.increment()
print(c.get_count())    // 2
```

> **注意**：也可以不写 `self`，直接访问字段：`count = count + 1`
> 使用 `self` 的情况：
>
> - 参数名和字段名冲突时：`func set_x(int x) { self.x = x }`
> - 调用其他方法时：`self.print_coord()`
> - 想要更清晰的代码时

### `extend`：把方法写到别的文件

一个类型的方法多了以后（几千行的 GUI 主类很常见），全挤在 `struct { }` 里就没法维护。
`extend` 让方法可以写在**另一处**，语义与写在 `struct` 内部**完全等价** ——
字段直接可用、不需要 `self.`、`pri` 方法照常互调。

```leno
// lib/player.leno —— 只放字段和少量核心方法
export struct Player {
    int hp = 100
    func base(): int { return hp }
}
```

```leno
// lib/page_download.leno —— 页面相关的方法写在别的文件
import "./player.leno" as pl

extend pl.Player {
    func damage(int n): int {
        hp = hp - n                  // 字段直接改，不用 pl.hp / self.hp
        return hp
    }

    pri func helper(): int { return hp * 2 }   // pri 照常
}
```

调用方（主程序）**两个模块都要 import**：

```leno
import "./lib/player.leno" as pl
import "./lib/page_download.leno" as pdl   // ← 少了这行，p.damage(10) 报"没有方法"

main() {
    var p = new pl.Player()
    p.damage(30)
    print(_str(p.base()))       // 70
}
```

#### 三条规则

| 规则 | 说明 |
|---|---|
| 只能加**方法** | 字段仍必须写回 `struct` 定义里；`extend` 里写字段会报错 |
| 方法名不能重复 | 与 struct 内已有方法、或别的 `extend` 撞名都会报错（两个行号都给出） |
| 顺序无关 | `extend` 写在 `struct` 定义**之前**也可以 |

#### 跨模块的四个要点

1. **调用方要 import 扩展模块**：方法的存在性来自扩展模块的符号表，只 import 定义模块是看不到的。
2. **多个扩展文件要互相 import**：A 文件的方法调 B 文件的方法时（`queue_clear()`），靠互相 import
   让编译器看到彼此的登记。**不 import 就报“未定义函数”。**
3. **被扩展模块的顶层符号要 `export`**，扩展侧按 `pl.名字` 引用：
   ```leno
   // player.leno
   export const int PAD = 18
   export var g_theme = 0
   // page_download.leno
   float w = pl.PAD          // ✓；裸写 PAD 读不到
   ```
4. **`struct` 内部的关联常量在 `extend` 里用不了**：`const int X = 1` 写在 struct 里只有 struct 内部
   的方法能直接用；扩展方法要用，就把它提到模块级并 `export`。
5. **`pri` 方法只在扩展模块内可见**：在扩展模块里写 `pri func helper()`，它自己的其它扩展方法可以调，
   但主程序 `p.helper()` 会报「私有方法」；要对外开放就去掉 `pri`（默认全公有）。

#### 什么时候用它

- 一个类型的代码超过 ~1000 行，想按页面 / 职责分文件
- 想让“类型的定义（字段）”和“行为（方法）”分开演进

> `extend` **不是**继承，不产生子类型、不改内存布局，只是把方法体搬到别处。
> 完整设计与踩坑记录见 `docs/struct_extend_设计草案.md`。

### 结构体数组与类型守卫

struct 实例添加到数组后，保留完整类型信息：

```leno
// 创建 Point 数组
var points = []
points.add(new Point(x = 0, y = 0))
points.add(new Point(x = 3, y = 4))
points.add(new Point(x = 6, y = 8))

// 使用 Array[Point] 类型守卫
func process_points(any points) {
    if points is Array[Point] {
        // 在类型守卫内部，points[0] 被识别为 Point 类型
        var p = points[0]
        int x_val = p.x        // ✅ 直接访问，无需转换
        int y_val = p.y        // ✅ 直接访问，无需转换
        
        // 调用方法
        p.print_coord()
        
        // 遍历
        for points to p, i {
            print("Point " + i + ": (" + p.x + ", " + p.y + ")")
        }
    }
}

process_points(points)
```

**struct 与类型守卫结合使用**：

当使用 `var` 接收 struct 实例时，类型守卫可以收窄类型，安全访问字段：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
struct Student {
    string name = ""
    int age = 0
}

func process(any obj) {
    // ❌ 直接访问会报错：any 无法识别字段
    // print(obj.name)

    // ✅ 使用类型守卫收窄类型
    if obj is Student {
        // 守卫块内 obj 被视为 Student 类型
        print(obj.name)   // 可以访问字段
        print(obj.age)
    }
}

main() {
    var s = new Student()
    s.name = "张三"
    s.age = 18
    process(s)   // 输出: 张三  18
}
```

### 结构体作为类

Leno 的 struct 具备类的所有特性：

```leno
struct LinkedList {
    Node head = null
    int count = 0
    
    // 添加元素到尾部
    func add(int value) {
        var new_node = new Node()
        new_node.value = value
        
        if head == null {
            head = new_node
        } else {
            var current = head
            while current.next != null {
                current = current.next
            }
            current.next = new_node
        }
        count = count + 1
    }
    
    // 打印链表
    func print_list() {
        print("链表 (共 " + count + " 个): ")
        var current = head
        while current != null {
            print(current.value)
            if current.next != null {
                print(" -> ")
            }
            current = current.next
        }
    }
}

struct Node {
    int value
    Node next = null
}

// 使用
var list = new LinkedList()
list.add(10)
list.add(20)
list.add(30)
list.print_list()   // 链表 (共 3 个): 10 -> 20 -> 30
```

### 关联常量（const）

struct 内部可以定义 `const` 关联常量，用于存储与该类型相关的固定值。关联常量**不属于实例**，而是属于类型本身，通过 `StructName.CONST` 访问。

```leno
struct Separator {
    const HORIZONTAL = 0      // 水平方向
    const VERTICAL   = 1      // 垂直方向
    const DEFAULT_THICKNESS = 1

    int _dir = HORIZONTAL              // 字段初始化器可直接用裸名
    int _thickness = DEFAULT_THICKNESS

    func set_horizontal() {
        _dir = HORIZONTAL              // 方法体内可直接用裸名
    }

    func is_horizontal(): bool {
        return _dir == Separator.HORIZONTAL   // 也可用 StructName.CONST
    }
}

// 外部访问：必须用 StructName.CONST
print(Separator.HORIZONTAL)         // 0
print(Separator.VERTICAL)           // 1
print(Separator.DEFAULT_THICKNESS)  // 1
```

**支持的常量类型**：

```leno
struct Config {
    const MAX_SIZE = 1024            // 整数
    const PI = 3.14159               // 浮点数
    const VERSION = "1.0.0"          // 字符串
    const ENABLED = true             // 布尔
    const DEFAULT_TAGS = ["a", "b"]  // 数组
    const SETTINGS = {key: "value"}  // 字典
}
```

**跨模块访问**：

关联常量可以通过模块导入在其他模块中使用：

```leno
// module_a.leno
export struct Color {
    const RED = 0xFF0000
    const GREEN = 0x00FF00
    const BLUE = 0x0000FF
}

// main.leno
import "module_a.leno" as mod; use mod.Color

print(Color.RED)    // 16711680
print(Color.GREEN)  // 65280
```

**为什么使用关联常量？**

- **消除魔术数字**：`Separator.HORIZONTAL` 比 `0` 一目了然
- **集中管理**：修改常量值只需改一处，所有引用自动生效
- **防拼写错误**：写错常量名编译器会报错，而写错数字 `0` 为 `1` 不会
- **IDE 补全**：输入 `Separator.` 即可看到所有可用常量

> **注意**：关联常量在编译期求值，不支持运行时表达式。仅支持字面量（数字、字符串、bool、null）和字面量构成的数组/字典。

### 性能对比：struct 还是字典模拟？

当需要用"一组字段"表示一个实体时，你可以选择定义 `struct`，也可以用字典对象字面量 `{age:.., score:..}` 来模拟。两者功能相似，但**性能差异显著**——在热路径（大量遍历 + 字段访问）下，struct 明显更快。

用 `times.ns()`（纳秒级）对同一份逻辑做基准测试（创建 10000 个实体，并对"求平均值"做 1000 次重复计算）：

| 操作 | 字典模拟 | struct | 倍数 |
|------|----------|--------|------|
| 创建 10000 个 | ~3.7 ms | ~1.9 ms | struct 快约 1.9× |
| 计算平均 ×1000 | ~1353 ms | ~973 ms | struct 快约 1.4× |

**为什么 struct 更快：**

- **struct 字段是编译期固定偏移**：`s.age` 在编译期就确定了字段在对象内存中的偏移，运行时是**直接内存寻址**，O(1) 且无查找开销。
- **字典对象字面量每次访问都是哈希查找**：`s.age` 需要先对键 `"age"` 做哈希、再与桶中 key 比对才能取到值。在 `1000 次 × 10000 元素` 的遍历里，这个开销被放大了约 1.4 倍。

> **建议**：性能敏感或数据量大的场景（集合元素多、循环频繁访问字段），优先使用 `struct`；字典更适合 key 动态、结构不固定的场景（如配置、JSON 风格数据）。

可运行的对比示例见 `examples/验证/04_学生管理系统_benchmark_dict.leno` 与 `examples/验证/04_学生管理系统_benchmark_struct.leno`。

### 嵌套结构体

struct 字段可以是另一个 struct 类型：

```leno
struct Point {
    int x = 0
    int y = 0
}

struct Size {
    int width = 100
    int height = 100
}

struct Rect {
    Point position      // 嵌套 Point
    Size size           // 嵌套 Size
}

main() {
    var r = new Rect()
    // 嵌套对象自动初始化
    print(r)  // Rect{position=Point{x=0, y=0}, size=Size{width=100, height=100}}

    // 访问嵌套字段
    r.position.x = 10
    r.position.y = 20
    r.size.width = 200
    r.size.height = 150

    print(r.position.x)  // 10
    print(r.size.width)  // 200
}
```

**自引用 struct 使用可空类型 `Type?`**：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// ❌ 错误：会导致栈溢出（无限递归）
struct Node {
    int value
    Node next    // 没有默认值，会无限创建 Node
}

// ✅ 正确：使用可空类型
struct Node {
    int value
    Node? next        // 可空类型，默认为 null，避免递归
}

// ✅ 也可以用 = null（效果相同，但 Type? 更规范）
struct Node {
    int value
    Node next = null  // 默认为 null，避免递归
}
```

**自递归 struct（含 `Array[Self]` 字段）**：

Leno 支持在 struct 中用 `Array[Self]` 定义树形结构：

```leno
struct TreeNode {
    int id
    string name = ""
    Array[TreeNode] children = []    // 自递归数组字段
}

func findNode(TreeNode n, int id): TreeNode {
    if n.id == id { return n }
    for n.children.len() to i {
        TreeNode found = findNode(n.children[i], id)
        if found.id != null { return found }   // ⚠️ 用 != null 判断，不要用 >= 0
    }
    TreeNode e = new TreeNode(); return e       // 未找到返回空节点
}
```

> **⚠️ 重要陷阱**：未赋值的 `int` 字段默认为 `null`，不是 `0`。判断"是否找到"时：
> - ✅ `found.id != null` — 正确，null 不等于任何值
> - ❌ `found.id >= 0` — **错误**！修复前的编译器中 `null >= 0` 会返回 `true`（2026-07-12 已修复），但最好用 `!= null` 语义更清晰

也可以用 **face 类型** 实现更灵活的树结构：

```leno
face INode {
    func get_id(): int
}

struct FileNode impl INode {
    int _id
    func get_id(): int { return _id }
}

struct DirNode impl INode {
    int _id
    Array[INode] _items = []     // face 类型数组，可混合 FileNode 和 DirNode
    func get_id(): int { return _id }
}
```

也可以用另一种嵌套方式：

```leno
struct Address {
    string city
    string street
}

struct Person {
    string name
    int age
    Address addr    // 嵌套结构体
}

var p = new Person(
    name = "张三",
    age = 25,
    addr = new Address(city = "北京", street = "朝阳路")
)

print(p.name)           // 张三
print(p.addr.city)      // 北京
print(p.addr.street)    // 朝阳路
```

### struct vs 字典

虽然 struct 和字典都能表达结构化数据，但 struct 性能远超字典：

| 版本 | 创建时间 | 计算时间 |
|------|----------|----------|
| struct | 16 ms | **2390 ms** |
| 字典 | 15 ms | 6031 ms |

**struct 快 2.5 倍**，因为直接字段访问（编译期偏移量）无需运行时查找。

### struct 字段使用空数组/字典默认值

struct 字段可以使用 `[]` 和 `{}` 作为默认值，避免 null 检查：

```leno
struct Student {
    string name = ""
    int age = 0
    Array[int] scores = []    // ✅ 空数组作为默认值
}

struct Class {
    string name = ""
    Array[Student] students = []    // ✅ 空数组作为默认值
    Dict[string, string] metadata = {}   // ✅ 空字典作为默认值

    func addStudent(Student s) {
        students.add(s)     // ✅ 可以直接使用，不需要检查 null
    }

    func getAverageAge():float {
        if (students.len() == 0) { return 0.0 }
        int total = 0
        for students to s { total = total + s.age }
        float result = total
        return result / students.len()
    }
}
```

**重要区别：**

| 写法 | 结果 | 说明 |
|------|------|------|
| `Array[int] arr = []` | ✅ 空数组 | 可直接使用 `add()` 等方法 |
| `Array[int] arr = null` | ⚠️ null | 使用前必须检查 `is null` |
| `Dict[string, int] d = {}` | ✅ 空字典 | 可直接使用 `set()` 等方法 |
| `Dict[string, int] d = null` | ⚠️ null | 使用前必须检查 `is null` |

> **建议**：如果字段是需要经常操作的集合类型，使用 `[]` 或 `{}` 作为默认值，避免 null 检查。

### 为什么 struct 参数不能用 any？

`any` 参数没有 struct 定义信息，无法访问字段：

| 参数类型 | 能否访问字段 | 说明 |
|---------|:---:|------|
| `LinkedList list` | ✅ | 编译器知道结构，生成字段访问指令 |
| `any list` | ❌ | `any` 类型，没有 struct 定义，无法识别 `.head` |

需要访问 struct 字段 → 用**具体类型**参数。只需要打印、比较、索引 → 可以用 `any`。

#### 链表示例

利用 struct 自引用实现完整数据结构：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
struct Node {
    int value
    Node next = null       // 必须 null，否则无限递归
}

struct LinkedList {
    Node head = null
    int count = 0
}

func list_add(LinkedList list, int value) {
    var new_node = new Node()
    new_node.value = value
    if list.head == null {
        list.head = new_node
    } else {
        var current = list.head
        while current.next != null { current = current.next }
        current.next = new_node
    }
    list.count = list.count + 1
}

// ❌ func list_add(any list, int value) — 不行！list.head 无法识别
```

### 泛型结构体

Leno 支持泛型 struct，可以用类型参数定义通用的数据结构：

#### 定义泛型 struct

在 struct 名称后用 `[T]` 声明类型参数，可以用 `= 类型` 为类型参数设置默认值：

```leno
// 单个类型参数
struct Box[T] {
    T value
}

// 多个类型参数
struct Pair[K, V] {
    K key
    V val
}

// 带默认值的类型参数
struct Box[T = int] {
    T value
}

struct DictWrapper[K = string, V = int] {
    K key
    V val
}
```

> **💡 默认类型参数**
>
> 当**所有类型参数都有默认值**时，实例化可以省略类型参数：
>
```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
var b1 = new Box[int](value=42)   // 显式指定
var b2 = new Box(value=100)       // 省略，T 默认 int
```

如果**部分参数无默认值**，仍然必须显式指定：

```leno
struct Cache[K, V = int] { K key; V val }
new Cache[string](key="name", val=1)   // K 必须指定
```

#### 实例化泛型 struct

使用 `new StructName[具体类型](...)` 创建实例，**除非所有类型参数都有默认值，否则不可省略**：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// 用 int 实例化
var intBox = new Box[int](value = 42)
print(intBox.value)     // 42

// 用 string 实例化
var strBox = new Box[string](value = "hello")
print(strBox.value)     // hello

// 多个类型参数
var p = new Pair[string, int](key = "age", val = 25)
print(p.key)            // age
print(p.val)            // 25

// ❌ 省略类型参数会报错
// var bad = new Box(value = 42)    // 编译错误：泛型 struct 'Box' 需要类型参数（如 Box[类型]）
```

> **⚠️ 注意：泛型 struct 必须指定类型参数**
>
> 泛型 struct 实例化时必须提供所有类型参数，编译器不会自动推断。这是因为不同类型参数产生不同的类型，省略会导致歧义。

#### 泛型 struct 带默认值和方法

```leno
struct Container[T] {
    T item = null
    string name = ""
}

var c = new Container[int](item = 100, name = "numbers")
print(c.item)           // 100
print(c.name)           // numbers

// 泛型 struct 带方法
struct Counter[T] {
    T start
    int count = 0

    func increment():int {
        self.count = self.count + 1
        return self.count
    }

    func reset() {
        self.count = 0
    }
}

var counter = new Counter[int](start = 0)
counter.increment()
counter.increment()
print(counter.count)    // 2
counter.reset()
print(counter.count)    // 0
```

#### 泛型 struct 方法的类型推断

泛型 struct 的方法会自动从 `self` 的类型参数推断字段类型，无需额外声明：

```leno
struct Box[T] {
    T value

    // 方法内可以直接使用 self.value，类型自动推断为 T 的具体类型
    func get(): T {
        return self.value
    }

    func set(T v) {
        self.value = v
    }

    // 方法间调用也能正确推断类型
    func unwrapOrDefault(T defaultVal): T {
        if self.value != null {
            return self.value
        }
        return defaultVal
    }

    // 方法互相调用：self.add() 的返回类型也会正确推断
    func add(T v): T {
        return self.value + v
    }

    func double(): T {
        return self.add(self.value)   // ✅ self.add 返回 T，正确推断
    }
}

var intBox = new Box[int](value=42)
intBox.set(100)                         // ✅ 参数类型推断为 int
assert_eq(intBox.get(), 100)
assert_eq(intBox.add(8), 108)           // ✅ 方法调用
assert_eq(intBox.double(), 200)         // ✅ 方法互相调用
assert_eq(intBox.unwrapOrDefault(0), 100)

var strBox = new Box[string](value="hi")
strBox.set("world")                     // ✅ 参数类型推断为 string
assert_eq(strBox.get(), "world")
assert_eq(strBox.unwrapOrDefault("empty"), "world")
```

> **💡 方法类型推断规则**
>
> - `self` 的类型自动携带泛型参数（如 `Box[int]` 的 `self.value` 类型为 `int`）
> - 方法参数中引用泛型参数 `T` 会自动替换为实例化时的具体类型
> - 方法返回类型中的 `T` 也会正确替换
> - 方法间互相调用（如 `self.method()`）也能正确传播类型
> - 链式方法调用（如 `outer.get().get()`）也能正确推断每一步的返回类型

#### 泛型 struct 的泛型方法

泛型 struct 的方法也可以有自己的泛型参数，与 struct 级别的泛型参数独立：

```leno
struct Box[T] {
    T value

    // U 是方法级别的泛型参数，与 struct 的 T 独立
    func map[U](func(T):U fn): Box[U] {
        return new Box[U](value=fn(self.value))
    }

    func set(T v) {
        self.value = v
    }
}

func doubleInt(int n): int { return n * 2 }
func intToStr(int n): string { return n == 0 ? "zero" : "nonzero" }

var intBox = new Box[int](value=42)

// int -> int 映射
var doubled = intBox.map[int](doubleInt)
print(doubled.value)    // 84

// int -> string 映射
var strBox = intBox.map[string](intToStr)
print(strBox.value)     // "nonzero"

// 链式调用
var chained = intBox.map[int](doubleInt).map[int](doubleInt)
print(chained.value)    // 168
```

> **💡 泛型方法的类型参数规则**
>
> - struct 级泛型参数（`T`）由实例化类型决定（如 `Box[int]` 的 `T = int`）
> - 方法级泛型参数（`U`）由调用时的显式指定或推断决定（如 `.map[string](...)` 的 `U = string`）
> - 方法内可以同时使用 `T` 和 `U`，编译器会正确替换两者
> - 链式泛型方法调用也支持：`obj.map[A](f1).map[B](f2)`

#### 泛型注意事项

> **⚠️ 注意 1：方法参数类型不匹配会被编译器报错**
>
> 泛型 struct 的方法参数类型会根据实例化类型进行检查。如果传入类型不匹配，编译器会报错：
>
```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
struct Box[T] {
T value
func set(T v) { self.value = v }
}

var intBox = new Box[int](value=42)
intBox.set("wrong")    // ❌ 编译错误：set 第 1 个参数类型不匹配: 期望 int, 实际 string

var strBox = new Box[string](value="hi")
strBox.set(123)        // ❌ 编译错误：set 第 1 个参数类型不匹配: 期望 string, 实际 int
```

多泛型参数时，每个参数都会独立检查：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
struct Pair[K, V] {
K key
V val
func setBoth(K k, V v) { self.key = k; self.val = v }
}

var p = new Pair[string, int](key="x", val=1)
p.setBoth(1, "x")      // ❌ 两个参数都报错：第1个期望 string 实际 int，第2个期望 int 实际 string
```

**⚠️ 注意 2：Array/Dict 默认值已深拷贝（已修复）**

~~泛型参数在编译期检查后会被擦除，`Box[int]` 和 `Box[string]` 运行时共享同一个 struct 定义。如果 struct 内部使用了可变的引用类型字段（如数组），不同实例化类型之间可能意外共享数据。~~

**已修复**：`struct_instance_new` 在初始化时对 Array/Dict/Struct 类型的默认值自动深拷贝，每个实例拥有独立副本。

```leno
struct Container[T] {
Array? items = []     // ✅ 每个实例独立的 []
}
var c1 = new Container[int]()
var c2 = new Container[string]()
c1.items.add(42)
print(c2.items.len())   // 0（不再共享）
```

**⚠️ 注意 3：泛型函数调用时 `[` 可能被误解析为数组索引**

当函数名同时也是变量名时，`funcName[Type](args)` 可能被解析为数组索引。Leno 编译器会自动区分这两种情况，但在复杂表达式中可能出现歧义。建议：

- 优先使用类型推断，省略显式类型参数：`identity(42)` 而非 `identity[int](42)`
- 只在推断失败时才显式指定：`empty[int]()`

**⚠️ 注意 4：泛型函数参数类型不一致时不会自动转换**

显式指定类型参数后，编译器会严格检查参数类型，不会做隐式转换：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
func strict[T](T a, T b): T { return a }

strict[int](1, 2)          // ✅ OK
strict[int](1, "x")        // ❌ 编译错误：第 2 个参数类型不匹配
strict[string]("a", "b")   // ✅ OK
```

如果需要灵活类型，使用 `any` 参数（但建议加类型守卫）：
```leno
func flexible(any a, any b) {
if a is int and b is int { return a + b }
return 0
}
```

**⚠️ 注意 5：方法参数数量不匹配也会报错**

非 泛型 struct 的方法同样会检查参数数量和类型：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
struct Point {
int x
int y
func setXY(int a, int b) { self.x = a; self.y = b }
}

var pt = new Point(x=1, y=2)
pt.setXY(1)              // ❌ 方法 'setXY' 参数数量不匹配: 期望 2, 实际 1
pt.setXY(1, 2, 3)        // ❌ 方法 'setXY' 参数数量不匹配: 期望 2, 实际 3
pt.setXY("x", 10)        // ❌ setXY 第 1 个参数类型不匹配: 期望 int, 实际 string
```

**⚠️ 注意 6：泛型函数中 `func(T):void` 返回类型的匹配**

当泛型函数的参数类型是函数类型且返回 `void` 时，传入的具体函数也必须返回 `void`（或不声明返回类型）：

```leno
func make_printer[T](T prefix): func(T):void {
func inner(T val):void {    // ✅ 正确：显式声明 :void
print(prefix)
print(val)
}
return inner
}
```

注意：`func(T):void` 中的 `void` 是特殊关键字，表示无返回值。不要写成 `func(T):null` 或省略。

**⚠️ 注意 7：泛型参数参与算术运算时保持泛型类型**

泛型参数参与算术运算（如 `n - 1`、`n * 2`）时，结果类型仍保持泛型参数类型，不会退化为 `float`：

```leno
func factorial[T](T n): T {
if n <= 1 { return 1 }
return n * factorial(n - 1)   // n-1 的类型仍为 T，不会变成 float
}

print(factorial[int](5))   // 120
```

**⚠️ 注意 8：泛型 struct 省略类型参数会报错**

泛型 struct 实例化时必须提供类型参数，省略会导致编译错误：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
struct Box[T] {
T value
}

var b = new Box(value=42)       // ❌ 编译错误：泛型 struct 'Box' 需要类型参数（如 Box[类型]）
var b = new Box[int](value=42)  // ✅ 正确
```

这与内置泛型类型（`Array`、`Dict`）不同——内置类型可以省略类型参数，编译器会从初始值推断。但自定义泛型 struct 必须显式指定。

**⚠️ 注意 9：泛型函数体内创建泛型 struct — 类型参数如何传递**

在泛型函数（如 `func Ok[T](T val)`）内部创建泛型 struct（如 `new Result[T]()`）时，类型参数 `T` 会通过调用链自动传递：

```leno
func Ok[T](T val): Result[T] {
return new Result[T](data=val, ok=true)    // ✅ T 由调用方 Ok[float] 传入，closure 携带
}

func Err[T](string msg): Result[T] {
return new Result[T](ok=false, error=msg)  // ✅ T 同样通过调用链传递，无需 dummy 参数
}

func reverse[T](Array[T] arr): Array[T] {
var s = new Stack[T]()                       // ✅ T 由调用方 reverse[int] 传入
...
}
```

**原理**：调用泛型函数时（如 `Ok[float](...)`），编译器生成 `OP_PUSH_TYPE_ARGS` 指令将类型参数编码为常量。`OP_CALL` 创建 closure 时将这些类型参数存入 `closure.type_param_args`。函数体内创建泛型 struct 时，`OP_STRUCT_INIT` 直接从 closure 读取解析，**不再依赖运行时值推断**。

这个机制保证了无论函数参数是否携带泛型类型（如 `Err[T](string msg)` 只有 string 参数），都能正确获取 T 的具体类型。

**⚠️ 注意 10：`int / int = int` 整数除法在泛型上下文中的陷阱**

Leno 中 `int / int` 执行整数除法（向零取整），结果也是 `int`：

```leno
var a = 10 / 3      // a = 3（int），而不是 3.333
var b = 10.0 / 3    // b = 3.333...（float）
```

这在与泛型组合时尤为危险。例如 `Result[float]` 的构造：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
func safeDivide(int a, int b): Result[float] {
return Ok[float](a / b)     // ❌ a/b = 3（int），泛型推断为 int，与 float 不匹配
}
```

**正确做法**：
```leno
func safeDivide(int a, int b): Result[float] {
return Ok[float]((a as float) / (b as float))  // ✅ 显式转为浮点除法
}
```

**⚠️ 注意 11：face 变量不能直接访问底层 struct 的字段和非 face 方法**

face 类型的变量**只能调用 face 中声明的方法**，不能访问底层 struct 的字段或未声明的方法：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
face Sortable {
func sortKey(): float
}

struct Student impl Sortable {
string name
float score
func sortKey(): float { return self.score }
}

var s = new Student(name="Alice", score=85.0)
Sortable face_s = s

face_s.sortKey()       // ✅ face 声明的方法
face_s.name            // ❌ 语义错误：face 'Sortable' 没有字段 'name'
```

**解决办法**：使用 `as` 转型访问底层 struct：
```leno
var student = face_s as Student
print(student.name)    // ✅
```

这是 Leno 的类型安全设计——保证通过 face 变量只能看到接口约定的行为，而非具体实现的内部细节。

**⚠️ 注意 12：泛型约束语法 `[T: FaceName]`**

可以用 `: FaceName` 为泛型类型参数添加约束，限制 T 必须实现了某个 face：

```leno
face Comparable {
func compare(Comparable other): int
}

// T: Comparable — T 必须实现了 Comparable
func maxBy[T: Comparable](T a, T b): T {
if a.compare(b) >= 0 { return a }
return b
}

struct OrdInt impl Comparable {
int value
func compare(Comparable other): int {
var o = other as OrdInt
if self.value < o.value { return -1 }
if self.value > o.value { return 1 }
return 0
}
}
```

约束也支持跨模块使用：

```text
// 【签名示意】`{ ... }` 表示"实现略"，整块不能直接跑；
// 这一节要看的是 @optkeys 对**字典键**的校验。
// constraint_module.leno
export face Comparable { ... }
export func maxBy[T: Comparable](T a, T b): T { ... }

// main.leno
import "constraint_module.leno" as cm
use cm.Comparable

struct OrdInt impl Comparable { ... }
var r = cm.maxBy(a, b)  // ✅ 跨模块约束泛型调用
```

**完整可运行示例**：

```leno
face Comparable {
func compare(Comparable other): int
}
struct OrdInt impl Comparable {
int value
func compare(Comparable other): int {
var o = other as OrdInt
if self.value < o.value { return -1 }
if self.value > o.value { return 1 }
return 0
}
}
func id[T: Comparable](T a): T { return a }

main() {
var o1 = new OrdInt(value=10)
var r1 = id(o1)
print(r1.value)     // 10
}
```

**⚠️ 注意 13：泛型 struct 的方法调用 —— `c.set(99)` 直接生效**

泛型 struct 的方法参数中 `T` 在编译期被解析为 struct 类型（`TYPE_STRUCT "T"`），但语义检查器会识别出它是 struct 的泛型参数名，跳过编译期类型比对，交给运行时处理：

```leno
struct Cell[T] {
T value
func set(T v) { self.value = v }
}

var c1 = new Cell[int](value=42)
c1.set(99)              // ✅ runtime: T=int, 99 是 int，正确
print(c1.value)          // 99
```

这种设计使得泛型方法在保持编译期解析简单的前提下，在运行时获得正确的类型检查，兼顾了性能和灵活性。

#### 嵌套泛型类型

泛型参数可以是复合类型，如 `Array[int]`、`Dict[string, int]` 等：

```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
// Box 中存放数组
var arrBox = new Box[Array[int]](value = [1, 2, 3])
print(arrBox.value[0])  // 1

// Pair 中存放字典
var dictPair = new Pair[string, Dict[string, int]](key = "scores", val = {"math": 90})
print(dictPair.val["math"])  // 90
```

#### 泛型 struct 完整示例：Range

```leno
struct Range[T] {
    T lo
    T hi

    func contains(T val): bool {
        return val >= self.lo and val <= self.hi
    }

    func clamp(T val): T {
        if val < self.lo { return self.lo }
        if val > self.hi { return self.hi }
        return val
    }
}

var intRange = new Range[int](lo=1, hi=10)
assert_eq(intRange.contains(5), true)
assert_eq(intRange.contains(0), false)
assert_eq(intRange.clamp(15), 10)
assert_eq(intRange.clamp(-5), 1)
```

> **⚠️ 注意：泛型参数与 type()**
>
> 泛型参数在编译期完成类型检查，运行时 `type()` 会返回带类型参数的名称：
>
> - `type(intBox)` 返回 `"Box[int]"`，包含类型参数信息
> - `type(strBox)` 返回 `"Box[string]"`
> - 嵌套泛型也正确显示：`type(outer)` 返回 `"Box[Box[int]]"`
> - 泛型不会产生代码膨胀（无需为每种实例化生成独立代码）

> **⚠️ 注意：泛型 struct 与普通 struct 的区别**
>
> | 特性 | 普通 struct | 泛型 struct |
> |------|-----------|------------|
> | 定义 | `struct Point { ... }` | `struct Box[T] { ... }` |
> | 实例化 | `new Point(...)` | `new Box[int](...)`（类型参数不可省略） |
> | 类型注解 | `Point p` | `Box[int] p` |
> | 方法类型 | 固定 | 随类型参数变化 |
> | 字段类型 | 固定 | 由类型参数决定 |
> | `type()` 返回 | `"Point"` | `"Box[int]"`（含类型参数） |

### struct 完整示例

#### 学生管理系统

```leno
struct Student {
    string name = ""
    int age = 0
    Array[int] scores = []

    func averageScore():float {
        if (scores.len() == 0) {
            return 0.0
        }
        int total = 0
        for scores to score {
            total = total + score
        }
        return total / scores.len()
    }
}

struct Class {
    string name = ""
    Array[Student] students = []

    func addStudent(Student s) {
        students.add(s)
    }

    func getAverageAge():float {
        if (students.len() == 0) {
            return 0.0
        }
        int total = 0
        for students to s {
            total = total + s.age
        }
        return total / students.len()
    }
}

main() {
    var mathClass = new Class()
    mathClass.name = "数学一班"

    var s1 = new Student()
    s1.name = "张三"
    s1.age = 18
    s1.scores = [85, 90, 78]

    var s2 = new Student()
    s2.name = "李四"
    s2.age = 19
    s2.scores = [92, 88, 95]

    mathClass.addStudent(s1)
    mathClass.addStudent(s2)

    print("班级: " + mathClass.name)
    print("平均年龄: " + mathClass.getAverageAge())
    print("张三平均分: " + s1.averageScore())
}
```

#### 二叉搜索树

```leno
struct TreeNode {
    int value
    TreeNode? left = null
    TreeNode? right = null
}

struct BST {
    TreeNode? root = null

    func insert(int val) {
        root = insertNode(root, val)
    }

    func insertNode(TreeNode node, int val):TreeNode {
        if (node == null) {
            var newNode = new TreeNode()
            newNode.value = val
            return newNode
        }
        if (val < node.value) {
            node.left = insertNode(node.left, val)
        } else if (val > node.value) {
            node.right = insertNode(node.right, val)
        }
        return node
    }

    func inorder() {
        inorderTraversal(root)
    }

    func inorderTraversal(TreeNode node) {
        if (node == null) {
            return
        }
        inorderTraversal(node.left)
        print(node.value)
        print(" ")
        inorderTraversal(node.right)
    }
}

main() {
    var tree = new BST()
    tree.insert(50)
    tree.insert(30)
    tree.insert(70)
    tree.insert(20)
    tree.insert(40)

    print("中序遍历: ")
    tree.inorder()    // 输出: 20 30 40 50 70
}
```

### struct 性能优化

Leno 对 struct 字段访问进行了优化，编译期确定字段索引，运行时直接访问，避免线性搜索。

**性能数据（100万次访问）**：

| 访问方式 | 耗时 | 说明 |
|---------|------|------|
| `p.y` | ~47ms | O(1) 直接索引访问 |
| `p["y"]` | ~62ms | O(n) 字符串查找 |

**优化建议**：

1. **优先使用字段访问** `obj.field` 而不是 `obj["field"]`
2. **在方法内直接访问字段**，编译器会自动优化为直接索引
3. **字段数量无性能担忧**，即使 struct 有几十个字段，访问速度仍然是 O(1)

**字段较多时的性能对比**：

```leno
struct BigStruct {
    int field0
    int field1
    // ... 更多字段
    int field19
}

main() {
    var obj = new BigStruct(field19 = 100)

    // 访问第 20 个字段：
    // - 字段访问：O(1)，直接定位
    // - 索引访问：O(n)，需要遍历比较字段名
    var val = obj.field19
}
```

### 构造函数与析构函数

Leno 支持 struct 的构造函数和析构函数，用于在创建实例时自动初始化、离开作用域时自动清理资源。

#### 构造函数

`func StructName()` — 与 struct 同名的方法即为构造函数，在 `new` 创建实例并完成字段赋值后自动调用，**不能有参数**。

```leno
struct Counter {
    int count = 0

    func Counter() {
        count = 10   // 构造时将 count 初始化为 10
    }
}

main() {
    var c = new Counter()
    print(c.count)   // 10
}
```

构造函数的典型用途：初始化计算字段、分配资源、设置默认状态。

#### 析构函数

`func ~StructName()` — 以 `~` 开头且与 struct 同名的方法即为析构函数，在变量离开作用域时自动调用，**不能有参数和返回值**。

```leno
import ffi

int alive = 0

struct Resource {
    Ptr handle = null

    func Resource() {
        handle = ffi.malloc(1024)
        alive = alive + 1
    }

    func ~Resource() {
        if handle != null {
            ffi.free(handle)
            handle = null
        }
        alive = alive - 1
    }
}

main() {
    print(alive)    // 0
    func test() {
        var r = new Resource()
        print(alive)    // 1（构造函数已调用）
    }
    test()
    print(alive)    // 0（析构函数已调用，资源已释放）
}
```

#### `pri` 字段怎么填：工厂**不必**写一套 setter

`pri` 是**字段级**私有 —— **只有该 struct 自己的方法**能读写它（跨模块会拦 ✓，**同一模块**里的普通函数、
**兄弟 struct 的方法**也一律拦 ✓）。所以"工厂拿不到私有字段"是**有意**的边界，不是缺陷：要填初值就用
**本 struct 自己的方法**（构造函数 / 自己的方法 / 析构函数都在这个允许范围内 ✓）。

| 场景 | 写法 | 说明 |
|---|---|---|
| 固定初值 | `func T() { x = 7 }` | 构造函数：`new T()` 并完成字段赋值后自动跑；**不能有参数** ✓ |
| 参数化初值 | 加一个自己的方法，如 `func init(Dict o) { … }` | 一次填完**所有** `pri` 字段 ⇒ 工厂只剩两行 ✓ |
| 释放资源 | `func ~T() { … }` | 析构函数：与上两者成对，全部留在类型自己的代码里 ✓ |

```leno
int alive = 0

struct T {
    pri int x = 0
    pri string name = ""

    func T() {               // 固定初值（构造函数不能有参数 ✓）
        x = 1
        alive = alive + 1
    }
    func init(Dict o) {      // 参数化初值：一次填完所有 pri 字段 ✓
        x = o.get("x", x)
        name = o.get("name", "")
    }
    func ~T() {              // 析构（不能有参数/返回值 ✓）
        alive = alive - 1
    }
    func show(): string { return _str(x) + "/" + name }
}

func make(Dict o): T {       // 工厂只要两行，不再"每个字段一个 setter" ✓
    var t = new T()
    t.init(o)
    return t
}

main() {
    print(alive)             // 0
    func scope() {
        var t = make({x: 7, name: "abc"})
        print(t.show())      // 7/abc
        print(alive)         // 1（构造函数已跑）
    }
    scope()
    print(alive)             // 0（离开作用域析构已跑）
}
```

> ⚠ 两条**不存在**的写法（别去找）：① `new T() { field: v, … }` 这种**字面初始化** —— Leno 不做这条
> 语法（它会绕过字段校验/不变量，例如给 `value` 塞越界值 ✗）；② 把 `pri` 放宽成"同模块可见" ——
> 那条边界正是"字段只能被本 struct 的代码改"，是**有意**的。完整理由（含实测与替代方案评估）见
> `语言摩擦与隐式契约清单.md` 的 **M5c** ✓

#### 引用语义：只有 new 变量负责析构

Leno 的 struct 赋值是**引用**（不是拷贝），因此只有 `var x = new Struct()` 的变量承担析构义务，赋值产生的引用不会重复析构：

```leno
int destroyed = 0

struct S {
    func S() {}
    func ~S() { destroyed = destroyed + 1 }
}

main() {
    var d = new S()
    var d2 = d       // d2 是引用，不触发析构
    print(destroyed) // 0
}                    // 只有 d 触发析构 → destroyed = 1
```

#### 析构触发时机

析构函数在以下情况自动调用：

| 场景 | 说明 |
|------|------|
| 作用域结束 | 块 `{}` 结束时，逆序析构块内变量 |
| return 语句 | 函数 return 时，先析构局部变量再返回值 |
| 多个对象 | 后构造的先析构（C++ 风格逆序） |

```leno
string order = ""

struct S {
    string name = ""
    func S() {}
    func ~S() { order = order + name }
}

func test() {
    var a = new S(name="A")
    var b = new S(name="B")
    var c = new S(name="C")
    // 逆序析构：C → B → A
}

main() {
    test()
    print(order)    // "CBA"
}
```

#### 内部块作用域的析构

```leno
string order = ""

struct S {
    string name = ""
    func S() {}
    func ~S() { order = order + name }
}

func test() {
    var a = new S(name="A")
    if true {
        var b = new S(name="B")
        if true {
            var c = new S(name="C")
        }   // C 析构 → order = "C"
    }       // B 析构 → order = "CB"
}           // A 析构 → order = "CBA"
```

#### 注意事项

1. **不能显式调用**构造函数和析构函数——它们由编译器自动插入调用
2. **每个 struct 最多一个**构造函数和一个析构函数
3. **构造函数返回 self**——即使写了 `return expr`，实际返回的仍是实例本身
4. **悬空引用风险**——如果将 new 创建的变量赋给外层变量，内层析构后外层引用将失效：

```leno
Dialog g   // 外层变量

func foo() {
    Dialog d = new Dialog(style={})
    g = d         // g 是引用，无析构义务
}                  // d 析构 → 窗口销毁，但 g 还指向它

g.run(...)        // ⚠️ 悬空引用，会崩溃！
```

> **最佳实践**：析构函数管理资源的 struct 尽量作为局部变量使用，不要将引用存到更外层的作用域。

#### return 返回值优化（NRVO）

当你**直接返回**一个局部 struct 变量时（如 `return r`），Leno 会自动执行**返回值优化**，跳过该变量的析构函数。因为值的所有权已经转移给调用者，局部变量不应在 return 时被销毁。

```leno
int alive = 0

struct Box {
    int value = 0

    func Box() {
        alive = alive + 1
    }

    func ~Box() {
        alive = alive - 1
    }
}

// 直接返回局部变量 —— 触发 NRVO，return 时跳过析构
func makeBox(int v): Box {
    var b = new Box(value=v)
    return b          // NRVO：b 的析构在 return 时不触发
}

main() {
    assert_eq(alive, 0)

    var box = makeBox(42)
    assert_eq(alive, 1, "makeBox 中 new Box() 调用构造，return 时析构被跳过")

    // box 出作用域时才触发析构
    print(alive)      // 0
}
```

**NRVO 触发条件**：

- `return <局部变量>` —— 变量名直接作为 return 表达式
- `return <表达式>` —— 如 `return new Box()`，不会触发 NRVO，因为是临时对象
- `return a, b` —— 多返回值中每个返回的局部变量都会独立判断

**注意事项**：

> **⚠️ NRVO 只跳过 return 时的析构，作用域结束时仍要析构**
>
> NRVO 跳过的是 **return 语句处的析构**，不是 **作用域结束处的析构**。
>
```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
func makeBox(int v): Box {
var b = new Box(value=v)
return b          // NRVO 跳过
}
// 调用者得到 box 后，box 出作用域时析构
```

只有在直接返回局部变量时编译器才会应用 NRVO。如果返回的是表达式或临时值，不会触发：

```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
func makeBoxExpr(int v): Box {
return new Box(value=v)   // 不会触发 NRVO，临时对象在 return 时析构
}

main() {
var box = makeBoxExpr(42)
// makeBoxExpr 中 new Box() 没有局部变量承载，返回时无析构可跳过
// 析构在 box 出作用域时触发
}
```

### struct 常见问题

**Q: 为什么自引用 struct 必须设 null 默认值？**

A: 否则会无限递归创建实例，导致栈溢出：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// ❌ 错误
struct Node {
    Node next    // 创建 Node 时要创建 next，创建 next 时要创建 next.next...
}

// ✅ 正确
struct Node {
    Node next = null    // 默认为 null，停止递归
}
```

**Q: 为什么 any 参数不能访问 struct 字段？**

A: `any` 参数类型为 `any`，编译器不知道具体类型，无法生成字段访问指令：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
func test(any list) {
    list.head = null    // ❌ 编译器不知道 list 是什么类型
}

// 应该使用具体类型
func test(LinkedList list) {
    list.head = null    // ✅ 编译器知道是 LinkedList
}
```

**Q: 为什么 `any` 类型不能调用方法？**

A: `any` 类型在编译期没有类型信息，编译器无法验证方法是否存在、参数是否匹配。旧版会全局搜
索同名方法碰运气，导致不确定性行为。新版强制要求显式收窄：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
func test(any obj) {
    obj.add(1)          // ❌ 编译错误：不能在 any 上调用方法

    // 修复1：is 类型收窄
    if obj is Array[int] {
        obj.add(1)      // ✅ 守卫内 obj 是 Array[int]
    }

    // 修复2：参数显式声明类型
}
func test(Array[int] obj) {
    obj.add(1)          // ✅
}
```

**Q: 如何检查 null 字段？**

A: 使用 `!= null` 或 `== null` 检查：

```leno
struct Container {
    Dict? data = null
}

func safeAccess(Container c) {
    if (c.data != null) {
        // 安全访问
        var v = c.data["key"]
    }
}
```

**Q: 未定义的 struct 类型会报什么错？**

A: 编译器会提示未定义的 struct 类型名：

```leno
UndefinedType x    // [未定义变量] 未定义的 struct 类型: UndefinedType
```

**Q: 类型名拼写错误会怎样？**

A: 编译器会提示未定义的 struct 类型：

```leno
dic13412t a    // [未定义变量] 未定义的 struct 类型: dic13412t
arry b         // [未定义变量] 未定义的 struct 类型: arry

// ✅ 正确的类型名
Dict d
Array arr
```

**struct 特性总结：**

| 特性 | 说明 |
|------|------|
| 定义 | `struct 名称 { 类型 字段 = 默认值 }` |
| 创建 | `var obj = new StructName()` |
| 访问 | `obj.field`（推荐）或 `obj["field"]` |
| 方法 | 在 struct 内定义，直接访问字段 |
| 构造函数 | `func StructName()` 无参，new 后自动调用 |
| 析构函数 | `func ~StructName()` 无参无返回值，离开作用域自动调用 |
| 引用语义 | 赋值是引用，只有 new 变量负责析构 |
| 嵌套 | 支持，自引用必须设 null 默认值 |
| null 检查 | 编译时警告访问可能为 null 的字段 |
| face | `face 名称 { func 签名 }` 定义接口 |
| impl | `struct 名称 impl Face1, Face2` 显式声明（必须，名义类型） |
| impl 检查 | 编译期检查方法缺失、返回类型、参数数量 |
| 多态 | face 参数/变量只接受显式 impl 的 struct |
| 类型守卫 | `if obj is FaceName` 运行时检查是否 impl 了 face |
| 安全转型 | `var c = obj as StructName` 匹配返回原值，不匹配返回 null |
| 数组推断 | 不同 struct 有公共 face 时推断为 Array[FaceName] |
| 跨模块 face | import 模块中的 face 可用于 impl、参数、变量 |
| 性能 | 字段索引编译期确定，O(1) 访问 |
| use 导入 | 支持 `use module.Struct`/`Face`/`Enum`/`Alias`/`Clib`/`CStruct`/`func` 导入，批量用 `use module.(A, B, C)` |

> **核心原则**：自引用设 null，访问先检查，参数用具体类型或 face，优先用字段访问！

### 结构体引用语义与深拷贝

> **⚠️ 重要：struct 是引用类型——赋值、传参、返回、数组下标读取全部为引用传递，不会拷贝。**

与数组一样，struct 实例在赋值给变量、传递给函数参数、作为函数返回值、或从数组中按下标读取时，**传递的是引用（指针），而非值拷贝**。修改新变量会影响原对象。

```leno
struct Node {
    int id = 0
    string name = ""
    Array[int] data = []
}

main() {
    // === 1. 赋值 = 引用传递 ===
    Node a = new Node()
    a.id = 10; a.data.add(1)

    Node b = a           // b 和 a 指向同一个对象
    b.id = 999; b.data.add(2)
    print(a.id)          // 999（a 也被修改了）
    print(a.data.len())  // 2

    // === 2. 传参 = 引用传递 ===
    mutate(a)
    print(a.id)          // 888（函数内修改影响了 a）

    // === 3. 数组下标读取 = 引用传递 ===
    Array[Node] arr = []
    arr.add(new Node(id = 100))
    var n = arr[0]       // n 和 arr[0] 指向同一个对象
    n.id = 200
    print(arr[0].id)     // 200（arr[0] 也被修改了）

    // === 4. .copy() 深拷贝 ===
    Node c = a.copy()    // c 是独立的深拷贝
    c.id = 0; c.data.add(99)
    print(a.id)          // 888（a 不受影响）
    print(a.data.len())  // 2（a 不受影响）
    print(c.data.len())  // 3
}

func mutate(Node n) {
    n.id = 888
    n.name = "mutated"
}
```

**需要独立副本时使用 `.copy()`**：`.copy()` 方法递归深拷贝结构体所有字段（含嵌套数组、字典、结构体），返回完全独立的副本。

> **💡 与其他语言的对比**
>
> | 操作 | Leno | Python | Go | C# |
> |------|-------|--------|-----|-----|
> | 赋值 `b = a` | 引用 | 引用 | 值拷贝(struct) | 引用(class) |
> | 传参 `f(a)` | 引用 | 引用 | 值拷贝(struct) | 引用(class) |
> | 显式深拷贝 | `.copy()` | `copy.deepcopy()` | 需手写 | `.Clone()` |
>
> Leno 的语义类似 Python——对象变量都是引用，赋值不拷贝。与 Go 的值类型 struct 不同，Leno 的 struct 实例始终在堆上，变量持有的是指针。

> **⚠️ 常见陷阱：函数返回后修改**
>
> 从函数返回的 struct 实例也是引用，修改它会直接影响原始对象：
```leno
func find_node(Array[Node] list, int id): Node {
for list.len() to i {
if list[i].id == id { return list[i] }
}
Node empty = new Node(); return empty
}

// 调用方
Node found = find_node(arr, 2)
found.name = "modified"    // 直接修改了 arr 中的原始节点！
```
如果需要只读快照，请用 `.copy()` 或逐字段手动构造新实例。

***


## face（接口）

face 用于定义方法签名契约，让不同 struct 实现相同的行为，实现多态。Leno 采用**名义类型（nominal typing）**——struct 必须**显式声明 `impl`** 才算实现 face。

### 定义 face

```leno
face 名称 {
    func 方法名(参数列表):返回类型
    ...
}
```

face 体只含方法签名，不含字段、不含方法体：

```leno
face Speaker {
    func speak():string
}

face Writer {
    func write(string content)
    func flush()
}
```

### 泛型 face

face 也支持泛型类型参数，在名称后添加 `[T, U, ...]`：

```leno
face Comparable[T] {
    func compareTo(T other): int
}

face Convertible[T, U] {
    func convert(T input): U
}
```

struct 实现泛型 face 时，方法签名中的泛型参数会被替换为具体类型：

```leno
face Comparable[T] {
    func compareTo(T other): int
}

struct IntBox impl Comparable[int] {
    int value

    func compareTo(int other): int {
        if self.value < other { return -1 }
        if self.value > other { return 1 }
        return 0
    }
}

var box = new IntBox(value=42)
print(box.compareTo(10))    // 1
print(box.compareTo(42))    // 0
print(box.compareTo(100))   // -1
```

> **💡 泛型 face 的类型参数**
>
> - 泛型 face 的类型参数在 struct `impl` 时确定具体类型，**参数和返回类型都会被替换**
> - 同一个 face 可以被不同 struct 以不同类型参数实现
> - **泛型 face impl 完全支持**，含 T 在参数和返回类型位置
> - **约束检查完全支持**：`func f[T: Comparable](T a, T b)` 可以约束 T
>
```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
// 泛型 face：T 在返回类型
face Box[T] {
func unwrap(): T
func wrap(T v)
}

struct IntBox impl Box[int] {
int value = 0
func unwrap(): int { return self.value }
func wrap(int v) { self.value = v }
}

struct StrBox impl Box[string] {
string value = ""
func unwrap(): string { return self.value }
func wrap(string v) { self.value = v }
}

var ib = new IntBox(value=42)
assert_eq(ib.unwrap(), 42)  // ✅ T 被替换为 int

// 泛型 face：T 在参数位置
face Comparable[T] {
func compareTo(T other): int
}

struct OrdInt impl Comparable[int] {
int value
func compareTo(int other): int { ... }
}

// 泛型约束
func maxBy[T: Comparable](T a, T b): T {
if a.compareTo(b) >= 0 { return a }
return b
}
```

### struct 实现 face

struct 必须**显式声明 `impl`** 才算实现 face，仅方法签名匹配不算实现：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
face Speaker {
    func speak():string
}

// ✅ 正确：显式声明 impl
struct Dog impl Speaker {
    string name = ""
    func speak():string { return "woof" }
}

// ❌ 错误：没有 impl 声明，即使方法签名匹配也不能作为 Speaker 使用
struct Cat {
    func speak():string { return "meow" }
}
// Cat 有 speak():string 方法，但未声明 impl Speaker，不能传给 Speaker 参数
```

**为什么必须显式 impl？** 防止意外满足接口：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
face Serializable { func serialize():string }

struct Password {
    string value = ""
    func serialize():string { return value }    // 只是碰巧签名相同
}

func save(Serializable s) { }    // ⚠ 占位体要写 `{ }`；`{ ... }` 里的 `...` 不是合法 Leno

main() {
    var p = new Password()
    save(p)    // ❌ 编译错误：Password 未 impl Serializable
}
```

**多个 face 用逗号分隔：**

```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
struct FileLogger impl Writer, Speaker {
    func write(string content) { }
    func flush() { }
    func speak():string { return "FileLogger" }
}
```

**impl 编译期检查：**

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// ❌ 编译错误：声明了但缺少方法
struct Fish impl Speaker {
    func swim() { }    // 缺少 speak() 方法
}

// ❌ 编译错误：返回类型不匹配
struct BadSpeaker impl Speaker {
    func speak():int { return 42 }    // face 声明返回 string
}

// ❌ 编译错误：参数数量不匹配
face Adder {
    func add(int a, int b):int
}

struct BadAdder impl Adder {
    func add(int a):int { return a }    // face 声明 2 个参数，实际只有 1 个
}
```

**编译期 impl 检查规则：**

| 检查项 | 说明 | 示例 |
|--------|------|------|
| 方法缺失 | struct 必须实现 face 声明的所有方法 | `impl Speaker` 但没有 `speak()` → 报错 |
| 返回类型匹配 | 方法返回类型必须与 face 声明一致 | face 声明 `:int`，struct 返回 `:string` → 报错 |
| 参数数量匹配 | 方法参数数量（不含 self）必须与 face 一致 | face 声明 2 个参数，struct 只有 1 个 → 报错 |
| 跨模块 face | 导入模块的 face 同样适用以上检查 | `use pm.ProcessManager` 后 `impl ProcessManager` → 检查 |

**未 impl 但传给 face 参数时的错误提示：**

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
struct Dog {
    func speak():string { return "woof" }
}

func make_sound(Speaker s) { }    // ⚠ 占位体要写 `{ }`；`{ ... }` 里的 `...` 不是合法 Leno

main() {
    var d = new Dog()
    make_sound(d)    // ❌ 编译错误：
    // make_sound 第 1 个参数类型不匹配: 期望 face Speaker, 实际 struct Dog
    // (struct 'Dog' 未实现 face 'Speaker'，请添加 impl: struct Dog impl Speaker { ... })
}
```

**空 face（标记接口）：**

face 可以不声明任何方法，作为标记接口使用：

```leno
face Empty {
}

struct Thing impl Empty {
    string name = ""
}

func check(Empty e) {
    print("got empty face")
}

main() {
    var t = new Thing()
    check(t)    // 输出: got empty face
}
```

### face 作为参数类型

```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
func make_sound(Speaker s) {
    print(s.speak())
}

var d = new Dog()
make_sound(d)    // 输出: woof
```

### face 作为变量类型

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
Speaker s = new Dog()
print(s.speak())     // ✅ 可以调用 face 定义的方法

s = new Cat()        // ❌ 编译错误：Cat 未 impl Speaker
```

**face 变量的访问限制**：face 变量只能访问 face 中定义的方法，不能访问底层 struct 的字段或非 face 方法：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
face Speaker {
    func speak():string
}

struct Dog impl Speaker {
    string name
    int age

    func speak():string { return "woof from " + self.name }
    func getAge():int { return self.age }
}

var d = new Dog(name="Rex", age=3)
Speaker s = d

print(s.speak())     // ✅ face 定义的方法
print(s.name)        // ❌ 编译错误：face 'Speaker' 没有字段或方法 'name'
print(s.getAge())    // ❌ 编译错误：face 'Speaker' 没有字段或方法 'getAge'

// 需要通过 as 转型访问底层 struct
var dog = s as Dog
print(dog.name)      // ✅ 转型后可以访问
print(dog.getAge())  // ✅ 转型后可以调用
```

> **💡 设计理念**：face 是编译期契约，不是运行时包装。类型擦除后底层就是 struct，但编译器会确保 face 变量只使用 face 契约中声明的成员。需要访问底层实现时，用 `as` 转型明确意图。

### face 类型守卫

使用 `is` 运算符在运行时检查 struct 是否实现了某个 face（仅检查显式 `impl` 声明）：

```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
var obj = new Dog()
if obj is Speaker {
    print(obj.speak())     // 守卫内 obj 视为 Speaker 类型
}

// not is 否定检查
if obj not is Speaker {
    print("不是 Speaker")
}
```

**显式 impl vs 无 impl 的区别**：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
face Speaker {
    func speak():string
}

// 显式声明 impl
struct Dog impl Speaker {
    func speak():string { return "woof" }
}

// 没有 impl 声明，即使方法签名匹配也不算实现
struct Duck {
    func speak():string { return "quack" }
}

main() {
    var d = new Dog()
    var duck = new Duck()

    if d is Speaker {
        print("Dog is Speaker")        // ✅ 输出
    }
    if duck is Speaker {
        print("Duck is Speaker")       // ❌ 不会输出（Duck 未 impl Speaker）
    }
}
```

**face 类型守卫速查表**：

| 表达式 | 条件 | 结果 |
|--------|------|------|
| `obj is Face` | struct 显式 `impl Face` | `true` |
| `obj is Face` | struct 未 `impl Face`（即使方法签名匹配） | `false` |
| `obj not is Face` | 上述条件的否定 | 相反结果 |
| `obj as StructName` | obj 是指定 struct | 原值（struct 实例） |
| `obj as StructName` | obj 不是指定 struct | `null` |
| `obj as Face` | obj 实现了指定 face（显式 impl） | 原值（struct 实例） |
| `obj as Face` | obj 未实现指定 face | `null` |

### as 安全类型转换

`as` 运算符用于安全向下转型，匹配返回原值，不匹配返回 `null`：

```leno
face Shape {
    func area():float
}

struct Circle impl Shape {
    float radius = 1.0
    func area():float { return 3.14159 * radius * radius }
}

func describe(Shape s) {
    var c = s as Circle
    if c != null {
        print("Circle radius=" + _str(c.radius))    // ✅ 安全访问 Circle 字段
    }
}
```

**`as` 与 `is` 的区别：**

| 特性 | `is` | `as` |
|------|------|------|
| 返回值 | `bool`（true/false） | 原值或 `null` |
| 用途 | 条件判断 | 安全转型 + null 检查 |
| 典型场景 | `if x is Dog { ... }` | `var d = s as Dog; if d != null { ... }` |

**`as` 与类型转换函数的区别：**

| 写法 | 语义 | 结果 |
|------|------|------|
| `42 as float` | 值转换 | `42.0`（int→float 转换） |
| `_float(42)` | 强制类型转换 | `42.0`（int→float 转换） |
| `256 as u8` | 截断 | `0`（丢弃高位） |
| `"abc" as int` | 类型检查 | `null`（不可转换） |
| `_int("abc")` | 强制类型转换 | 运行时错误（解析失败） |
| `100 as string` | 自动转换 | `"100"`（int→string） |
| `3.14 as string` | 自动转换 | `"3.14"`（float→string） |

> **核心区别**：`as` 对原生类型做值转换/截断（包括 int/float→string 自动转字符串），对结构类型做安全检查（不匹配返回 `null`）；`_int()`/`_float()` 等是强制类型转换，失败抛运行时错误。

### face 数组类型推断

当数组中包含多个实现了同一 face 的 struct 时，编译器自动推断为该 face 类型：

```text
// 【续上例】本块接在上一个代码块后面写，face 在上文定义，
// 单独编译会报"未定义的 face"，这是预期结果。
struct Dog impl Speaker {
    func speak():string { return "woof" }
}

struct Cat impl Speaker {
    func speak():string { return "meow" }
}

main() {
    // 同类型 struct → Array[Dog]
    var dogs = [new Dog(), new Dog()]
    print(type(dogs))    // Array[Dog]

    // 不同 struct，有公共 face → Array[Speaker]
    var animals = [new Dog(), new Cat()]
    print(type(animals))    // Array[Speaker]

    // 遍历时元素类型为 Speaker，可调用 face 方法
    for animals to s {
        print(s.speak())    // woof, meow
    }
}
```

**混合 struct 和 face 变量**：

```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
main() {
    Speaker a = new Dog()    // face 类型变量
    var d = new Dog()        // struct 类型变量

    // face + struct → Array[Speaker]
    var mixed = [a, d]
    print(type(mixed))    // Array[Speaker]
}
```

**推断规则：**

| 数组元素 | 推断结果 | 说明 |
|---------|---------|------|
| `[Dog, Dog]` | `Array[Dog]` | 同类型，保持原类型 |
| `[Dog, Cat]`（都 impl Speaker） | `Array[Speaker]` | 不同 struct，找公共 face |
| `[Dog, Fish]`（Fish 无 impl） | `Array[any]` | 无公共 face，退化为 any |
| `[Speaker, Cat]` | `Array[Speaker]` | face + impl struct → face |
| `[Dog, Speaker]` | `Array[Speaker]` | struct + face → face |
| `[Speaker, Speaker]` | `Array[Speaker]` | face + face → face |

> **⚠️ 注意：** 数组类型推断基于**显式 impl 声明**。如果 struct 没有 `impl` 声明，即使方法签名匹配，也不会被推断为该 face 类型。

#### ⚠️ 实战踩坑记录（face 数组 / 跨模块类型）

以下是从实际 GUI 控件库（把 `Button`/`Label`/`Edit` 统一放进 `Array[Widget]` 由窗口调度）开发中踩出的真实问题。其中提到的历史限制**已在当前版本解除**，保留记录是为了让旧代码/旧教程对得上：

1. **泛型实参可以写模块限定名**
   `Array[a.Speaker]`、`Box[a.Dog]` 现在都直接可用（旧版本会报"不支持模块限定名"）。`use` 后的短名同样可用：
   ```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
   import "animal.leno" as a

   Array[a.Speaker] arr = []    // ✅ 直接写模块限定名
   use a.Speaker
   Array[Speaker] arr2 = []     // ✅ 也可以先用 use，再写短名
   ```

2. **struct 存入 `Array[face]` 可直接 add**
   `impl` 了该 face 的 struct 可直接 `arr.add(d)`，编译器会自动检查兼容性（2026-07-12 已修复）：
   ```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
   Array[Speaker] arr = []
   Dog d = new Dog()
   arr.add(d)                   // ✅ 编译器自动检查 Dog impl Speaker
   // arr.add(someNonImplObj)   // ❌ 类型不匹配：期望 Speaker，实际 struct Xxx
   ```
   > 旧版本需要 `arr.add(d as Speaker)` 显式上转，当前版本已支持隐式兼容检查。

3. **跨模块 `new` 两种写法都可以**
   `b.Dog d = new b.Dog()` 与 `use b.Dog` 后的 `Dog d = new Dog()` 都支持
   （旧版本只支持后者；详见下方“使用 use 导入类型”）。

4. **遍历 vs 下标访问（历史坑，2026-07-09 编译器已修复）**
   - `for arr to s { s.speak() }`：遍历变量 `s` 始终正确收窄为 `Speaker`，可直接调用方法（这是官方推荐写法）。
   - `arr[i].speak()`：旧版本下标取出退化为 `any` 导致报错，当前版本已修复，可直接调用。
   - `(x as Speaker).speak()`：旧版本 `as` 裸表达式不收窄（绑定到变量 `var sp = x as Speaker; sp.speak()` 则一直正常），当前版本已修复。
   - 若遇到旧版二进制仍报错，可用 `is` 类型守卫兜底：`for arr to s { if s is Speaker { s.speak() } }`。

### face 不能实例化

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
Speaker s = new Speaker()    // ❌ 错误：face 不能实例化
```

### 完整示例

```leno
face Shape {
    func area():float
    func perimeter():float
}

struct Rectangle impl Shape {
    int width = 0
    int height = 0

    func area():float { return width * height }
    func perimeter():float { return 2 * (width + height) }
}

struct Circle impl Shape {
    int radius = 0

    func area():float { return 3.14159 * radius * radius }
    func perimeter():float { return 2 * 3.14159 * radius }
}

func print_shape_info(Shape s) {
    print($"面积: {s.area()}")
    print($"周长: {s.perimeter()}")
}

main() {
    var r = new Rectangle()
    r.width = 10
    r.height = 5

    var c = new Circle()
    c.radius = 3

    print_shape_info(r)
    print_shape_info(c)

    // 数组推断
    var shapes = [r, c]
    print(type(shapes))    // Array[Shape]
}
```

***


## 枚举（Enum）

Leno 的枚举（Enum）用于定义一组命名的常量值，底层存储为 `int` 类型。

### 定义枚举

```leno
// 基本枚举（自动从 0 开始赋值）
enum Color {
    red     // 0
    green   // 1
    blue    // 2
}

// 带显式值的枚举
enum Status {
    ok = 200
    not_found = 404
    error = 500
}

// 混合枚举（部分显式，部分自动递增）
enum Priority {
    low = 1
    medium  // 自动为 2
    high    // 自动为 3
}

// 使用常量表达式的枚举（支持算术和位运算）
enum Http {
    base    = 0x200000
    header  = 0x200000 + 0x0C    // 加法表达式
    mask    = 0xFF & 0x0F        // 位运算
    shifted = 1 << 8             // 移位
    combo   = (0x10 + 0x20) | 1  // 括号 + 位运算
}
```

> **✅ 新特性：enum 成员支持常量表达式**
>
> enum 成员的显式值现在支持编译期常量表达式，包括：
> - 算术运算：`+` `-` `*` `/` `%`
> - 位运算：`|` `&` `^` `<<` `>>`
> - 一元运算：`-` `~` `!`
> - 括号分组：`(1 + 2) * 3`
>
> 表达式在编译期求值，结果必须为整数。

> **⚠️ 同一行写多个成员时必须用 `;` 分隔（2026-11-15 起编译期报错）**
>
```leno
enum E { A; B }     // ✓
enum E { A, B }     // ✗ 逗号不是 enum 成员的分隔符（它只用于 `int a, b, c` 这类声明列表）
enum E { A B }      // ✗ 同一行的 enum 成员之间必须用 ';'（或者换行）
```

换行写成员则不需要分隔符。struct / cstruct / face 的成员同样遵守这条。

### 使用枚举

```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
main() {
    // 访问枚举值
    print(Color.red)        // 0
    print(Color.green)      // 1
    print(Status.ok)        // 200
    print(Priority.medium)  // 2
    
    // 枚举值比较
    var color = Color.green
    if color == Color.green {
        print("颜色是 green！")
    }
    
    // 枚举值在 switch 中使用
    var status = Status.ok
    switch status {
        case Status.ok {
            print("成功")
        }
        case Status.not_found {
            print("未找到")
        }
        default {
            print("其他错误")
        }
    }
}
```

> **⚠️ 注意：枚举值本质上是 int**
>
```leno
var c = Color.red
print(type(c))      // "int"

// 可以将枚举值赋给 int 变量
int color_code = Color.blue

// 也可以直接与 int 比较
if Color.red == 0 {
print("red 等于 0")
}
```

### 带载荷的枚举（成员带数据）

成员可以带参数 —— 一个成员就变成"带数据的分支"，比 `struct + tag` 更安全
（`tag` 与载荷的有效性由编译器保证，`switch` 还能查穷尽性）：

```leno
enum Msg {
    progress(int done, int total)
    finished(string path)
    failed(string why, int code)
}

func describe(Msg m): string {
    switch m {
        case Msg.progress(d, t) { return _str(d) + "/" + _str(t) }
        case Msg.finished(p)    { return "文件: " + p }
        case Msg.failed(w, c)   { return w + "(" + _str(c) + ")" }
    }
    return "?"
}

main() {
    Msg a = Msg.progress(3, 10)      // 构造：`Enum.成员(实参…)`
    print(describe(a))               // 3/10
    print(describe(Msg.finished("/tmp/x")))
}
```

规则（**刻意窄**，都是为了不出现"有时是 int、有时是对象"的分叉）：

1. **同一个 enum 里成员要么全带参数、要么全不带**。混用 ⇒ 编译错误。
   纯 int 成员的老写法**行为完全不变**（成员仍是 int 常量，字节码一个字节都没变）。
2. 带载荷的成员**不是 int**：`int x = Msg.progress(1, 2)` 编译错误；也不能 `new Msg(...)`
   （那是编译器的实现细节），只能写 `Msg.成员(实参…)`。
3. `case` 里的绑定名可以写 `_` 表示"这个位置不关心"：`case Msg.failed(w, _) { … }`。
4. `switch` 的**主题必须是变量**（`var m = …` 之后 `switch m`）：降级实现要读
   `m.tag` 和载荷槽，表达式会被求值两次。
5. **跨模块可用**：`export enum Msg { … }` 之后，别的文件 `import "msg.leno" as a` +
   `use a.Msg`，就能照常 `Msg.progress(3, 10)`。
6. 漏了成员又没写 `default` ⇒ `WARN_SWITCH_NOT_EXHAUSTIVE` 警告（与 int 枚举同一条；
   `import as m` 的 `m.Status` 主题形态从 2026-11-28 起也覆盖）。
7. `==` **按值**比较（tag + 载荷逐字段），`Array.has` 也一样；`jsons.encode` 输出
   `{"progress":{"done":3,"total":10}}`（成员名 + 参数名，不会漏出 `tag/p0` 这些实现字段）。
   反方向的 `jsons.fill` 不支持（要先决定是哪个成员）⇒ 用 `switch` 分派。

> 实现方式（不影响用法，但读报错时需要知道）：编译器把它降级成**同名的普通 struct**
> `struct Msg { int tag; int p0; int p1; string p2; … }`，构造改成 `new Msg(tag = 0, p0 = 3, …)`，
> `case` 改成"比较 tag + 把槽位绑到局部变量"。载荷槽**按成员分段**，所以每个参数都是
> 它自己声明的类型（不是 `any`）。详见 `docs/enum载荷_设计草案.md`。

### 枚举作为函数参数

```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
func handle_status(int status) {
    if status == Status.ok {
        print("处理成功")
    } else if status == Status.error {
        print("处理失败")
    }
}

main() {
    handle_status(Status.ok)
}
```

### 模块中导出枚举

```leno
// color_module.leno
export enum Color {
    red
    green
    blue
}
```

```leno
// main.leno
import "color_module.leno" as color_module

main() {
    print(color_module.Color.red)    // 0
}
```

### 使用 `use` 导入枚举

```leno
import "color_module.leno" as cm
use cm.Color    // 引入枚举类型，之后直接用 Color.red

main() {
    print(Color.red)        // 0
    print(Color.green)      // 1
    if Color.red == 0 { print("red == 0") }
}
```

### 链式模块中使用枚举

```leno
// A.leno:  export enum Flag { ON = 1; OFF = 0 }
// B.leno:  import "A.leno" as a; use a.Flag
// C.leno:
import "B.leno" as b
use b.Flag          // 链式 use 导入

main() {
    print(Flag.ON)  // 1
}
```

### 枚举值做 alias

```leno
enum Signal { low = 0; mid = 5; high = 10 }

// alias 可以用枚举成员做值
alias DefaultLevel = Signal.mid    // DefaultLevel == 5

main() {
    print(DefaultLevel)            // 5
}
```

***


## 解构声明

解构声明允许你从数组、字典或多返回值函数调用中，一次性提取多个值到独立变量。

### 数组解构

从数组中按索引提取元素到变量：

```leno
main() {
    var data = [10, 20, 30]

    // 按索引解构
    var[int, int, int](a, b, c) = data
    print(a)    // 10
    print(b)    // 20
    print(c)    // 30
}
```

槽位类型可以与数组元素类型不同，自动进行安全转换：

```leno
var nums = [1, 2, 3]

// int 元素自动转为 float
var[float, float, float](x, y, z) = nums
print(x)    // 1.0
```

### 字典解构

从字典中按键名提取值到变量：

```leno
main() {
    // 同值类型的字典：值类型明确为 int，槽位可以写 int
    Dict[string, int] scores = {"math": 90, "english": 85}
    var{"math": int, "english": int}(math, english) = scores
    print(math)       // 90
    print(english)    // 85

    // 异构值的字典字面量会被推成 Dict[string, any]：
    // 槽位必须写 any，不能直接写 string / int（源值类型是 any，无法转具体类型）
    var config = {"host": "localhost", "port": 8080}
    var{"host": any, "port": any}(host, port) = config
    print(host)       // localhost
    print(port)       // 8080
}
```

> **⚠️ 槽位类型必须与字典的值类型一致**：`Dict[string, any]` 只能配 `any` 槽位；
> 想要具体类型，先把字典声明成 `Dict[string, int]` 这类同值类型的字典。
> 多返回值函数的 `{"键": 类型}` 命名写法不受此限（它走的是多返回值类型，见下节）。

### 多返回值解构

从多返回值函数调用中提取返回值（详见[多返回值函数](Leno入门篇.md#多返回值函数)）：

```leno
func get_user(): [int, string] {
    return 42, "Alice"
}

var[int, string](id, name) = get_user()
print(id)      // 42
print(name)    // Alice
```

### 部分解构

接收的变量数可以少于数据源的数量，多余的值自动丢弃：

```leno
var arr = [1, 2, 3, 4, 5]

// 只取前三个
var[int, int, int](a, b, c) = arr
print(a)    // 1
```

**多返回值**函数可以取多于返回个数 —— 多余的槽位补 `null`：

```leno
func pair(): [int, int] { return 100, 200 }

var[](a, b, c) = pair()    // 2 个返回取 3 个
print(c)                   // null
```

> ⚠ **数组**源**不能**多写槽位（与多返回值不同）：右侧元素不够时不会补 `null` ——
> 字面量在**编译期**就报「右侧数组字面量只有 N 个元素，解构需要 M 个」；变量源运行期报
> 「数组索引越界」。要"取不到给默认值"请用字典解构的默认值写法（`var{"k": int = 0}(…) = d`）。

### `any` 槽位

使用 `any` 类型槽位可以接收任何类型的值，跳过类型检查：

```leno
var mixed = [1, "hello", 3.14]

var[any, any, any](a, b, c) = mixed
print(a)    // 1
print(b)    // hello
print(c)    // 3.14
```

### `const` 解构

使用 `const` 声明解构变量为常量：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
var data = [10, 20, 30]
const[int, int, int](a, b, c) = data

a = 100    // ❌ 错误：const 变量不可修改
```

### `var[]` 空形状自动推断

当数据源有明确的类型信息（如带返回类型注解的函数、具体类型的数组），可以省略槽位类型，由编译器自动推断：

```leno
// 多返回值自动推断 —— 等价于 var[float, float, float, float](x, y, w, h)
func getRect(): [float, float, float, float] {
    return 10.0, 20.0, 100.0, 200.0
}
var[](x, y, w, h) = getRect()
print(x)    // 10.0

// 混合类型自动推断
func getUser(): [int, string, float] {
    return 42, "Alice", 95.5
}
var[](id, name, score) = getUser()
print(id)       // 42
print(name)     // Alice
print(score)    // 95.5

// 数组解构自动推断 —— 等价于 var[int, int, int](a, b, c)
var nums = [10, 20, 30]
var[](a, b, c) = nums
print(a)    // 10

// const 也支持
const[](cx, cy) = getRect()

// 部分解构（只取前 N 个）
var[](first, second) = getUser()    // 只取 int 和 string
```

> **⚠️ `var[]` 注意事项：**
>
> - 仅数组形状 `var[]` 支持空形状，字典形状 `var{}` **不支持**（字典解构必须写键名）
> - 数据源必须有明确类型：`TYPE_MULTI_RET`（多返回值函数）或具体类型的 `Array[T]`
> - 如果数据源类型为 `any`（如无返回类型注解的函数），编译报错 ——
>   原文：「数组解构要求初始化值为具体类型的 Array（如 Array[int]），实际类型为 any，无法保证类型安全」
> - `var[]` 与显式类型标注完全等价，可混合使用
> - **各槽位类型可以互不相同**（空形状不是"要求同型"，而是"每个槽位各自按来源推断"）：
>   多返回值 `[int, string, float]` ✓、数组字面量 `[1, "x"]` ✓ 都实测通过；
>   真正卡住的是**数据源**是 `any`（见上一条），不是"槽位类型不一致"

### 与 Python 对照：**声明**多个变量（易错点）

Python 的 `x, y = 1, 2` 既是"声明"也是"并行赋值"；**Leno 把这两件事分成了不同语法**，
所以从 Python 迁过来时得对号入座：

| 你在 Python 里写的 | Leno 对应写法 | 说明 |
| --- | --- | --- |
| `a, b = b, a` | `a, b = b, a` | ✅ 一模一样，但**只对已存在的变量**生效（见[并行赋值](Leno参考篇.md#并行赋值)） |
| `x, y = 1, 2`（x/y 还不存在） | `var[](x, y) = [1, 2]` | 声明场景要用**解构**（空形状 `var[]` 自动推断） |
| `p, o, n = a[0], a[1], a[2]` | `var[](p, o, n) = a` | 直接吃数组，连下标都省了 |
| `x, y = f(), g()`（值来自多个表达式） | `var[](x, y) = [f(), g()]` | 先攒成一个数组字面量再解构 |

上面四种写法**均已实测通过**（`[1, 2]`、`[f(), g()]`、直接解构数组都行）。

两条会撞上的限制 —— 第一条**已有定向提示**（2026-10-02 起），第二条按下面的理由**不做**：

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
var (a, b, c) = arr          // ❌ [语法错误] 解构声明必须写形状：var[...](a, b) = 值（const 同理）；
                             //    数据源类型确定时可省类型写成空的 var[]（源为 any 时不行）。
                             //    若要给**已存在**的变量并行赋值，请写 `a, b = ...`
                             //    ⚠ 加这条提示之前，这里报的是「期望变量名」（`(` 被当成表达式开头），
                             //      而 `const (a, b) = …` 报「期望类型 (int, float, …)」——
                             //      一个指括号、一个指类型，都指不到真因（两条路现已共用同一份文案）

var[](p, o, n) = (a[0], a[1], a[2])   // ❌ [语法错误] 期望 ')'
                             //    ⚠ 这条**刻意不做**定向提示：成因在表达式层的"分组括号"，
                             //      那里 `(` 的合法用法太多（括号表达式、调用实参…），
                             //      加"你是不是想写元组"的提示容易误伤 ⇒ 宁可不做
                             //    真因：Leno **没有元组字面量**，`(x, y)` 不是合法表达式
                             //    ⇒ 要么直接解构数组（var[](p,o,n) = a），
                             //      要么显式攒数组：var[](p,o,n) = [a[0], a[1], a[2]]
```

> **记忆点**：`[]` / `{}` 是**形状**、不是可选装饰 —— **声明**解构时形状必填
> （**数据源类型确定**时可写空的 `var[]`，槽位类型按来源各自推断；源是 `any` 会报错）；
> 而 `a, b = b, a` 这种**裸并列**是**并行赋值**，只能改**已存在**的变量，不能拿来声明新变量。
> 另注：`var a = 10, b, c = 1` 是**多变量声明**，三者**各自独立**赋值（不是 `a=b=c=1`）✓

### `export` 解构

在模块中，解构声明的变量可以导出供其他模块使用：

```leno
// module: config.leno
var data = [10, 20, 30]
export var[int, int, int](exported_a, exported_b, exported_c) = data
```

```leno
// main.leno
import config

print(config.exported_a)    // 10
print(config.exported_b)    // 20
```

> **⚠️ 解构声明规则：**
>
> - 数组解构按**索引顺序**提取（第 0 个元素 → 第一个变量）
> - 字典解构按**键名**提取（`"host"` → 对应槽位）
> - 多返回值解构按**返回值顺序**提取
> - 槽位类型与实际类型不兼容时编译报错（`int` 槽位收到 `string` 值）
> - `any` 槽位跳过类型检查，可以接收任何值

***


## 异常处理（try-catch-finally）

Leno 提供了 `try`-`catch`-`finally` 异常处理机制，与 Java/Python 等语言语义一致。

### 基本用法

```leno
main() {
    try {
        print("try block")
        throw "error message"     // 抛出异常（可以是任何类型的值）
    } catch e {
        print($"caught: {e}")     // e 是捕获到的异常值
    } finally {
        print("finally block")    // 无论是否出错都执行
    }
}
```

### try-catch

最基本的异常捕获形式：

```leno
main() {
    try {
        throw "something went wrong"
    } catch e {
        print($"捕获异常: {e}")    // 捕获异常: something went wrong
    }
}
```

### try-finally（无 catch）

没有 `catch` 时，`finally` 仍会执行，但异常会继续向外传播：

```text
// 【演示错误】故意不捕获异常，程序会以非 0 退出（本节讲的是 finally 一定执行）。
main() {
    try {
        throw "unhandled"
    } finally {
        print("cleanup")         // 始终执行
    }
    // 程序在此处因未捕获异常而终止
}
```

> **⚠️ 注意：try-finally 无 catch 时异常不会被吞掉**
>
> `finally` 块执行完毕后，异常会继续向上传播。如果外层没有 `catch`，程序将因未捕获异常而终止。

### try-catch-finally

`catch` 和 `finally` 可以同时使用：

```leno
main() {
    try {
        throw "error"
    } catch e {
        print($"caught: {e}")     // caught: error
    } finally {
        print("cleanup")         // 始终执行
    }
}
```

执行顺序：
1. `try` 块中抛出异常
2. `catch` 块捕获并处理异常
3. `finally` 块始终执行

> **⚠️ 注意：finally 块只会执行一次**
>
```leno
var count = 0
try {
throw "error"
} catch e {
// 处理异常
} finally {
count = count + 1
}
print(count)   // 1（不是 2）
```

### throw 语句

`throw` 可以抛出任何类型的值：

```text
// 【演示错误】抛出异常后程序终止：抛字符串就得到字符串，抛整数就得到整数。
main() {
    // 抛出字符串
    throw "字符串错误"

    // 抛出整数
    throw 404

    // 抛出字典
    throw {code: 500, msg: "server error"}
}
```

### 异常对象属性

当运行时错误（如除零、越界等）被捕获时，`e` 是一个异常对象，包含以下属性：

| 属性 | 类型 | 说明 |
|------|------|------|
| `e.msg` | `string` | 错误消息（**引擎**错误自带「[位置] + [调用栈]」块，见下） |
| `e.file` | `string` | 发生错误的文件路径 |
| `e.line` | `int` | 发生错误的行号 |
| `e.stack` | `string` | 调用栈信息 |

```leno
main() {
    try {
        var a = 1 / 0           // 除零错误
    } catch e {
        print(e.msg)            // 除零错误…（下面还跟着 [位置] / [调用栈]）
        print(e.file)           // 文件路径
        print(e.stack)          // 调用栈
    }
}
```

> **✅ 统一异常格式**
>
> `throw` 语句会自动包装为异常对象，`catch e` 拿到的 `e` 统一是含 `.msg`、`.file`、`.line`、`.stack` 属性的异常对象。`print(e)` 会输出 `.msg` 的值。
>
```leno
// throw 字符串 → 自动包装为异常对象
try { throw "error" } catch e { print(e) }        // "error"（输出 msg）
try { throw "error" } catch e { print(e.msg) }    // "error"
try { throw "error" } catch e { print(e.stack) }  // 调用栈

// 引擎的运行期错误 → 同样是异常对象，且 msg 自带「[位置] + [调用栈]」
try { var a = 1/0 } catch e { print(e.msg) }
// 除零错误：除数为 0
//   [操作] 除法 (/)
//   [内部] DIV (/)
//   [位置] script.leno:3 (func: main)
//   [调用栈]
//     #0 main @ script.leno:3
```

⚠ **引擎错误 vs 你自己 `throw` 的字符串**（2026-10-02 统一文案）：

- **引擎**产生的错误（除零、越界、`_int("x")` 失败、原生模块报错……）的 `e.msg` **自带**
`[位置] file:line (func: 名)` 和 `[调用栈]` ⇒ 任何 `print(e)` / `"…" + e` 的日志都能直接
看到出错位置。此前原生模块只登记一句裸消息（如 `无法将字符串转换为整数`），日志里
"凭空"没有行号 —— 位置明明在 `e.line`/`e.file` 里，却没人打印它。
- 你自己 `throw "xxx"` 的字符串**原样保留**（那是你的数据，不追加任何东西）；要看位置就读
`e.file` / `e.line` / `e.stack`。
- 位置块的行号与 `e.line` **同源**（都按"当前指令"算，不再差一行）。
- 异常**跨边界**（协程的失败经 `asyncs.run()` 抛回、`await`、FFI 回调）时**原样保留**：
`e.msg` / `e.line` / `e.stack` 都还是"错误发生地"那一份，不会被改写成"接住它的那一行"。
- `try { … } finally { … }`（**不写 catch**）里抛的异常会**照常向外抛**：finally 必然先执行，
异常文案与位置原样传给外层 `catch`（此前这条路径会把异常**静默吞掉** ✗）。
- `finally` 里的 `return` / `throw` / `break` / `continue` 会**覆盖**正在传播的异常
（与 JS/Python 一致）：`return` ⇒ 正常返回那个值、异常丢弃；`throw` ⇒ 用新的那个异常
（含它自己的位置）；`break`/`continue` ⇒ 跳出去、异常丢弃。
- **回调里抛的异常会正常上抛**：`arr.map/filter/reduce` 的回调、FFI 回调里 `throw`，
外层的 `try { … } catch e` 都能接住，`e.msg`/`e.line` 就是抛出的那份（既不消失，
也不会让程序异常退出）。

### 函数内异常传播

函数内部抛出的异常会自动传播到调用者的 `try-catch`：

```leno
func divide(int a, int b):int {
    return a / b               // b=0 时抛出除零异常
}

main() {
    try {
        var result = divide(10, 0)
    } catch e {
        print(e.msg)            // 除零错误
    }
}
```

多层函数调用时，异常会逐层传播直到被捕获：

```leno
func inner() {
    var a = 1 / 0               // 除零异常
}

func middle() {
    inner()                     // 异常传播到 middle
}

func outer() {
    middle()                    // 异常传播到 outer
}

main() {
    try {
        outer()                 // 异常传播到 main 的 catch
    } catch e {
        print(e.msg)            // 除零错误
    }
}
```

### 嵌套 try-catch

`try-catch` 可以嵌套使用，内层 `catch` 处理不了的异常可以重新 `throw`：

```leno
main() {
    try {
        try {
            throw "inner error"
        } catch e {
            print($"内层捕获: {e}")    // 内层捕获: inner error
            throw "rethrown"          // 重新抛出
        }
    } catch e {
        print($"外层捕获: {e}")        // 外层捕获: rethrown
    }
}
```

> **⚠️ 注意：catch 块中 throw 后 finally 仍会执行**
>
```leno
var finally_ran = false
try {
try {
throw "first"
} catch e {
throw "second"         // catch 中重新 throw
} finally {
finally_ran = true     // ✅ 仍然执行
}
} catch e {
print(e)                    // second
}
print(finally_ran)              // true
```

执行顺序：try → catch（throw）→ finally → 外层 catch

### 常见运行时异常

以下操作会自动抛出异常，可以被 `try-catch` 捕获：

| 异常场景 | 错误消息示例 |
|---------|-----------|
| 整数除零 | `除零错误` |
| 浮点除零 | `除零错误` |
| 取模零 | `除零错误` |
| 数组越界 | `数组索引越界` |
| 字符串越界 | `字符串索引越界` |
| 字典键不存在 | **不抛异常**：返回 `null`（要区分"不存在/值为 null"用 `has()`） |
| null 值操作 | `null 不能参与算术运算` |
| 类型错误 | `类型错误` |

```leno
main() {
    // 数组越界
    try {
        var arr = [1, 2, 3]
        var v = arr[100]
    } catch e {
        print(e.msg)            // 数组索引越界 + [位置] + [调用栈]（引擎错误统一带位置）
    }

    // 字符串越界
    try {
        var s = "hello"
        var c = s[100]
    } catch e {
        print(e.msg)            // 字符串索引越界 + [位置] + [调用栈]
    }
}
```

### 异常处理最佳实践

1. **只捕获你能处理的异常**：不要用空的 `catch e {}` 吞掉所有异常
2. **finally 用于资源清理**：关闭文件、通道等资源放在 `finally` 中
3. **避免在 finally 中 throw**：`finally` 块中抛出异常会覆盖原始异常
4. **利用异常对象属性调试**：`e.msg`、`e.file`、`e.stack` 提供完整的错误上下文

```leno
// ✅ 推荐：finally 用于清理
import threads

main() {
    var ch = threads.channel(10)
    try {
        ch.send("data")
        // ... 业务逻辑
    } catch e {
        print($"错误: {e.msg}")
    } finally {
        ch.close()              // 确保通道关闭
    }
}
```

***


## defer（延迟执行）

`defer` 把一句清理代码推迟到**所在代码块退出时**执行 —— 常用于释放 FFI 内存、关文件、解锁。

### 基本用法

```leno
export func readValue(Ptr hKey, string name): int {
    Ptr wName = ffi.utf8_to_utf16(name)
    defer ffi.free(wName)              // ← 块退出时释放

    Ptr buf = ffi.malloc(4)
    defer ffi.free(buf)

    // 从这里开始全是业务逻辑，零缩进、零嵌套
    return _advLib().RegQueryValueExW(hKey, wName, null, null, buf, null)
}
```

### 语义（5 条，都有测试钉住）

| 项 | 规则 |
|---|---|
| **作用域** | **块级** —— 所在的 `{}` 退出就执行（不是函数级） |
| **顺序** | 多个 `defer` **逆序**执行（后注册先执行） |
| **触发点** | 正常结束 / `return` / `break` / `continue` / `throw` **全都会执行** |
| **求值时机** | 表达式在**块退出时**求值（不是写 `defer` 那一行） |
| **执行位置** | 在 `return` 的值**已经算好**之后、真正返回之前 |

### 与 try/finally 对比

```leno
// 用 try/finally：为了 finally 要把整段逻辑缩进一层
func a() {
    Ptr p = alloc()
    try {
        ... 20 行业务 ...
        return x
    } finally {
        ffi.free(p)
    }
}

// 用 defer：业务代码不动，清理只在开头声明一次
func a() {
    Ptr p = alloc()
    defer ffi.free(p)
    ... 20 行业务 ...
    return x
}
```

两者**语义完全等价**（`defer` 在 parser 阶段就降级成 `try/finally`）。

### 三个要注意的地方

**① 参数在块退出时求值，不是注册时**

```leno
func f() {
    var name = "first"
    defer print(name)        // 打印 "second"，不是 "first"
    name = "second"
}
```

要"锁定当时的值"，先存一个局部副本：`var snapshot = name`。

**② 需要条件 / 多步清理时用块形式**

`defer` 接受**表达式**或**代码块**：

```leno
// 表达式（最常见）
defer ffi.free(wName)

// 块：条件释放、多步清理
defer {
    if wName != null {
        ffi.free(wName)
    }
}

defer {
    unlock()
    closeHandle(h)
}
```

块内的语句**按书写顺序**执行；多个 `defer` 之间仍然**逆序**。
（这也是 FFI 里 `if wName != null { ffi.free(wName) }` 这种条件释放的正解——
比包一个辅助函数更直接。）

**③ `defer` 只能看到它之前声明的变量**
和普通语句一样：引用还没声明的变量就是「未定义」。所以**先声明、后 defer**（可以紧挨着写）：

```leno
Ptr a = ffi.malloc(4)
defer ffi.free(a)

Ptr b = ffi.malloc(4)
defer ffi.free(b)

Ptr c = ffi.malloc(4)
defer ffi.free(c)
```

三个 `defer` 会在块退出时**逆序**执行（c → b → a）。

块形式的用法也一样：

```leno
Ptr wName = if name == "" then ffi.nullptr() else ffi.utf8_to_utf16(name)
defer {
    if wName != ffi.nullptr() {
        ffi.free(wName)
    }
}
```

**④ 别在 `defer` 里写 `return` / `break` / `continue`**

`defer` 最终变成 `finally`，所以这些控制流会「跳出去」：

```leno
func f(): int {
    defer { return 99 }    // ← 覆盖了下面的 return 1（实际返回 99）
    return 1
}
```

和 Python / Java 的 finally 一样。**`defer` 里只写清理，不要写控制流。**

（`break` / `continue` 在循环里虽然不报错，但语义混乱，同样别写。）

**⑤ 块级，所以循环里每轮都执行**（不会累积到函数结束）

```leno
for 0:2 to i {
    defer print("cleanup")     // 每轮结束打印一次，共 2 次
    ...
}
```

**⑥ 别在 `defer` 里 `throw`：它会替换正在传播的异常**

`defer` 里抛错时，如果主流程已经有一个异常在往外传，**原异常会被丢掉**（与 Go 的 panic
替换同语义）—— `catch` 只拿得到 defer 里那个。实测：

```leno
func f() {
    defer { throw "from-defer" }
    throw "from-body"          // ← 这个会消失
}
```

2026-11-15 起，这种情况会额外打一条运行期警告，把被覆盖的原异常报出来：

```text
[警告] finally/defer 里抛出的异常覆盖了正在传播的原异常（原异常：from-body）；两者只会报后面这个 —— 别在清理代码里抛错。
```

控制流仍按原语义（替换），所以**清理代码里只做释放/关闭，不要抛错**。

### 什么时候别用

- **需要条件判断才清理**：包成函数（见上），或直接用 `try/finally`
- **想按"函数级"累积**（Go 那种）：Leno 的 `defer` 是块级，循环里会每轮执行；要累积就把 `defer` 写在循环**外面**

---

