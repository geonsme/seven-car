param([string]$Directory = "dist", [string]$Proxy = $env:HTTPS_PROXY)
$ErrorActionPreference = "Stop"
$repo = "geonsme/seven-car"
$metadata = Join-Path $Directory "update.json"
$meta = Get-Content -Raw -Encoding utf8 $metadata | ConvertFrom-Json
if ($meta.version -notmatch '^\d+\.\d+\.\d+$') {throw "Invalid version"}
$apk = Join-Path $Directory "SevenCar-$($meta.version).apk"
if ((Get-FileHash $apk -Algorithm SHA256).Hash -ne $meta.sha256 -or (Get-Item $apk).Length -ne $meta.size) {throw "APK verification failed"}
$previous = $env:HTTPS_PROXY
try {
    if (!$Proxy) {
        $settings = Get-ItemProperty 'HKCU:/Software/Microsoft/Windows/CurrentVersion/Internet Settings' -ErrorAction SilentlyContinue
        if ($settings.ProxyServer -match '^(127\.0\.0\.1|localhost):(\d+)$') {$Proxy = "http://$($settings.ProxyServer)"}
    }
    if ($Proxy) {
        $uri = [uri]$Proxy
        if (!$uri.IsLoopback -or $uri.Scheme -notin 'http','https','socks5') {throw "Use a local proxy"}
        $probe = [Net.Sockets.TcpClient]::new()
        try {
            if ($probe.ConnectAsync($uri.Host,$uri.Port).Wait(800) -and $probe.Connected) {
                $env:HTTPS_PROXY = $Proxy
                Write-Host "Using local proxy on port $($uri.Port)"
            }
        } catch {} finally {$probe.Dispose()}
    }
    if (!$env:HTTPS_PROXY) {Write-Host "Local proxy offline. Using direct HTTPS."}
    $tag = "v$($meta.version)"
    gh release create $tag $apk $metadata -R $repo --target main --title "Seven $($meta.version)" --notes "手机和车机请使用同一个 APK。整包 SHA-256 为 $($meta.sha256)。使用说明见仓库首页。"
    if ($LASTEXITCODE -ne 0) {throw "Release failed. Inspect the draft and its assets before retrying."}
} finally {$env:HTTPS_PROXY = $previous}
