# Run from PowerShell with the PureBasic x64 compiler on PATH.
# Use -LiveBattery on a laptop for timing real battery and brightness reads.
param([switch] $LiveBattery)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$dest = Join-Path $root 'build\gui-regression'
$null = New-Item -ItemType Directory -Path $dest -Force
Copy-Item "$root\PowerPilot_*.pb" -Destination $dest

# Build a test entry point from a private copy of the production window.
# Fail closed if the initialization code or a stub target has moved.
function Replace-TestCode([string]$source, [string]$match, [string]$replacement) {
    if (!$source.Contains($match)) { throw "Missing test hook $match" }
    return $source.Replace($match, $replacement)
}

Push-Location $dest
try {
    $module = '.\PowerPilot_PlanProcessPowerApi.pb'
    $policy = Get-Content $module -Raw
    $policy = Replace-TestCode $policy 'ProcedureReturn RunExitCode("powercfg.exe", arguments$)' 'End 32'
    Set-Content $module $policy -Encoding utf8

    $code = Get-Content .\PowerPilot_V1.3.pb -Raw
    $code = $code.Substring(0, $code.IndexOf('  ; Startup order matters:'))
    $code = Replace-TestCode $code '  SetupTray()' ''
    $code = Replace-TestCode $code '  RegisterDisplayPowerNotification(WindowID(#WindowMain))' ''
    $code = Replace-TestCode $code '  SetWindowCallback(@MainWindowCallback(), #WindowMain)' ''
    $code = Replace-TestCode $code 'EnableExplicit' ("EnableExplicit" + [Environment]::NewLine + 'Global clipboard$')
    $code = Replace-TestCode $code 'SetClipboardText(text$)' 'clipboard$ = text$'
    if (!$LiveBattery) {
        $code = Replace-TestCode $code 'Global clipboard$' 'Global clipboard$, simulatedBattery.i = #True'
        $status = @'
Procedure QueryBatteryStatus()
  gBattery\Valid = #True
  gBattery\Connected = #True
  gBattery\Percent = 100.0
  gBattery\FullMWh = 65512
  gBattery\RemainingMWh = 65512
  gBattery\DesignMWh = 67144
  gBattery\Timestamp = Date()
  ProcedureReturn
'@
        $code = Replace-TestCode $code 'Procedure QueryBatteryStatus()' $status
        $code = Replace-TestCode $code 'Procedure QueryBatteryStatic(force.i = #False)' 'Procedure QueryBatteryStatic(force.i = #False) : ProcedureReturn'
        $code = Replace-TestCode $code 'Procedure.i QueryScreenBrightnessPercent()' 'Procedure.i QueryScreenBrightnessPercent() : ProcedureReturn 70'
    } else {
        $code = Replace-TestCode $code 'Global clipboard$' 'Global clipboard$, simulatedBattery.i = #False'
    }
    $code += Get-Content "$PSScriptRoot\gui-refresh-fixture.pb" -Raw
    Set-Content .\bench.pb $code -Encoding utf8
    pbcompiler .\bench.pb /THREAD /DPIAWARE /OPTIMIZER /OUTPUT .\bench.exe
    if ($LASTEXITCODE) { throw 'Compiler failed' }
    $job = Start-Process -FilePath "$dest\bench.exe" -WorkingDirectory $dest -WindowStyle Hidden -PassThru
    if (!$job.WaitForExit(90000)) {
        $job.Kill()
        throw 'GUI regression test exceeded 90 seconds'
    }
    if (Test-Path .\metrics.txt) { Get-Content .\metrics.txt }
    if ($job.ExitCode) { throw "GUI regression failed at check $($job.ExitCode) in gui-refresh-fixture.pb" }
}
finally {
    Pop-Location
}
