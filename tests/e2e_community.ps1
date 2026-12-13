# e2e_community.ps1 —— 社区功能端到端验收（临时库 + 临时端口，不动正式 data/）
#
# 用法（PowerShell 7）：
#   pwsh -NoProfile -ExecutionPolicy Bypass -File D:\CLeno\LenoDocsSrc\tests\e2e_community.ps1
#
# 前提：站点已用 build_html.leno 生成到 site/；D:\CLeno\Leno\build\leno.exe 可用。
# 流程：删临时库 → CLI 建管理员 → 起服务（2 worker）→ 跑断言 → 关服务。
# 覆盖：静态站不受影响、注册/登录/CSRF、论坛主题与回复先审后发、XSS 不执行、
#       论坛主题与回复计数、越权与无 CSRF 拒绝、资源上传/审核/下载/评论、论坛 RSS、
#       博客下线后的 302 跳转、后台权限、退出。
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

$root = 'D:\CLeno\LenoDocsSrc'
$leno = 'D:\CLeno\Leno\build\leno.exe'
$port = 8124
$base = 'http://127.0.0.1:' + $port
$db = Join-Path $root 'data\_e2ert.db'
$storage = Join-Path $root 'data\_e2ert_storage'
$backups = Join-Path $root 'data\_e2ert_backups'
$log = Join-Path $env:TEMP 'lenodocs_e2e.log'
$PW = 'TestPass12345!'
$script:fail = 0

function Check($name, $cond, $extra = '') {
    if ($cond) { Write-Output ("PASS  " + $name) }
    else { Write-Output ("FAIL  " + $name + "  " + $extra); $script:fail++ }
}

function NewSess { New-Object Microsoft.PowerShell.Commands.WebRequestSession }

function Get-Page($sess, $url) {
    return Invoke-WebRequest -UseBasicParsing -WebSession $sess -Uri ($base + $url) -SkipHttpErrorCheck
}

function Post-Form($sess, $url, $body) {
    # ⚠ Content-Type 必须显式给：PowerShell 7.6 在上一请求是 multipart 之后，会把 multipart 的
    #   Content-Type（连同一个旧 boundary）沿用到下一个 urlencoded 请求上（抓原始头确认过 ✗），
    #   服务端于是按 multipart 解析 urlencoded 正文 ⇒ form 全空 ⇒ 全部写操作 CSRF 失败 400。
    return Invoke-WebRequest -UseBasicParsing -WebSession $sess -Uri ($base + $url) -Method Post `
        -Body $body -ContentType 'application/x-www-form-urlencoded' -SkipHttpErrorCheck
}

# 手工拼 UTF-8 multipart：curl.exe 会把中文参数按 ANSI 码页（GBK）发出去，
# 实测库里会落 B6CB… 这类 GBK 字节，页面渲染成 "???"；PowerShell 自带的 -Form 边界写法
# 又过不了服务端解析。所以自己拼 body，字段/文件名统一走 UTF-8。
function Post-Multipart($sess, $url, [hashtable]$fields, [hashtable]$files) {
    $b = [guid]::NewGuid().ToString('N')
    $sb = [Text.StringBuilder]::new()
    foreach ($k in $fields.Keys) {
        [void]$sb.Append("--$b`r`nContent-Disposition: form-data; name=`"$k`"`r`n`r`n" + $fields[$k] + "`r`n")
    }
    foreach ($k in $files.Keys) {
        $f = $files[$k]
        [void]$sb.Append("--$b`r`nContent-Disposition: form-data; name=`"$k`"; filename=`"$($f.name)`"`r`nContent-Type: $($f.type)`r`n`r`n")
        [void]$sb.Append([Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes($f.path)))
        [void]$sb.Append("`r`n")
    }
    [void]$sb.Append("--$b--`r`n")
    $bytes = [Text.Encoding]::UTF8.GetBytes($sb.ToString())
    return Invoke-WebRequest -UseBasicParsing -WebSession $sess -Uri $url -Method Post -Body $bytes `
        -ContentType ("multipart/form-data; boundary=" + $b) -SkipHttpErrorCheck
}

function Csrf($sess) {
    $r = Get-Page $sess '/me'
    return [regex]::Match($r.Content, 'name="_csrf" value="([^"]+)"').Groups[1].Value
}

# ==================== 起服务（临时库） ====================
Get-Process leno -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $leno } | Stop-Process -Force
Start-Sleep -Milliseconds 400
Remove-Item -LiteralPath $db, "$db-wal", "$db-shm" -Force -ErrorAction SilentlyContinue
Remove-Item -LiteralPath $storage, $backups -Recurse -Force -ErrorAction SilentlyContinue

$env:COMMUNITY_DB = $db
$env:DOCS_STORAGE_DIR = $storage
$env:DOCS_BACKUP_DIR = $backups
$env:DOCS_COOKIE_SECURE = '0'

'AdminPass12345!' | & $leno --no-cache (Join-Path $root 'lenodocs.leno') create-admin root | Out-Null
if (-not (Test-Path $db)) { Write-Output '临时库创建失败'; exit 1 }

$proc = Start-Process -FilePath $leno `
    -ArgumentList @('--no-cache', (Join-Path $root 'lenodocs.leno'), "$port", '127.0.0.1', '2') `
    -RedirectStandardOutput $log -RedirectStandardError "$log.err" -PassThru -WindowStyle Hidden

$up = $false
for ($i = 0; $i -lt 60; $i++) {
    Start-Sleep -Milliseconds 500
    try {
        if ((Invoke-WebRequest -UseBasicParsing -Uri ($base + '/health') -TimeoutSec 2).StatusCode -eq 200) { $up = $true; break }
    } catch { }
}
if (-not $up) {
    Write-Output '服务启动失败：'
    Get-Content -LiteralPath $log -ErrorAction SilentlyContinue | Select-Object -Last 20
    if ($proc -and -not $proc.HasExited) { $proc.Kill() }
    exit 1
}

# ==================== 0. 既有静态能力不受影响 ====================
$g = NewSess
$r = Get-Page $g '/health'
Check 'health 200' ($r.StatusCode -eq 200 -and $r.Content -match 'service')
$r = Get-Page $g '/module_strings.html'
Check 'static doc 200' ($r.StatusCode -eq 200)
$r = Get-Page $g '/sitemap.xml'
Check 'sitemap.xml 200' ($r.StatusCode -eq 200)
$r = Get-Page $g '/assets/style.css'
Check 'static asset 200' ($r.StatusCode -eq 200)
$r = Get-Page $g '/dlc/nope.zip'
Check 'dlc missing 404' ($r.StatusCode -eq 404)

# 三类页面（静态 / API / 社区）顶部导航必须一模一样——以前各写一份，点进去会少几个入口
$navExpect = '首页,作品,文档,API,论坛,下载'
foreach ($p in @('/docs.html', '/api/reference', '/forum', '/resources', '/download.html')) {
    $html = (Get-Page $g $p).Content
    $m = [regex]::Match($html, '<nav class="tutorialbar"[^>]*>(.*?)</nav>', 'Singleline')
    $items = ([regex]::Matches($m.Groups[1].Value, '>([^<>]+)</a>') | ForEach-Object { $_.Groups[1].Value }) -join ','
    Check ('nav 6 项一致 ' + $p) ($items -eq $navExpect) ('实际=' + $items)
}

# 博客已下线（2026-12-12：只留论坛）⇒ 旧链接 GET 一律 301 到论坛，且不再出现在导航/sitemap
#   ⚠ 不用 Invoke-WebRequest -MaximumRedirection 0：它在 PS7 会直接抛异常（$ErrorActionPreference=Stop 下脚本中断）
foreach ($p in @('/blog', '/blog/rss.xml', '/blog/任意旧文章', '/me/posts')) {
    $line = (curl.exe -s -o NUL -w '%{http_code} %{redirect_url}' ([uri]::EscapeUriString($base + $p)) | Out-String).Trim()
    $parts = $line -split ' '
    Check ('blog redirect ' + $p) ($parts[0] -eq '301' -and $parts[1] -match '/forum') ("got=" + $line)
}

# ==================== 1. 注册 / 会话 / CSRF ====================
# 注册页是左右分栏：左品牌说明 + 右表单（用户名/邮箱/密码/确认密码/邀请码）
$r = Get-Page (NewSess) '/register'
Check 'register page 200' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
Check 'register split layout' ($r.Content -match 'class="auth-split"' -and $r.Content -match 'class="auth-brand"')
Check 'register has email field' ($r.Content -match 'name="email"' -and $r.Content -match 'type="email"')
Check 'register no bg image' (-not ($r.Content -match 'auth-brand[^>]*style="[^"]*background-image'))

$alice = NewSess
# 邮箱格式不合法：400，且已填的值要回填
$r = Post-Form $alice '/register' @{ username = 'alice'; email = 'not-an-email'; password = $PW; password2 = $PW }
Check 'register bad email rejected' ($r.StatusCode -eq 400 -and $r.Content -match '邮箱格式不正确') ("status=" + $r.StatusCode)
Check 'register keeps input' ($r.Content -match 'value="alice"' -and $r.Content -match 'value="not-an-email"')

$r = Post-Form $alice '/register' @{ username = 'alice'; email = 'Alice@E2E.test'; password = $PW; password2 = $PW }
Check 'register alice' ($r.StatusCode -eq 200 -and $r.Content -match 'alice') ("status=" + $r.StatusCode)
# 同一邮箱换大小写也算重复（统一小写入库）
$r = Post-Form (NewSess) '/register' @{ username = 'alice2'; email = 'alice@e2e.test'; password = $PW; password2 = $PW }
Check 'register duplicate email rejected' ($r.StatusCode -eq 400 -and $r.Content -match '该邮箱已被注册') ("status=" + $r.StatusCode)
$csrfA = Csrf $alice
Check 'csrf token present' ($csrfA.Length -eq 48) ("len=" + $csrfA.Length)
$r = Get-Page $alice '/forum'
Check 'member quick reply form' ($r.Content -match 'bbs-quick-form' -and $r.Content -match 'action="/forum/new"' -and $r.Content -match 'media-input')
Check 'editor toolbar present' ($r.Content -match 'md-toolbar' -and $r.Content -match 'data-md="bold"' -and $r.Content -match 'md-emoji-panel' -and $r.Content -match 'md-count')
$r = Get-Page $alice '/forum/new'
Check 'topic form has image picker' ($r.Content -match 'data-media-file' -and $r.Content -match 'assets/community.js' -and $r.Content -match 'data-md="code"')

# ==================== 2. 管理员登录 ====================
$admin = NewSess
$r = Post-Form $admin '/login' @{ username = 'root'; password = 'AdminPass12345!' }
Check 'admin login' ($r.StatusCode -eq 200 -and $r.Content -notmatch '用户名或密码') ("status=" + $r.StatusCode)
$csrfAd = Csrf $admin

# ==================== 3. 论坛：主题 pending → 审核 ====================
# 正文带小标题：worker 线程渲染 Markdown 的标题去重路径（2026-12-12 线上 500 的回归点）
$r = Post-Form $alice '/forum/new' @{ _csrf = $csrfA; category_id = '1'; title = '端到端测试主题'; body = "主题正文`n`n## 小节标题`n`n<img src=x onerror=alert(1)>`n`n<script>alert('xss')</script>`n`n[坏链接](javascript:alert(1))" }
Check 'topic created' ($r.StatusCode -eq 200 -and $r.Content -match '端到端测试主题') ("status=" + $r.StatusCode)
$r = Get-Page $g '/forum'
Check 'guest list hides pending topic' (-not ($r.Content -match '端到端测试主题'))
# 列表页底部「快速发帖」：游客只给登录提示，不渲染表单
Check 'guest quick reply prompt' ($r.Content -match '快速发帖' -and $r.Content -match '您需要登录后才可以发帖')
Check 'hot tags panel' ($r.Content -match '热门标签')
$r = Get-Page $alice '/forum/t/1'
Check 'author sees pending topic' ($r.Content -match '等待审核' -and $r.Content -match '&lt;img')

$r = Get-Page $admin '/admin/review?kind=topic'
$tid = [regex]::Match($r.Content, '/admin/review/topic/(\d+)').Groups[1].Value
$r = Post-Form $admin ('/admin/review/topic/' + $tid) @{ _csrf = $csrfAd; action = 'publish' }
Check 'approve topic' ($r.StatusCode -eq 200)
$r = Get-Page $g '/forum'
Check 'guest list shows published topic' ($r.Content -match '端到端测试主题')
$r = Get-Page $g ('/forum/t/' + $tid)
Check 'guest topic detail 200' ($r.StatusCode -eq 200)
Check 'topic markdown heading' ($r.Content -match '<h2 id="小节标题"')
Check 'topic img escaped' ($r.Content -match '&lt;img' -and -not ($r.Content -match '<img src=x'))
Check 'topic script escaped' ($r.Content -match '&lt;script&gt;alert' -and -not ($r.Content -match '<script>alert'))
Check 'topic javascript link stripped' (-not ($r.Content -match 'href="javascript:'))

# ==================== 5. 回复计数 / 审核 ====================
$bob = NewSess
$r = Post-Form $bob '/register' @{ username = 'bob'; email = 'bob@e2e.test'; password = $PW; password2 = $PW }
Check 'register bob' ($r.StatusCode -eq 200)
$csrfB = Csrf $bob
$r = Post-Form $bob ('/forum/t/' + $tid + '/reply') @{ _csrf = $csrfB; body = '这是一条测试回复' }
Check 'reply accepted (pending)' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $g ('/forum/t/' + $tid)
Check 'guest cannot see pending reply' (-not ($r.Content -match '这是一条测试回复'))

$r = Get-Page $admin '/admin/review?kind=reply'
$rid = [regex]::Match($r.Content, '/admin/review/reply/(\d+)').Groups[1].Value
$r = Post-Form $admin ('/admin/review/reply/' + $rid) @{ _csrf = $csrfAd; action = 'publish' }
Check 'approve reply' ($r.StatusCode -eq 200)
$r = Get-Page $g ('/forum/t/' + $tid)
Check 'guest sees published reply' ($r.Content -match '这是一条测试回复')
Check 'reply count 1' ($r.Content -match '回复 1')

# ==================== 5.1 楼中楼 / 点赞 / 收藏 / 编辑 / 标签 / 精华 ====================
$r = Post-Form $alice ('/forum/t/' + $tid + '/reply') @{ _csrf = $csrfA; reply_to = $rid; body = '嵌套回复内容' }
Check 'nested reply accepted' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $alice ('/forum/t/' + $tid)
Check 'nested reply indented' ($r.Content -match 'fh-post-sub' -and $r.Content -match '嵌套回复内容')

$r = Post-Form $alice ('/forum/t/' + $tid + '/vote') @{ _csrf = $csrfA }
Check 'topic vote accepted' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $alice ('/forum/t/' + $tid)
Check 'topic vote counted' ($r.Content -match '赞 <b>1</b>')

$r = Post-Form $alice ('/forum/t/' + $tid + '/favorite') @{ _csrf = $csrfA }
Check 'topic favorite accepted' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $alice ('/forum/t/' + $tid)
Check 'topic favorite shown' ($r.Content -match '已收藏')

$r = Get-Page $alice ('/forum/t/' + $tid + '/edit')
Check 'edit page 200' ($r.StatusCode -eq 200 -and $r.Content -match '编辑主题') ("status=" + $r.StatusCode)
$r = Post-Form $alice ('/forum/t/' + $tid + '/edit') @{ _csrf = $csrfA; category_id = '1'; title = '端到端测试主题（已编辑）'; tags = '教程,Leno'; body = "主题正文`n`n## 小节标题`n`n<img src=x onerror=alert(1)>" }
Check 'edit post accepted' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $g ('/forum/t/' + $tid)
Check 'edited title shown' ($r.Content -match '端到端测试主题（已编辑）')
Check 'topic tags shown' ($r.Content -match 'href="/forum\?tag=')

$r = Get-Page $g ('/forum?tag=' + [uri]::EscapeDataString('教程'))
Check 'tag filter lists topic' ($r.Content -match '端到端测试主题（已编辑）')
$r = Get-Page $g '/forum'
Check 'card layout with excerpt' ($r.Content -match 'fh-row' -and $r.Content -match '主题正文')
Check 'author level badge' ($r.Content -match 'fh-lv')

$r = Post-Form $admin ('/forum/t/' + $tid + '/moderate') @{ _csrf = $csrfAd; action = 'highlight' }
Check 'highlight accepted' ($r.StatusCode -eq 200)
$r = Get-Page $g ('/forum/t/' + $tid)
Check 'highlight badge shown' ($r.Content -match 'fh-badge elite')
Check 'thread side author card' ($r.Content -match 'fh-authorpanel' -and $r.Content -match '发帖人')
Check 'thread toc card' ($r.Content -match '本文目录')
Check 'thread copy link' ($r.Content -match 'class="fh-copy"')

# ==================== 6. 越权与 CSRF ====================
# 越权：bob 不能替 alice 改主题状态（版主接口对普通用户只给"没有权限"页）
$r = Post-Form $bob ('/forum/t/' + $tid + '/moderate') @{ _csrf = $csrfB; action = 'publish' }
Check 'bob cannot moderate topic' ($r.Content -match '没有权限') ("status=" + $r.StatusCode)

$r = Post-Form $alice '/forum/new' @{ title = '无 csrf 的帖子'; category_id = '1'; body = '正文内容' }
Check 'topic without csrf rejected' ($r.StatusCode -eq 400) ("status=" + $r.StatusCode)

# 博客已下线：旧投稿接口不再接受写入（302 到论坛，不会落库）
$sidA = ($alice.Cookies.GetCookies($base) | Where-Object { $_.Name -eq 'leno_sid' }).Value
$code = (curl.exe -s -o NUL -w '%{http_code}' -b "leno_sid=$sidA" -d 'title=x&markdown=y' ($base + '/blog/submit') | Out-String).Trim()
Check 'blog submit redirects' ($code -eq '303') ("status=" + $code)

# ==================== 7. 资源上传 → 审核 → 下载 → 评论 ====================
$tmp = Join-Path $env:TEMP 'leno_e2e_upload.txt'
Set-Content -LiteralPath $tmp -Value 'hello leno resource' -Encoding utf8
$r = Invoke-WebRequest -UseBasicParsing -WebSession $alice -Uri ($base + '/resources/submit') -SkipHttpErrorCheck
$csrfU = [regex]::Match($r.Content, 'name="_csrf" value="([^"]+)"').Groups[1].Value
$r = Post-Multipart $alice ($base + '/resources/submit') `
    @{ _csrf = $csrfU; name = '端到端测试资源'; version = '1.0'; platform = 'Windows'
       description = '用于验证上传与审核'; license = 'MIT' } `
    @{ file = @{ path = $tmp; name = 'upload.txt'; type = 'text/plain' } }
Check 'resource submitted' ($r.StatusCode -eq 200 -and $r.Content -match '端到端测试资源') ("status=" + $r.StatusCode)
$r = Get-Page $g '/resources'
Check 'guest list hides pending resource' (-not ($r.Content -match '端到端测试资源'))

$r = Get-Page $admin '/admin/review?kind=resource'
$resId = [regex]::Match($r.Content, '/admin/review/resource/(\d+)').Groups[1].Value
$r = Post-Form $admin ('/admin/review/resource/' + $resId) @{ _csrf = $csrfAd; action = 'publish' }
Check 'approve resource' ($r.StatusCode -eq 200)

$r = Get-Page $g '/resources'
Check 'guest sees published resource' ($r.Content -match '端到端测试资源')
$r = Invoke-WebRequest -UseBasicParsing -WebSession $g -Uri ($base + '/resources/' + $resId + '/download') -Method Post -SkipHttpErrorCheck
Check 'guest download 200' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
Check 'download has filename*' ($r.Headers['Content-Disposition'] -match "filename\*=UTF-8''") (($r.Headers['Content-Disposition'] -join ';'))

# 评论只挂在资源上（博客下线后 post 目标已关闭）
$r = Post-Form $alice '/comments' @{ target_type = 'resource'; target_id = $resId; body = '无 csrf 的评论' }
Check 'comment without csrf rejected' ($r.StatusCode -eq 400) ("status=" + $r.StatusCode)
$r = Post-Form $alice '/comments' @{ _csrf = $csrfA; target_type = 'resource'; target_id = $resId; body = '这是一条资源评论'; back = '/resources/' + $resId }
Check 'comment accepted' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $alice ('/resources/' + $resId)
Check 'author sees own comment' ($r.Content -match '这是一条资源评论')
$r = Post-Form $alice '/comments' @{ _csrf = $csrfA; target_type = 'post'; target_id = '1'; body = '旧博客目标' }
Check 'post target rejected' ($r.Content -match '不存在') ("status=" + $r.StatusCode)

# ==================== 7.1 官方发行包（启动时按 _tpl/dl_data.leno 同步进 resources） ====================
$r = Get-Page $g '/resources'
Check 'official resource listed' ($r.Content -match 'Leno 语言' -and $r.Content -match '官方')
$oid = [regex]::Match($r.Content, '/resources/(\d+)">Leno 语言').Groups[1].Value
Check 'official id parsed' ($oid -ne '')
$r = Get-Page $g ('/resources/' + $oid)
Check 'official detail 200' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
Check 'official downloads via /dlc' ($r.Content -match 'href="/dlc/')
Check 'official has sha256' ($r.Content -match 'SHA256')

# ==================== 7.2 贴图：上传 → 读取 → 正文渲染 ====================
# 1x1 透明 PNG：够小，且带真实魔数（服务端按魔数判类型，不信文件名）
$png = Join-Path $env:TEMP 'leno_e2e_pixel.png'
[IO.File]::WriteAllBytes($png, [Convert]::FromBase64String(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='))

$code = (curl.exe -s -o NUL -w '%{http_code}' -F "image=@$png;type=image/png" ($base + '/media/upload') | Out-String).Trim()
Check 'guest image upload rejected' ($code -eq '401') ("status=" + $code)

$json = (curl.exe -s -b "leno_sid=$sidA" -F "_csrf=$csrfA" -F "image=@$png;type=image/png" ($base + '/media/upload') | Out-String)
Check 'image uploaded' ($json -match '"ok":true' -and $json -match '/media/') ("json=" + $json)
$murl = [regex]::Match($json, '"url":"([^"]+)"').Groups[1].Value
$r = Get-Page $g $murl
Check 'image served 200' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode + " url=" + $murl)
Check 'image content type' (($r.Headers['Content-Type'] -join '') -match 'image/png') (($r.Headers['Content-Type'] -join ';'))

$bad = Join-Path $env:TEMP 'leno_e2e_notimage.png'
Set-Content -LiteralPath $bad -Value '<html>not an image</html>' -Encoding utf8
$code = (curl.exe -s -o NUL -w '%{http_code}' -b "leno_sid=$sidA" -F "_csrf=$csrfA" -F "image=@$bad;type=image/png" ($base + '/media/upload') | Out-String).Trim()
Check 'non-image rejected' ($code -eq '415') ("status=" + $code)

$code = (curl.exe -s -o NUL -w '%{http_code}' --path-as-is ($base + '/media/../../data/_e2ert.db') | Out-String).Trim()
Check 'media traversal 404' ($code -eq '404') ("status=" + $code)

# 帖子正文里的 Markdown 图片必须真正变成 <img src="/media/…">
$r = Post-Form $alice '/forum/new' @{ _csrf = $csrfA; category_id = '1'; title = '贴图测试主题'; body = "图片：`n`n![示意]($murl)`n`n正文结束" }
Check 'image topic created' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $admin '/admin/review?kind=topic'
$imgTid = [regex]::Match($r.Content, '/admin/review/topic/(\d+)').Groups[1].Value
$null = Post-Form $admin ('/admin/review/topic/' + $imgTid) @{ _csrf = $csrfAd; action = 'publish' }
$r = Get-Page $g ('/forum/t/' + $imgTid)
Check 'topic renders image' ($r.Content -match ('<img[^>]+src="' + [regex]::Escape($murl) + '"')) 
# 同类板块已有两条主题 ⇒ 详情页应出现「相关帖子」
$r = Get-Page $g ('/forum/t/' + $imgTid)
Check 'thread related topics' ($r.Content -match '相关帖子')

# ==================== 7.3 附件与预览（P2） ====================
$att = Join-Path $env:TEMP 'leno_e2e_note.txt'
Set-Content -LiteralPath $att -Value 'hello attachment' -Encoding utf8
$ajson = (Post-Multipart $alice ($base + '/media/upload') @{ _csrf = $csrfA; kind = 'attachment' } `
    @{ image = @{ path = $att; name = '测试附件.txt'; type = 'text/plain' } }).Content
Check 'attachment uploaded' ($ajson -match '"ok":true' -and $ajson -match '/media/files/') ("json=" + $ajson)
$aurl = [regex]::Match($ajson, '"url":"([^"]+)"').Groups[1].Value
$r = Get-Page $g $aurl
Check 'attachment served 200' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode + " url=" + $aurl)
$disp = ($r.Headers['Content-Disposition'] -join ';')
Check 'attachment disposition' ($disp -match 'attachment' -and $disp -match "filename\*=UTF-8''") ("disp=" + $disp)
# 中文文件名必须按 UTF-8 百分号编码（GBK 会变成 %B2%E2…，下载下来是乱码）
Check 'attachment filename utf8' ($disp -match '%E6%B5%8B%E8%AF%95') ("disp=" + $disp)

$badAtt = Join-Path $env:TEMP 'leno_e2e_bad.html'
Set-Content -LiteralPath $badAtt -Value '<html>x</html>' -Encoding utf8
$code = (curl.exe -s -o NUL -w '%{http_code}' -b "leno_sid=$sidA" -F "_csrf=$csrfA" -F "kind=attachment" -F "image=@$badAtt;filename=bad.html;type=text/html" ($base + '/media/upload') | Out-String).Trim()
Check 'html attachment rejected' ($code -eq '415') ("status=" + $code)

$r = Post-Form $alice '/forum/preview' @{ _csrf = $csrfA; body = "# 预览标题`n`n**粗体**" }
Check 'preview ok' ($r.StatusCode -eq 200 -and $r.Content -match '"ok":true' -and $r.Content -match '<h1 id=') ("status=" + $r.StatusCode)
$r = Post-Form $g '/forum/preview' @{ body = '# x' }
Check 'guest preview rejected' ($r.Content -match '请先登录') ("status=" + $r.StatusCode)
Remove-Item -LiteralPath $att, $badAtt -Force -ErrorAction SilentlyContinue
Remove-Item -LiteralPath $png, $bad -Force -ErrorAction SilentlyContinue

# ==================== 8. RSS / sitemap / 通知 / 后台权限 ====================
$r = Get-Page $g '/forum/rss.xml'
Check 'forum rss 200' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
Check 'forum rss has topic' ($r.Content -match '端到端测试主题')
Check 'forum rss content type' ($r.Headers['Content-Type'] -match 'application/rss\+xml') (($r.Headers['Content-Type'] -join ';'))

$r = Get-Page $g '/sitemap.xml'
Check 'sitemap 200' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
Check 'sitemap keeps static urls' ($r.Content -match '/module_strings.html')
Check 'sitemap has forum topic' ($r.Content -match ('/forum/t/' + $tid))
Check 'sitemap drops blog' (-not ($r.Content -match '/blog'))

# ==================== 8.1 P3：签到 / 公告 / 友链 / 邀请 ====================
$r = Post-Form $alice '/checkin' @{ _csrf = $csrfA }
Check 'checkin accepted' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $alice '/forum'
Check 'checkin state shown' ($r.Content -match '今日已签到')

$r = Post-Form $admin '/admin/announcement' @{ _csrf = $csrfAd; text = '端到端公告：欢迎来到测试站' }
Check 'announcement saved' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $g '/forum'
Check 'announcement shown' ($r.Content -match '端到端公告')

$r = Post-Form $admin '/admin/links' @{ _csrf = $csrfAd; name = '友链站点'; url = 'https://example.com/' }
Check 'friend link saved' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $g '/forum'
Check 'friend link shown' ($r.Content -match '友情链接' -and $r.Content -match 'https://example.com/')

$r = Get-Page $alice '/me/invite'
Check 'invite page 200' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Post-Form $alice '/me/invite' @{ _csrf = $csrfA }
Check 'invite created' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $alice '/me/invite'
$icode = [regex]::Match($r.Content, '<code>([0-9a-f]+)</code>').Groups[1].Value
Check 'invite code parsed' ($icode -ne '') ("code=" + $icode)
$charlie = NewSess
$r = Post-Form $charlie '/register' @{ username = 'charlie'; email = 'charlie@e2e.test'; password = $PW; password2 = $PW; invite = $icode }
Check 'invite register ok' ($r.StatusCode -eq 200 -and $r.Content -match 'charlie') ("status=" + $r.StatusCode)
$r = Get-Page $alice '/me/invite'
Check 'invite marked used' ($r.Content -match '已使用')

# ==================== 8.2 删除：作者自己 / 管理员任意 ====================
$r = Post-Form $admin ('/forum/t/' + $tid + '/reply/' + $rid + '/delete') @{ _csrf = $csrfAd }
Check 'admin deletes reply' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $g ('/forum/t/' + $tid)
Check 'deleted reply hidden' (-not ($r.Content -match '这是一条测试回复'))

$r = Post-Form $bob ('/forum/t/' + $tid + '/delete') @{ _csrf = $csrfB }
Check 'bob cannot delete topic' ($r.Content -match '没有权限')

$r = Get-Page $alice ('/forum/t/' + $tid)
$nrid = [regex]::Match($r.Content, 'id="reply-(\d+)"(?:(?!</article>).)*嵌套回复内容', 'Singleline').Groups[1].Value
Check 'nested reply id parsed' ($nrid -ne '') ("id=" + $nrid)
$r = Post-Form $alice ('/forum/t/' + $tid + '/reply/' + $nrid + '/delete') @{ _csrf = $csrfA }
Check 'author deletes own reply' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $alice ('/forum/t/' + $tid)
Check 'own deleted reply hidden' (-not ($r.Content -match '嵌套回复内容'))

$null = Post-Form $alice '/forum/new' @{ _csrf = $csrfA; category_id = '1'; title = '待删除的测试主题'; body = '将被管理员删除' }
$r = Get-Page $admin '/admin/review?kind=topic'
$dtid = [regex]::Match($r.Content, '/admin/review/topic/(\d+)').Groups[1].Value
$null = Post-Form $admin ('/admin/review/topic/' + $dtid) @{ _csrf = $csrfAd; action = 'publish' }
$r = Post-Form $admin ('/forum/t/' + $dtid + '/delete') @{ _csrf = $csrfAd }
Check 'admin deletes topic' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $g '/forum'
Check 'deleted topic hidden' (-not ($r.Content -match '待删除的测试主题'))

$null = Post-Form $alice '/forum/new' @{ _csrf = $csrfA; category_id = '1'; title = '作者自删的测试主题'; body = '作者自己删' }
$r = Get-Page $admin '/admin/review?kind=topic'
$stid = [regex]::Match($r.Content, '/admin/review/topic/(\d+)').Groups[1].Value
$null = Post-Form $admin ('/admin/review/topic/' + $stid) @{ _csrf = $csrfAd; action = 'publish' }
$r = Post-Form $alice ('/forum/t/' + $stid + '/delete') @{ _csrf = $csrfA }
Check 'author deletes own topic' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $g '/forum'
Check 'own deleted topic hidden' (-not ($r.Content -match '作者自删的测试主题'))

# ==================== 8.3 被回复提示 ====================
$r = Post-Form $admin ('/forum/t/' + $tid + '/reply') @{ _csrf = $csrfAd; body = '管理员回复你的主题' }
Check 'admin reply published' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $alice '/me'
Check 'reply notification' ($r.Content -match '有人回复了你')

$r = Get-Page $alice ('/resources/' + $resId)
$cmid = [regex]::Match($r.Content, 'id="comment-(\d+)"(?:(?!</article>).)*这是一条资源评论', 'Singleline').Groups[1].Value
Check 'comment id parsed' ($cmid -ne '') ("id=" + $cmid)
$r = Post-Form $admin '/comments' @{ _csrf = $csrfAd; target_type = 'resource'; target_id = $resId; parent_id = $cmid; body = '管理员回复你的评论'; back = '/resources/' + $resId }
Check 'comment reply accepted' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $alice '/me'
Check 'comment reply notification' ($r.Content -match '有人回复了你的评论')

$r = Get-Page $alice '/me'
Check 'notifications unread badge' ($r.Content -match '条未读')
# 资源中心不占顶部导航位 ⇒ 必须能从个人中心进得去
Check 'me links resources' ($r.Content -match 'href="/resources"')
$r = Post-Form $alice '/account/notifications/read' @{ target = 'all' }
Check 'mark read without csrf rejected' ($r.StatusCode -eq 400) ("status=" + $r.StatusCode)
$r = Post-Form $alice '/account/notifications/read' @{ _csrf = $csrfA }
Check 'mark all read ok' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $alice '/me'
Check 'no unread after mark' (-not ($r.Content -match '条未读'))

$r = Get-Page $g '/admin'
Check 'guest admin -> login' ($r.StatusCode -eq 200 -and $r.Content -match '登录') ("status=" + $r.StatusCode)
$r = Get-Page $bob '/admin'
Check 'normal user admin denied' ($r.StatusCode -eq 403) ("status=" + $r.StatusCode)

# ==================== 8.4 P4：个人主页 / 私信 ====================
$r = Post-Form $alice '/messages/send' @{ _csrf = $csrfA; to = 'bob'; body = '你好 bob，这是端到端私信' }
Check 'message sent by username' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)

$r = Get-Page $bob '/messages'
Check 'inbox list 200' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
Check 'inbox shows unread badge' ($r.Content -match 'msg-unread')
$aliceId = [regex]::Match($r.Content, '/messages/(\d+)').Groups[1].Value
Check 'inbox peer id parsed' ($aliceId -ne '') ("id=" + $aliceId)

$r = Get-Page $bob ('/messages/' + $aliceId)
Check 'thread shows message' ($r.Content -match '端到端私信')
$r = Get-Page $bob '/messages'
Check 'opening thread clears unread' (-not ($r.Content -match 'msg-unread'))

$r = Post-Form $bob '/messages/send' @{ _csrf = $csrfB; to_id = $aliceId; body = 'bob 的回复消息' }
Check 'message reply sent' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $alice '/me'
Check 'message notification' ($r.Content -match '你收到一条新私信')
$r = Get-Page $alice '/messages'
$bobId = [regex]::Match($r.Content, '/messages/(\d+)').Groups[1].Value
Check 'bob peer id parsed' ($bobId -ne '' -and $bobId -ne $aliceId) ("id=" + $bobId)

$r = Get-Page $g ('/u/' + $aliceId)
Check 'profile page 200' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
Check 'profile stats shown' ($r.Content -match 'pf-stats' -and $r.Content -match '主题')
Check 'profile topics listed' ($r.Content -match '端到端测试主题（已编辑）')

$r = Get-Page $g ('/u/' + $aliceId + '?tab=replies')
Check 'profile replies tab' ($r.Content -match 'pf-tabs' -and $r.Content -match '\?tab=replies')

$r = Get-Page $alice ('/u/' + $aliceId + '?tab=favorites')
Check 'own favorites tab' ($r.Content -match '我的收藏')
$r = Get-Page $g ('/u/' + $aliceId + '?tab=favorites')
Check 'guest favorites hidden' (-not ($r.Content -match '我的收藏'))

$r = Get-Page $g '/u/999999'
Check 'unknown profile shows not found' ($r.Content -match '未找到')
$r = Get-Page $g '/messages'
Check 'guest messages -> login' ($r.StatusCode -eq 200 -and $r.Content -match '登录')

# ==================== 8.5 P5：全站搜索 / 通知中心 ====================
$eq = [uri]::EscapeDataString('端到端')
$r = Get-Page $g ('/forum?q=' + $eq)
Check 'forum search finds topic' ($r.Content -match '端到端测试主题（已编辑）')
Check 'forum search header' ($r.Content -match '搜索「')
$r = Get-Page $g ('/forum?q=' + [uri]::EscapeDataString('绝对不存在关键词xyz'))
Check 'forum search empty state' (-not ($r.Content -match '端到端测试主题（已编辑）'))

$r = Get-Page $g ('/search?q=' + $eq)
Check 'global search 200' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
Check 'global search forum section' ($r.Content -match '论坛主题' -and $r.Content -match '端到端测试主题（已编辑）')
$r = Get-Page $g '/search?q=strings'
Check 'global search docs section' ($r.Content -match 'sr-list' -and $r.Content -match '>文档<')
Check 'global search doc links' ($r.Content -match 'href="/[a-z_]+\.html')
$r = Get-Page $g '/search'
Check 'search empty prompt' ($r.StatusCode -eq 200 -and $r.Content -match 'sr-hint')
$r = Get-Page $g ('/search?q=' + $eq + '&type=docs')
Check 'search docs tab hides forum' (-not ($r.Content -match '端到端测试主题（已编辑）'))
$r = Get-Page $g '/search?q=alice'
Check 'global search users section' ($r.Content -match '>用户<' -and $r.Content -match '/u/')

$r = Get-Page $g '/notifications'
Check 'guest notifications -> login' ($r.StatusCode -eq 200 -and $r.Content -match '登录')
$r = Get-Page $alice '/notifications'
Check 'notifications page 200' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
Check 'notifications has message' ($r.Content -match '你收到一条新私信')
Check 'notification tabs present' ($r.Content -match '通知中心' -and $r.Content -match '\?type=reply')
$r = Get-Page $alice '/notifications?type=message'
Check 'notification message filter' ($r.Content -match '你收到一条新私信' -and -not ($r.Content -match '有人回复了你'))
$r = Get-Page $alice '/notifications?type=reply'
Check 'notification reply filter' ($r.Content -match '有人回复了你' -and -not ($r.Content -match '你收到一条新私信'))

$r = Get-Page $alice '/forum'
Check 'bell shows unread' ($r.Content -match 'class="notice-bell"' -and $r.Content -match '通知<span class="n">')
$r = Get-Page $alice '/notifications'
Check 'mark-all form present' ($r.Content -match 'action="/notifications/read"')
$r = Post-Form $alice '/notifications/read' @{ _csrf = $csrfA; back = 'notifications' }
Check 'mark all notifications read' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $alice '/notifications'
Check 'no unread notifications' (-not ($r.Content -match 'notice-item unread'))

$r = Get-Page $alice '/notifications?type=message'
$nid = [regex]::Match($r.Content, '/notifications/go/(\d+)').Groups[1].Value
Check 'notification id parsed' ($nid -ne '') ("id=" + $nid)
$r = Get-Page $alice ('/notifications/go/' + $nid)
Check 'notification go opens thread' ($r.Content -match 'bob 的回复消息')
$r = Get-Page $bob ('/notifications/go/' + $nid)
Check 'notification go denied for other user' ($r.Content -match '未找到')

# ==================== 8.6 P6：资料编辑 / 关注 / 私信增强 ====================
$r = Get-Page $alice '/me/profile'
Check 'profile edit page 200' ($r.StatusCode -eq 200 -and $r.Content -match '编辑资料') ("status=" + $r.StatusCode)
$r = Post-Form $alice '/me/profile' @{ _csrf = $csrfA; avatar = '/media/202601/0123456789abcdef0123456789abcdef.png'; signature = '端到端签名：喜欢 Leno' }
Check 'profile saved' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $g ('/u/' + $aliceId)
Check 'signature shown' ($r.Content -match '端到端签名：喜欢 Leno')
Check 'avatar shown' ($r.Content -match '/media/202601/0123456789abcdef0123456789abcdef.png')

$r = Post-Form $bob '/me/profile' @{ _csrf = $csrfB; avatar = 'javascript:alert(1)' }
Check 'bad avatar rejected' ($r.StatusCode -eq 400) ("status=" + $r.StatusCode)
$r = Post-Form $bob '/me/profile' @{ avatar = 'https://example.com/a.png' }
Check 'profile save without csrf rejected' ($r.StatusCode -eq 400) ("status=" + $r.StatusCode)

$r = Post-Form $alice ('/u/' + $bobId + '/follow') @{ _csrf = $csrfA }
Check 'follow accepted' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $alice ('/u/' + $bobId)
Check 'follow state shown' ($r.Content -match '已关注')
Check 'follower count 1' ($r.Content -match '<b>1</b><span>粉丝')
$r = Get-Page $alice ('/u/' + $aliceId + '/following')
Check 'following list has bob' ($r.Content -match 'pf-user-list' -and $r.Content -match '>bob<')
$r = Get-Page $bob ('/u/' + $bobId + '/followers')
Check 'followers list has alice' ($r.Content -match 'pf-user-list' -and $r.Content -match '>alice<')
$r = Get-Page $bob '/notifications?type=follow'
Check 'follow notification' ($r.Content -match '有人关注了你')
$r = Post-Form $alice ('/u/' + $bobId + '/unfollow') @{ _csrf = $csrfA }
Check 'unfollow accepted' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $alice ('/u/' + $bobId)
Check 'unfollow state shown' ($r.Content -match '>关注</button>')

$r = Get-Page $alice '/messages?q=bob'
Check 'message search hit' ($r.Content -match 'msg-row' -and $r.Content -match '>bob<')
$r = Get-Page $alice ('/messages?q=' + [uri]::EscapeDataString('不存在zkw'))
Check 'message search miss' ($r.Content -match '没有匹配')
$r = Get-Page $alice ('/messages/' + $bobId)
Check 'thread shows active state' ($r.Content -match 'msg-active')
$r = Post-Form $alice ('/messages/' + $bobId + '/delete') @{ _csrf = $csrfA }
Check 'conversation deleted' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $alice '/messages'
Check 'conversation hidden for alice' (-not ($r.Content -match '>bob<'))
$r = Get-Page $bob '/messages'
Check 'conversation kept for bob' ($r.Content -match '>alice<')

# ==================== 8.7 P7：回复编辑/点赞/举报、草稿、已读、板块管理、禁言 ====================
# 新回复走「先审后发」，顺手验证重新审核通道；拿到 id 后测编辑/点赞/举报
$r = Post-Form $bob ('/forum/t/' + $tid + '/reply') @{ _csrf = $csrfB; body = 'P7 新回复内容' }
Check 'p7 reply accepted (pending)' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $admin '/admin/review?kind=reply'
$p7rid = [regex]::Match($r.Content, '/admin/review/reply/(\d+)').Groups[1].Value
Check 'p7 reply id parsed' ($p7rid -ne '') ("id=" + $p7rid)
$r = Post-Form $admin ('/admin/review/reply/' + $p7rid) @{ _csrf = $csrfAd; action = 'publish' }
Check 'p7 reply approved' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)

$r = Get-Page $bob ('/forum/t/' + $tid + '/reply/' + $p7rid + '/edit')
Check 'reply edit page 200' ($r.StatusCode -eq 200 -and $r.Content -match '编辑回复') ("status=" + $r.StatusCode)
$r = Post-Form $bob ('/forum/t/' + $tid + '/reply/' + $p7rid + '/edit') @{ _csrf = $csrfB; body = 'P7 回复已编辑' }
Check 'reply edit accepted' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $g ('/forum/t/' + $tid)
Check 'reply edit visible' ($r.Content -match 'P7 回复已编辑')
Check 'reply edit marks editor' ($r.Content -match 'fh-edited' -and $r.Content -match '最后由')
Check 'reply footer quote' ($r.Content -match '引用回复')
$rb = Get-Page $bob ('/forum/t/' + $tid)
Check 'reply footer edit link' ($rb.Content -match ('/forum/t/' + $tid + '/reply/' + $p7rid + '/edit'))

$r = Post-Form $alice ('/forum/t/' + $tid + '/vote') @{ _csrf = $csrfA; target_type = 'reply'; target_id = $p7rid }
Check 'reply vote accepted' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $alice ('/forum/t/' + $tid)
Check 'reply like counted' ($r.Content -match 'class="link-btn on"' -and $r.Content -match '赞 1<')

$r = Post-Form $alice '/reports' @{ _csrf = $csrfA; target_type = 'reply'; target_id = $p7rid; reason = 'spam'; detail = '端到端举报补充'; back = '/forum/t/' + $tid }
Check 'report accepted' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $admin '/admin/reports'
$repId = [regex]::Match($r.Content, '/admin/reports/(\d+)/handle').Groups[1].Value
Check 'report id parsed' ($repId -ne '') ("id=" + $repId)
$r = Post-Form $admin ('/admin/reports/' + $repId + '/handle') @{ _csrf = $csrfAd; status = 'remove' }
Check 'report remove accepted' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $g ('/forum/t/' + $tid)
Check 'reported reply removed' (-not ($r.Content -match 'P7 回复已编辑'))

# 服务端草稿：保存 → 新建页回填 → 清除
$r = Post-Form $alice '/forum/draft' @{ _csrf = $csrfA; category_id = '1'; title = '草稿标题E2E'; body = '草稿正文E2E'; tags = '草稿' }
Check 'draft saved' ($r.StatusCode -eq 200 -and $r.Content -match '"ok":true') ("status=" + $r.StatusCode)
$r = Get-Page $alice '/forum/new'
Check 'draft restored in form' ($r.Content -match '草稿标题E2E')
$r = Post-Form $alice '/forum/draft/clear' @{ _csrf = $csrfA }
Check 'draft cleared' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $alice '/forum/new'
Check 'draft gone after clear' (-not ($r.Content -match '草稿标题E2E'))

# 「有新回复」：bob 先读，管理员再回一条，列表应出现徽章
$r = Get-Page $bob ('/forum/t/' + $tid)
Start-Sleep -Milliseconds 1100
$r = Post-Form $admin ('/forum/t/' + $tid + '/reply') @{ _csrf = $csrfAd; body = 'P7 未读徽章回复' }
Check 'admin reply published' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $bob '/forum'
Check 'unread badge on list' ($r.Content -match 'fh-badge new')

$r = Get-Page $alice '/me/topics'
Check 'my topics page 200' ($r.StatusCode -eq 200 -and $r.Content -match '端到端测试主题') ("status=" + $r.StatusCode)

# 详情页 SEO 头 + 真实 404
$r = Get-Page $g ('/forum/t/' + $tid)
Check 'thread has description' ($r.Content -match 'name="description" content="[^"]+"')
Check 'thread has canonical' ($r.Content -match 'rel="canonical" href="http[^"]*/forum/t/' + $tid)
Check 'thread has og:title' ($r.Content -match 'property="og:title"')
# 内联图标（sprite 按需注入）+ 等级勋章
Check 'thread medal rendered' ($r.Content -match 'class="lv-medal"' -and $r.Content -match 'href="#m-')
$r = Get-Page $g '/forum/t/999999'
Check 'missing topic 404' ($r.StatusCode -eq 404) ("status=" + $r.StatusCode)
$r = Get-Page $g '/forum'
Check 'mobile category nav' ($r.Content -match 'fh-catmobile')
Check 'icon sprite on list' ($r.Content -match 'class="ic-sprite"' -and $r.Content -match 'href="#i-clock"')
$r = Get-Page $admin '/admin'
Check 'admin dashboard icons' ($r.Content -match 'class="admin-links"' -and $r.Content -match 'href="#i-users"')
Check 'admin entry in topbar' ($r.Content -match 'href="/admin"><svg' -and $r.Content -match '后台</a>')

# 后台：板块管理 / 邀请码 / 审核筛选 / 审计 CSV
$r = Get-Page $admin '/admin/categories'
Check 'admin categories 200' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Post-Form $admin '/admin/categories/save' @{ _csrf = $csrfAd; name = '端到端板块'; slug = 'e2e-board'; description = '测试板块'; sort_order = '9' }
Check 'category saved' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $g '/forum'
Check 'new category visible' ($r.Content -match '端到端板块')
$r = Get-Page $admin '/admin/categories'
# 页面上每个板块都有删除链接 ⇒ 取最大 id（刚建的那个），不能拿第一个（默认板块有主题，会被拒）
$catIds = [regex]::Matches($r.Content, '/admin/categories/(\d+)/delete') | ForEach-Object { [int]$_.Groups[1].Value }
$catId = ($catIds | Measure-Object -Maximum).Maximum
Check 'category id parsed' ($catId -gt 0) ("id=" + $catId)
$r = Post-Form $admin ('/admin/categories/' + $catId + '/delete') @{ _csrf = $csrfAd }
Check 'category deleted' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Get-Page $g '/forum'
Check 'category gone' (-not ($r.Content -match '端到端板块'))

$r = Get-Page $admin '/admin/invitations'
Check 'admin invitations 200' ($r.StatusCode -eq 200 -and $r.Content -match '邀请码') ("status=" + $r.StatusCode)
$r = Get-Page $admin '/admin/review?kind=topic&status=published'
Check 'review status filter' ($r.Content -match '端到端测试主题' -and $r.Content -match 'value="published" selected')
$r = Get-Page $admin '/admin/audit.csv'
Check 'audit csv ok' ($r.StatusCode -eq 200 -and ($r.Headers['Content-Type'] -join ';') -match 'text/csv') ("status=" + $r.StatusCode)
Check 'audit csv has rows' ($r.Content -match 'forum\.' ) ("")

# 禁言：期间不能发言，解除后恢复
$r = Post-Form $admin ('/admin/users/' + $bobId) @{ _csrf = $csrfAd; action = 'save'; role = 'user'; status = 'active'; trust = '0'; mute_hours = '1'; ban_hours = '0'; status_reason = '端到端禁言' }
Check 'user muted' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Post-Form $bob ('/forum/t/' + $tid + '/reply') @{ _csrf = $csrfB; body = '禁言期间的回复' }
Check 'muted cannot reply' ($r.StatusCode -eq 400 -and $r.Content -match '禁言') ("status=" + $r.StatusCode)
$r = Post-Form $admin ('/admin/users/' + $bobId) @{ _csrf = $csrfAd; action = 'save'; role = 'user'; status = 'active'; trust = '0'; mute_hours = '0'; ban_hours = '0' }
Check 'user unmuted' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
$r = Post-Form $bob ('/forum/t/' + $tid + '/reply') @{ _csrf = $csrfB; body = '解除禁言后的回复' }
Check 'unmuted can reply again' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)

# ==================== 9. 退出登录 ====================
$r = Post-Form $alice '/logout' @{ _csrf = $csrfA }
Check 'logout ok' ($r.StatusCode -eq 200)
$r = Get-Page $alice '/me'
Check 'after logout not logged in' ($r.Content -notmatch 'alice')


# ==================== 关服务 + 汇总 ====================
if ($proc -and -not $proc.HasExited) { $proc.Kill() }
# 全绿才清理临时库；失败时保留现场便于排查
if ($script:fail -eq 0) {
    Remove-Item -LiteralPath $db, "$db-wal", "$db-shm" -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $storage, $backups -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Output ("---- FAILED: " + $script:fail + " ----")
if ($script:fail -gt 0) { exit 1 }
