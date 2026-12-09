$ErrorActionPreference = "Continue"
$godot = "$env:LOCALAPPDATA\Temp\opencode\tools\godot\Godot_v4.7.2-stable_win64_console.exe"
$gui = "$env:LOCALAPPDATA\Temp\opencode\godot\Godot_v4.7.2-stable_win64.exe"
if (-not (Test-Path $godot)) { $godot = $gui }
$project = Split-Path -Parent $PSScriptRoot
$logs = Join-Path $project "captures\v5_tests"
New-Item -ItemType Directory -Force -Path $logs | Out-Null
$scenarios = @(
    "ricochet", "ricochet_low_speed", "ricochet_floor_end",
    "parry", "parry_no_special", "parry_whiff_cost", "parry_priority",
    "volley", "volley_negative",
    "air_invasion", "air_invasion_ground_block",
    "simultaneous", "extreme_speed",
    "ball_collision", "ball_collision_transfer", "ball_collision_held",
    "regression_catch", "regression_throw", "regression_special",
    "ai_parry_controlled", "ai_volley_controlled", "ai_air_controlled",
    "ai_usage", "trail_bench"
)
$failed = 0
$rows = @()
foreach ($scenario in $scenarios) {
    $log = Join-Path $logs "$scenario.log"
    $started = Get-Date
    $out = @()
    $code = -1
    $result = ""
    # Até 2 tentativas apenas quando o processo não chega a imprimir TEST_RESULT
    # (falha de inicialização do Godot); um teste que imprime ok=false não é repetido.
    for ($attempt = 1; $attempt -le 2; $attempt++) {
        $stdout = Join-Path $logs "$scenario.stdout.log"
        $stderr = Join-Path $logs "$scenario.stderr.log"
        if ($godot -like "*_console.exe") {
            $out = & $godot --headless --path $project res://tests/cli_runner.tscn -- "--test=$scenario" 2>&1
            $code = $LASTEXITCODE
        } else {
            $arg = "--headless --path `"$project`" res://tests/cli_runner.tscn -- --test=$scenario"
            $proc = Start-Process -FilePath $godot -ArgumentList $arg -Wait -PassThru -NoNewWindow -RedirectStandardOutput $stdout -RedirectStandardError $stderr
            $code = $proc.ExitCode
            $out = @()
            if (Test-Path $stdout) { $out += Get-Content $stdout }
            if (Test-Path $stderr) { $out += Get-Content $stderr }
        }
        $result = ($out | Select-String -Pattern "TEST_RESULT" | Select-Object -Last 1).Line
        if ($result) { break }
        Start-Sleep -Milliseconds 500
    }
    $elapsed = [math]::Round(((Get-Date) - $started).TotalSeconds, 1)
    $out | Set-Content $log -Encoding utf8
    if (-not $result) { $failed++; $result = "TEST_RESULT {`"scenario`":`"$scenario`",`"ok`":false,`"error`":`"sem saída após 2 tentativas`"}" }
    $rows += [pscustomobject]@{ Scenario = $scenario; Exit = $code; Seconds = $elapsed; Result = $result }
    if ($code -ne 0) { $failed++ }
}
$rows | ForEach-Object { "{0,-26} exit={1} {2,5}s  {3}" -f $_.Scenario, $_.Exit, $_.Seconds, $_.Result }
"TOTAL scenarios=$($scenarios.Count) failed=$failed"
exit $failed
