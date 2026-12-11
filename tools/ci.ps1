param(
    [switch]$IncludeSlow
)

$ErrorActionPreference = "Continue"
$gameDir = Split-Path -Parent $PSScriptRoot
$godot = Join-Path $gameDir "Godot_v4.7.2-stable_win64.exe"
if (-not (Test-Path $godot)) {
    throw "Godot binary not found at $godot"
}

$suites = @(
    @{ name = "core_systems"; args = @("--headless", "--path", $gameDir, "--script", "res://tests/core_systems_test.gd") },
    @{ name = "ball_fx_pool"; args = @("--headless", "--path", $gameDir, "--script", "res://tests/ball_fx_pool_test.gd") },
    @{ name = "hit_fx"; args = @("--headless", "--path", $gameDir, "--script", "res://tests/hit_fx/run_hit_fx_tests.gd") },
    @{ name = "stats"; args = @("--headless", "--path", $gameDir, "--script", "res://tests/stats/run_stats_tests.gd") },
    @{ name = "hud"; args = @("--headless", "--path", $gameDir, "--script", "res://hud/tests/run_hud_tests.gd") },
    @{ name = "input_test"; args = @("--headless", "--path", $gameDir, "--", "--input-test") },
    @{ name = "ko_test"; args = @("--headless", "--path", $gameDir, "--", "--ko-test") }
)

if ($IncludeSlow) {
    $suites += @{ name = "physical_gameplay"; args = @("--headless", "--path", $gameDir, "--script", "res://scripts/tests/physical_gameplay_test.gd") }
}

$failed = @()
foreach ($s in $suites) {
    Write-Host ("=== RUN " + $s.name + " ===")
    $out = & $godot @($s.args) 2>&1 | Out-String
    $code = $LASTEXITCODE
    $summary = ($out -split "`n" | Where-Object { $_ -match 'RESULT|TEST|POOL|FAIL|ERROR|SCRIPT ERROR|ok=' } | Select-Object -Last 6) -join "`n"
    Write-Host $summary
    if ($code -ne 0 -or $out -match 'SCRIPT ERROR|Parse Error|all_ok=false|ok=false') {
        $failed += $s.name
    }
}

if ($failed.Count -gt 0) {
    Write-Error ("CI FAILED: " + ($failed -join ", "))
    exit 1
}
Write-Host "CI ALL PASSED"
exit 0
