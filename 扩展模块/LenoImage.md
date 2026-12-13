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

> 签名直接取自 `LenoImage/lib/*.leno` 的 `export func`（含默认值/可空/泛型）；
> 说明按源码实际语义补齐（含返回与失败语义）。要改细节直接改本表。

| 函数 | 签名 | 说明 |
|---|---|---|
| `newImage` | `newImage(int w, int h): Image` | 构造 Image 对象：新建 w×h 的空白图像 |
| `fromPixels` | `fromPixels(int w, int h, Array[int] px): Image` | 从像素数组 px 构造 w×h 的 Image |
| `clone` | `clone(Image src): Image` | 复制图像 src，返回独立副本 |
| `resize` | `resize(Image src, int dw, int dh, int mode): Image` | 缩放 src 到 dw×dh；mode: 0=BOX（面积平均，缩略图最干净）/ 1=BILINEAR / 2=NEAREST |
| `resizeAuto` | `resizeAuto(Image src, int dw, int dh, bool pxArt): Image` | 缩放 src 到 dw×dh，pxArt=true 时用 NEAREST 保像素画风 |
| `scaleToLongEdge` | `scaleToLongEdge(Image src, int longEdge, bool pxArt): Image` | 等比缩放使最长边为 longEdge，pxArt 控制是否保像素画风 |
| `scaleToFit` | `scaleToFit(Image src, int maxW, int maxH, bool pxArt): Image` | 等比缩放使图像装进 maxW×maxH 方框内（不变形） |
| `blit` | `blit(Image dst, Image src, int x, int y)` | 把 src 不透明地绘制到 dst 的 (x,y) 处 |
| `blitAlpha` | `blitAlpha(Image dst, Image src, int x, int y)` | 把 src 按 alpha 混合绘制到 dst 的 (x,y) 处 |
| `fillCircle` | `fillCircle(Image img, int cx, int cy, int r, int cr, int cg, int cb, int ca)` | 在 img 上以 (cx,cy) 为圆心、r 为半径画实心圆（颜色 cr/cg/cb/ca） |
| `drawRect` | `drawRect(Image img, int x0, int y0, int x1, int y1, int cr, int cg, int cb, int ca)` | 只画边框（与旧实现一致：内部不填充） |
| `line` | `line(Image img, int x0, int y0, int x1, int y1, int cr, int cg, int cb, int ca)` | 在 img 上从 (x0,y0) 到 (x1,y1) 画直线（指定 RGBA 颜色） |
| `toGray` | `toGray(Image src): Image` | 把 src 转成灰度图 |
| `invert` | `invert(Image src): Image` | 把 src 反色（每个通道取反） |
| `crop` | `crop(Image src, int x, int y, int w, int h): Image` | 从 src 的 (x,y) 处裁出 w×h 区域 |
| `flipH` | `flipH(Image src): Image` | 水平翻转 src（左右镜像） |
| `flipV` | `flipV(Image src): Image` | 垂直翻转 src（上下镜像） |
| `rotate90` | `rotate90(Image src): Image` | 顺时针旋转 src 90° |
| `rotate180` | `rotate180(Image src): Image` | 旋转 src 180° |
| `rotate270` | `rotate270(Image src): Image` | 顺时针旋转 src 270° |
| `decodeAuto` | `decodeAuto(string data): Result[Image]` | 自动识别格式（PNG/JPEG/GIF/BMP/TGA/WebP/PSD/HDR） |
| `decodeAutoFile` | `decodeAutoFile(string path): Result[Image]` | 从文件解码图像（自动识别格式），Result 形式 |
| `decodeAutoOriented` | `decodeAutoOriented(string data): Result[Image]` | 兼容旧名（原来只支持 PNG；现在任何 stb 支持的格式都行） 按 EXIF Orientation 自动转正（手机拍的 JPEG 常见 6/8；非 JPEG 或读不到 ⇒ 原样） |
| `decodeAutoOrientedFile` | `decodeAutoOrientedFile(string path): Result[Image]` | 从文件解码并按 EXIF 方向自动转正（decodeAutoOriented 的文件版） |
| `decodePNGFile` | `decodePNGFile(string path): Result[Image]` | 从文件解码 PNG 图像（Result 形式，失败带错误） |
| `encodePNGNoFilter` | `encodePNGNoFilter(Image img): Result[string]` | 把 img 编码为 PNG 字节串（不启用过滤器） |
| `encodePNGWithFilter` | `encodePNGWithFilter(Image img, int filter): Result[string]` | 把 img 编码为 PNG，filter 指定过滤策略 |
| `encodePNGFile` | `encodePNGFile(Image img, string path): Result[bool]` | 把 img 编码为 PNG 写入文件（Result 形式） |
| `encodeAutoFile` | `encodeAutoFile(Image img, string path): Result[bool]` | 按扩展名保存（.jpg/.jpeg ⇒ JPEG 90，其它 ⇒ PNG） |
| `isNativeAvailable` | `isNativeAvailable(): bool` | 原生图像库是否可用（别名 available） |
| `decodeGif` | `decodeGif(string data): Result[Array[Dict]]` | GIF 多帧：返回 [{image: Image, delay: 毫秒}]；不是 GIF 或解码失败 ⇒ Result 错误 |
| `decodeGifFile` | `decodeGifFile(string path): Result[Array[Dict]]` | 从文件解码 GIF 多帧（decodeGif 的文件版） |
| `available` | `available(): bool` | 原生图像库（image_native）是否成功加载 |
| `loadError` | `loadError(): string` | 原生库加载失败原因（可用时为空串） |
| `decode` | `decode(string data): Dict` | 编解码：返回 {ok, w, h, px}（失败 ok=false，err 在调用方补） |
| `encode_png` | `encode_png(Array[int] px, int w, int h): string` | 把 w×h 像素数组 px 编码为 PNG 字节串 |
| `encode_jpeg` | `encode_jpeg(Array[int] px, int w, int h, int quality): string` | 把 w×h 像素数组 px 编码为 JPEG 字节串，quality 为质量 |
| `flip_h` | `flip_h(Array[int] px, int w, int h): Array[int]` | 水平翻转 w×h 像素数组（flipH 的底层版） |
| `flip_v` | `flip_v(Array[int] px, int w, int h): Array[int]` | 垂直翻转 w×h 像素数组（flipV 的底层版） |
| `rot90` | `rot90(Array[int] px, int w, int h): Array[int]` | 顺时针旋转 w×h 像素数组 90° |
| `rot180` | `rot180(Array[int] px, int w, int h): Array[int]` | 旋转 w×h 像素数组 180° |
| `rot270` | `rot270(Array[int] px, int w, int h): Array[int]` | 顺时针旋转 w×h 像素数组 270° |
| `fill_rect` | `fill_rect(Array[int] px, int w, int h, int x0, int y0, int x1, int y1, int r, int g, int b, int a): Array[int]` | 绘制（原地修改：拷入 → C 改 → 读出）：在 w×h 像素数组上填充矩形 (x0,y0)-(x1,y1)，颜色 RGBA |
| `fill_circle` | `fill_circle(Array[int] px, int w, int h, int cx, int cy, int rad, int r, int g, int b, int a): Array[int]` | 在 w×h 像素数组上画实心圆（圆心 cx,cy、半径 rad、颜色 RGBA） |
| `blit_opaque` | `blit_opaque(Array[int] dstpx, int dw, int dh, Array[int] srcpx, int sw, int sh, int dx, int dy): Array[int]` | 把 srcpx 不透明贴到 dstpx 的 (dx,dy)（底层像素版 blit） |
| `blit_alpha` | `blit_alpha(Array[int] dstpx, int dw, int dh, Array[int] srcpx, int sw, int sh, int sx, int sy, int cw, int ch, int dx, int dy): Array[int]` | 把 srcpx 的子矩形 (sx,sy,cw,ch) 按 alpha 混合贴到 dstpx 的 (dx,dy) |
| `to_gray` | `to_gray(Array[int] px, int w, int h): Array[int]` | 把 w×h 像素数组转成灰度（toGray 的底层版） |
| `decode_gif` | `decode_gif(string data): Dict` | GIF 多帧：返回 {ok, w, h, frames:[{px, delay}]}；delay 单位毫秒 |
| `encode_bmp` | `encode_bmp(Array[int] px, int w, int h): string` | 把 w×h 像素数组编码为 BMP 字节串 |
| `resize_box` | `resize_box(Array[int] px, int sw, int sh, int dw, int dh): Array[int]` | 用 BOX（面积平均）算法把 sw×sh 像素缩放为 dw×dh |
| `jpeg_orientation` | `jpeg_orientation(string data): int` | JPEG EXIF 方向（1=正常；3=180°；6=顺时针 90°；8=逆时针 90°；其它少数情况按 1 处理） |