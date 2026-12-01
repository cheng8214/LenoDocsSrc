# Leno 参考篇

> 《Leno 语言入门》共三篇：**入门篇** → **进阶篇** → **参考篇**。
> 本篇：底层与查询：线程 / async、cstruct·Ptr、FFI、自举、语法速查表、排错导航。三篇可单独阅读，本篇不依赖其它篇。

← 上一篇：[进阶篇](Leno进阶篇.md)

**本篇目录**

- [线程与并发](#线程与并发)
- [异步编程](#异步编程)
- [cstruct、union 与 Ptr（原生内存）](#cstruct-union-与-ptr-原生内存)
- [FFI 外部函数接口](#ffi-外部函数接口)
- [自举：Leno 测试自己的代码](#自举-leno-测试自己的代码)
- [高级特性](#高级特性)
- [运行程序](#运行程序)
- [语法速查表](#语法速查表)
- [出问题了去哪查](#出问题了去哪查)

---

## 线程与并发

Leno 通过 `threads` 模块提供线程和通道（Channel）支持，实现并发编程。

### 导入模块

```leno
import threads
```

### 创建线程

使用 `threads.start()` 创建新线程，返回线程对象：

```leno
import threads

main() {
    var t = threads.start(func(){
        print("子线程运行")
    })
    t.join()                    // 等待子线程结束
    print("主线程继续")
}
```

### 线程传参

`threads.start()` 的第二个参数开始传递给线程函数的参数：

```leno
import threads

main() {
    var t = threads.start(func(any name, any age){
        print($"name={name}, age={age}")
    }, "Leno", 3)
    t.join()
}
```

### 等待线程结束（join）

`join()` 阻塞当前线程，等待目标线程执行完毕：

```leno
import threads

main() {
    var t = threads.start(func(){
        threads.sleep(100)
        return 42
    })
    var result = t.join()       // result = 42
    print(result)               // 42
}
```

### 线程状态

`state()` 返回线程当前状态：

| 状态 | 说明 |
|------|------|
| `"running"` | 线程正在执行 |
| `"done"` | 线程正常结束 |
| `"error"` | 线程因异常终止 |

```leno
import threads

main() {
    var t = threads.start(func(){
        return 1
    })
    t.join()
    print(t.state())            // "done"
}
```

### 线程异常传播

**子线程中未捕获的异常会通过 `join()` 传播到主线程**：

```leno
import threads

main() {
    var t = threads.start(func(){
        throw "子线程出错"
    })

    try {
        t.join()                // join() 会将子线程异常传播到此处
    } catch e {
        print($"捕获子线程异常: {e}")   // 捕获子线程异常: 子线程出错
    }
}
```

> **⚠️ 注意：子线程异常必须通过 join() 获取**
>
> - 子线程中的异常不会自动传播到主线程，必须调用 `join()` 时才会触发
> - 如果不调用 `join()`，子线程异常会被静默忽略
> - `join()` 传播异常后，线程状态变为 `"error"`

```leno
import threads

main() {
    var t = threads.start(func(){
        throw "子线程出错"
    })
    threads.sleep(100)
    print(t.state())            // "error"

    try {
        t.join()                // 传播异常
    } catch e {
        print(e)                // 子线程出错
    }
}
```

### 子线程运行时异常传播

子线程中的运行时错误（除零、越界等）同样会通过 `join()` 传播：

```leno
import threads

main() {
    var t = threads.start(func(){
        var a = 1 / 0           // 除零错误
    })

    try {
        t.join()
    } catch e {
        print(e.msg)            // 除零错误
        print(e.stack)          // 子线程调用栈
    }
}
```

### 通道（Channel）

通道是线程间通信的核心机制，遵循 Go 语言的 CSP 模型。

#### 创建通道

```leno
import threads

main() {
    // 有缓冲通道（缓冲区大小为 10）
    var ch = threads.channel(10)

    // 无缓冲通道（同步通道，缓冲区大小为 0）
    var sync_ch = threads.channel(0)
}
```

#### 发送和接收

```leno
import threads

main() {
    var ch = threads.channel(10)

    // 发送数据
    ch.send("hello")
    ch.send(42)
    ch.send(3.14)

    // 接收数据
    print(ch.receive())         // hello
    print(ch.receive())         // 42
    print(ch.receive())         // 3.14

    ch.close()
}
```

#### 通道在线程间通信

```leno
import threads

main() {
    var ch = threads.channel(10)

    // 子线程发送数据（⚠ 形参声明成 `any` ⇒ 必须先 `is Channel` 收窄，否则编译报错）
    var t = threads.start(func(any ch){
        if ch is Channel {
            ch.send("from child")
            ch.close()
        }
    }, ch)

    // 主线程接收数据
    print(ch.receive())         // from child
    t.join()
}
```

#### 无缓冲通道

无缓冲通道（`channel(0)`）是同步通道：发送方必须等待接收方就绪，反之亦然：

```leno
import threads

main() {
    var ch = threads.channel(0)

    // 子线程发送（会阻塞直到主线程接收）（⚠ `any` 形参要先 `is Channel` 收窄）
    var t = threads.start(func(any ch){
        if ch is Channel {
            ch.send(42)
        }
    }, ch)

    // 主线程接收（会阻塞直到子线程发送）
    var value = _int(ch.receive())
    print(value)                // 42
    t.join()
}
```

#### 非阻塞接收（try_receive）

`try_receive()` 从通道中尝试接收数据，如果通道为空则立即返回 `null`：

```leno
import threads

main() {
    var ch = threads.channel(10)
    ch.send("data")

    var msg = ch.try_receive()  // "data"
    var empty = ch.try_receive() // null（通道已空）
    ch.close()
}
```

#### 通道长度

`len()` 返回通道缓冲区中的消息数量：

```leno
import threads

main() {
    var ch = threads.channel(10)
    ch.send("a")
    ch.send("b")
    print(ch.len())             // 2
    ch.close()
}
```

#### 关闭通道

`close()` 关闭通道，关闭后不能再 `send()`：

```leno
import threads

main() {
    var ch = threads.channel(10)
    ch.send("data")
    ch.close()

    // 向已关闭的通道发送会抛出异常
    try {
        ch.send("should fail")
    } catch e {
        print("通道已关闭")      // 通道已关闭
    }
}
```

> **⚠️ 注意：关闭通道后仍可接收剩余数据**
>
```leno
var ch = threads.channel(10)
ch.send("a")
ch.send("b")
ch.close()
print(ch.receive())          // "a"（仍可接收缓冲区中的数据）
print(ch.receive())          // "b"
// ch.receive()              // 通道为空且已关闭，返回 null
```

### 通道传递 null 值

通道可以传递 `null` 值，但需要注意区分"通道返回 null 是因为值为 null 还是因为通道为空"：

```leno
import threads

main() {
    var ch = threads.channel(10)
    ch.send(null)               // 发送 null 值
    ch.send("real_value")

    var m1 = ch.receive()       // null（这是发送的 null 值）
    var m2 = ch.receive()       // "real_value"
    ch.close()
}
```

> **⚠️ 注意：区分 null 值和空通道**
>
> - `receive()` 在通道为空且已关闭时返回 `null`
> - 如果业务需要传递 `null`，建议用字典包装：`ch.send({value: null})`
> - 或者使用 `try_receive()` + `len()` 判断通道状态

### 全局变量隔离

**入口脚本的顶层变量**是每线程一份，子线程改了不影响主线程：

```leno
import threads

var counter = 100

main() {
    var t = threads.start(func(){
        counter = 999           // 改的是子线程那份副本
        print($"子线程: {counter}")  // 子线程: 999
    })
    t.join()
    print($"主线程: {counter}")     // 主线程: 100（不受影响）
}
```

> **⚠️ 但"模块级 var"是例外：那是所有线程共享的同一槽位**
>
> 上面说的是**入口脚本**的顶层变量。写在**别的模块**里的 `export var g` 不一样：
> 它挂在模块对象上，所有线程看到的是**同一份**（实测：子线程 `setG(99)`，主线程读到 **99**）。
>
> ```leno
> // helper 模块
> export var g = 0
> export func setG(int v) { g = v }
> ```
>
> ⇒ **并发写模块级 `var` 就是数据竞争**，没有任何保护；写对象还可能出现跨堆引用
> （子线程退出后主线程读到残值）。规则：
>
> - 要传数据 → **Channel**（自带同步，收消息时已克隆好）；
> - 要共享整数状态 → **Atomic**（见下面「共享计数器：Atomic」）；
> - 每个线程自己的状态 → `thread_local var` 或 `threads.local_set/get`；
> - 只读的构建结果（初始化时建好、之后只读）→ 模块级 `var` 可以，但要确保"主线程先建好"。

**跨线程传参时的共享/复制关系**（一张表看清）：

| 传的东西 | 到另一线程是 | 说明 |
|---|---|---|
| 标量 / string / Array / Dict / struct | **深拷贝** | 改副本不影响对方 |
| `Channel` / `Thread` | 共享句柄 | 内部有锁/引用计数 |
| **`Atomic`** | **共享同一份** | 唯一跨线程共享的可变**值** |
| `Ptr` / `cstruct` / FFI 句柄 / Socket | **运行期报错**（`不能跨线程传递此类型`） | 克隆的只是地址 ⇒ 两个线程指向同一块内存且无同步，直接拒绝 |

### 线程休眠

`threads.sleep(ms)` 让当前线程休眠指定毫秒数：

```leno
import threads

main() {
    print("开始")
    threads.sleep(1000)         // 休眠 1 秒
    print("1 秒后")
}
```

### 多线程并发写通道

多个线程可以同时向同一个通道发送数据：

```leno
import threads

main() {
    var ch = threads.channel(100)

    var t1 = threads.start(func(any ch){
        if ch is Channel {
            for 10 to var i { ch.send("A" + i) }
        }
    }, ch)

    var t2 = threads.start(func(any ch){
        if ch is Channel {
            for 10 to var i { ch.send("B" + i) }
        }
    }, ch)

    t1.join()
    t2.join()

    // 通道中有 20 条消息
    print(ch.len())             // 20
    ch.close()
}
```

### 共享计数器：Atomic

前面说过线程是隔离的：普通变量、`struct`、`Array` 传给线程都会被**深拷贝**，所以"多个线程一起累加同一个计数器"用普通 `int` 是做不到的（每个线程各加各的副本）。`Atomic` 就是为这一件事准备的，它是**唯一**跨线程共享的可变值。

```leno
import threads

func worker(Atomic hits, int n) {
    for 0 : n - 1 to i { hits.add(1) }
}

main() {
    Atomic hits = threads.atomic(0)        // 建一个共享计数器
    Array[Thread] ts = []
    for 0 : 7 to i { ts.add(threads.start(worker, hits, 10000)) }
    threads.join_all(ts)
    print(hits.load())                      // 80000（实测，一个都不丢）
}
```

| 操作 | 说明 |
|---|---|
| `a.add(n)` / `a.sub(n)` | 返回**加/减完的新值**（不是旧值） |
| `a.load()` / `a.store(n)` | 读 / 写 |
| `a.swap(n)` | 返回**旧值** |
| `a.cas(期望, 新值)` | 相等才写，返回 `bool`（成功与否） |

`Atomic` 是**类型名**，可以当字段和形参：`struct Counter { Atomic hits }`、`func bump(Atomic a)`。模块函数形态也保留：`threads.atomic_add(a, 1)` 与 `a.add(1)` 等价。

**四个典型用法**（都是以前做不到、或者要靠通道绕的）：

```leno
// ① 任务领取：N 个线程从同一个下标池里领活，天然不重复
Atomic cursor = threads.atomic(0)
int i = cursor.add(1) - 1              // 每个线程领到的下标都不同

// ② 进度统计：主线程随时读，不用收消息
Atomic done = threads.atomic(0)
// 子线程：done.add(1)     主线程：print(done.load())

// ③ 取消广播：一个线程置位，所有线程都看得见（通道做不到"广播"）
Atomic stop = threads.atomic(0)
// 主线程 stop.store(1)    子线程 if stop.load() == 1 { break }

// ④ 只让第一个线程初始化
if init.cas(0, 1) { loadHeavyResource() }
```

**做不到的事（别指望它当锁用）**：

- **不能共享对象**：`Array` / `struct` 跨线程仍然是深拷贝，`Atomic` 只保护它自己那一个 64 位整数；
- **不能跨多个原子保证一致**：`a.sub(x); b.add(x)` 是两步，中间可能被插队（没有多字 CAS）；
- **不能等待/通知**：没有条件变量，只能轮询 `load()`，必要时配 `threads.sleep`；
- **只有整数**：没有 `Atomic[float]`，也没有 `min/max`（要就用 `cas` 自己循环）。

两个容易踩的点：

- **不能和数字直接比较**：`if a == 0` 是**编译错误**（运行期会比"是不是同一个对象"，恒 false）⇒ 写 `if a.load() == 0`；
- **`_str(a)` 打印 `<Atomic 42>`**（带当前值），不是 `[object]`。

选型口诀：**要传数据用 Channel，要共享整数状态用 Atomic**。

### 用 Atomic 等待时要让出 CPU

"轮询 `load()` 等另一个线程置位"写起来最顺手，但**纯自旋会把一个核打满**。实测（本机 200 ms）：

| 写法 | 200 ms 内转了多少圈 |
|---|---|
| `while flag.load() == 0 { }`（纯自旋） | **约 300 万次**（吃满一个核） |
| 每圈 `threads.sleep(1)` | **13 次**（Windows 下 `sleep(1)` 实际约 15 ms） |
| 每圈 `threads.sleep(0)` | 约 133 万次 —— 只比纯自旋少一半（Windows 的 `Sleep(0)` 只让出剩余时间片），**别指望它省 CPU** |

所以等的时候给个 `sleep(1)`：

```leno
// ❌ 打满一个核
while stop.load() == 0 { }

// ✅ 每圈让出一下（粒度约 15 ms，取消/进度这种场景足够）
while stop.load() == 0 { threads.sleep(1) }
```

更好的做法通常是**别等待**：主线程 `join_all(ts)` 之后再 `load()` 一次拿最终值；
只有"要中途取消"这种需求才需要轮询。

> **⚠️ 别把 Atomic 当"数据就绪"标志去配合模块级 `var` 传数据**
>
> `Atomic` 只保证自己那一个整数的读写是原子的。它**不保护**别的变量：
> 用 `flag.store(1)` 表示"数据已经写进模块变量了"，读的那边仍然会撞上数据竞争
> （模块级 `var` 是所有线程共享的**同一槽位**，见下面「全局变量隔离」）。
> 要传数据就用 Channel —— 它自带同步，收消息时那份数据已经克隆好了。

### 线程与异常处理注意事项

1. **子线程异常不会自动传播**：必须通过 `join()` 获取
2. **join() 传播异常后线程状态为 `"error"`**
3. **子线程中未捕获的运行时异常**（除零、越界等）也会通过 `join()` 传播
4. **通道操作可能抛异常**：向已关闭通道 `send()` 会抛异常，用 `try-catch` 处理
5. **全局变量线程隔离**：不要依赖全局变量在线程间共享状态

```leno
import threads

main() {
    // 完整的线程异常处理模式
    var t = threads.start(func(){
        // 子线程业务逻辑
        var a = 1 / 0
    })

    try {
        t.join()
    } catch e {
        // 处理子线程异常
        print($"线程异常: {e.msg}")
        print($"线程状态: {t.state()}")   // error
    }
}
```

***


## 异步编程

Leno 支持 `async`/`await` 语法进行异步编程，配合 `asyncs` 模块实现非阻塞操作。协程在挂起时会保存完整的调用栈，恢复后所有局部变量完整保持。

### 基本用法

```leno
import asyncs

// 定义异步函数
async func fetch_data():string {
    await asyncs.sleep(100)     // 等待100毫秒
    return "数据获取完成"
}

main() {
    // 调用异步函数（返回 Future）
    fetch_data()
    
    // 运行事件循环
    asyncs.run()
}
```

### 等待异步结果

```leno
import asyncs

async func compute(int n):int {
    await asyncs.sleep(50)
    return n * 2
}

async func main_async() {
    print("开始计算...")
    
    // 等待异步结果
    var result = await compute(5)
    print($"结果: {result}")      // 结果: 10
    
    // 并发执行多个异步任务
    var a = await compute(5)
    var b = await compute(10)
    print($"总和: {a + b}")       // 总和: 30
}

main() {
    main_async()
    asyncs.run()
}
```

### 网络 IO 异步 (async socket)

配合 `sockets` 模块的 `aaccept` / `arecv` 方法，可以用协程实现非阻塞的网络服务器：

```text
// 【服务端示例】需要真实客户端连接，单跑会一直阻塞等数据。
import sockets
import asyncs
import io

async func handle_client(Socket client, int id) {
    print($"[#{id}] 客户端已连接")
    while true {
        var data = await client.arecv(1024)  // 异步接收，不阻塞事件循环
        if data == null { break }
        client.send("Echo: " + data)
        if data == "DISCONNECT" { client.close() return }
    }
    client.close()
}

async func echo_server(int port) {
    var server = sockets.listen("127.0.0.1", port)
    if server == null { return }
    var n = 0
    while true {
        var client = await server.aaccept()  // 异步等待连接
        if client == null { break }
        n = n + 1
        handle_client(client, n)  // 派生独立协程处理
    }
    server.close()
}

main() {
    echo_server(8080)
    asyncs.run()  // 无保活协程，事件循环自动保持活跃
}
```

> `arecv()` / `aaccept()` 返回 Future，在 `await` 期间让出执行权给其他协程，实现真正的并发。详见 [module_sockets.md](module_sockets.md)。

### 嵌套异步调用

async 函数中调用另一个 async 函数并 `await`，中间帧的局部变量在协程挂起/恢复时完整保持：

```leno
import asyncs

async func inner(int n):int {
    await asyncs.sleep(100)
    return n * 2
}

async func outer() {
    print("outer 开始")
    var local_var = 999           // outer 的局部变量
    var a = await inner(5)        // 协程挂起，outer 的帧被保存
    print($"inner(5) = {a}")
    var b = await inner(10)
    print($"inner(10) = {b}")
    print($"local_var = {local_var}")  // 999 — 恢复后保持
    print($"总和: {a + b}")
}

main() {
    outer()
    asyncs.run()
}
```

更深层的嵌套也完全支持——async → 普通 → async 的调用链中，每一层普通函数的局部变量都会在 `await` 挂起时被保存：

```leno
async func deep_async(int n): int {
    await asyncs.sleep(5)
    return n + 1
}

func middle(int n): var {
    var mid_local = n * 10        // 普通函数的局部变量
    return deep_async(mid_local)  // 返回 Future
}

async func top(int n): int {
    var future = middle(n)        // 得到 Future
    var result = await future     // 挂起时，top 的帧被保存
    return result                  // 恢复后继续
}
```

### 普通函数调用 async 函数

普通函数调用 async 函数时返回 `Future` 对象，不能使用 `await`。让 async 函数来负责 `await`：

```leno
async func worker(int v): int {
    await asyncs.sleep(10)
    return v * 5
}

func make_future(int x) {
    return worker(x)    // 返回 Future，不是 int
}

async func caller(int x): int {
    var f = make_future(x)   // 普通函数调用，得到 Future
    return await f            // 在 async 函数中 await
}
```

> **⚠️ `await` 只能在 `async` 函数中使用**
>
```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
func normal() {
var result = await some_async()   // ❌ 编译错误
}
```

### async 函数返回另一个 async 调用

async 函数直接 `return` 另一个 async 函数调用时，返回的是**嵌套 Future**，需要两次 `await`：

```leno
async func inner_async(int v): int {
    await asyncs.sleep(5)
    return v + 100
}

async func wrap(): var {
    return inner_async(42)    // 不 await，直接返回 Future
}

async func test() {
    var f = wrap()             // Future（结果也是 Future）
    var inner_f = await f      // 第一次 await：得到 inner 的 Future
    var result = await inner_f // 第二次 await：得到 142
    print(result)               // 142
}
```

如果不希望嵌套，使用 `return await inner_async(42)` 即可一步返回值。

### 并发与结果收集

```leno
import asyncs

async func task(string name, int ms) {
    await asyncs.sleep(ms)
    print($"任务 {name} 完成")
}

async func main_async() {
    // 同时启动三个任务（并发）
    var f1 = task("A", 1000)
    var f2 = task("B", 500)
    var f3 = task("C", 1500)
    
    await f1
    await f2
    await f3
    
    // 收集结果
    var results = asyncs.all([f1, f2, f3])
}

main() {
    main_async()
    asyncs.run()    // 总耗时约 1.5 秒（最慢的任务），而非 3 秒
}
```

### 超时控制

```leno
import asyncs

async func slow_task():string {
    await asyncs.sleep(5000)
    return "完成"
}

async func test() {
    var result = await asyncs.timeout(slow_task(), 1000)
    if result is null {
        print("超时了！")
    } else {
        print(result)
    }
}
```

### 异常处理

async 函数中抛出的异常通过 Future 传播，在 `await` 处重新抛出，可用 `try-catch` 捕获：

```leno
import asyncs

async func risky():string {
    await asyncs.sleep(100)
    throw "出错了"
}

async func safe_catch() {
    try {
        var result = await risky()
        print($"成功: {result}")
    } catch e {
        print($"捕获异常: {e}")    // 捕获异常: 出错了
    }
}

main() {
    safe_catch()
    asyncs.run()
}
```

### asyncs 模块 API

| 函数 | 说明 | 示例 |
|------|------|------|
| `asyncs.sleep(ms)` | 暂停指定毫秒 | `await asyncs.sleep(1000)` |
| `asyncs.run()` | 启动事件循环 | `asyncs.run()` |
| `asyncs.all([f1,f2])` | 收集已完成 Future 的结果 | `asyncs.all([f1, f2])` |
| `asyncs.timeout(f, ms)` | 超时等待 | `await asyncs.timeout(f, 500)` |
| `asyncs.yield()` | 主动让出执行权 | `await asyncs.yield()` |

> **⚠️ 必须调用** **`asyncs.run()`** **启动事件循环**
>
```leno
import asyncs
async func task() {
await asyncs.sleep(100)
print("完成")
}

main() {
task()
asyncs.run()    // 必须调用，否则异步任务不会执行
}
```

***


## cstruct、union 与 Ptr（原生内存）

Leno 有两套“结构体”，用途不同：

| | `struct`（第 7 章）| `cstruct` / `union`（本章）|
|---|---|---|
| 内存 | GC 管理，字段是 Leno 值 | **裸 C 内存**，按 C 布局逐字节排布 |
| 用途 | 应用数据建模 | 和 C 交换数据（结构体指针、顶点缓冲、API 输出参数）|
| 能否跨线程 | 可以（深克隆）| **不可以**（见文末）|
| 释放 | 自动 | **手动** `free()` / `free_all()` |

判断标准很简单：**要传指针给 C，就用 cstruct；纯 Leno 逻辑一律用 struct。**

### 定义与分配

```leno
cstruct V3 {
    f32 x
    f32 y
    f32 z
}

main() {
    var v = V3.malloc()        // 拥有这块内存（calloc 零初始化）
    v.x = 1.0
    v.y = 2.0
    v.z = 3.0

    print(V3.size())           // 12   —— 编译期常量
    print(V3.offset_of("y"))   // 4
    print(v.x)                 // 1.0

    v.free()                   // 必须手动释放
}
```

批量分配用 `malloc_array(n)`，它返回一个**数组对象**（不是单个实例）：

```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
main() {
    var vs = V3.malloc_array(3)
    vs[0].x = 1.0
    vs[1].x = 2.0
    vs[2].x = 3.0
    print(vs.len())            // 3
    print(vs[1].x)             // 2.0
    vs.free_all()              // 一次释放整块
}
```

### 字段类型

| 类别 | 写法 |
|---|---|
| 整数 | `i8` `u8` `i16` `u16` `i32` `u32` `i64` `u64`（`c_int`/`c_long`/`c_size` 等 C 别名也可用）|
| 浮点 | `f32` `f64` |
| 指针 | `Ptr`（`void*`）、`Ptr[V3]`、`Ptr[Ptr[u8]]`（`char**`）|
| 嵌套 | 另一个 `cstruct` / `union` |
| 数组字段 | `u8 data[16]`、`V3 cols[4]` |

⚠ 字段**必须是 C 布局类型** —— 写 `int x` / `float y` 会报错（那是 Leno 类型），要用 `i32` / `f32`。

### 数组字段与嵌套

```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
cstruct Line {
    V3 a
    V3 b
    u8 color[4]
}

main() {
    var ln = Line.malloc()
    ln.a.x = 1.0
    ln.b.y = 2.0
    ln.color[0] = 255

    print(ln.color.len())      // 4 —— 数组字段的长度是**编译期常量**
    var i = 2
    ln.color[i] = 128          // 动态下标也可以
    ln.free()
}
```

数组字段还可以整块取出来用：`var c = ln.color; c[1]`（视图，直接指向原内存）。

### packed / align(N)

```leno
packed cstruct Packed { u8 a  i32 b }   // 无 padding：size = 5
cstruct Normal { u8 a  i32 b }          // 有 padding：size = 8
align(16) cstruct Aligned { i32 v }     // 强制 16 字节对齐：size = 16
```

对齐/打包影响 `size()` 与 `offset_of()`，也影响能否和 C 的头文件对上 —— **按 C 端的定义抄**。

### 自省：size / offset_of / alignment / to_ptr

| 写法 | 含义 |
|---|---|
| `V3.size()` | 结构体大小（字节）|
| `V3.alignment()` | 对齐要求 |
| `V3.offset_of("y")` | 字段偏移（字段名是字符串）|
| `v.to_ptr()` | 拿到指向这块内存的 `Ptr`（**带大小**，见下文越界检查）|

### `Ptr[T]`：带元素类型的 C 指针

`Ptr` 就是 C 的 `void*`；`Ptr[T]` 额外记了“元素类型”，于是 `p[i]` 能按下标走：

| C | Leno |
|---|---|
| `char` | `u8` |
| `char*` | `Ptr[u8]` |
| `char**` / `char* argv[]` | `Ptr[Ptr[u8]]` |
| `struct V3*` | `Ptr[V3]` |
| `struct V3**` | `Ptr[Ptr[V3]]` |
| `void*` | `Ptr` |

`Ptr[cstruct]` **可以直接解引用**成实例视图（等价于 C 的 `p->x` 写成 `p[0].x`）：

```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
import ffi
main() {
    Ptr[V3] p = ffi.malloc(V3.size() * 2)

    p[0].x = 7.0               // 写第一个元素
    p[1].y = 8.0               // 写第二个元素（偏移按 V3 大小自动算）
    print(p[0].x)              // 7.0

    p[2].x = 1.0               // ✗ 越界 —— 抛异常（不是静默写坏内存）
    ffi.free(p)
}
```

`char**`（argv、`getline(char**, size_t*)` 这类出参）用 `Ptr[Ptr[u8]]`：

```leno
import ffi
main() {
    Ptr[Ptr[u8]] argv = ffi.malloc(8 * 2)
    Ptr[u8] s0 = ffi.malloc(4)
    ffi.write_string(s0, 0, "hi")     // 连 '\0' 一起写
    argv[0] = s0

    print(ffi.read_string(argv[0], 0))   // hi
    var auto = argv[0]                   // 元素类型会自动往下传
    print(auto[0])                       // 104（'h'）

    ffi.free(s0)
    ffi.free(argv)
}
```

### 越界检查与 `ffi.bind_size`

规则一句话：**只要指针知道自己的大小（`size > 0`），越界就报错；`size == 0` 才当裸指针。**

⚠ 判据是 **`size > 0`**，**不是**"是不是 `ffi.malloc` 拥有的内存" —— `cstruct.to_ptr()`
拿到的是**非拥有**指针，但它知道自己多大，所以照样会查（早期版本只看 owned，
导致 `Ptr[V3] p = arr.to_ptr(); p[999].x` 越界读没人管）。

| 指针来源 | size | `p[i]` 越界 |
|---|---|---|
| `ffi.malloc(n)` | n | 抛异常 |
| `cstruct.to_ptr()` / `malloc_array().to_ptr()` | 实例大小 / 数组总字节 | 抛异常（**非拥有也查**）|
| C 函数返回的指针 | 0（未知）| **不检查**（裸指针语义）|
| `ffi.bind_size(p, n)` 之后 | n | 抛异常 |

C 侧返回的指针如果调用方知道大小，用 `ffi.bind_size` 挂上去：

```text
// 【演示错误】故意越界写，会抛「内存访问越界」，程序以非 0 退出。
import ffi
main() {
    Ptr[u8] raw = ffi.malloc(64)
    ffi.bind_size(raw, 16)         // 只允许前 16 字节
    raw[15] = 1                    // ✅
    raw[20] = 1                    // ✗ 抛「内存访问越界」
    ffi.free(raw)
}
```

`ffi.bind_size` 的三个细节：

- **返回同一个指针对象**（`Ptr[u8] q = ffi.bind_size(p, 64)` 之后 `p` 也生效），可链式用；
- 传 **0** 表示"大小未知"⇒ 退回裸指针语义；传负数直接报错；
- 它只影响**检查口径**，不影响 `ffi.free` 释放多少（释放仍按真实分配大小，尾部哨兵也按它校验）。

### clib 传结构体：裸 cstruct 名 = **指针**

`clib` 里写 cstruct 名，语义是**传指针**（不是 C 的按值传结构体）：

```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
cstruct POINT { i32 x ; i32 y }

// ⚠ 这种写法会被当作 Ptr[POINT]（编译器给一条警告，提示你确认语义）
clib user32_a {
    i32 GetCursorPos(POINT lpPoint)
}

// ✅ 推荐：显式写清楚"传指针"
clib user32_b {
    i32 GetCursorPos(Ptr[POINT] lpPoint)
}
```

这个偏差在照抄 C 头文件时很危险（`void f(SDL_Rect r)` 在 C 里是**按值**，
而这里会被当成传指针、C 侧收到的就是垃圾）—— 所以编译器对裸写法给**警告**。

调用时 cstruct 实例会自动取地址：

```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
import ffi
main() {
    user32_b lib = ffi.load("user32.dll")
    var pt = POINT.malloc()
    lib.GetCursorPos(pt)           // 实例 → 指针，自动转换
    print(pt.x)
    pt.free()
    ffi.free(lib)
}
```

### `union`（联合体）

所有字段**共享同一块内存**（偏移都是 0），总大小 = 最大字段。最典型的用法是类型双关：

```leno
union Num {
    i32 i
    f32 f
    u8 bytes[4]
}

main() {
    var n = Num.malloc()
    print(Num.size())        // 4
    print(Num.offset_of("f"))// 0（三个字段偏移都是 0）

    n.i = 1065353216         // 0x3F800000
    print(n.f)               // 1.0  ← 同一块内存，按 float 读

    n.bytes[0] = 65
    print(n.bytes[0])        // 65（与 i 的低字节是同一个字节）
    n.free()
}
```

`union` 和 cstruct 用法完全一致（`malloc` / `malloc_array` / 嵌套进 cstruct / `to_ptr`），
限制：**不能含位域**（各编译器对 union 位域布局不一致，编译器会直接报错）。

### 位域（bitfield）

```leno
cstruct Flags {
    u32 visible  : 1
    u32 selected : 2
    u32 depth    : 5
}

main() {
    var f = Flags.malloc()
    f.visible = 1            // 1 位：0/1
    f.selected = 3           // 2 位：0..3
    f.depth = 17             // 5 位：0..31
    print(f.depth)           // 17
    print(Flags.size())      // 4（三个位域挤在一个 u32 里）
    f.free()
}
```

规则：
- 宽度必须 ≤ 声明类型的位数；写超宽按位截断（`f.selected = 7` 读回 3）；
- 同类型、能塞进当前存储单元 ⇒ 从低位往高位接着排；类型变了/塞不下 ⇒ 开新单元；
- 有符号类型会做符号扩展（`i32 s : 4` 写 -8 读回 -8）；
- 布局按**小端**实现，大端平台上编译期直接报错（不会给你一个静默读反的程序），
  报错文案是「位域按**小端**实现，大端平台上位序会反（值静默读错）—— 请改用位掩码手写」；
- 宽度必须写成**整数字面量**（`u32 a : 3`），不能是表达式；位域**不能是数组**；
- 位域**不能进 `union`**（C 的各编译器对 union 位域布局不一致 ⇒ 直接报错，不给"可能对"的布局）。

### 常见坑

| 坑 | 现象 | 正确做法 |
|---|---|---|
| free 后继续用 | 抛「cstruct 数据已释放」 | 释放后置 `null`，视图也一并作废 |
| 视图逃逸 | `var e = a[0]` 之后 `a.free_all()` ⇒ `e.x` 抛异常 | 别在 free 后还持有视图 |
| `a[i] = 另一个实例` | 抛「不能整体赋值元素」 | 写字段：`a[i].x = ...` |
| 空数组 | `malloc_array(0)` 得到 0 元素（`len() == 0`）| 循环上界用 `len()` |
| 跨线程传实例 | 编译期/运行期报「不能跨线程传递此类型」| 见下节 |

### 跨线程

**cstruct / Ptr 不能跨线程传递** —— 它们是裸内存，没有安全的深克隆语义：

| 通道 | 行为 |
|---|---|
| `threads.start(f, cstruct实例)` | **编译期**报错 |
| `ch.send(cstruct / Ptr)` | **运行期**抛异常（且不会留下脏数据）|
| 嵌在 `struct` / `Array` 里传 | 运行期抛异常（会指出是哪个字段/元素）|

正确做法：线程各自 `malloc` 自己的缓冲，**传数据不传实例**：

```text
// 【续上例】本块接在上一个代码块后面写，用到了上文定义的类型，
// 单独编译会报"未定义的类型/变量"，这是预期结果。
func worker(any ch) {
    var v = V3.malloc()
    v.x = 1.0
    if ch is Channel {
        ch.send(v.x)          // ✅ 传标量
    }
    v.free()
}
```

⚠ 一个例外要注意：**全局变量里的 `Ptr` / cstruct 是共享的**（同一进程地址空间，线程写、
主线程立刻可见）—— 多线程写同一块内存就是数据竞争，需要自己保证“一块内存只有一个线程写”。

***


## FFI 外部函数接口

FFI（Foreign Function Interface）允许 Leno 直接调用 C 语言库函数，实现底层操作。

### 基本用法

```leno
import ffi

main() {
    // 分配内存
    var ptr = ffi.malloc(100)
    print("分配地址: " + ptr)
    
    // 释放内存
    ffi.free(ptr)
    print("内存已释放")
}
```

### clib 声明式调用（推荐）

除了 `ffi.call()` 动态调用，Leno 还支持 `clib` 声明式调用，编译期类型检查，零摩擦参数转换：

```leno
import ffi

// 声明 C 库函数签名
clib kernel32 {
    i32 GetTickCount()
    void Sleep(i32 ms)
}

main() {
    kernel32 lib = ffi.load("kernel32.dll")
    
    // 直接调用，i32 返回值自动转为 int
    int tick = lib.GetTickCount()
    print("运行时间: " + tick + "ms")
    
    lib.Sleep(1000)  // void 返回
    ffi.free(lib)
}
```

### str8 返回值：C 字符串自动转换

clib 声明的 `str8` 返回类型会将 C `char*` 自动深拷贝为 Leno `string`：

```leno
import ffi

clib msvcrt {
    str8 strerror(i32 errnum)
    i32 strlen(str8 s)
}

main() {
    msvcrt lib = ffi.load("msvcrt.dll")

    // str8 → string，自动转换
    string msg = lib.strerror(2)  // "No such file or directory"
    print("strerror(2): " + msg)

    // str8 参数：Leno string 自动转为 C char*
    int len = lib.strlen("hello")
    print("strlen: " + len)  // 5

    ffi.free(lib)
}
```

> **⚠️ str8 返回值内存泄漏**
>
> `str8` 返回类型会将 C `char*` **深拷贝**为 Leno `string`，但**原始 C 内存不会被自动释放**。
> FFI 层无法知道 C 函数用哪个分配器分配的内存（`free`? `curl_free`? `LocalFree`?）。
>
> - ✅ **不需要释放**的 C 字符串（如 `strerror`、`GetCommandLineA`、`SDL_GetError` 等返回静态缓冲区的函数）——直接用 `str8` 即可
> - ❌ **需要释放**的 C 字符串（如 `curl_easy_escape` 等返回动态分配内存的函数）——改用三步走：
>
```leno
Ptr ptr = ffi.call_ptr(lib, "curl_easy_escape", handle, url, 0)
string result = ffi.read_string(ptr, 0)
ffi.call_void(lib, "curl_free", ptr)  // 手动释放 C 内存
```

### 内存操作

```leno
import ffi

main() {
    // 分配内存
    var ptr = ffi.malloc(1024)
    
    // 写入数据（⚠ write_* / read_* 都带 **offset** 参数 ⇒ 旧写法 write_int(ptr, 42) 已不适用）
    ffi.write_int(ptr, 0, 42)
    ffi.write_float(ptr, 8, 3.14)
    
    // 读取数据
    var int_val = ffi.read_int(ptr, 0)
    var float_val = ffi.read_float(ptr, 8)
    
    print(int_val)      // 42
    print(float_val)    // 3.14
    
    // 释放内存
    ffi.free(ptr)
}
```

### 批量读写该用谁：`Ptr[T]` 下标 vs `ffi.write_*`

两者语义相同（`p[i]` 等价 `ffi.read_at(p, i)` / `ffi.write_at(p, i, v)`），但**成本不同**：

| 写法 | 每次开销（实测，2026-11-12）| 说明 |
|---|---|---|
| `ffi.write_float(p, off, x)` | ~11.6 ns | 普通模块函数调用（按字节偏移）|
| `p[i] = x`（`Ptr[f32]`）| ~9.6 ns（4 连写）/ ~11.2 ns（单次）| **内联路径**：元素宽度编译期已知 ⇒ VM 直接读写内存 |
| `a[i].字段 = x`（`cstruct` 数组）| ~5 ns | 融合指令 `OP_CSTRUCT_ARR_SETF`，最快 |

结论：

- **按元素下标**访问（`p[i]`）用 `Ptr[T]` 下标，别用 `ffi.write_*(p, i * 4, …)` 自己算字节偏移；
- **写结构体字段**用 cstruct 数组（`verts[i].x = …`），它走融合指令，比裸指针下标更快；
- `ffi.write_*` / `read_*` 留给"**固定字节偏移**"的场景（协议头、逐字节打包）。

```leno
// ✅ 推荐：元素语义
Ptr[f32] buf = ffi.malloc(1024 * 4)
buf[0] = 1.0
buf[3] = 4.0

// ⚠ 不必要：和上面等价，但要自己算字节偏移、还多一次函数调用
ffi.write_float(buf, 0, 1.0)
ffi.write_float(buf, 12, 4.0)
```

> LenoSDL3 的批处理缓冲就是按这条改的：`fillRect` 从 117 ns 降到 92 ns（-21%），
> 文字批处理 512 条一轮从 394 µs 降到 364 µs。

### 加载动态库和调用函数

```leno
import ffi

main() {
    // 加载动态库
    var lib = ffi.load("kernel32.dll")
    
    // 直接调用函数（传入库句柄、函数名和参数）
    var tick = ffi.call(lib, "GetTickCount")
    print($"系统运行时间: {tick}ms")
    
    // 释放库
    ffi.free(lib)
}
```

### 带参数的函数调用

```leno
import ffi

main() {
    var lib = ffi.load("kernel32.dll")
    
    // 分配缓冲区
    Ptr buf = ffi.malloc(256)
    
    // 调用函数并传递参数
    // ffi.call(库, 函数名, 参数1, 参数2, ...)
    var result = ffi.call(lib, "GetModuleFileNameW", ffi.nullptr(), buf, 256)
    
    // 读取结果
    string path = ffi.utf16_to_utf8(buf)
    print("当前程序路径: " + path)
    
    ffi.free(buf)
    ffi.free(lib)
}
```

### 完整 FFI API 参考

| 函数                                  | 说明             | 示例                                  |
| ----------------------------------- | -------------- | ----------------------------------- |
| `ffi.load(name)`                    | 加载动态库          | `ffi.load("kernel32.dll")`          |
| `ffi.free(lib)`                     | 释放动态库          | `ffi.free(lib)`                     |
| `ffi.call(lib, name, ...)`          | 调用函数           | `ffi.call(lib, "Func", arg1, arg2)` |
| `ffi.call_int(lib, name, ...)`       | 调用函数（返回 int）   | `ffi.call_int(lib, "GetTickCount")` |
| `ffi.call_double(lib, name, ...)`    | 调用函数（返回 float） | `ffi.call_double(lib, "pow", 2.0, 10.0)` |
| `ffi.call_ptr(lib, name, ...)`        | 调用函数（返回指针）     | `ffi.call_ptr(lib, "curl_easy_escape", h, url, 0)` |
| `ffi.call_void(lib, name, ...)`       | 调用函数（无返回值）    | `ffi.call_void(lib, "curl_free", ptr)` |
| `ffi.call_bool(lib, name, ...)`       | 调用函数（返回 bool）  | `ffi.call_bool(lib, "IsDebuggerPresent")` |
| `ffi.read_string(ptr, offset)`        | 读取 C 字符串       | `ffi.read_string(ptr, 0)`           |
| `ffi.read_string_n(ptr, offset, n)`   | 读取定长 C 字符串     | `ffi.read_string_n(ptr, 0, 100)`     |
| `ffi.malloc(size)`                  | 分配内存           | `ffi.malloc(1024)`                  |
| `ffi.free(ptr)`                     | 释放内存           | `ffi.free(ptr)`                     |
| `ffi.nullptr()`                     | 空指针            | `ffi.nullptr()`                     |
| `ffi.ptr_from_int(n)`               | 整数转指针          | `ffi.ptr_from_int(0x80000000)`      |
| `ffi.is_ptr(val)`                   | 判断是否为指针        | `ffi.is_ptr(x)`                     |
| `ffi.sizeof(ptr)`                   | 获取指针大小         | `ffi.sizeof(ptr)`                   |
| `ffi.assert_size(ptr, min)`         | 断言缓冲区 ≥ min 字节  | `ffi.assert_size(buf, 8192)`        |
| `ffi.offset(ptr, n)`                | 指针偏移           | `ffi.offset(ptr, 8)`                |
| `ffi.read_int(ptr, offset)`         | 读取 int         | `ffi.read_int(ptr, 0)`              |
| `ffi.read_int64(ptr, offset)`       | 读取 int64       | `ffi.read_int64(ptr, 0)`            |
| `ffi.read_float(ptr, offset)`       | 读取 float       | `ffi.read_float(ptr, 0)`            |
| `ffi.read_ptr(ptr, offset)`         | 读取指针           | `ffi.read_ptr(ptr, 0)`              |
| `ffi.read_byte(ptr, offset)`        | 读取字节           | `ffi.read_byte(ptr, 0)`             |
| `ffi.write_int(ptr, offset, val)`   | 写入 int         | `ffi.write_int(ptr, 0, 42)`         |
| `ffi.write_int64(ptr, offset, val)` | 写入 int64       | `ffi.write_int64(ptr, 0, 100)`      |
| `ffi.write_float(ptr, offset, val)` | 写入 float       | `ffi.write_float(ptr, 0, 3.14)`     |
| `ffi.write_byte(ptr, offset, val)`  | 写入字节           | `ffi.write_byte(ptr, 0, 0xFF)`      |
| `ffi.memcpy(dst, src, size)`        | 内存拷贝           | `ffi.memcpy(dst, src, 100)`         |
| `ffi.utf8_to_utf16(str)`            | UTF-8 转 UTF-16 | `ffi.utf8_to_utf16("中文")`           |
| `ffi.utf16_to_utf8(ptr)`            | UTF-16 转 UTF-8 | `ffi.utf16_to_utf8(ptr)`            |
| `ffi.callback(func, cfunc_name)`    | 创建 FFI 回调 | `ffi.callback(my_func, Compare)` |
| `ffi.pump_callbacks()`              | 手动泵送跨线程回调 | `ffi.pump_callbacks()` |

> **⚠️ 注意：FFI 是底层操作，使用不当可能导致程序崩溃**
>
> - 确保分配的内存正确释放，避免内存泄漏
> - **GC 兜底**：FFI 资源（`ffi.malloc`/`ffi.load`/`ffi.callback`）由 GC 自动追踪。忘记 `ffi.free()` 时，对象不再被引用后 GC 会自动回收底层 C 内存/句柄/回调，不会泄漏。但 GC 回收时机不确定，推荐显式 `ffi.free()` 精确控制生命周期
> - **缓冲区大小**：`ffi.malloc(4096)` 不够存 1024 帧×2通道×4字节(f32)=8192 字节。用 `ffi.assert_size(buf, bytes)` 提前验证
> - Leno `write_*`/`memset`/`memcpy` 已内置边界检查，`ffi.free` 有哨兵检测 — 溢出报错而非崩溃
> - 调用外部函数时注意参数类型匹配
> - Windows API 通常使用 UTF-16，需要 `utf8_to_utf16` 转换
> - **str8 返回值不自动释放 C 内存**：`str8` 返回类型会深拷贝 C `char*` 为 Leno `string`，但原始 C 内存不释放。对于需要释放的函数（如 `curl_easy_escape`），用 `call_ptr` + `read_string` + 手动释放

### FFI 回调函数

FFI 回调允许将 Leno 函数作为函数指针传递给 C 代码。使用 `cfunc` 声明回调签名，再用 `ffi.callback()` 创建：

```leno
import ffi

// 声明 C 侧回调签名
cfunc Compare(Ptr a, Ptr b): i32

// Leno 侧实现
func my_compare(Ptr a, Ptr b): int {
    int va = ffi.read_int(a, 0)
    int vb = ffi.read_int(b, 0)
    return va - vb
}

main() {
    var cb = ffi.callback(my_compare, Compare)  // 创建回调
    // 将 cb 传给需要函数指针的 C 函数...
    // ⚠ 释放回调用 free_callback：ffi.callback 造的是 trampoline，
    //   ffi.free 对它**无效**（不会报错，但槽位一直占着 ⇒ 反复创建会耗尽 1024 个上限）
    ffi.free_callback(cb)
}
```

> **跨线程回调**：某些 C 库（如 SDL3 文件对话框）会在独立工作线程触发回调。Leno FFI 已自动处理——每次 clib 调用返回后会自动泵送跨线程回调，无需手动处理。详见《FFI使用指南》7.4 节。

### cstruct 跨模块使用

`cstruct` 定义可以通过模块导出，在其他模块中使用 `use` 导入或通过模块路径直接访问。

**方式一：use 导入后直接使用类型名**

```leno
// cs_def.leno - 定义并导出 cstruct
import ffi

export cstruct DataBuffer {
    u32 size
    u32 capacity
    Ptr data
}

export func createBuffer(u32 cap): DataBuffer {
    var buf = DataBuffer.malloc()
    buf.size = 0
    buf.capacity = cap
    buf.data = ffi.malloc(cap)
    return buf
}
```

```leno
// main.leno - use 导入后直接使用
import "cs_def.leno" as cs
import ffi
use cs.DataBuffer

main() {
    // ✅ 直接使用 DataBuffer 类型名
    var buf = DataBuffer.malloc()
    buf.size = 10
    buf.capacity = 100
    buf.data = ffi.malloc(100)
    print("size=" + buf.size)
    ffi.free(buf.data)
    buf.free()
    
    // ✅ 或调用模块工厂函数
    var buf2 = cs.createBuffer(256)
    print("capacity=" + buf2.capacity)
    ffi.free(buf2.data)
    buf2.free()
}
```

**方式二：通过模块路径直接访问**

```leno
// main.leno - 不用 use，通过模块路径
import "cs_def.leno" as cs

main() {
    // ✅ 通过模块路径创建实例
    var buf = cs.DataBuffer.malloc()
    buf.size = 20
    print("size=" + buf.size)
    buf.free()
}
```

**cstruct 作为函数返回类型**

`use` 导入的 cstruct 可以作为 `export func` 的返回类型，调用方能正确推断：

```leno
// wrapper.leno - 中间层
import "cs_def.leno" as cs
use cs.DataBuffer

export func newBuffer(u32 cap): DataBuffer {
    return cs.createBuffer(cap)
}
```

```leno
// main.leno - 调用方正确推断类型
import "wrapper.leno" as w
import ffi

main() {
    var buf = w.newBuffer(512)   // buf 被推断为 DataBuffer
    print("capacity=" + buf.capacity)  // ✅ 可直接访问字段
    ffi.free(buf.data)
    buf.free()
}
```

> **⚠️ 注意**：cstruct 字段值是 C 类型（`u32`、`i32`、`f64` 等），参与 Leno 运算时会自动转换为 `int`/`float`，无需手动转换。

### cstruct 线程支持

cstruct 定义可以在多线程环境中安全使用。由于 cstruct 定义是**编译时确定的只读类型元数据**，多个线程可以共享这些定义而不会产生竞争条件。

**在线程中使用 cstruct：**

```leno
import ffi
import threads

cstruct TEST_STRUCT {
    u32 field1
    u32 field2
}

// 在线程中使用 cstruct（⚠ `any` 形参要先 `is Channel` 收窄）
func thread_worker(any ch) {
    if ch is Channel {
        try {
            var s = TEST_STRUCT.malloc()
            s.field1 = 100
            s.field2 = 200
            ch.send({type: "ok", f1: s.field1, f2: s.field2})
            s.free()
        } catch e {
            ch.send({type: "error", msg: e})
        }
    }
}

main() {
    var ch = threads.channel(1)
    var t = threads.start(thread_worker, ch)
    var result = ch.receive()
    if result is Dict {     // ⚠ receive() 返回 any ⇒ 也要收窄后才能取字段
        print("field1=" + result.f1 + ", field2=" + result.f2)
    }
    t.join()
}
```

**线程安全说明：**

| 特性 | 说明 |
|------|------|
| cstruct 定义 | 线程安全，只读共享 |
| cstruct 实例 | 每个线程独立，不共享 |
| `malloc()`/`free()` | 每个线程独立管理自己的实例 |
| `from_ptr()` | 可以安全使用，但只在当前线程有效 |

**注意事项：**

1. **不要在线程间传递 cstruct 实例**：实例不能跨线程共享，每个线程应独立 `malloc()`
   —— 现在编译器/运行期会**主动拦住**：`threads.start(f, 实例)` 是**编译期**报错，
   `ch.send(实例)` 是**运行期**抛异常（嵌在 struct / Array 里传也会被拦，并指出是哪个字段/元素）
2. **FFI 资源独立管理**：每个线程加载的 DLL、分配的内存都是独立的
3. **通过 Channel 传递数据**：使用基本类型（int、float、string 等）或 Dict/Array 在线程间传递数据
4. **全局变量里的 `Ptr` / cstruct 是共享的例外**：同一进程地址空间，线程写、主线程立刻可见
   ⇒ 多线程写同一块内存就是数据竞争，必须自己保证“一块内存只有一个线程写”
   （或只读共享、结果走 Channel 传纯数据）

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
// ✅ 正确：每个线程独立使用 cstruct
func worker(any ch) {
    var s = TEST_STRUCT.malloc()  // 子线程独立分配
    s.field1 = 123
    ch.send(s.field1)  // 发送数据，不是实例
    s.free()
}

// ❌ 错误：不要尝试共享实例
func bad_worker(any s, any ch) {
    s.field1 = 123  // 不要传递实例到线程
}
```

***


## 自举：Leno 测试自己的代码

Leno 可以用自己写的测试运行器来跑测试——"吃自己的狗粮"：

```leno
// assert/run_tests.leno — Leno 写的测试运行器
import dirs
import strings

func get_arg(int idx, string fallback):string {     // ⚠ 要写返回类型：否则推断成 any ⇒ 传给 dirs.listdir 会报类型错
    var args = _args()
    if idx < args.len() { return args[idx] }
    return fallback
}

main() {
    var leno = get_arg(0, "build\\leno.exe")
    var dir  = get_arg(1, "assert")
    
    int passed = 0
    int failed = 0
    
    var entries = dirs.listdir(dir)
    for entries to entry {
        if entry.starts_with("test_") and entry.ends_with(".leno") {
            var result = _exec(leno + " " + dir + "\\" + entry + " 2>&1")
            if result[1] == 0 {
                print("  [PASS] " + entry)
                passed = passed + 1
            } else {
                print("  [FAIL] " + entry)
                failed = failed + 1
            }
        }
    }
    
    print("Results: " + passed + " passed, " + failed + " failed")
}
```

运行：`leno assert\run_tests.leno build\leno.exe assert`

> **💡 用到的能力**：`dirs` 目录遍历、`strings` 字符串过滤、`_exec()` 执行外部命令、`_args()` 命令行参数

> **⚠️ Windows `_exec` 注意事项**：路径中使用引号 `\"...\"` 可能导致 `_popen` 返回错误，建议直接拼接无空格路径：`_exec(leno + " " + test)` 而非 `_exec("\"" + leno + "\"")`

***


## 高级特性

### 并行赋值

```leno
main() {
    // 基本交换
    var a = 1
    var b = 2
    a, b = b, a
    print($"a={a}, b={b}")    // a=2, b=1

    // 多变量赋值
    var m, n = 100, 200

    // 表达式计算
    var p = 5, q = 3
    p, q = p + q, p - q
    print($"p={p}, q={q}")    // p=8, q=2

    // 数组元素交换
    var arr = [10, 20, 30]
    arr[0], arr[1] = arr[1], arr[0]
    print(arr)                   // [20, 10, 30]
}
```

> **⚠️ 注意：左右两边数量必须相等**
>
```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
a, b = 1, 2, 3    // ❌ 报错：数量不匹配
a, b, c = 1, 2    // ❌ 报错：数量不匹配
```

**⚠️ 注意：并行赋值和 var 多变量声明是不同的语法**

```text
// 【反例】本块里的 ❌ 行是**故意写错**的，用来演示编译器怎么报错；
// 整块编译不过正是本节要讲的内容。
var a = 10, b = 20     // 多变量声明：各自独立赋值
a, b = b, a             // 并行赋值：同时交换
// var a, b = b, a      // ❌ 这是多变量声明，不是并行赋值
```

### 闭包

```leno
main() {
    // 测试1: 基本闭包
    var x = 10
    func test1() {
        print("test1: x=" + x)    // 可以访问外部变量x
    }
    test1()

    // 测试2: 嵌套函数 - 同名变量遮蔽
    var a = 1
    func outer() {
        var a = 2
        func inner() {
            print("inner: a=" + a)    // 2
        }
        inner()
        print("outer: a=" + a)        // 2
    }
    outer()
    print("main: a=" + a)             // 1

    // 测试3: 闭包修改外部变量
    func makeCounter() {
        var count = 0
        func inc() {
            count = count + 1
            return count
        }
        return inc
    }
    var c1 = makeCounter()
    var c2 = makeCounter()
    print(c1())    // 1
    print(c1())    // 2
    print(c2())    // 1（独立的计数器）
    print(c1())    // 3
}
```

***


## 运行程序

```bash
# 编译并运行（二进制名为 leno；从仓库根目录可用 build/leno）
leno program.leno

# 只做编译检查 / 编译为字节码 / 打包
leno --check program.leno
leno -c program.leno
leno -p program.leno
```

***


## 语法速查表

### 基础语法

| 功能    | 语法                                  |
| ----- | ----------------------------------- |
| 变量声明  | `var x = 10`, `int a = 10`          |
| 多变量声明 | `var a=10, b, c=1`                  |
| 并行赋值  | `a, b = b, a`                       |
| 函数定义  | `func name(int a):int { return a }` |
| 多返回值   | `func f(): [int, string] { return 1, "ok" }` |
| 默认参数  | `func add(int x, int y=10)`         |
| 前向引用  | 函数可以先调用后定义                          |
| 数组解构  | `var[int, int](a, b) = [10, 20]`     |
| 字典解构  | `var{"k": int}(a) = {"k": 42}`       |
| 多返回值解构 | `var[int, string](a, b) = func()`   |
| 自动推断解构 | `var[](a, b) = func()`  // 类型自动推断  |
| 注解（编译期） | `@optkeys(["w","h"])` 写在声明前 |

### 控制流

| 功能        | 语法                                             |
| --------- | ---------------------------------------------- |
| if 语句     | `if cond { } eif cond { } else { }`            |
| 三元表达式     | `if cond then a else b`                        |
| 类型守卫      | `if a is int { }`, `if a not is string { }`    |
| => 绑定     | `if expr is Type => var { }` — 一次性求值、绑定、类型收窄 |
| null 检查   | `if a is null { }`                             |
| for 计数循环  | `for 5 to i`, `for 0:5 to i`, `for 0:5:2 to i` |
| for 遍历数组  | `for arr to item`, `for arr to item, index`    |
| for 遍历字典  | `for dict to key`, `for dict to key, value`    |
| for 遍历字符串 | `for str to char`, `for str to char, index`（按 Unicode 字符遍历） |
| while 循环  | `while i < 10 { }`                             |
| switch    | `switch x { case v { } case is Type { } case is Point(a, b) { } default { } }` |
| switch 区间 case | `case 0:59 { }` —— 闭区间，与切片 `arr[2:8]` 同符号同口径 |
| switch 性能 | 展开成**线性比较链**（没有跳转表）。但**冷路径 / 分支 ≤ 十来个时照用** —— 可读性收益远大于这点开销；只有**热路径且 case 很多**时才值得手写分档 |

### 运算符

| 功能    | 语法                                      |
| ----- | --------------------------------------- |
| 算术运算  | `+`, `-`, `*`, `/`, `%`                 |
| 位运算   | `&`, `\|`, `^`, `~`, `<<`, `>>`, `>>>`  |
| 比较运算  | `==`, `!=`, `<`, `>`, `<=`, `>=`        |
| 逻辑运算  | `and`, `or`, `not`                      |
| 安全访问  | `expr?.field`, `expr?.method(args)`      |
| 空值合并  | `expr ?? default`                       |
| 空值合并赋值 | `lhs ??= default`（仅 lhs 为 null 时写入；右侧惰性求值） |
| 成员检查  | `x in arr`, `key in dict`, `sub in str` |
| 非成员检查 | `x not in arr`, `key not in dict`       |
| 可空类型  | `Type?` — `int?`, `string?`, `Point?` 等  |
| null 赋值 | `string s = null` ✅ 引用类型 \| `int a = null` ❌ 值类型 \| `int? a = null` ✅ 可空类型  |
| null 运算 | `null + 1` ❌ 编译错误 \| `int? a = null; a + 1` ❌（值确定为 null）\| `int? a = 5; a + 1` ⚠️ 警告 \| `if a != null { a + 1 }` ✅ |
| null 判断 | `x is null`, `x != null`, `x == null`    |
| 复合赋值  | `+=`, `-=`, `*=`, `/=`, `%=`            |
| 位复合赋值 | `&=`, `\|=`, `^=`, `<<=`, `>>=`, `>>>=` |
| 自增自减  | `++`, `--`                              |

### 数据类型

| 功能    | 语法                                            |
| ----- | --------------------------------------------- |
| int 类型 | `int` — 任意精度整数，int48 内联存储，超出自动升级为 BigInt |
| 泛型数组  | `Array[int]`, `Array[Array[int]]`             |
| 泛型字典  | `Dict[string, int]`, `Dict[int, string]`                           |
| 数组切片  | `arr[2:8]`, `arr[:5]`, `arr[3:]`, `arr[:]`（双侧省略=整段浅拷贝） |
| 字符串切片 | `s[2:8]`, `s[:5]`, `s[3:]`, `s[:]`（包含end，UTF-8字符级） |
| 数组比较  | `[1,2] == [1,2]`                              |
| 类型转换  | `_int(x)`, `_float(x)`, `_str(x)`, `_bool(x)`, `_int32(x)`, `_int64(x)`, `_uint32(x)`, `_uint64(x)`, `_uint8(x)`, `_byte(x)` |
| 安全转换  | `x as Type`（原生类型：值转换/截断；结构类型：匹配返回原值，不匹配返回 null） |
| 类型检查  | `type(x)` — int 返回 `"int"`，泛型 struct 返回 `"Box[int]"` |
| 字符串插值 | `$"Hello {name}"`（⚠️ `$` 只作用于紧跟的那个字面量，与 `+` 混用见 [易错点](Leno入门篇.md#易错点-只作用于紧跟它的字面量)） |
| 插值格式说明符 | `$"pi={x:.2f}"`、`$"{n:x}"`（2026-11-02 起，等价 `format("%.2f", x)`） |
| 原始字符串 | `@"raw string"`                               |
| 原始插值 | `$@"<div class=""x"">{y}</div>"`（`\` 原样、`""`=引号、`{}` 插值） |
| 格式化字符串 | `format("%s %d %.2f", "hi", 42, 3.14)`        |

### 结构体与枚举

| 功能       | 语法                                |
| -------- | --------------------------------- |
| 定义结构体    | `struct Point { int x, int y }`   |
| 定义泛型结构体  | `struct Box[T] { T value }`       |
| 泛型约束     | `func f[T: Comparable](T a, T b)`  |
| 多 face 实现 | `struct Key impl Comparable, Hashable { }` |
| 约束方法引用   | `return item.format`（返回绑定方法）      |
| 创建实例     | `new Point(x=10, y=20)`           |
| 创建泛型实例   | `new Box[int](value=42)`（类型参数不可省略） |
| 访问字段     | `p.x`, `p.y`                      |
| 定义方法     | `func method():type { }`          |
| 方法写到别的文件 | `extend Player { func ... }`（跨模块：`extend pl.Player { }`） |
| self 关键字 | `self.field`, `self.method()`     |
| 方法链式调用   | `outer.get().get()`               |
| 定义枚举     | `enum Color { red; green; blue }` |
| 枚举值      | `Color.red`, `Color.green`, `use m.Color` 链式导入 |

### 闭包与函数式编程

| 功能        | 语法                                                   |
| --------- | ---------------------------------------------------- |
| 函数赋值      | `var f = add`                                        |
| 函数作为参数    | `apply(x, y, operation)`                             |
| 函数作为返回值   | `return add`                                         |
| 函数存储在数组   | `[func1, func2, func3]`                              |
| 函数存储在字典   | `{"en": greet_en}`                                   |
| 匿名函数      | `var f = func() { return 42 }`                       |
| 匿名函数作为参数  | `apply(func(x) { return x * 2 }, 5)`                 |
| 匿名函数作为返回值 | `return func(x) { return x + n }`                    |
| 立即执行匿名函数  | `var r = func() { return 100 }()`                    |
| 泛型匿名函数    | `var id = func[T](T x): T { return x }`              |
| 箭头函数      | `var inc = x => x + 1` / `(int a, int b) => a * b` / `() => 42` |
| 闭包（嵌套函数）  | `func outer() { func inner() { ... } return inner }` |
| 闭包（匿名函数）  | `func outer() { return func() { ... } }`             |
| 闭包修改外部变量  | 内部函数可以修改外部函数的变量                                      |

### 异步编程

| 功能 | 语法 |
|------|------|
| 异步函数 | `async func name():type { }` |
| 等待结果 | `await asyncs.sleep(100)` |
| 启动事件循环 | `asyncs.run()` |
| 普通函数返回 Future | `func f() { return async_fn() }` |
| 嵌套 Future | `async func wrap():var { return inner() }` |
| 并发收集结果 | `asyncs.all([f1, f2, f3])` |
| 超时控制 | `await asyncs.timeout(f, 1000)` |
| 主动让出 | `await asyncs.yield()` |
| 异常捕获 | `try { await f } catch e { }` |

### cstruct / union / Ptr

| 功能 | 语法 |
|---|---|
| 定义 C 结构体 | `cstruct V3 { f32 x  f32 y  f32 z }` |
| 定义联合体 | `union Num { i32 i  f32 f }` |
| 位域 | `cstruct F { u32 visible : 1 }` |
| 分配 / 批量分配 | `V3.malloc()` / `V3.malloc_array(n)` |
| 释放 | `v.free()` / `vs.free_all()` |
| 大小 / 对齐 / 字段偏移 | `V3.size()` / `V3.alignment()` / `V3.offset_of("y")` |
| 取指针 | `v.to_ptr()`（带大小）|
| 指针下标 | `Ptr[V3] p` → `p[i].x` |
| 二级指针（`char**`）| `Ptr[Ptr[u8]]` → `ffi.read_string(p[i], 0)` |
| 挂上已知大小 | `ffi.bind_size(p, n)` |
| 越界检查口径 | **`size > 0` 就查**（`malloc` / `to_ptr` / `bind_size` 都算）；`size == 0` 不查 |
| 打包 / 对齐 | `packed cstruct` / `align(16) cstruct` |

### FFI 外部函数接口

| 功能             | 语法                                  |
| -------------- | ----------------------------------- |
| 分配内存           | `ffi.malloc(size)`                  |
| 释放内存           | `ffi.free(ptr)`                     |
| 空指针            | `ffi.nullptr()`                     |
| 整数转指针          | `ffi.ptr_from_int(n)`               |
| 判断指针           | `ffi.is_ptr(val)`                   |
| 指针大小           | `ffi.sizeof(ptr)`                   |
| 缓冲区断言         | `ffi.assert_size(ptr, min)`          |
| 挂上已知大小（越界检查）| `ffi.bind_size(ptr, n)`             |
| 指针偏移           | `ffi.offset(ptr, n)`                |
| 读取 int         | `ffi.read_int(ptr, offset)`         |
| 读取 int64       | `ffi.read_int64(ptr, offset)`       |
| 读取 float       | `ffi.read_float(ptr, offset)`       |
| 读取指针           | `ffi.read_ptr(ptr, offset)`         |
| 读取字节           | `ffi.read_byte(ptr, offset)`        |
| 写入 int         | `ffi.write_int(ptr, offset, val)`   |
| 写入 int64       | `ffi.write_int64(ptr, offset, val)` |
| 写入 float       | `ffi.write_float(ptr, offset, val)` |
| 写入字节           | `ffi.write_byte(ptr, offset, val)`  |
| 内存拷贝           | `ffi.memcpy(dst, src, size)`        |
| 加载动态库          | `ffi.load("lib.dll")`               |
| 释放库            | `ffi.free(lib)`                     |
| 调用函数           | `ffi.call(lib, "func", args...)`    |
| UTF-8 转 UTF-16 | `ffi.utf8_to_utf16(str)`            |
| UTF-16 转 UTF-8 | `ffi.utf16_to_utf8(ptr)`            |

### 模块系统

| 功能      | 语法                                                   |
| ------- | ---------------------------------------------------- |
| 导入模块    | `import io`, `import times as ti`                    |
| 文件模块    | `import "file.leno" as mod`                          |
| 相对路径    | `import "../parent.leno"`, `import "./sibling.leno"` |
| 导出变量    | `export var PI = 3.14`                               |
| 导出函数    | `export func name() { }`                             |
| 导出枚举    | `export enum Color { ... }`                          |
| 导出别名    | `export alias Size = int`, `export alias IntList = Array[int]` |
| 别名链     | `export alias B = A` — 别名引用模板内其他别名 |
| 导出 face  | `export face Shape { }` — 导出接口定义 |
| use 类型   | `use module.Point` — 导入 struct/face/enum/alias 类型到当前作用域 |
| use 链式传导 | D→C→B→A 链式传递，无需手动重导出 |
| 循环依赖    | 支持 A→B→A 相互导入                                        |
| 随机数     | `rands.ints(1,6)`, `rands.choice(arr)`               |
| 数学函数    | `maths.sqrt(x)`, `maths.sin(x)`                      |
| 文件操作    | `files.read(path)`, `files.write(path, content)`     |
| JSON 解析 | `jsons.decode(str)`, `jsons.encode(obj)`, `jsons.dig(obj, "a.b")` |
| 网络连接    | `sockets.connect(host, port)`                        |
| 目录操作    | `dirs.cwd()`, `dirs.listdir(path)`                   |
| 时间戳     | `times.ms()`                                         |

### 异常处理

| 功能 | 语法 |
|------|------|
| try-catch | `try { } catch e { }` |
| try-finally | `try { } finally { }` |
| try-catch-finally | `try { } catch e { } finally { }` |
| 抛出异常 | `throw "error"` |
| 异常对象属性 | `e.msg`, `e.file`, `e.stack` |
| 嵌套 try-catch | 内层 catch 中 `throw` 重新抛出 |

### 线程与并发

| 功能 | 语法 |
|------|------|
| 导入线程模块 | `import threads` |
| 创建线程 | `threads.start(func(){ })` |
| 线程传参 | `threads.start(func(any x){ }, x)` |
| 等待线程 | `t.join()` |
| 线程状态 | `t.state()` → `"running"` / `"done"` / `"error"` |
| 线程休眠 | `threads.sleep(ms)` |
| 创建通道 | `threads.channel(10)` |
| 无缓冲通道 | `threads.channel(0)` |
| 发送数据 | `ch.send(value)` |
| 接收数据 | `ch.receive()` |
| 非阻塞接收 | `ch.try_receive()` |
| 通道长度 | `ch.len()` |
| 关闭通道 | `ch.close()` |
| 线程异常传播 | `join()` 传播子线程异常到主线程 |
| 共享计数器 | `Atomic a = threads.atomic(0)`（**唯一**跨线程共享的可变值） |
| 原子操作 | `a.add(n)` / `a.sub(n)` / `a.load()` / `a.store(n)` / `a.swap(n)` / `a.cas(期望, 新值)` |
| 注意 | `a == 0` 是编译错误（恒 false）⇒ 写 `a.load() == 0` |

### 其他

| 功能 | 语法                      |
| -- | ----------------------- |
| 注释 | `// 单行`, `/* 多行 */`     |
| 输出 | `print(x)`, `printf(x)` |

***


## 出问题了去哪查

学到这儿语法够用了，真写起来还是会被两件事卡住：**报错看不懂**、**行为不对但没报错**。按症状查：

| 症状 | 去哪 |
|---|---|
| 报错文案看不懂 / 结果和预期不一样 | **`语言陷阱速查.md`**（按「症状 → 病因 → 怎么办」组织，最常见的坑都在里面） |
| 并发相关（线程、Channel、Atomic、取消/进度） | **`threads使用指南.md`** + **`并发选择指引.md`**（该用线程还是 async、数据怎么传） |
| 编译器崩了 / 怀疑 GC 回收了还在用的对象 | **`编译器崩溃排查手册.md`**（含 `--gc-stress` 自查方法） |
| 想不通"语言为什么这样设计" | **`语言摩擦与隐式契约清单.md`**（被否决的方案与理由都记着，含迭代协议、并发模型） |
| 常见问题（直跑 vs `.lenb`、缓存、退出码…） | **`FAQ.md`** |
| 某个模块怎么用 | 本站「模块 API 参考」里的 `module_xxx` 页 |
| 版本计划 / 已知短板 | **`待办与路线图.md`** |

### 三个常用自查命令

```bat
:: 只做语法 + 语义检查（不产出 .lenb，最快的反馈）
build\leno.exe --check 你的文件.leno

:: 打印字节码与执行阶段（怀疑"编译出来的东西不对"时用）
build\leno.exe --debug 你的文件.leno

:: 每 512 次分配强制回收一次，并校验对象图（抓"对象被提前回收"这类偶发 bug）
build\leno.exe --gc-stress=512 你的文件.leno
```

> 旗标要写在**脚本路径之前**（`--check a.leno` ✓，`a.leno --check` ✗）。
> `--gc-stress` 也能用环境变量：`set LENO_GC_STRESS=512`，对**子进程**同样生效（测试套件就是这么跑全量的）。



**注意**：本文档的示例大多能在仓库的 `examples/` 目录找到对应测试；带日期的结论均按当天的编译器实测（`build/leno --check` 通过）。
