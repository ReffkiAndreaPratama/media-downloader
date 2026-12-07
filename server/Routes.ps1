# Routing HTTP media downloader

function Get-LanIpAddress {
    try {
        $route = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
            Sort-Object RouteMetric | Select-Object -First 1
        if ($route) {
            $addr = Get-NetIPAddress -InterfaceIndex $route.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
                Select-Object -First 1
            if ($addr -and $addr.IPAddress) { return $addr.IPAddress }
        }
    } catch { }
    return '127.0.0.1'
}

function Get-JsonBody {
    param($Request)
    $text = Read-BodyText -Request $Request
    if (-not $text.Trim()) { return $null }
    return ($text | ConvertFrom-Json)
}

function Invoke-DownloaderRoute {
    param($Request, $Stream, [string]$Root, [int]$Port, $Config)

    $method = $Request.Method
    $path = $Request.Path

    try {
        if ($path -eq '/api/info') {
            Send-JsonResponse -Stream $Stream -Data @{ ip = Get-LanIpAddress; port = $Port; hostname = $env:COMPUTERNAME; outDir = [string]$Config.outDir }
            return
        }

        if ($path -eq '/api/queue') {
            if ($method -eq 'GET') {
                # lazy scheduler: jalankan item berikutnya bila tidak ada yang berjalan
                try { Start-NextJob -Root $Root -Config $Config | Out-Null } catch { }
                Send-JsonResponse -Stream $Stream -Data @{ ok = $true; items = @(Get-QueueItems) }
                return
            }
            if ($method -eq 'POST') {
                $payload = Get-JsonBody -Request $Request
                try {
                    $item = Add-QueueItem -Url ([string]$payload.url)
                    $started = Start-NextJob -Root $Root -Config $Config
                    Send-JsonResponse -Stream $Stream -Data @{ ok = $true; item = $item; started = $started }
                } catch {
                    Send-JsonResponse -Stream $Stream -StatusCode 400 -Data @{ ok = $false; message = $_.Exception.Message }
                }
                return
            }
            if ($method -eq 'DELETE') {
                $id = ''
                if ($Request.Query.ContainsKey('id')) { $id = [string]$Request.Query['id'] }
                Remove-QueueItem -Id $id
                Send-JsonResponse -Stream $Stream -Data @{ ok = $true }
                return
            }
            Send-JsonResponse -Stream $Stream -StatusCode 405 -Data @{ ok = $false; message = 'Method tidak didukung' }
            return
        }

        if ($path -eq '/api/log') {
            $id = ''
            if ($Request.Query.ContainsKey('id')) { $id = [string]$Request.Query['id'] }
            $safe = $id -replace '[^a-zA-Z0-9]', ''
            $logPath = Join-Path (Join-Path (Join-Path $Root 'data') 'logs') "$safe.log"
            $text = ''
            if (Test-Path -LiteralPath $logPath) {
                $text = Get-Content -LiteralPath $logPath -Raw -Encoding UTF8
                # log lama bisa berisi potongan UTF-16 (redirection `*>>`); buang NUL agar tetap terbaca
                if ($text) { $text = $text -replace [char]0, '' }
            }
            Send-JsonResponse -Stream $Stream -Data @{ ok = $true; id = $safe; log = $text }
            return
        }

        if ($path -eq '/api/open' -and $method -eq 'POST') {
            $outDir = [string]$Config.outDir
            if (-not [System.IO.Path]::IsPathRooted($outDir)) { $outDir = Join-Path $Root $outDir }
            if (-not (Test-Path -LiteralPath $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
            Start-Process explorer.exe -ArgumentList $outDir
            Send-JsonResponse -Stream $Stream -Data @{ ok = $true }
            return
        }

        # ---------- static ----------
        if ($path -eq '/') { $path = '/index.html' }
        if ($path -match '\.\.') {
            Send-JsonResponse -Stream $Stream -StatusCode 400 -Data @{ ok = $false; message = 'Path tidak valid' }
            return
        }
        $relative = $path.TrimStart('/') -replace '/', [System.IO.Path]::DirectorySeparatorChar
        $full = Join-Path (Join-Path $Root 'public') $relative
        if (Test-Path -LiteralPath $full -PathType Leaf) {
            $ext = [System.IO.Path]::GetExtension($full).ToLowerInvariant()
            $mime = 'application/octet-stream'
            if ($script:MimeTypes.ContainsKey($ext)) { $mime = $script:MimeTypes[$ext] }
            $bytes = [System.IO.File]::ReadAllBytes($full)
            Send-HttpResponse -Stream $Stream -StatusCode 200 -ContentType $mime -Body $bytes
            return
        }

        Send-HttpResponse -Stream $Stream -StatusCode 404 -ContentType 'text/plain; charset=utf-8' -Body ([System.Text.Encoding]::UTF8.GetBytes('Not found'))
    } catch {
        try { Send-JsonResponse -Stream $Stream -StatusCode 500 -Data @{ ok = $false; message = $_.Exception.Message } } catch { }
    }
}

