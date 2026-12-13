> 📦 **扩展模块**（非语言内置标准库）· 包名 `LenoCrypto` · import 名 "Crypto"
> 源 README：`Leno/build/leno_module/LenoCrypto/README.md`（本页是同步副本，改请改源）

# LenoCrypto

Leno 通用加密库：**MD5 / SHA-256 / SHA-512 / HMAC-SHA256 / AES-128 与 AES-256（ECB 单块 + CBC + PKCS7 + GCM/AEAD）**，
纯 Leno 实现，无外部依赖。

> **base64 与"文本 ⇄ 字节"不在这里**：它们是标量编解码、不是密码学原语（无密钥、无安全性质），
> 已归**核心标准库** `strings.to_base64` / `strings.from_base64` / `strings.to_bytes` /
> `strings.from_bytes`（2026-10-07，与 `to_hex` / `from_hex` 同族）✓

> 缘起：用 Leno 移植 TraeSign 时，为了"派生密钥 + AES-128-CBC 解密登录态"，
> 不得不在应用里**搬 800 行纯 Leno 的 AES/SHA-512** ✗（对照 C# 只写 33 行，因为它自带
> `SHA512.Create()` / `Aes.Create()`）。与其每个项目都搬一遍，不如做成标准库 ✓。
>
> 追加缘起（2026-10-14）：给 WorkBuddy 自动签到做"纯 Leno 解凭据"时，撞上的是
> **AES-256-GCM + 自定义 AAD** 的信封（`sym-v1`：key=sha256(密钥串)、nonce 12 字节、
> AAD 里带 keyId 的分帧头）—— 本库当时只有 AES-128 的 ECB/CBC，于是又得回去借 Node ✗。
> 触发点和上次一模一样：**与其每个项目各搬一份，不如进标准库** ✓。

## 用法

```leno
import strings                                      // base64 / 文本⇄字节 ⇒ 核心标准库
import "Crypto" as crypto

// Base64（二进制安全：走字节版）
var bs = strings.to_bytes(strings.from_base64("AAEC/f7/"))           // ⇒ [0,1,2,253,254,255]
var s  = strings.to_base64(strings.from_bytes([0,1,2,253,254,255]))  // ⇒ "AAEC/f7/"

// 哈希（返回十六进制小写；*_bytes 返回原始字节）
var h   = crypto.sha256("abc")
var h2  = crypto.sha512("abc")
var raw = crypto.sha512_bytes(strings.to_bytes("abc"))

// MD5（**只为服务端协议签名**收录，如酷狗 API；别拿它做口令存储/数字签名 ✗）
var m   = crypto.md5("abc")                            // ⇒ "900150983cd24fb0d6963f7d28e17f72"
var m16 = crypto.md5_bytes(strings.to_bytes("abc"))    // ⇒ 16 原始字节

// HMAC-SHA256
var mac = crypto.hmac_sha256("key", "msg")

// SHA-1（只为对接既有协议；新设计别用，有已知碰撞）
var s1h = crypto.sha1("abc")                          // ⇒ "a9993e364706816aba3e25717850c26c9cd0d89d"
var s1b = crypto.sha1_bytes(strings.to_bytes("abc"))  // ⇒ 20 原始字节

// PBKDF2（口令派生；iterations 建议 ≥ 100000，salt ≥ 16 字节随机）
var dk  = crypto.pbkdf2_sha256("password", "salt", 100000, 32)      // ⇒ 64 位 hex
var dkb = crypto.pbkdf2_sha256_bytes(pw_bytes, salt_bytes, 100000, 32)
var dk1 = crypto.pbkdf2_sha1("password", "salt", 4096, 20)          // 老协议对接用

// ChaCha20（key 32 字节、nonce 12 字节；加密=解密）
var ckey   = strings.to_bytes("0123456789abcdef0123456789abcdef")
var cnonce = crypto.hex_to_bytes("000000000000004a00000000")
var cct    = crypto.chacha20_xor(ckey, cnonce, 1, strings.to_bytes("hello"))
var cpt    = crypto.chacha20_xor(ckey, cnonce, 1, cct)              // ⇒ 原字节

// TEA / XTEA（64 位块，ECB + PKCS7，key 16 字节）
var tct = crypto.tea_ecb_encrypt(strings.to_bytes("0123456789abcdef"), strings.to_bytes("hello"))
var tpt = crypto.tea_ecb_decrypt(strings.to_bytes("0123456789abcdef"), tct)
var xct = crypto.xtea_ecb_encrypt(strings.to_bytes("0123456789abcdef"), strings.to_bytes("hello"))

// XXTEA（整段字混合，n ≥ 2；字节入口按大端打包，不足 4 字节补 0）
var zct = crypto.xxtea_encrypt(strings.to_bytes("0123456789abcdef"), strings.to_bytes("01234567"))
var zpt = crypto.xxtea_decrypt(strings.to_bytes("0123456789abcdef"), zct)

// RC4（流密码；加解密同一路。⚠ 只用于对接老协议）
var rct = crypto.rc4(strings.to_bytes("Key"), strings.to_bytes("Plaintext"))

// RC5-32/12/16（RFC 2040；块函数 + ECB/PKCS7 两种入口）
var r5 = crypto.rc5_encrypt_block(0, 0, 0, 0, 0, 0)                 // ⇒ [0xEEDBA521, 0x6D8F4B15]
var r5ct = crypto.rc5_ecb_encrypt(strings.to_bytes("0123456789abcdef"), strings.to_bytes("hello"))

// Speck64/128（8 字节块；密钥/块都按小端拆字）
var sct = crypto.speck_encrypt(strings.to_bytes("0123456789abcdef"), strings.to_bytes("LenoSpek"))

// Vigenère（只处理 ASCII 字母；非字母原样保留）
var vct = crypto.vigenere_encrypt("LEMON", "ATTACKATDAWN")          // ⇒ "LXFOPVEFRNHR"

// Poly1305 一次性认证码（key 32 字节）⇒ 16 字节标签
var ptag = crypto.poly1305(strings.to_bytes("0123456789abcdef0123456789abcdef"), strings.to_bytes("msg"))

// ChaCha20-Poly1305 AEAD：seal 返回 密文||标签(16)；open 校验失败**抛错**
var ak = strings.to_bytes("0123456789abcdef0123456789abcdef")
var an = crypto.hex_to_bytes("070000004041424344454647")
var sealed = crypto.chacha20_poly1305_seal(ak, an, strings.to_bytes("aad"), strings.to_bytes("hello"))
var opened = crypto.chacha20_poly1305_open(ak, an, strings.to_bytes("aad"), sealed)

// RSA 已移出模块：完整实现（素数生成 / 模幂 / 签名验签）见 examples/crypto/rsa.leno

// 安全随机（OS CSPRNG：Windows BCryptGenRandom / POSIX /dev/urandom；取不到就抛错）
var rk = crypto.random_bytes(32)                                    // 32 字节密钥
var rn = crypto.random_bytes(12)                                    // 12 字节 nonce
var txt = crypto.random_hex(16)                                     // 32 位十六进制串

// HKDF-SHA256：共享密钥 → 多把子密钥（TLS / Noise 那套）
var prk = crypto.hkdf_sha256_extract(salt, shared_secret)
var kEnc = crypto.hkdf_sha256_expand(prk, strings.to_bytes("enc"), 32)
var kMac = crypto.hkdf_sha256_expand(prk, strings.to_bytes("mac"), 32)

// HMAC 的另两个变体（给老协议 / 指定 SHA-512 的系统）
var h1  = crypto.hmac_sha1_bytes(k20, msg)
var h51 = crypto.hmac_sha512_bytes(k20, msg)

// AES-128-CBC（**内置 PKCS7**：加密自动补、解密自动去）
var key = strings.to_bytes("0123456789abcdef")   // 16 字节
var iv  = strings.to_bytes("abcdef0123456789")   // 16 字节
var ct  = crypto.aes128_cbc_encrypt_bytes(key, iv, strings.to_bytes("hello leno crypto"))
var pt  = crypto.aes128_cbc_decrypt_str(key, iv, ct)   // ⇒ "hello leno crypto"

// AES-256 单块（32 字节密钥）；这条就是 FIPS-197 附录 C.3 的例子
var k32 = crypto.hex_to_bytes("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f")
var blk = crypto.aes256_encrypt_block(crypto.hex_to_bytes("00112233445566778899aabbccddeeff"), k32)

// GCM / AEAD：密钥 16 字节 ⇒ AES-128-GCM，32 字节 ⇒ AES-256-GCM（**按长度自动选**）
//   seal 返回 **密文 || 标签(16)**；open 先校验标签，不符**抛错**（AEAD 不交付未认证的明文）
var nonce = strings.to_bytes("0123456789ab")     // 12 字节（推荐；其它长度走规范的 GHASH 构造，见下）
var aad   = strings.to_bytes("WB-AAD" + strings.char(0) + strings.char(1))
var sealed = crypto.aes_gcm_seal(k32, nonce, aad, strings.to_bytes("payload"))
var back   = crypto.aes_gcm_open(k32, nonce, aad, sealed)              // ⇒ 原字节
// 信封把密文与标签拆成两个字段时（如 WorkBuddy 的 sym-v1）：
var plain  = crypto.gcm_open_parts(k32, nonce, aad, ct_bytes, tag_bytes)
var tag    = crypto.gcm_tag_bytes(k32, nonce, aad, ct_bytes)           // 只算标签、不取明文
```

> **GCM 的 nonce 长度**：12 字节走 `nonce || 0x00000001` 这条推荐路径；
> 其它长度按 NIST SP 800-38D 用 GHASH 构造 J0（兼容老实现，但性能与安全性都不如 12 字节）。
> 两条路径都已用权威向量锁住 —— 它们的差别不只是"少几个字节"，**分块边界完全不同**。

> `strings.from_base64` 比手工实现**更宽容**：两种字母表都认（`+/` 与 `-_`）、缺 `=`
> padding 也收、空白字符忽略；非法字符则**报错并指出第几位**（不静默截断 ✓）。

## 设计约定

- **加解密一律走 `Array[int]`（字节）** ✓；字符串只是糖（Leno 的 string 是字节串，二进制经它往返易失真 ✗）。
  ⇒ 文本 ⇄ 字节用 `strings.to_bytes` / `strings.from_bytes` ✓。
- 子模块：`crypto_md5` / `crypto_sha1` / `crypto_sha256` / `crypto_sha512` / `crypto_hmac_sha256` /
  `crypto_chacha20` / `crypto_pbkdf2` / `crypto_aes` 都是 `examples/crypto/*.leno` 的**机械搬运**
  （截断各自 `main()`、一律 `export`，算法代码逐字保留 ✓）⇒ 库里不含"新写但没验证"的实现 ✓；
  `crypto_aes` 末尾追加了 bytes 版接口与 CBC/PKCS7 ✓。
  唯一例外的组合层：`crypto_pbkdf2` **不照抄示例里那份 SHA-256**，而是复用
  `crypto_hmac_sha256.sha256_bytes` / `crypto_sha1.sha1_bytes`（少一份重复实现 = 少一处分叉的 bug 面）。
- **2026-12-01 收编第二批时发现示例本身有两处实现 bug**（都以标准向量为准重写）：
  ① `examples/crypto/tea.leno` / `xtea.leno` 的 32 位字右移用了**带符号** `>>`，最高位为 1 时会补 1
  ⇒ 零密钥零明文算不出 `0x41EA3A0A/0x94BAA940`（必须 `_uint32(v) >> 5`）；
  ② `examples/crypto/rc5.leno` 的密钥扩展把"旋转量 A+B"在**旋转之后**才取，等于用了
  `A + (L[j]+A+B)` ⇒ 与 RFC 2040 的测试向量对不上（要先存 `s_ab` 再旋转）。
  这正是"示例不等于标准"的一次实证：收编时必须配权威向量，不能只做往返自测。
- **第二轮修正（2026-12-01）**：`crypto_poly1305` 与 `crypto_rsa` 最初按"多肢 + 小模数"写，
  理由是"Leno 没有大整数"——**这是错的**：Leno 的 `int` 溢出会**自动提升**（`2^100`、
  `(2^130-5) % p` 都直接算），`maths.pow_mod` 也有 bignum 路径。现在两处都改成直接用大整数：
  Poly1305 就是 `((h+n)*r) % (2^130-5)`，RSA 支持任意位长（测试里 256 位密钥实时生成 0.6s 内跑完）。
- **2026-12-01 P0/P1 补齐**：`random_bytes` 走 **OS CSPRNG**（Windows `BCryptGenRandom`、
  POSIX `/dev/urandom`），取不到就抛错、**不回退 `rands`**（PCG32 不是密码学随机）；
  RSA 素数生成已切到它。另补 HKDF-SHA256 与 HMAC-SHA1/SHA512。
- **仍然缺（有意留待）**：RSA 的 OAEP/PKCS#1 填充与 PEM/DER 互导、Argon2/scrypt、
  SHA-3/BLAKE2、Ed25519/X25519、AES-CTR。另外纯 Leno 吞吐约 **0.2~0.45 MB/s**
  （AEAD 64KB ≈ 300ms）—— 小数据/协议够用，**大文件请 FFI 调 libsodium/OpenSSL**。
- **例外（2026-10-14）**：AES-256 与 GCM **不是**搬运来的（`examples/crypto/` 里没有对应实现），
  是本模块内新写的 —— 因此它们**必须有权威向量兜底**（FIPS-197 单块 + NIST SP 800-38D 用例，
  用 node:crypto 复算一致），不接受"自洽往返"当验收 ✓。
  AES-128 那三个老函数（`key_expansion` / `aes_encrypt_block` / `aes_decrypt_block`）**逐字未动**：
  它们已被现有调用方依赖、也过了向量校验，不做"顺手重构"。
  GCM 用规范里的**右移型参考算法**（大端位串口径）而不是软件常见的"小端整数"版 ——
  位序写错的典型症状是"空输入/单块对得上、一多块全错"，正好躲过小样例。
- `crypto_base64`（原第 5 个子模块）已于 2026-10-07 **删除**：base64 归核心标准库，
  `examples/crypto/base64.leno` 同步删除，调用方（音乐下载器 / Trae签到 / 本库测试）全部改走 `strings.*` ✓

## 验证

`test/test_crypto_vectors.leno`：断言值全部由 **node:crypto 生成**（权威），作为绝对期望值 ✓
`test/test_crypto_extra.leno`（2026-12-01）：SHA-1 / PBKDF2 / ChaCha20 三组，期望值来自
Python `hashlib` 与 **RFC 8439** 官方向量 ✓

| 项 | 向量 |
| --- | --- |
| `md5("abc")` | `900150983cd24fb0d6963f7d28e17f72`（另有 RFC 1321 全套 + 跨块 + 中文 UTF-8 + `md5_bytes` 长度用例）|
| `sha1("abc")` | `a9993e36…9cd0d89d`（另有空串 / 56 字符 / 前狐狸句 / 1000 个 `a` 跨块）|
| `pbkdf2_sha1("password","salt",4096,20)` | `4b007901…65a429c1`（RFC 6070 三条 + 25 字节长口令条）|
| `pbkdf2_sha256("password","salt",4096,32)` | `c5e478d5…aa98134a`（另有 40 字节长口令条 + 非 hLen 整倍数长度）|
| `chacha20_block` | RFC 8439 §2.3.2：nonce `000000090000004a00000000`、counter 1 ⇒ `10f1e7e4…a2503c4e` |
| `chacha20_xor` | RFC 8439 §2.4.2：114 字节明文 ⇒ `6e2e359a…5e42874d`，且解回原文 |
| TEA 零密钥零明文 | 32 轮 ⇒ `0x41EA3A0A` / `0x94BAA940`（另测 ECB+PKCS7 往返、空数据补满块）|
| XTEA 零密钥零明文 | 32 轮 ⇒ `0xDEE9D4D8` / `0xF7131ED9` |
| XXTEA（key=0） | `[0,0]` ⇒ `0x053704AB` / `0x575D8C80`；`[1,2]` ⇒ `0xDF7106C6` / `0x19444E64`；字节入口 `053704ab575d8c80` |
| RC4 | `"Key"/"Plaintext"` ⇒ `bbf316e8d940af0ad3`；`"Wiki"/"pedia"` ⇒ `1021bf0420`；RFC 6229 前 4 字节 `b2396305` |
| RC5（RFC 2040） | 零密钥零明文、12 轮 ⇒ 字值 `0xEEDBA521` / `0x6D8F4B15`（RFC 表按字节写为 `21A5DBEE154B8F6D`）|
| Speck64/128 | key `0001020308090a0b1011121318191a1b`、pt `7465723b2d437574` ⇒ ct `48a56f8c8b024e45`（即文档向量 `8c6fa548/454e028b` 的小端字节序）|
| Vigenère | `LEMON` + `ATTACKATDAWN` ⇒ `LXFOPVEFRNHR`；大小写/非字母保留、且不消耗密钥位 |
| Poly1305 | RFC 8439 §2.5.2 ⇒ `a8061dc1305136c6c22b8baf0c0127a9`；空消息 ⇒ 标签等于 `s`（key 后 16 字节）|
| ChaCha20-Poly1305 | RFC 8439 §2.8.2：114 字节明文 + AAD ⇒ 密文 `d31a8d34…6ec64b6116`、标签 `1ae10b59…d0600691`；改密文或改 AAD 都**抛错** |
| RSA | **已移出模块**：实现与向量见 `examples/crypto/rsa.leno`（教科书密钥 n=3233 等） |
| `random_bytes` | 长度正确、两次调用不同、非全零；`random_hex(n).len() == 2n` |
| HMAC-SHA1 | RFC 2202 用例 1（key `0b`×20、"Hi There" ⇒ `b6173186…46be00`）|
| HMAC-SHA512 | RFC 4231 用例 1 ⇒ `87aa7cde…3a126854` |
| HKDF-SHA256 | RFC 5869 用例 1（PRK `07770936…c2b3e5`、OKM `3cb25f25…185865`）与用例 3（空 salt/info）|
| HKDF 长度边界 | 1 / 32 / 33 字节；33 字节的前 32 字节与 32 字节结果一致 |
| `sha256("abc")` | `ba7816bf…20015ad` |
| `sha512("abc")` | `ddaf35a1…fa54ca49f` |
| `hmac_sha256("key","msg")` | `2d93cbc1…bb1b8c628` |
| `strings.to_base64(strings.from_bytes([0,1,2,253,254,255]))` | `AAEC/f7/` |
| AES-128-CBC 往返 | key=`0123456789abcdef`、iv=`abcdef0123456789`、明文=`hello leno crypto`、密文=`fd0ebb65…f6fb4a09` |
| AES-128 / AES-256 单块 | FIPS-197 附录 C.1 / C.3：`69c4e0d8…b4c55a` / `8ea2b7ca…4b496089`（**单向**期望值，自洽往返测不出密钥扩展写错）|
| GCM（AES-256） | SP 800-38D 用例 13/14（全零 key/iv：空明文与 16 字节明文）、用例 15（60 字节明文 + 20 字节 AAD，密文与标签都锁）|
| GCM（AES-128） | 同一组参数的用例 3（`42831ec2…` / 标签 `5bc94fbc…`）—— 证明"按密钥长度自动选"两条都对 |
| GCM 非 12 字节 IV | 16 字节 IV 的通用 J0 路径（key/iv 全零、16 字节明文）⇒ 密文 + 标签 |
| GCM 应用形态 | key=sha256(密钥串)、12 字节 nonce、AAD=`WB-AAD\0\|0x01\|lp('WBEV1')\|lp('sym-v1')\|0,0,0,1\|lp(keyId)\|2,0,0`、275 字节明文 ⇒ 密文/标签/往返 |
| GCM 拒绝篡改 | 标签 / 密文 / AAD / 密钥 任一被改、密钥长度非法 ⇒ **必须抛错**（不许交付明文）|

```bash
build\leno.exe leno_module\LenoCrypto\test\test_crypto_vectors.leno
```

## 现状 / 待做（2026-12-01 按代码核对）

- ✅ 已收录（**算法全部在原生库 crypto_native.dll**，纯 Leno 参考实现见 examples/crypto/）：
  MD5、SHA-1、SHA-256、SHA-512、HMAC-SHA1/256/512、PBKDF2（HMAC-SHA1 / HMAC-SHA256）、
  **HKDF-SHA256**、**CSPRNG（`random_bytes`）**、ChaCha20、Poly1305、**ChaCha20-Poly1305 AEAD**、
  TEA / XTEA / XXTEA、RC4、RC5、Speck64/128、Vigenère、
  AES-128（ECB/CBC/PKCS7）、**AES-256（ECB 单块 + GCM）**；base64 与文本⇄字节归核心标准库 `strings`
  - **RSA 不在模块里**（2026-12-02 移出）：它的价值在 OAEP/PKCS#1 + PEM 互通，不在性能；
    完整实现留在 `examples/crypto/rsa.leno`
  - 2026-12-01 新收录：`sha1`、`pbkdf2_*`、`chacha20_*`、`tea_*` / `xtea_*` / `xxtea_*`、
    `rc4` / `rc5_*`、`speck_*`、`vigenere_*`、`poly1305(_verify)`、
    `chacha20_poly1305_seal/open`、`rsa_*`（密钥生成 / 加解密 / 签名验签）。
    ⚠ TEA/XTEA/XXTEA/RC4/RC5/Speck/Vigenère 都属"过时或教学向"，新设计用 AES-GCM / ChaCha20-Poly1305
- ✅ `examples/crypto/` 里的加密**示例已全部收编并删除**（收编即删，避免两边实现分叉）；
  目录里只剩 `caesar`（凯撒替换演示）、`chacha20_1/2`（早期变体）、`file_encrypt`（用法示例）、
  `aes128` / `md5` / `sha256` / `sha512` / `hmac_sha256`（保留的最初几份示例）
- ⏳ 性能：`sha512_bytes` 里两个循环目前较慢（每轮都有 `OP_CAST_INT` 的开销，结果正确）⇒
- ⏳ 性能：`sha512_bytes` 里两个循环目前较慢（每轮都有 `OP_CAST_INT` 的开销，结果正确）⇒
  见 `docs/待办_易用性痛点（TraeSign 移植实录）.md` 的 J1 —— **已评估、结论是暂缓**：
  该热路径 JIT 零收益（39.88s vs 关 JIT 38.38s），修法是 `OP_CAST_INT` 的整数来源通道，
  要动 JIT，不在本模块里改
- ⏳ 性能（GCM）：实测 **1365 字节 seal ≈ 27 ms**（50 次合计 1373 ms；其中 GHASH 约 10 ms，
  其余是 AES-256 的 14 轮 × 86 个块，逐轮都在新建 `Array[int]`）。对"每次运行解一次凭据"
  这种用量完全够用；真要提速，方向是**表驱动 + 就地改 state**（现在每轮 `sub_bytes`/`shift_rows`
  都分配新数组），但那属于重写核，得先有基准再动 —— 与 J1 同一条思路：别为"看起来快"改算法
- ⏳ 可用性：GCM 目前只输出 16 字节标签（规范允许 4~16 字节截断），`aes_gcm_seal` 没有
  `tag_len` 参数、`aes_gcm_open` 也按 16 字节校验；需要短标签时再补参数

## API 总表（2026-12-13 由 tools/api_docs_gen.leno 从源码补记）

> 签名直接取自 `LenoCrypto/lib/*.leno` 的 `export func`（含默认值/可空/泛型）；
> 说明按源码实际语义补齐（含返回类型、失败语义、关键约束）。要改细节直接改本表。

| 函数 | 签名 | 说明 |
|---|---|---|
| `sha256_bytes` | `sha256_bytes(Array[int] msg):Array[int]` | 计算 SHA-256 摘要，返回 32 字节；依赖原生库 crypto_native，未加载则抛错（`sha256` 是它的 hex 字符串版） |
| `sha512_bytes` | `sha512_bytes(Array[int] msg):Array[int]` | 计算 SHA-512 摘要，返回 64 字节；未加载原生库则抛错（`sha512` 是 hex 字符串版） |
| `sha1_bytes` | `sha1_bytes(Array[int] msg):Array[int]` | 计算 SHA-1 摘要，返回 20 字节；仅用于兼容旧协议，新代码优先 SHA-256 |
| `md5_bytes` | `md5_bytes(Array[int] msg):Array[int]` | 计算 MD5 摘要，返回 16 字节；仅用于兼容旧协议，不用于安全用途 |
| `hmac_sha256_bytes` | `hmac_sha256_bytes(Array[int] key_bytes, string message):string` | HMAC-SHA256：key 为字节数组、message 为字符串，返回 32 字节摘要的 hex 字符串（注意返回类型是 string，不是字节数组） |
| `hmac_sha1_bytes` | `hmac_sha1_bytes(Array[int] key, Array[int] msg):Array[int]` | HMAC-SHA1：key 与 msg 都是字节数组，返回 20 字节摘要 |
| `hmac_sha512_bytes` | `hmac_sha512_bytes(Array[int] key, Array[int] msg):Array[int]` | HMAC-SHA512：key 与 msg 都是字节数组，返回 64 字节摘要 |
| `pbkdf2_sha256_bytes` | `pbkdf2_sha256_bytes(Array[int] password, Array[int] salt, int iterations, int dk_len):Array[int]` | PBKDF2-HMAC-SHA256 派生 dk_len 字节密钥；口令与盐都是字节数组，iterations 必须 > 0 |
| `pbkdf2_sha1_bytes` | `pbkdf2_sha1_bytes(Array[int] password, Array[int] salt, int iterations, int dk_len):Array[int]` | PBKDF2-HMAC-SHA1 派生 dk_len 字节密钥；接口同 pbkdf2_sha256_bytes，仅伪随机函数换成 SHA1 |
| `constant_time_equal` | `constant_time_equal(any a, any b): bool` | 常量时间比较：等长时逐字节累计所有差异；长度不同立即返回（长度本身不是秘密）。 接受 string（按原始字节）或 Array[int]，便于比较 hex 文本或解码后的摘要。 |
| `hash_password` | `hash_password(string password, int iterations = 600000): string` | 生成口令哈希串 `pbkdf2-sha256$迭代次数$16字节盐hex$32字节摘要hex`；每次随机生成新盐，iterations 默认 60 万且必须在 1..2147483647 |
| `verify_password` | `verify_password(string password, string encoded): bool` | 校验口令是否匹配哈希串；先校验编码格式（畸形/不支持算法明确抛错，不伪装成"密码错误"），再常量时间比较摘要，匹配返回 true |
| `password_needs_rehash` | `password_needs_rehash(string encoded, int iterations = 600000): bool` | 判断已存哈希的迭代次数是否低于目标值、需要重新 hash；只解析编码不碰原生库，格式非法抛错 |
| `hkdf_sha256_extract` | `hkdf_sha256_extract(Array[int] salt, Array[int] ikm):Array[int]` | HKDF-SHA256：extract = HMAC(salt, ikm)；expand 按 RFC 5869 在门面组合（不是新算法） |
| `hkdf_sha256_expand` | `hkdf_sha256_expand(Array[int] prk, Array[int] info, int length):Array[int]` | HKDF 的 expand 步：从伪随机密钥 prk + 上下文 info 派生 length 字节（RFC 5869）；length 必须 > 0，超过 255 块抛错 |
| `hkdf_sha256` | `hkdf_sha256(Array[int] salt, Array[int] ikm, Array[int] info, int length):Array[int]` | HKDF-SHA256 一步到位：extract（salt+ikm）再 expand（info）派生 length 字节密钥 |
| `poly1305` | `poly1305(Array[int] key, Array[int] msg):Array[int]` | 计算 Poly1305 消息认证标签，返回 16 字节；需配合一次性密钥使用 |
| `poly1305_verify` | `poly1305_verify(Array[int] tag1, Array[int] tag2):bool` | 常量时间比较两个 Poly1305 标签（等长且逐字节相同才 true），长度不同直接 false |
| `chacha20_poly1305_seal` | `chacha20_poly1305_seal(Array[int] key, Array[int] nonce, Array[int] aad, Array[int] pt):Array[int]` | ChaCha20-Poly1305 AEAD 加密：输入密钥/nonce/附加认证数据 aad/明文，返回密文+16字节认证标签 |
| `chacha20_poly1305_open` | `chacha20_poly1305_open(Array[int] key, Array[int] nonce, Array[int] aad, Array[int] sealed):Array[int]` | ChaCha20-Poly1305 AEAD 解密：校验 aad 与标签，密文被改或密钥/nonce 不对则抛错，成功返回明文 |
| `tea_encrypt_block` | `tea_encrypt_block(int v0, int v1, int k0, int k1, int k2, int k3):Array[int]` | TEA 加密单个 64 位块（v0/v1 两个半块 + 4 个 32 位密钥字），返回 2 个 32 位字；块级原语，整段数据用 tea_ecb_encrypt |
| `tea_decrypt_block` | `tea_decrypt_block(int v0, int v1, int k0, int k1, int k2, int k3):Array[int]` | TEA 解密单个 64 位块，参数同 tea_encrypt_block |
| `tea_ecb_encrypt` | `tea_ecb_encrypt(Array[int] key, Array[int] data):Array[int]` | TEA 以 ECB 模式加密整段字节数据（key 为字节数组），失败（参数/填充非法）抛错 |
| `tea_ecb_decrypt` | `tea_ecb_decrypt(Array[int] key, Array[int] ct):Array[int]` | TEA ECB 解密，参数与失败语义同 tea_ecb_encrypt |
| `xtea_encrypt_block` | `xtea_encrypt_block(int v0, int v1, int k0, int k1, int k2, int k3):Array[int]` | XTEA 加密单个 64 位块（TEA 的改进版），参数与返回同 tea_encrypt_block |
| `xtea_decrypt_block` | `xtea_decrypt_block(int v0, int v1, int k0, int k1, int k2, int k3):Array[int]` | XTEA 解密单个 64 位块，参数同 xtea_encrypt_block |
| `xtea_ecb_encrypt` | `xtea_ecb_encrypt(Array[int] key, Array[int] data):Array[int]` | XTEA 以 ECB 模式加密整段字节数据 |
| `xtea_ecb_decrypt` | `xtea_ecb_decrypt(Array[int] key, Array[int] ct):Array[int]` | XTEA ECB 解密，参数与失败语义同 xtea_ecb_encrypt |
| `xxtea_encrypt_words` | `xxtea_encrypt_words(Array[int] v, Array[int] key):Array[int]` | XXTEA 加密字数组（v 是按大端打包的 32 位字），返回解密后可还原的字数组 |
| `xxtea_decrypt_words` | `xxtea_decrypt_words(Array[int] v, Array[int] key):Array[int]` | XXTEA 解密字数组，参数同 xxtea_encrypt_words |
| `xxtea_encrypt` | `xxtea_encrypt(Array[int] key, Array[int] data):Array[int]` | XXTEA 加密字节数据；C 版要求长度为 4 的倍数且 ≥ 8，门面会自动补 0 对齐后再调用 |
| `xxtea_decrypt` | `xxtea_decrypt(Array[int] key, Array[int] data):Array[int]` | XXTEA 解密字节数据；输入须为 xxtea_encrypt 的输出（含补 0），失败抛错 |
| `rc4` | `rc4(Array[int] key, Array[int] data):Array[int]` | RC4 流加密（加解密同一函数，再调一次即还原）；密钥不能为空，否则抛错 |
| `rc5_key_schedule` | `rc5_key_schedule(int k0, int k1, int k2, int k3):Array[int]` | RC5 密钥扩展：4 个 32 位密钥字 → 26 个轮字，供 rc5_encrypt_block/decrypt_block 的 rk 参数使用 |
| `rc5_encrypt_block` | `rc5_encrypt_block(int a, int b, int k0, int k1, int k2, int k3):Array[int]` | RC5 加密单个 64 位块（a/b 两半 + 4 个密钥字），返回 2 个 32 位字 |
| `rc5_decrypt_block` | `rc5_decrypt_block(int a, int b, int k0, int k1, int k2, int k3):Array[int]` | RC5 解密单个 64 位块，参数同 rc5_encrypt_block |
| `rc5_ecb_encrypt` | `rc5_ecb_encrypt(Array[int] key, Array[int] data):Array[int]` | RC5 以 ECB 模式加密整段字节数据 |
| `rc5_ecb_decrypt` | `rc5_ecb_decrypt(Array[int] key, Array[int] ct):Array[int]` | RC5 ECB 解密，参数与失败语义同 rc5_ecb_encrypt |
| `speck_key_schedule` | `speck_key_schedule(Array[int] key):Array[int]` | Speck 密钥扩展：字节数组密钥 → 27 个 32 位轮字（按小端打包），供 speck_encrypt_block/decrypt_block 使用 |
| `speck_encrypt_block` | `speck_encrypt_block(int x, int y, Array[int] rk):Array[int]` | Speck 加密单个 64 位块（x/y 两半 + 轮字数组 rk），返回 2 个 32 位字 |
| `speck_decrypt_block` | `speck_decrypt_block(int x, int y, Array[int] rk):Array[int]` | Speck 解密单个 64 位块，参数同 speck_encrypt_block |
| `speck_encrypt` | `speck_encrypt(Array[int] key, Array[int] data):Array[int]` | Speck 加密整段字节数据（内部做密钥扩展 + ECB 模式） |
| `speck_decrypt` | `speck_decrypt(Array[int] key, Array[int] data):Array[int]` | Speck 解密整段字节数据，参数与失败语义同 speck_encrypt |
| `vigenere_encrypt` | `vigenere_encrypt(string key, string text):string` | Vigenère 维吉尼亚古典密码加密：按字母表位移，密钥不含字母时抛错；只对字母做变换 |
| `vigenere_decrypt` | `vigenere_decrypt(string key, string ciphertext):string` | Vigenère 解密（反向位移），参数与失败语义同 vigenere_encrypt |
| `hex_to_bytes` | `hex_to_bytes(string hex):Array[int]` | 十六进制字符串 → 字节数组（如 "0a1b" → [10,27]）；不依赖原生库 |
| `bytes_to_hex` | `bytes_to_hex(Array[int] data):string` | 字节数组 → 小写十六进制字符串（hex_to_bytes 的逆操作） |
| `pkcs7_pad_bytes` | `pkcs7_pad_bytes(Array[int] data, int block):Array[int]` | PKCS#7 填充：把数据补到 block 的整数倍长度，每字节填充值等于填充长度 |
| `pkcs7_unpad_bytes` | `pkcs7_unpad_bytes(Array[int] data, int block):Array[int]` | 去除 PKCS#7 填充；长度非块整数倍或填充值非法时抛错 |
| `aes_encrypt_block` | `aes_encrypt_block(Array[int] plaintext, Array[int] key):Array[int]` | AES 加密单个 16 字节块；key 长度须 16/32 字节，否则抛错（即 AES-128/AES-256 块原语） |
| `aes_decrypt_block` | `aes_decrypt_block(Array[int] ciphertext, Array[int] key):Array[int]` | AES 解密单个 16 字节块，密钥约束与失败语义同 aes_encrypt_block |
| `aes128_cbc_encrypt_bytes` | `aes128_cbc_encrypt_bytes(Array[int] key16, Array[int] iv16, Array[int] pt):Array[int]` | AES-128-CBC 加密：16 字节密钥 + 16 字节 IV，内部做 PKCS7 填充，返回密文字节 |
| `aes128_cbc_decrypt_bytes` | `aes128_cbc_decrypt_bytes(Array[int] key16, Array[int] iv16, Array[int] ct):Array[int]` | AES-128-CBC 解密并去填充；长度或 PKCS7 填充非法时抛错 |
| `aes128_cbc_encrypt_str` | `aes128_cbc_encrypt_str(Array[int] key16, Array[int] iv16, string plaintext):Array[int]` | aes128_cbc_encrypt_bytes 的字符串入口：明文按字节串加密，返回密文字节数组 |
| `aes128_cbc_decrypt_str` | `aes128_cbc_decrypt_str(Array[int] key16, Array[int] iv16, Array[int] ct):string` | aes128_cbc_decrypt_bytes 的字符串出口：解密后按字节串还原为 string |
| `aes256_encrypt_block` | `aes256_encrypt_block(Array[int] plaintext, Array[int] key32):Array[int]` | AES-256 加密单个 16 字节块（key32 必须是 32 字节）；与 aes_encrypt_block 共用原生实现 |
| `aes256_decrypt_block` | `aes256_decrypt_block(Array[int] ciphertext, Array[int] key32):Array[int]` | AES-256 解密单个 16 字节块，密钥约束与失败语义同 aes256_encrypt_block |
| `aes_gcm_seal` | `aes_gcm_seal(Array[int] key, Array[int] nonce, Array[int] aad, Array[int] pt):Array[int]` | AES-GCM 认证加密：返回密文+16字节标签；nonce 每次必须唯一，重复会破坏安全性 |
| `aes_gcm_open` | `aes_gcm_open(Array[int] key, Array[int] nonce, Array[int] aad, Array[int] sealed):Array[int]` | AES-GCM 解密并校验标签：密文太短或标签校验失败抛错，成功返回明文 |
| `gcm_tag_bytes` | `gcm_tag_bytes(Array[int] key, Array[int] nonce, Array[int] aad, Array[int] ct):Array[int]` | 单独计算 AES-GCM 的 16 字节认证标签（用于"密文与标签分开存储"的场景） |
| `gcm_open_parts` | `gcm_open_parts(Array[int] key, Array[int] nonce, Array[int] aad, Array[int] ct, Array[int] tag):Array[int]` | 标签与密文分开给时的 AES-GCM 解密：内部把 ct+tag 拼接后交给 aes_gcm_open |
| `random_hex` | `random_hex(int n):string` | 生成 n 个系统随机字节并返回其 hex 字符串（长度 2n）；n≤0 时返回空串 |
| `isFastAvailable` | `isFastAvailable():bool` | 原生库 crypto_native 是否成功加载且版本可用（不抛错，只返回状态） |
| `fastLoadError` | `fastLoadError():string` | 原生库加载失败的原因串；可用时为空串 |
| `load_error` | `load_error(): string` | 诊断用：为什么没加载上（可用时为空串） |
| `available` | `available(): bool` | 同 isFastAvailable：crypto_fast 判定原生库是否加载成功且版本可用 |
| `aead_seal` | `aead_seal(Array[int] key, Array[int] nonce, Array[int] aad, Array[int] pt): Array[int]` | ChaCha20-Poly1305 底层加密（crypto_fast 直出）：返回密文+16字节标签，失败抛错 |
| `aead_open` | `aead_open(Array[int] key, Array[int] nonce, Array[int] aad, Array[int] sealed): Array[int]` | ChaCha20-Poly1305 底层解密（crypto_fast 直出）：密文太短或标签校验失败抛错，成功返回明文 |
| `aes_cbc_encrypt` | `aes_cbc_encrypt(Array[int] key, Array[int] iv, Array[int] pt): Array[int]` | AES-CBC 底层加密（crypto_fast 直出）：key 长度 16/32 字节由调用方保证，内部含填充 |
| `aes_cbc_decrypt` | `aes_cbc_decrypt(Array[int] key, Array[int] iv, Array[int] ct): Array[int]` | AES-CBC 底层解密（crypto_fast 直出）：密文为空或填充非法抛错 |
| `vigenere` | `vigenere(string key, string text, int dir): string` | Vigenère 底层实现（crypto_fast 直出）：dir=1 加密、-1 解密；密钥为空或不含字母时抛错 |
| `pbkdf2` | `pbkdf2(int alg, Array[int] pw, Array[int] salt, int iters, int dklen): Array[int]` | PBKDF2 底层实现（crypto_fast 直出）：alg=1 SHA1 / 2 SHA256，派生 dklen 字节 |
| `hkdf` | `hkdf(Array[int] salt, Array[int] ikm, Array[int] info, int outlen): Array[int]` | HKDF 底层实现（crypto_fast 直出）：extract+expand 一步派生 outlen 字节 |
| `gcm_tag` | `gcm_tag(Array[int] key, Array[int] nonce, Array[int] aad, Array[int] ct): Array[int]` | AES-GCM 标签底层计算（crypto_fast 直出）：返回 16 字节标签 |
| `tea_block` | `tea_block(int enc, string key16, string in8): Array[int]` | TEA 底层块原语（crypto_fast 直出）：enc=1 加密/0 解密，key16 为 16 字节密钥串、in8 为 8 字节输入，返回 8 字节 |
| `xtea_block` | `xtea_block(int enc, string key16, string in8): Array[int]` | XTEA 底层块原语（crypto_fast 直出），参数与返回同 tea_block |
| `rc5_block` | `rc5_block(int enc, string key16, string in8): Array[int]` | RC5 底层块原语（crypto_fast 直出），参数与返回同 tea_block |
| `speck_block` | `speck_block(int enc, string rk108, string in8): Array[int]` | Speck 底层块原语（crypto_fast 直出）：rk108 为 108 字节轮字串（由 speck_schedule 产出），enc=1/0 |
| `rc5_schedule` | `rc5_schedule(string key16): Array[int]` | RC5 底层密钥扩展（crypto_fast 直出）：16 字节密钥 → 26 个 32 位轮字 |
| `speck_schedule` | `speck_schedule(string key16): Array[int]` | Speck 底层密钥扩展（crypto_fast 直出）：16 字节密钥 → 27 个 32 位轮字（108 字节） |