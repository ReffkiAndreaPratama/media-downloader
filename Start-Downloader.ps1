param(
    [int]$Port = 0,
    [switch]$NoBrowser,
    [switch]$FirewallRule
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path

. (Join-Path $Root 'server\HttpServer.ps1')
. (Join-Path $Root 'server\Queue.ps1')
. (Join-Path $Root 'server\Routes.ps1')

$configPath = Join-Path $Root 'config\downloader.json'
$config = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ($Port -le 0) {
    if ($config.port) { $Port = [int]$config.port } else { $Port = 8759 }
}

Initialize-Queue -DataDir (Join-Path $Root 'data')

if ($FirewallRule) {
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if ($isAdmin) {
        netsh advfirewall firewall delete rule name="Media Downloader" | Out-Null
        netsh advfirewall firewall add rule name="Media Downloader" dir=in action=allow protocol=TCP localport=$Port | Out-Null
        Write-Host "Aturan firewall ditambahkan untuk port $Port." -ForegroundColor Green
    } else {
        Write-Warning 'Butuh Administrator untuk menambah aturan firewall.'
    }
}

$ip = Get-LanIpAddress
Write-Host ''
Write-Host '  Media Downloader' -ForegroundColor Cyan
Write-Host '  ----------------' -ForegroundColor Cyan
Write-Host "  HP : http://${ip}:$Port/" -ForegroundColor Yellow
Write-Host "  PC : http://localhost:$Port/" -ForegroundColor Yellow
Write-Host ''
Write-Host "  Perintah unduh: $((@($config.command)) -join ' ')" -ForegroundColor DarkGray
Write-Host '  Tekan Ctrl+C untuk berhenti.' -ForegroundColor DarkGray
Write-Host ''

if (-not $NoBrowser) { Start-Process "http://localhost:$Port/" }

try {
    Start-DownloaderServer -Port $Port -Handler {
        param($req, $stream)
        Invoke-DownloaderRoute -Request $req -Stream $stream -Root $Root -Port $Port -Config $config
    }
} catch [System.Net.Sockets.SocketException] {
    Write-Host "Tidak bisa memakai port $Port. Coba: .\Start-Downloader.ps1 -Port 8761" -ForegroundColor Red
} finally {
    Write-Host 'Server berhenti.' -ForegroundColor DarkGray
}
