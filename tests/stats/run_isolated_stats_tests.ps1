param(
    [string]$Godot = "$env:LOCALAPPDATA\Temp\opencode\godot\Godot_v4.7.2-stable_win64.exe"
)
$ErrorActionPreference = 'Stop'
$game = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$temp = Join-Path ([System.IO.Path]::GetTempPath()) ('therion-stats-isolated-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null
New-Item -ItemType Directory -Path (Join-Path $temp 'scripts') | Out-Null
New-Item -ItemType Directory -Path (Join-Path $temp 'data') | Out-Null
New-Item -ItemType Directory -Path (Join-Path $temp 'tests') | Out-Null
Copy-Item -LiteralPath (Join-Path $game 'scripts\stats') -Destination (Join-Path $temp 'scripts\stats') -Recurse
Copy-Item -LiteralPath (Join-Path $game 'data\character_stats') -Destination (Join-Path $temp 'data\character_stats') -Recurse
Copy-Item -LiteralPath (Join-Path $game 'tests\stats') -Destination (Join-Path $temp 'tests\stats') -Recurse
@'
config_version=5
[application]
config/name="Therion Stats Isolated Tests"
[rendering]
renderer/rendering_method="gl_compatibility"
'@ | Set-Content -LiteralPath (Join-Path $temp 'project.godot') -Encoding ASCII
function Invoke-Gate([string]$phase, [string[]]$arguments) {
    $out = Join-Path $temp ($phase + '.stdout.log')
    $err = Join-Path $temp ($phase + '.stderr.log')
    $p = Start-Process -FilePath $Godot -ArgumentList $arguments -Wait -PassThru -NoNewWindow `
        -RedirectStandardOutput $out -RedirectStandardError $err
    $lines = @(Get-Content $out -ErrorAction SilentlyContinue) + @(Get-Content $err -ErrorAction SilentlyContinue)
    $lines | ForEach-Object { Write-Host $_ }
    if ($p.ExitCode -ne 0 -or ($lines | Select-String -Pattern 'SCRIPT ERROR|Parse Error')) {
        throw "$phase failed; evidence: $temp"
    }
    return ,$lines
}
try {
    $null = Invoke-Gate 'import' @('--headless', '--path', $temp, '--import', '--quit')
    $lines = Invoke-Gate 'tests' @('--headless', '--path', $temp, '--script', 'res://tests/stats/run_stats_tests.gd')
    $marker = @($lines | Where-Object { $_ -like 'STATS_RESULT *' })
    if ($marker.Count -ne 1) { throw 'expected exactly one STATS_RESULT' }
    $result = $marker[0].Substring('STATS_RESULT '.Length) | ConvertFrom-Json
    if ($result.ok -ne $true -or $result.failed -ne 0 -or $result.checks -lt 1500) {
        throw "invalid result: $($marker[0])"
    }
    Write-Host "STATS_ISOLATED_GATE PASS checks=$($result.checks) evidence=$temp"
    exit 0
} catch {
    Write-Error "STATS_ISOLATED_GATE FAIL: $_. Evidence: $temp"
    exit 1
}
