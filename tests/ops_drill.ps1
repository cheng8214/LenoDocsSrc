# ops_drill.ps1 —— 运维演练：在线备份 → 恢复 → 多 worker 并发读写
#
# 用法（PowerShell 7）：
#   pwsh -NoProfile -ExecutionPolicy Bypass -File D:\CLeno\LenoDocsSrc\tests\ops_drill.ps1
#
# 做三件事：
#   ① 服务运行中执行 `lenodocs.leno backup`（VACUUM INTO + integrity_check）
#   ② 删掉现库、把备份换回去，重启后数据仍在（恢复演练）
#   ③ 4 个 worker 下并发 GET 60 次 + 并发写 25 条评论：不允许出现 5xx，
#      且评论条数与请求数完全一致（SQLite 锁 + busy_timeout 的真实校验）
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

$root = 'D:\CLeno\LenoDocsSrc'
$leno = 'D:\CLeno\Leno\build\leno.exe'
$port = 8125
$base = 'http://127.0.0.1:' + $port
$tmp = Join-Path $env:TEMP ('leno_ops_' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
$db = Join-Path $root 'data\_ops_drill.db'
$storage = Join-Path $root 'data\_ops_drill_storage'
$backups = Join-Path $root 'data\_ops_drill_backups'
$log = Join-Path $tmp 'server.log'
$PW = 'TestPass12345!'
$script:fail = 0

function Step($name) { Write-Output ("== " + $name) }
function Check($name, $cond, $extra = '') {
    if ($cond) { Write-Output ("PASS  " + $name) }
    else { Write-Output ("FAIL  " + $name + "  " + $extra); $script:fail++ }
}
function NewSess { New-Object Microsoft.PowerShell.Commands.WebRequestSession }
function Get-Page($sess, $url) {
    Invoke-WebRequest -UseBasicParsing -WebSession $sess -Uri ($base + $url) -SkipHttpErrorCheck -TimeoutSec 20
}
function Post-Form($sess, $url, $body) {
    Invoke-WebRequest -UseBasicParsing -WebSession $sess -Uri ($base + $url) -Method Post -Body $body -SkipHttpErrorCheck -TimeoutSec 20
}
function Csrf($sess) { [regex]::Match((Get-Page $sess '/me').Content, 'name="_csrf" value="([^"]+)"').Groups[1].Value }

function Start-Server {
    $p = Start-Process -FilePath $leno `
        -ArgumentList @('--no-cache', (Join-Path $root 'lenodocs.leno'), "$port", '127.0.0.1', '4') `
        -RedirectStandardOutput $log -RedirectStandardError "$log.err" -PassThru -WindowStyle Hidden
    for ($i = 0; $i -lt 60; $i++) {
        Start-Sleep -Milliseconds 500
        try { if ((Invoke-WebRequest -UseBasicParsing -Uri ($base + '/health') -TimeoutSec 2).StatusCode -eq 200) { return $p } } catch { }
    }
    Write-Output '服务启动失败：'
    Get-Content -LiteralPath $log -ErrorAction SilentlyContinue | Select-Object -Last 20
    if ($p -and -not $p.HasExited) { $p.Kill() }
    exit 1
}

# 跑一次维护 CLI；硬超时，避免脚本整体卡死（拿不到输出时也不静默）
function Run-Cli($argList, $timeoutSec = 120) {
    $o = Join-Path $tmp ('cli_' + [Guid]::NewGuid().ToString('N').Substring(0, 6) + '.txt')
    $p = Start-Process -FilePath $leno -ArgumentList $argList -NoNewWindow -PassThru `
        -RedirectStandardOutput $o -RedirectStandardError "$o.err"
    if (-not $p.WaitForExit($timeoutSec * 1000)) {
        $p.Kill()
        throw ("CLI 超时 " + $timeoutSec + "s：" + ($argList -join ' '))
    }
    return (Get-Content -LiteralPath $o -Raw -ErrorAction SilentlyContinue)
}

# ==================== 准备：临时库 + 管理员 + 一条已发布文章 ====================
New-Item -ItemType Directory -Force -Path $tmp | Out-Null
Get-Process leno -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $leno } | Stop-Process -Force
Start-Sleep -Milliseconds 400
Remove-Item -LiteralPath $db, "$db-wal", "$db-shm" -Force -ErrorAction SilentlyContinue
Remove-Item -LiteralPath $storage, $backups -Recurse -Force -ErrorAction SilentlyContinue
$env:COMMUNITY_DB = $db
$env:DOCS_STORAGE_DIR = $storage
$env:DOCS_BACKUP_DIR = $backups
$env:DOCS_COOKIE_SECURE = '0'

'AdminPass12345!' | & $leno --no-cache (Join-Path $root 'lenodocs.leno') create-admin root | Out-Null
$srv = Start-Server
Step ('服务已启动（4 worker）：' + $base)

$admin = NewSess
$null = Post-Form $admin '/login' @{ username = 'root'; password = 'AdminPass12345!' }
$csrfAd = Csrf $admin

$alice = NewSess
$null = Post-Form $alice '/register' @{ username = 'alice'; email = 'alice@ops.test'; password = $PW; password2 = $PW }
$csrfA = Csrf $alice
$null = Post-Form $alice '/forum/new' @{ _csrf = $csrfA; category_id = '1'; title = '演练主题'; body = '恢复演练用正文' }
$tid = [regex]::Match((Get-Page $admin '/admin/review?kind=topic').Content, '/admin/review/topic/(\d+)').Groups[1].Value
Check '准备：主题进入待审' ($tid -ne '') ("id=" + $tid)
$null = Post-Form $admin ('/admin/review/topic/' + $tid) @{ _csrf = $csrfAd; action = 'publish' }
$guest = NewSess
$r = Get-Page $guest ('/forum/t/' + $tid)
Check '准备：主题已公开' ($r.StatusCode -eq 200 -and $r.Content -match '恢复演练用正文') ("status=" + $r.StatusCode + " tid=" + $tid)
# 评论只挂在资源上（博客下线）：用启动时同步进来的官方发行包做并发写的目标
$oid = [regex]::Match((Get-Page $guest '/resources').Content, '/resources/(\d+)">Leno 语言').Groups[1].Value
Check '准备：官方资源存在' ($oid -ne '') ("id=" + $oid)

$bob = NewSess
$null = Post-Form $bob '/register' @{ username = 'bob'; email = 'bob@ops.test'; password = $PW; password2 = $PW }
$csrfB = Csrf $bob
$sidB = ($bob.Cookies.GetCookies($base) | Where-Object { $_.Name -eq 'leno_sid' }).Value

# ==================== ① 并发读：60 次，不允许 5xx ====================
Step '并发读 60 次'
$urls = @('/forum', '/forum/rss.xml', '/resources', '/sitemap.xml', '/module_strings.html', '/api/reference')
$codeDir = Join-Path $tmp 'codes'
New-Item -ItemType Directory -Force -Path $codeDir | Out-Null
$procs = @()
for ($i = 0; $i -lt 60; $i++) {
    $u = $urls[$i % $urls.Count]
    $out = Join-Path $codeDir ("code_" + $i + ".txt")
    $procs += Start-Process -FilePath 'curl.exe' -ArgumentList @('-s', '-m', '20', '-o', 'NUL', '-w', '%{http_code}', ($base + $u)) `
        -NoNewWindow -PassThru -RedirectStandardOutput $out
}
$procs | ForEach-Object { $null = $_.WaitForExit(60000) }
$codes = Get-ChildItem $codeDir -Filter 'code_*.txt' | ForEach-Object { (Get-Content -LiteralPath $_.FullName -Raw).Trim() }
$bad = $codes | Where-Object { $_ -notin @('200', '304') }
Check '并发读无 5xx' ($bad.Count -eq 0) ("异常码：" + (($bad | Group-Object | ForEach-Object { $_.Name + 'x' + $_.Count }) -join ','))

# ==================== ② 并发写：25 条评论（4 worker 抢同一张表） ====================
Step '并发写 25 条评论'
$writeDir = Join-Path $tmp 'writes'
New-Item -ItemType Directory -Force -Path $writeDir | Out-Null
$wprocs = @()
for ($i = 0; $i -lt 25; $i++) {
    $out = Join-Path $writeDir ("w_" + $i + ".txt")
    $body = "body=并发评论第" + $i + "条&target_type=resource&target_id=" + $oid + "&_csrf=" + $csrfB
    $wprocs += Start-Process -FilePath 'curl.exe' -ArgumentList @(
        '-s', '-m', '30', '-o', 'NUL', '-w', '%{http_code}', '-b', "leno_sid=$sidB", '-d', $body, ($base + '/comments')) `
        -NoNewWindow -PassThru -RedirectStandardOutput $out
}
$wprocs | ForEach-Object { $null = $_.WaitForExit(90000) }
$wcodes = Get-ChildItem $writeDir -Filter 'w_*.txt' | ForEach-Object { (Get-Content -LiteralPath $_.FullName -Raw).Trim() }
# 429 = 触发评论限流（同一 IP 的窗口上限），属于预期行为；这里只禁止 5xx。
$w5xx = $wcodes | Where-Object { $_ -match '^5' }
$wok = ($wcodes | Where-Object { $_ -eq '303' }).Count
Check '并发写无 5xx' ($w5xx.Count -eq 0) ("5xx=" + $w5xx.Count + " 明细：" + (($wcodes | Group-Object | ForEach-Object { $_.Name + 'x' + $_.Count }) -join ','))
Check '写入成功数 > 0' ($wok -gt 0) ("成功=" + $wok)

$adminHome = (Get-Page $admin '/admin').Content
$pendingComments = [regex]::Match($adminHome, '<b>(\d+)</b><span>评论</span>').Groups[1].Value
Check '评论条数=成功请求数' ($pendingComments -eq [string]$wok) ("待审评论=" + $pendingComments + " 成功=" + $wok)

# ==================== ③ 在线备份（服务不停） ====================
Step '在线备份'
$bakOut = Run-Cli @('--no-cache', (Join-Path $root 'lenodocs.leno'), 'backup') 120
$bakPath = [regex]::Match($bakOut, '备份完成并通过完整性检查：(.+\.db)').Groups[1].Value.Trim()
Check '在线备份成功' ($bakPath -ne '' -and (Test-Path $bakPath)) ("path=" + $bakPath)

# ==================== ④ 恢复演练：删现库 → 换回备份 → 重启后数据仍在 ====================
Step '恢复演练'
if ($srv -and -not $srv.HasExited) { $srv.Kill() }
Start-Sleep -Milliseconds 800
Move-Item -LiteralPath $db -Destination ($db + '.broken') -Force
Remove-Item -LiteralPath "$db-wal", "$db-shm" -Force -ErrorAction SilentlyContinue
Copy-Item -LiteralPath $bakPath -Destination $db -Force
$srv2 = Start-Server

$alice2 = NewSess
$r = Post-Form $alice2 '/login' @{ username = 'alice'; password = $PW }
Check '恢复后能登录' ($r.StatusCode -eq 200 -and $r.Content -notmatch '用户名或密码') ("status=" + $r.StatusCode)
$r = Get-Page $alice2 '/me'
Check '恢复后能进个人中心' ($r.Content -match 'alice')
$r = Get-Page $alice2 ('/forum/t/' + $tid)
Check '恢复后主题正文可读' ($r.StatusCode -eq 200 -and $r.Content -match '恢复演练用正文') ("status=" + $r.StatusCode)
$r = Get-Page $alice2 '/resources'
Check '恢复后官方资源仍在' ($r.Content -match 'Leno 语言')

# ==================== 收尾 ====================
if ($srv2 -and -not $srv2.HasExited) { $srv2.Kill() }
Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
if ($script:fail -eq 0) {
    Remove-Item -LiteralPath $db, "$db.broken", "$db-wal", "$db-shm" -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $storage, $backups -Recurse -Force -ErrorAction SilentlyContinue
} else {
    Write-Output ("现场保留：" + $db + " / " + $backups)
}
Write-Output ("---- FAILED: " + $script:fail + " ----")
if ($script:fail -gt 0) { exit 1 }
