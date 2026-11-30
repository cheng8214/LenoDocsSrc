# dl/ —— 官网自托管的发行包

这个目录里的 **zip/7z/tar 一律不进仓库**（每个约 20MB，见上级 `.gitignore`）。
`lenodocs.leno` 把本目录挂到 `/dl`，下载页（`site/download.html`）的链接就是 `/dl/<文件名>`。

## 部署前怎么补文件

清单在 `_tpl/dl_data.leno` 的 `FILES`（文件名 + 平台 + sha256）。
按清单从 Releases 下到本目录即可，例如：

```bat
cd D:\CLeno\LenoDocsSrc
curl -L -o dl/LenoLang-v0.3.0-win64.zip ^
  https://gitee.com/cheng8214/LenoLang/releases/download/v0.3.0/LenoLang-v0.3.0-win64.zip
```

（GitHub 镜像把 `gitee.com/cheng8214` 换成 `github.com/cheng8214` 即可。）

下载后核对：

```bat
certutil -hashfile dl\LenoLang-v0.3.0-win64.zip SHA256
```

值应与 `_tpl/dl_data.leno` 里该文件的 `sha256` 一致。

## 发新版

1. 新包放进本目录（文件名 `LenoLang-v<版本>-win64.zip`）
2. 改 `_tpl/dl_data.leno`（`VERSION` / `DATE` / `TITLE` / `NOTES` / `FILES`）
3. `..\Leno\build\leno.exe build_html.leno` ⇒ 首页与下载页一起更新

构建时会按 `dl/<name>` 现算大小；文件缺失会在控制台提示（并给出应下载的 URL），
页面上的链接会 404 —— 所以**部署时别忘了把 dl/ 一起拷到服务器**。
