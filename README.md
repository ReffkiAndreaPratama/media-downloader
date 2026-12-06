# Media Downloader

**Central download queue for your PC - paste a link from your phone and the PC downloads it.**

The download command is fully configurable (`yt-dlp`, `curl`, `aria2`, …), so the app works
with whatever tool you already use. Plain Windows PowerShell - no Node, Python or build step.

![Platform: Windows 10/11](https://img.shields.io/badge/platform-Windows%2010%2F11-0078D6)
![PowerShell 5.1+](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE)
![Dependencies: none](https://img.shields.io/badge/dependencies-none-success)
![License: MIT](https://img.shields.io/badge/license-MIT-green)

## What it does

- Web UI served from the PC, usable from any phone on the same Wi-Fi.
- One download at a time; the queue is persisted in `data/queue.json`.
- Per-item log, status (`queued` / `running` / `done` / `error`) and exit code.
- Every job runs in a hidden worker process (`worker.ps1`), so the server stays responsive.
- Configurable download command with `{url}`, `{outdir}` and `{id}` placeholders.
- Optional Windows Firewall helper (`-FirewallRule`).

## Requirements

- Windows 10 or 11 with Windows PowerShell 5.1+
- A downloader tool on `PATH` (for example [`yt-dlp`](https://github.com/yt-dlp/yt-dlp))
- Phone and PC on the same Wi-Fi network

## Quick start

```powershell
.\Start-Downloader.ps1
```

Open `http://localhost:8759/` on the PC, or `http://PC-IP:8759/` on the phone (the address
is printed in the terminal).

If the phone cannot connect, Windows Firewall is usually the culprit. Run once as
Administrator:

```powershell
Start-Process powershell -Verb RunAs -ArgumentList '-ExecutionPolicy','Bypass','-File',"$PWD\Start-Downloader.ps1",'-FirewallRule'
```

### Launcher options

| Option | Meaning |
| --- | --- |
| `-Port 8761` | Use another port (default from `config/downloader.json`, else `8759`). |
| `-NoBrowser` | Do not open the browser on start. |
| `-FirewallRule` | Add an inbound firewall rule for the port (needs Administrator). |

## Configuration `config/downloader.json`

```json
{
  "port": 8759,
  "outDir": "downloads",
  "command": ["yt-dlp", "-o", "{outdir}/%(title)s.%(ext)s", "{url}"]
}
```

| Key | Meaning |
| --- | --- |
| `port` | Default HTTP port. |
| `outDir` | Output folder. Relative paths are resolved from the repo root. |
| `command` | Command line as an array. Placeholders `{url}`, `{outdir}` and `{id}` are replaced per job. |

Install `yt-dlp` (`winget install yt-dlp`) for YouTube/Instagram/etc., or point `command`
at `curl`, `aria2c` or any other downloader.

## How it works

```
phone browser ──Wi-Fi──► PowerShell TcpListener ──► routes ──► queue (data/queue.json)
                                                              └─ worker.ps1 per job
                                                                  └─ your download command
```

- A new item is appended to `data/queue.json` and the next queued job is started.
- `worker.ps1` runs the configured command, streams its output to `data/logs/<id>.log` and
  writes the final status to `data/jobs/<id>.json`.
- The UI polls `/api/queue` and shows status, exit code and the log of every item.

## API

| Endpoint | Method | Description |
| --- | --- | --- |
| `/api/info` | GET | LAN IP, port, hostname, output folder |
| `/api/queue` | GET | List queue items with status |
| `/api/queue` | POST | Add `{ "url": "..." }` |
| `/api/queue?id=` | DELETE | Remove an item |
| `/api/log?id=` | GET | Log text of one job |
| `/api/open` | POST | Open the output folder in Explorer |

## Self test

```powershell
powershell -ExecutionPolicy Bypass -File .\Test-MediaDownloader.ps1
```

The test works on a temporary copy of the repo: it starts the server on a free port with a
fake downloader command, then checks the static UI, a successful download (file + log +
status), a failing download (status `error`, exit code 1), queue deletion, `400` for an
empty URL and `404` for a missing path. No external network or downloader is needed.

## FAQ

**The queue stays at `queued`.** Check `data/logs/<id>.log` - usually the command in
`config/downloader.json` is not installed or not on `PATH`.

**Port already in use.** Start with `.\Start-Downloader.ps1 -Port 8761`.

**Where are the files?** In `outDir` (`downloads/` by default), or press "Buka folder" in
the UI.

## License

[MIT](LICENSE) © Reffki Andrea Pratama

Bahasa Indonesia: [README.id.md](README.id.md)
