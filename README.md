# Yunus System

Windows 系统维护工具集：磁盘占用扫描、安全缓存清理、目录迁移（带联接与备份）。

专为 Windows 10/11 + Windows PowerShell 5.1 编写，所有脚本均带预览模式，确认后再执行。

## 脚本

| 脚本 | 作用 | 是否修改系统 |
|---|---|---|
| `scripts/Scan-DiskUsage.ps1` | 扫描各盘顶层目录占用、大文件、已知缓存项 | 只读 |
| `scripts/Clear-SafeCache.ps1` | 清理临时文件与可再生的着色器/引擎缓存 | 默认只预览，`-Execute` 才删 |
| `scripts/Migrate-Folder.ps1` | 把目录搬到别的盘，原位置留目录联接（junction） | 默认只预览，`-Execute` 才做 |

## 快速开始

### 1. 扫描磁盘占用

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Scan-DiskUsage.ps1
# 指定盘符与阈值，并导出 CSV：
powershell -ExecutionPolicy Bypass -File .\scripts\Scan-DiskUsage.ps1 -Path C:\,D:\ -MinLargeMB 300 -Csv .\usage.csv
```

### 2. 预览 / 清理安全缓存

```powershell
# 预览（不删任何东西）
powershell -ExecutionPolicy Bypass -File .\scripts\Clear-SafeCache.ps1

# 实际清理用户级缓存
powershell -ExecutionPolicy Bypass -File .\scripts\Clear-SafeCache.ps1 -Execute

# 包含需要管理员权限的系统级缓存（Windows Temp、$WinREAgent、Windows Update 下载缓存）
powershell -ExecutionPolicy Bypass -File .\scripts\Clear-SafeCache.ps1 -Execute -IncludeSystem
```

会跳过正在运行的程序（如 Edge、NVIDIA）的缓存，不会碰用户文档、游戏存档和已安装程序目录。

### 3. 迁移目录到其他盘

```powershell
# 预览
powershell -ExecutionPolicy Bypass -File .\scripts\Migrate-Folder.ps1 -Source C:\Users\me\.codex -Target D:\Migrated\codex

# 执行（复制 → 校验文件数/字节 → 原名改备份 → 建联接到新位置）
powershell -ExecutionPolicy Bypass -File .\scripts\Migrate-Folder.ps1 -Source C:\Users\me\.codex -Target D:\Migrated\codex -Execute
```

- 默认保留 `*.before-migration-<时间戳>` 备份，确认新位置工作正常后可自行删除，或加 `-RemoveBackup`。
- 如果源目录里含有嵌套的链接/联接（junction），脚本会拒绝执行，需要先人工审查。
- 目标目录必须不存在，避免误合并。

## 安全说明

- 大文件清理前先确认对应软件已关闭（Edge、剪映、NVIDIA 容器等）。
- 迁移前先用 `-Execute` 预览，并确认目标盘空间充足。
- 目录联接对应用程序透明，但移动前务必关闭占用该目录的程序。
- 本仓库不包含任何凭据、密钥或个人数据。

## 许可

MIT
