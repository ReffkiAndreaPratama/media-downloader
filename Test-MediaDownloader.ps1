# Tes mandiri Media Downloader - berjalan di SALINAN sementara.
# Pakai: powershell -ExecutionPolicy Bypass -File .\Test-MediaDownloader.ps1

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:Pass = 0
$script:Fail = 0
$script:OkId = ''

function Test-Item {
    param([string]$Name, [scriptblock]$Body)
    try {
        & $Body
        Write-Host "  PASS  $Name" -ForegroundColor Green
        $script:Pass++
    } catch {
        Write-Host "  FAIL  $Name" -ForegroundColor Red
        Write-Host "        $($_.Exception.Message)" -ForegroundColor DarkRed
        $script:Fail++
    }
}

function Get-FreePort {
    $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)
    $listener.Start()
    $port = $listener.LocalEndpoint.Port
    $listener.Stop()
    return $port
}

function Wait-Server {
    param([int]$Port, $Proc)
    for ($i = 0; $i -lt 40; $i++) {
        Start-Sleep -Milliseconds 500
        if ($Proc.HasExited) { throw "Server berhenti terlalu cepat (exit $($Proc.ExitCode))" }
        $client = [System.Net.Sockets.TcpClient]::new()
        try {
            if ($client.ConnectAsync('127.0.0.1', $Port).Wait(800) -and $client.Connected) { return }
        } catch { } finally { $client.Dispose() }
    }
    throw "Server tidak siap di port $Port"
}

function Wait-Status {
    param([string]$Id, [string]$Want, [int]$TimeoutSec = 40)
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Milliseconds 400
        try {
            $items = (Invoke-RestMethod "$Base/api/queue" -TimeoutSec 5).items
        } catch {
            Write-Host "        (poll: $($_.Exception.Message))" -ForegroundColor DarkYellow
            continue
        }
        $item = $items | Where-Object { $_.id -eq $Id }
        if ($item -and $item.status -eq $Want) { return $item }
    }
    throw "Item $Id tidak mencapai status '$Want'"
}

Write-Host ''
Write-Host '  Media Downloader - Tes Mandiri' -ForegroundColor Cyan
Write-Host '  ------------------------------ ' -ForegroundColor Cyan
Write-Host ''

$temp = Join-Path $env:TEMP ('media_dl_test_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null
Copy-Item (Join-Path $Root '*') $temp -Recurse -Force

$Port = Get-FreePort
$Base = "http://localhost:$Port"

# pengunduh palsu: menulis file hasil, atau gagal bila URL mengandung 'gagal'
$fake = Join-Path $temp 'fake_dl.ps1'
@'
param([string]$Url, [string]$OutDir)
Write-Output "mengunduh $Url"
if ($Url -match 'gagal') { Write-Output 'simulasi gagal'; exit 1 }
New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
Set-Content -LiteralPath (Join-Path $OutDir 'hasil.txt') -Value $Url
'@ | Set-Content -LiteralPath $fake -Encoding UTF8

$config = @{
    port    = $Port
    outDir  = 'downloads'
    command = @('powershell', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $fake, '{url}', '{outdir}')
}
$config | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $temp 'config\downloader.json') -Encoding UTF8

$outFile = Join-Path $temp 'server.out'
$errFile = Join-Path $temp 'server.err'
$argLine = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -Port {1} -NoBrowser' -f (Join-Path $temp 'Start-Downloader.ps1'), $Port
$proc = Start-Process powershell -ArgumentList $argLine -PassThru -WindowStyle Hidden -RedirectStandardOutput $outFile -RedirectStandardError $errFile

try {
    Wait-Server -Port $Port -Proc $proc

    Test-Item 'API info merespons' {
        $info = Invoke-RestMethod "$Base/api/info"
        if ([int]$info.port -ne $Port) { throw "port salah: $($info.port)" }
        if ($info.outDir -ne 'downloads') { throw "outDir salah: $($info.outDir)" }
    }

    Test-Item 'UI & aset statis tersedia' {
        $html = (Invoke-WebRequest "$Base/" -UseBasicParsing).Content
        if ($html -notmatch 'Media Downloader') { throw 'index.html tidak valid' }
        $css = (Invoke-WebRequest "$Base/css/style.css" -UseBasicParsing).Content
        if ($css -notmatch '--lime') { throw 'style.css tidak valid' }
        $js = (Invoke-WebRequest "$Base/js/app.js" -UseBasicParsing).Content
        if ($js -notmatch 'loadQueue') { throw 'app.js tidak valid' }
    }

    Test-Item 'Unduhan sukses: antrean, file hasil, log' {
        $r = Invoke-RestMethod "$Base/api/queue" -Method Post -Body (@{ url = 'https://contoh.test/video-1' } | ConvertTo-Json) -ContentType 'application/json' -TimeoutSec 10
        if (-not $r.ok -or -not $r.item.id) { throw 'gagal menambah antrean' }
        $script:OkId = $r.item.id
        $item = Wait-Status -Id $script:OkId -Want 'done'
        if ([int]$item.exit -ne 0) { throw "exit code $($item.exit)" }
        $hasil = Join-Path $temp 'downloads\hasil.txt'
        if (-not (Test-Path -LiteralPath $hasil)) { throw 'file hasil tidak dibuat' }
        if ((Get-Content -LiteralPath $hasil -Raw) -notmatch 'video-1') { throw 'isi file hasil salah' }
        $log = (Invoke-RestMethod "$Base/api/log?id=$($script:OkId)" -TimeoutSec 10).log
        if ($log -notmatch 'mengunduh') { throw 'log tidak berisi progres' }
    }

    Test-Item 'Unduhan gagal: status error + exit 1' {
        $r = Invoke-RestMethod "$Base/api/queue" -Method Post -Body (@{ url = 'https://contoh.test/gagal' } | ConvertTo-Json) -ContentType 'application/json' -TimeoutSec 10
        $item = Wait-Status -Id $r.item.id -Want 'error'
        if ([int]$item.exit -ne 1) { throw "exit code harus 1, dapat $($item.exit)" }
        $log = (Invoke-RestMethod "$Base/api/log?id=$($r.item.id)").log
        if ($log -notmatch 'simulasi gagal') { throw 'log tidak berisi pesan gagal' }
        Invoke-RestMethod "$Base/api/queue?id=$($r.item.id)" -Method Delete | Out-Null
    }

    Test-Item 'Hapus item dari antrean' {
        Invoke-RestMethod "$Base/api/queue?id=$($script:OkId)" -Method Delete | Out-Null
        $items = (Invoke-RestMethod "$Base/api/queue").items
        if ($items | Where-Object { $_.id -eq $script:OkId }) { throw 'item masih ada setelah dihapus' }
    }

    Test-Item 'URL kosong ditolak (400)' {
        try {
            Invoke-RestMethod "$Base/api/queue" -Method Post -Body '{}' -ContentType 'application/json' | Out-Null
            throw 'seharusnya ditolak'
        } catch {
            $resp = $_.Exception.Response
            if (-not ($resp -and [int]$resp.StatusCode -eq 400)) { throw }
        }
    }

    Test-Item '404 untuk path yang tidak ada' {
        try {
            Invoke-WebRequest "$Base/tidak-ada.xyz" -UseBasicParsing | Out-Null
            throw 'seharusnya 404'
        } catch {
            $resp = $_.Exception.Response
            if (-not ($resp -and [int]$resp.StatusCode -eq 404)) { throw }
        }
    }
} finally {
    if ($proc -and -not $proc.HasExited) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue }
    Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host ''
    Write-Host "  Hasil: $script:Pass lulus, $script:Fail gagal" -ForegroundColor $(if ($script:Fail -eq 0) { 'Green' } else { 'Red' })
    Write-Host ''
    if ($script:Fail -gt 0) { exit 1 }
}
