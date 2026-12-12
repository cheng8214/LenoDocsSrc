# e2e_community.ps1 —— 社区功能端到端验收（临时库 + 临时端口，不动正式 data/）
#
# 用法（PowerShell 7）：
#   pwsh -NoProfile -ExecutionPolicy Bypass -File D:\CLeno\LenoDocsSrc\tests\e2e_community.ps1
#
# 前提：站点已用 build_html.leno 生成到 site/；D:\CLeno\Leno\build\leno.exe 可用。
# 流程：删临时库 → CLI 建管理员 → 起服务（2 worker）→ 跑断言 → 关服务。
# 覆盖：静态站不受影响、注册/登录/CSRF、新用户投稿先审后发、审核发布、XSS 不执行、
#       论坛主题与回复计数、越权与无 CSRF 拒绝、资源上传/审核/下载、RSS、后台权限、退出。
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
    return Invoke-WebRequest -UseBasicParsing -WebSession $sess -Uri ($base + $url) -Method Post -Body $body -SkipHttpErrorCheck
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
$navExpect = '首页,作品,文档,API,博客,论坛,下载'
foreach ($p in @('/docs.html', '/api/reference', '/forum', '/resources', '/blog')) {
    $html = (Get-Page $g $p).Content
    $m = [regex]::Match($html, '<nav class="tutorialbar"[^>]*>(.*?)</nav>', 'Singleline')
    $items = ([regex]::Matches($m.Groups[1].Value, '>([^<>]+)</a>') | ForEach-Object { $_.Groups[1].Value }) -join ','
    Check ('nav 7 项一致 ' + $p) ($items -eq $navExpect) ('实际=' + $items)
}

# ==================== 1. 注册 / 会话 / CSRF ====================
$alice = NewSess
$r = Post-Form $alice '/register' @{ username = 'alice'; password = $PW; password2 = $PW }
Check 'register alice' ($r.StatusCode -eq 200 -and $r.Content -match 'alice') ("status=" + $r.StatusCode)
$csrfA = Csrf $alice
Check 'csrf token present' ($csrfA.Length -eq 48) ("len=" + $csrfA.Length)

# 未登录不能投稿
$r = Post-Form $g '/blog/submit' @{ title = 'x'; markdown = 'y'; action = 'publish' }
Check 'guest cannot submit post' ($r.StatusCode -eq 200 -and $r.Content -match '登录')

# ==================== 2. 新用户投稿 → pending ====================
$md = "这是端到端测试正文。`n`n<script>alert('xss')</script>`n`n[坏链接](javascript:alert(1))"
$r = Post-Form $alice '/blog/submit' @{ _csrf = $csrfA; title = '端到端测试文章'; summary = '摘要'; markdown = $md; action = 'publish' }
Check 'new user post -> pending' ($r.Content -match '等待审核') ("status=" + $r.StatusCode)
$loc = $r.BaseResponse.RequestMessage.RequestUri.AbsolutePath
$slug = [uri]::UnescapeDataString(($loc -replace '^/blog/', ''))
Check 'slug has chinese' ($slug -match '端到端测试文章') ("slug=" + $slug)
$slugEsc = [uri]::EscapeDataString($slug)

$r = Get-Page $alice '/me/posts'
Check 'author sees pending post' ($r.Content -match '端到端测试文章' -and $r.Content -match '待审核')

$r = Get-Page $g '/blog'
Check 'guest list hides pending' (-not ($r.Content -match '端到端测试文章'))
$r = Get-Page $g ('/blog/' + $slugEsc)
Check 'guest cannot open pending' ($r.StatusCode -eq 404) ("status=" + $r.StatusCode)
$r = Get-Page $alice ('/blog/' + $slugEsc)
Check 'author can open pending' ($r.StatusCode -eq 200 -and $r.Content -match '待审核')

$pid_post = [regex]::Match($r.Content, '/blog/edit/(\d+)').Groups[1].Value
Check 'post id parsed' ($pid_post -ne '') ("id=" + $pid_post)

# ==================== 3. 管理员审核发布 ====================
$admin = NewSess
$r = Post-Form $admin '/login' @{ username = 'root'; password = 'AdminPass12345!' }
Check 'admin login' ($r.StatusCode -eq 200 -and $r.Content -notmatch '用户名或密码') ("status=" + $r.StatusCode)
$csrfAd = Csrf $admin
$r = Get-Page $admin '/admin/review?kind=post'
Check 'review page lists post' ($r.Content -match '端到端测试文章')
$reviewId = [regex]::Match($r.Content, '/admin/review/post/(\d+)').Groups[1].Value
Check 'review id parsed' ($reviewId -ne '')

$r = Post-Form $admin ('/admin/review/post/' + $reviewId) @{ _csrf = $csrfAd; action = 'publish'; note = '内容合格' }
Check 'approve post 200' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)

$r = Get-Page $g '/blog'
Check 'guest list shows published' ($r.Content -match '端到端测试文章')
$r = Get-Page $g ('/blog/' + $slugEsc)
Check 'guest can open published' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
Check 'script escaped' ($r.Content -match '&lt;script&gt;' -and -not ($r.Content -match '<script>alert'))
Check 'javascript: link stripped' (-not ($r.Content -match 'href="javascript:'))
Check 'live script tags none' (-not ($r.Content -match '<script>alert'))

# ==================== 4. 论坛：主题 pending → 审核 ====================
# 正文带小标题：worker 线程渲染 Markdown 的标题去重路径（2026-12-12 线上 500 的回归点）
$r = Post-Form $alice '/forum/new' @{ _csrf = $csrfA; category_id = '1'; title = '端到端测试主题'; body = "主题正文`n`n## 小节标题`n`n<img src=x onerror=alert(1)>" }
Check 'topic created' ($r.StatusCode -eq 200 -and $r.Content -match '端到端测试主题') ("status=" + $r.StatusCode)
$r = Get-Page $g '/forum'
Check 'guest list hides pending topic' (-not ($r.Content -match '端到端测试主题'))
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

# ==================== 5. 回复计数 / 审核 ====================
$bob = NewSess
$r = Post-Form $bob '/register' @{ username = 'bob'; password = $PW; password2 = $PW }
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

# ==================== 6. 越权与 CSRF ====================
$r = Post-Form $bob ('/blog/edit/' + $pid_post) @{ _csrf = $csrfB; title = '劫持标题'; summary = ''; markdown = '劫持正文'; action = 'publish' }
Check 'bob cannot edit alice post' ($r.StatusCode -eq 403 -or $r.StatusCode -eq 404) ("status=" + $r.StatusCode)
$r = Get-Page $alice ('/blog/edit/' + $pid_post)
Check 'author edit page 200' ($r.StatusCode -eq 200 -and $r.Content -match '编辑文章') ("status=" + $r.StatusCode)

$r = Post-Form $alice '/comments' @{ target_type = 'post'; target_id = $pid_post; body = '无 csrf 的评论' }
Check 'comment without csrf rejected' ($r.StatusCode -eq 400) ("status=" + $r.StatusCode)

$r = Post-Form $alice '/blog/submit' @{ title = '跨站提交'; markdown = '正文内容'; action = 'publish' }
Check 'post without csrf rejected' ($r.StatusCode -eq 400) ("status=" + $r.StatusCode)

# ==================== 7. 资源上传 → 审核 → 下载 ====================
# PowerShell 的 -Form 发的 multipart 不合规（name 不带引号、缺首个分隔符），这里用 curl 模拟浏览器。
$tmp = Join-Path $env:TEMP 'leno_e2e_upload.txt'
Set-Content -LiteralPath $tmp -Value 'hello leno resource' -Encoding utf8
$sid = ($alice.Cookies.GetCookies($base) | Where-Object { $_.Name -eq 'leno_sid' }).Value
$r = Invoke-WebRequest -UseBasicParsing -WebSession $alice -Uri ($base + '/resources/submit') -SkipHttpErrorCheck
$csrfU = [regex]::Match($r.Content, 'name="_csrf" value="([^"]+)"').Groups[1].Value
$out = curl.exe -s -o NUL -w '%{http_code}' -b "leno_sid=$sid" -F "_csrf=$csrfU" -F 'name=端到端测试资源' -F 'version=1.0' -F 'platform=Windows' -F 'description=用于验证上传与审核' -F 'license=MIT' -F "file=@$tmp;type=text/plain" ($base + '/resources/submit')
Check 'resource submitted' ($out -eq '303') ("status=" + $out)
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

# ==================== 7.1 官方发行包（启动时按 _tpl/dl_data.leno 同步进 resources） ====================
$r = Get-Page $g '/resources'
Check 'official resource listed' ($r.Content -match 'Leno 语言' -and $r.Content -match '官方')
$oid = [regex]::Match($r.Content, '/resources/(\d+)">Leno 语言').Groups[1].Value
Check 'official id parsed' ($oid -ne '')
$r = Get-Page $g ('/resources/' + $oid)
Check 'official detail 200' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
Check 'official downloads via /dlc' ($r.Content -match 'href="/dlc/')
Check 'official has sha256' ($r.Content -match 'SHA256')

# ==================== 8. RSS / sitemap / 通知 / 后台权限 ====================
$r = Get-Page $g '/blog/rss.xml'
Check 'rss 200' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
Check 'rss has post' ($r.Content -match '端到端测试文章')

$r = Get-Page $g '/sitemap.xml'
Check 'sitemap 200' ($r.StatusCode -eq 200) ("status=" + $r.StatusCode)
Check 'sitemap keeps static urls' ($r.Content -match '/module_strings.html')
Check 'sitemap has blog post' ($r.Content -match [regex]::Escape('/blog/' + $slugEsc))
Check 'sitemap has forum topic' ($r.Content -match ('/forum/t/' + $tid))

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
