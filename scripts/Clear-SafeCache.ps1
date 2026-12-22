<#
.SYNOPSIS
    Preview or delete safe, regenerable cache files on Windows.

.DESCRIPTION
    By default this script only PREVIEWS what would be removed and how much space
    it holds. Add -Execute to actually delete. Files in use are skipped.

    Only well-known cache / temporary locations are touched. No user documents,
    no installed program files, no game saves, no Windows component store.

.PARAMETER Execute
    Actually delete. Without this switch the script is a dry run.

.PARAMETER Yes
    Skip the confirmation prompt (only used with -Execute).

.PARAMETER IncludeSystem
    Also include machine-wide caches that usually need an elevated shell
    (C:\Windows\Temp, C:\$WinREAgent, Windows Update download cache).

.EXAMPLE
    .\Clear-SafeCache.ps1

.EXAMPLE
    .\Clear-SafeCache.ps1 -Execute -IncludeSystem
#>
[CmdletBinding()]
param(
    [switch]$Execute,
    [switch]$Yes,
    [switch]$IncludeSystem
)

$ErrorActionPreference = 'SilentlyContinue'

$local  = $env:LOCALAPPDATA
$roaming = $env:APPDATA

# Type: Contents = delete children, keep the folder itself; Folder = remove the folder
$items = @(
    @{ Path = (Join-Path $local 'Temp');                                        Type = 'Contents'; App = $null;      Name = 'User Temp' }
    @{ Path = (Join-Path $local 'NVIDIA\DXCache');                              Type = 'Contents'; App = 'nvcontainer'; Name = 'NVIDIA DXCache' }
    @{ Path = (Join-Path $local 'NVIDIA\GLCache');                              Type = 'Contents'; App = 'nvcontainer'; Name = 'NVIDIA GLCache' }
    @{ Path = (Join-Path $local 'NVIDIA\OptixCache');                           Type = 'Contents'; App = $null;      Name = 'NVIDIA OptixCache' }
    @{ Path = (Join-Path $local 'D3DSCache');                                   Type = 'Contents'; App = $null;      Name = 'DirectX Shader Cache' }
    @{ Path = (Join-Path $local 'CrashDumps');                                  Type = 'Contents'; App = $null;      Name = 'Crash Dumps' }
    @{ Path = (Join-Path $local 'UnrealEngine\Common\DerivedDataCache');        Type = 'Contents'; App = $null;      Name = 'Unreal DerivedDataCache' }
    @{ Path = (Join-Path $local 'uv\cache');                                    Type = 'Contents'; App = $null;      Name = 'uv package cache' }
    @{ Path = (Join-Path $local 'CapCut\User Data\Cache');                      Type = 'Contents'; App = 'CapCut';   Name = 'CapCut cache' }
    @{ Path = (Join-Path $local 'Microsoft\Edge\User Data\Default\Cache');      Type = 'Contents'; App = 'msedge';   Name = 'Edge cache' }
    @{ Path = (Join-Path $roaming 'Code\Cache');                                Type = 'Contents'; App = $null;      Name = 'VS Code Cache' }
    @{ Path = (Join-Path $roaming 'Code\CachedData');                           Type = 'Contents'; App = $null;      Name = 'VS Code CachedData' }
)

$systemItems = @(
    @{ Path = 'C:\Windows\Temp';                                                Type = 'Contents'; App = $null; Name = 'Windows Temp' }
    @{ Path = 'C:\Windows\Prefetch';                                            Type = 'Contents'; App = $null; Name = 'Prefetch' }
    @{ Path = 'C:\Windows\SoftwareDistribution\Download';                       Type = 'Contents'; App = $null; Name = 'Windows Update Download' }
    @{ Path = 'C:\$WinREAgent';                                                 Type = 'Folder';   App = $null; Name = 'WinRE update residue' }
)

if ($IncludeSystem) { $items += $systemItems }

function Get-SizeBytes([string]$p) {
    if (-not (Test-Path -LiteralPath $p)) { return $null }
    $m = Get-ChildItem -LiteralPath $p -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum
    return [double]$m.Sum
}

function Test-ProcessRunning([string]$procName) {
    if (-not $procName) { return $false }
    return [bool](Get-Process -Name $procName -ErrorAction SilentlyContinue)
}

$rows = foreach ($it in $items) {
    $bytes = Get-SizeBytes $it.Path
    if ($null -eq $bytes) { continue }
    $proc = $false
    if ($it.App) { $proc = Test-ProcessRunning $it.App }
    [pscustomobject]@{
        Name   = $it.Name
        Path   = $it.Path
        GB     = [math]::Round($bytes / 1GB, 2)
        Type   = $it.Type
        App    = $it.App
        InUse  = $proc
        Bytes  = $bytes
    }
}

$rows = @($rows | Sort-Object GB -Descending)
Write-Host ""
Write-Host '=== Safe cache candidates ===' -ForegroundColor Cyan
$rows | Format-Table @{n = 'GB'; e = { $_.GB }; align = 'right' }, Name, Path, @{n = 'AppRunning'; e = { $_.InUse } } -AutoSize

$total = ($rows | Measure-Object Bytes -Sum).Sum
Write-Host ("Total: {0:N2} GB" -f ($total / 1GB)) -ForegroundColor Yellow

if (-not $Execute) {
    Write-Host 'Dry run: nothing was deleted. Re-run with -Execute to clean.' -ForegroundColor Green
    return
}

if (-not $Yes) {
    $a = Read-Host 'Delete all of the above? Type YES to continue'
    if ($a -ne 'YES') { Write-Host 'Cancelled.'; return }
}

$freed = [double]0
foreach ($r in $rows) {
    if ($r.InUse) {
        Write-Host ("Skip (running): {0}" -f $r.Name) -ForegroundColor DarkYellow
        continue
    }
    $before = Get-SizeBytes $r.Path
    $it = $items | Where-Object { $_.Path -eq $r.Path } | Select-Object -First 1
    try {
        if ($it.Type -eq 'Folder') {
            Remove-Item -LiteralPath $r.Path -Recurse -Force -ErrorAction SilentlyContinue
        } else {
            Get-ChildItem -LiteralPath $r.Path -Force -ErrorAction Stop |
                Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
        }
    } catch { }
    $after = Get-SizeBytes $r.Path
    if ($null -eq $after) { $after = 0 }
    $delta = [math]::Max(0, $before - $after)
    $freed += $delta
    Write-Host ("{0,8:N2} GB freed - {1}" -f ($delta / 1GB), $r.Name)
}
Write-Host ""
Write-Host ("Done. About {0:N2} GB freed (in-use files skipped)." -f ($freed / 1GB)) -ForegroundColor Green
