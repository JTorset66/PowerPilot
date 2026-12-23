; Main window layout. All page dimensions are unzoomed logical pixels.
; PureBasic /DPIAWARE converts logical units to device pixels once.
#TabMargin = 22
#TabSectionGap = 10
#TabSectionPadY = 9
#TabMaxWidth = 960
#TabDataMaxWidth = 1360
#TabMinContentWidth = 408
#TabColumnGap = 32
#TabCompactGap = 24

; The minimum width of a whole page includes its widest control row.
; Individual sections can fit side by side well before two whole pages fit.
; Use the viewport after zoom, margins and scrollbars, including on Restore.
Procedure.i TabColumnWidth(w.i, minimum.i)
  Protected gap.i = w - 2*minimum
  If gap < #TabCompactGap : ProcedureReturn w : EndIf
  If gap > #TabColumnGap : gap = #TabColumnGap : EndIf
  ProcedureReturn (w-gap)/2
EndProcedure

Global gCreatingTab.i, gTabNumber.i, gTabPart.i
Global gTabMeasuring.i, gTabLeft.i = #TabMargin, gTabTop.i = #TabMargin
Global NewMap gTabParts.i()

; Controls are built once, then moved in place. Stable anonymous handles
; preserve text, focus, selection and scroll state on every reflow.
Procedure.i TabPart(created.i = 0)
  Protected key$ = Str(gTabNumber) + "/" + Str(gTabPart)
  gTabPart + 1
  If gCreatingTab : gTabParts(key$) = created : EndIf
  ProcedureReturn gTabParts(key$)
EndProcedure

Procedure TabPosition(id.i, x.i, y.i, w.i, h.i)
  If gTabMeasuring : ProcedureReturn : EndIf
  Protected left.i = UiScaleInt(x + gTabLeft), top.i = UiScaleInt(y + gTabTop)
  Protected width.i = UiScaleInt(w), height.i = UiScaleInt(h)
  If GadgetX(id) <> left Or GadgetY(id) <> top Or GadgetWidth(id) <> width Or GadgetHeight(id) <> height
    ResizeGadget(id, left, top, width, height)
  EndIf
EndProcedure

Procedure.i TabText(id.i, x.i, y.i, w.i, h.i, value$ = "", bold.i = #False)
  Protected anonymous.i = Bool(id = #PB_Any)
  If gCreatingTab
    If anonymous
      id = TextGadget(#PB_Any, 0, 0, 1, 1, value$)
    Else
      TextGadget(id, 0, 0, 1, 1, value$)
    EndIf
    If bold : UseBoldFont(id) : EndIf
  EndIf
  If anonymous : id = TabPart(id) : EndIf
  TabPosition(id, x, y, w, h)
  ProcedureReturn id
EndProcedure

Procedure.i TabSection(x.i, y.i, w.i, title$)
  Protected id.i = TabText(#PB_Any, x, y, w, 22, title$, #True)
  If gCreatingTab
    AddElement(gThemeFrames())
    gThemeFrames()\Gadget = id
    gThemeFrames()\Page = gTabNumber + 1
    gTabSurfaces(gTabNumber+1)\Host = GetParent_(GadgetID(id))
  EndIf
  ProcedureReturn id
EndProcedure

Procedure TabCheck(id.i, x.i, y.i, w.i, text$)
  If gCreatingTab : CheckBoxGadget(id, 0, 0, 1, 1, text$) : EndIf
  TabPosition(id, x, y, w, 28)
EndProcedure

Procedure TabButton(id.i, x.i, y.i, w.i, text$)
  If gCreatingTab : ButtonGadget(id, 0, 0, 1, 1, text$) : EndIf
  TabPosition(id, x, y, w, 32)
EndProcedure

Import "comctl32.lib"
  SetWindowSubclass.i(hwnd.i, callback.i, subclassId.i, refData.i)
  RemoveWindowSubclass.i(hwnd.i, callback.i, subclassId.i)
  DefSubclassProc.i(hwnd.i, message.i, wParam.i, lParam.i)
EndImport

; A closed Windows combo can change its selection before the gadget event
; reaches HandleAction. Give its scrollable page the original wheel message.
Procedure.i TabComboCallback(hwnd.i, message.i, wParam.i, lParam.i, subclassId.i, refData.i)
  Select message
    Case #WM_MOUSEWHEEL, #WM_MOUSEHWHEEL
      If Not SendMessage_(hwnd, #CB_GETDROPPEDSTATE, 0, 0)
        ; The immediate parent is PureBasic's inner scroll area window.
        ProcedureReturn SendMessage_(GetParent_(hwnd), message, wParam, lParam)
      EndIf
    Case #WM_KEYDOWN
      ; Require opening the list first. F4 and Alt+Down still open it.
      Select wParam
        Case #VK_UP, #VK_DOWN, #VK_LEFT, #VK_RIGHT, #VK_HOME, #VK_END, #VK_PRIOR, #VK_NEXT
          If Not SendMessage_(hwnd, #CB_GETDROPPEDSTATE, 0, 0) And GetKeyState_(#VK_MENU) >= 0
            ProcedureReturn 0
          EndIf
      EndSelect
    Case #WM_CHAR
      If wParam >= 32 And Not SendMessage_(hwnd, #CB_GETDROPPEDSTATE, 0, 0)
        If wParam = #VK_SPACE : SendMessage_(hwnd, #CB_SHOWDROPDOWN, #True, 0) : EndIf
        ProcedureReturn 0
      EndIf
    Case #WM_NCDESTROY
      RemoveWindowSubclass(hwnd, @TabComboCallback(), subclassId)
  EndSelect
  ProcedureReturn DefSubclassProc(hwnd, message, wParam, lParam)
EndProcedure

Procedure TabCombo(id.i, x.i, y.i, w.i)
  If gCreatingTab
    ComboBoxGadget(id, 0, 0, 100, 28)
    SetWindowSubclass(GadgetID(id), @TabComboCallback(), 1, 0)
  EndIf
  TabPosition(id, x, y, w, 28)
EndProcedure

Procedure TabSpin(id.i, x.i, y.i, w.i, low.i, high.i)
  If gCreatingTab : SpinGadget(id, 0, 0, 80, 28, low, high, #PB_Spin_Numeric) : EndIf
  TabPosition(id, x, y, w, 28)
EndProcedure

Procedure TabReading(label$, id.i, x.i, y.i, w.i, labelWidth.i, bold.i = #False, valueHeight.i = 22)
  TabText(#PB_Any, x, y, labelWidth-8, 22, label$)
  TabText(id, x+labelWidth, y, w-labelWidth, valueHeight, "", bold)
EndProcedure

Procedure.i LayoutOverview(w.i, h.i)
  Protected half.i = TabColumnWidth(w,340), right.i = w-half, y.i, row.i
  Protected controls.i = ClampInt(half,340,408), zoomX.i = ClampInt(controls-164,176,220)
  Protected keepX.i = controls*43/100, tipsX.i = controls*76/100
  Protected statusLabel.i, valueH.i = 22, extra.i, infoH.i = 124
  ; Put appearance and screen saver controls within reach even on small displays.
  gFrameStartup = TabSection(0, 0, w, "Preferences")
  TabText(#PB_Any, 0, 44, 56, 24, "Theme")
  TabCombo(#GadgetThemeMode, 60, 40, zoomX-76)
  TabText(#PB_Any, zoomX, 44, 52, 24, "Zoom")
  TabCombo(#GadgetZoom, zoomX+60, 40, ClampInt(controls-zoomX-60,104,112))
  row = 40
  If right = 0 : row = 80 : EndIf
  TabCheck(#GadgetAutoStart, right, row, keepX, "Start with Windows")
  TabCheck(#GadgetKeepSettings, right+keepX, row, tipsX-keepX, "Keep settings")
  TabCheck(#GadgetShowToolTips, right+tipsX, row, controls-tipsX, "Show tips")
  y = row+40
  TabCheck(#GadgetBlankScreen, 0, y, controls-192, "Screen saver mode")
  TabButton(#GadgetScreenSaverSettings, controls-184, y-2, 184, "Screen saver settings...")
  If right = 0 : y + 40 : EndIf
  gIntroOverview = TabText(#PB_Any, right, y-2, half, 42, "Use any Windows screen saver. PowerPilot plans keep the display powered until sleep.")
  y + 68
  gFrameState = TabSection(0, y, w, "Current status")
  half = TabColumnWidth(w,280) : right = w-half
  statusLabel = ClampInt(half-232,112,128)
  If half < 340 : valueH = 44 : extra = 20 : EndIf
  y + 40
  TabReading("Active plan", #GadgetActivePlan, 0, y, half, statusLabel, #True)
  TabReading("Battery", #GadgetOverviewBatteryState, 0, y+32, half, statusLabel, #True, valueH)
  If right = 0 : y + 64 : EndIf
  TabReading("Windows mode", #GadgetPowerSource, right, y, half, statusLabel, #True)
  TabReading("Energy saver", #GadgetOverviewSaverState, right, y+32, half, statusLabel, #True, valueH)
  y + extra
  TabText(#PB_Any, 0, y+64, statusLabel-8, 24, "Latest action")
  TabText(#GadgetLastAction, statusLabel, y+64, w-statusLabel, 44)
  y + 136
  If half < 400 : infoH = 164 : EndIf
  gFrameOverviewBattery = TabSection(0, y, half, "Battery runtime")
  TabText(#GadgetOverviewRuntime, 0, y+40, half, infoH)
  If right = 0 : y + infoH+68 : EndIf
  gFrameProcessor = TabSection(right, y, half, "Hardware")
  TabText(#GadgetCpuInfo, right, y+40, half, 80, "Reading CPU...")
  TabText(#GadgetGpuInfo, right, y+120, half, infoH-80, "Reading GPU...")
  y + infoH+68
  TabSection(0, y, half, "Display")
  TabText(#GadgetOverviewDisplay, 0, y+40, half, 80)
  If right = 0 : y + 148 : EndIf
  TabSection(right, y, half, "PowerPilot activity")
  TabText(#GadgetOverviewPowerPilot, right, y+40, half, 80)
  ProcedureReturn y+120
EndProcedure

Procedure.i LayoutPlans(w.i, h.i)
  Protected label.i = 116, gap.i = 16, field.i, ac.i, dc.i
  Protected y.i = 0, rows.i = 112
  If w < 600 : label = 112 : gap = 8 : EndIf
  field = (w-label-gap)/2
  ac = label : dc = ac+field+gap
  gFrameManagedPlans = TabSection(0, 0, w, "PowerPilot plans")
  gIntroPlans = TabText(#PB_Any, 0, 44, w-208, 44, "Follow Windows power mode with PowerPilot plans.")
  TabCheck(#GadgetUsePowerPilotPlans, w-196, 40, 196, "Use PowerPilot plans")
  If gCreatingTab
    CanvasGadget(#GadgetPlanFollowBusy, 0, 0, 20, 20)
    HideGadget(#GadgetPlanFollowBusy, #True)
  EndIf
  y = 56
  TabText(#GadgetPlanListHeaderPlan, 4, y+40, 168, 22, "Plan", #True)
  TabText(#GadgetPlanListHeaderInstalled, 176, y+40, 88, 22, "Installed", #True)
  TabText(#GadgetPlanListHeaderPurpose, 264, y+40, w-264, 22, "Purpose", #True)
  If gCreatingTab
    ListIconGadget(#GadgetPlanList, 0, 0, 400, 100, "Plan", 176, #PB_ListIcon_FullRowSelect | #PB_ListIcon_AlwaysShowSelection)
    AddGadgetColumn(#GadgetPlanList, 1, "Installed", 88)
    AddGadgetColumn(#GadgetPlanList, 2, "Purpose", 360)
    HidePlanListNativeHeader()
    StringGadget(#GadgetPlanSummary, 0, 0, 100, 28, "")
  EndIf
  TabPosition(#GadgetPlanList, 0, y+68, w, rows)
  y + rows+96
  gFramePlanSettings = TabSection(0, y, w, "Plan tuning")
  TabText(#GadgetPlanLabelNote, 0, y+44, label-8, 24, "Note")
  TabPosition(#GadgetPlanSummary, label, y+40, w-label, 28)
  TabText(#GadgetPlanHeaderAc, ac, y+84, field, 24, "Plugged in", #True)
  TabText(#GadgetPlanHeaderDc, dc, y+84, field, 24, "Battery", #True)
  y + 116
  TabText(#GadgetPlanLabelEnergy, 0, y+4, label-8, 24, "Energy")
  TabSpin(#GadgetPlanAcEpp, ac, y, field, 0, 100)
  TabSpin(#GadgetPlanDcEpp, dc, y, field, 0, 100)
  TabText(#GadgetPlanLabelBoost, 0, y+44, label-8, 24, "CPU boost")
  TabCombo(#GadgetPlanAcBoost, ac, y+40, field)
  TabCombo(#GadgetPlanDcBoost, dc, y+40, field)
  TabText(#GadgetPlanLabelMaxCpu, 0, y+84, label-8, 24, "Max CPU (%)")
  TabSpin(#GadgetPlanAcState, ac, y+80, field, 1, 100)
  TabSpin(#GadgetPlanDcState, dc, y+80, field, 1, 100)
  TabText(#GadgetPlanLabelFreq, 0, y+124, label-8, 24, "CPU cap (MHz)")
  TabSpin(#GadgetPlanAcFreq, ac, y+120, field, 0, 6000)
  TabSpin(#GadgetPlanDcFreq, dc, y+120, field, 0, 6000)
  TabText(#GadgetPlanLabelCooling, 0, y+164, label-8, 24, "Cooling")
  TabCombo(#GadgetPlanAcCooling, ac, y+160, field)
  TabCombo(#GadgetPlanDcCooling, dc, y+160, field)
  TabButton(#GadgetPlanReset, w-252, y+212, 124, "Defaults")
  TabButton(#GadgetPlanSave, w-120, y+212, 120, "Save plan")
  ProcedureReturn y+244
EndProcedure

Procedure.i LayoutSaver(w.i, h.i)
  Protected half.i = TabColumnWidth(w,280), right.i = w-half, y.i, col.i
  Protected fieldX.i = ClampInt(half-184,108,140), columns.i = 1
  gFrameEnergySaver = TabSection(0, 0, half, "Energy saver")
  TabText(#GadgetEnergySaverSectionLabel, 0, 40, half, 24, "Windows policy", #True)
  TabText(#GadgetEnergySaverModeLabel, 0, 76, fieldX-8, 22, "Mode")
  TabCombo(#GadgetEnergySaverMode, fieldX, 72, half-fieldX)
  TabText(#GadgetEnergySaverThresholdLabel, 0, 116, fieldX-8, 22, "Turn on at")
  TabSpin(#GadgetEnergySaverThreshold, fieldX, 112, 88, 0, 100)
  TabText(#GadgetEnergySaverThresholdPercent, fieldX+96, 116, 28, 22, "%")
  TabCheck(#GadgetEnergySaverBrightnessEnabled, 0, 152, fieldX-8, "Brightness")
  TabSpin(#GadgetEnergySaverBrightness, fieldX, 152, 88, 0, 100)
  TabText(#GadgetEnergySaverBrightnessPercent, fieldX+96, 156, 28, 22, "%")
  If right = 0 : y = 208 : EndIf
  TabSection(right, y, half, "Runtime saver")
  TabText(#PB_Any, right, y+40, half, 24, "While PowerPilot is running", #True)
  TabCheck(#GadgetThrottleMaintenance, right, y+72, half, "Throttle background processes")
  TabCheck(#GadgetDeepIdleSaver, right, y+112, half, "Deep idle saver")
  TabCheck(#GadgetRestoreNormalPlanOnExit, right, y+152, half, "Restore normal plan on exit")
  y + 208
  gFrameLowBatteryGuard = TabSection(0, y, w, "Low battery guard")
  TabText(#GadgetBatteryGuardSectionLabel, 0, y+44, w-212, 24, "Windows thresholds", #True)
  TabCheck(#GadgetBatteryFollowWindowsLevels, w-204, y+40, 204, "Follow Windows levels")
  y + 84
  If w >= 680 : columns = 3 : ElseIf w >= 448 : columns = 2 : EndIf
  col = (w+16)/columns-16
  TabText(#GadgetBatteryLowWarningLabel, 0, y+4, 104, 24, "Low warning")
  TabSpin(#GadgetBatteryLowWarningPercent, 112, y, 72, 1, 100)
  TabText(#GadgetBatteryLowWarningPercentLabel, 192, y+4, 24, 22, "%")
  TabText(#GadgetBatteryLowActionLabel, 0, y+40, col, 24, "Low action")
  TabCombo(#GadgetBatteryLowAction, 0, y+68, col)
  right = col+16
  If columns = 1 : right = 0 : y + 120 : EndIf
  TabText(#GadgetBatteryCriticalLabel, right, y+4, 104, 24, "Critical")
  TabSpin(#GadgetBatteryCriticalPercent, right+112, y, 72, 1, 99)
  TabText(#GadgetBatteryCriticalPercentLabel, right+192, y+4, 24, 22, "%")
  TabText(#GadgetBatteryCriticalActionLabel, right, y+40, col, 24, "Critical action")
  TabCombo(#GadgetBatteryCriticalAction, right, y+68, col)
  If columns < 3 : right = 0 : y + 120 : Else : right + col+16 : EndIf
  TabText(#GadgetBatteryReserveLabel, right, y+4, 104, 24, "Reserve")
  TabSpin(#GadgetBatteryReservePercent, right+112, y, 72, 0, 100)
  TabText(#GadgetBatteryReservePercentLabel, right+192, y+4, 24, 22, "%")
  TabText(#GadgetBatteryReserveActionNote, right, y+40, col, 24, "Warning only")
  If columns = 2
    TabText(#GadgetBatteryReserveHelper, col+16, y+4, col, 84, "Reserve has no separate action. Windows uses the low and critical actions.")
    y + 116
  Else
    TabText(#GadgetBatteryReserveHelper, 0, y+108, w, 44, "Reserve has no separate action. Windows uses the low and critical actions.")
    y + 180
  EndIf
  TabSection(0, y, w, "Summary")
  TabText(#GadgetBatterySaverSummary, 0, y+40, w, 100)
  ProcedureReturn y+140
EndProcedure

Procedure TabNumber(label$, id.i, x.i, y.i, unit$, low.i, high.i, labelId.i = #PB_Any, unitId.i = #PB_Any)
  TabText(labelId, x, y+4, 128, 24, label$)
  TabSpin(id, x+136, y, 76, low, high)
  TabText(unitId, x+220, y+4, 44, 24, unit$)
EndProcedure

Procedure.i LayoutLog(w.i, h.i)
  Protected columns.i = 1, col.i, y.i, row.i, listH.i, extra.i
  If w >= 832 : columns = 3 : ElseIf w >= 560 : columns = 2 : EndIf
  col = (w+16)/columns
  gFrameBatterySettings = TabSection(0, 0, w, "Sampling and estimates")
  TabCheck(#GadgetBatteryLogEnabled, 0, 40, col-16, "Log samples")
  TabNumber("Log every", #GadgetBatteryLogMinutes, (1%columns)*col, 40+Int(1/columns)*40, "min", 1, 1440, #GadgetBatteryLogEveryLabel, #GadgetBatteryLogEveryUnit)
  TabNumber("Read every", #GadgetBatteryRefreshSeconds, (2%columns)*col, 40+Int(2/columns)*40, "sec", 5, 3600)
  TabNumber("Empty at", #GadgetBatteryMinPercent, (3%columns)*col, 40+Int(3/columns)*40, "%", 0, 99)
  TabNumber("Full at", #GadgetBatteryMaxPercent, (4%columns)*col, 40+Int(4/columns)*40, "%", 2, 100)
  row = 40+Int(5/columns)*40
  TabCheck(#GadgetBatteryLimiterEnabled, (5%columns)*col, row, 132, "Use charge limit")
  TabSpin(#GadgetBatteryLimiterMaxPercent, (5%columns)*col+136, row, 76, 2, 100)
  TabText(#GadgetBatteryLimiterPercentLabel, (5%columns)*col+220, row+4, 32, 24, "%")
  TabNumber("Average window", #GadgetBatterySmoothingMinutes, (6%columns)*col, 40+Int(6/columns)*40, "min", 5, 240)
  TabNumber("Startup drain", #GadgetBatteryStartupDrain, (7%columns)*col, 40+Int(7/columns)*40, "%/h", 1, 100)
  row = 40+Int(8/columns)*40
  TabButton(#GadgetBatteryStatsReset, w-112, row, 112, "Reset log")
  y = row+60
  TabSection(0, y, w, "Retained log")
  y + 40
  If w < 776 : extra = 44 : EndIf
  listH = h-y-44-extra
  If listH < 192 : listH = 192 : EndIf
  If gCreatingTab
    ListIconGadget(#GadgetBatteryLogPreview, 0, 0, 400, 200, "Timestamp", BatteryLogColumnWidth(0), #PB_ListIcon_FullRowSelect | #PB_ListIcon_MultiSelect | #LVS_OWNERDATA)
  EndIf
  TabPosition(#GadgetBatteryLogPreview, 0, y, w, listH)
  y + listH+12
  TabButton(#GadgetLogOldest, 0, y, 80, "Oldest")
  TabButton(#GadgetLogOlder, 88, y, 80, "Older")
  TabButton(#GadgetLogNewer, 176, y, 80, "Newer")
  TabButton(#GadgetLogLatest, 264, y, 80, "Latest")
  col = 360
  If extra : col = 0 : y + extra : EndIf
  TabText(#GadgetLogRange, col, y+6, w-col-224, 24, "No rows")
  TabButton(#GadgetBatteryLogCopyRow, w-212, y, 104, "Copy rows")
  TabButton(#GadgetBatteryLogCopyAll, w-100, y, 100, "Copy CSV")
  ProcedureReturn y+32
EndProcedure

; PureCanvas consumes wheel input. The battery graph has no scrolling of
; its own, so let the inner scroll area handle each original message once.
Procedure.i BatteryGraphCallback(hwnd.i, message.i, wParam.i, lParam.i, subclassId.i, refData.i)
  Select message
    Case #WM_MOUSEWHEEL, #WM_MOUSEHWHEEL
      ProcedureReturn SendMessage_(GetParent_(hwnd), message, wParam, lParam)
    Case #WM_NCDESTROY
      RemoveWindowSubclass(hwnd, @BatteryGraphCallback(), subclassId)
  EndSelect
  ProcedureReturn DefSubclassProc(hwnd, message, wParam, lParam)
EndProcedure

Procedure.i LayoutGraph(w.i, h.i)
  Protected half.i = TabColumnWidth(w,280), right.i = w-half, wide.i = Bool(right > 0)
  Protected y.i, chart.i, liveLabel.i = ClampInt(half-212,108,168), estimateLabel.i = ClampInt(half-216,96,128)
  gFrameBatteryStatus = TabSection(0, 0, half, "Live status")
  TabReading("Battery", #GadgetBatteryPercent, 0, 40, half, liveLabel, #True)
  TabReading("State", #GadgetBatteryConnection, 0, 68, half, liveLabel)
  TabReading("Remaining", #GadgetBatteryCapacity, 0, 96, half, liveLabel)
  TabReading("Battery draw", #GadgetBatteryRates, 0, 124, half, liveLabel)
  TabReading("Voltage", #GadgetBatteryVoltage, 0, 152, half, liveLabel)
  TabReading("App use", #GadgetPowerPilotDraw, 0, 180, half, liveLabel)
  TabText(#PB_Any, 0, 216, 64, 24, "Average")
  TabSpin(#GadgetPowerPilotAverageMinutes, 68, 212, 56, #PowerPilotUseAverageMinMinutes, #PowerPilotUseAverageMaxMinutes)
  TabText(#PB_Any, 132, 216, 32, 24, "min")
  TabText(#GadgetPowerPilotDrawAverage, 168, 216, half-168, 44)
  If gCreatingTab
    TextGadget(#GadgetBatteryCharging, 0, 0, 1, 1, "")
    HideGadget(#GadgetBatteryCharging, #True)
    CanvasGadget(#GadgetBatteryGraph, 0, 0, 400, 200)
    SetWindowSubclass(GadgetID(#GadgetBatteryGraph), @BatteryGraphCallback(), 1, 0)
  EndIf
  If Not wide : y = 288 : EndIf
  gFrameBatteryEstimate = TabSection(right, y, half, "Time estimates")
  TabReading("Average", #GadgetBatteryEstimate, right, y+40, half, estimateLabel)
  TabReading("Now", #GadgetBatteryInstantEstimate, right, y+68, half, estimateLabel)
  TabReading("Windows", #GadgetBatteryRuntime, right, y+96, half, estimateLabel)
  TabReading("Full run", #GadgetBatteryFullEstimate, right, y+124, half, estimateLabel)
  TabReading("Wear", #GadgetBatteryWear, right, y+152, half, estimateLabel)
  TabReading("As-new run", #GadgetBatteryNominalEstimate, right, y+180, half, estimateLabel)
  TabReading("Capacity", #GadgetBatteryMaxCapacity, right, y+208, half, estimateLabel)
  TabReading("Cycle count", #GadgetBatteryCycle, right, y+236, half, estimateLabel)
  y + 288
  gFrameBatteryGraph = TabSection(0, y, w, BatteryGraphWindowTitle())
  y + 40
  chart = h-y-44
  If chart < 264 : chart = 264 : EndIf
  TabPosition(#GadgetBatteryGraph, 0, y, w, chart)
  y + chart+12
  TabCheck(#GadgetBatteryGraphShowMarkers, 0, y, 156, "Markers")
  TabText(#PB_Any, w-200, y+4, 72, 24, "History")
  TabCombo(#GadgetBatteryGraphHours, w-120, y, 120)
  ProcedureReturn y+32
EndProcedure

Procedure.i LayoutStats(w.i, h.i)
  Protected half.i = TabColumnWidth(w,312), right.i = w-half, wide.i = Bool(right > 0)
  Protected y.i, col.i, columns.i = 3, optionsY.i, bottom.i
  TabSection(0, 0, half, "Latest event")
  TabText(#GadgetBatterySessionSummary, 0, 40, half, 88, "Waiting for battery events.")
  If Not wide : y = 156 : EndIf
  TabSection(right, y, half, "Sleep and shutdown loss")
  TabText(#GadgetBatteryOffLossSummary, right, y+40, half, 88, "No recorded loss.")
  y + 156
  TabSection(0, y, w, "Today")
  TabText(#GadgetBatteryDailySummary, 0, y+40, w, 112, "Waiting for battery samples.")
  y + 180
  TabSection(0, y, half, "Visible log columns")
  If half < 360 : columns = 2 : EndIf
  col = half/columns : optionsY = y+40
  TabCheck(#GadgetLogShowAverage, 0, optionsY, col, "Average time")
  TabCheck(#GadgetLogShowInstant, col, optionsY, col, "Now and rate")
  TabCheck(#GadgetLogShowWindows, (2%columns)*col, optionsY+Int(2/columns)*36, col, "Windows time")
  TabCheck(#GadgetLogShowConnected, (3%columns)*col, optionsY+Int(3/columns)*36, col, "Plugged in")
  TabCheck(#GadgetLogShowPower, (4%columns)*col, optionsY+Int(4/columns)*36, col, "Battery watts")
  TabCheck(#GadgetLogShowBrightness, (5%columns)*col, optionsY+Int(5/columns)*36, col, "Brightness")
  TabCheck(#GadgetLogShowScreen, (6%columns)*col, optionsY+Int(6/columns)*36, col, "Screen")
  TabCheck(#GadgetLogShowEvents, (7%columns)*col, optionsY+Int(7/columns)*36, col, "Markers")
  bottom = optionsY+Int(7/columns)*36+104
  TabText(#PB_Any, 0, bottom-60, half, 44, "Copy CSV always includes all columns.")
  TabButton(#GadgetSettingsExport, 0, bottom, 148, "Export settings")
  TabButton(#GadgetSettingsImport, 156, bottom, 148, "Import settings")
  If Not wide : y = bottom+60 : bottom = y+216 : EndIf
  TabSection(right, y, half, "Battery analysis")
  TabText(#GadgetBatteryAnalysisSummary, right, y+40, half, bottom-y-52, "Waiting for retained samples.")
  TabButton(#GadgetBatteryAnalysisRefresh, right, bottom, 156, "Refresh analysis")
  ProcedureReturn bottom+32
EndProcedure

Procedure.i LayoutPowerUse(w.i, h.i)
  Protected half.i = TabColumnWidth(w,296), right.i = w-half, wide.i = Bool(right > 0)
  Protected y.i, notesH.i = 164
  TabSection(0, y, half, "PowerPilot battery use")
  TabText(#GadgetPowerUseSummary, 0, y+40, half, 164, "Collecting the first minute of CPU samples.")
  If Not wide : y + 232 : EndIf
  TabSection(right, y, half, "Battery data source")
  TabText(#GadgetPowerUseStatus, right, y+40, half, 164, "Waiting for the first reading.")
  y + 232
  TabSection(0, y, half, "Reading the estimate")
  TabText(#GadgetPowerUseInterpretation, 0, y+40, half, 200, "App power draw estimates PowerPilot's own battery use. Full-to-empty cost expresses that use in seconds of runtime." + #CRLF$ + #CRLF$ + "A reading of 0.00 mW is normal while plugged in, while idle or when Windows does not report watts.")
  If Not wide : y + 268 : EndIf
  TabSection(right, y, half, "Checking idle drain")
  If half < 360 : notesH = 192 : EndIf
  TabText(#GadgetPowerUseIdleChecklist, right, y+40, half, notesH, "Compare log entries at the same brightness. If both plans use at least 1 W more than your best readings, check the display, Energy Saver and background activity." + #CRLF$ + #CRLF$ + "After a restart, wait for the computer to settle and run Compare on Battery test.")
  TabButton(#GadgetProcessHandlingButton, right, y+52+notesH, 144, "Processes")
  ProcedureReturn y+84+notesH
EndProcedure

Procedure.i LayoutTests(w.i, h.i)
  Protected half.i = TabColumnWidth(w,340), right.i = w-half, wide.i = Bool(right > 0)
  Protected y.i, shift.i, recordX.i, timingW.i, buttonW.i
  TabSection(0, 0, half, "Battery test")
  TabReading("Mode", #GadgetBatteryTestMode, 0, 40, half, 72)
  If half < 408
    TabReading("Phase", #GadgetBatteryTestPhase, 0, 68, half, 72)
    TabReading("Elapsed", #GadgetBatteryTestElapsed, 0, 96, half, 72)
    shift = 28
  Else
    TabReading("Phase", #GadgetBatteryTestPhase, 0, 68, half-160, 72)
    TabReading("Elapsed", #GadgetBatteryTestElapsed, half-152, 68, 152, 68)
  EndIf
  recordX = ClampInt(half/2+4,174,208)
  timingW = ClampInt(half-recordX-100,66,68)
  TabText(#GadgetBatteryCompareIdleLabel, 0, 108+shift, 52, 24, "Settle")
  TabSpin(#GadgetBatteryCompareIdleMinutes, 56, 104+shift, timingW, #BatteryCompareMinIdleMinutes, #BatteryCompareMaxIdleMinutes)
  TabText(#GadgetBatteryCompareIdleUnit, 64+timingW, 108+shift, 36, 24, "min")
  TabText(#GadgetBatteryCompareMeasureLabel, recordX, 108+shift, 52, 24, "Record")
  TabSpin(#GadgetBatteryCompareMeasureMinutes, recordX+56, 104+shift, timingW, #BatteryCompareMinMeasureMinutes, #BatteryCompareMaxMeasureMinutes)
  TabText(#GadgetBatteryCompareMeasureUnit, recordX+64+timingW, 108+shift, 36, 24, "min")
  buttonW = ClampInt((half-24)/4,79,95)
  TabButton(#GadgetBatteryTestStart, 0, 152+shift, buttonW-6, "Manual")
  TabButton(#GadgetBatteryCompareTest, buttonW+2, 152+shift, buttonW+6, "Compare")
  TabButton(#GadgetBatteryTestLenovo, buttonW*2+16, 152+shift, buttonW+16, "Calibration")
  TabButton(#GadgetBatteryTestEnd, buttonW*3+40, 152+shift, buttonW-16, "End")
  TabText(#PB_Any, 0, 200+shift, half, 64, "Unplug for Manual or Compare. Compare measures Windows and PowerPilot plans using the same timing.")
  If Not wide : y = 292 : EndIf
  TabSection(right, y, half, "Windows readings")
  TabReading("Battery", #GadgetBatteryTestPercent, right, y+40, half, 124)
  TabReading("Remaining", #GadgetBatteryTestRemaining, right, y+68, half, 124)
  TabReading("Watts", #GadgetBatteryTestWatts, right, y+96, half, 124)
  TabReading("Estimate", #GadgetBatteryTestEstimate, right, y+124, half, 124)
  TabText(#GadgetBatteryTestGuide, right, y+160, half, 104+shift)
  y + 292+shift
  TabSection(0, y, half, "Report and log")
  TabText(#PB_Any, 0, y+40, half, 60, "End freezes the summary. Open report shows the latest saved test.")
  TabButton(#GadgetBatteryTestOpenReport, 0, y+108, 132, "Open report")
  TabButton(#GadgetBatteryTestCopy, 140, y+108, 132, "Copy report")
  TabText(#GadgetBatteryTestSummary, 0, y+156, half, 156, "No test is running.")
  If Not wide : y + 340 : EndIf
  TabSection(right, y, half, "Calibration drain helper")
  TabText(#PB_Any, right, y+40, half, 64, "Auto adjusts CPU load to reach the target time during calibration. It stops when charging starts.")
  TabText(#PB_Any, right, y+116, 124, 24, "Target (minutes)")
  TabSpin(#GadgetBatteryLoadMinutes, right+132, y+112, 92, 15, 720)
  If gCreatingTab : SetGadgetState(#GadgetBatteryLoadMinutes, ClampInt(gSettings\BatteryCalibrationDrainMinutes, 15, 720)) : EndIf
  TabButton(#GadgetBatteryLoadAuto, right+240, y+110, ClampInt(half-240,100,112), "Auto")
  TabText(#GadgetBatteryLoadAutoStatus, right, y+156, half, 44, "Auto off")
  TabReading("Load", #GadgetBatteryLoadStatus, right, y+204, half, 68)
  TabCheck(#GadgetBatteryLoadTestMode, right, y+236, half, "Test mode")
  TabText(#GadgetBatteryLoadNote, right, y+272, half, 64, "Test mode records extra tuning data.")
  ProcedureReturn y+336
EndProcedure

Procedure.i LayoutAbout(w.i, h.i)
  Protected half.i = TabColumnWidth(w,308), right.i = w-half, wide.i = Bool(right > 0)
  Protected y.i, manualW.i, linkW.i
  TabSection(0, 0, w, #AppFullName$)
  TabText(#GadgetAboutPurpose, 0, 40, w, 48, "Manage power plans, review battery history and export a local CSV from the Windows notification area.")
  y = 116
  TabSection(0, y, half, "Windows power mode")
  TabText(#GadgetAboutOperation, 0, y+40, half, 128, "Best performance selects PowerPilot Maximum." + #CRLF$ + "Balanced selects PowerPilot Balanced." + #CRLF$ + "Best power efficiency selects PowerPilot Battery." + #CRLF$ + #CRLF$ + "Edit the plans here and choose the mode in Windows.")
  If Not wide : y + 196 : EndIf
  TabSection(right, y, half, "Logged data")
  TabText(#GadgetAboutData, right, y+40, half, 128, "The log includes battery levels, estimates, watts, charger status, screen state, brightness, Energy Saver, power events and PowerPilot activity.")
  y + 196
  TabSection(0, y, half, "Local data")
  TabText(#GadgetAboutVersion, 0, y+40, half, 124, "PowerPilot reads local power, battery, display and CPU data. It saves settings and history locally and updates its power plans. It sends no telemetry.")
  If Not wide : y + 192 : EndIf
  TabSection(right, y, half, "Files and license")
  TabText(#GadgetAboutLicense, right, y+40, half, 56, "Store developer and copyright holder: Dofta." + #CRLF$ + "Distributed under the MIT License.")
  manualW = ClampInt(half/3+8,112,128)
  linkW = ClampInt((half-manualW-16)/2,90,112)
  TabButton(#GadgetAboutOpenManual, right, y+112, manualW, "User manual")
  TabButton(#GadgetAboutOpenReadme, right+manualW+8, y+112, linkW, "Readme")
  TabButton(#GadgetAboutOpenLicense, right+manualW+linkW+16, y+112, linkW, "License")
  y + 192
  TabSection(0, y, w, "Measurement limits")
  TabText(#GadgetAboutBoundaries, 0, y+40, w, 92, "Power use estimates only PowerPilot's battery cost. It does not measure CPU package or display watts, fan power, temperature, Wi-Fi, storage, GPU load or other apps.")
  ProcedureReturn y+132
EndProcedure

Procedure.i LayoutTabContent(tab.i, w.i, h.i, create.i = #False)
  gTabNumber = tab : gTabPart = 0 : gCreatingTab = create
  If w < #TabMinContentWidth : w = #TabMinContentWidth : EndIf
  Select tab
    Case 0 : ProcedureReturn LayoutOverview(w, h)
    Case 1 : ProcedureReturn LayoutPlans(w, h)
    Case 2 : ProcedureReturn LayoutSaver(w, h)
    Case 3 : ProcedureReturn LayoutLog(w, h)
    Case 4 : ProcedureReturn LayoutGraph(w, h)
    Case 5 : ProcedureReturn LayoutStats(w, h)
    Case 6 : ProcedureReturn LayoutPowerUse(w, h)
    Case 7 : ProcedureReturn LayoutTests(w, h)
    Case 8 : ProcedureReturn LayoutAbout(w, h)
  EndSelect
EndProcedure

Procedure PopulateTabControls()
  Protected i.i
  For i = 1 To CountString(#TabZoomOptions$, "|")+1
    AddGadgetItem(#GadgetZoom, -1, StringField(#TabZoomOptions$, i, "|")+"%")
  Next
  AddGadgetColumn(#GadgetBatteryLogPreview, 1, "Battery %", BatteryLogColumnWidth(1))
  AddGadgetColumn(#GadgetBatteryLogPreview, 2, "Avg time", BatteryLogColumnWidth(2))
  AddGadgetColumn(#GadgetBatteryLogPreview, 3, "Instant time", BatteryLogColumnWidth(3))
  AddGadgetColumn(#GadgetBatteryLogPreview, 4, "Win time", BatteryLogColumnWidth(4))
  AddGadgetColumn(#GadgetBatteryLogPreview, 5, "Now rate", BatteryLogColumnWidth(5))
  AddGadgetColumn(#GadgetBatteryLogPreview, 6, "Plugged in", BatteryLogColumnWidth(6))
  AddGadgetColumn(#GadgetBatteryLogPreview, 7, "Batt W", BatteryLogColumnWidth(7))
  AddGadgetColumn(#GadgetBatteryLogPreview, 8, "Screen", BatteryLogColumnWidth(8))
  AddGadgetColumn(#GadgetBatteryLogPreview, 9, "Laptop %", BatteryLogColumnWidth(9))
  AddGadgetItem(#GadgetBatteryGraphHours, -1, "1 h")
  AddGadgetItem(#GadgetBatteryGraphHours, -1, "3 h")
  AddGadgetItem(#GadgetBatteryGraphHours, -1, "6 h")
  AddGadgetItem(#GadgetBatteryGraphHours, -1, "12 h")
  AddGadgetItem(#GadgetBatteryGraphHours, -1, "18 h")
  AddGadgetItem(#GadgetBatteryGraphHours, -1, "24 h")
  AddGadgetItem(#GadgetBatteryGraphHours, -1, "36 h")
  AddGadgetItem(#GadgetBatteryGraphHours, -1, "48 h")
  AddGadgetItem(#GadgetBatteryGraphHours, -1, "60 h")
  AddGadgetItem(#GadgetBatteryGraphHours, -1, "72 h")
  AddGadgetItem(#GadgetBatteryGraphHours, -1, "Max")
EndProcedure

Procedure SelectTabZoom()
  Protected i.i
  For i = 0 To CountGadgetItems(#GadgetZoom)-1
    If Val(GetGadgetItemText(#GadgetZoom, i)) = gSettings\TabZoom
      SetGadgetState(#GadgetZoom, i)
      Break
    EndIf
  Next
EndProcedure

; Work upwards from the last section. Both columns in a row share a
; baseline even if one of them contains fewer controls. Store device
; coordinates once so that repainting never needs to query child windows.
Procedure PositionTabFrames(page.i, w.i, used.i)
  Protected *surface.TabPageSurface = @gTabSurfaces(page)
  Protected title.i, rowY.i = -1, y.i, bottom.i, pad.i = 11
  If w < 752 : pad = 8 : EndIf
  *surface\Inset = UiDpiScaleX(pad)
  *surface\Bounds\left = UiDpiScaleX(gTabLeft-pad-8)
  *surface\Bounds\top = UiDpiScaleY(gTabTop-#TabSectionPadY-8)
  *surface\Bounds\right = UiDpiScaleX(gTabLeft+w+pad+8)
  *surface\Bounds\bottom = UiDpiScaleY(gTabTop+used+#TabSectionPadY+8)
  bottom = UiDpiScaleY(gTabTop+used+#TabSectionPadY)
  If LastElement(gThemeFrames())
    Repeat
      If gThemeFrames()\Page = page
        title = gThemeFrames()\Gadget
        y = DesktopScaledY(GadgetY(title)) - UiDpiScaleY(#TabSectionPadY)
        If rowY >= 0 And y < rowY : bottom = rowY - UiDpiScaleY(#TabSectionGap) : EndIf
        rowY = y
        With gThemeFrames()\Bounds
          \left = DesktopScaledX(GadgetX(title)) - *surface\Inset
          \top = y
          \right = DesktopScaledX(GadgetX(title)+GadgetWidth(title)) + *surface\Inset
          \bottom = bottom
        EndWith
      EndIf
    Until Not PreviousElement(gThemeFrames())
  EndIf
EndProcedure

; Reserve room for a vertical scrollbar only when the page needs one.
; A horizontal scrollbar is the last resort at extreme zoom or small sizes.
Procedure LayoutTabViewport(tab.i, width.i, height.i)
  Protected area.i, w.i, h.i, used.i, innerW.i, innerH.i, pass.i
  Protected available.i, limit.i = #TabMaxWidth
  Protected client.RECT
  Protected barW.i = DesktopUnscaledX(GetSystemMetrics_(#SM_CXVSCROLL))+2
  Protected barH.i = DesktopUnscaledY(GetSystemMetrics_(#SM_CYHSCROLL))+2
  If Not SelectElement(gThemePageContainers(), tab) : ProcedureReturn : EndIf
  area = gThemePageContainers()
  If GetClientRect_(GetParent_(GadgetID(area)), @client) And client\right > 0 And client\bottom > 0
    width = DesktopUnscaledX(client\right)
    height = DesktopUnscaledY(client\bottom)
  EndIf
  ResizeGadget(area, 0, 0, width, height)
  If tab = #TabPowerPilotLog Or tab = #TabBatteryGraph : limit = #TabDataMaxWidth : EndIf
  ; Measure without moving any controls. Apply one translation to the
  ; entire group, keeping the positions within each section unchanged.
  gTabMeasuring = #True
  For pass = 0 To 1
    available = Int((width-pass*barW)/gUiScale)
    w = available - #TabMargin*2
    ; Allow a little more space outside the frame on wide pages.
    If w > 752 : w - ClampInt(w-752,0,8) : EndIf
    If w > limit : w = limit : EndIf
    h = Int(height/gUiScale) - #TabMargin*2
    If w < #TabMinContentWidth
      w = #TabMinContentWidth
      h = Int((height-barH)/gUiScale) - #TabMargin*2
    EndIf
    used = LayoutTabContent(tab, w, h)
    If used <= h : Break : EndIf
  Next
  gTabMeasuring = #False
  gTabLeft = #TabMargin : gTabTop = #TabMargin
  If w+#TabMargin*2 < available : gTabLeft = (available-w)/2 : EndIf
  If used < h : gTabTop + (h-used)/2 : EndIf
  innerW = UiScaleInt(available)
  If w+#TabMargin*2 > available : innerW = UiScaleInt(w+#TabMargin*2) : EndIf
  innerH = UiScaleInt(used+#TabMargin*2)
  If used < h : innerH = UiScaleInt(h+#TabMargin*2) : EndIf
  SetGadgetAttribute(area, #PB_ScrollArea_InnerWidth, innerW)
  SetGadgetAttribute(area, #PB_ScrollArea_InnerHeight, innerH)
  LayoutTabContent(tab, w, h)
  PositionTabFrames(tab+1, w, used)
  If w+#TabMargin*2 <= available : SetGadgetAttribute(area, #PB_ScrollArea_X, 0) : EndIf
  If used <= h : SetGadgetAttribute(area, #PB_ScrollArea_Y, 0) : EndIf
EndProcedure

Procedure ApplyMainWindowLayoutScale()
  Protected changed.i, page.i, width.i, height.i, updateFonts.i, fontSize.i
  Protected dpiX.i = DesktopScaledX(100), dpiY.i = DesktopScaledY(100)
  If Not IsWindow(#WindowMain) Or ListSize(gThemePageContainers()) <> 9 : ProcedureReturn : EndIf
  If IsIconic_(WindowID(#WindowMain)) : ProcedureReturn : EndIf
  width = WindowWidth(#WindowMain) : height = WindowHeight(#WindowMain)
  page = GetGadgetState(#GadgetPanel)+1
  If width <= 0 Or height <= 0 Or page < 1 Or page > 9 : ProcedureReturn : EndIf
  updateFonts = Bool(gLayoutZoom <> gSettings\TabZoom Or dpiX <> gLayoutDpiX Or dpiY <> gLayoutDpiY)
  changed = Bool(width <> gLayoutWidth Or height <> gLayoutHeight Or updateFonts)
  If changed
    Dim gPageLaidOut.i(9)
  ElseIf gPageLaidOut(page)
    ProcedureReturn
  EndIf
  gPageLaidOut(page) = #True
  gLayoutWidth = width : gLayoutHeight = height
  gLayoutDpiX = dpiX : gLayoutDpiY = dpiY
  gLayoutZoom = gSettings\TabZoom
  gUiScale = gLayoutZoom / 100.0
  If updateFonts
    fontSize = Round(#UiFontBaseSize*gUiScale, #PB_Round_Nearest)
    EnsureUiFonts(fontSize)
    ApplyUiFontsToLayout()
    ApplyBatteryLogColumnWidths()
    ApplyPanelTabSpacing()
  EndIf
  If changed
    ResizeGadget(#GadgetPanel, 16, 12, width-32, height-76)
    ResizeGadget(#GadgetHideToTray, width-240, height-48, 120, 32)
    ResizeGadget(#GadgetExit, width-112, height-48, 96, 32)
  EndIf
  LayoutTabViewport(page-1, GetGadgetAttribute(#GadgetPanel, #PB_Panel_ItemWidth), GetGadgetAttribute(#GadgetPanel, #PB_Panel_ItemHeight))
  DrawThemeFrames(page)
  If page = 2
    ApplyPlanListColumnWidths()
    LayoutPlanFollowSpinner()
  EndIf
  If updateFonts
    LayoutBatteryCompareWindow()
    LayoutThemedNoticeWindow()
    LayoutProcessHandlingWindow()
  EndIf
  If changed And BatteryGraphTabVisible() : DrawBatteryGraph() : EndIf
  RedrawWindow_(WindowID(#WindowMain), 0, 0, #RDW_INVALIDATE | #RDW_ERASE | #RDW_FRAME | #RDW_ALLCHILDREN)
EndProcedure

Procedure ChangeTabZoom()
  Protected value.i = Val(GetGadgetText(#GadgetZoom))
  If value = gSettings\TabZoom Or Not FindString("|"+#TabZoomOptions$+"|", "|"+Str(value)+"|") : ProcedureReturn : EndIf
  CaptureBatteryLogColumnWidths()
  gSettings\TabZoom = value
  ApplyMainWindowLayoutScale()
  SaveSettings()
EndProcedure
