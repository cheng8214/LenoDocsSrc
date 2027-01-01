# tls 模块 —— TLS 客户端 / 服务端 / SNI 探测

2026-12-31 新增的**内置**模块（`import tls`，随解释器分发，不需要安装模块包）。
此前 Leno 只有明文 socket（`sockets`）和 HTTPS 客户端（`LenoWeb` 走 libcurl），
缺的是通用 TLS 通道 —— 尤其是**服务端 TLS**：本地 HTTPS 代理 / MITM 必须自己终结 TLS
（浏览器直连 `127.0.0.1:443` 时没有 CONNECT 头，只能本机出示证书、解开 TLS 再转发上游）。

设计：TLS 状态（`SSL*` / `SSL_CTX*`）挂在现有 **Socket** 对象上 —— `tls.client / tls.server`
之后，`sock.send / recv / close / shutdown` 透明走 SSL，调用方代码与明文 socket 完全一样
（Python `ssl.wrap_socket` 的思路）。不需要一套并行的 TlsSocket API。

```leno
import sockets
import tls
```

## OpenSSL 的加载（无需安装、无需编译期链接）

OpenSSL 在**运行期动态加载**（LoadLibrary / dlopen，编译时不链接、不需要 openssl 头文件）。
查找顺序：

1. 环境变量 `LENO_OPENSSL_DIR`（指到含 `libssl-3-x64.dll` 的目录）；
2. exe 所在目录及其 `bin / lib / openssl / openssl\bin` 子目录（单文件打包把 DLL 放 exe 旁即可）；
3. `PATH` 里的每个目录（装了 Git for Windows 的机器通常直接命中 `mingw64\bin`）；
4. Git for Windows / msys64 / OpenSSL-Win64 的常见安装位置兜底；
5. 最后交给系统搜索（PATH 里确实没有时）。

- 兼容 OpenSSL 3 与 1.1 的常见文件名（`libssl-3-x64.dll` / `libssl-1_1-x64.dll` /
  Linux 的 `libssl.so.3` 等）；
- 找不到时模块仍可 import：`tls.available()` 返回 `false`，真正调用时抛出带查找指引的清晰错误；
- 单文件打包（`-p --onefile`）不捆绑 OpenSSL：目标机有 Git for Windows 或把 DLL 放 exe 旁即可。

## API 总表

| 方法 | 签名 | 说明 |
|---|---|---|
| `tls.available()` | `() -> bool` | OpenSSL 是否加载成功 |
| `tls.version()` | `() -> string` | OpenSSL 版本串（未加载为 `""`） |
| `tls.client(sock, host, verify, caFile, timeoutMs)` | `(Socket, string, bool?, string?, int?) -> Socket\|null` | 客户端握手（阻塞）。`host` 同时用于 SNI 与证书主机名校验；返回**同一个 socket**（已包 TLS），失败返回 `null` |
| `tls.server(sock, certPem, keyPem, timeoutMs)` | `(Socket, string, string, int?) -> Socket\|null` | 服务端握手（内存 PEM；**只取第一张证书** ⇒ 需要中间证书链用 `serverFile`） |
| `tls.serverFile(sock, certFile, keyFile, timeoutMs)` | `(Socket, string, string, int?) -> Socket\|null` | 服务端握手（磁盘 PEM 文件，`use_certificate_chain_file` 支持证书链） |
| `tls.peekSni(sock, timeoutMs)` | `(Socket, int?) -> string\|null` | **不消费数据**地窥探 ClientHello 里的 SNI：小写域名 / `""`（非 TLS 或无 SNI）/ `null`（超时）。MITM 选证书的第一步 |
| `tls.aclient(sock, host, verify, caFile)` | `(Socket, string, bool?, string?) -> Future` | 异步客户端握手（只能 async 里 `await`；配合 `sockets.aconnect`） |
| `tls.aserver(sock, certPem, keyPem)` | `(Socket, string, string) -> Future` | 异步服务端握手（配合 `sockets.aaccept`） |
| `tls.negotiated(sock)` | `(Socket) -> string` | 协商出的协议版本（`"TLSv1.3"` 等；非 TLS 为 `""`） |
| `tls.cipher(sock)` | `(Socket) -> string` | 协商出的密码套件名 |
| `tls.verifyResult(sock)` | `(Socket) -> int` | 客户端校验结果（0 = 通过；非 TLS 为 -1；`verify=false` 时 OpenSSL 仍会记录校验码，比如自签证书给 18） |
| `tls.isTls(sock)` | `(Socket) -> bool` | 是否已包 TLS |
| `tls.serverName(sock)` | `(Socket) -> string` | 握手后服务端记录的 SNI（没有为 `""`） |
| `tls.pending(sock)` | `(Socket) -> int` | 已解密但还没被 recv 取走的字节数（`sockets.select` 已自动感知，一般不用手动查） |
| `tls.lastError()` | `() -> string` | 本线程最近一次 TLS 失败原因（**线程局部**） |

各方法的 `timeoutMs`：`> 0` 为毫秒上限；`<= 0` 表示不限时。失败返回 `null` 时用
`tls.lastError()` 看原因（证书校验失败会带 OpenSSL 校验码）。

## 客户端

```leno
import sockets
import tls

main() {
    var s = sockets.connect("example.com", 443)
    if s is Socket => conn {
        // host 同时用于 SNI 和主机名校验；自签/内网 CA 用第 4 个参数传 PEM 文件
        var c = tls.client(conn, "example.com", true, "", 10000)
        if c is Socket => t {
            t.send("GET / HTTP/1.1\r\nHost: example.com\r\nConnection: close\r\n\r\n")
            var buf = ""
            while true {
                var d = t.recv(4096)
                if d is string => chunk {
                    buf = buf + chunk
                } else {
                    break
                }
            }
            t.close()
            print(buf)
        } else {
            print("握手失败: " + tls.lastError())
        }
    }
}
```

- `verify=false` 跳过整条校验链（本地测试用）；`verify=true` 且不传 `caFile` 时用
  OpenSSL 默认 CA 路径（Windows 上经常不可用 ⇒ 报「没有可用的系统 CA 证书路径」，
  这时传 `caFile`）；主机名校验要求 OpenSSL 1.1+（有 `SSL_set1_host`）；
- **IP 字面量**（如 `"127.0.0.1"`）不发 SNI、也不做主机名校验（RFC 6066 的 host_name
  必须是 DNS 名），但仍校验证书链。

## 服务端 / MITM（peekSni + server）

服务端在 `accept()` 拿到的连接上做握手。TLS 服务器收到的第一个字节就是 ClientHello ——
要在**选证书之前**知道对方要访问哪个域名，用 `tls.peekSni`：它用 `MSG_PEEK` 看一眼
已到达的字节、解析出 SNI，**数据仍留在内核缓冲**，随后 `tls.server` 照常从 ClientHello
开始握手（这是本地 HTTPS 代理的标准手法）：

```leno
import sockets
import tls

func handle(Socket conn, string certPem, string keyPem) {
    var sni = tls.peekSni(conn, 3000)          // "example.test" / ""（非 TLS）/ null（超时）
    if sni is string => host {
        var srv = tls.server(conn, certPem, keyPem, 5000)
        if srv is Socket => t {
            // 之后 t.send / t.recv 就是解密后的明文
        }
    }
    conn.close()
}
```

- 内存 PEM（`tls.server`）只装**第一张**证书；需要中间证书链用 `tls.serverFile`
  （文件方式走 `SSL_CTX_use_certificate_chain_file`）；
- 非 TLS 数据打到 TLS 端口：`peekSni` 返回 `""` 且**不消费数据** —— 可以照原样读出
  明文 HTTP 请求做降级处理；
- 证书/私钥生成用 `openssl` 命令行（和 GHX 同路），Leno 侧只管加载 PEM。

## 异步（配合 asyncs）

`asyncs` 事件循环里可以全异步地做 TLS —— 握手、收发都不占线程：

```leno
import asyncs
import sockets
import tls

async func serve_one(Socket listener, string certPem, string keyPem) {
    var c = await listener.aaccept()
    if c is Socket => conn {
        var srv = await tls.aserver(conn, certPem, keyPem)   // 异步握手
        if srv is Socket => t {
            var req = await t.arecv(4096)                    // TLS socket 也能 arecv
            if req is string => rs {
                t.send("res:" + rs)
            }
            t.close()
        }
    }
}

async func fetch(int port): string {
    var s = await sockets.aconnect("127.0.0.1", port)
    if s is Socket => conn {
        var c = await tls.aclient(conn, "example.test", false, "")
        if c is Socket => t {
            t.send("ping")
            var back = await t.arecv(64)
            t.close()
            if back is string => bs { return bs }
        }
        return "ERR:" + tls.lastError()
    }
    return "ERR:connect"
}
```

- `aclient / aserver` 失败时 `await` 得 `null`（原因在 `tls.lastError()`）；
- 协程被取消（超时/结束）时，注册过的异步握手会自动释放 SSL/SSL_CTX 句柄；
- `arecv` 对已包 TLS 的 socket 同样可用（2027-01-01 起；首版曾直接报错）。

## 超时与 select

- 所有握手/收发内部都是"非阻塞 fd + select 等待" ⇒ 超时真能打断（不会卡死在 SSL_read 里）；
- `tls.xxx(..., timeoutMs)` 是单次调用的超时；连接级的口径继续用 `sock.set_timeout(ms)`
  （TLS 收发会读 SO_RCVTIMEO / SO_SNDTIMEO）；
- `sock.recv(n, timeoutMs)` / `sock.send(data, timeoutMs)`（2027-01-01）也支持 per-call
  显式超时，TLS 与明文同口径；
- **`sockets.select` 已感知 SSL 解密缓冲**：解密缓冲里还有字节（内核 fd 上暂时没新数据）
  的 socket 会直接判可读 —— 这类数据只存在于 OpenSSL 内部缓冲，select 不感知的话
  事件循环会漏读；手动判断仍可用 `tls.pending(sock)`。

## 已知坑（实测记录）

- **PEM 文件类型常量**：`SSL_CTX_use_PrivateKey_file` 的类型参数 `SSL_FILETYPE_PEM` 是 1
  （2 是 ASN1）—— 首版误写 2，PEM 被当 DER 解析报
  `DECODER routines::unsupported / asn1 wrong tag`（serverFile 测试当场抓住）。
- **证书校验码 ≠ 0 不一定是失败**：`verify=false` 时 OpenSSL 仍会记录校验码
  （自签证书 = 18），`tls.verifyResult` 读到非 0 别当成错误。
- **`tls.server` 内存 PEM 只装第一张证书**：客户端要求中间链时握手会失败，
  用 `tls.serverFile` 装带链的证书文件。
- **老 OpenSSL（<1.1）没有 `SSL_set1_host`**：只校证书链、不校主机名
  （Git for Windows 自带的是 3.x，不受影响）。
- **错误信息是线程局部的**：跨线程报 `tls.lastError()` 要在失败发生的那个线程里取。

回归用例：`assert/test_tls.leno`（握手往返 / SNI 窥探 / 校验成功失败 / 超时 /
跨线程 fd 交接）、`assert/test_tls_async.leno`（异步握手 / TLS arecv / select 感知）。
