# Yunus System

A collection of Windows system maintenance tools: disk usage scanning, safe cache cleanup, and folder migration (with junction and backup).

Built for Windows 10/11 and Windows PowerShell 5.1. Every script supports a preview/dry-run mode; confirm before executing.

## Scripts

| Script | Purpose | Changes the system? |
|---|---|---|
| `scripts/Scan-DiskUsage.ps1` | Scans top-level folder usage, large files, and known cache locations | Read-only |
| `scripts/Clear-SafeCache.ps1` | Cleans temporary files and regenerable shader/engine caches | Preview by default; deletes only with `-Execute` |
| `scripts/Migrate-Folder.ps1` | Moves a folder to another drive and leaves a directory junction behind | Preview by default; acts only with `-Execute` |

## Quick Start

### 1. Scan disk usage

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Scan-DiskUsage.ps1
# Scan specific drives and threshold, and export a CSV:
powershell -ExecutionPolicy Bypass -File .\scripts\Scan-DiskUsage.ps1 -Path C:\,D:\ -MinLargeMB 300 -Csv .\usage.csv
```

### 2. Preview / clear safe caches

```powershell
# Preview (deletes nothing)
powershell -ExecutionPolicy Bypass -File .\scripts\Clear-SafeCache.ps1

# Actually clean user-level caches
powershell -ExecutionPolicy Bypass -File .\scripts\Clear-SafeCache.ps1 -Execute

# Include system-level caches that require administrator rights
# (Windows Temp, $WinREAgent, Windows Update download cache)
powershell -ExecutionPolicy Bypass -File .\scripts\Clear-SafeCache.ps1 -Execute -IncludeSystem
```

Caches of running applications (e.g. Edge, NVIDIA) are skipped. User documents, game saves, and installed program folders are never touched.

### 3. Migrate a folder to another drive

```powershell
# Preview
powershell -ExecutionPolicy Bypass -File .\scripts\Migrate-Folder.ps1 -Source C:\Users\me\.codex -Target D:\Migrated\codex

# Execute (copy -> verify file count/bytes -> rename original to backup -> create junction)
powershell -ExecutionPolicy Bypass -File .\scripts\Migrate-Folder.ps1 -Source C:\Users\me\.codex -Target D:\Migrated\codex -Execute
```

- A `*.before-migration-<timestamp>` backup is kept by default. Delete it yourself once the new location works, or pass `-RemoveBackup`.
- If the source contains nested links/junctions, the script refuses to run until they are reviewed manually.
- The target folder must not exist, to avoid accidental merges.

## Safety Notes

- Close applications that use the target cache or folder before cleaning or migrating (Edge, CapCut, NVIDIA container, etc.).
- Review the dry-run output first and make sure the destination drive has enough free space.
- Directory junctions are transparent to applications, but the folder must not be in use while it is being moved.
- This repository contains no credentials, keys, or personal data.

## License

MIT
