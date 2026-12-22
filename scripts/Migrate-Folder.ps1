<#
.SYNOPSIS
    Move a folder to another drive and leave a directory junction behind.

.DESCRIPTION
    Copies Source to Target with robocopy, verifies file count and total bytes,
    then renames the original and creates a junction at the old path pointing to
    the new location. The original is kept as a backup by default.

    Close any program that uses the folder before running. Nothing is executed
    unless -Execute is given (default is a dry-run plan).

.PARAMETER Source
    Folder to move, e.g. C:\Users\me\.codex

.PARAMETER Target
    New folder path, e.g. D:\Migrated\codex

.PARAMETER Execute
    Actually perform the move. Without it only a plan is shown.

.PARAMETER RemoveBackup
    Delete the "*.before-migration-<stamp>" backup after a successful move.
    By default the backup is kept for manual verification / rollback.

.EXAMPLE
    .\Migrate-Folder.ps1 -Source C:\Users\me\.codex -Target D:\Migrated\codex

.EXAMPLE
    .\Migrate-Folder.ps1 -Source C:\Users\me\.codex -Target D:\Migrated\codex -Execute
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Source,
    [Parameter(Mandatory = $true)][string]$Target,
    [switch]$Execute,
    [switch]$RemoveBackup
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $Source)) { throw "Source not found: $Source" }
$srcItem = Get-Item -LiteralPath $Source -Force
if ($srcItem.Attributes -band [IO.FileAttributes]::ReparsePoint) {
    throw "Source is already a link/junction: $Source"
}
if (Test-Path -LiteralPath $Target) { throw "Target already exists, refusing to merge: $Target" }

# Review nested links - robocopy /XJ would silently skip them
$links = @(Get-ChildItem -LiteralPath $Source -Recurse -Force -ErrorAction SilentlyContinue |
           Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint })
if ($links.Count -gt 0) {
    $links | Select-Object -First 20 FullName | Format-Table -AutoSize
    throw "Nested links found ($($links.Count)). Review/remove them before migration."
}

$srcStat = Get-ChildItem -LiteralPath $Source -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum
Write-Host ("Source : {0}" -f $Source)
Write-Host ("Target : {0}" -f $Target)
Write-Host ("Data   : {0:N2} GB / {1} files" -f ($srcStat.Sum / 1GB), $srcStat.Count)

if (-not $Execute) {
    Write-Host 'Dry run only. Re-run with -Execute to perform the migration.' -ForegroundColor Green
    return
}

$stamp  = Get-Date -Format 'yyyyMMdd-HHmmss'
$migDir = Split-Path -Path $Target -Parent
if ($migDir -and -not (Test-Path -LiteralPath $migDir)) { New-Item -ItemType Directory -Path $migDir -Force | Out-Null }
New-Item -ItemType Directory -Path $Target -Force | Out-Null

robocopy.exe $Source $Target /E /COPY:DAT /DCOPY:DAT /R:1 /W:1 /XJ /NP /NFL /NDL /NJH /NJS | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy failed with exit code $LASTEXITCODE; target left in place for inspection." }

$srcAfter = Get-ChildItem -LiteralPath $Source -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum
$dstAfter = Get-ChildItem -LiteralPath $Target -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum
if ($srcAfter.Count -ne $dstAfter.Count -or [int64]$srcAfter.Sum -ne [int64]$dstAfter.Sum) {
    throw ("Verification failed: source {0} files/{1:N2} GB, target {2} files/{3:N2} GB" -f $srcAfter.Count, ($srcAfter.Sum / 1GB), $dstAfter.Count, ($dstAfter.Sum / 1GB))
}
Write-Host ("Copy verified: {0} files / {1:N2} GB" -f $dstAfter.Count, ($dstAfter.Sum / 1GB))

$backup = "{0}.before-migration-{1}" -f $Source, $stamp
Move-Item -LiteralPath $Source -Destination $backup -ErrorAction Stop
try {
    New-Item -ItemType Junction -Path $Source -Target $Target -ErrorAction Stop | Out-Null
} catch {
    Move-Item -LiteralPath $backup -Destination $Source -ErrorAction SilentlyContinue
    throw "Failed to create junction, original restored: $($_.Exception.Message)"
}

Write-Host "Junction created: $Source -> $Target" -ForegroundColor Green
Write-Host "Backup kept at: $backup"

if ($RemoveBackup) {
    Remove-Item -LiteralPath $backup -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host "Backup removed."
}
