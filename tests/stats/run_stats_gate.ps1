param(
    [string]$Godot = "$env:LOCALAPPDATA\Temp\opencode\godot\Godot_v4.7.2-stable_win64.exe"
)
$ErrorActionPreference = 'Continue'
$project = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$logs = Join-Path $project 'captures\stats_gate'
New-Item -ItemType Directory -Force -Path $logs | Out-Null
$tests = @(
    @{ name = 'stats_pure'; script = 'res://tests/stats/run_stats_tests.gd'; marker = 'STATS_RESULT' },
    @{ name = 'stats_integration'; script = 'res://tests/stats/run_stats_integration.gd'; marker = 'STATS_INTEGRATION_RESULT' },
    @{ name = 'stats_combat'; script = 'res://tests/stats/run_stats_combat_integration.gd'; marker = 'STATS_COMBAT_RESULT' },
    @{ name = 'stats_lab'; script = 'res://tests/stats/run_stats_lab_test.gd'; marker = 'STATS_LAB_RESULT' }
)
$failed = 0
foreach ($t in $tests) {
    $log = Join-Path $logs ($t.name + '.log')
    $err = Join-Path $logs ($t.name + '.err.log')
    $arg = "--headless --path `"$project`" --script $($t.script)"
    $p = Start-Process -FilePath $Godot -ArgumentList $arg -Wait -PassThru -NoNewWindow `
        -RedirectStandardOutput $log -RedirectStandardError $err
    $line = (Select-String -Path $log -Pattern $t.marker | Select-Object -Last 1).Line
    Write-Host ("{0} exit={1} {2}" -f $t.name, $p.ExitCode, $line)
    if ($p.ExitCode -ne 0 -or -not $line -or $line -match '"ok":false') { $failed++ }
}
if ($failed -gt 0) {
    Write-Error "STATS_GATE FAIL tests=$failed"
    exit 1
}
Write-Host "STATS_GATE PASS tests=$($tests.Count) logs=$logs"
exit 0
