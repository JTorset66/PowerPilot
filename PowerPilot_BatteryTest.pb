; Battery Test, calibration, and comparison workflows.

Procedure ResetBatteryTestWorkflowState()
  gBatteryTestLenovoReset = #False
  gBatteryTestLenovoSawPluggedDrain = #False
  gBatteryTestLenovoSawCharging = #False
  gBatteryTestVendorAuto = #False
  If gBatteryCompareStage <> #BatteryCompareInactive
    ResetBatteryCompareState()
  EndIf
EndProcedure

Procedure BeginBatteryTestSession(workflow$)
  If gBattery\Valid = #False
    RefreshBattery(#True)
  EndIf
  gBatteryTestActive = #True
  gBatteryTestHasSummary = #False
  gBatteryTestWorkflow$ = workflow$
  gBatteryTestReportPath$ = ""
  gBatteryTestStartTime = Date()
  If gBattery\Valid
    gBatteryTestStartTime = gBattery\Timestamp
    gBatteryTestStartPercent = gBattery\Percent
    gBatteryTestStartRemainingMWh = gBattery\RemainingMWh
    gBatteryTestLastRemainingMWh = gBattery\RemainingMWh
  Else
    gBatteryTestStartPercent = 0.0
    gBatteryTestStartRemainingMWh = 0.0
    gBatteryTestLastRemainingMWh = 0.0
  EndIf
  gBatteryTestEndTime = 0
  gBatteryTestEndPercent = gBatteryTestStartPercent
  gBatteryTestEndRemainingMWh = gBatteryTestStartRemainingMWh
  gBatteryTestLastTime = gBatteryTestStartTime
  gBatteryTestLastLogTime = gBatteryTestStartTime
  gBatteryTestUsedMWh = 0.0
  gBatteryTestChargedMWh = 0.0
  gBatteryTestDischargeSeconds = 0
  gBatteryTestChargeSeconds = 0
  gBatteryTestDischargeWattSeconds = 0.0
  gBatteryTestChargeWattSeconds = 0.0
EndProcedure

Procedure.s BatteryTestPhase()
  If gBatteryTestActive = #False And gBatteryTestHasSummary
    ProcedureReturn "Complete"
  EndIf
  If gBattery\Valid = #False
    ProcedureReturn "Idle"
  EndIf
  If gBattery\Connected And gBattery\DisconnectedBattery And gBattery\Charging = #False
    ProcedureReturn "Plugged in, discharging"
  EndIf
  If gBattery\Charging
    ProcedureReturn "Charging"
  EndIf
  If gBattery\Connected = #False And gBattery\DisconnectedBattery
    ProcedureReturn "On battery"
  EndIf
  ProcedureReturn "Idle"
EndProcedure

Procedure.s BatteryTestMode()
  If gBatteryTestActive = #False And gBatteryTestHasSummary
    If gBatteryTestWorkflow$ = "Plan comparison"
      ProcedureReturn "Comparison complete"
    EndIf
    If gBatteryTestWorkflow$ = "Battery calibration"
      ProcedureReturn "Calibration complete"
    EndIf
    ProcedureReturn "Complete"
  EndIf
  If gBatteryTestActive And gBatteryTestWorkflow$ <> ""
    ProcedureReturn gBatteryTestWorkflow$
  EndIf
  If gBattery\Valid = #False
    ProcedureReturn "Monitor"
  EndIf
  If gBattery\Connected And gBattery\DisconnectedBattery And gBattery\Charging = #False
    ProcedureReturn "Vendor calibration detected"
  EndIf
  If gBatteryTestActive And gBattery\Charging
    ProcedureReturn "Charge recovery"
  EndIf
  If gBatteryTestActive
    ProcedureReturn "Manual discharge test"
  EndIf
  ProcedureReturn "Monitor"
EndProcedure

Procedure.s BatteryTestGuide()
  Protected mode$ = BatteryTestMode()
  If mode$ = "Complete" Or mode$ = "Calibration complete" Or mode$ = "Comparison complete"
    If gBatteryTestReportPath$ <> ""
      ProcedureReturn "Next: review, copy, or open the saved report."
    EndIf
    ProcedureReturn "Next: review or copy the report."
  EndIf
  If mode$ = "Plan comparison"
    ProcedureReturn "Next: leave the laptop idle and unplugged until the comparison finishes."
  EndIf
  If mode$ = "Battery calibration"
    If gBattery\Valid = #False
      ProcedureReturn "Next: waiting for Windows battery data."
    EndIf
    If gBattery\Connected = #False
      ProcedureReturn "Next: connect the charger and keep this tab open."
    EndIf
    If gBattery\Connected And gBattery\DisconnectedBattery And gBattery\Charging = #False
      ProcedureReturn "Next: plugged-in discharge is active; Auto is running."
    EndIf
    If gBattery\Charging
      ProcedureReturn "Next: charging recovery is active; Auto is off."
    EndIf
    If gBatteryTestLenovoSawCharging
      ProcedureReturn "Next: waiting for calibration to finish after charging."
    EndIf
    ProcedureReturn "Next: waiting for plugged-in calibration discharge."
  EndIf
  If mode$ = "Vendor calibration detected"
    ProcedureReturn "Next: keep this tab open until calibration finishes."
  EndIf
  If mode$ = "Charge recovery"
    ProcedureReturn "Next: keep charging; recovery is being tracked."
  EndIf
  If mode$ = "Manual discharge test"
    If gBattery\Valid = #False
      ProcedureReturn "Next: waiting for Windows battery data."
    EndIf
    If gBattery\Connected And gBattery\Charging = #False And gBattery\DisconnectedBattery = #False
      ProcedureReturn "Next: unplug to start the discharge run."
    EndIf
    If gBattery\DisconnectedBattery
      ProcedureReturn "Next: stay unplugged; plugging in stops and resets this test."
    EndIf
    If gBattery\Charging
      ProcedureReturn "Next: test stopped because AC was connected."
    EndIf
  EndIf
  ProcedureReturn "Next: click Manual, Compare, Calibration, or just monitor."
EndProcedure

Procedure.s BatteryTestElapsedText(seconds.q, includeSeconds.i = #False)
  Protected hours.q
  Protected minutes.q
  Protected secs.q
  If seconds < 0
    seconds = 0
  EndIf
  If includeSeconds
    hours = seconds / 3600
    minutes = (seconds % 3600) / 60
    secs = seconds % 60
    If hours > 0
      ProcedureReturn Str(hours) + "h " + RSet(Str(minutes), 2, "0") + "m " + RSet(Str(secs), 2, "0") + "s"
    EndIf
    ProcedureReturn Str(minutes) + "m " + RSet(Str(secs), 2, "0") + "s"
  EndIf
  ProcedureReturn FormatBatteryMinutes(seconds / 60)
EndProcedure

Procedure.d BatteryTestAverageDischargeWatts()
  If gBatteryTestDischargeSeconds <= 0
    ProcedureReturn 0.0
  EndIf
  If gBatteryTestDischargeWattSeconds > 0.0
    ProcedureReturn gBatteryTestDischargeWattSeconds / gBatteryTestDischargeSeconds
  EndIf
  ProcedureReturn (gBatteryTestUsedMWh * 3.6) / gBatteryTestDischargeSeconds
EndProcedure

Procedure.d BatteryTestAverageChargeWatts()
  If gBatteryTestChargeSeconds <= 0
    ProcedureReturn 0.0
  EndIf
  If gBatteryTestChargeWattSeconds > 0.0
    ProcedureReturn gBatteryTestChargeWattSeconds / gBatteryTestChargeSeconds
  EndIf
  ProcedureReturn (gBatteryTestChargedMWh * 3.6) / gBatteryTestChargeSeconds
EndProcedure

Procedure.d BatteryTestUsableMWh()
  Protected usableMWh.d
  Protected floorMWh.d
  Protected percent.d
  Protected runtimeFullMWh.d = BatteryRuntimeFullMWh()
  If gBattery\Valid = #False
    ProcedureReturn 0.0
  EndIf
  If runtimeFullMWh > 0.0
    usableMWh = ((gBattery\Percent - gSettings\BatteryMinPercent) / 100.0) * runtimeFullMWh
  Else
    percent = gBattery\Percent
    If percent < 1.0
      percent = 1.0
    EndIf
    floorMWh = gBattery\RemainingMWh * (gSettings\BatteryMinPercent / percent)
    usableMWh = gBattery\RemainingMWh - floorMWh
  EndIf
  If usableMWh < 0.0
    usableMWh = 0.0
  EndIf
  ProcedureReturn usableMWh
EndProcedure

Procedure.d BatteryTestCurrentDischargeWatts()
  If gBattery\Valid = #False Or gBattery\DisconnectedBattery = #False Or gBattery\Charging
    ProcedureReturn 0.0
  EndIf
  If gBattery\DischargeRateMW > 0.0
    ProcedureReturn gBattery\DischargeRateMW / 1000.0
  EndIf
  ProcedureReturn 0.0
EndProcedure

Procedure.i BatteryTestFastEstimateMinutes()
  Protected watts.d = BatteryTestCurrentDischargeWatts()
  Protected usableMWh.d = BatteryTestUsableMWh()
  If watts <= 0.0 Or usableMWh <= 0.0
    ProcedureReturn -1
  EndIf
  ProcedureReturn ((usableMWh / 1000.0) / watts) * 60.0
EndProcedure

Procedure.s BatteryTestCapacityNotes()
  Protected health.d
  Protected observed.d
  Protected notes$
  Protected runtimeFullMWh.d = BatteryRuntimeFullMWh()
  If runtimeFullMWh > 0.0 And gBatteryStableDesignMWh > 0.0
    health = (runtimeFullMWh / gBatteryStableDesignMWh) * 100.0
    notes$ = StrD(runtimeFullMWh, 0) + " / " + StrD(gBatteryStableDesignMWh, 0) + " mWh stable, " + StrD(health, 1) + "% of design"
    If gBatteryCapacityRecalibrationDetected
      notes$ + #CRLF$ + "Recent full-charge jumps are labeled as capacity gauge recalibration."
    EndIf
  ElseIf gBattery\FullMWh > 0.0 And gBattery\DesignMWh > 0.0
    health = (gBattery\FullMWh / gBattery\DesignMWh) * 100.0
    notes$ = StrD(gBattery\FullMWh, 0) + " / " + StrD(gBattery\DesignMWh, 0) + " mWh, " + StrD(health, 1) + "% of design"
  ElseIf gBattery\FullMWh > 0.0
    notes$ = "Full-charge capacity " + StrD(gBattery\FullMWh, 0) + " mWh. Design capacity unavailable."
  Else
    notes$ = "Full/design capacity unavailable from Windows."
  EndIf
  If runtimeFullMWh > 0.0 And (gBatteryTestUsedMWh > 0.0 Or gBatteryTestChargedMWh > 0.0)
    observed = ((gBatteryTestUsedMWh + gBatteryTestChargedMWh) / runtimeFullMWh) * 100.0
    notes$ + #CRLF$ + "Observed movement: about " + StrD(observed, 1) + "% of full capacity"
  EndIf
  ProcedureReturn notes$
EndProcedure

Procedure.s YesNo(value.i)
  If value
    ProcedureReturn "Yes"
  EndIf
  ProcedureReturn "No"
EndProcedure

Procedure.s BatteryCompareRecommendation()
  Protected deltaW.d = gBatteryCompareStandardWatts - gBatteryComparePowerPilotWatts
  Protected text$
  If gBatteryCompareStandardWatts <= 0.0 Or gBatteryComparePowerPilotWatts <= 0.0
    ProcedureReturn "Run Compare on battery, then compare the result with retained log rows at the same brightness and Energy Saver state."
  EndIf
  If gBatteryCompareStandardBrightness >= 0 And gBatteryComparePowerPilotBrightness >= 0 And Abs(gBatteryCompareStandardBrightness - gBatteryComparePowerPilotBrightness) >= 5
    text$ = "Brightness changed during the comparison. Rerun at one fixed brightness before judging the plans."
  ElseIf gBatteryCompareStandardEnergySaver >= 0 And gBatteryComparePowerPilotEnergySaver >= 0 And gBatteryCompareStandardEnergySaver <> gBatteryComparePowerPilotEnergySaver
    text$ = "Energy Saver differed between the two halves. Rerun with the same Energy Saver state before judging the plans."
  ElseIf Abs(deltaW) < 0.25
    text$ = "Plans are effectively tied. If both numbers are above your best same-brightness log rows by about 1 W or more, suspect display/GPU/platform idle drift instead of plan settings."
  ElseIf deltaW > 0.0
    text$ = "PowerPilot used less in this run. Keep PowerPilot plans enabled and compare future runs at the same brightness and Energy Saver state."
  Else
    text$ = "PowerPilot did not save power in this run. If both halves are high, reboot, wait idle, then rerun Compare to check for platform/display idle drift."
  EndIf
  ProcedureReturn text$
EndProcedure

Procedure.s BatteryCompareShortRecommendation()
  Protected deltaW.d = gBatteryCompareStandardWatts - gBatteryComparePowerPilotWatts
  If gBatteryCompareStandardBrightness >= 0 And gBatteryComparePowerPilotBrightness >= 0 And Abs(gBatteryCompareStandardBrightness - gBatteryComparePowerPilotBrightness) >= 5
    ProcedureReturn "Rerun at one fixed brightness."
  EndIf
  If gBatteryCompareStandardEnergySaver >= 0 And gBatteryComparePowerPilotEnergySaver >= 0 And gBatteryCompareStandardEnergySaver <> gBatteryComparePowerPilotEnergySaver
    ProcedureReturn "Rerun with matching Energy Saver."
  EndIf
  If Abs(deltaW) < 0.25
    ProcedureReturn "Plans tied; compare best same-brightness log rows."
  EndIf
  If deltaW > 0.0
    ProcedureReturn "PowerPilot saved power in this run."
  EndIf
  ProcedureReturn "Reboot, wait idle, then retest platform idle."
EndProcedure

Procedure.s BatteryCompareShortResult()
  If gBatteryCompareStandardWatts <= 0.0 Or gBatteryComparePowerPilotWatts <= 0.0
    ProcedureReturn gBatteryCompareResultText$
  EndIf
  ProcedureReturn "Standard " + StrD(gBatteryCompareStandardWatts, 2) + " W, PowerPilot " + StrD(gBatteryComparePowerPilotWatts, 2) + " W, delta " + StrD(gBatteryCompareStandardWatts - gBatteryComparePowerPilotWatts, 2) + " W."
EndProcedure

Procedure.s BatteryTestReport()
  Protected now.q = Date()
  Protected endTime.q
  Protected endPercent.d
  Protected endRemaining.d
  Protected elapsed.q
  Protected report$
  Protected workflow$
  Protected result$
  If gBatteryTestActive = #False And gBatteryTestHasSummary = #False
    ProcedureReturn "PowerPilot Battery Test" + #CRLF$ + #CRLF$ + "No test is running." + #CRLF$ + "Manual test records an unplug discharge run." + #CRLF$ + "Compare plans runs standard Windows plans versus PowerPilot plans on battery." + #CRLF$ + "Calibration watches plugged-in calibration and optional Auto drain." + #CRLF$ + "Vendor calibration starts automatically when Windows reports plugged in + discharging."
  EndIf
  workflow$ = gBatteryTestWorkflow$
  If workflow$ = ""
    workflow$ = BatteryTestMode()
  EndIf
  If gBatteryTestActive
    endTime = now
    endPercent = gBattery\Percent
    endRemaining = gBattery\RemainingMWh
  Else
    endTime = gBatteryTestEndTime
    endPercent = gBatteryTestEndPercent
    endRemaining = gBatteryTestEndRemainingMWh
  EndIf
  elapsed = endTime - gBatteryTestStartTime
  If gBatteryTestHasSummary And workflow$ = "Battery calibration" And gBatteryTestLenovoSawPluggedDrain And gBatteryTestLenovoSawCharging
    result$ = "Battery calibration workflow completed."
  ElseIf gBatteryTestHasSummary And workflow$ = "Battery calibration"
    result$ = "Battery calibration workflow ended before all expected phases were observed."
  ElseIf gBatteryTestHasSummary And workflow$ = "Plan comparison"
    result$ = gBatteryCompareResultText$
  ElseIf gBatteryTestHasSummary
    result$ = "Battery test completed."
  Else
    result$ = "Battery test is still running."
  EndIf
  report$ = "PowerPilot Battery Test Report" + #CRLF$
  report$ + "Generated " + DisplayTimestamp(now) + #CRLF$
  report$ + "Workflow " + workflow$ + #CRLF$
  report$ + "Phase    " + BatteryTestPhase() + #CRLF$
  report$ + "Result   " + result$ + #CRLF$ + #CRLF$
  report$ + "Timeline" + #CRLF$
  report$ + "Start   " + DisplayTimestamp(gBatteryTestStartTime)
  If gBatteryTestActive = #False And gBatteryTestHasSummary
    report$ + #CRLF$ + "End     " + DisplayTimestamp(gBatteryTestEndTime) + #CRLF$
  Else
    report$ + #CRLF$ + "Now     " + DisplayTimestamp(now) + #CRLF$
  EndIf
  report$ + "Elapsed " + BatteryTestElapsedText(elapsed) + " total" + #CRLF$
  report$ + "Discharge time " + BatteryTestElapsedText(gBatteryTestDischargeSeconds) + #CRLF$
  report$ + "Charge time    " + BatteryTestElapsedText(gBatteryTestChargeSeconds) + #CRLF$ + #CRLF$
  report$ + "Battery movement" + #CRLF$
  report$ + "Percent " + StrD(gBatteryTestStartPercent, 1) + "% -> " + StrD(endPercent, 1) + "%" + #CRLF$
  report$ + "mWh     " + StrD(gBatteryTestStartRemainingMWh, 0) + " -> " + StrD(endRemaining, 0) + #CRLF$
  report$ + "Moved   " + StrD(gBatteryTestUsedMWh, 0) + " mWh used, " + StrD(gBatteryTestChargedMWh, 0) + " mWh charged" + #CRLF$
  report$ + "Power   " + StrD(BatteryTestAverageDischargeWatts(), 2) + " W average discharging, " + StrD(BatteryTestAverageChargeWatts(), 2) + " W average charging" + #CRLF$ + #CRLF$
  If workflow$ = "Battery calibration"
    report$ + "Calibration phases" + #CRLF$
    report$ + "Plugged-in discharge observed: " + YesNo(gBatteryTestLenovoSawPluggedDrain) + #CRLF$
    report$ + "Charge recovery observed:       " + YesNo(gBatteryTestLenovoSawCharging) + #CRLF$
    report$ + "Configured drain target:        " + Str(gSettings\BatteryCalibrationDrainMinutes) + " min" + #CRLF$ + #CRLF$
  EndIf
  If workflow$ = "Plan comparison"
    report$ + "Plan comparison" + #CRLF$
    report$ + "Standard Windows: " + StrD(gBatteryCompareStandardWatts, 2) + " W over " + BatteryTestElapsedText(gBatteryCompareStandardSeconds) + #CRLF$
    report$ + "PowerPilot:       " + StrD(gBatteryComparePowerPilotWatts, 2) + " W over " + BatteryTestElapsedText(gBatteryComparePowerPilotSeconds) + #CRLF$
    report$ + "Difference:       " + StrD(gBatteryCompareStandardWatts - gBatteryComparePowerPilotWatts, 2) + " W (positive means PowerPilot used less)" + #CRLF$
    If gBatteryCompareStandardEnergySaver >= 0 And gBatteryComparePowerPilotEnergySaver >= 0
      report$ + "Energy Saver:    standard " + OnOffText(gBatteryCompareStandardEnergySaver) + ", PowerPilot " + OnOffText(gBatteryComparePowerPilotEnergySaver) + #CRLF$
    EndIf
    If gBatteryCompareStandardBrightness >= 0 Or gBatteryComparePowerPilotBrightness >= 0
      report$ + "Brightness:      standard " + PercentOrUnknownText(gBatteryCompareStandardBrightness) + ", PowerPilot " + PercentOrUnknownText(gBatteryComparePowerPilotBrightness) + #CRLF$
    EndIf
    report$ + "Display held on at current brightness for this comparison only." + #CRLF$ + #CRLF$
    report$ + "Recommendation" + #CRLF$
    report$ + BatteryCompareRecommendation() + #CRLF$ + #CRLF$
  EndIf
  report$ + "Capacity notes" + #CRLF$
  report$ + BatteryTestCapacityNotes() + #CRLF$ + #CRLF$
  report$ + "Interpretation" + #CRLF$
  report$ + "PowerPilot records Windows battery telemetry and local CPU-load actions. It cannot command vendor firmware calibration directly; it verifies the workflow from the observed plugged-in discharge, charge recovery, and final idle states."
  ProcedureReturn report$
EndProcedure

Procedure.s BatteryTestUiSummary()
  Protected now.q = Date()
  Protected elapsed.q
  Protected text$
  Protected reportPath$
  If gBatteryTestActive
    elapsed = now - gBatteryTestStartTime
  ElseIf gBatteryTestHasSummary
    elapsed = gBatteryTestEndTime - gBatteryTestStartTime
  Else
    text$ = "Monitor mode: no test is running." + #CRLF$
    text$ + "Manual test: unplug and discharge; plugging in resets it." + #CRLF$
    text$ + "Compare: standard Windows vs PowerPilot, " + Str(BatteryCompareTotalMinutes()) + " minutes total." + #CRLF$
    text$ + "Calibration: watch plugged-in discharge; Auto drain is optional." + #CRLF$
    ProcedureReturn text$
  EndIf
  If gBatteryTestWorkflow$ = "Plan comparison" And gBatteryCompareResultText$ <> ""
    ProcedureReturn "Workflow: " + BatteryTestMode() + #CRLF$ + BatteryCompareShortResult() + #CRLF$ + "Tip: " + BatteryCompareShortRecommendation()
  EndIf
  text$ = "Workflow: " + BatteryTestMode() + #CRLF$
  text$ + "Phase: " + BatteryTestPhase() + ", elapsed " + BatteryTestElapsedText(elapsed) + "." + #CRLF$
  text$ + "Moved: " + StrD(gBatteryTestUsedMWh, 0) + " mWh used, " + StrD(gBatteryTestChargedMWh, 0) + " mWh charged." + #CRLF$
  text$ + "Average: " + StrD(BatteryTestAverageDischargeWatts(), 2) + " W discharge, " + StrD(BatteryTestAverageChargeWatts(), 2) + " W charge."
  If gBatteryTestHasSummary
    reportPath$ = LatestBatteryReportPath()
    If reportPath$ <> ""
      text$ + #CRLF$ + "Saved report is ready."
    Else
      text$ + #CRLF$ + "Copy report is ready."
    EndIf
  EndIf
  ProcedureReturn text$
EndProcedure

Procedure.s BatteryTestShortSummary()
  ProcedureReturn "used " + StrD(gBatteryTestUsedMWh, 0) + " mWh charged " + StrD(gBatteryTestChargedMWh, 0) + " mWh avg discharging " + StrD(BatteryTestAverageDischargeWatts(), 2) + " W avg charging " + StrD(BatteryTestAverageChargeWatts(), 2) + " W"
EndProcedure

Procedure.s SaveBatteryTestReportFile(prefix$)
  Protected path$
  Protected file.i
  EnsureBatteryReportDirectory()
  path$ = BatteryReportDirectory() + "\" + BatteryReportFileName(prefix$)
  file = CreateFile(#PB_Any, path$)
  If file
    WriteStringN(file, BatteryTestReport())
    CloseFile(file)
    gBatteryTestReportPath$ = path$
    LogAction("Battery test report saved.")
    ProcedureReturn path$
  EndIf
  LogAction("Battery test report save failed.")
  ProcedureReturn ""
EndProcedure

Procedure OpenLatestBatteryTestReport()
  Protected path$ = LatestBatteryReportPath()
  If path$ <> "" And FileSize(path$) >= 0
    RunProgram("explorer.exe", QuoteArgument(path$), "")
    LogAction("Battery test report opened.")
  Else
    LogAction("No battery test report found.")
    MessageRequester(#AppName$, "No battery test report has been saved yet.", #PB_MessageRequester_Info)
  EndIf
EndProcedure

Procedure WriteBatteryTestRow(eventName$, includeBattery.i = #True)
  Protected path$ = BatteryLogPath()
  Protected file.i
  Protected writeHeader.i
  Protected line$
  Protected timestamp.q = Date()
  Protected i.i
  eventName$ = "BATTERY TEST " + CleanBatteryEventName(eventName$)
  EnsureSettingsDirectory()
  EnsureBatteryLogHeaderCurrent()
  writeHeader = Bool(FileSize(path$) <= 0)
  file = OpenFile(#PB_Any, path$)
  If file
    FileSeek(file, Lof(file))
    If writeHeader
      WriteStringN(file, BatteryLogHeader())
    EndIf
    line$ = IsoTimestamp(timestamp)
    If includeBattery And gBattery\Valid
      line$ + "," + StrD(gBattery\Percent, 2)
      line$ + "," + Str(gBattery\Connected)
      line$ + "," + Str(gBattery\Charging)
      line$ + "," + Str(gBattery\DisconnectedBattery)
      line$ + "," + StrD(gBattery\RemainingMWh, 0)
      line$ + "," + StrD(gBattery\FullMWh, 0)
      line$ + "," + StrD(gBattery\DesignMWh, 0)
      line$ + "," + StrD(gBattery\WearPercent, 1)
      line$ + "," + StrD(gBattery\DischargeRateMW, 0)
      line$ + "," + StrD(gBattery\ChargeRateMW, 0)
      line$ + "," + Str(gBattery\RuntimeMinutes)
      line$ + "," + Str(gBattery\EstimateMinutes)
      line$ + "," + Str(gBattery\InstantEstimateMinutes)
      line$ + "," + StrD(gBattery\InstantDrainPctPerHour, 2)
      If gBattery\Charging
        line$ + "," + StrD(gBattery\SmoothedChargePctPerHour, 2)
      Else
        line$ + "," + StrD(gBattery\SmoothedDrainPctPerHour, 2)
      EndIf
      line$ + "," + Str(gBattery\CycleCount)
    Else
      For i = 1 To 17
        line$ + ","
      Next
    EndIf
    line$ + "," + #BatteryLogRowTest$ + "," + eventName$ + ",," + BatteryLogBrightnessText()
    If gBattery\Valid
      line$ + "," + Str(gBattery\EnergySaverOn)
    Else
      line$ + ","
    EndIf
    WriteStringN(file, line$)
    CloseFile(file)
    PruneBatteryLog()
    RefreshBatteryLogPreview()
  EndIf
EndProcedure

Procedure.d BatteryTestCurrentMWh()
  If gBattery\Valid = #False
    ProcedureReturn 0.0
  EndIf
  If gBattery\RemainingMWh > 0.0
    ProcedureReturn gBattery\RemainingMWh
  EndIf
  If gBattery\FullMWh > 0.0
    ProcedureReturn gBattery\FullMWh * (gBattery\Percent / 100.0)
  EndIf
  ProcedureReturn 0.0
EndProcedure

Procedure.i BatteryReadyForOnBatteryTest()
  RefreshBattery(#True)
  ProcedureReturn Bool(gBattery\Valid And gBattery\Connected = #False And gBattery\DisconnectedBattery And gBattery\Charging = #False)
EndProcedure

; GetSystemPowerStatus is intentionally used for frequent comparison-loop
; plug/charge checks. It is cheap, but it does not provide reliable mWh/watt
; values, so stage boundaries still take full battery samples for the result.
Procedure.i BatteryCompareStillOnBattery()
  Protected cheap.CheapPowerStatus
  If QueryCheapPowerStatus(@cheap)
    If cheap\AcKnown And cheap\Connected
      ProcedureReturn #False
    EndIf
    If cheap\ChargingKnown And cheap\Charging
      ProcedureReturn #False
    EndIf
    If cheap\AcKnown
      ProcedureReturn Bool(cheap\Connected = #False)
    EndIf
  EndIf
  ProcedureReturn Bool(gBattery\Valid And gBattery\Connected = #False And gBattery\DisconnectedBattery And gBattery\Charging = #False)
EndProcedure

Procedure RefreshBatteryCompareSample(force.i = #False)
  If force
    RefreshBattery(#True)
    gBatteryCompareLastRefresh = Date()
  EndIf
EndProcedure

Procedure.q PowerCfgSettingSecondsFromOutput(output$, useDc.i)
  Protected marker$
  Protected line$
  Protected value$
  Protected i.i
  If useDc
    marker$ = "Current DC Power Setting Index:"
  Else
    marker$ = "Current AC Power Setting Index:"
  EndIf
  output$ = ReplaceString(output$, #CR$, "")
  For i = 1 To CountString(output$, #LF$) + 1
    line$ = StringField(output$, i, #LF$)
    If FindString(line$, marker$)
      value$ = Trim(StringField(line$, 2, ":"))
      If Left(value$, 2) = "0x"
        ProcedureReturn Val("$" + Mid(value$, 3))
      EndIf
      ProcedureReturn Val(value$)
    EndIf
  Next
  ProcedureReturn -1
EndProcedure

Procedure.q CurrentDisplayPowerSettingSeconds(setting$)
  Protected output$ = RunPowerCfgCapture("/QH SCHEME_CURRENT " + #DisplaySubgroup$ + " " + setting$)
  Protected useDc.i = CurrentPowerSupplyIsBattery()
  Protected seconds.q = PowerCfgSettingSecondsFromOutput(output$, useDc)
  If seconds < 0
    seconds = PowerCfgSettingSecondsFromOutput(output$, Bool(useDc = #False))
  EndIf
  ProcedureReturn seconds
EndProcedure

Procedure.q BatteryCompareDisplayNudgeIntervalSeconds()
  Protected displayOffSeconds.q = CurrentDisplayPowerSettingSeconds(#DisplayIdleSetting$)
  Protected dimSeconds.q = CurrentDisplayPowerSettingSeconds(#DisplayDimIdleSetting$)
  Protected targetSeconds.q
  Protected leadSeconds.q = #BatteryCompareDisplayNudgeLeadSeconds
  If dimSeconds > 0
    targetSeconds = dimSeconds
  ElseIf displayOffSeconds > 10
    ; Some systems dim at about half of the display-off timeout even when the
    ; hidden Dim display after value is unavailable or disabled.
    targetSeconds = displayOffSeconds / 2
  EndIf
  If displayOffSeconds > 0 And (targetSeconds <= 0 Or displayOffSeconds < targetSeconds)
    targetSeconds = displayOffSeconds
  EndIf
  If targetSeconds <= 0
    ProcedureReturn 0
  EndIf
  If targetSeconds <= 10
    leadSeconds = 2
  EndIf
  If targetSeconds <= leadSeconds
    ProcedureReturn targetSeconds
  EndIf
  ProcedureReturn targetSeconds - leadSeconds
EndProcedure

Procedure RefreshBatteryCompareDisplayNudgeTiming()
  gBatteryCompareDisplayNudgeInterval = BatteryCompareDisplayNudgeIntervalSeconds()
  ResetBatteryCompareDisplayIdle()
  RestoreBatteryCompareHeldBrightness()
EndProcedure

Procedure.i NudgeBatteryCompareDisplayIdle()
  Protected now.q = Date()
  If gBatteryCompareStage = #BatteryCompareInactive Or gBatteryCompareStage = #BatteryCompareComplete
    ProcedureReturn #True
  EndIf
  If gBatteryCompareDisplayNudgeInterval <= 0
    ProcedureReturn #True
  EndIf
  If gBatteryCompareLastDisplayNudge <= 0
    gBatteryCompareLastDisplayNudge = now
    ProcedureReturn #True
  EndIf
  If now - gBatteryCompareLastDisplayNudge < gBatteryCompareDisplayNudgeInterval
    ProcedureReturn #True
  EndIf
  If BatteryCompareBrightnessStillHeld(#True, "display idle reset") = #False
    ProcedureReturn #False
  EndIf
  ResetBatteryCompareDisplayIdle()
  RestoreBatteryCompareHeldBrightness()
  ProcedureReturn #True
EndProcedure

Procedure.d BatteryCompareWatts(startMWh.d, endMWh.d, seconds.q)
  Protected usedMWh.d = startMWh - endMWh
  If usedMWh < 0.0
    usedMWh = 0.0
  EndIf
  If seconds <= 0
    ProcedureReturn 0.0
  EndIf
  ProcedureReturn (usedMWh / 1000.0) / (seconds / 3600.0)
EndProcedure

Procedure.s BatteryCompareStageName(stage.i)
  Select stage
    Case #BatteryCompareStandardIdle : ProcedureReturn "Standard Windows idle"
    Case #BatteryCompareStandardMeasure : ProcedureReturn "Standard Windows measure"
    Case #BatteryComparePowerPilotIdle : ProcedureReturn "PowerPilot idle"
    Case #BatteryComparePowerPilotMeasure : ProcedureReturn "PowerPilot measure"
    Case #BatteryCompareComplete : ProcedureReturn "Complete"
  EndSelect
  ProcedureReturn "Idle"
EndProcedure

Procedure SetPowerPilotExecutionState(flags.i)
  Protected kernel.i = OpenLibrary(#PB_Any, "kernel32.dll")
  If kernel
    CallFunction(kernel, "SetThreadExecutionState", flags)
    CloseLibrary(kernel)
  EndIf
EndProcedure

Procedure ResetPowerPilotDisplayIdle()
  ; Some systems still dim while SetThreadExecutionState asks for the display.
  ; A one-pixel out-and-back mouse move resets the display idle timer without
  ; changing the user's selected brightness or leaving the cursor displaced.
  SetPowerPilotExecutionState(#ES_CONTINUOUS | #ES_SYSTEM_REQUIRED | #ES_DISPLAY_REQUIRED)
  mouse_event_(#MOUSEEVENTF_MOVE, 1, 0, 0, 0)
  mouse_event_(#MOUSEEVENTF_MOVE, -1, 0, 0, 0)
EndProcedure

Procedure ResetBatteryCompareDisplayIdle()
  ResetPowerPilotDisplayIdle()
  gBatteryCompareLastDisplayNudge = Date()
EndProcedure

Procedure.i BatteryCompareDisplayHoldActive()
  ProcedureReturn Bool(gBatteryCompareStage <> #BatteryCompareInactive And gBatteryCompareStage <> #BatteryCompareComplete)
EndProcedure

Procedure ResetScreenAwakeDisplayIdle()
  ResetPowerPilotDisplayIdle()
  gScreenAwakeLastDisplayNudge = Date()
EndProcedure

Procedure ScheduleScreenAwakeNudgeTimer()
  If IsWindow(#WindowMain) = #False
    ProcedureReturn
  EndIf
  RemoveWindowTimer(#WindowMain, #TimerScreenAwakeNudge)
  If gSettings\KeepScreenAwake And Not gBlankScreen And gScreenAwakeDisplayNudgeInterval > 0
    AddWindowTimer(#WindowMain, #TimerScreenAwakeNudge, gScreenAwakeDisplayNudgeInterval * 1000)
  EndIf
EndProcedure

Procedure RefreshScreenAwakeDisplayNudgeTiming()
  gScreenAwakeDisplayNudgeInterval = BatteryCompareDisplayNudgeIntervalSeconds()
  ResetScreenAwakeDisplayIdle()
  ScheduleScreenAwakeNudgeTimer()
EndProcedure

Procedure NudgeScreenAwakeDisplayIdle()
  If gSettings\KeepScreenAwake = #False Or gBlankScreen
    ProcedureReturn
  EndIf
  RefreshScreenAwakeDisplayNudgeTiming()
EndProcedure

Procedure ApplyScreenAwakeRuntime(logChange.i = #False)
  Protected requested.i = Bool(gSettings\KeepScreenAwake And Not gBlankScreen)
  If requested
    If gScreenAwakeActive = #False
      gScreenAwakeActive = #True
      If logChange : LogAction("Keep screen on enabled.") : EndIf
    EndIf
    RefreshScreenAwakeDisplayNudgeTiming()
  Else
    If gScreenAwakeActive
      If logChange : LogAction("Keep screen on disabled.") : EndIf
    EndIf
    gScreenAwakeActive = #False
    gScreenAwakeLastDisplayNudge = 0
    gScreenAwakeDisplayNudgeInterval = 0
    If IsWindow(#WindowMain)
      RemoveWindowTimer(#WindowMain, #TimerScreenAwakeNudge)
    EndIf
    If BatteryCompareDisplayHoldActive() = #False
      SetPowerPilotExecutionState(#ES_CONTINUOUS)
    EndIf
  EndIf
EndProcedure

Procedure.i BatteryCompareBrightnessStillHeld(force.i = #False, context$ = "")
  Protected now.q = Date()
  Protected brightness.i
  Protected reason$
  If gBatteryCompareStage = #BatteryCompareInactive Or gBatteryCompareStage = #BatteryCompareComplete
    ProcedureReturn #True
  EndIf
  If gBatteryCompareHeldBrightness < 0 Or gBatteryCompareHeldBrightness > 100
    ProcedureReturn #True
  EndIf
  If ShouldQueryScreenBrightness() = #False
    ProcedureReturn #True
  EndIf
  If force = #False And gBatteryCompareLastBrightnessCheck > 0 And now - gBatteryCompareLastBrightnessCheck < #BatteryCompareBrightnessCheckSeconds
    ProcedureReturn #True
  EndIf
  gBatteryCompareLastBrightnessCheck = now
  brightness = QueryScreenBrightnessPercent()
  If brightness < 0 Or brightness > 100
    ProcedureReturn #True
  EndIf
  gLastScreenBrightnessPercent = brightness
  If Abs(brightness - gBatteryCompareHeldBrightness) > #BatteryCompareBrightnessTolerancePercent
    reason$ = "brightness changed from " + Str(gBatteryCompareHeldBrightness) + "% to " + Str(brightness) + "%"
    If context$ <> ""
      reason$ + " during " + context$
    EndIf
    ; Restoring the plan must not overwrite the brightness just selected.
    gBatteryCompareHeldBrightness = -1
    gBatteryCompareRestoreBrightnessAfterPlanWorker = #False
    AbortBatteryCompareTest(reason$)
    ProcedureReturn #False
  EndIf
  ProcedureReturn #True
EndProcedure

Procedure.i RestoreBatteryCompareHeldBrightness()
  If gBatteryCompareHeldBrightness < 0 Or gBatteryCompareHeldBrightness > 100
    ProcedureReturn #False
  EndIf
  If SetScreenBrightnessPercent(gBatteryCompareHeldBrightness)
    gLastScreenBrightnessPercent = gBatteryCompareHeldBrightness
    gBatteryCompareLastBrightnessCheck = Date()
    ProcedureReturn #True
  EndIf
  ProcedureReturn #False
EndProcedure

Procedure HoldBatteryCompareDisplay(hold.i)
  If hold
    ResetBatteryCompareDisplayIdle()
    RestoreBatteryCompareHeldBrightness()
  Else
    gBatteryCompareLastDisplayNudge = 0
    gBatteryCompareDisplayNudgeInterval = 0
    If gSettings\KeepScreenAwake And Not gBlankScreen
      gScreenAwakeActive = #False
      ApplyScreenAwakeRuntime(#False)
    Else
      gScreenAwakeActive = #False
      SetPowerPilotExecutionState(#ES_CONTINUOUS)
    EndIf
  EndIf
EndProcedure

Procedure ShowBatteryCompareWindow()
  Protected info$
  Protected idleMinutes.i = BatteryCompareIdleMinutesFromGui(#False)
  Protected measureMinutes.i = BatteryCompareMeasureMinutesFromGui(#False)
  If IsWindow(#WindowBatteryCompare) = #False
    OpenWindow(#WindowBatteryCompare, 0, 0, 474, 294, "PowerPilot Plan Comparison", #PB_Window_SystemMenu | #PB_Window_WindowCentered, WindowID(#WindowMain))
    info$ = "Run this test unplugged and leave the laptop idle." + #CRLF$
    info$ + "PowerPilot first switches to standard Windows plans, waits " + Str(idleMinutes) + " minutes, then measures " + Str(measureMinutes) + " minutes." + #CRLF$
    info$ + "It then enables PowerPilot plans, waits " + Str(idleMinutes) + " minutes, measures " + Str(measureMinutes) + " minutes, and logs the difference." + #CRLF$
    info$ + "The screen is kept on at the starting brightness; changing brightness cancels the run."
    TextGadget(#GadgetBatteryCompareInfo, 16, 18, 442, 142, info$)
    TextGadget(#GadgetBatteryCompareStage, 16, 174, 442, 28, "")
    TextGadget(#GadgetBatteryCompareCountdown, 16, 210, 442, 28, "")
    ButtonGadget(#GadgetBatteryCompareCancel, 340, 248, 104, 28, "Cancel")
    LayoutBatteryCompareWindow()
    ApplyBatteryCompareWindowTheme()
  Else
    HideWindow(#WindowBatteryCompare, #False)
    LayoutBatteryCompareWindow()
    ApplyBatteryCompareWindowTheme()
    SetActiveWindow(#WindowBatteryCompare)
  EndIf
EndProcedure

Procedure RefreshBatteryCompareWindow()
  Protected remaining.q
  Protected stage$
  If IsWindow(#WindowBatteryCompare) = #False
    ProcedureReturn
  EndIf
  remaining = gBatteryCompareStageEnd - Date()
  If remaining < 0
    remaining = 0
  EndIf
  stage$ = BatteryCompareStageName(gBatteryCompareStage)
  If gBatteryCompareStage = #BatteryCompareComplete
    SetGadgetTextIfChanged(#GadgetBatteryCompareStage, gBatteryCompareResultText$)
    SetGadgetTextIfChanged(#GadgetBatteryCompareCountdown, "Finished. Result saved to the Battery Test log.")
  Else
    SetGadgetTextIfChanged(#GadgetBatteryCompareStage, "Stage: " + stage$)
    SetGadgetTextIfChanged(#GadgetBatteryCompareCountdown, "Time left: " + BatteryTestElapsedText(remaining, #True))
  EndIf
EndProcedure

Procedure RestoreBatteryComparePlanMode()
  Protected restoreAfterWorker.i
  If gSettings\UsePowerPilotPlans <> gBatteryCompareOriginalUsePlans
    If IsWindow(#WindowMain) And gPlanFollowBusy = #False
      restoreAfterWorker = Bool(gBatteryCompareHeldBrightness >= 0 And gBatteryCompareHeldBrightness <= 100)
      gBatteryCompareRestoreBrightnessAfterPlanWorker = restoreAfterWorker
      gPlanFollowRequestedUse = Bool(gBatteryCompareOriginalUsePlans)
      gBatteryCompareRestoreModePending = #True
      gPlanFollowApplyPending = #True
      SetPlanFollowBusy(#True, "Restoring")
      If IsGadget(#GadgetUsePowerPilotPlans)
        SetGadgetState(#GadgetUsePowerPilotPlans, Bool(gBatteryCompareOriginalUsePlans))
      EndIf
      RemoveWindowTimer(#WindowMain, #TimerPlanFollowStart)
      AddWindowTimer(#WindowMain, #TimerPlanFollowStart, #PlanFollowStartDelayMs)
    Else
      gSettings\UsePowerPilotPlans = gBatteryCompareOriginalUsePlans
      SaveSettings()
      ApplyPlanFollowSettingOnce()
      RestoreBatteryCompareHeldBrightness()
      gBatteryCompareRestoreBrightnessAfterPlanWorker = #False
    EndIf
  Else
    RestoreBatteryCompareHeldBrightness()
    gBatteryCompareRestoreBrightnessAfterPlanWorker = #False
  EndIf
  If IsGadget(#GadgetUsePowerPilotPlans)
    SetGadgetState(#GadgetUsePowerPilotPlans, Bool(gBatteryCompareOriginalUsePlans))
  EndIf
  UpdateDependentSettingControls()
EndProcedure

Procedure ResetBatteryCompareState()
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerBatteryCompare)
  EndIf
  HoldBatteryCompareDisplay(#False)
  gBatteryCompareStage = #BatteryCompareInactive
  gBatteryComparePlanGuid$ = ""
  gBatteryCompareStageStart = 0
  gBatteryCompareStageEnd = 0
  gBatteryCompareLastRefresh = 0
  gBatteryCompareLastDisplayNudge = 0
  gBatteryCompareDisplayNudgeInterval = 0
  gBatteryCompareLastBrightnessCheck = 0
  gBatteryCompareStandardEnergySaver = -1
  gBatteryComparePowerPilotEnergySaver = -1
  gBatteryCompareStandardBrightness = -1
  gBatteryComparePowerPilotBrightness = -1
EndProcedure

Procedure AbortBatteryCompareTest(reason$)
  If gBatteryCompareStage = #BatteryCompareInactive
    If IsWindow(#WindowBatteryCompare)
      CloseWindow(#WindowBatteryCompare)
    EndIf
    ProcedureReturn
  EndIf
  WriteBatteryTestRow("plan comparison stopped - " + reason$, #True)
  gBatteryCompareResultText$ = "Stopped: " + reason$
  ResetBatteryCompareState()
  gBatteryTestActive = #False
  gBatteryTestHasSummary = #False
  gBatteryTestWorkflow$ = ""
  If IsWindow(#WindowBatteryCompare)
    CloseWindow(#WindowBatteryCompare)
  EndIf
  RestoreBatteryComparePlanMode()
  If gBatteryCompareRestoreBrightnessAfterPlanWorker = #False
    gBatteryCompareHeldBrightness = -1
  EndIf
  RefreshBatteryTestDisplay()
EndProcedure

Procedure BeginBatteryCompareStage(stage.i, durationSeconds.i)
  gBatteryCompareStage = stage
  gBatteryCompareStageStart = Date()
  gBatteryCompareStageEnd = gBatteryCompareStageStart + durationSeconds
  RefreshBatteryCompareDisplayNudgeTiming()
  If gBatteryCompareDisplayNudgeInterval > 0
    WriteBatteryTestRow("plan comparison stage - " + BatteryCompareStageName(stage) + "; display idle reset, next nudge " + Str(gBatteryCompareDisplayNudgeInterval) + "s", #True)
  Else
    WriteBatteryTestRow("plan comparison stage - " + BatteryCompareStageName(stage) + "; display idle reset", #True)
  EndIf
  RefreshBatteryCompareWindow()
EndProcedure

Procedure CompleteBatteryCompareTest()
  Protected standardUsed.d = gBatteryCompareStandardStartMWh - gBatteryCompareStandardEndMWh
  Protected powerPilotUsed.d = gBatteryComparePowerPilotStartMWh - gBatteryComparePowerPilotEndMWh
  Protected deltaW.d
  If standardUsed < 0.0 : standardUsed = 0.0 : EndIf
  If powerPilotUsed < 0.0 : powerPilotUsed = 0.0 : EndIf
  gBatteryCompareStandardWatts = BatteryCompareWatts(gBatteryCompareStandardStartMWh, gBatteryCompareStandardEndMWh, gBatteryCompareStandardSeconds)
  gBatteryComparePowerPilotWatts = BatteryCompareWatts(gBatteryComparePowerPilotStartMWh, gBatteryComparePowerPilotEndMWh, gBatteryComparePowerPilotSeconds)
  deltaW = gBatteryCompareStandardWatts - gBatteryComparePowerPilotWatts
  gBatteryCompareResultText$ = "Standard " + StrD(gBatteryCompareStandardWatts, 2) + " W, PowerPilot " + StrD(gBatteryComparePowerPilotWatts, 2) + " W, delta " + StrD(deltaW, 2) + " W."
  If gBatteryCompareStandardEnergySaver >= 0 And gBatteryComparePowerPilotEnergySaver >= 0
    gBatteryCompareResultText$ + " Saver " + OnOffText(gBatteryCompareStandardEnergySaver) + "/" + OnOffText(gBatteryComparePowerPilotEnergySaver) + "."
  EndIf
  If gBatteryCompareStandardBrightness >= 0 Or gBatteryComparePowerPilotBrightness >= 0
    gBatteryCompareResultText$ + " Brightness " + PercentOrUnknownText(gBatteryCompareStandardBrightness) + "/" + PercentOrUnknownText(gBatteryComparePowerPilotBrightness) + "."
  EndIf
  If gBatteryCompareStandardEnergySaver >= 0 And gBatteryComparePowerPilotEnergySaver >= 0
    WriteBatteryTestRow("plan comparison result - standard " + StrD(gBatteryCompareStandardWatts, 2) + " W, powerpilot " + StrD(gBatteryComparePowerPilotWatts, 2) + " W, delta " + StrD(deltaW, 2) + " W, saver " + OnOffText(gBatteryCompareStandardEnergySaver) + "/" + OnOffText(gBatteryComparePowerPilotEnergySaver) + ", brightness " + PercentOrUnknownText(gBatteryCompareStandardBrightness) + "/" + PercentOrUnknownText(gBatteryComparePowerPilotBrightness), #True)
  Else
    WriteBatteryTestRow("plan comparison result - standard " + StrD(gBatteryCompareStandardWatts, 2) + " W, powerpilot " + StrD(gBatteryComparePowerPilotWatts, 2) + " W, delta " + StrD(deltaW, 2) + " W, brightness " + PercentOrUnknownText(gBatteryCompareStandardBrightness) + "/" + PercentOrUnknownText(gBatteryComparePowerPilotBrightness), #True)
  EndIf
  WriteBatteryTestRow("plan comparison recommendation - " + BatteryCompareRecommendation(), #True)
  RestoreBatteryComparePlanMode()
  HoldBatteryCompareDisplay(#False)
  If gBatteryCompareRestoreBrightnessAfterPlanWorker = #False
    gBatteryCompareHeldBrightness = -1
  EndIf
  gBatteryCompareStage = #BatteryCompareComplete
  UpdateDependentSettingControls()
  gBatteryTestActive = #False
  gBatteryTestHasSummary = #True
  gBatteryTestEndTime = Date()
  gBatteryTestEndPercent = gBattery\Percent
  gBatteryTestEndRemainingMWh = BatteryTestCurrentMWh()
  SaveBatteryTestReportFile("plan_comparison")
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerBatteryCompare)
  EndIf
  RefreshBatteryCompareWindow()
  RefreshBatteryTestDisplay()
EndProcedure

; A successful command is insufficient if Windows kept the previous plan.
; Record the actual GUID so an outside switch cannot invalidate a measurement.
Procedure.i SwitchBatteryComparePlan(useManaged.i)
  Protected name$
  Protected previousMode.i = gSettings\UsePowerPilotPlans
  gSettings\UsePowerPilotPlans = useManaged
  If Not ApplyPlanFollowSettingOnce()
    gSettings\UsePowerPilotPlans = previousMode
    ProcedureReturn #False
  EndIf
  gBatteryComparePlanGuid$ = GetActiveSchemeGuid()
  If gBatteryComparePlanGuid$ = "" : ProcedureReturn #False : EndIf
  name$ = GetSchemeNameByGuid(gBatteryComparePlanGuid$, #True)
  If name$ = "" : ProcedureReturn #False : EndIf
  If useManaged
    ProcedureReturn Bool(PlanIndexByName(name$) >= 0)
  EndIf
  ProcedureReturn Bool(Not IsManagedPlanName(name$))
EndProcedure

Procedure UpdateBatteryCompareTest()
  If gBatteryCompareStage = #BatteryCompareInactive Or gBatteryCompareStage = #BatteryCompareComplete
    ProcedureReturn
  EndIf
  If gBatteryComparePlanGuid$ = "" Or GetActiveSchemeGuid() <> gBatteryComparePlanGuid$
    AbortBatteryCompareTest("active power plan changed")
    ProcedureReturn
  EndIf
  If BatteryCompareBrightnessStillHeld(#False, BatteryCompareStageName(gBatteryCompareStage)) = #False
    ProcedureReturn
  EndIf
  If NudgeBatteryCompareDisplayIdle() = #False
    ProcedureReturn
  EndIf
  If BatteryCompareStillOnBattery() = #False
    RefreshBatteryCompareSample(#True)
    AbortBatteryCompareTest("plugged in")
    ProcedureReturn
  EndIf
  If Date() < gBatteryCompareStageEnd
    RefreshBatteryCompareSample(#False)
    RefreshBatteryCompareWindow()
    ProcedureReturn
  EndIf
  RefreshBatteryCompareSample(#True)
  If Not gBattery\Valid Or BatteryTestCurrentMWh() <= 0
    AbortBatteryCompareTest("battery capacity unavailable")
    ProcedureReturn
  EndIf
  If gBattery\Connected Or gBattery\Charging Or Not gBattery\DisconnectedBattery
    AbortBatteryCompareTest("plugged in")
    ProcedureReturn
  EndIf
  If BatteryCompareBrightnessStillHeld(#True, BatteryCompareStageName(gBatteryCompareStage)) = #False
    ProcedureReturn
  EndIf
  Select gBatteryCompareStage
    Case #BatteryCompareStandardIdle
      gBatteryCompareStandardStartMWh = BatteryTestCurrentMWh()
      gBatteryCompareStandardEnergySaver = Bool(gBattery\EnergySaverOn)
      gBatteryCompareStandardBrightness = gLastScreenBrightnessPercent
      WriteBatteryTestRow("plan comparison standard measure baseline - Energy Saver " + OnOffText(gBatteryCompareStandardEnergySaver) + ", brightness " + PercentOrUnknownText(gBatteryCompareStandardBrightness), #True)
      BeginBatteryCompareStage(#BatteryCompareStandardMeasure, BatteryCompareMeasureSeconds())
    Case #BatteryCompareStandardMeasure
      gBatteryCompareStandardEndMWh = BatteryTestCurrentMWh()
      gBatteryCompareStandardSeconds = Date() - gBatteryCompareStageStart
      WriteBatteryTestRow("plan comparison standard cycle used " + StrD(gBatteryCompareStandardStartMWh - gBatteryCompareStandardEndMWh, 0) + " mWh", #True)
      If Not SwitchBatteryComparePlan(#True)
        AbortBatteryCompareTest("could not activate a PowerPilot plan")
        ProcedureReturn
      EndIf
      If IsGadget(#GadgetUsePowerPilotPlans) : SetGadgetState(#GadgetUsePowerPilotPlans, #True) : EndIf
      If RestoreBatteryCompareHeldBrightness()
        WriteBatteryTestRow("plan comparison restored brightness to " + Str(gBatteryCompareHeldBrightness) + "% after PowerPilot activation", #True)
      EndIf
      WriteBatteryTestRow("plan comparison activated PowerPilot plans", #True)
      BeginBatteryCompareStage(#BatteryComparePowerPilotIdle, BatteryCompareIdleSeconds())
    Case #BatteryComparePowerPilotIdle
      gBatteryComparePowerPilotStartMWh = BatteryTestCurrentMWh()
      gBatteryComparePowerPilotEnergySaver = Bool(gBattery\EnergySaverOn)
      gBatteryComparePowerPilotBrightness = gLastScreenBrightnessPercent
      WriteBatteryTestRow("plan comparison powerpilot measure baseline - Energy Saver " + OnOffText(gBatteryComparePowerPilotEnergySaver) + ", brightness " + PercentOrUnknownText(gBatteryComparePowerPilotBrightness), #True)
      BeginBatteryCompareStage(#BatteryComparePowerPilotMeasure, BatteryCompareMeasureSeconds())
    Case #BatteryComparePowerPilotMeasure
      gBatteryComparePowerPilotEndMWh = BatteryTestCurrentMWh()
      gBatteryComparePowerPilotSeconds = Date() - gBatteryCompareStageStart
      WriteBatteryTestRow("plan comparison powerpilot cycle used " + StrD(gBatteryComparePowerPilotStartMWh - gBatteryComparePowerPilotEndMWh, 0) + " mWh", #True)
      CompleteBatteryCompareTest()
  EndSelect
EndProcedure

Procedure StartBatteryCompareTest()
  If gPlanFollowBusy Or gPlanFollowWorker Or gPlanFollowApplyPending
    ShowThemedInfo("Wait for the power plan switch to finish before starting a comparison.")
    ProcedureReturn
  EndIf
  If gBatteryTestActive
    ShowThemedInfo("End the current battery test before starting another one.")
    ProcedureReturn
  EndIf
  SaveBatteryCompareTimingFromGui()
  If BatteryReadyForOnBatteryTest() = #False
    ShowThemedInfo("Unplug the charger before starting the PowerPilot comparison test.")
    ProcedureReturn
  EndIf
  ResetBatteryTestWorkflowState()
  BeginBatteryTestSession("Plan comparison")
  gBatteryCompareOriginalUsePlans = Bool(gSettings\UsePowerPilotPlans)
  gBatteryCompareStandardStartMWh = 0.0
  gBatteryCompareStandardEndMWh = 0.0
  gBatteryComparePowerPilotStartMWh = 0.0
  gBatteryComparePowerPilotEndMWh = 0.0
  gBatteryCompareStandardSeconds = 0
  gBatteryComparePowerPilotSeconds = 0
  gBatteryCompareLastRefresh = Date()
  gBatteryCompareLastDisplayNudge = 0
  gBatteryCompareDisplayNudgeInterval = 0
  gBatteryCompareLastBrightnessCheck = 0
  gBatteryCompareStandardEnergySaver = -1
  gBatteryComparePowerPilotEnergySaver = -1
  gBatteryCompareStandardBrightness = -1
  gBatteryComparePowerPilotBrightness = -1
  gBatteryCompareHeldBrightness = CurrentScreenBrightnessForPlanActivation()
  gBatteryCompareRestoreBrightnessAfterPlanWorker = #False
  gBatteryCompareResultText$ = ""
  ; Make the normal abort and restore path available even on the first switch.
  gBatteryCompareStage = #BatteryCompareStandardIdle
  ShowBatteryCompareWindow()
  HoldBatteryCompareDisplay(#True)
  If Not SwitchBatteryComparePlan(#False)
    AbortBatteryCompareTest("could not activate a standard Windows plan")
    ProcedureReturn
  EndIf
  If RestoreBatteryCompareHeldBrightness()
    WriteBatteryTestRow("plan comparison holding brightness at " + Str(gBatteryCompareHeldBrightness) + "%", #True)
  Else
    WriteBatteryTestRow("plan comparison brightness hold unavailable", #True)
  EndIf
  WriteBatteryTestRow("plan comparison activated standard Windows plans", #True)
  If IsGadget(#GadgetUsePowerPilotPlans)
    SetGadgetState(#GadgetUsePowerPilotPlans, #False)
  EndIf
  UpdateDependentSettingControls()
  WriteBatteryTestRow("start plan comparison - standard idle first; settle " + Str(BatteryCompareIdleMinutesFromGui(#False)) + " min, measure " + Str(BatteryCompareMeasureMinutesFromGui(#False)) + " min; display kept on", #True)
  BeginBatteryCompareStage(#BatteryCompareStandardIdle, BatteryCompareIdleSeconds())
  UpdateDependentSettingControls()
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerBatteryCompare)
    AddWindowTimer(#WindowMain, #TimerBatteryCompare, 1000)
  EndIf
  RefreshBatteryTestDisplay()
EndProcedure

Procedure CancelBatteryCompareTest()
  AbortBatteryCompareTest("cancelled")
EndProcedure

Procedure StartBatteryTestLog()
  If gBatteryTestActive
    ShowThemedInfo("End the current battery test before starting another one.")
    ProcedureReturn
  EndIf
  If BatteryReadyForOnBatteryTest() = #False
    ShowThemedInfo("Unplug the charger before starting a manual battery test.")
    ProcedureReturn
  EndIf
  ResetBatteryTestWorkflowState()
  BeginBatteryTestSession("Manual discharge test")
  WriteBatteryTestRow("start manual discharge test - " + BatteryTestPhase(), #True)
  RefreshBatteryTestDisplay()
EndProcedure

Procedure StartLenovoCalibrationReset()
  If gBatteryTestActive
    ShowThemedInfo("End the current battery test before starting calibration.")
    ProcedureReturn
  EndIf
  BatteryCalibrationTargetMinutesFromGui(#True)
  SaveSettings()
  ResetBatteryTestWorkflowState()
  BeginBatteryTestSession("Battery calibration")
  gBatteryTestLenovoReset = #True
  WriteBatteryTestRow("start battery calibration - " + BatteryTestPhase(), #True)
  If gBattery\Valid And gBattery\Connected And gBattery\DisconnectedBattery And gBattery\Charging = #False
    gBatteryTestLenovoSawPluggedDrain = #True
    StartAutoDrainTarget()
    WriteBatteryTestRow("battery calibration drain helper auto started", #True)
  EndIf
  RefreshBatteryTestDisplay()
EndProcedure

Procedure EndBatteryTestLog()
  If gBatteryTestActive = #False
    ProcedureReturn
  EndIf
  If gBatteryTestWorkflow$ = "Plan comparison"
    CancelBatteryCompareTest()
    ProcedureReturn
  EndIf
  RefreshBatteryTest()
  gBatteryTestActive = #False
  gBatteryTestHasSummary = #True
  gBatteryTestEndTime = Date()
  If gBattery\Valid
    gBatteryTestEndTime = gBattery\Timestamp
    gBatteryTestEndPercent = gBattery\Percent
    gBatteryTestEndRemainingMWh = gBattery\RemainingMWh
  Else
    gBatteryTestEndPercent = gBatteryTestStartPercent
    gBatteryTestEndRemainingMWh = gBatteryTestStartRemainingMWh
  EndIf
  gBatteryAutoDrainActive = #False
  StopBatteryCpuLoad(#False)
  WriteBatteryTestRow("end - " + BatteryTestShortSummary(), #True)
  If gBatteryTestLenovoReset
    SaveBatteryTestReportFile("battery_calibration_manual_end")
  EndIf
  gBatteryTestLenovoReset = #False
  gBatteryTestVendorAuto = #False
  RefreshBatteryTestDisplay()
EndProcedure

Procedure CopyBatteryTestReport()
  SetClipboardText(BatteryTestReport())
EndProcedure

Procedure BatteryCpuLoadWorker(index.i)
  Protected busyMs.i
  Protected startMs.q
  Protected spin.q
  While gBatteryCpuLoadStop = #False
    busyMs = ClampInt(gBatteryCpuLoadTarget, 0, 100)
    If busyMs > 0
      startMs = ElapsedMilliseconds()
      While ElapsedMilliseconds() - startMs < busyMs And gBatteryCpuLoadStop = #False
        spin + 1
        If spin > 1000000000
          spin = index
        EndIf
      Wend
    EndIf
    If busyMs < 100
      Delay(100 - busyMs)
    Else
      Delay(1)
    EndIf
  Wend
EndProcedure

Procedure RefreshBatteryCpuLoadDisplay()
  Protected status$
  Protected autoStatus$
  Protected remaining.q
  If IsGadget(#GadgetBatteryLoadStatus) = #False
    ProcedureReturn
  EndIf
  If gBatteryCpuLoadTarget > 0 And gBatteryCpuLoadThreadCount > 0
    status$ = Str(gBatteryCpuLoadTarget) + "% across " + Str(gBatteryCpuLoadThreadCount) + " thread(s)"
  ElseIf gBatteryAutoDrainActive And gBatteryAutoDrainReason$ <> ""
    status$ = gBatteryAutoDrainReason$
  Else
    status$ = "Off"
  EndIf
  If gBatteryAutoDrainActive
    remaining = gBatteryAutoDrainEndTime - Date()
    If remaining < 0
      remaining = 0
    EndIf
    autoStatus$ = "Auto to " + FormatDate("%hh:%ii", gBatteryAutoDrainEndTime) + ", " + BatteryTestElapsedText(remaining) + " left"
    SetGadgetTextIfChanged(#GadgetBatteryLoadAuto, "Stop auto")
  Else
    autoStatus$ = "Auto off"
    SetGadgetTextIfChanged(#GadgetBatteryLoadAuto, "Auto")
  EndIf
  SetGadgetTextIfChanged(#GadgetBatteryLoadStatus, status$)
  SetGadgetTextIfChanged(#GadgetBatteryLoadAutoStatus, autoStatus$)
  If IsGadget(#GadgetBatteryLoadTestMode)
    SetGadgetState(#GadgetBatteryLoadTestMode, Bool(gBatteryDrainHelperTestMode))
  EndIf
  If IsGadget(#GadgetBatteryLoadStop)
    DisableGadget(#GadgetBatteryLoadStop, Bool(gBatteryCpuLoadTarget <= 0))
  EndIf
EndProcedure

Procedure SetBatteryDrainHelperTestMode(enabled.i)
  enabled = Bool(enabled)
  If gBatteryDrainHelperTestMode = enabled
    ProcedureReturn
  EndIf
  gBatteryDrainHelperTestMode = enabled
  gBatteryDrainHelperTraceLastTime = 0
  If gBatteryDrainHelperTestMode
    WriteBatteryTestRow("drain helper test mode on", #True)
  Else
    WriteBatteryTestRow("drain helper test mode off", #True)
  EndIf
  RefreshBatteryCpuLoadDisplay()
EndProcedure

Procedure WriteBatteryDrainHelperTrace(reason$, targetMinutes.d, currentMinutes.d, errorMinutes.d, measuredW.d, usableMWh.d, selectedLoad.i, force.i = #False, targetW.d = 0.0, errorW.d = 0.0, phase$ = "")
  Protected now.q = Date()
  Protected eventName$
  If gBatteryDrainHelperTestMode = #False And gBatteryAutoDrainActive = #False
    ProcedureReturn
  EndIf
  If force = #False And gBatteryDrainHelperTraceLastTime > 0 And now - gBatteryDrainHelperTraceLastTime < #BatteryDrainHelperTraceSeconds
    ProcedureReturn
  EndIf
  gBatteryDrainHelperTraceLastTime = now
  If phase$ = ""
    phase$ = BatteryPhaseName(gBattery\Phase)
  EndIf
  eventName$ = "drain helper tick " + reason$
  eventName$ + " target_watts " + StrD(targetW, 2)
  eventName$ + " measured_watts " + StrD(measuredW, 2)
  eventName$ + " error_watts " + StrD(errorW, 2)
  eventName$ + " cpu_load_target " + Str(selectedLoad)
  eventName$ + " integral " + StrD(gBatteryAutoDrainIntegral, 2)
  eventName$ + " phase " + phase$
  eventName$ + " estimated_minutes " + StrD(currentMinutes, 1)
  eventName$ + " target_minutes " + StrD(targetMinutes, 1)
  eventName$ + " usable_mwh " + StrD(usableMWh, 0)
  WriteBatteryTestRow(eventName$, #True)
EndProcedure

Procedure StartBatteryCpuLoad(target.i)
  Protected logical.i
  Protected i.i
  target = ClampInt(target, 0, 100)
  If target <= 0
    StopBatteryCpuLoad(Bool(gBatteryAutoDrainActive = #False))
    ProcedureReturn
  EndIf
  If gBatteryCpuLoadThreadCount <= 0
    logical = ClampInt(CountCPUs(), 1, 64)
    gBatteryCpuLoadStop = #False
    gBatteryCpuLoadThreadCount = logical
    For i = 0 To logical - 1
      gBatteryCpuLoadThreads(i) = CreateThread(@BatteryCpuLoadWorker(), i)
    Next
  EndIf
  gBatteryCpuLoadTarget = target
  WriteBatteryTestRow("CPU load target " + Str(target) + "%", #True)
  RefreshBatteryCpuLoadDisplay()
EndProcedure

Procedure StepBatteryCpuLoad()
  Protected target.i = gBatteryCpuLoadTarget + 25
  gBatteryAutoDrainActive = #False
  If target > 100
    target = 100
  EndIf
  StartBatteryCpuLoad(target)
EndProcedure

; Start automatic drain control. The target is a time-to-empty goal, not a fixed
; CPU percentage: the controller samples current battery watts and adjusts the
; local CPU load helper so the remaining usable mWh trends toward the selected
; target time. Plugged-in calibration starts gently because firmware can already
; have a vendor-controlled load.
Procedure StartAutoDrainTarget()
  gBatteryAutoDrainMinutes = BatteryCalibrationTargetMinutesFromGui(#True)
  gSettings\BatteryCalibrationDrainMinutes = gBatteryAutoDrainMinutes
  SaveSettings()
  If gBatteryTestActive = #False
    StartBatteryTestLog()
  EndIf
  gBatteryAutoDrainActive = #True
  gBatteryAutoDrainEndTime = Date() + (gBatteryAutoDrainMinutes * 60)
  gBatteryAutoDrainLastAdjust = 0
  gBatteryAutoDrainIntegral = 0.0
  gBatteryAutoDrainFilteredW = 0.0
  gBatteryAutoDrainReason$ = "Starting"
  WriteBatteryTestRow("auto drain target " + Str(gBatteryAutoDrainMinutes) + " min, end " + FormatDate("%hh:%ii", gBatteryAutoDrainEndTime), #True)
  WriteBatteryDrainHelperTrace("start", gBatteryAutoDrainMinutes, -1.0, 0.0, 0.0, BatteryTestUsableMWh(), gBatteryCpuLoadTarget, #True)
  If gBattery\Valid And gBattery\DisconnectedBattery And gBattery\Charging = #False
    If BatteryOperatingPhase(gBattery\Connected, gBattery\Charging, gBattery\DisconnectedBattery) = #BatteryPhasePluggedDischargingCalibration
      gBatteryAutoDrainReason$ = "Starting at 10%"
      StartBatteryCpuLoad(10)
    Else
      gBatteryAutoDrainReason$ = "Starting at 25%"
      StartBatteryCpuLoad(25)
    EndIf
    gBatteryAutoDrainLastAdjust = Date()
  Else
    UpdateAutoDrainTarget(#True)
  EndIf
  RefreshBatteryCpuLoadDisplay()
EndProcedure

Procedure ToggleAutoDrainTarget()
  If gBatteryAutoDrainActive
    WriteBatteryDrainHelperTrace("manual stop", 0.0, -1.0, 0.0, BatteryTestCurrentDischargeWatts(), BatteryTestUsableMWh(), 0, #True)
    gBatteryAutoDrainActive = #False
    StopBatteryCpuLoad(#False)
    WriteBatteryTestRow("auto drain target stopped", #True)
  Else
    StartAutoDrainTarget()
  EndIf
  RefreshBatteryCpuLoadDisplay()
EndProcedure

; Automatic drain is a filtered proportional/integral controller with small load
; steps. It uses measured discharge watts when Windows exposes them, then falls
; back to PowerPilot's runtime estimates so it can still make progress on
; systems that hide instantaneous watts. Charging always stops the load.
Procedure UpdateAutoDrainTarget(force.i = #False)
  Protected now.q = Date()
  Protected elapsed.q
  Protected remainingSeconds.q
  Protected targetMinutes.d
  Protected currentMinutes.d
  Protected targetW.d
  Protected errorW.d
  Protected deadbandW.d
  Protected kp.d
  Protected ki.d
  Protected maxStep.d = #BatteryAutoDrainMaxStep
  Protected usableMWh.d
  Protected measuredW.d
  Protected controlW.d
  Protected errorMinutes.d
  Protected desiredLoad.d
  Protected delta.d
  Protected target.i
  Protected phase.i
  Protected runtimeFullMWh.d
  If gBatteryAutoDrainActive = #False
    ProcedureReturn
  EndIf
  If gBattery\Valid = #False
    RefreshBatteryCpuLoadDisplay()
    ProcedureReturn
  EndIf
  phase = BatteryOperatingPhase(gBattery\Connected, gBattery\Charging, gBattery\DisconnectedBattery)
  remainingSeconds = gBatteryAutoDrainEndTime - now
  If remainingSeconds <= 0
    gBatteryAutoDrainReason$ = "Behind target"
    WriteBatteryDrainHelperTrace("behind target", 0.0, -1.0, 0.0, 0.0, BatteryTestUsableMWh(), 100, #True, 0.0, 0.0, BatteryPhaseName(phase))
    StartBatteryCpuLoad(100)
    RefreshBatteryCpuLoadDisplay()
    ProcedureReturn
  EndIf
  If gBattery\Charging
    If gBatteryCpuLoadTarget > 0 Or gBatteryAutoDrainActive
      WriteBatteryDrainHelperTrace("charging stop", remainingSeconds / 60.0, -1.0, 0.0, 0.0, BatteryTestUsableMWh(), 0, #True, 0.0, 0.0, BatteryPhaseName(phase))
      gBatteryAutoDrainActive = #False
      StopBatteryCpuLoad(#False)
      WriteBatteryTestRow("auto drain stopped - charge recovery started", #True)
    EndIf
    RefreshBatteryCpuLoadDisplay()
    ProcedureReturn
  EndIf
  If gBattery\DisconnectedBattery = #False
    gBatteryAutoDrainReason$ = "Waiting for discharging"
    WriteBatteryDrainHelperTrace("wait discharging", remainingSeconds / 60.0, -1.0, 0.0, 0.0, 0.0, gBatteryCpuLoadTarget, #False, 0.0, 0.0, BatteryPhaseName(phase))
    RefreshBatteryCpuLoadDisplay()
    ProcedureReturn
  EndIf
  usableMWh = BatteryTestUsableMWh()
  runtimeFullMWh = BatteryRuntimeFullMWh()
  If usableMWh <= 0.0
    WriteBatteryDrainHelperTrace("empty target reached", remainingSeconds / 60.0, 0.0, 0.0, 0.0, usableMWh, 0, #True, 0.0, 0.0, BatteryPhaseName(phase))
    gBatteryAutoDrainActive = #False
    StopBatteryCpuLoad(#False)
    WriteBatteryTestRow("auto drain target reached", #True)
    RefreshBatteryCpuLoadDisplay()
    ProcedureReturn
  EndIf
  measuredW = BatteryTestCurrentDischargeWatts()
  If measuredW <= 0.0
    If runtimeFullMWh > 0.0 And gBattery\EstimateValid And gBattery\EstimateMinutes > 0
      measuredW = (usableMWh / 1000.0) / (gBattery\EstimateMinutes / 60.0)
    EndIf
  EndIf
  If measuredW <= 0.0 And runtimeFullMWh > 0.0 And gBattery\SmoothedDrainPctPerHour > 0.0
    measuredW = ((runtimeFullMWh * (gBattery\SmoothedDrainPctPerHour / 100.0)) / 1000.0)
  EndIf
  If measuredW <= 0.0
    gBatteryAutoDrainReason$ = "Starting load"
    If phase = #BatteryPhasePluggedDischargingCalibration
      target = 10
    Else
      target = 25
    EndIf
    WriteBatteryDrainHelperTrace("no watts start load", remainingSeconds / 60.0, -1.0, 0.0, measuredW, usableMWh, target, #True, 0.0, 0.0, BatteryPhaseName(phase))
    StartBatteryCpuLoad(target)
    RefreshBatteryCpuLoadDisplay()
    ProcedureReturn
  EndIf
  If force = #False And gBatteryAutoDrainLastAdjust > 0 And now - gBatteryAutoDrainLastAdjust < #BatteryAutoDrainMinHoldSeconds
    RefreshBatteryCpuLoadDisplay()
    ProcedureReturn
  EndIf
  If gBatteryAutoDrainFilteredW <= 0.0 Or force
    gBatteryAutoDrainFilteredW = measuredW
  Else
    gBatteryAutoDrainFilteredW = (gBatteryAutoDrainFilteredW * 0.65) + (measuredW * 0.35)
  EndIf
  controlW = gBatteryAutoDrainFilteredW
  If controlW <= 0.0
    controlW = measuredW
  EndIf
  targetMinutes = remainingSeconds / 60.0
  targetW = (usableMWh / targetMinutes / 1000.0) * 60.0
  currentMinutes = ((usableMWh / 1000.0) / controlW) * 60.0
  deadbandW = targetW * 0.08
  If deadbandW < 0.35 : deadbandW = 0.35 : EndIf
  If deadbandW > 1.25 : deadbandW = 1.25 : EndIf
  If phase = #BatteryPhasePluggedDischargingCalibration
    deadbandW + 0.25
    maxStep = 5.0
  EndIf
  errorMinutes = currentMinutes - targetMinutes
  errorW = targetW - controlW
  If Abs(errorW) <= deadbandW
    gBatteryAutoDrainReason$ = "On target"
    gBatteryAutoDrainLastAdjust = now
    If Abs(gBatteryAutoDrainIntegral) > 0.01
      gBatteryAutoDrainIntegral * 0.80
    EndIf
    WriteBatteryDrainHelperTrace("on target", targetMinutes, currentMinutes, errorMinutes, controlW, usableMWh, gBatteryCpuLoadTarget, #False, targetW, errorW, BatteryPhaseName(phase))
    RefreshBatteryCpuLoadDisplay()
    ProcedureReturn
  EndIf
  elapsed = #BatteryAutoDrainAdjustSeconds
  If gBatteryAutoDrainLastAdjust > 0 And now > gBatteryAutoDrainLastAdjust
    elapsed = now - gBatteryAutoDrainLastAdjust
  EndIf
  If gBatteryCpuLoadTarget <= 0 And errorW < 0.0
    gBatteryAutoDrainIntegral = 0.0
  ElseIf gBatteryCpuLoadTarget >= 100 And errorW > 0.0
    gBatteryAutoDrainIntegral = gBatteryAutoDrainIntegral
  Else
    gBatteryAutoDrainIntegral + (errorW * (elapsed / 60.0))
  EndIf
  If gBatteryAutoDrainIntegral > 30.0 : gBatteryAutoDrainIntegral = 30.0 : EndIf
  If gBatteryAutoDrainIntegral < -30.0 : gBatteryAutoDrainIntegral = -30.0 : EndIf
  If phase = #BatteryPhasePluggedDischargingCalibration
    kp = 5.0
    ki = 1.2
  Else
    kp = 7.0
    ki = 1.8
  EndIf
  desiredLoad = gBatteryCpuLoadTarget + (errorW * kp) + (gBatteryAutoDrainIntegral * ki)
  delta = desiredLoad - gBatteryCpuLoadTarget
  If delta > maxStep
    delta = maxStep
  ElseIf delta < -maxStep
    delta = -maxStep
  EndIf
  If delta > 0.0 And delta < 1.0
    delta = 1.0
  ElseIf delta < 0.0 And delta > -1.0
    delta = -1.0
  EndIf
  target = ClampInt(gBatteryCpuLoadTarget + Round(delta, #PB_Round_Nearest), 0, 100)
  If target = 0 And errorW > deadbandW
    target = 10
  EndIf
  If target > gBatteryCpuLoadTarget
    gBatteryAutoDrainReason$ = "Adding load"
  ElseIf target < gBatteryCpuLoadTarget
    gBatteryAutoDrainReason$ = "Reducing load"
  Else
    gBatteryAutoDrainReason$ = "Holding load"
  EndIf
  If target <> gBatteryCpuLoadTarget Or force
    StartBatteryCpuLoad(target)
  EndIf
  gBatteryAutoDrainLastAdjust = now
  WriteBatteryDrainHelperTrace(gBatteryAutoDrainReason$, targetMinutes, currentMinutes, errorMinutes, controlW, usableMWh, target, #False, targetW, errorW, BatteryPhaseName(phase))
  RefreshBatteryCpuLoadDisplay()
EndProcedure

Procedure StopBatteryCpuLoad(logEvent.i = #True)
  Protected i.i
  Protected hadLoad.i = Bool(gBatteryCpuLoadTarget > 0 Or gBatteryCpuLoadThreadCount > 0)
  If logEvent
    gBatteryAutoDrainActive = #False
  EndIf
  gBatteryCpuLoadTarget = 0
  If gBatteryAutoDrainActive = #False
    gBatteryAutoDrainReason$ = ""
    gBatteryAutoDrainFilteredW = 0.0
  EndIf
  If gBatteryCpuLoadThreadCount > 0
    gBatteryCpuLoadStop = #True
    For i = 0 To gBatteryCpuLoadThreadCount - 1
      If gBatteryCpuLoadThreads(i)
        WaitThread(gBatteryCpuLoadThreads(i), 500)
        gBatteryCpuLoadThreads(i) = 0
      EndIf
    Next
    gBatteryCpuLoadThreadCount = 0
  EndIf
  If logEvent And hadLoad
    WriteBatteryTestRow("CPU load stopped", #True)
  EndIf
  RefreshBatteryCpuLoadDisplay()
EndProcedure

Procedure CompleteLenovoCalibrationReset()
  If gBatteryTestActive = #False Or gBatteryTestLenovoReset = #False
    ProcedureReturn
  EndIf
  gBatteryTestActive = #False
  gBatteryTestHasSummary = #True
  gBatteryTestEndTime = Date()
  If gBattery\Valid
    gBatteryTestEndTime = gBattery\Timestamp
    gBatteryTestEndPercent = gBattery\Percent
    gBatteryTestEndRemainingMWh = gBattery\RemainingMWh
  Else
    gBatteryTestEndPercent = gBatteryTestStartPercent
    gBatteryTestEndRemainingMWh = gBatteryTestStartRemainingMWh
  EndIf
  gBatteryAutoDrainActive = #False
  StopBatteryCpuLoad(#False)
  WriteBatteryTestRow("battery calibration completed - " + BatteryTestShortSummary(), #True)
  SaveBatteryTestReportFile("battery_calibration_completed")
  gBatteryTestLenovoReset = #False
  gBatteryTestVendorAuto = #False
  RefreshBatteryTestDisplay()
EndProcedure

Procedure RefreshBatteryTest()
  Protected now.q
  Protected elapsed.q
  Protected watts.d
  Protected deltaMWh.d
  Protected phase$
  Protected calibrationNow.i
  If gBattery\Valid = #False
    RefreshBatteryTestDisplay()
    ProcedureReturn
  EndIf
  phase$ = BatteryTestPhase()
  calibrationNow = Bool(gBattery\Connected And gBattery\DisconnectedBattery And gBattery\Charging = #False)
  If calibrationNow And gBatteryTestActive = #False And gBatteryTestHasSummary = #False
    ResetBatteryTestWorkflowState()
    BeginBatteryTestSession("Vendor calibration detected")
    gBatteryTestVendorAuto = #True
    gBatteryTestCalibrationActive = #True
    gBatteryTestCalibrationKnown = #True
    WriteBatteryTestRow("start vendor calibration monitor - plugged in discharging", #True)
  EndIf
  If gBatteryTestCalibrationKnown = #False Or calibrationNow <> gBatteryTestCalibrationActive
    If calibrationNow
      WriteBatteryTestRow("vendor calibration detected - plugged in discharging", #True)
    ElseIf gBatteryTestCalibrationKnown
      WriteBatteryTestRow("vendor calibration ended - " + phase$, #True)
    EndIf
    gBatteryTestCalibrationActive = calibrationNow
    gBatteryTestCalibrationKnown = #True
  EndIf
  If gBatteryTestLenovoReset
    If calibrationNow And gBatteryTestLenovoSawPluggedDrain = #False
      BeginBatteryTestSession("Battery calibration")
      gBatteryTestLenovoReset = #True
      gBatteryTestLenovoSawPluggedDrain = #True
      gBatteryTestLenovoSawCharging = #False
      WriteBatteryTestRow("battery calibration plugged-in discharge started", #True)
      If gBatteryAutoDrainActive = #False
        StartAutoDrainTarget()
      EndIf
    EndIf
    If gBattery\Charging
      If gBatteryTestLenovoSawCharging = #False
        WriteBatteryTestRow("battery calibration charge recovery started", #True)
      EndIf
      gBatteryTestLenovoSawCharging = #True
      If gBatteryAutoDrainActive Or gBatteryCpuLoadTarget > 0
        gBatteryAutoDrainActive = #False
        StopBatteryCpuLoad(#False)
        WriteBatteryTestRow("battery calibration drain helper stopped for charging", #True)
      EndIf
    EndIf
  EndIf
  If gBatteryTestActive = #False
    RefreshBatteryTestDisplay()
    ProcedureReturn
  EndIf
  If gBatteryTestWorkflow$ = "Manual discharge test" And (gBattery\Connected Or gBattery\Charging Or gBattery\DisconnectedBattery = #False)
    WriteBatteryTestRow("manual discharge test stopped - plugged in", #True)
    gBatteryTestActive = #False
    gBatteryTestHasSummary = #False
    gBatteryTestWorkflow$ = ""
    RefreshBatteryTestDisplay()
    ProcedureReturn
  EndIf
  now = gBattery\Timestamp
  If gBatteryTestLastTime > 0 And now > gBatteryTestLastTime
    elapsed = now - gBatteryTestLastTime
    deltaMWh = gBatteryTestLastRemainingMWh - gBattery\RemainingMWh
    If deltaMWh > 0.0
      gBatteryTestUsedMWh + deltaMWh
    ElseIf deltaMWh < 0.0
      gBatteryTestChargedMWh + Abs(deltaMWh)
    EndIf
    If gBattery\DisconnectedBattery And gBattery\Charging = #False
      gBatteryTestDischargeSeconds + elapsed
      watts = gBattery\DischargeRateMW / 1000.0
      If watts > 0.0
        gBatteryTestDischargeWattSeconds + (watts * elapsed)
      EndIf
    ElseIf gBattery\Charging
      gBatteryTestChargeSeconds + elapsed
      watts = gBattery\ChargeRateMW / 1000.0
      If watts > 0.0
        gBatteryTestChargeWattSeconds + (watts * elapsed)
      EndIf
    EndIf
  EndIf
  gBatteryTestLastTime = now
  gBatteryTestLastRemainingMWh = gBattery\RemainingMWh
  If now - gBatteryTestLastLogTime >= #BatteryTestSampleSeconds
    WriteBatteryTestRow("sample - " + phase$ + " elapsed " + BatteryTestElapsedText(now - gBatteryTestStartTime), #True)
    gBatteryTestLastLogTime = now
  EndIf
  UpdateAutoDrainTarget()
  If gBatteryTestLenovoReset And gBatteryTestLenovoSawPluggedDrain And gBatteryTestLenovoSawCharging
    If gBattery\Connected And gBattery\DisconnectedBattery = #False And gBattery\Charging = #False
      CompleteLenovoCalibrationReset()
      ProcedureReturn
    EndIf
  EndIf
  RefreshBatteryTestDisplay()
EndProcedure

Procedure RefreshBatteryTestDisplay()
  Protected phase$
  Protected estimate$
  Protected fastEstimate.i
  Protected elapsed.q
  Protected summary$
  If MainWindowVisible() = #False
    ProcedureReturn
  EndIf
  If IsGadget(#GadgetBatteryTestPhase) = #False
    ProcedureReturn
  EndIf
  phase$ = BatteryTestPhase()
  If gBattery\Valid
    fastEstimate = BatteryTestFastEstimateMinutes()
    If gBattery\Charging And gBattery\EstimateValid
      estimate$ = FormatBatteryMinutes(gBattery\EstimateMinutes) + " to full target"
    ElseIf gBattery\DisconnectedBattery And fastEstimate >= 0
      estimate$ = FormatBatteryMinutes(fastEstimate) + " to empty target"
    ElseIf gBattery\DisconnectedBattery And gBattery\EstimateValid
      estimate$ = FormatBatteryMinutes(gBattery\EstimateMinutes) + " average"
    ElseIf gBattery\RuntimeValid
      estimate$ = FormatBatteryMinutes(gBattery\RuntimeMinutes) + " Windows"
    Else
      estimate$ = "Calculating"
    EndIf
    SetGadgetTextIfChanged(#GadgetBatteryTestPercent, StrD(gBattery\Percent, 1) + "%")
    SetGadgetTextIfChanged(#GadgetBatteryTestRemaining, StrD(gBattery\RemainingMWh, 0) + " mWh")
    SetGadgetTextIfChanged(#GadgetBatteryTestWatts, FormatSignedBatteryWatts(gBattery\DischargeRateMW, gBattery\ChargeRateMW))
    SetGadgetTextIfChanged(#GadgetBatteryTestEstimate, estimate$)
  Else
    SetGadgetTextIfChanged(#GadgetBatteryTestPercent, "Unknown")
    SetGadgetTextIfChanged(#GadgetBatteryTestRemaining, "Unknown")
    SetGadgetTextIfChanged(#GadgetBatteryTestWatts, "Unknown")
    SetGadgetTextIfChanged(#GadgetBatteryTestEstimate, "Unknown")
  EndIf
  If gBatteryTestActive
    elapsed = Date() - gBatteryTestStartTime
  ElseIf gBatteryTestHasSummary
    elapsed = gBatteryTestEndTime - gBatteryTestStartTime
  Else
    elapsed = 0
  EndIf
  SetGadgetTextIfChanged(#GadgetBatteryTestPhase, phase$)
  SetGadgetTextIfChanged(#GadgetBatteryTestMode, BatteryTestMode())
  SetGadgetTextIfChanged(#GadgetBatteryTestGuide, BatteryTestGuide())
  SetGadgetTextIfChanged(#GadgetBatteryTestElapsed, BatteryTestElapsedText(elapsed))
  summary$ = BatteryTestUiSummary()
  SetGadgetTextIfChanged(#GadgetBatteryTestSummary, summary$)
  DisableGadget(#GadgetBatteryTestStart, Bool(gBatteryTestActive))
  DisableGadget(#GadgetBatteryCompareTest, Bool(gBatteryTestActive))
  If IsGadget(#GadgetBatteryCompareIdleLabel) : DisableGadget(#GadgetBatteryCompareIdleLabel, Bool(gBatteryTestActive)) : EndIf
  If IsGadget(#GadgetBatteryCompareIdleMinutes) : DisableGadget(#GadgetBatteryCompareIdleMinutes, Bool(gBatteryTestActive)) : EndIf
  If IsGadget(#GadgetBatteryCompareIdleUnit) : DisableGadget(#GadgetBatteryCompareIdleUnit, Bool(gBatteryTestActive)) : EndIf
  If IsGadget(#GadgetBatteryCompareMeasureLabel) : DisableGadget(#GadgetBatteryCompareMeasureLabel, Bool(gBatteryTestActive)) : EndIf
  If IsGadget(#GadgetBatteryCompareMeasureMinutes) : DisableGadget(#GadgetBatteryCompareMeasureMinutes, Bool(gBatteryTestActive)) : EndIf
  If IsGadget(#GadgetBatteryCompareMeasureUnit) : DisableGadget(#GadgetBatteryCompareMeasureUnit, Bool(gBatteryTestActive)) : EndIf
  DisableGadget(#GadgetBatteryTestLenovo, Bool(gBatteryTestActive))
  DisableGadget(#GadgetBatteryTestEnd, Bool(gBatteryTestActive = #False))
  DisableGadget(#GadgetBatteryTestOpenReport, Bool(LatestBatteryReportPath() = ""))
  RefreshBatteryCpuLoadDisplay()
EndProcedure

; At app startup, compare current boot time with the saved boot time. If the PC
; booted and the last terminal event was not Shutdown, log improper shutdown.
