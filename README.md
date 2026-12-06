# Media Downloader

Antrean unduhan terpusat, dikendalikan dari HP. Perintah unduhnya bisa diganti apa saja
(`yt-dlp`, `curl`, `aria2`, …) lewat config.

## Jalankan

```powershell
.\Start-Downloader.ps1
```

Buka `http://localhost:8759/` di PC atau `http://IP-PC:8759/` di HP.

## Konfigurasi `config/downloader.json`

```json
{
  "port": 8759,
  "outDir": "downloads",
  "command": ["yt-dlp", "-o", "{outdir}/%(title)s.%(ext)s", "{url}"]
}
```

Placeholder: `{url}`, `{outdir}`, `{id}`. Pasang `yt-dlp` (`winget install yt-dlp`) untuk
YouTube/Instagram/dll.

## Cara kerja

- Item masuk antrean (`data/queue.json`), satu job berjalan sekaligus.
- Tiap job dijalankan proses tersembunyi (`worker.ps1`), log disimpan per item.
- Status (`queued/running/done/error`) dan exit code tampil di UI; log bisa dilihat per item.

## API

| Endpoint | Method | Keterangan |
| --- | --- | --- |
| `/api/queue` | GET/POST/DELETE | lihat / tambah `{url}` / hapus `?id=` |
| `/api/log?id=` | GET | isi log job |
| `/api/open` | POST | buka folder hasil di PC |

## Sudah diuji

Dengan downloader palsu: item sukses → status `done`, file hasil muncul, log berisi progres;
item gagal → status `error` + exit 1; hapus dari antrean bekerja.
