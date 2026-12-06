# Changelog

All notable changes to Media Downloader are documented here.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
and this project uses [Semantic Versioning](https://semver.org/).

## [1.0.0] - 2026-12-06

### Added

- Web UI to add download links from a phone and watch the queue.
- Configurable download command with `{url}`, `{outdir}` and `{id}` placeholders.
- Hidden worker process per job with per-item log, status and exit code.
- Optional Windows Firewall helper.
- End-to-end self test (`Test-MediaDownloader.ps1`) and GitHub Actions CI.
