<#
.SYNOPSIS
    Read-only disk usage scanner.

.DESCRIPTION
    Scans fixed drives (or the given -Path roots) and reports:
      * top-level folder sizes
      * files larger than -MinLargeMB
      * known cache / cleanup candidates and their sizes
    Nothing is modified or deleted by this script.

.PARAMETER Path
    One or more roots to scan. Defaults to all fixed drives (C:\, D:\, ...).

.PARAMETER MinLargeMB
    Minimum file size in MB for the "large files" list. Default 500.

.PARAMETER Top
    How many top-level folders to display. Default 25.

.PARAMETER Csv
    Optional path to export the folder size table to CSV.

.EXAMPLE
    .\Scan-DiskUsage.ps1
    .\Scan-DiskUsage.ps1 -Path C:\,D:\ -MinLargeMB 200 -Csv .\usage.csv
#>
[CmdletBinding()]
param(
    [string[]]$Path,
    [int]$MinLargeMB = 500,
    [int]$Top = 25,
    [string]$Csv
)

$ErrorActionPreference = 'SilentlyContinue'

if (-not $Path -or $Path.Count -eq 0) {
    $Path = @(Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Free -ne $null -and $_.Used -ne $null } |
              ForEach-Object { $_.Root })
}

function Get-FolderStat([string]$LiteralPath) {
    $m = Get-ChildItem -LiteralPath $LiteralPath -Recurse -Force -File -ErrorAction SilentlyContinue |
         Measure-Object Length -Sum
    [pscustomobject]@{
        Path  = $LiteralPath
        GB    = [math]::Round([double]$m.Sum / 1GB, 2)
        Files = [int]$m.Count
    }
}

$largeFiles = New-Object System.Collections.ArrayList
$folderRows = New-Object System.Collections.ArrayList

foreach ($root in $Path) {
    if (-not (Test-Path -LiteralPath $root)) { continue }

    $drive = Get-PSDrive -Name ($root.Substring(0, 1)) -ErrorAction SilentlyContinue
    Write-Host ""
    Write-Host ("=== {0} ===" -f $root) -ForegroundColor Cyan
    if ($drive) {
        $total = [double]$drive.Used + [double]$drive.Free
        Write-Host ("  Used {0:N2} GB / Total {1:N2} GB / Free {2:N2} GB" -f ($drive.Used / 1GB), ($total / 1GB), ($drive.Free / 1GB))
    }

    $dirs = Get-ChildItem -LiteralPath $root -Force -Directory -ErrorAction SilentlyContinue
    $rows = foreach ($d in $dirs) {
        $s = Get-FolderStat $d.FullName
        $s | Add-Member -NotePropertyName Root -NotePropertyValue $root
        $s
    }
    $rows = @($rows | Sort-Object GB -Descending)
    foreach ($r in $rows) { [void]$folderRows.Add($r) }

    $rows | Select-Object -First $Top | Format-Table @{n = 'GB'; e = { $_.GB }; align = 'right' }, @{n = 'Files'; e = { $_.Files }; align = 'right' }, Path -AutoSize |
        Out-String | Write-Host

    # large files
    $minBytes = [int64]$MinLargeMB * 1MB
    Get-ChildItem -LiteralPath $root -Recurse -Force -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Length -ge $minBytes } |
        Sort-Object Length -Descending |
        Select-Object -First 40 |
        ForEach-Object {
            [void]$largeFiles.Add([pscustomobject]@{
                Root = $root
                MB   = [math]::Round($_.Length / 1MB, 1)
                Path = $_.FullName
            })
        }
}

# Known cache candidates (read-only measurement)
$envLocal = $env:LOCALAPPDATA
$envRoam = $env:APPDATA
$candidates = @(
    @{ Name = 'User Temp';                 Path = (Join-Path $envLocal 'Temp') },
    @{ Name = 'Windows Temp';              Path = 'C:\Windows\Temp' },
    @{ Name = 'NVIDIA DXCache';            Path = (Join-Path $envLocal 'NVIDIA\DXCache') },
    @{ Name = 'NVIDIA GLCache';            Path = (Join-Path $envLocal 'NVIDIA\GLCache') },
    @{ Name = 'DirectX Shader Cache';      Path = (Join-Path $envLocal 'D3DSCache') },
    @{ Name = 'Crash Dumps';               Path = (Join-Path $envLocal 'CrashDumps') },
    @{ Name = 'Unreal DDC';                Path = (Join-Path $envLocal 'UnrealEngine\Common\DerivedDataCache') },
    @{ Name = 'uv cache';                  Path = (Join-Path $envLocal 'uv\cache') },
    @{ Name = 'CapCut cache';              Path = (Join-Path $envLocal 'CapCut\User Data\Cache') },
    @{ Name = 'Edge cache';                Path = (Join-Path $envLocal 'Microsoft\Edge\User Data\Default\Cache') },
    @{ Name = 'NVIDIA App update cache';   Path = 'C:\ProgramData\NVIDIA Corporation\NVIDIA App\UpdateFramework\ota-artifacts' },
    @{ Name = 'WinRE update residue';      Path = 'C:\$WinREAgent' },
    @{ Name = 'Windows Update Download';   Path = 'C:\Windows\SoftwareDistribution\Download' }
)

Write-Host ""
Write-Host '=== Cache candidates ===' -ForegroundColor Cyan
$cacheRows = foreach ($c in $candidates) {
    if (Test-Path -LiteralPath $c.Path) {
        $s = Get-FolderStat $c.Path
        [pscustomobject]@{ Name = $c.Name; GB = $s.GB; Files = $s.Files; Path = $c.Path }
    }
}
$cacheRows | Sort-Object GB -Descending |
    Format-Table @{n = 'GB'; e = { $_.GB }; align = 'right' }, @{n = 'Files'; e = { $_.Files }; align = 'right' }, Name, Path -AutoSize

Write-Host ""
Write-Host ("=== Large files (>= {0} MB) ===" -f $MinLargeMB) -ForegroundColor Cyan
$largeFiles | Sort-Object MB -Descending | Select-Object -First 40 |
    Format-Table @{n = 'MB'; e = { $_.MB }; align = 'right' }, Path -AutoSize -Wrap

if ($Csv) {
    $folderRows | Sort-Object GB -Descending |
        Select-Object Root, Path, GB, Files |
        Export-Csv -LiteralPath $Csv -NoTypeInformation -Encoding UTF8
    Write-Host ""
    Write-Host ("Folder table exported to: {0}" -f $Csv)
}
