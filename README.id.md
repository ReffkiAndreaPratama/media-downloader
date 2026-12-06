# Media Downloader

**Antrean unduhan terpusat untuk PC - tempel tautan dari HP, PC yang mengunduh.**

Perintah unduh sepenuhnya bisa diatur (`yt-dlp`, `curl`, `aria2`, …), jadi aplikasi ini
cocok dengan alat yang sudah Anda pakai. PowerShell Windows murni - tanpa Node, Python
atau proses build.

![Platform: Windows 10/11](https://img.shields.io/badge/platform-Windows%2010%2F11-0078D6)
![PowerShell 5.1+](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE)
![Dependencies: none](https://img.shields.io/badge/dependencies-none-success)
![License: MIT](https://img.shields.io/badge/license-MIT-green)

## Fitur

- UI web dari PC, bisa dibuka dari HP di Wi-Fi yang sama.
- Satu unduhan berjalan sekaligus; antrean disimpan di `data/queue.json`.
- Log per item, status (`queued` / `running` / `done` / `error`) dan exit code.
- Tiap job berjalan di proses worker tersembunyi (`worker.ps1`), server tetap responsif.
- Perintah unduh bisa diatur dengan placeholder `{url}`, `{outdir}` dan `{id}`.
- Helper Windows Firewall opsional (`-FirewallRule`).

## Kebutuhan

- Windows 10/11 dengan Windows PowerShell 5.1+
- Alat pengunduh di `PATH` (misalnya [`yt-dlp`](https://github.com/yt-dlp/yt-dlp))
- HP dan PC di jaringan Wi-Fi yang sama

## Mulai cepat

```powershell
.\Start-Downloader.ps1
```

Buka `http://localhost:8759/` di PC, atau `http://IP-PC:8759/` di HP (alamatnya
ditampilkan di terminal).

Jika HP tidak bisa terhubung, biasanya Windows Firewall penyebabnya. Jalankan sekali
sebagai Administrator:

```powershell
Start-Process powershell -Verb RunAs -ArgumentList '-ExecutionPolicy','Bypass','-File',"$PWD\Start-Downloader.ps1",'-FirewallRule'
```

### Opsi launcher

| Opsi | Arti |
| --- | --- |
| `-Port 8761` | Pakai port lain (default dari `config/downloader.json`, jika kosong `8759`). |
| `-NoBrowser` | Jangan buka browser saat mulai. |
| `-FirewallRule` | Tambah aturan firewall masuk untuk port (butuh Administrator). |

## Konfigurasi `config/downloader.json`

```json
{
  "port": 8759,
  "outDir": "downloads",
  "command": ["yt-dlp", "-o", "{outdir}/%(title)s.%(ext)s", "{url}"]
}
```

| Kunci | Arti |
| --- | --- |
| `port` | Port HTTP default. |
| `outDir` | Folder hasil. Path relatif dihitung dari root repo. |
| `command` | Baris perintah berupa array. Placeholder `{url}`, `{outdir}` dan `{id}` diganti per job. |

Pasang `yt-dlp` (`winget install yt-dlp`) untuk YouTube/Instagram/dll., atau arahkan
`command` ke `curl`, `aria2c` atau pengunduh lain.

## Cara kerja

```
browser HP ──Wi-Fi──► TcpListener PowerShell ──► route ──► antrean (data/queue.json)
                                                          └─ worker.ps1 per job
                                                              └─ perintah unduh Anda
```

- Item baru ditambahkan ke `data/queue.json`, lalu job berikutnya dijalankan.
- `worker.ps1` menjalankan perintah, menulis output ke `data/logs/<id>.log` dan status
  akhir ke `data/jobs/<id>.json`.
- UI mem-poll `/api/queue` dan menampilkan status, exit code serta log tiap item.

## API

| Endpoint | Method | Keterangan |
| --- | --- | --- |
| `/api/info` | GET | IP LAN, port, hostname, folder hasil |
| `/api/queue` | GET | Daftar antrean beserta status |
| `/api/queue` | POST | Tambah `{ "url": "..." }` |
| `/api/queue?id=` | DELETE | Hapus item |
| `/api/log?id=` | GET | Isi log satu job |
| `/api/open` | POST | Buka folder hasil di Explorer |

## Tes mandiri

```powershell
powershell -ExecutionPolicy Bypass -File .\Test-MediaDownloader.ps1
```

Tes berjalan di salinan sementara repo: server dinyalakan di port bebas dengan perintah
unduh palsu, lalu diperiksa UI statis, unduhan sukses (file + log + status), unduhan gagal
(status `error`, exit 1), hapus antrean, `400` untuk URL kosong dan `404` untuk path yang
tidak ada. Tidak butuh internet atau pengunduh sungguhan.

## FAQ

**Antrean tertahan di `queued`.** Cek `data/logs/<id>.log` - biasanya perintah di
`config/downloader.json` belum terpasang atau tidak ada di `PATH`.

**Port sudah dipakai.** Jalankan `.\Start-Downloader.ps1 -Port 8761`.

**File hasilnya di mana?** Di `outDir` (`downloads/` default), atau tekan "Buka folder"
di UI.

## Lisensi

[MIT](LICENSE) © Reffki Andrea Pratama

English: [README.md](README.md)
