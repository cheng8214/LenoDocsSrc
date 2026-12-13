> 📦 **扩展模块**（非语言内置标准库）· 包名 `LenoImage` · import 名 "Image"
> 源 README：`Leno/build/leno_module/LenoImage/README.md`（本页是同步副本，改请改源）

# LenoImage v0.4.0

Leno 的图像处理模块。**2026-12-03 起像素操作与编解码全部走原生 `image_native`**
（stb_image 解码 + stb_image_write 编码），Leno 侧只保留 `Image` 数据模型与门面。

```leno
import "Image" as img
use img.Image

Image t = img.newImage(64, 64)
t.fill(255, 0, 0, 255)

// 缩放 / 几何
Image s = img.scaleToLongEdge(t, 32, false)
Image c = img.crop(s, 0, 0, 16, 16)
Image r = img.rotate90(c)

// 编解码（自动识别格式）
var d = img.decodeAutoFile("in.png")      // PNG/JPEG/GIF/BMP/TGA/PSD/HDR
if d.isOk() { files.write("out.jpg", img.encodeJPEG(d.val, 90).val) }
img.encodeAutoFile(d.val, "out.png")      // 按扩展名：.jpg/.jpeg ⇒ JPEG，其它 ⇒ PNG
```

## 支持格式

| 方向 | 格式 |
|---|---|
| 解码 `decodeAuto` / `decodePNG*` | **PNG / JPEG / GIF / BMP / TGA / PSD / HDR**（stb_image）+ **WebP**（libwebp 解码静态编入） |
| 编码 `encodePNG` / `encodeJPEG` / `encodeBMP` | PNG、JPEG（质量 1–100）、BMP（32bpp） |
| 动画 | `decodeGif` / `decodeGifFile` ⇒ `[{image, delay}]`（自写 GIF 解码：多帧/延迟/处置方式） |
| ✅ WebP | 静态解码（libwebp 解码源码**编进 image_native.dll**，不需要外部 libwebp DLL） |

## API

- 构造：`newImage(w,h)` / `fromPixels(w,h,px)` / `clone`
- 缩放：`resize(src,dw,dh,mode)`（`MODE_BOX=0` 面积平均 / `MODE_BILINEAR=1` / `MODE_NEAREST=2`）、
  `resizeAuto` / `scaleToLongEdge` / `scaleToFit`
- 几何：`crop` / `flipH` / `flipV` / `rotate90/180/270`
- 绘制：`blit` / `blitAlpha` / `drawRect`（只画边框）/ `fillCircle` / `line` / `toGray` / `invert`
- 编解码：`decodeAuto` / `decodeAutoFile` / `decodeAutoOriented(File)`（按 EXIF Orientation 自动转正）/
  `encodePNG` / `encodePNGFile` / `encodeJPEG` / `encodeBMP` / `encodeAutoFile`（.jpg/.bmp/其它⇒png）
- 动画：`decodeGif` / `decodeGifFile`（多帧 + 每帧延迟 ms）
- 诊断：`isNativeAvailable()`

## 性能（1024×768，Windows x64）

| 操作 | 之前（纯 Leno） | 现在（native） |
|---|---|---|
| `encodePNG` | 1801 ms | **47 ms** |
| `decodePNG` | 382 ms | **28 ms** |
| `encodeJPEG`(90) | — | **20 ms** |
| `decodeJPEG` | — | **25 ms** |

## 原生层

- 源码：`LenoMoudleSrc/LenoImage/src`（`image_native.c` + `gif_decode.c` + `libwebp/` 解码子集 + 官方 stb 头）
- 构建：`build_dll.bat` → `lib/win/image_native.dll`（~570 KB，含 libwebp 解码）
- 缓冲口径：**BGRA8888**、紧凑（pitch = w*4），与 `Image.px` 一致
- 库缺失 ⇒ 直接抛错（无纯 Leno 回退）；纯 Leno 实现归档在 `examples/image/pure_impl/` 作参考

## 验证

```bat
build\leno.exe build\leno_module\LenoImage\test\test_image.leno
```

9 组：构造 / 读写 / 缩放（含未知 mode 抛错）/ 几何 / PNG 往返 / 绘制 / 写文件错误信息。
另外与 Python PIL 做过双向互通（Leno 写 PNG/JPEG → PIL 读，PIL 写 BMP → Leno 读）。

## API 总表（2026-12-13 由 tools/api_docs_gen.leno 从源码补记）

> 签名直接取自 `LenoImage/lib/*.leno` 的 `export func`（含默认值/可空/泛型），
> 说明取函数上方注释；**没有注释的留空，未编造语义**。人工补细节时直接改本表。

| 函数 | 签名 | 说明 |
|---|---|---|
| `newImage` | `newImage(int w, int h): Image` | ==================== 构造 ==================== |
| `fromPixels` | `fromPixels(int w, int h, Array[int] px): Image` |  |
| `clone` | `clone(Image src): Image` |  |
| `resize` | `resize(Image src, int dw, int dh, int mode): Image` | ==================== 缩放 ==================== mode: 0=BOX（面积平均，缩略图最干净）/ 1=BILINEAR / 2=NEAREST |
| `resizeAuto` | `resizeAuto(Image src, int dw, int dh, bool pxArt): Image` |  |
| `scaleToLongEdge` | `scaleToLongEdge(Image src, int longEdge, bool pxArt): Image` |  |
| `scaleToFit` | `scaleToFit(Image src, int maxW, int maxH, bool pxArt): Image` |  |
| `blit` | `blit(Image dst, Image src, int x, int y)` | ==================== 绘制 ==================== |
| `blitAlpha` | `blitAlpha(Image dst, Image src, int x, int y)` |  |
| `fillCircle` | `fillCircle(Image img, int cx, int cy, int r, int cr, int cg, int cb, int ca)` |  |
| `drawRect` | `drawRect(Image img, int x0, int y0, int x1, int y1, int cr, int cg, int cb, int ca)` | 只画边框（与旧实现一致：内部不填充） |
| `line` | `line(Image img, int x0, int y0, int x1, int y1, int cr, int cg, int cb, int ca)` |  |
| `toGray` | `toGray(Image src): Image` |  |
| `invert` | `invert(Image src): Image` |  |
| `crop` | `crop(Image src, int x, int y, int w, int h): Image` | ==================== 几何 ==================== |
| `flipH` | `flipH(Image src): Image` |  |
| `flipV` | `flipV(Image src): Image` |  |
| `rotate90` | `rotate90(Image src): Image` |  |
| `rotate180` | `rotate180(Image src): Image` |  |
| `rotate270` | `rotate270(Image src): Image` |  |
| `decodeAuto` | `decodeAuto(string data): Result[Image]` | 自动识别格式（PNG/JPEG/GIF/BMP/TGA/WebP/PSD/HDR） |
| `decodeAutoFile` | `decodeAutoFile(string path): Result[Image]` |  |
| `decodeAutoOriented` | `decodeAutoOriented(string data): Result[Image]` | 兼容旧名（原来只支持 PNG；现在任何 stb 支持的格式都行） 按 EXIF Orientation 自动转正（手机拍的 JPEG 常见 6/8；非 JPEG 或读不到 ⇒ 原样） |
| `decodeAutoOrientedFile` | `decodeAutoOrientedFile(string path): Result[Image]` |  |
| `decodePNGFile` | `decodePNGFile(string path): Result[Image]` |  |
| `encodePNGNoFilter` | `encodePNGNoFilter(Image img): Result[string]` |  |
| `encodePNGWithFilter` | `encodePNGWithFilter(Image img, int filter): Result[string]` |  |
| `encodePNGFile` | `encodePNGFile(Image img, string path): Result[bool]` |  |
| `encodeAutoFile` | `encodeAutoFile(Image img, string path): Result[bool]` | 按扩展名保存（.jpg/.jpeg ⇒ JPEG 90，其它 ⇒ PNG） |
| `isNativeAvailable` | `isNativeAvailable(): bool` |  |
| `decodeGif` | `decodeGif(string data): Result[Array[Dict]]` | ==================== GIF 多帧 ==================== 返回 [{image: Image, delay: 毫秒}]；不是 GIF 或解码失败 ⇒ Result 错误 |
| `decodeGifFile` | `decodeGifFile(string path): Result[Array[Dict]]` |  |
| `available` | `available(): bool` |  |
| `loadError` | `loadError(): string` |  |
| `decode` | `decode(string data): Dict` | ==================== 编解码 ==================== 返回 {ok, w, h, px}（失败 ok=false，err 在调用方补） |
| `encode_png` | `encode_png(Array[int] px, int w, int h): string` |  |
| `encode_jpeg` | `encode_jpeg(Array[int] px, int w, int h, int quality): string` |  |
| `flip_h` | `flip_h(Array[int] px, int w, int h): Array[int]` |  |
| `flip_v` | `flip_v(Array[int] px, int w, int h): Array[int]` |  |
| `rot90` | `rot90(Array[int] px, int w, int h): Array[int]` |  |
| `rot180` | `rot180(Array[int] px, int w, int h): Array[int]` |  |
| `rot270` | `rot270(Array[int] px, int w, int h): Array[int]` |  |
| `fill_rect` | `fill_rect(Array[int] px, int w, int h, int x0, int y0, int x1, int y1, int r, int g, int b, int a): Array[int]` | ==================== 绘制（原地修改：拷入 → C 改 → 读出）==================== |
| `fill_circle` | `fill_circle(Array[int] px, int w, int h, int cx, int cy, int rad, int r, int g, int b, int a): Array[int]` |  |
| `blit_opaque` | `blit_opaque(Array[int] dstpx, int dw, int dh, Array[int] srcpx, int sw, int sh, int dx, int dy): Array[int]` |  |
| `blit_alpha` | `blit_alpha(Array[int] dstpx, int dw, int dh, Array[int] srcpx, int sw, int sh, int sx, int sy, int cw, int ch, int dx, int dy): Array[int]` |  |
| `to_gray` | `to_gray(Array[int] px, int w, int h): Array[int]` |  |
| `decode_gif` | `decode_gif(string data): Dict` | ==================== GIF 多帧 ==================== 返回 {ok, w, h, frames:[{px, delay}]}；delay 单位毫秒 |
| `encode_bmp` | `encode_bmp(Array[int] px, int w, int h): string` | ==================== BMP / BOX 缩放 / EXIF ==================== |
| `resize_box` | `resize_box(Array[int] px, int sw, int sh, int dw, int dh): Array[int]` |  |
| `jpeg_orientation` | `jpeg_orientation(string data): int` | JPEG EXIF 方向（1=正常；3=180°；6=顺时针 90°；8=逆时针 90°；其它少数情况按 1 处理） |