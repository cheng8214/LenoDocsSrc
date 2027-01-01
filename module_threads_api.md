# threads 模块

线程模块提供多线程编程支持，包括线程创建、闭包捕获和通道（Channel）通信。

## 模块函数

### `threads.start(func, ...args)`

创建并启动一个新线程，执行指定的函数。

**参数:**
- `func`: 要执行的函数（闭包），支持捕获外部变量
- `...args`: 传递给函数的参数（可选）

**返回值:**
- 返回 Thread 对象

> ⚠ **入口函数的三条规则**（2026-10-07 实测矩阵 / **2026-10-12 第③条翻案**）：
>
> | 入口形态 | 结果 |
> | --- | --- |
> | ① 本文件的**具名全局函数** `threads.start(named, 21)` | ✅ |
> | ② **闭包**（无参 / 有参、有捕获 / 无捕获，四种形态） | ✅ |
> | ③ **别的 `.leno` 模块里的函数** `threads.start(mod.fetch, …)` | ✅ **2026-10-12 起可用**（TH2） |
>
> ③ 原先被硬拦，根因只有一处：协程首帧漏设 `frame->module`（`src/vm/vm.c` 的
> `vm_run_coroutine_with_vm`），而模块字节码全走 `frame->module` 寻址 ⇒ 进函数体后第一条
> 模块符号指令就报「不在模块上下文中」（症状是 `join()` 只给 `Thread error: unknown error`）。
> 补上后模块函数直接可用 ✓ ⇒ **库可以自己封装并发**（模块内 `threads.start(自己的函数)` ✓）。
> ⚠ 唯一仍然会拦的情况：该模块**此刻还没初始化**（不在入口脚本的 import 链上 ⇒ 模块的 `var`
> 全是空的）⇒ 报「入口函数所属的模块尚未初始化」。详见 `docs/threads使用指南.md`
> 的「线程入口：模块函数也能用」与 `docs/线程并发能力修复追踪.md` 的 TH2。
>
> ⚠ **实参个数会被校验**（2026-10-07 起）：`threads.start(f, a, b)` 的实参个数必须**恰好**等于
> `f` 的形参个数 —— 线程入口由 VM 直接调用，**默认参数不会被补齐**。少传 / 多传会在
> `threads.start(...)` 这一行直接报 `入口函数期望 N 个参数，实际传了 M 个`。
> （此前少传只会在 `join()` 时给出「非字符串异常…常见于**进入函数体之前**就失败」这种
> 把人引向"模块没加载"的误导文案；在 GUI 的定时器回调里还会被 try/catch 吞成**静默失败**。）

**闭包捕获:**
- 支持捕获外部变量，捕获的值会深拷贝到子线程
- 每个线程拥有独立的变量副本，互不影响
- 修改捕获变量不会影响主线程或其他线程

**示例:**
```leno
import threads

// 顶层函数
func worker(int x, int y): int {
    return x + y
}

// 闭包捕获
var name = "Leno"
var t1 = threads.start(func(){
    print("hello " + name)  // 捕获外部变量
})

// 闭包捕获 + 参数传递
var prefix = "result"
var t2 = threads.start(func(int n){
    return prefix + "_" + _str(n)
}, 42)

main() {
    t1.join()
    var r = t2.join()
    print(r)  // 输出: result_42
}
```

### `threads.channel(capacity)`

创建一个通道用于线程间通信。

**参数:**
- `capacity`: 通道缓冲区大小（0 表示无缓冲）

**返回值:**
- 返回 Channel 对象

**示例:**
```leno
import threads

func producer(Channel ch): void {
    ch.send("hello")
    ch.close()
}

main() {
    var ch = threads.channel(10)
    var t = threads.start(producer, ch)
    var msg = ch.receive()
    print(msg)  // 输出: hello
    t.join()
}
```

### `threads.sleep(ms)`

当前线程休眠指定毫秒数。

**参数:**
- `ms`: 休眠时间（毫秒），必须为整数

**示例:**
```leno
import threads

main() {
    print("start")
    threads.sleep(1000)
    print("1 second later")
}
```

### `threads.select_channels(channels[, timeoutMs])` —— 多通道等待（★ 2027-01-01）

同时等一组 Channel，**哪个先有数据就取哪个**：返回 `[该通道下标, 值]`（`Array[any]`），
超时返回 `null`。用于"网络数据 + 控制消息"混在同一事件循环里的场景
（事件循环这边用 `sockets.select`，那边用 `select_channels`）。

**参数:**
- `channels` (Array[Channel]): 要等待的通道列表（不能为空，元素必须是 Channel）
- `timeoutMs` (int, 可选): 最多等多少毫秒；**不传或 <= 0 = 无限等待**

**示例:**
```leno
import threads

main() {
    var ctrl = threads.channel(8)     // 控制消息
    var data = threads.channel(8)     // 数据消息

    // 等任意一个先到
    var r = threads.select_channels([ctrl, data], 5000)
    if r is Array {
        var idx = _int(r[0])
        var v = r[1]
        print("通道 " + _str(idx) + " 先到: " + _str(v))
    } else {
        print("超时")
    }
}
```

**实现口径（先"能用"，以后再斟酌）：**
- 轮询实现（1ms 步进 `try_receive`）：通道没有跨通道等待原语，先给够用的版本；
  等待的通道很多（几百+）时建议把数据面收敛到更少的通道，或等它进事件循环；
- ⚠ `try_receive` 用 null 表示"空" ⇒ 通道里传来的 `null` 值会被当成"还没数据"跳过
  （要传 null 的场景请包一层，如传字符串 `"null"` 或一个标记 struct）。

### `threads.current_id()`

当前 OS 线程 id（`int`）。**只用于诊断/日志**（分清是哪条 worker 打的行）——OS 会复用线程 id，
不要拿它做业务判断。TH11（2026-10-20）。

```leno
print("[worker " + _str(threads.current_id()) + "] start")
```

### `threads.join_all(Array[Thread])`

等一组线程结束（“WaitGroup”的等价物 —— **没有引入新对象类型**，见 TH3）。

**参数:** 线程数组（非 `Thread` 元素会被跳过）
**返回值:** `int` —— 真正等完的线程数

> 某个线程出错时会**把剩下的也等完**，再让异常浮出来（不会留下没人 join 的活线程 ✓）。

### `threads.pool_size()` / `threads.set_pool_size(n)` —— 线程池（★ 2026-11-26）

`parallel_for` / `map` 内部走**常驻 worker 池**（worker 各自持有一个 VM，只初始化一次），
不再"每个任务一条 OS 线程"。

```leno
threads.pool_size()          // 当前池大小（默认 = CPU 核数）
threads.set_pool_size(8)     // 1~64；**必须在第一次用池之前**调，否则报错
```

| 项 | 说明 |
|---|---|
| 懒启动 | 第一次 `parallel_for` / `map` 时才建 worker（建完会**等全部 worker 初始化完成**再返回） |
| 再改大小 | 池启动后再调 `set_pool_size` ⇒ **报错**（此前是静默忽略）；越界同样报错 |
| 不受影响 | `threads.start` 仍是"一任务一条 OS 线程"（它的语义是独立生命周期） |
| 顺序 | `map` 仍按输入顺序收集结果 |
| 实测 | `map(1 万元素)`：秒级（原）→ **17~27 ms**（池） |

### `threads.parallel_for(n, f)`

分 n 份并行：`f(index)` 在 n 个线程上各跑一次（`index` = `0..n-1`），等全部结束。

**参数:** `n`（份数，`<= 0` ⇒ 空操作）、`f`（必须是 `func(int):…`，**恰好一个形参**）
**返回值:** `int` —— 真正起来的线程数

```leno
import threads

main() {
    var ch = threads.channel(8)
    // 回调是闭包 ⇒ 可以用捕获的 channel 把结果带回来
    threads.parallel_for(4, func(int i) { ch.send(i * 10) })
    var sum = 0
    for 0 : 3 to var k { sum = sum + _int(ch.receive()) }
    print(sum)   // 60
}
```

> ⚠ `n` 不会自动按核数分（说几份就几份）；回调形参个数是**硬校验**（默认参数不补齐）。

### `threads.map(arr, f)`

并行 map：每个元素起一个线程跑 `f(item, index)`，结果**按输入顺序**收回。

**参数:** `arr`（`Array`）、`f`（必须是 `func(item, index):…`，**恰好两个形参** —— 与 `arrays.map` 同口径）
**返回值:** `Array[回调返回类型]`（由原生返回规格推断 ✓ 可直接当 `Array[int]` 用）

```leno
Array[int] doubled = threads.map([1, 2, 3, 4], func(int x, int idx): int {
    return x * 10 + idx
})
print(doubled[3])   // 43（4*10+3）
```

> ★ 2026-11-26 起**走线程池**：线程数 = 池大小（默认 = CPU 核数，见 `threads.pool_size()`），
> 不再是元素数。实测 `map(1 万元素)` 从"秒级（一元素一线程）"降到 **17~27 ms**。
> 元素可以是 `struct`（走 TH1 的深克隆 ✓）。
>
> ⚠ **不要在池任务里再调 `map` / `parallel_for` 并依赖它并行**：池 worker 内部会回退到
> "一条任务一条独立线程"（避免互相等死），能跑但不会用池。

### `threads.local_get(key, default)` / `threads.local_has(key)` / `threads.local_set(key, value)`

**线程局部存储**（★ 2026-10-12 起）：按**线程**隔离的键值存储，专门用来放"每个线程一份"的状态
（模块级可变 `var` 是所有线程**共享**的 ⇒ 并发写就是数据竞争；这三个函数给了显式的替代手段）。

| 函数 | 行为 | 返回 |
|---|---|---|
| `local_get(key, default)` | 本线程存过 `key` ⇒ 给它；没存过 ⇒ 给 `default`（**不写**） | `any` |
| `local_has(key)` | 本线程是否存过 `key`（"存过 null" 与 "没存过" 是两回事 ✓） | `bool` |
| `local_set(key, value)` | 只写**本线程**那份（其它线程读不到） | `null` |

```leno
import threads

main() {
    threads.local_set("n", 1)
    print(_int(threads.local_get("n", 0)))     // 1
    print(threads.local_has("nope"))           // false
    print(_int(threads.local_get("nope", 42))) // 42（默认值）
}
```

**实现口径**：存储挂在 **VM 结构体**上（`vm->thread_local_store`，懒创建的 dict）——
子线程用的是自己的 VM ⇒ **天然每线程一份** ✓ 不需要 TLS、也不需要锁 ✓。
值不需要跨线程克隆（只在**同一个线程**里存取）⇒ 放 struct 实例也行 ✓。
`key` 必须是 `string`；值类型不限（`local_get` 的返回是 `any` —— 存进去的与默认值可能不同型）。

### `threads.atomic(init)` —— 跨线程**共享**的原子整数（★ 2026-11-26）

Leno 的并发模型是 shared-nothing（参数 / 闭包 / Channel 载荷一律深拷贝），所以
"多个线程累加同一个计数器"用普通 `int`/`struct` **表达不出来**。`Atomic` 是唯一的例外：
跨线程**共享同一份**，所有访问都走原子指令（无锁）。

```leno
Atomic hits = threads.atomic(0)      // Atomic 是类型名（可当字段 / 形参）
hits.add(1)                          // 返回加完的新值
hits.sub(1)
hits.load()                          // 读
hits.store(0)                        // 写
hits.swap(100)                       // 返回旧值
hits.cas(100, 7)                     // 命中才写，返回 bool
```

| 形态 | 写法 |
|---|---|
| 实例方法（推荐） | `hits.add(1)` |
| 模块函数（低层，等价） | `threads.atomic_add(hits, 1)` / `atomic_sub` / `atomic_load` / `atomic_store` / `atomic_swap` / `atomic_cas` |

**契约**：

- 操作集**封闭**——没有 `lock()/unlock()`，也没有"直接赋值"（忘了解锁 = 静默死锁，这里根本不给机会）；
- 值类型只有 `int`（64 位）；
- **不参与深拷贝**：传给人线程的就是同一份，这是 shared-nothing 的唯一例外；
- 生命周期：`malloc` + 进程收尾统一释放（`atomic_free_all`），不做引用计数；
- 误用（传 `null` / 传别的类型）⇒ 运行期报错并点名 `Atomic`；方法名写错 ⇒ **编译期**
  报 `类型 'Atomic' 没有方法 'x'`。

实测：8 线程 × 10000 次 `add` ⇒ **恰好 80000**；4 加 4 减各 2000 ⇒ **净 0**（无丢更新）。

## Thread 对象方法

### `thread.join()`

等待线程执行完成，并返回线程函数的返回值。

**返回值:**
- 线程函数的返回值

**示例:**
```leno
var t = threads.start(func() {
    return 42
})
var result = t.join()
print(result)  // 输出: 42
```

### `thread.join_for(timeout_ms)`

**带超时的等待**（TH9，2026-10-20）。`join()` 是无限等；线程卡在阻塞 IO（`recv` / 文件 / FFI 调用）时
主线程只能干等 ⇒ 用这个给等待设上限。

**参数:** `timeout_ms`（`int`；**负数 = 无限等**，等价 `join()` 但只给 bool）
**返回值:** `bool`
- `true` = 线程已结束，并且已收尾（result 已克隆、子线程堆已释放；之后 `join()` 仍能拿到返回值）
- `false` = **超时**，线程仍在跑、状态不变（之后还能再 `join_for()` / `join()` 等）

> ⚠ 线程出错时与 `join()` 一样**抛异常**（`"Thread error: …"`）—— 布尔值表示不了"结束了但失败了"。
> ⚠ 超时是"最多等约 `timeout_ms`"：被唤醒但状态还没变（spurious wakeup）时会重新计一次。
> 用例：`assert\test_threads_join_for.leno`。

```leno
var t = threads.start(worker)          // worker 里 sleep(300)
print(t.join_for(50))                  // false —— 还在跑
print(t.state())                        // running
print(t.join_for(5000))                 // true
print(t.join())                         // 线程的返回值（收尾只做一次）
```

### `thread.error()`

取线程的错误信息（`string`；没出错 ⇒ 空串）。TH11（2026-10-20）。

**为什么需要**：fire-and-forget 的线程抛异常时，错误只存在线程对象里，**没人 `join` 就永远看不到**
（症状是"任务静默没结果"）。有了它可以先看 `error()` 再决定要不要 `join`。

```leno
var t = threads.start(work)
if t.state() == "error" {
    print("线程失败：" + t.error())     // 不必 join（join 会抛异常）
} else {
    t.join()
}
```

> `throw "xxx"` 的错误文案现在能正确透传（旧版会报成「非字符串异常（对象类型 2）」——
> 因为 `throw` 的异常值其实是 `{msg, line, file, stack}` 的 Dict，见 TH11）。

### `thread.state()`

获取线程当前状态。

**返回值:**
- `"running"`: 线程正在运行
- `"done"`: 线程已完成
- `"error"`: 线程发生错误

**示例:**
```leno
var t = threads.start(func() {
    threads.sleep(100)
})
print(t.state())  // 输出: running
t.join()
print(t.state())  // 输出: done
```

## Channel 对象方法

### `channel.send(value)`

向通道发送一个值。

**参数:**
- `value`: 要发送的值（可以是任意类型）

**注意:**
- 如果通道已关闭，会报错
- 如果通道缓冲区已满，会阻塞等待

### ⚠ 跨线程传值的硬约束（2026-10-09 实测 / 2026-10-12 更新）

上面的"可以是任意类型"要打折扣 ⚠ **子线程有自己的 GC 堆**，跨线程的值必须能被
安全克隆，否则会出现堆损坏 / 静默错误：

| 值 | 能否跨线程 | 说明 |
|---|---|---|
| `int` / `float` / `bool` / `string` | ✅ | 直接克隆 |
| `Array[T]` / `Dict[K,V]` | ✅ | 逐元素克隆（**键也要克隆**，见 `object_thread.c` 的历史坑）|
| **struct 实例** | ✅ | **2026-10-12 起**：深克隆 + 接收侧按定义重建（含嵌套 struct、face 声明、泛型实参）。见下文 |
| **闭包 / 函数** | ✅ | **2026-10-20 起（TH10）**：`function`（只读字节码）共享，`upvalue` 递归克隆成 closed upvalue ⇒ 子线程调用时拿到的是**捕获值的副本**。环形捕获（闭包↔容器）超 64 层报错 |
| **cstruct 实例**（以及字段里装了 cstruct / `Ptr` 的 struct） | ❌ | 裸 C 内存 / 假句柄 ⇒ 报「不能跨线程传递此类型（来自 结构体.字段）」，**编译期**先拦静态可判定的 cstruct |
| **多返回值 tuple** | ⚠ 能 send，但**收回来用不了** | 见下 |

> **struct 的语义是深拷贝**：接收线程拿到的是**独立副本**，改它不影响发送方
> （与 `Array` / `Dict` 同口径 ✓）。所以 `threads.start(work, p)` 里子线程改 `p` 的字段，
> 主线程看不见 —— 想把结果带回来请用 `join()` 的返回值或 `Channel` ✓
> （改动与判据见 `docs/线程并发能力修复追踪.md` 的 TH1 ✓，用例 `assert\test_channel_struct.leno`）。
>
> ⚠ **自引用（环形）数据会被拒**：struct / **Array** / **Dict**（如 `var a=[]; a.add(a)`）
> 克隆上限都是 64 层，超限报「嵌套层数超过 64（可能含循环引用）」而不是栈溢出崩溃 ✓
> （2026-12-05 补：此前只有 struct 有这层保护，自引用 Array/Dict 会无限递归 SIGSEGV）。
>
> ⚠ **嵌套里出现不可跨线程类型时整条 send 失败、不入队**（2026-12-05）：
> `ch.send([cstruct])` / `ch.send({"k": cstruct})` 此前抛出异常后仍把 `[null]` / `{k:null}`
> 入队（之后每条消息错位）；现在子值克隆失败会向上传导，通道保持空。
> 同理 `threads.start(f, 含环参数)` **不会启动线程**（此前线程仍带着 null 参数跑起来）。
>
> **为什么 cstruct 不行**：cstruct 是**裸 C 内存**（`Ptr` / `ffi` 句柄 / SDL 纹理 / socket fd /
> 文件句柄），拷出来是**假句柄**（比当场报错难查一百倍）；子线程分配的对象还挂在子线程的堆上，
> 子线程退出后该堆被遗弃，主线程 GC 若扫到它就会访问已释放内存。要跨线程就传**纯数据**
> （标量 / `string` / `Array` / `Dict` / **struct** / **闭包**），在接收方重建 cstruct ——
> 这也是很多框架约定"对外一律传字符串数组行"的原因 ✓

> ⚠ **多返回值（tuple）跨线程的两个坑**（实测）：
> ① `ch.send(多返回值函数())` **能发出去**（不报错），但接收端拿到的静态类型是 `any`
>   ⇒ `var[int,int](a,b) = ch.try_receive()` 被编译器拒绝：
>   「解构声明槽位 0 类型 int 与数组元素类型 any 不兼容」；
> ② 想 `as Array[int]` 再解构也不行 —— **tuple 的运行期表示不是 Array**，
>   `as` 之后索引会抛「下标访问: 对象不支持索引」。
> ⇒ **跨线程要传结构化数据，用 `Array[T]`（元素类型一致的那种）** ✓

**示例:**
```leno
var ch = threads.channel(10)
ch.send("hello")
ch.send(42)
ch.send([1, 2, 3])
```

### `channel.send_for(value, timeout_ms)`

带超时的发送（TH13，2026-10-20）：通道满时最多等 `timeout_ms`，超时**放弃发送**。

**返回值:** `bool` —— `true` = 已发送；`false` = 超时或通道已关闭（**值没写进去**）
**负数** = 无限等（等价 `send`）

```leno
var ch = threads.channel(1)       // 容量 1
ch.send("a")
print(ch.send_for("b", 50))        // false —— 满了，等了 50ms 后放弃
print(ch.receive())                // a（"b" 没进通道）
```

> 用途：`send` 满了会**无限阻塞**，一个忘记取值的消费者就能把生产者永久卡死。
> 用例：`assert\test_channel_send_for.leno`。

### `threads.select(Array[Channel], timeout_ms = 0)`

多路等待（TH13）：同时等多个通道，返回**第一个有数据的**那个。

**返回值:** `Dict|null` —— `{index: int, value: any}`；没有数据（超时）⇒ `null`
**timeout_ms:** `0`（默认）= 只查一次；`<0` = 无限等；`>0` = 最多等这么多毫秒

```leno
var a = threads.channel(1)
var b = threads.channel(1)
b.send(42)
var r = threads.select([a, b], 0) as Dict
print(r["index"])   // 1
print(r["value"])   // 42
```

> 实现是 **1ms 粒度轮询**（平台上没有"等待多个 channel"的现成原语）⇒ 延迟上限约 1ms。
> **值是 `null` 也能选中**（与"通道为空"区分，`try_receive` 做不到这一点）。
> 用例：`assert\test_threads_select.leno`。

### `channel.receive()`

从通道接收一个值。

**返回值:**
- 接收到的值 —— **静态类型 = 接收者的元素类型** ✓（★ 2026-10-12 起，见下面的 `Channel[T]`）

**注意:**
- 如果通道为空且未关闭，会阻塞等待
- 如果通道已关闭且为空，返回 `null`

**示例:**
```leno
var ch = threads.channel(10)
ch.send("hello")
var msg = ch.receive()
print(msg)  // 输出: hello
```

### `Channel[T]` —— 通道的元素类型（★ 2026-10-12 起）

写 `Channel[T]` 就把"元素类型"告诉编译器，`receive()` 直接得到 T，不用 `_int(...)` / 收窄：

```leno
Channel[int] ch = threads.channel(4)     // 工厂返回裸 Channel ⇒ 靠标注拿到元素类型
ch.send(7)
int v = ch.receive()                     // ✓ 直接是 int

Channel[Pt] pc = threads.channel(4)      // Pt 是 struct
Pt got = pc.receive()                    // ✓ 直接是 Pt（跨线程的 struct 是深拷贝）
```

**规则**（与 `Ptr[T]` / `Thread[T]` 同口径 ✓）：

| 情形 | 结果 |
|---|---|
| `Channel[int]` 的 `receive()` | `int` |
| 裸 `Channel` 的 `receive()` | `any`（回落 —— 仍可用，但要 `_int(...)` / 收窄） |
| `try_receive()` | 恒为 `any` ✓（**有意**：空通道给 `null`，说它是 `T` 就是撒谎） |
| 裸 `Channel` 赋给 `Channel[int]` | ✅ 允许（元素未知的一侧放行） |
| `Channel[int]` 传给形参 `Channel` | ✅ 允许（同上） |
| `Channel[int]` 赋给 `Channel[string]` | ❌ 报「期望类型: Channel[string]，实际类型: Channel[int]」 |
| `threads.channel(n)` | 返回**裸 `Channel`**（工厂推不出 T）⇒ 要精确就写标注 |

顺带：`Thread[T]` 标注现在也写得出来了 ✓（`Thread[int] t = threads.start(f, 1)`）。

### `channel.try_send(value)`

非阻塞地向通道发送一个值。

**参数:**
- `value`: 要发送的值

**返回值:**
- `true`: 发送成功
- `false`: 发送失败（通道已满或已关闭）

**注意:**
- 与 `send()` 不同，`try_send()` 不会阻塞，也不会在通道关闭时抛异常

**示例:**
```leno
var ch = threads.channel(2)
assert_eq(ch.try_send("A"), true)
assert_eq(ch.try_send("B"), true)
assert_eq(ch.try_send("C"), false)  // 缓冲区已满
ch.close()
assert_eq(ch.try_send("D"), false)  // 已关闭
```

### `channel.try_receive()`

非阻塞地从通道接收一个值。

**返回值:**
- 接收到的值（通道非空时）
- `null`（通道为空时）

**注意:**
- 与 `receive()` 不同，`try_receive()` 不会阻塞等待
- 通道关闭且为空时同样返回 `null`

**示例:**
```leno
var ch = threads.channel(2)
ch.send("hello")
assert_eq(ch.try_receive(), "hello")
assert_eq(ch.try_receive(), null)   // 缓冲区已空
```

### `channel.close()`

关闭通道。

**注意:**
- 关闭后不能再发送数据
- 已缓冲的数据仍然可以接收

**示例:**
```leno
var ch = threads.channel(10)
ch.send("data")
ch.close()
// ch.send("more")  // 错误：不能向已关闭的通道发送
```

### `channel.is_closed()`

检查通道是否已关闭。

**返回值:**
- `true`: 通道已关闭
- `false`: 通道未关闭

**示例:**
```leno
var ch = threads.channel(5)
print(ch.is_closed())  // 输出: false
ch.close()
print(ch.is_closed())  // 输出: true
```

### `channel.len()`

获取通道缓冲区中当前的消息数量（线程安全）。

**返回值:**
- 缓冲区中的消息数量（整数）

**示例:**
```leno
var ch = threads.channel(10)
print(ch.len())  // 输出: 0
ch.send(1)
ch.send(2)
print(ch.len())  // 输出: 2
ch.receive()
print(ch.len())  // 输出: 1
```

## 完整示例

### 闭包捕获 + Channel 通信
```leno
import threads

main() {
    var ch = threads.channel(10)
    var msg = "hello"

    var producer = threads.start(func(){
        for 5 to i {
            ch.send(msg + "_" + i)
        }
        ch.close()
    })

    var consumer = threads.start(func(){
        while true {
            var val = ch.receive()
            if val == null { break }
            print("received: " + val)
        }
    })

    producer.join()
    consumer.join()
}
```

### 生产者-消费者模式
```leno
import threads

func producer(Channel ch): void {
    for 0:4 to i {
        ch.send(i * i)
    }
    ch.close()
}

func consumer(Channel ch): void {
    while true {
        var msg = ch.receive()
        if msg == null { break }
        print("收到: " + _str(msg))
    }
}

main() {
    var ch = threads.channel(10)
    var t1 = threads.start(producer, ch)
    var t2 = threads.start(consumer, ch)
    t1.join()
    t2.join()
}
```

## 注意事项

1. **闭包捕获变量是深拷贝**
   - 捕获的变量值会深拷贝到子线程，各线程拥有独立副本
   - 修改捕获变量不会影响主线程或其他线程
   ```leno
   var x = 10
   var t = threads.start(func(){
       print(x)  // ✅ 输出: 10（深拷贝）
   })
   ```

2. **线程安全**
   - 多个线程不能同时访问同一个可变对象
   - 使用 Channel 进行线程间通信

3. **错误处理**
   - 线程中的异常不会传播到主线程
   - 使用 `thread.state()` 检查线程是否出错

4. **print 是线程安全的**
   - 单次 `print()` 调用是原子的，不会与其他线程的输出交错
   - 但多次 `print()` 调用之间可能被其他线程插入

5. **避免忙等待**
   - 使用 `ch.receive()`（阻塞）而非 `ch.try_receive()` + 循环轮询
   - `is_closed()` + `len()` + `try_receive()` 的组合会产生忙等待，浪费 CPU
   - 推荐模式：`while true { var val = ch.receive(); if val == null { break } }`

6. **子线程异常与 join() 行为**
   - 子线程抛出异常时，`t.state()` 返回 `"error"`
   - 调用 `t.join()` 会在主线程抛出异常，格式为 `"Thread error: <子线程错误信息>"`
   - 可用 `try-catch` 包裹 `join()`，或先检查 `t.state()` 再 join
   - **不想无限等**就用 `t.join_for(ms)`（`false` = 超时，线程继续跑）

7. **threads 与 async 不应混用**
   - `threads.start()` 是 OS 线程 + 隔离 VM，真正并行
   - `async func` 是协程 + 事件循环，协作式调度
   - 不要在子线程中使用 `async`/`await`，也不要在 `async` 函数中调用 `threads.start()`
   - CPU 并行用 threads，I/O 并发用 async

8. **type() 返回运行时值的类型**
   - `type()` 反映运行时实际值的类型，而非变量声明类型
   - `int? a = null` 时 `type(a)` 返回 `"null"`，不是 `"int?"`
   - BigInt 和普通 int 的 `type()` 都返回 `"int"`

## API 补充（2026-12-13）

| 函数 | 签名 | 说明 |
|---|---|---|
| `set_pool_size(n)` | `(int) -> null` | 设置线程池 worker 数。池是**懒启动**的；启动后再调只改"期望值"，不动态增删 worker（避免退出顺序复杂化） |
| `atomic_add(h, n)` | `(any, int) -> int` | 原子加，返回加之后的值；`h` 由 `threads.atomic(0)` 创建 |
| `atomic_sub(h, n)` | `(any, int) -> int` | 原子减，返回减之后的值 |
| `atomic_load(h)` | `(any) -> int` | 原子读 |
| `atomic_store(h, n)` | `(any, int) -> null` | 原子写 |
| `atomic_swap(h, n)` | `(any, int) -> int` | 原子交换，返回旧值 |
| `atomic_cas(h, expected, new)` | `(any, int, int) -> bool` | 比较并交换：值等于 `expected` 时写 `new` 并返回 `true` |
