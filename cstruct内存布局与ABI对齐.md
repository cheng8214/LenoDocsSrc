# cstruct 内存布局与 ABI 对齐

> **读这篇的前提**：你要把 cstruct 交给 C 库，或者按二进制格式读写字节约。
> 只写纯 Leno 代码的话，用普通 `struct` 就行，**不需要**关心这些。
>
> 本文只讲判断与验证；函数清单见 [cstruct 模块文档](module_cstructs.html)。
> 实测环境：Windows x64，`build/leno.exe`（2026-12）。

---

## 1. 什么时候真的需要它

**需要**
- 绑定 C 库：结构体要按对方的布局传进去（`PROCESSENTRY32W`、`WSADATA`、`SDL_*` 之类）
- 解析二进制格式：PNG / BMP / ELF / IP 头这类“字节就是契约”的东西
- 共享内存 / DMA / 驱动交互：对字段偏移和总大小有硬要求

**不需要**
- 纯 Leno 的数据建模 → 用 `struct`（字段顺序随便改，没有 padding 概念）
- JSON / 数据库行 → 用 `struct` + `jsons.fill`
- “只是想要紧凑内存” → cstruct 不是省内存的工具，`packed` 反而更慢

一句话：**只有“另一端有既定二进制布局”时才用 cstruct 的对齐控制。**

---

## 2. 三种写法

修饰符写在 **`cstruct` 关键字前面**（不是名字后面）：

| 写法 | 等价物 | 效果 |
|---|---|---|
| `packed cstruct X { … }` | 取消所有字段 padding | 字段紧挨，整体对齐 = 1 |
| `align(16) cstruct X { … }` | 指定整体对齐 | 字段仍自然对齐，整体对齐与总大小抬到 16 |
| `packed align(16) cstruct X { … }` | 两者组合 | 字段紧凑，整体按 16 对齐（尾部补到 16） |

`align(N)` 的 N 必须是 2 的幂（1/2/4/8/16/32/64）。

### 2.1 实测对照（可以照抄验证）

```leno
cstruct Plain { u8 a; i32 b; u8 c }            // size=12 align=4   a@0 b@4 c@8
packed cstruct Packed { u8 a; i32 b; u8 c }    // size=6  align=1   a@0 b@1 c@5

align(16) cstruct A16 { u8 a; u32 b }          // size=16 align=16  a@0 b@4
packed align(16) cstruct P3 { u8 a; u16 b }    // size=16 align=16  a@0 b@1
```

读法：
- `Plain` 里 `b` 前补 3 字节、尾部补 3 字节 → 12
- `Packed` 没有 padding，`b` 从 **1** 开始 → 6
- `A16` **字段偏移没变**（b 仍在 4），只是总大小/对齐抬到 16
- `P3` 先紧凑（数据 3 字节），再整体补到 16

---

## 3. 布局规则

默认（无修饰符）按自然对齐：

1. 字段偏移 = 当前偏移向上对齐到该字段的对齐要求
2. 结构体对齐 = 所有字段对齐要求的最大值
3. 总大小 = 向上对齐到结构体对齐

`u8 a; i32 b; u8 c`：

```text
偏移 0      a
偏移 1..3   padding（把 b 对齐到 4）
偏移 4..7   b
偏移 8      c
偏移 9..11  padding（总大小对齐到 4）
```

- `packed` 让**所有字段按 1 对齐** ⇒ 无 padding，结构体对齐 = 1
- `align(N)` 让**结构体对齐 = max(自然对齐, N)**，总大小按它向上取整

### 3.1 packed 对嵌套结构体“不递归”

```leno
cstruct Inner { u8 a; u32 b }             // size=8  align=4
packed cstruct PInner { u8 a; u32 b }     // size=5  align=1

packed cstruct OuterP { u8 x; Inner inner; u8 y }
// size=10  inner@1  y@9   ← 外层不再给 Inner 插对齐，但 Inner 内部仍是 8 字节布局

cstruct OuterN { u8 x; PInner inner; u8 y }
// size=7   inner@1  y@6   ← packed 的 Inner 自身对齐=1，外层也不用补
```

结论：`packed` **只影响“怎么摆放字段的起点”**，不会改写内层结构体自己的字段布局。
两边都要紧凑时，内外都要加 `packed`。

---

## 4. 怎么验证（只靠 Leno 就能做完）

**别手算偏移，也别写常量。** 全部走类型属性：

```leno
packed cstruct PackedData {
    u8  a
    u32 b
}

main() {
    print(PackedData.size())            // 5
    print(PackedData.alignment())       // 1
    print(PackedData.offset_of("a"))    // 0
    print(PackedData.offset_of("b"))    // 1
    PackedData.debug()                  // 文本布局（字段名/偏移/大小）
}
```

要点：
- `size()` / `alignment()` / `offset_of()` 是**类型属性**，不需要实例，`free` 之后也照样能查
- 程序里访问偏移一律 `X.offset_of("字段")`，**不要**把 4、8 这类常量写死
- 字段顺序一改，偏移断言（自己用 `_str(...) == "1"` 之类写死期望值也行）就会立刻暴露

### 4.1 字节级抽查（可疑时）

```leno
import ffi

packed cstruct P { u8 a; u32 b }

main() {
    var p = P.malloc()
    p.a = 0x11
    p.b = 0x11223344
    var base = p.to_ptr()
    // 小端：44 33 22 11 紧跟在 a 后面
    print(_str(ffi.read_byte(base, 1)))   // 68（0x44）
    print(_str(ffi.read_int(base, 1)))    // 287454020 = 0x11223344
    p.free()
}
```

---

## 5. 真实样例

### 5.1 IP 头（20 字节，packed 典型）

```leno
packed cstruct IpHeader {
    u8  ver_ihl
    u8  tos
    u16 total_len
    u16 id
    u16 frag
    u8  ttl
    u8  proto
    u16 checksum
    u32 src
    u32 dst
}
// size=20  align=1；src@12、dst@16
```

### 5.2 BMP 文件头（54 字节）

`BITMAPFILEHEADER`(14) + `BITMAPINFOHEADER`(40) 是**连续 54 字节、不能有 padding** 的，
用 `packed cstruct` 一次声明，比按偏移 `write_u16/u32` 好读得多。
（LenoImage 的 BMP 编码就是按这个布局输出的。）

### 5.3 PNG chunk

每个 chunk = `u32 length` + 4 字节 type + 数据 + `u32 crc`，长度与 CRC 都是**大端**。
结构体用 `packed`；字段解析走 `bytes.read_u32_be` 一类按字节序读的函数——
**结构体只保证偏移，不负责字节序**。

### 5.4 Windows API 结构体

`PROCESSENTRY32W` 这类是**自然对齐**（不要加 packed），但内部有 `str16 szExeFile[260]`
和 `u64` 字段，offset 很容易算错。做法同样是：声明后用 `size()` / `offset_of()` 与对方的
头文件对一遍，别凭记忆写。

---

## 6. 踩坑清单

1. **修饰符位置**：`packed cstruct X {}` ✓；`cstruct packed X {}` ✗（解析报错）。
2. **packed 里 `i64` / `f64` 的地址不是自然对齐的**。x86 能跑，ARM 上把它当 `int64*` 交给
   对方的 C 函数可能异常或明显变慢。跨平台二进制格式用 packed；CPU 侧结构体优先自然对齐。
3. **嵌套不传染**：外层 `packed` 只取消“外层给内层插的对齐”，内层自己的 padding 还在（见 3.1）。
4. **别写死偏移**：字段顺序一改，常量全错且不报错；一律 `offset_of`。
5. **字段名不能是关键字**：`in`、`for`、`is` 这类会直接解析失败（实测 `u8 in` 报「期望字段名」），
   用 `inner` / `src` 这类名字。
6. **位域宽度**：写 0 或超出底层类型宽度，**编译期报错**（不是静默截断）。
7. **`align(N)` 不改变字段偏移**，只改总大小/起始地址；别指望它给某个字段单独加对齐。
8. **数组字段**：`u8 data[1024]` 的 size 就是 1024（元素个数 × 元素大小），不额外补 padding。

---

## 7. 跨平台注意

| 事项 | 要点 |
|---|---|
| 指针宽度 | `Ptr` 在 32/64 位不同；跨平台协议不要直接塞指针 |
| `i64` / `f64` | 32 位平台上可能只保证 4 字节对齐，跨平台结构体避免依赖 8 对齐 |
| 字节序 | cstruct 只排布局，**不转字节序**；网络序用 `bytes.read_u32_be` / `write_u32_be` |
| 字符串 | Windows 侧多为 `str16`（UTF-16LE）；协议里的字符串要自己定长度字段 |
| 位域 | 不同编译器/平台的打包顺序不保证一致，跨平台协议别用位域 |

---

## 8. 发布前检查清单

- [ ] `X.size()` 与对方头文件声明的大小一致
- [ ] 每个关键字段的 `offset_of` 与对方一致
- [ ] `alignment()` 符合预期（尤其 `align(N)` 的结构体）
- [ ] 字节序：协议/文件格式字段用 `*_be` / `*_le` 读，而不是直接读结构体字段
- [ ] packed 结构体没有把 `i64/f64` 地址直接交出去（或确认目标平台支持非对齐访问）
- [ ] 偏移全部来自 `offset_of`，代码里搜不到魔法数字
- [ ] 加一条“改字段顺序就会失败”的断言，防止以后有人顺手调换字段

---

## 相关文档

- [cstruct 模块 API](module_cstructs.html)：类型表、`size()` / `offset_of()` / `to_ptr()` 等
- [FFI 使用指南](FFI使用指南.html)：调用 C 函数、字符串与指针、错误处理
- [语言陷阱速查](语言陷阱速查.html)：`packed` / `align` 的实测尺寸表与常见误写
- [cstruct packed / align 设计文档](cstruct_packed_align_设计文档.html)：实现细节与验证规则（维护者视角）
