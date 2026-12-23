# Standalone control-flow checks. Run only the instrumented entry point with fake Windows services.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$dest=Join-Path $root 'build\logic-regression'
$null=New-Item -ItemType Directory -Path $dest -Force
Copy-Item "$root\PowerPilot_*.pb" -Destination $dest
function Set-TestProcedure([string]$source, [string]$name, [string]$body) {
    $match=[regex]::new("(?ms)^(Procedure(?:\.\w+)? $name\([^\r\n]*\)\s*?\r?\n).*?^EndProcedure\b")
    if ($match.Matches($source).Count -ne 1) {throw "Missing or duplicate hook for $name"}
    return $match.Replace($source, { param($m) $m.Groups[1].Value + $body + [Environment]::NewLine + 'EndProcedure' })
}
Push-Location $dest
try {
    $code=Get-Content .\PowerPilot_V1.3.pb -Raw
    $code=$code.Substring(0,$code.IndexOf('; Program entry point.'))
    $globals=@'
EnableExplicit
Global fakeActive$, fakeOverlay$, fakeList$, fakeDenied.i, fakeDelete$, fakeCreates.i, fakeActivations.i
Global fakeBrightness.i, fakeBrightnessWrite.i, fakeExecution.i, fakeAction$, fakeTestRow$
Global fakePid.i, fakeEco.i, fakeThrottleWrites.i, fakeThrottleMode.i, fakeForeground.i, fakeStarted.q
Global fakeIgnoreSwitch.i, fakePower.i = #True
Global fakeConfigs.i, fakeConfigFails.i, fakeDuplicateGuid$
Global Dim fakeTimers.i(1,1)
Global blockedCalls.i
'@
    $code=$code.Replace('EnableExplicit',$globals)
    $code=Set-TestProcedure $code LogAction '  fakeAction$ = text$'
    $code=Set-TestProcedure $code RunCapture '  blockedCalls + 1 : ProcedureReturn ""'
    $code=Set-TestProcedure $code RunExitCode '  blockedCalls + 1 : ProcedureReturn 1'
    $code=Set-TestProcedure $code QueryScreenBrightnessPercent '  ProcedureReturn fakeBrightness'
    $code=Set-TestProcedure $code SetScreenBrightnessPercent '  fakeBrightnessWrite = brightness : ProcedureReturn #True'
    $code=Set-TestProcedure $code RefreshBattery '  ProcedureReturn'
    $code=Set-TestProcedure $code RefreshBatterySaverSummary '  ProcedureReturn'
    $code=Set-TestProcedure $code UpdateDependentSettingControls '  ProcedureReturn'
    $api=Get-Content .\PowerPilot_PlanProcessPowerApi.pb -Raw
    $api=Set-TestProcedure $api GetActiveSchemeGuid '  ProcedureReturn fakeActive$'
    $api=Set-TestProcedure $api GetWindowsPowerModeGuid '  ProcedureReturn fakeOverlay$'
    $api=Set-TestProcedure $api SetActiveSchemeByGuid @'
  fakeActivations + 1
  If fakeDenied : ProcedureReturn #False : EndIf
  If fakeIgnoreSwitch : ProcedureReturn #True : EndIf
  fakeActive$ = schemeGuid$
  ProcedureReturn #True
'@
    $api=Set-TestProcedure $api RunPowerCfgCapture @'
  If arguments$ = "/L" : ProcedureReturn fakeList$ : EndIf
  If Left(arguments$,16) = "/DUPLICATESCHEME"
    fakeCreates + 1
    ProcedureReturn fakeDuplicateGuid$
  EndIf
  ProcedureReturn ""
'@
    $api=Set-TestProcedure $api RunPowerCfg @'
  If Left(arguments$,8) = "/DELETE " : fakeDelete$ + arguments$ + #LF$ : EndIf
  If fakeDenied : ProcedureReturn 1 : EndIf
  If fakeDuplicateGuid$ <> "" And Left(arguments$,12) = "/CHANGENAME "
    fakeList$ + fakeDuplicateGuid$ + "  (" + StringField(arguments$,2,Chr(34)) + ")" + #LF$
  EndIf
  ProcedureReturn 0
'@
    $api=Set-TestProcedure $api ConfigureScheme '  fakeConfigs + 1 : ProcedureReturn Bool(Not fakeConfigFails)'
    $api=Set-TestProcedure $api ReadSchemeValueByApi '  *value\l = fakeTimers(acMode, Bool(Left(setting$,4) = "8ec4")) : ProcedureReturn #True'
    $api=Set-TestProcedure $api SetSchemeValue '  If fakeDenied : ProcedureReturn 1 : EndIf : fakeTimers(acMode, Bool(Left(setting$,4) = "8ec4")) = value : ProcedureReturn 0'
    $api=Set-TestProcedure $api CurrentScreenBrightnessForPlanActivation '  ProcedureReturn fakeBrightness'
    $api=Set-TestProcedure $api SetProcessEcoThrottle '  fakeThrottleWrites + 1 : fakeThrottleMode = enable : ProcedureReturn #True'
    $api=Set-TestProcedure $api QueryProcessEcoThrottle '  ProcedureReturn fakeEco'
    $api=Set-TestProcedure $api ProcessCpuTime100Ns '  If *started : *started\q = fakeStarted : EndIf : ProcedureReturn 0'
    $api=Set-TestProcedure $api ForegroundProcessId '  ProcedureReturn fakeForeground'
    Set-Content .\PowerPilot_PlanProcessPowerApi.pb $api -Encoding utf8
    $blank=Get-Content .\PowerPilot_BlankScreen.pb -Raw
    $blank=Set-TestProcedure $blank RestoreLegacySaver '  End 94'
    Set-Content .\PowerPilot_BlankScreen.pb $blank -Encoding utf8
    $bt=Get-Content .\PowerPilot_BatteryTest.pb -Raw
    $bt=Set-TestProcedure $bt SaveBatteryTestReportFile '  ProcedureReturn ""'
    $bt=Set-TestProcedure $bt WriteBatteryTestRow '  fakeTestRow$ = eventName$'
    $bt=Set-TestProcedure $bt SetPowerPilotExecutionState '  fakeExecution = flags'
    $bt=Set-TestProcedure $bt ResetPowerPilotDisplayIdle '  fakeExecution = #ES_CONTINUOUS | #ES_SYSTEM_REQUIRED | #ES_DISPLAY_REQUIRED'
    $bt=Set-TestProcedure $bt BatteryCompareDisplayNudgeIntervalSeconds '  ProcedureReturn 0'
    $bt=Set-TestProcedure $bt BatteryCompareStillOnBattery '  ProcedureReturn fakePower'
    $bt=Set-TestProcedure $bt ShowBatteryCompareWindow '  ProcedureReturn'
    $bt=Set-TestProcedure $bt RefreshBatteryCompareWindow '  ProcedureReturn'
    $bt=Set-TestProcedure $bt RefreshBatteryTestDisplay '  ProcedureReturn'
    Set-Content .\PowerPilot_BatteryTest.pb $bt -Encoding utf8
    $theme=Get-Content .\PowerPilot_ThemeAndPopups.pb -Raw
    $theme=Set-TestProcedure $theme ShowThemedInfo '  fakeAction$ = message$'
    Set-Content .\PowerPilot_ThemeAndPopups.pb $theme -Encoding utf8
    $code += Get-Content "$PSScriptRoot\logic-fixture.pb" -Raw
    Set-Content .\logic.pb $code -Encoding utf8
    pbcompiler .\logic.pb /THREAD /DPIAWARE /OPTIMIZER /OUTPUT .\logic.exe
    if ($LASTEXITCODE) { throw 'Logic test compilation failed' }
    $job=Start-Process -FilePath "$dest\logic.exe" -WorkingDirectory $dest -WindowStyle Hidden -PassThru
    if (!$job.WaitForExit(30000)) { $job.Kill(); throw 'Logic test timeout' }
    if (Test-Path .\checks.txt) {Get-Content .\checks.txt}
    if ($job.ExitCode) {throw "Logic checks failed (exit $($job.ExitCode))"}
} finally {
    Pop-Location
}
