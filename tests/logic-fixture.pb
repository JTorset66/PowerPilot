; No GUI or real Windows changes. Only the test log and private settings folder are used.
#FakeNormal$ = "10000000-1111-1111-1111-111111111111"
#FakeMaximum$ = "20000000-2222-2222-2222-222222222222"
#FakeBalanced$ = "30000000-3333-3333-3333-333333333333"
#FakeBattery$ = "40000000-4444-4444-4444-444444444444"
#FakeCustom$ = "50000000-5555-5555-5555-555555555555"
Global checks.i, failures.i, report.i, result.i

Procedure Verify(condition.i, label$)
  checks + 1
  If Not condition
    failures + 1
    WriteStringN(report,"FAIL  " + label$)
    FlushFileBuffers(report)
  EndIf
EndProcedure

Procedure ResetTestPlans()
  LoadDefaultPlans()
  gSettings\UsePowerPilotPlans = #True
  gSettings\NormalPlanGuid = #FakeNormal$
  gSettings\NormalPlanName = "Vendor (Fast)"
  fakeActive$ = #FakeNormal$
  fakeOverlay$ = #PowerModePerformance$
  fakeList$ = #FakeNormal$ + "  (Vendor (Fast))" + #LF$ + #FakeMaximum$ + "  (PowerPilot Maximum)" + #LF$
  fakeList$ + #FakeBalanced$ + "  (PowerPilot Balanced)" + #LF$ + #FakeBattery$ + "  (PowerPilot Battery)" + #LF$
  fakeList$ + #FakeCustom$ + "  (PowerPilot My Office)" + #LF$
  InvalidateSchemeCache()
  fakeActivations = 0 : fakeCreates = 0 : fakeDenied = 0 : fakeDelete$ = ""
  fakeConfigs = 0 : fakeConfigFails = #False : fakeDuplicateGuid$ = ""
  fakeIgnoreSwitch = #False : fakePower = #True : gBlankScreen = #False
  gMonitorInitialized = #False : gLastObservedActiveGuid$ = "" : gLastObservedPowerModeGuid$ = ""
  gBatteryCompareStage = #BatteryCompareInactive : gBatteryTestActive = #False
  gBattery\Valid = #True : gBattery\Connected = #False : gBattery\DisconnectedBattery = #True
  gBattery\RemainingMWh = 44000 : gBattery\FullMWh = 66000 : gBattery\Percent = 66
  gBattery\Timestamp = Date() : gBattery\Charging = #False : fakeBrightness = 65 : fakeBrightnessWrite = -1
EndProcedure

If Not SetEnvironmentVariable("APPDATA", GetPathPart(ProgramFilename())+"test") : End 90 : EndIf
If LCase(SettingsDirectory()) <> LCase(GetPathPart(ProgramFilename())+"test\PowerPilot") : End 91 : EndIf
CreateDirectory(GetEnvironmentVariable("APPDATA"))
EnsureSettingsDirectory()
report = CreateFile(#PB_Any,GetPathPart(ProgramFilename())+"checks.txt")
If Not report : End 92 : EndIf
ResetTestPlans()
Verify(Bool(TargetPlanForPowerModeGuid(#PowerModePerformance$) = #PlanFull$),"Performance overlay")
Verify(Bool(TargetPlanForPowerModeGuid(#PowerModeEfficiency$) = #PlanBattery$),"Efficiency overlay")
Verify(Bool(TargetPlanForPowerModeGuid(#PowerModeBalanced$) = #PlanBalanced$),"Balanced overlay")
Verify(Bool(TargetPlanForWindowsPlan(#PlanBattery$) = #PlanBattery$),"Classic mode retains the Battery plan")
Verify(Bool(TargetPlanForWindowsPlan("Balanced (Recommended)") = #PlanBalanced$),"Recommended does not mean Eco")
Verify(Bool(TargetPlanForWindowsPlan("Recording - High Performance") = #PlanFull$),"Recording does not mean Eco")
Verify(Bool(TargetPlanForWindowsPlan("Vendor Eco-Mode") = #PlanBattery$),"Standalone Eco still selects Battery")
Verify(Bool(GetSchemeNameByGuid(#FakeNormal$) = "Vendor (Fast)"),"Plan names containing parentheses")
Verify(Bool(Not IsManagedPlanName("Codex Personal") And Not IsManagedPlanName("PowerPilot My Office")),"Unrelated prefixed plan names")
Verify(Bool(IsManagedPlanName("Codex Battery Saver") And IsManagedPlanName("PowerPilot Cool 15W")),"Legacy plans remain identifiable")
CleanupManagedPlans()
Verify(Bool(Not FindString(fakeDelete$,#FakeCustom$) And Not FindString(fakeDelete$,#FakeNormal$)),"Cleanup preserves user plans")
Verify(Bool(FindString(fakeDelete$,#FakeBattery$) <> 0),"Cleanup selects managed plan")
ResetTestPlans()
result = ApplyPlanFollowSettingOnce()
Verify(Bool(result And fakeActive$ = #FakeMaximum$),"Enable selects the mode target")
Verify(Bool(fakeCreates = 0 And fakeConfigs = 0 And fakeDelete$ = ""),"Enable reuses installed plans")
Verify(Bool(ApplyPlanFollowSettingOnce() And fakeActivations = 1),"Already active is success with no additional writes")
ResetTestPlans()
fakeList$ = RemoveString(fakeList$, #FakeMaximum$ + "  (PowerPilot Maximum)" + #LF$)
fakeDuplicateGuid$ = "60000000-6666-6666-6666-666666666666"
result = ApplyPlanFollowSettingOnce()
Verify(Bool(result And fakeActive$ = fakeDuplicateGuid$ And fakeCreates = 1 And fakeConfigs = 1 And fakeDelete$ = ""),"A missing plan is the only plan created and configured")
ResetTestPlans()
fakeList$ = "Cannot read list."
Verify(Bool(Not ApplyPlanFollowSettingOnce() And Not DeleteManagedPlanCopies() And fakeCreates = 0 And fakeDelete$ = ""),"An unreadable plan list blocks changes")
ResetTestPlans()
fakeDenied = #True
Verify(Bool(Not CleanupManagedPlans()),"A denied deletion is reported")
Verify(Bool(Not ApplyEditedPlan(0,#FakeMaximum$) And fakeConfigs = 0),"Denied plan rename is reported")
fakeDenied = #False : fakeConfigFails = #True
Verify(Bool(Not ApplyEditedPlan(0,#FakeMaximum$) And fakeConfigs = 1),"Failed plan configuration is reported")
ResetTestPlans()
result = ApplyWindowsPowerFollow()
Verify(Bool(result And fakeActive$ = #FakeMaximum$ And fakeDelete$ = "" And fakeCreates = 0),"Startup does not delete or recreate existing plans")
Verify(Bool(Not ApplyWindowsPowerFollow()),"An unchanged monitor tick reports no change")
ResetTestPlans()
fakeActive$ = #FakeBattery$ : fakeDenied = #True : gSettings\UsePowerPilotPlans = #False
Verify(Bool(Not ApplyPlanFollowSettingOnce()),"Failed restore is reported")
Verify(Bool(Not CleanupManagedPlans() And fakeDelete$ = ""),"Cleanup waits for a successful switch away")
fakeDenied = #False : fakeIgnoreSwitch = #True
Verify(Bool(Not CleanupManagedPlans() And fakeDelete$ = ""),"Cleanup checks the actual Windows plan before deleting anything")
Verify(Bool(Not ActivatePlanByName(#PlanBalanced$)),"An ignored managed-to-managed switch is a failure")
ResetTestPlans()
gSettings\EnergySaverMode = #EnergySaverPowerPilotControlled
gCachedActiveName$ = #PlanBalanced$ : fakeActive$ = #FakeBattery$
Verify(Bool(PowerPilotControlledEnergySaverActive()),"Controlled Energy Saver reads the active plan even while the GUI cache is stale")
gSettings\UsePowerPilotPlans = #False
Verify(Bool(Not PowerPilotControlledEnergySaverActive()),"Standard mode excludes PowerPilot-controlled saver")
gSettings\EnergySaverMode = #EnergySaverFollowWindows
ResetTestPlans()
fakeActive$ = #FakeBalanced$ : fakeOverlay$ = #PowerModeEfficiency$
result = ApplyWindowsPowerFollow()
Verify(Bool(result And fakeActive$ = #FakeBattery$),"Automatic follow switches managed plans")
ResetTestPlans()
gSettings\UsePowerPilotPlans = #False
Verify(Bool(ApplyPlanFollowSettingOnce() And fakeActivations = 0),"Standard mode leaves a normal plan alone")
ResetTestPlans()
fakeActive$ = #FakeMaximum$ : fakeDenied = #True
StartBatteryCompareTest()
Verify(Bool(Not gBatteryTestActive And gBatteryCompareStage = #BatteryCompareInactive And gSettings\UsePowerPilotPlans),"Comparison stops if the standard plan cannot activate")
ResetTestPlans()
gBatteryCompareStage = #BatteryCompareStandardMeasure : gBatteryCompareOriginalUsePlans = #True
gBatteryCompareHeldBrightness = 70 : fakeBrightness = 44
result = BatteryCompareBrightnessStillHeld(#True)
Verify(Bool(Not result And fakeBrightnessWrite <> 70),"A manual brightness change survives comparison abort")
ResetTestPlans()
gBlankScreen = #True
gBatteryCompareStage = #BatteryComparePowerPilotMeasure
fakeExecution = #ES_CONTINUOUS | #ES_SYSTEM_REQUIRED | #ES_DISPLAY_REQUIRED
ResetBatteryCompareState()
Verify(Bool(fakeExecution = #ES_CONTINUOUS),"Screen saver mode releases the comparison display hold")
ResetTestPlans()
fakeActive$ = #FakeMaximum$ : fakeIgnoreSwitch = #True
StartBatteryCompareTest()
Verify(Bool(Not gBatteryTestActive And gBatteryCompareStage = #BatteryCompareInactive),"A successful return with the wrong plan is rejected")
ResetTestPlans()
fakeActive$ = #FakeMaximum$
StartBatteryCompareTest()
Verify(Bool(gBatteryTestActive And fakeActive$ = #FakeNormal$ And gBatteryCompareStage = #BatteryCompareStandardIdle),"Standard half starts on the normal plan")
SaveSettings()
If Not OpenPreferences(SettingsPath()) : End 93 : EndIf
Verify(Bool(ReadPreferenceInteger("UsePowerPilotPlans",-1) = 1),"Temporary mode never replaces permanent preference")
ClosePreferences()
gBatteryCompareStageEnd = Date() - 1
UpdateBatteryCompareTest()
Verify(Bool(gBatteryCompareStage = #BatteryCompareStandardMeasure),"Standard measurement follows settling")
gBatteryCompareStageStart = Date() - 75 : gBatteryCompareStageEnd = Date() - 15
gBattery\RemainingMWh - 100 : fakeDenied = #True
UpdateBatteryCompareTest()
Verify(Bool(Not gBatteryTestActive And Not gBatteryTestHasSummary),"A denied second switch produces no result")
Verify(Bool(gBatteryCompareStandardSeconds >= 75 And gBatteryCompareStandardSeconds < 80),"Measurement uses elapsed time")
ResetTestPlans()
fakeActive$ = #FakeMaximum$
StartBatteryCompareTest()
fakeActive$ = #FakeCustom$
UpdateBatteryCompareTest()
Verify(Bool(Not gBatteryTestActive And Not gBatteryTestHasSummary),"Changing plans mid-test invalidates the measurement")
ResetTestPlans()
gSettings\UsePowerPilotPlans = #False
StartBatteryCompareTest()
fakePower = #False
UpdateBatteryCompareTest()
Verify(Bool(Not gBatteryTestActive And Not gSettings\UsePowerPilotPlans And fakeActive$ = #FakeNormal$),"Connecting AC aborts and preserves standard mode")
Verify(Bool(Abs(BatteryCompareWatts(50000,49500,600)-3.0) < 0.0001),"500 mWh over ten minutes equals 3 W")
ResetTestPlans()
gSettings\UsePowerPilotPlans = #False
StartBatteryCompareTest()
gBatteryCompareStageEnd = Date() - 1 : UpdateBatteryCompareTest()
gBatteryCompareStageStart = Date() - 600 : gBatteryCompareStageEnd = Date() - 1
gBattery\RemainingMWh - 500
UpdateBatteryCompareTest()
Verify(Bool(gBatteryCompareStage = #BatteryComparePowerPilotIdle And fakeActive$ = #FakeMaximum$),"Second half settles on the requested plan")
gBatteryCompareStageEnd = Date() - 1 : UpdateBatteryCompareTest()
gBatteryCompareStageStart = Date() - 600 : gBatteryCompareStageEnd = Date() - 1
gBattery\RemainingMWh - 250
UpdateBatteryCompareTest()
Verify(Bool(gBatteryCompareStage = #BatteryCompareComplete And gBatteryTestHasSummary And Not gBatteryTestActive),"Both measurement stages produce a summary")
Verify(Bool(Abs(gBatteryCompareStandardWatts - 3.0) < 0.01 And Abs(gBatteryComparePowerPilotWatts - 1.5) < 0.01),"Wattage is calculated separately for each half")
Verify(Bool(Not gSettings\UsePowerPilotPlans And fakeActive$ = #FakeNormal$ And fakeExecution = #ES_CONTINUOUS),"Completion restores standard mode and releases the screen")

ResetTestPlans()
gSettings\RestoreNormalPlanOnExit = #False
fakeActive$ = #FakeMaximum$ : StartBatteryCompareTest()
SaveSettingsAndRestoreExitPlan()
Verify(Bool(gSettings\UsePowerPilotPlans And fakeActive$ = #FakeMaximum$),"Exit during standard half restores managed mode")
ResetTestPlans()
fakeActive$ = #FakeMaximum$ : gBatteryCompareOriginalUsePlans = #False : gBatteryCompareRestoreModePending = #True
SaveSettingsAndRestoreExitPlan()
Verify(Bool(Not gSettings\UsePowerPilotPlans And fakeActive$ = #FakeNormal$),"Exit before queued restoration preserves the original standard mode")
ResetTestPlans()
gSettings\RestoreNormalPlanOnExit = #True : fakeActive$ = #FakeMaximum$
gBatteryCompareOriginalUsePlans = #True : gBatteryCompareStage = #BatteryComparePowerPilotMeasure
SaveSettingsAndRestoreExitPlan()
Verify(Bool(gSettings\UsePowerPilotPlans And fakeActive$ = #FakeNormal$),"Normal-on-exit takes priority and retains the saved preference")
ResetTestPlans()
gSettings\RestoreNormalPlanOnExit = #False : fakeActive$ = #FakeBattery$
SaveSettingsAndRestoreExitPlan()
Verify(Bool(fakeActive$ = #FakeBattery$ And fakeActivations = 0),"Ordinary exit with restoration disabled makes no switch")

ResetTestPlans()
fakeTimers(0,0) = 600 : fakeTimers(1,0) = 900 : fakeTimers(0,1) = 60 : fakeTimers(1,1) = 120
Verify(Bool(SaveBlankScreenState() And BlankScreenValue("Saver","TimersOnly") = "1" And BlankScreenValue("Saver","Previous") = ""),"New timer backups leave the Windows screen saver alone")
Verify(Bool(ApplyBlankScreenTimers(#FakeBattery$,#True) And fakeTimers(0,0) = 0 And fakeTimers(1,0) = 0 And fakeTimers(0,1) = 0 And fakeTimers(1,1) = 0),"Blank mode disables all four simulated off timers")
Verify(Bool(ApplyBlankScreenTimers(#FakeBattery$,#True)),"Reapplying blank mode is safe")
fakeTimers(1,1) = 42
Verify(Bool(ApplyBlankScreenTimers(#FakeBattery$,#False) And fakeTimers(0,0) = 600 And fakeTimers(1,0) = 900 And fakeTimers(0,1) = 60 And fakeTimers(1,1) = 42),"Disabling restores original timers and keeps subsequent changes")
fakeDenied = #True
Verify(Bool(Not ApplyBlankScreenTimers(#FakeBattery$,#True)),"Denied display timer writes are reported")
fakeDenied = #False
Verify(Bool(SetBlankScreen(#False) And Not BlankScreenEnabled()),"A timer-only restore never calls the legacy screen saver writer")
Verify(Bool(SetBlankScreen(#True) And gBlankScreen And BlankScreenValue("Saver","TimersOnly") = "1"),"Screen saver mode enables without selecting a particular saver")
Verify(Bool(SetBlankScreen(#False) And Not gBlankScreen And fakeTimers(1,1) = 42),"Disabling leaves the user-selected saver and original timers intact")

fakePid = 999999 : fakeStarted = 443322 : fakeEco = 0
gProcessEcoThrottleOptOutPids(Str(fakePid)) = #True
UpdateAutoThrottle(fakePid,#AutoMaintenance,#True,0)
UpdateAutoThrottle(fakePid,#AutoHighCpu,#True,0)
Verify(Bool(fakeThrottleWrites = 0),"Keep off blocks both automatic policies")
ClearMap(gProcessEcoThrottleOptOutPids())
gProcessEcoThrottleUserPids(Str(fakePid)) = #True
UpdateAutoThrottle(fakePid,#AutoMaintenance,#False,0)
UpdateAutoThrottle(fakePid,#AutoHighCpu,#True,0)
Verify(Bool(fakeThrottleWrites = 0),"Explicit User slow is preserved")
ClearMap(gProcessEcoThrottleUserPids())
fakeEco = 1
UpdateAutoThrottle(fakePid,#AutoMaintenance,#True,0)
ReleaseAutoThrottles(#AutoMaintenance)
Verify(Bool(fakeThrottleWrites = 0),"An external throttle remains external")
fakeEco = 0
UpdateAutoThrottle(fakePid,#AutoMaintenance,#True,0)
UpdateAutoThrottle(fakePid,#AutoHighCpu,#True,0)
ReleaseAutoThrottles(#AutoMaintenance)
Verify(Bool(fakeThrottleWrites = 1 And fakeThrottleMode = 1),"Two policies share one throttle")
UpdateAutoThrottle(fakePid,#AutoHighCpu,#True,fakePid)
Verify(Bool(fakeThrottleWrites = 2 And fakeThrottleMode = 0 And MapSize(gAutoThrottlePids()) = 0),"Foreground processes are released")
UpdateAutoThrottle(fakePid,#AutoHighCpu,#True,0)
fakeStarted + 1
ReleaseAutoThrottles(#AutoHighCpu)
Verify(Bool(fakeThrottleWrites = 3 And MapSize(gAutoThrottlePids()) = 0),"A reused PID is never cleared")
UpdateAutoThrottle(fakePid,#AutoMaintenance,#True,0)
UpdateAutoThrottle(fakePid+1,#AutoHighCpu,#True,0)
ReleaseAutoThrottles(#AutoMaintenance | #AutoHighCpu)
Verify(Bool(fakeThrottleWrites = 7 And MapSize(gAutoThrottlePids()) = 0),"Exit releases both types of automatic throttle")
Verify(Bool(blockedCalls = 0),"No test attempted an unmocked external command")
WriteStringN(report,Str(checks)+" logic checks, "+Str(failures)+" failures")
CloseFile(report)
End failures
