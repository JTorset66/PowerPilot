; PowerPilot Log preview, overview panels, power-use display, and battery graph drawing.

; Format one row for the virtual list or the clipboard. Keep legacy CSV support
; in one place so copying a row gives the same text as viewing it.
Procedure.s FormatBatteryLogLine(line$)
  Protected fieldCount.i
  Protected averageField.i
  Protected instantField.i
  Protected instantValueField.i
  Protected instantTime$
  Protected instantDrain$
  Protected runtimeField.i
  Protected runtimeValue$
  Protected powerValue$
  Protected connected.i
  Protected dischargeField.i
  Protected chargeField.i
  Protected screenEvent$
  Protected brightness$
  Protected isEvent.i
  Protected rowType$
  Protected displayTimestamp$
  fieldCount = CountString(line$, ",") + 1
  displayTimestamp$ = BatteryLogTimestampForDisplay(StringField(line$, 1, ","))
  rowType$ = ""
  If fieldCount >= 19
    rowType$ = LCase(StringField(line$, 18, ","))
  EndIf
  screenEvent$ = ""
  brightness$ = ""
  If fieldCount >= 20
    screenEvent$ = StringField(line$, 20, ",")
  EndIf
  If fieldCount >= 21
    brightness$ = StringField(line$, 21, ",")
  EndIf
  If brightness$ <> ""
    brightness$ + "%"
  EndIf
  isEvent = Bool(rowType$ = #BatteryLogRowEvent$ Or rowType$ = #BatteryLogRowApp$ Or rowType$ = #BatteryLogRowScreen$ Or rowType$ = #BatteryLogRowEnergy$ Or rowType$ = #BatteryLogRowTest$)
  If isEvent
    If rowType$ = #BatteryLogRowScreen$
      ProcedureReturn BatteryLogListRow(displayTimestamp$, "SCREEN", "", "", "", "", "", "", screenEvent$, brightness$)
    ElseIf rowType$ = #BatteryLogRowEnergy$
      ProcedureReturn BatteryLogListRow(displayTimestamp$, "ENERGY", StringField(line$, 19, ","), "", "", "", "", "", "", "")
    ElseIf rowType$ = #BatteryLogRowApp$
      ProcedureReturn BatteryLogListRow(displayTimestamp$, "APP", StringField(line$, 19, ","), "", "", "", "", "", screenEvent$, brightness$)
    ElseIf rowType$ = #BatteryLogRowTest$
      ProcedureReturn BatteryLogListRow(displayTimestamp$, "TEST", StringField(line$, 19, ","), "", "", "", StringField(line$, 3, ","), FormatSignedBatteryWatts(ValD(StringField(line$, 10, ",")), ValD(StringField(line$, 11, ","))), screenEvent$, brightness$)
    Else
      ProcedureReturn BatteryLogListRow(displayTimestamp$, "EVENT", StringField(line$, 19, ","), "", "", "", "", "", screenEvent$, brightness$)
    EndIf
  Else
    ; Legacy rows from earlier builds have fewer columns, so field indexes
    ; are chosen from the detected CSV shape.
    averageField = 11
    runtimeField = 12
    instantField = 0
    instantValueField = 0
    dischargeField = 0
    chargeField = 0
    If fieldCount >= 17
      averageField = 13
      runtimeField = 12
      instantField = 14
      instantValueField = 15
      dischargeField = 10
      chargeField = 11
    ElseIf fieldCount >= 16
      averageField = 13
      runtimeField = 12
      instantField = 14
    EndIf
    connected = Val(StringField(line$, 3, ","))
    runtimeValue$ = FormatBatteryRuntimeMinutes(Val(StringField(line$, runtimeField, ",")), connected)
    If instantField > 0
      instantTime$ = FormatBatteryMinutes(Val(StringField(line$, instantField, ",")))
    Else
      instantTime$ = "Unknown"
    EndIf
    If instantValueField > 0
      instantDrain$ = StrD(ValD(StringField(line$, instantValueField, ",")), 1) + "%/h"
    Else
      instantDrain$ = ""
    EndIf
    If dischargeField > 0 And chargeField > 0
      powerValue$ = FormatSignedBatteryWatts(ValD(StringField(line$, dischargeField, ",")), ValD(StringField(line$, chargeField, ",")))
    Else
      powerValue$ = ""
    EndIf
    ProcedureReturn BatteryLogListRow(displayTimestamp$, StringField(line$, 2, ",") + "%", FormatBatteryMinutes(Val(StringField(line$, averageField, ","))), instantTime$, runtimeValue$, instantDrain$, StringField(line$, 3, ","), powerValue$, screenEvent$, brightness$)
  EndIf
EndProcedure

Procedure UpdateLogPageControls()
  Protected last.i = gLogPageStart + gLogPageCount
  If gLogPageCount
    SetGadgetTextIfChanged(#GadgetLogRange, "Rows " + Str(gLogPageStart + 1) + "-" + Str(last) + " of " + Str(gLogPreviewCount))
  Else
    SetGadgetTextIfChanged(#GadgetLogRange, "No rows")
  EndIf
  DisableGadget(#GadgetLogOldest, Bool(gLogPageStart = 0))
  DisableGadget(#GadgetLogOlder, Bool(gLogPageStart = 0))
  DisableGadget(#GadgetLogNewer, Bool(last >= gLogPreviewCount))
  ; Latest also resumes following when the user scrolled up on the last page.
  DisableGadget(#GadgetLogLatest, Bool(gLogPreviewCount = 0))
EndProcedure

; Bound native list size as well as formatting work. Windows clients may
; request every cell in an owner-data list, including rows outside the viewport.
Procedure ShowLogPage(first.i, latest.i)
  Protected hwnd.i = GadgetID(#GadgetBatteryLogPreview), row.i, col.i, text$
  Protected limit.i = #BatteryLogPageSize
  If latest
    first = gLogPreviewCount - #BatteryLogPageSize
  ElseIf first < 0
    ; Moving back from a partial offset must not repeat the next page.
    limit = ClampInt(limit + first, 0, #BatteryLogPageSize)
  EndIf
  If first < 0 : first = 0 : EndIf
  If first > gLogPreviewCount : first = gLogPreviewCount : EndIf
  SendMessage_(hwnd, #LVM_SETITEMCOUNT, 0, 0)
  gLogPageStart = first
  gLogPageCount = ClampInt(gLogPreviewCount - first, 0, limit)
  For row = 0 To gLogPageCount - 1
    text$ = FormatBatteryLogLine(gLogPreviewLines(first + row))
    For col = 0 To #BatteryLogVisibleColumns - 1
      gLogCells(row, col) = StringField(text$, col + 1, #LF$)
    Next
  Next
  SendMessage_(hwnd, #LVM_SETITEMCOUNT, gLogPageCount, 0)
  If gLogPageCount > 0
    If latest
      SetGadgetState(#GadgetBatteryLogPreview, gLogPageCount - 1)
      SendMessage_(hwnd, #LVM_ENSUREVISIBLE, gLogPageCount - 1, 0)
    Else
      SendMessage_(hwnd, #LVM_ENSUREVISIBLE, 0, 0)
    EndIf
  EndIf
  UpdateLogPageControls()
EndProcedure

; Read only appended bytes while this tab is visible. Pruning, resetting,
; and changing the marker filter invalidate the index.
Procedure RefreshBatteryLogPreview()
  Protected file.i, line$, kind$, size.q, hwnd.i, oldCount.i, follow.i, rebuild.i
  If Not MainWindowVisible() Or GetGadgetState(#GadgetPanel) <> #TabPowerPilotLog
    ProcedureReturn
  EndIf
  PruneBatteryLog()
  size = FileSize(BatteryLogPath())
  If size < 0
    gLogPreviewBytes = -1
    gLogPreviewCount = 0
    ShowLogPage(0, #True)
    ProcedureReturn
  EndIf
  rebuild = Bool(gLogPreviewBytes < 0 Or size < gLogPreviewBytes Or gLogPreviewEvents <> gSettings\BatteryLogShowEvents)
  If Not rebuild And size = gLogPreviewBytes : ProcedureReturn : EndIf
  file = ReadFile(#PB_Any, BatteryLogPath())
  If Not file : ProcedureReturn : EndIf
  hwnd = GadgetID(#GadgetBatteryLogPreview)
  oldCount = gLogPreviewCount
  follow = Bool(rebuild Or oldCount = 0)
  If Not follow And gLogPageStart + gLogPageCount = oldCount
    ; Follow the tail only while the newest row is visible and solely selected.
    If SendMessage_(hwnd, #LVM_GETSELECTEDCOUNT, 0, 0) = 1 And GetGadgetState(#GadgetBatteryLogPreview) = gLogPageCount - 1
      follow = Bool(SendMessage_(hwnd, #LVM_GETTOPINDEX, 0, 0) + SendMessage_(hwnd, #LVM_GETCOUNTPERPAGE, 0, 0) >= gLogPageCount)
    EndIf
  EndIf
  If rebuild
    gLogPreviewCount = 0
    gLogPreviewEvents = gSettings\BatteryLogShowEvents
  Else
    FileSeek(file, gLogPreviewBytes)
  EndIf
  While Not Eof(file)
    line$ = ReadString(file)
    If Left(line$, 9) = "timestamp" Or Trim(line$) = "" : Continue : EndIf
    If Not gLogPreviewEvents
      kind$ = LCase(StringField(line$, 18, ","))
      Select kind$
        Case #BatteryLogRowEvent$, #BatteryLogRowApp$, #BatteryLogRowScreen$, #BatteryLogRowEnergy$, #BatteryLogRowTest$
          Continue
      EndSelect
    EndIf
    If gLogPreviewCount > ArraySize(gLogPreviewLines())
      ReDim gLogPreviewLines.s(gLogPreviewCount * 2 - 1)
    EndIf
    gLogPreviewLines(gLogPreviewCount) = line$
    gLogPreviewCount + 1
  Wend
  gLogPreviewBytes = Loc(file)
  CloseFile(file)
  If follow
    ShowLogPage(0, #True)
  Else
    ; Keep the rows under the user's selection stable as new samples arrive.
    UpdateLogPageControls()
  EndIf
EndProcedure

Procedure.s OverviewShortModeName()
  Select gSettings\EnergySaverMode
    Case #EnergySaverPowerPilotControlled
      ProcedureReturn "Battery plan always"
    Case #EnergySaverAutomaticThreshold
      ProcedureReturn "auto " + Str(ClampInt(gSettings\EnergySaverThreshold, 0, 100)) + "%"
  EndSelect
  ProcedureReturn "Follow Windows"
EndProcedure

Procedure.s OverviewBatteryStateText()
  Protected text$
  If gBattery\Valid = #False
    ProcedureReturn "Waiting for battery"
  EndIf
  text$ = StrD(gBattery\Percent, 1) + "%"
  If gBattery\Connected
    text$ + ", plugged in"
  Else
    text$ + ", on battery"
  EndIf
  If gBattery\Charging
    text$ + ", charging"
  ElseIf gBattery\Connected And gBattery\DisconnectedBattery
    text$ + ", calibration discharge"
  ElseIf gBattery\DisconnectedBattery
    text$ + ", discharging"
  Else
    text$ + ", idle"
  EndIf
  ProcedureReturn text$
EndProcedure

Procedure.s OverviewEnergySaverText()
  Protected state$ = "Unknown"
  If gBattery\Valid
    If gBattery\EnergySaverOn
      state$ = "On"
    Else
      state$ = "Off"
    EndIf
  EndIf
  ProcedureReturn state$ + ", " + OverviewShortModeName()
EndProcedure

Procedure.s OverviewCpuText()
  Protected cpu$ = ReplaceString(CpuInfo(), #CRLF$, #LF$)
  Protected line1$ = Trim(StringField(cpu$, 1, #LF$))
  Protected line3$ = Trim(StringField(cpu$, 3, #LF$))
  Protected line4$ = Trim(StringField(cpu$, 4, #LF$))
  Protected ram$
  If line1$ = ""
    ProcedureReturn "CPU: unknown"
  EndIf
  If FindString(line4$, "|")
    ram$ = Trim(StringField(line4$, 2, "|"))
  EndIf
  If ram$ <> ""
    ProcedureReturn line1$ + #CRLF$ + line3$ + #CRLF$ + ram$
  EndIf
  ProcedureReturn line1$ + #CRLF$ + line3$
EndProcedure

Procedure.s OverviewGpuText()
  Protected gpu$ = ReplaceString(GpuInfo(), #CRLF$, #LF$)
  Protected line1$ = Trim(StringField(gpu$, 1, #LF$))
  Protected line2$ = Trim(StringField(gpu$, 2, #LF$))
  If line1$ = ""
    ProcedureReturn "Graphics: unknown"
  EndIf
  If line2$ <> ""
    ProcedureReturn line1$ + #CRLF$ + line2$
  EndIf
  ProcedureReturn line1$
EndProcedure

Procedure.s OverviewRuntimeText()
  Protected text$
  Protected fullRuntime$
  Protected fullRuntimeMinutes.d
  Protected timeText$
  Protected capacity$
  If gBattery\Valid = #False
    ProcedureReturn "Waiting for battery data."
  EndIf
  text$ = "State: " + OverviewBatteryStateText()
  text$ + #CRLF$ + "Watts: " + FormatSignedBatteryWatts(gBattery\DischargeRateMW, gBattery\ChargeRateMW)
  If gBattery\Charging And gBattery\EstimateValid
    timeText$ = FormatBatteryMinutes(gBattery\EstimateMinutes) + " to target"
  ElseIf gBattery\DisconnectedBattery And gBattery\InstantEstimateValid
    If BatteryRuntimeEstimateDisplayable(gBattery\InstantEstimateMinutes, gBattery\InstantDrainPctPerHour)
      timeText$ = FormatBatteryMinutes(gBattery\InstantEstimateMinutes) + " now"
    Else
      timeText$ = "needs real drain"
    EndIf
  ElseIf gBattery\EstimateValid
    If BatteryRuntimeEstimateDisplayable(gBattery\EstimateMinutes, gBattery\SmoothedDrainPctPerHour)
      timeText$ = FormatBatteryMinutes(gBattery\EstimateMinutes) + " average"
    Else
      timeText$ = "needs real drain"
    EndIf
  ElseIf gBattery\RuntimeValid
    timeText$ = FormatBatteryMinutes(gBattery\RuntimeMinutes) + " Windows"
  ElseIf gBattery\Connected And gBattery\Charging = #False And gBattery\DisconnectedBattery = #False
    timeText$ = "not discharging"
  Else
    timeText$ = "calculating"
  EndIf
  If gBattery\Connected And gBattery\DisconnectedBattery = #False
    fullRuntime$ = "paused on AC"
  ElseIf gBattery\SmoothedDrainPctPerHour > 0.0 And BatteryEffectiveMaxPercent() > gSettings\BatteryMinPercent
    fullRuntimeMinutes = ((BatteryEffectiveMaxPercent() - gSettings\BatteryMinPercent) / gBattery\SmoothedDrainPctPerHour) * 60.0
    If BatteryRuntimeEstimateDisplayable(fullRuntimeMinutes, gBattery\SmoothedDrainPctPerHour)
      fullRuntime$ = FormatBatteryMinutes(fullRuntimeMinutes)
    Else
      fullRuntime$ = "needs real drain"
    EndIf
  Else
    fullRuntime$ = "calculating"
  EndIf
  text$ + #CRLF$ + "Time: " + timeText$ + "; full-min " + fullRuntime$
  If gBatteryStableFullMWh > 0.0 And gBatteryStableDesignMWh > 0.0
    capacity$ = FormatWh(gBatteryStableFullMWh) + " / " + FormatWh(gBatteryStableDesignMWh)
    If gBatteryStableWearPercent > 0.0
      capacity$ + ", wear " + StrD(gBatteryStableWearPercent, 1) + "%"
    EndIf
  ElseIf gBattery\FullMWh > 0.0 And gBattery\DesignMWh > 0.0
    capacity$ = FormatWh(gBattery\FullMWh) + " / " + FormatWh(gBattery\DesignMWh)
    If gBattery\WearPercent > 0.0
      capacity$ + ", wear " + StrD(gBattery\WearPercent, 1) + "%"
    EndIf
  Else
    capacity$ = "Unknown"
  EndIf
  text$ + #CRLF$ + "Capacity: " + capacity$
  ProcedureReturn text$
EndProcedure

Procedure.s OverviewPowerPilotText()
  Protected text$
  Protected appUse$
  If gPowerPilotCpuWindowValid
    appUse$ = "1m " + StrD(gPowerPilotCpuWindowMw, 2) + " mW"
    If gPowerPilotCpuAverageValid
      appUse$ + ", avg " + StrD(gPowerPilotCpuAverageMw, 2) + " mW"
    EndIf
  Else
    appUse$ = "sampling"
  EndIf
  text$ = "Read " + Str(ClampInt(gSettings\BatteryRefreshSeconds, 5, 3600)) + "s, log " + Str(ClampInt(gSettings\BatteryLogIntervalMinutes, 1, 1440)) + "m; app " + appUse$
  text$ + #CRLF$ + "Energy Saver: " + OverviewShortModeName() + ", " + EnergySaverBrightnessText()
  ProcedureReturn text$
EndProcedure

Procedure.s OverviewDisplayText()
  Protected screen$
  Protected brightness$
  screen$ = Trim(gLastScreenEvent$)
  If screen$ = ""
    screen$ = "waiting"
  EndIf
  If gLastScreenBrightnessPercent >= 0 And gLastScreenBrightnessPercent <= 100
    brightness$ = Str(gLastScreenBrightnessPercent) + "%"
  Else
    brightness$ = "unknown"
  EndIf
  ProcedureReturn "Screen: " + screen$ + #CRLF$ + "Brightness: " + brightness$ + #CRLF$ + "Saver policy: " + EnergySaverBrightnessText()
EndProcedure

Procedure RefreshOverviewPanels()
  If MainWindowVisible() = #False
    ProcedureReturn
  EndIf
  If IsGadget(#GadgetOverviewBatteryState)
    SetGadgetTextIfChanged(#GadgetOverviewBatteryState, OverviewBatteryStateText())
  EndIf
  If IsGadget(#GadgetOverviewSaverState)
    SetGadgetTextIfChanged(#GadgetOverviewSaverState, OverviewEnergySaverText())
  EndIf
  If IsGadget(#GadgetOverviewRuntime)
    SetGadgetTextIfChanged(#GadgetOverviewRuntime, OverviewRuntimeText())
  EndIf
  If IsGadget(#GadgetOverviewPowerPilot)
    SetGadgetTextIfChanged(#GadgetOverviewPowerPilot, OverviewPowerPilotText())
  EndIf
  If IsGadget(#GadgetOverviewDisplay)
    SetGadgetTextIfChanged(#GadgetOverviewDisplay, OverviewDisplayText())
  EndIf
EndProcedure

; Update the Battery Graph tab and redraw graph/stats after every battery
; refresh. Unknown text is only shown when no valid battery provider responded.
Procedure RefreshPowerPilotDrawDisplay()
  Protected now.q = Date()
  Protected nowCpu.q = CurrentProcessCpuTime100Ns()
  Protected drainBasisMW.d
  Protected drainBasisEstimated.i
  Protected drainBasisPctPerHour.d
  Protected runtimeFullMWh.d = BatteryRuntimeFullMWh()
  Protected live.PowerPilotUseWindowResult
  Protected average.PowerPilotUseWindowResult
  Protected averageMinutes.i = ClampInt(gSettings\PowerPilotUseAverageMinutes, #PowerPilotUseAverageMinMinutes, #PowerPilotUseAverageMaxMinutes)
  Protected suffix$
  If gBatteryNativeFallbackUsed
    suffix$ = " fallback"
  EndIf
  If IsGadget(#GadgetPowerPilotDraw) = #False
    ProcedureReturn
  EndIf
  If nowCpu <= 0
    gPowerPilotCpuWindowValid = #False
    gPowerPilotCpuAverageValid = #False
    SetGadgetTextIfChanged(#GadgetPowerPilotDraw, "Unavailable" + suffix$)
    If IsGadget(#GadgetPowerPilotDrawAverage)
      SetGadgetTextIfChanged(#GadgetPowerPilotDrawAverage, "Unavailable")
    EndIf
    ProcedureReturn
  EndIf
  AddPowerPilotUsePoint(now, nowCpu)
  If gPowerPilotUsePointCount < 2
    gPowerPilotCpuWindowValid = #False
    gPowerPilotCpuAverageValid = #False
    SetGadgetTextIfChanged(#GadgetPowerPilotDraw, "Sampling 60s" + suffix$)
    If IsGadget(#GadgetPowerPilotDrawAverage)
      SetGadgetTextIfChanged(#GadgetPowerPilotDrawAverage, "Sampling")
    EndIf
    ProcedureReturn
  EndIf
  drainBasisMW = gBattery\DischargeRateMW
  If drainBasisMW <= 0.0 And runtimeFullMWh > 0.0
    drainBasisPctPerHour = gBattery\SmoothedDrainPctPerHour
    If drainBasisPctPerHour <= 0.0
      drainBasisPctPerHour = gSettings\BatteryLastDrainPctPerHour
    EndIf
    If drainBasisPctPerHour <= 0.0
      drainBasisPctPerHour = gSettings\BatteryStartupDrainPctPerHour
    EndIf
    If drainBasisPctPerHour > 0.0
      drainBasisMW = runtimeFullMWh * (drainBasisPctPerHour / 100.0)
      drainBasisEstimated = #True
    EndIf
  EndIf
  CalculatePowerPilotUseWindow(#PowerPilotUseWindowSeconds, now, nowCpu, drainBasisMW, runtimeFullMWh, @live)
  CalculatePowerPilotUseWindow(averageMinutes * 60, now, nowCpu, drainBasisMW, runtimeFullMWh, @average)
  gPowerPilotCpuWindowValid = live\Valid
  gPowerPilotCpuWindowSeconds = live\CpuWindowSeconds
  gPowerPilotCpuWindowTotalPercent = live\CpuTotalPercent
  gPowerPilotCpuWindowMw = live\Milliwatts
  gPowerPilotCpuWindowSecondsCost = live\SecondsCost
  gPowerPilotCpuWindowDrainBasisMW = drainBasisMW
  gPowerPilotCpuWindowDrainBasisEstimated = drainBasisEstimated
  gPowerPilotCpuWindowDrainBasisPctPerHour = drainBasisPctPerHour
  gPowerPilotCpuAverageValid = average\Valid
  gPowerPilotCpuAverageSeconds = average\CpuWindowSeconds
  gPowerPilotCpuAverageTotalPercent = average\CpuTotalPercent
  gPowerPilotCpuAverageMw = average\Milliwatts
  gPowerPilotCpuAverageSecondsCost = average\SecondsCost
  If gPowerPilotCpuWindowValid
    SetGadgetTextIfChanged(#GadgetPowerPilotDraw, FormatPowerPilotUseEstimate(gPowerPilotCpuWindowMw, gPowerPilotCpuWindowSecondsCost) + suffix$)
  Else
    SetGadgetTextIfChanged(#GadgetPowerPilotDraw, "Sampling 60s" + suffix$)
  EndIf
  If IsGadget(#GadgetPowerPilotDrawAverage)
    If gPowerPilotCpuAverageValid
      SetGadgetTextIfChanged(#GadgetPowerPilotDrawAverage, FormatPowerPilotUseEstimate(gPowerPilotCpuAverageMw, gPowerPilotCpuAverageSecondsCost))
    Else
      SetGadgetTextIfChanged(#GadgetPowerPilotDrawAverage, "Sampling")
    EndIf
  EndIf
  RefreshOverviewPanels()
  RefreshPowerUseDetails()
EndProcedure

Procedure RefreshPowerUseDetails()
  Protected summary$
  Protected status$
  If IsGadget(#GadgetPowerUseSummary) = #False
    ProcedureReturn
  EndIf
  If gPowerPilotCpuWindowValid
    summary$ = "CPU time: " + StrD(gPowerPilotCpuWindowSeconds, 2) + " sec / 60 sec" + #CRLF$
    summary$ + "CPU load: " + StrD(gPowerPilotCpuWindowTotalPercent, 3) + "% total CPU" + #CRLF$
    summary$ + "App power draw: " + StrD(gPowerPilotCpuWindowMw, 2) + " mW" + #CRLF$
    If gPowerPilotCpuAverageValid
      summary$ + "Average (" + Str(gSettings\PowerPilotUseAverageMinutes) + "m): " + StrD(gPowerPilotCpuAverageMw, 2) + " mW" + #CRLF$
    EndIf
    summary$ + "Full-to-empty cost: about " + Str(gPowerPilotCpuWindowSecondsCost) + " sec"
  Else
    summary$ = "Waiting for 60 seconds of app CPU samples."
  EndIf
  If gBatteryNativeFallbackUsed
    status$ = "Source: WMI fallback."
  Else
    status$ = "Source: native Windows battery driver."
  EndIf
  If gBattery\DischargeRateMW > 0.0
    status$ + #CRLF$ + "Battery draw now: " + StrD(gBattery\DischargeRateMW / 1000.0, 2) + " W"
  ElseIf gPowerPilotCpuWindowDrainBasisEstimated And gPowerPilotCpuWindowDrainBasisMW > 0.0
    status$ + #CRLF$ + "Drain basis: about " + StrD(gPowerPilotCpuWindowDrainBasisMW / 1000.0, 2) + " W from " + StrD(gPowerPilotCpuWindowDrainBasisPctPerHour, 1) + "%/h."
  ElseIf gPowerPilotCpuWindowDrainBasisMW > 0.0
    status$ + #CRLF$ + "Drain basis: about " + StrD(gPowerPilotCpuWindowDrainBasisMW / 1000.0, 2) + " W."
  Else
    status$ + #CRLF$ + "Drain basis: unavailable."
  EndIf
  SetGadgetTextIfChanged(#GadgetPowerUseSummary, summary$)
  SetGadgetTextIfChanged(#GadgetPowerUseStatus, status$)
EndProcedure

Procedure RefreshBatteryDisplay()
  Protected connection$
  Protected charging$
  Protected state$
  Protected estimate$
  Protected instantEstimate$
  Protected runtime$
  Protected fullEstimate$
  Protected fullEstimateMinutes.d
  Protected nominalEstimate$
  Protected nominalEstimateMinutes.d
  Protected wear$
  Protected maxCapacity$
  Protected pluggedIdleText$
  Protected floorText$ = " to " + Str(gSettings\BatteryMinPercent) + "%"
  Protected targetText$
  Protected ceilingPercent.d
  Protected estimateRate.d
  If MainWindowVisible() = #False
    ProcedureReturn
  EndIf
  If IsGadget(#GadgetBatteryPercent) = #False
    ProcedureReturn
  EndIf
  If gBattery\Valid = #False
    SetGadgetTextIfChanged(gFrameBatteryEstimate, "Time Estimates")
    SetGadgetText(#GadgetBatteryPercent, "Unknown")
    SetGadgetText(#GadgetBatteryConnection, "Unknown")
    SetGadgetText(#GadgetBatteryCharging, "Unknown")
    SetGadgetText(#GadgetBatteryCapacity, "Unknown")
    SetGadgetText(#GadgetBatteryRates, "Unknown")
    SetGadgetText(#GadgetBatteryVoltage, "Unknown")
    RefreshPowerPilotDrawDisplay()
    SetGadgetText(#GadgetBatteryEstimate, "Unknown")
    SetGadgetText(#GadgetBatteryInstantEstimate, "Unknown")
    SetGadgetText(#GadgetBatteryRuntime, "Unknown")
    SetGadgetText(#GadgetBatteryFullEstimate, "Unknown")
    SetGadgetText(#GadgetBatteryWear, "Unknown")
    SetGadgetText(#GadgetBatteryNominalEstimate, "Unknown")
    SetGadgetText(#GadgetBatteryMaxCapacity, "Unknown")
    SetGadgetText(#GadgetBatteryCycle, "Unknown")
    If BatteryGraphTabVisible()
      DrawBatteryGraph()
    EndIf
    RefreshBatteryTestDisplay()
    RefreshOverviewPanels()
    ProcedureReturn
  EndIf
  SetGadgetTextIfChanged(gFrameBatteryEstimate, "Time Estimates - read " + FormatDate("%hh:%ii:%ss", gBattery\Timestamp))
  ceilingPercent = BatteryEffectiveMaxPercent()
  If gBattery\Connected
    connection$ = "Plugged in"
  Else
    connection$ = "On battery"
  EndIf
  If gBattery\Charging
    charging$ = "Charging"
  ElseIf gBattery\DisconnectedBattery
    charging$ = "Discharging"
  Else
    charging$ = "Not charging"
  EndIf
  If gBattery\Connected
    state$ = "Plugged in"
  Else
    state$ = "On battery"
  EndIf
  If gBattery\Charging
    state$ + ", charging"
  ElseIf gBattery\Connected And gBattery\DisconnectedBattery
    state$ + ", calibration discharge"
  ElseIf gBattery\DisconnectedBattery
    state$ + ", discharging"
  Else
    state$ + ", idle"
  EndIf
  If gBattery\Charging
    targetText$ = " to " + StrD(ceilingPercent, 0) + "%"
    estimateRate = gBattery\SmoothedChargePctPerHour
  Else
    targetText$ = floorText$
    estimateRate = gBattery\SmoothedDrainPctPerHour
  EndIf
  If gBattery\Connected And gBattery\Charging = #False And gBattery\DisconnectedBattery = #False
    If gBattery\Percent >= ceilingPercent - 0.5
      pluggedIdleText$ = "At charge target"
    Else
      pluggedIdleText$ = "Plugged in, idle"
    EndIf
  Else
    pluggedIdleText$ = "Plugged in"
  EndIf
  If gBattery\EstimateValid
    If gBattery\Charging And gBattery\EstimateMinutes <= 0
      estimate$ = "At charge target"
    ElseIf gBattery\Charging Or BatteryRuntimeEstimateDisplayable(gBattery\EstimateMinutes, estimateRate)
      estimate$ = FormatBatteryMinutes(gBattery\EstimateMinutes) + targetText$ + " at " + StrD(estimateRate, 1) + "%/h"
      If gBattery\EstimateLowConfidence
        estimate$ + " low confidence"
      EndIf
    ElseIf gBattery\Connected And gBattery\DisconnectedBattery = #False
      estimate$ = pluggedIdleText$
    Else
      estimate$ = "Needs real drain"
    EndIf
  ElseIf gBattery\Connected
    If gBattery\Phase = #BatteryPhasePluggedDischargingCalibration
      estimate$ = "Waiting for drain data"
    Else
      estimate$ = pluggedIdleText$
    EndIf
  Else
    estimate$ = "Calculating"
  EndIf
  If gBattery\Charging
    If gBattery\EstimateValid And gBattery\EstimateMinutes <= 0
      instantEstimate$ = "At charge target"
    ElseIf gBattery\EstimateValid
      instantEstimate$ = "Using average"
    Else
      instantEstimate$ = "Calculating"
    EndIf
  ElseIf gBattery\InstantEstimateValid
    If BatteryRuntimeEstimateDisplayable(gBattery\InstantEstimateMinutes, gBattery\InstantDrainPctPerHour)
      instantEstimate$ = FormatBatteryMinutes(gBattery\InstantEstimateMinutes) + targetText$
      If gBattery\EstimateLowConfidence
        instantEstimate$ + " low confidence"
      EndIf
    Else
      instantEstimate$ = "Needs real drain"
    EndIf
  ElseIf gBattery\Connected
    If gBattery\Phase = #BatteryPhasePluggedDischargingCalibration
      instantEstimate$ = "Waiting for drain data"
    ElseIf gBattery\DisconnectedBattery = #False
      instantEstimate$ = "Not discharging"
    Else
      instantEstimate$ = "Plugged in"
    EndIf
  Else
    instantEstimate$ = "Calculating"
  EndIf
  If gBattery\Charging
    runtime$ = "Not reported"
  ElseIf gBattery\RuntimeValid
    runtime$ = FormatBatteryMinutes(gBattery\RuntimeMinutes)
  ElseIf gBattery\Connected
    runtime$ = "Not reported"
  Else
    runtime$ = "Unknown"
  EndIf
  If gBattery\Connected And gBattery\DisconnectedBattery = #False
    fullEstimate$ = "Paused on AC"
  ElseIf gBattery\SmoothedDrainPctPerHour > 0.0 And ceilingPercent > gSettings\BatteryMinPercent
    fullEstimateMinutes = ((ceilingPercent - gSettings\BatteryMinPercent) / gBattery\SmoothedDrainPctPerHour) * 60.0
    If BatteryRuntimeEstimateDisplayable(fullEstimateMinutes, gBattery\SmoothedDrainPctPerHour)
      fullEstimate$ = FormatBatteryMinutes(fullEstimateMinutes) + " (" + StrD(ceilingPercent, 0) + "->" + Str(gSettings\BatteryMinPercent) + "%)"
    Else
      fullEstimate$ = "Needs real drain"
    EndIf
  Else
    fullEstimate$ = "Calculating"
  EndIf
  nominalEstimate$ = "Unknown"
  If gBattery\Connected And gBattery\DisconnectedBattery = #False
    nominalEstimate$ = "Paused on AC"
  ElseIf gBatteryStableDesignMWh > 0.0 And BatteryRuntimeFullMWh() > 0.0 And gBattery\SmoothedDrainPctPerHour > 0.0 And ceilingPercent > gSettings\BatteryMinPercent
    nominalEstimateMinutes = (((ceilingPercent - gSettings\BatteryMinPercent) / gBattery\SmoothedDrainPctPerHour) * 60.0) * (gBatteryStableDesignMWh / BatteryRuntimeFullMWh())
    If BatteryRuntimeEstimateDisplayable(nominalEstimateMinutes, gBattery\SmoothedDrainPctPerHour)
      nominalEstimate$ = FormatBatteryMinutes(nominalEstimateMinutes)
    Else
      nominalEstimate$ = "Needs real drain"
    EndIf
  ElseIf gBattery\DesignMWh > 0.0 And gBattery\FullMWh > 0.0 And gBattery\SmoothedDrainPctPerHour > 0.0 And ceilingPercent > gSettings\BatteryMinPercent
    nominalEstimateMinutes = (((ceilingPercent - gSettings\BatteryMinPercent) / gBattery\SmoothedDrainPctPerHour) * 60.0) * (gBattery\DesignMWh / gBattery\FullMWh)
    If BatteryRuntimeEstimateDisplayable(nominalEstimateMinutes, gBattery\SmoothedDrainPctPerHour)
      nominalEstimate$ = FormatBatteryMinutes(nominalEstimateMinutes)
    Else
      nominalEstimate$ = "Needs real drain"
    EndIf
  ElseIf gBattery\SmoothedDrainPctPerHour <= 0.0
    nominalEstimate$ = "Calculating"
  EndIf
  If gBatteryStableDesignMWh > 0.0 And gBatteryStableFullMWh > 0.0
    wear$ = StrD(gBatteryStableWearPercent, 1) + "%"
    maxCapacity$ = StrD(gBatteryStableFullMWh, 0) + " / " + StrD(gBatteryStableDesignMWh, 0) + " mWh stable"
  ElseIf gBattery\DesignMWh > 0.0 And gBattery\FullMWh > 0.0
    wear$ = StrD(gBattery\WearPercent, 1) + "%"
    maxCapacity$ = StrD(gBattery\FullMWh, 0) + " / " + StrD(gBattery\DesignMWh, 0) + " mWh"
  ElseIf gBattery\FullMWh > 0.0
    wear$ = "Unknown"
    maxCapacity$ = StrD(gBattery\FullMWh, 0) + " mWh"
  Else
    wear$ = "Unknown"
    maxCapacity$ = "Unknown"
  EndIf
  SetGadgetTextIfChanged(#GadgetBatteryPercent, StrD(gBattery\Percent, 1) + "%")
  SetGadgetTextIfChanged(#GadgetBatteryConnection, state$)
  SetGadgetTextIfChanged(#GadgetBatteryCharging, "")
  SetGadgetTextIfChanged(#GadgetBatteryCapacity, StrD(gBattery\RemainingMWh, 0) + " mWh")
  SetGadgetTextIfChanged(#GadgetBatteryRates, FormatSignedBatteryWatts(gBattery\DischargeRateMW, gBattery\ChargeRateMW))
  If gBattery\VoltageMV > 0.0
    SetGadgetTextIfChanged(#GadgetBatteryVoltage, StrD(gBattery\VoltageMV / 1000.0, 2) + " V")
  Else
    SetGadgetTextIfChanged(#GadgetBatteryVoltage, "Unknown")
  EndIf
  RefreshPowerPilotDrawDisplay()
  RefreshOverviewPanels()
  SetGadgetTextIfChanged(#GadgetBatteryEstimate, estimate$)
  SetGadgetTextIfChanged(#GadgetBatteryInstantEstimate, instantEstimate$)
  SetGadgetTextIfChanged(#GadgetBatteryRuntime, runtime$)
  SetGadgetTextIfChanged(#GadgetBatteryFullEstimate, fullEstimate$)
  SetGadgetTextIfChanged(#GadgetBatteryWear, wear$)
  SetGadgetTextIfChanged(#GadgetBatteryNominalEstimate, nominalEstimate$)
  SetGadgetTextIfChanged(#GadgetBatteryMaxCapacity, maxCapacity$)
  SetGadgetTextIfChanged(#GadgetBatteryCycle, Str(gBattery\CycleCount))
  If BatteryGraphTabVisible()
    DrawBatteryGraph()
  EndIf
  RefreshBatteryStatsSummary()
  RefreshBatteryTestDisplay()
EndProcedure

Macro DrawBatteryMarkerGlyph(markerDrawX, markerDrawY, markerText)
  shortLabel$ = markerText
  If shortLabel$ <> ""
    DrawingMode(#PB_2DDrawing_Transparent)
    FrontColor(RGB(0, 0, 0))
    For labelOffsetY = -UiDpiScaleY(2) To UiDpiScaleY(2)
      For labelOffsetX = -UiDpiScaleX(2) To UiDpiScaleX(2)
        If labelOffsetX <> 0 Or labelOffsetY <> 0
          DrawText(markerDrawX + labelOffsetX, markerDrawY + labelOffsetY, shortLabel$)
        EndIf
      Next
    Next
    FrontColor(RGB(255, 255, 255))
    DrawText(markerDrawX, markerDrawY, shortLabel$)
  EndIf
EndMacro

Macro DrawStackedBatteryMarkerLabel(markerX, markerText)
  shortLabel$ = markerText
  If shortLabel$ <> ""
    x = markerX
    labelWidth = TextWidth(shortLabel$)
    labelColumnIndex = -1
    For occupiedIndex = 0 To labelColumnCount - 1
      If Abs(x - labelColumnX(occupiedIndex)) < UiDpiScaleX(10)
        labelColumnIndex = occupiedIndex
        Break
      EndIf
    Next
    If labelColumnIndex < 0
      If labelColumnCount <= 127
        labelColumnIndex = labelColumnCount
        labelColumnX(labelColumnIndex) = x
        labelColumnNextSlot(labelColumnIndex) = 0
        labelColumnCount + 1
      Else
        labelColumnIndex = 127
      EndIf
    EndIf
    labelSlot = labelColumnNextSlot(labelColumnIndex)
    labelColumnNextSlot(labelColumnIndex) + 1
    If labelSlot > labelMaxSlots : labelSlot = labelMaxSlots : EndIf
    eventLabelY = top + UiDpiScaleY(3) + (labelSlot * labelStackStep)
    labelDrawLeft = x - (labelWidth / 2)
    If labelDrawLeft < left + UiDpiScaleX(2) : labelDrawLeft = left + UiDpiScaleX(2) : EndIf
    If labelDrawLeft + labelWidth > right : labelDrawLeft = right - labelWidth : EndIf
    If labelDrawLeft < left + UiDpiScaleX(2) : labelDrawLeft = left + UiDpiScaleX(2) : EndIf
    DrawBatteryMarkerGlyph(labelDrawLeft, eventLabelY, shortLabel$)
  EndIf
EndMacro

; Draw the selectable gliding battery graph. The graph always uses a 0%-100%
; vertical scale so different windows are visually comparable. Line color is
; contextual: blue for continuous normal samples, green when Energy Saver was
; active, and orange when the app has a break/offline gap and must draw a flat
; discontinued span instead of pretending it measured a real battery slope.
; Drawing goes to an offscreen image first, then blits once to the canvas to
; avoid flicker during 1-second Battery Test refreshes.
Procedure DrawBatteryGraph()
  Protected buffer.i
  Protected width.i
  Protected height.i
  Protected logicalWidth.i
  Protected logicalHeight.i
  Protected left.i = UiDpiScaleX(54)
  Protected top.i = UiDpiScaleY(64)
  Protected right.i
  Protected bottom.i
  Protected i.i
  Protected tick.q
  Protected startTime.q
  Protected endTime.q
  Protected graphWindowSeconds.q
  Protected firstHour.q
  Protected visibleCount.i
  Protected x1.i
  Protected y1.i
  Protected x2.i
  Protected y2.i
  Protected pathX1.d
  Protected pathY1.d
  Protected pathX2.d
  Protected pathY2.d
  Protected pathYJump.d
  Protected plotTop.d
  Protected plotBottom.d
  Protected plotHeight.d
  Protected plotLineInset.d = 1.5 * UiDpiStrokeScale()
  Protected x.i
  Protected labelHeight.i
  Protected legendY.i
  Protected legendLineY.i
  Protected legendTextY.i
  Protected legendX.i
  Protected minPercent.d = 0.0
  Protected maxPercent.d = 100.0
  Protected span.d
  Protected percent.d
  Protected xScale.d
  Protected flatSegment.i
  Protected segmentKind.i
  Protected previousSegmentKind.i = -1
  Protected markerColor.i
  Protected lastMarkerX.i = -99999
  Protected lastMarkerColor.i = -1
  Protected segmentStart.q
  Protected segmentEnd.q
  Protected drawStart.q
  Protected drawEnd.q
  Protected transitionTime.q
  Protected visiblePointCount.i
  Protected eventLabelY.i
  Protected label$
  Protected shortLabel$
  Protected eventX.i
  Protected labelWidth.i
  Protected labelDrawLeft.i
  Protected labelDrawRight.i
  Protected occupiedIndex.i
  Protected labelColumnCount.i
  Protected labelColumnIndex.i
  Protected labelSlot.i
  Protected labelMaxSlots.i = 7
  Protected labelStackStep.i
  Protected labelOffsetX.i
  Protected labelOffsetY.i
  Protected graphBackColor.i
  Protected graphGridMajorColor.i
  Protected graphGridMinorColor.i
  Protected graphGridColor.i
  Protected graphBorderLightColor.i
  Protected graphBorderDarkColor.i
  Protected graphAxisColor.i
  Protected graphTextColor.i
  Protected graphSubtleTextColor.i
  Dim labelColumnX.i(127)
  Dim labelColumnNextSlot.i(127)
  If IsGadget(#GadgetBatteryGraph) = #False
    ProcedureReturn
  EndIf
  logicalWidth = GadgetWidth(#GadgetBatteryGraph)
  logicalHeight = GadgetHeight(#GadgetBatteryGraph)
  width = DesktopScaledX(logicalWidth)
  height = DesktopScaledY(logicalHeight)
  If width <= 0 Or height <= 0
    ProcedureReturn
  EndIf
  If gThemeDarkActive
    graphBackColor = RGB(28, 28, 28)
    graphGridMajorColor = RGB(88, 88, 84)
    graphGridMinorColor = RGB(56, 56, 54)
    graphGridColor = RGB(72, 72, 68)
    graphBorderLightColor = RGB(76, 76, 74)
    graphBorderDarkColor = RGB(112, 112, 108)
    graphAxisColor = RGB(178, 178, 174)
    graphTextColor = RGB(236, 236, 232)
    graphSubtleTextColor = RGB(192, 192, 188)
  Else
    graphBackColor = RGB(250, 250, 248)
    graphGridMajorColor = RGB(154, 154, 148)
    graphGridMinorColor = RGB(218, 218, 214)
    graphGridColor = RGB(188, 188, 184)
    graphBorderLightColor = RGB(214, 214, 210)
    graphBorderDarkColor = RGB(142, 142, 138)
    graphAxisColor = RGB(48, 48, 48)
    graphTextColor = RGB(24, 24, 24)
    graphSubtleTextColor = RGB(70, 70, 70)
  EndIf
  buffer = CreateImage(#PB_Any, width, height, 32, graphBackColor)
  If buffer = 0
    ProcedureReturn
  EndIf
  right = width - UiDpiScaleX(14)
  bottom = height - UiDpiScaleY(36)
  If gSettings\BatteryGraphShowMarkers = #False
    top = UiDpiScaleY(42)
  EndIf
  plotTop = top + plotLineInset
  plotBottom = bottom - plotLineInset
  plotHeight = plotBottom - plotTop
  endTime = Date()
  If gBatteryGraphCount > 0 And gBatteryGraph(gBatteryGraphCount - 1)\Timestamp > endTime
    endTime = gBatteryGraph(gBatteryGraphCount - 1)\Timestamp
  EndIf
  graphWindowSeconds = BatteryGraphWindowSeconds()
  startTime = endTime - graphWindowSeconds
  xScale = (right - left) / graphWindowSeconds
  span = maxPercent - minPercent
  If span <= 0.0 : span = 1.0 : EndIf
  If StartDrawing(ImageOutput(buffer))
    If gFontUi : DrawingFont(FontID(gFontUi)) : EndIf
    Box(0, 0, width, height, graphBackColor)
    labelHeight = TextHeight("100%")
    labelStackStep = labelHeight + UiDpiScaleY(6)
    legendY = UiDpiScaleY(8)
    legendLineY = legendY + (labelHeight / 2)
    DrawingMode(#PB_2DDrawing_Default)
    ; Hour marks are computed from wall-clock hours so date labels stay stable
    ; as the gliding window moves.
    firstHour = ParseDate("%yyyy-%mm-%dd %hh:%ii:%ss", FormatDate("%yyyy-%mm-%dd %hh:00:00", startTime))
    If firstHour < startTime
      firstHour = AddDate(firstHour, #PB_Date_Hour, 1)
    EndIf
    tick = firstHour
    While tick <= endTime
      x = left + ((tick - startTime) * xScale)
      If x >= left And x <= right
        If FormatDate("%hh", tick) = "00"
          FrontColor(graphGridMajorColor)
        Else
          FrontColor(graphGridMinorColor)
        EndIf
        LineXY(x, top, x, bottom)
      EndIf
      tick = AddDate(tick, #PB_Date_Hour, 1)
    Wend
    FrontColor(graphGridColor)
    For i = 0 To 4
      y1 = top + ((bottom - top) * i / 4)
      LineXY(left, y1, right, y1)
    Next
    Box(0, 0, width, 1, graphBorderLightColor)
    Box(0, height - 1, width, 1, graphBorderDarkColor)
    Box(0, 0, 1, height, graphBorderLightColor)
    Box(width - 1, 0, 1, height, graphBorderLightColor)
    FrontColor(graphAxisColor)
    Box(left, top, right - left + 1, 1, graphAxisColor)
    Box(left, top, 1, bottom - top + 1, graphAxisColor)
    Box(right, top, 1, bottom - top + 1, graphAxisColor)
    Box(left, bottom, right - left + 1, 1, graphAxisColor)
    DrawingMode(#PB_2DDrawing_Transparent)
    FrontColor(graphTextColor)
    DrawText(UiDpiScaleX(6), top - (labelHeight / 2), StrD(maxPercent, 0) + "%")
    DrawText(UiDpiScaleX(8), bottom - (labelHeight / 2), StrD(minPercent, 0) + "%")
    FrontColor(RGB(0, 96, 190))
    LineXY(left + UiDpiScaleX(78), legendLineY, left + UiDpiScaleX(108), legendLineY)
    LineXY(left + UiDpiScaleX(78), legendLineY + UiDpiScaleY(1), left + UiDpiScaleX(108), legendLineY + UiDpiScaleY(1))
    DrawText(left + UiDpiScaleX(114), legendY, "normal")
    FrontColor(RGB(0, 140, 72))
    LineXY(left + UiDpiScaleX(218), legendLineY, left + UiDpiScaleX(248), legendLineY)
    LineXY(left + UiDpiScaleX(218), legendLineY + UiDpiScaleY(1), left + UiDpiScaleX(248), legendLineY + UiDpiScaleY(1))
    DrawText(left + UiDpiScaleX(254), legendY, "Energy Saver")
    FrontColor(RGB(245, 132, 0))
    LineXY(left + UiDpiScaleX(398), legendLineY, left + UiDpiScaleX(428), legendLineY)
    LineXY(left + UiDpiScaleX(398), legendLineY + UiDpiScaleY(1), left + UiDpiScaleX(428), legendLineY + UiDpiScaleY(1))
    DrawText(left + UiDpiScaleX(434), legendY, "offline/discontinued")
    If gSettings\BatteryGraphShowMarkers
      FrontColor(RGB(112, 42, 42))
      legendTextY = legendY + labelHeight + UiDpiScaleY(4)
      legendX = left
      DrawText(legendX, legendTextY, "Marks:")
      legendX + TextWidth("Marks:") + UiDpiScaleX(8)
      DrawBatteryMarkerGlyph(legendX, legendTextY, "Z")
      legendX + TextWidth("Z") + UiDpiScaleX(5)
      FrontColor(RGB(112, 42, 42))
      DrawText(legendX, legendTextY, "sleep")
      legendX + TextWidth("sleep") + UiDpiScaleX(12)
      DrawBatteryMarkerGlyph(legendX, legendTextY, "H")
      legendX + TextWidth("H") + UiDpiScaleX(5)
      FrontColor(RGB(112, 42, 42))
      DrawText(legendX, legendTextY, "hib")
      legendX + TextWidth("hib") + UiDpiScaleX(12)
      DrawBatteryMarkerGlyph(legendX, legendTextY, "W")
      legendX + TextWidth("W") + UiDpiScaleX(5)
      FrontColor(RGB(112, 42, 42))
      DrawText(legendX, legendTextY, "wake")
      legendX + TextWidth("wake") + UiDpiScaleX(12)
      DrawBatteryMarkerGlyph(legendX, legendTextY, "S")
      legendX + TextWidth("S") + UiDpiScaleX(5)
      FrontColor(RGB(112, 42, 42))
      DrawText(legendX, legendTextY, "shut")
      legendX + TextWidth("shut") + UiDpiScaleX(12)
      DrawBatteryMarkerGlyph(legendX, legendTextY, "P")
      legendX + TextWidth("P") + UiDpiScaleX(5)
      FrontColor(RGB(112, 42, 42))
      DrawText(legendX, legendTextY, "start")
      legendX + TextWidth("start") + UiDpiScaleX(12)
      DrawBatteryMarkerGlyph(legendX, legendTextY, "!")
      legendX + TextWidth("!") + UiDpiScaleX(5)
      FrontColor(RGB(112, 42, 42))
      DrawText(legendX, legendTextY, "bad")
      legendX + TextWidth("bad") + UiDpiScaleX(12)
      DrawBatteryMarkerGlyph(legendX, legendTextY, "0")
      legendX + TextWidth("0") + UiDpiScaleX(5)
      FrontColor(RGB(112, 42, 42))
      DrawText(legendX, legendTextY, "offline")
      legendX + TextWidth("offline") + UiDpiScaleX(12)
      DrawBatteryMarkerGlyph(legendX, legendTextY, "1")
      legendX + TextWidth("1") + UiDpiScaleX(5)
      FrontColor(RGB(112, 42, 42))
      DrawText(legendX, legendTextY, "online")
      legendX + TextWidth("online") + UiDpiScaleX(12)
      DrawBatteryMarkerGlyph(legendX, legendTextY, "E")
      legendX + TextWidth("E") + UiDpiScaleX(5)
      FrontColor(RGB(112, 42, 42))
      DrawText(legendX, legendTextY, "saver")
      legendX + TextWidth("saver") + UiDpiScaleX(12)
      DrawBatteryMarkerGlyph(legendX, legendTextY, "N")
      legendX + TextWidth("N") + UiDpiScaleX(5)
      FrontColor(RGB(112, 42, 42))
      DrawText(legendX, legendTextY, "normal")
    EndIf
    FrontColor(RGB(0, 0, 0))
    tick = firstHour
    While tick <= endTime
      x = left + ((tick - startTime) * xScale)
      If x >= left And x <= right
        If graphWindowSeconds <= 86400 Or Val(FormatDate("%hh", tick)) % 4 = 0
          label$ = FormatDate("%hh", tick)
          If FormatDate("%hh", tick) = "00"
            FrontColor(graphTextColor)
          Else
            FrontColor(graphSubtleTextColor)
          EndIf
          DrawText(x - (TextWidth(label$) / 2), bottom + UiDpiScaleY(6), label$)
        EndIf
      EndIf
      tick = AddDate(tick, #PB_Date_Hour, 1)
    Wend
    DrawingMode(#PB_2DDrawing_Default)
    ; Draw PC power-event markers before the battery line so the line remains
    ; visible over the marker.
    i = 0
    While i < gBatteryEventCount
      If gBatteryEvents(i)\Timestamp >= startTime And gBatteryEvents(i)\Timestamp <= endTime
        eventX = left + ((gBatteryEvents(i)\Timestamp - startTime) * xScale)
        FrontColor(RGB(190, 35, 35))
        LineXY(eventX, top, eventX, bottom)
        i + 1
      Else
        i + 1
      EndIf
    Wend
    ; Draw color-change markers as one-pixel raster lines behind the battery
    ; stroke. This keeps them visible without making the graph line look fat.
    If gBatteryGraphCount > 1
      previousSegmentKind = -1
      lastMarkerX = -99999
      lastMarkerColor = -1
      For i = 1 To gBatteryGraphCount - 1
        If BatteryGraphSegmentVisible(i, startTime, endTime) = #False
          Continue
        EndIf
        segmentStart = gBatteryGraph(i - 1)\Timestamp
        segmentEnd = gBatteryGraph(i)\Timestamp
        flatSegment = BatteryGraphOfflineGap(gBatteryGraph(i - 1)\Timestamp, gBatteryGraph(i)\Timestamp)
        If flatSegment
          segmentKind = 2
          markerColor = RGB(245, 132, 0)
        ElseIf gBatteryGraph(i - 1)\EnergySaverOn Or gBatteryGraph(i)\EnergySaverOn
          segmentKind = 1
          markerColor = RGB(0, 140, 72)
        Else
          segmentKind = 0
          markerColor = RGB(0, 96, 190)
        EndIf
        If previousSegmentKind >= 0 And segmentKind <> previousSegmentKind
          transitionTime = segmentStart
          If transitionTime < startTime : transitionTime = startTime : EndIf
          If transitionTime > endTime : transitionTime = endTime : EndIf
          x = Round(left + ((transitionTime - startTime) * xScale), #PB_Round_Nearest)
          If x >= left And x <= right And (markerColor <> lastMarkerColor Or Abs(x - lastMarkerX) > UiDpiScaleX(6))
            FrontColor(markerColor)
            LineXY(x, top + UiDpiScaleY(1), x, bottom - UiDpiScaleY(1))
            lastMarkerX = x
            lastMarkerColor = markerColor
          EndIf
        EndIf
        If flatSegment = #False And gBatteryGraph(i - 1)\EnergySaverOn <> gBatteryGraph(i)\EnergySaverOn And segmentEnd >= startTime And segmentEnd <= endTime And (i + 1 >= gBatteryGraphCount Or BatteryGraphOfflineGap(gBatteryGraph(i)\Timestamp, gBatteryGraph(i + 1)\Timestamp) = #False)
          x = Round(left + ((segmentEnd - startTime) * xScale), #PB_Round_Nearest)
          If gBatteryGraph(i)\EnergySaverOn
            markerColor = RGB(0, 140, 72)
            shortLabel$ = "E"
          Else
            markerColor = RGB(0, 96, 190)
            shortLabel$ = "N"
          EndIf
          If x >= left And x <= right And (markerColor <> lastMarkerColor Or Abs(x - lastMarkerX) > UiDpiScaleX(6))
            FrontColor(markerColor)
            LineXY(x, top + UiDpiScaleY(1), x, bottom - UiDpiScaleY(1))
            lastMarkerX = x
            lastMarkerColor = markerColor
          EndIf
        EndIf
        previousSegmentKind = segmentKind
      Next
    EndIf
    StopDrawing()
  EndIf
  If gBatteryGraphCount > 1
    If StartVectorDrawing(ImageVectorOutput(buffer))
      For i = 1 To gBatteryGraphCount - 1
        If BatteryGraphSegmentVisible(i, startTime, endTime) = #False
          Continue
        EndIf
        segmentStart = gBatteryGraph(i - 1)\Timestamp
        segmentEnd = gBatteryGraph(i)\Timestamp
        drawStart = segmentStart
        If drawStart < startTime : drawStart = startTime : EndIf
        drawEnd = segmentEnd
        If drawEnd > endTime : drawEnd = endTime : EndIf
        If drawEnd < drawStart
          Continue
        EndIf
        pathX1 = left + ((drawStart - startTime) * xScale)
        pathX2 = left + ((drawEnd - startTime) * xScale)
        ; Orange means the app had no continuous measurements. Hold the last
        ; known percent flat, then jump at the next observed sample instead of
        ; inventing a charge/discharge slope while the PC was off.
        flatSegment = BatteryGraphOfflineGap(gBatteryGraph(i - 1)\Timestamp, gBatteryGraph(i)\Timestamp)
        If flatSegment
          percent = gBatteryGraph(i - 1)\Percent
          If percent < minPercent : percent = minPercent : EndIf
          If percent > maxPercent : percent = maxPercent : EndIf
          pathY1 = plotBottom - (plotHeight * (percent - minPercent) / span)
          pathY2 = pathY1
          segmentKind = 2
          VectorSourceColor(RGBA(245, 132, 0, 255))
        Else
          percent = BatteryGraphSegmentPercentAt(i, drawStart)
          If percent < minPercent : percent = minPercent : EndIf
          If percent > maxPercent : percent = maxPercent : EndIf
          pathY1 = plotBottom - (plotHeight * (percent - minPercent) / span)
          percent = BatteryGraphSegmentPercentAt(i, drawEnd)
          If percent < minPercent : percent = minPercent : EndIf
          If percent > maxPercent : percent = maxPercent : EndIf
          pathY2 = plotBottom - (plotHeight * (percent - minPercent) / span)
          If gBatteryGraph(i - 1)\EnergySaverOn Or gBatteryGraph(i)\EnergySaverOn
            segmentKind = 1
            VectorSourceColor(RGBA(0, 140, 72, 255))
          Else
            segmentKind = 0
            VectorSourceColor(RGBA(0, 96, 190, 255))
          EndIf
        EndIf
        MovePathCursor(pathX1, pathY1)
        AddPathLine(pathX2, pathY2)
        If flatSegment And segmentEnd >= startTime And segmentEnd <= endTime
          percent = gBatteryGraph(i)\Percent
          If percent < minPercent : percent = minPercent : EndIf
          If percent > maxPercent : percent = maxPercent : EndIf
          pathYJump = plotBottom - (plotHeight * (percent - minPercent) / span)
          AddPathLine(pathX2, pathYJump)
        EndIf
        StrokePath(2.4 * UiDpiStrokeScale(), #PB_Path_RoundEnd | #PB_Path_RoundCorner)
        previousSegmentKind = segmentKind
        visibleCount + 1
      Next
      StopVectorDrawing()
    EndIf
  EndIf
  If visibleCount = 0 And gBatteryGraphCount > 0
    If StartDrawing(ImageOutput(buffer))
      DrawingMode(#PB_2DDrawing_Default)
      For i = 0 To gBatteryGraphCount - 1
        If gBatteryGraph(i)\Timestamp >= startTime And gBatteryGraph(i)\Timestamp <= endTime
          x = Round(left + ((gBatteryGraph(i)\Timestamp - startTime) * xScale), #PB_Round_Nearest)
          percent = gBatteryGraph(i)\Percent
          If percent < minPercent : percent = minPercent : EndIf
          If percent > maxPercent : percent = maxPercent : EndIf
          y1 = Round(plotBottom - (plotHeight * (percent - minPercent) / span), #PB_Round_Nearest)
          If gBatteryGraph(i)\EnergySaverOn
            Circle(x, y1, UiDpiScaleX(2), RGB(0, 140, 72))
          Else
            Circle(x, y1, UiDpiScaleX(2), RGB(0, 96, 190))
          EndIf
          visiblePointCount + 1
        EndIf
      Next
      StopDrawing()
    EndIf
  EndIf
  If visibleCount > 0
    If StartDrawing(ImageOutput(buffer))
      FrontColor(graphAxisColor)
      Box(left, top, right - left + 1, 1, graphAxisColor)
      Box(left, top, 1, bottom - top + 1, graphAxisColor)
      Box(right, top, 1, bottom - top + 1, graphAxisColor)
      Box(left, bottom, right - left + 1, 1, graphAxisColor)
      StopDrawing()
    EndIf
  EndIf
  If gSettings\BatteryGraphShowMarkers
    If StartDrawing(ImageOutput(buffer))
    If gFontUi : DrawingFont(FontID(gFontUi)) : EndIf
    ; Marker letters are drawn last as white text over a black offset shadow so
    ; the battery line, grid, and marker strokes never cut through identifiers.
    labelColumnCount = 0
    For occupiedIndex = 0 To 127
      labelColumnX(occupiedIndex) = 0
      labelColumnNextSlot(occupiedIndex) = 0
    Next
    DrawingMode(#PB_2DDrawing_Transparent)
    If gBatteryGraphCount > 1
      previousSegmentKind = -1
      lastMarkerX = -99999
      lastMarkerColor = -1
      For i = 1 To gBatteryGraphCount - 1
        If BatteryGraphSegmentVisible(i, startTime, endTime) = #False
          Continue
        EndIf
        segmentStart = gBatteryGraph(i - 1)\Timestamp
        segmentEnd = gBatteryGraph(i)\Timestamp
        flatSegment = BatteryGraphOfflineGap(gBatteryGraph(i - 1)\Timestamp, gBatteryGraph(i)\Timestamp)
        If flatSegment
          segmentKind = 2
          markerColor = RGB(176, 78, 0)
        ElseIf gBatteryGraph(i - 1)\EnergySaverOn Or gBatteryGraph(i)\EnergySaverOn
          segmentKind = 1
          markerColor = RGB(0, 78, 42)
        Else
          segmentKind = 0
          markerColor = RGB(0, 55, 125)
        EndIf
        If previousSegmentKind >= 0 And segmentKind = 2 And segmentKind <> previousSegmentKind
          transitionTime = segmentStart
          If transitionTime < startTime : transitionTime = startTime : EndIf
          If transitionTime > endTime : transitionTime = endTime : EndIf
          x = Round(left + ((transitionTime - startTime) * xScale), #PB_Round_Nearest)
          If x >= left And x <= right And (markerColor <> lastMarkerColor Or Abs(x - lastMarkerX) > UiDpiScaleX(6))
            FrontColor(markerColor)
            DrawStackedBatteryMarkerLabel(x, "0")
            If BatteryIntervalHasSleepHibernateBreak(segmentStart, segmentEnd) And BatteryIntervalHasSleepHibernateMarkerNearX(segmentStart, segmentEnd, x, startTime, left, xScale, UiDpiScaleX(10)) = #False
              FrontColor(RGB(82, 12, 12))
              DrawStackedBatteryMarkerLabel(x, "Z")
            EndIf
            lastMarkerX = x
            lastMarkerColor = markerColor
          EndIf
        EndIf
        previousSegmentKind = segmentKind
      Next
    EndIf
    i = 0
    While i < gBatteryEventCount
      If gBatteryEvents(i)\Timestamp >= startTime And gBatteryEvents(i)\Timestamp <= endTime
        eventX = left + ((gBatteryEvents(i)\Timestamp - startTime) * xScale)
        shortLabel$ = BatteryEventShortName(gBatteryEvents(i)\Name)
        If BatteryEventIsSleepHibernate(gBatteryEvents(i)\Name)
          shortLabel$ = "H"
        EndIf
        FrontColor(RGB(82, 12, 12))
        DrawStackedBatteryMarkerLabel(eventX, shortLabel$)
      EndIf
      i + 1
    Wend
    If gBatteryGraphCount > 1
      previousSegmentKind = -1
      lastMarkerX = -99999
      lastMarkerColor = -1
      For i = 1 To gBatteryGraphCount - 1
        If BatteryGraphSegmentVisible(i, startTime, endTime) = #False
          Continue
        EndIf
        segmentStart = gBatteryGraph(i - 1)\Timestamp
        segmentEnd = gBatteryGraph(i)\Timestamp
        flatSegment = BatteryGraphOfflineGap(gBatteryGraph(i - 1)\Timestamp, gBatteryGraph(i)\Timestamp)
        If flatSegment
          segmentKind = 2
          markerColor = RGB(176, 78, 0)
        ElseIf gBatteryGraph(i - 1)\EnergySaverOn Or gBatteryGraph(i)\EnergySaverOn
          segmentKind = 1
          markerColor = RGB(0, 78, 42)
        Else
          segmentKind = 0
          markerColor = RGB(0, 55, 125)
        EndIf
        If previousSegmentKind >= 0 And segmentKind <> previousSegmentKind
          transitionTime = segmentStart
          If transitionTime < startTime : transitionTime = startTime : EndIf
          If transitionTime > endTime : transitionTime = endTime : EndIf
          x = Round(left + ((transitionTime - startTime) * xScale), #PB_Round_Nearest)
          If x >= left And x <= right And (markerColor <> lastMarkerColor Or Abs(x - lastMarkerX) > UiDpiScaleX(6))
            If segmentKind = 2
              ; Offline-start markers are drawn in an earlier pass so real
              ; events on the same line stack under the 0 marker.
            Else
              If previousSegmentKind = 2
                FrontColor(RGB(176, 78, 0))
                DrawStackedBatteryMarkerLabel(x, "1")
              EndIf
              If segmentKind = 1
                shortLabel$ = "E"
              Else
                shortLabel$ = "N"
              EndIf
              FrontColor(markerColor)
              DrawStackedBatteryMarkerLabel(x, shortLabel$)
            EndIf
            lastMarkerX = x
            lastMarkerColor = markerColor
          EndIf
        EndIf
        If flatSegment = #False And gBatteryGraph(i - 1)\EnergySaverOn <> gBatteryGraph(i)\EnergySaverOn And segmentEnd >= startTime And segmentEnd <= endTime And (i + 1 >= gBatteryGraphCount Or BatteryGraphOfflineGap(gBatteryGraph(i)\Timestamp, gBatteryGraph(i + 1)\Timestamp) = #False)
          x = Round(left + ((segmentEnd - startTime) * xScale), #PB_Round_Nearest)
          If gBatteryGraph(i)\EnergySaverOn
            markerColor = RGB(0, 78, 42)
            shortLabel$ = "E"
          Else
            markerColor = RGB(0, 55, 125)
            shortLabel$ = "N"
          EndIf
          If x >= left And x <= right And (markerColor <> lastMarkerColor Or Abs(x - lastMarkerX) > UiDpiScaleX(6))
            FrontColor(markerColor)
            DrawStackedBatteryMarkerLabel(x, shortLabel$)
            lastMarkerX = x
            lastMarkerColor = markerColor
          EndIf
        EndIf
        previousSegmentKind = segmentKind
      Next
    EndIf
      StopDrawing()
    EndIf
  EndIf
  If gBatteryGraphCount = 0 Or (visibleCount = 0 And visiblePointCount = 0)
    If StartDrawing(ImageOutput(buffer))
      If gFontUi : DrawingFont(FontID(gFontUi)) : EndIf
      DrawingMode(#PB_2DDrawing_Transparent)
      FrontColor(graphSubtleTextColor)
      DrawText(left + UiDpiScaleX(12), top + UiDpiScaleY(46), "Waiting for battery samples")
      StopDrawing()
    EndIf
  EndIf
  If StartDrawing(CanvasOutput(#GadgetBatteryGraph))
    DrawImage(ImageID(buffer), 0, 0)
    StopDrawing()
  EndIf
  FreeImage(buffer)
EndProcedure
