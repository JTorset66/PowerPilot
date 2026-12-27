; Main window layout. All page dimensions are unzoomed logical pixels.
; PureBasic /DPIAWARE converts logical units to device pixels once.
#TabMargin = 22
#TabSectionGap = 10
#TabSectionPadY = 9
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
Global gTabSpread.d
Global NewMap gTabParts.i()

; Controls are built once, then moved in place. Stable anonymous handles
; preserve text, focus, selection and scroll state on every reflow.
Procedure.i TabPart(created.i = 0)
  Protected key$ = Str(gTabNumber) + "/" + Str(gTabPart)
  gTabPart + 1
  If gCreatingTab : gTabParts(key$) = created : EndIf
  ProcedureReturn gTabParts(key$)
EndProcedure

; Cache the complete allocation, including the separate spin arrows.
Procedure RecordControlOutline(page.i, id.i, x.i, y.i, w.i, h.i)
  Protected *surface.TabPageSurface = @gTabSurfaces(page)
  AddElement(*surface\Controls())
  *surface\Controls()\Hwnd = GadgetID(id)
  With *surface\Controls()\Bounds
    \left = DesktopScaledX(x)
    \top = DesktopScaledY(y)
    \right = \left + DesktopScaledX(w)
    \bottom = \top + DesktopScaledY(h)
  EndWith
EndProcedure

Procedure TabPosition(id.i, x.i, y.i, w.i, h.i, inset.i = 0)
  If gTabMeasuring : ProcedureReturn : EndIf
  ; The measurement pass establishes a minimum height. Spread only the
  ; surplus over row positions. Fonts and controls keep the selected zoom.
  ; A graph or list that fills its page already needs no extra spacing.
  ; Keep a label or explanatory line at its fixed inset from the row.
  Protected left.i = UiScaleInt(x + gTabLeft)
  Protected top.i = UiScaleInt(y + gTabTop + Round(gTabSpread*(y-inset), #PB_Round_Nearest))
  Protected width.i = UiScaleInt(w), height.i = UiScaleInt(h)
  If GadgetX(id) <> left Or GadgetY(id) <> top Or GadgetWidth(id) <> width Or GadgetHeight(id) <> height
    ResizeGadget(id, left, top, width, height)
  EndIf
  ; Draw outside native controls. The parent owns this outline, so text,
  ; focus cues, spin arrows and drop-down hit targets stay native.
  If gCreatingTab : ProcedureReturn : EndIf
  Select GadgetType(id)
    Case #PB_GadgetType_Button, #PB_GadgetType_ComboBox, #PB_GadgetType_Spin, #PB_GadgetType_String, #PB_GadgetType_ListIcon
      RecordControlOutline(gTabNumber+1, id, left, top, width, height)
  EndSelect
EndProcedure

Procedure.i TabText(id.i, x.i, y.i, w.i, h.i, value$ = "", bold.i = #False, inset.i = 0)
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
  TabPosition(id, x, y, w, h, inset)
  ProcedureReturn id
EndProcedure

Procedure.i TabSection(x.i, y.i, w.i, title$)
  Protected id.i = TabText(#PB_Any, x, y, w, 22, title$, #True)
  If gCreatingTab
    SetProp_(GadgetID(id), "PowerPilotHeading", #True)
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

; Detect a second click before the native list collapses a multiple
; selection. Hit-test subitems as well as the first column, including in
; the virtual Log. Preserve Windows handling for Ctrl, Shift and keyboard.
Procedure.i ReportRowAt(hwnd.i, point.i)
  Protected hit.LVHITTESTINFO, client.RECT, row.i
  hit\pt\x = point & $FFFF
  hit\pt\y = (point >> 16) & $FFFF
  GetClientRect_(hwnd,@client)
  If hit\pt\x >= client\right Or hit\pt\y >= client\bottom : ProcedureReturn -1 : EndIf
  row = SendMessage_(hwnd, #LVM_SUBITEMHITTEST, 0, @hit)
  ; The painted stripe can extend beyond the last column on a wide screen.
  If row < 0
    hit\pt\x = 1
    row = SendMessage_(hwnd, #LVM_SUBITEMHITTEST, 0, @hit)
  EndIf
  ProcedureReturn row
EndProcedure

Procedure.i ReportSelectionCallback(hwnd.i, message.i, wParam.i, lParam.i, subclassId.i, id.i)
  Protected row.i, item.LVITEM
  #PressedRow$ = "PowerPilotPressedRow"
  Select message
    Case #WM_LBUTTONDOWN
      If (wParam & (#MK_CONTROL | #MK_SHIFT)) = 0 And IsWindowEnabled_(hwnd)
        row = ReportRowAt(hwnd, lParam)
        If row >= 0 And SendMessage_(hwnd, #LVM_GETITEMSTATE, row, #LVIS_SELECTED)
          ; Store row+1 so the first row differs from "no click pending".
          SetFocus_(hwnd)
          SetCapture_(hwnd)
          SetProp_(hwnd, #PressedRow$, row+1)
          ProcedureReturn 0
        EndIf
      EndIf
    Case #WM_LBUTTONUP
      row = RemoveProp_(hwnd, #PressedRow$)-1
      If row >= 0
        If GetCapture_() = hwnd : ReleaseCapture_() : EndIf
        If row = ReportRowAt(hwnd, lParam)
          item\stateMask = #LVIS_SELECTED
          SendMessage_(hwnd, #LVM_SETITEMSTATE, row, @item)
          ; No native click is sent on this path. Notify the plan editor
          ; explicitly and leave keyboard focus on the list.
          If id = #GadgetPlanList
            PostEvent(#PB_Event_Gadget, #WindowMain, id, #PB_EventType_Change)
          EndIf
        EndIf
        ProcedureReturn 0
      EndIf
    Case #WM_CANCELMODE, #WM_CAPTURECHANGED, #LVM_SETITEMCOUNT, #LVM_DELETEALLITEMS
      If RemoveProp_(hwnd, #PressedRow$) And GetCapture_() = hwnd : ReleaseCapture_() : EndIf
    Case #WM_NCDESTROY
      RemoveProp_(hwnd, #PressedRow$)
      RemoveWindowSubclass(hwnd, @ReportSelectionCallback(), subclassId)
  EndSelect
  ProcedureReturn DefSubclassProc(hwnd, message, wParam, lParam)
EndProcedure

; A shared header fill makes each column easy to follow. Read the native
; caption and rectangle, so hiding, scrolling and dragging log columns
; continue to work at every zoom. Windows owns hit testing and resizing.
Procedure.i ReportHeaderCallback(hwnd.i, message.i, wParam.i, lParam.i, subclassId.i, refData.i)
  Protected *draw.NMCUSTOMDRAW, header.i, dc.i, saved.i, rc.RECT
  Protected label$, item.HDITEM, color.i, brush.i
  Select message
    Case #WM_NOTIFY
      *draw = lParam
      If *draw And *draw\hdr\code = #NM_CUSTOMDRAW
        header = *draw\hdr\hwndFrom
        If header = SendMessage_(hwnd, #LVM_GETHEADER, 0, 0)
          Select *draw\dwDrawStage
            Case #CDDS_PREPAINT
              ProcedureReturn #CDRF_NOTIFYITEMDRAW
            Case #CDDS_ITEMPREPAINT
              rc = *draw\rc
              If rc\right <= rc\left : ProcedureReturn #CDRF_SKIPDEFAULT : EndIf
              label$ = Space(80)
              item\mask = #HDI_TEXT
              item\pszText = @label$
              item\cchTextMax = 80
              If SendMessage_(header, #HDM_GETITEM, *draw\dwItemSpec, @item)
                dc = *draw\hdc
                saved = SaveDC_(dc)
                brush = GetStockObject_(#DC_BRUSH)
                SetDCBrushColor_(dc, gThemeListHeader)
                FillRect_(dc, @rc, brush)
                SetDCBrushColor_(dc, gThemeSectionEdge)
                FrameRect_(dc, @rc, brush)
                SetBkMode_(dc, #TRANSPARENT)
                color = gThemeTextColor
                If Not IsWindowEnabled_(hwnd) : color = gThemeDisabledTextColor : EndIf
                SetTextColor_(dc, color)
                If gFontBold : SelectObject_(dc, FontID(gFontBold)) : EndIf
                InflateRect_(@rc, -UiDpiScaleX(5), 0)
                If rc\right > rc\left
                  DrawText_(dc, label$, -1, @rc, #DT_LEFT | #DT_VCENTER | #DT_SINGLELINE | #DT_END_ELLIPSIS | #DT_NOPREFIX)
                EndIf
                RestoreDC_(dc, saved)
                ProcedureReturn #CDRF_SKIPDEFAULT
              EndIf
          EndSelect
        EndIf
      EndIf
    Case #WM_NCDESTROY
      RemoveWindowSubclass(hwnd, @ReportHeaderCallback(), subclassId)
  EndSelect
  ProcedureReturn DefSubclassProc(hwnd, message, wParam, lParam)
EndProcedure

Procedure PrepareReportHeader(id.i)
  Protected hwnd.i = GadgetID(id), header.i = SendMessage_(hwnd, #LVM_GETHEADER, 0, 0)
  If id = #GadgetPlanList And header
    ; The plan columns remain fixed. Only the Log allows manual sizing.
    SetWindowLongPtr_(header, #GWL_STYLE, GetWindowLongPtr_(header, #GWL_STYLE) | $0800) ; HDS_NOSIZING
  EndIf
  SetWindowSubclass(hwnd, @ReportHeaderCallback(), 1, 0)
  SetWindowSubclass(hwnd, @ReportSelectionCallback(), 2, id)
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

; Keep the same control creation order at every width. In particular the
; anonymous captions must map to the same handles after a breakpoint.
Procedure OverviewMetric(label$, id.i, x.i, y.i, w.i, stacked.i, valueH.i)
  If stacked
    TabText(#PB_Any, x, y, w, 22, label$)
    TabText(id, x, y+28, w, valueH, "", #True, 28)
  Else
    TabReading(label$, id, x, y, w, ClampInt(w-232,112,128), #True, valueH)
  EndIf
EndProcedure

Procedure.i LayoutOverview(w.i, h.i)
  Protected half.i = TabColumnWidth(w,280), right.i = w-half
  Protected wide.i = Bool(w >= 1264), col.i = half, x.i, y.i, stride.i
  Protected infoH.i = 124, line.i = 32, valueH.i = 22
  Protected fourAcross.i = Bool(w >= 4*360+3*#TabColumnGap)

  gFrameState = TabSection(0, 0, w, "Current status")
  If wide
    col = (w-3*#TabColumnGap)/4
    stride = col+#TabColumnGap
    OverviewMetric("Active plan", #GadgetActivePlan, 0, 40, col, #True, 44)
    OverviewMetric("Battery", #GadgetOverviewBatteryState, stride, 40, col, #True, 44)
    OverviewMetric("Windows mode", #GadgetPowerSource, stride*2, 40, col, #True, 44)
    OverviewMetric("Energy saver", #GadgetOverviewSaverState, stride*3, 40, col, #True, 44)
    y = 116
  Else
    If half < 356 : line = 48 : valueH = 44 : EndIf
    y = 40
    OverviewMetric("Active plan", #GadgetActivePlan, 0, y, half, #False, valueH)
    OverviewMetric("Battery", #GadgetOverviewBatteryState, 0, y+line, half, #False, valueH)
    If right = 0 : y + 2*line : EndIf
    OverviewMetric("Windows mode", #GadgetPowerSource, right, y, half, #False, valueH)
    OverviewMetric("Energy saver", #GadgetOverviewSaverState, right, y+line, half, #False, valueH)
    y + 2*line
  EndIf
  TabText(#PB_Any, 0, y, 104, 24, "Latest action")
  TabText(#GadgetLastAction, 112, y, w-112, 44)
  y + 72

  ; Keep the four summaries balanced. Once even the hardware details
  ; have enough space, put all four cards on the same row.
  If fourAcross
    right = stride
  Else
    col = half
  EndIf
  If col < 400
    infoH = 164
  EndIf
  gFrameOverviewBattery = TabSection(0, y, col, "Battery runtime")
  TabText(#GadgetOverviewRuntime, 0, y+40, col, infoH)
  If right = 0 : y + infoH+68 : EndIf
  x = right
  gFrameProcessor = TabSection(x, y, col, "Hardware")
  TabText(#GadgetCpuInfo, x, y+40, col, 80, "Reading CPU...")
  TabText(#GadgetGpuInfo, x, y+120, col, infoH-80, "Reading GPU...")
  If fourAcross
    x = 2*right
  Else
    x = 0 : y + infoH+68
  EndIf
  TabSection(x, y, col, "PowerPilot activity")
  TabText(#GadgetOverviewPowerPilot, x, y+40, col, 80)
  If right = 0 : y + 148 : EndIf
  TabSection(x+right, y, col, "Display")
  TabText(#GadgetOverviewDisplay, x+right, y+40, col, 80)
  If fourAcross : ProcedureReturn y+40+infoH : EndIf
  ProcedureReturn y+120
EndProcedure

Procedure.i LayoutPlans(w.i, h.i)
  Protected label.i = 116, gap.i = 16, field.i, ac.i, dc.i
  Protected y.i = 0, rows.i = 78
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
  If gCreatingTab
    ListIconGadget(#GadgetPlanList, 0, 0, 400, 100, "Plan", 176, #PB_ListIcon_FullRowSelect | #PB_ListIcon_AlwaysShowSelection | #LVS_NOSORTHEADER)
    AddGadgetColumn(#GadgetPlanList, 1, "Installed", 88)
    AddGadgetColumn(#GadgetPlanList, 2, "Purpose", 360)
    PrepareReportHeader(#GadgetPlanList)
    StringGadget(#GadgetPlanSummary, 0, 0, 100, 28, "")
  EndIf
  TabPosition(#GadgetPlanList, 0, y+40, w, rows+28)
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
    ListIconGadget(#GadgetBatteryLogPreview, 0, 0, 400, 200, "Timestamp", BatteryLogColumnWidth(0), #PB_ListIcon_FullRowSelect | #PB_ListIcon_MultiSelect | #PB_ListIcon_AlwaysShowSelection | #LVS_OWNERDATA)
    PrepareReportHeader(#GadgetBatteryLogPreview)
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

; Settings includes Windows screen saver access and the matching display
; policy. Plan tuning, sampling and graph history stay with their own data.
Procedure.i LayoutSettings(w.i, h.i)
  Protected half.i = TabColumnWidth(w,332), right.i = w-half, y.i
  Protected field.i = ClampInt(half-100, 180, 452)
  Protected button.i = ClampInt((half-12)/2, 148, 216)

  TabSection(0, y, half, "Appearance")
  TabText(#PB_Any, 0, y+44, 84, 24, "Theme", #False, 4)
  TabCombo(#GadgetThemeMode, 92, y+40, field)
  TabCheck(#GadgetStrongColors, 0, y+88, half, "Strong colors")
  TabText(#PB_Any, 0, y+132, half, 64, "Windows follows your system. Choose a color theme to adjust its strength.")
  If right = 0 : y + 224 : EndIf
  TabSection(right, y, half, "Window and zoom")
  TabText(#PB_Any, right, y+44, 84, 24, "Tab zoom", #False, 4)
  TabCombo(#GadgetZoom, right+92, y+40, field)
  TabText(#GadgetZoomSummary, right, y+90, half, 32, "", #True)
  TabText(#GadgetWindowSummary, right, y+126, half, 28)
  TabButton(#GadgetSaveWindow, right, y+164, 212, "Save size and position")
  TabButton(#GadgetResetWindow, right+224, y+164, 96, "Reset")
  y + 224

  gFrameStartup = TabSection(0, y, half, "Startup and tips")
  TabCheck(#GadgetAutoStart, 0, y+40, half, "Start with Windows")
  TabText(#PB_Any, 0, y+76, half, 48, "Start in the notification area when you sign in.", #False, 36)
  TabCheck(#GadgetShowToolTips, 0, y+132, half, "Show tips")
  TabText(#PB_Any, 0, y+168, half, 48, "Point to a control to see what it does.", #False, 36)
  If right = 0 : y + 244 : EndIf
  TabSection(right, y, half, "Saved settings")
  TabCheck(#GadgetKeepSettings, right, y+40, half, "Keep settings on reinstall")
  TabText(#PB_Any, right, y+76, half, 48, "Keep preferences and edited plans during updates.", #False, 36)
  TabText(#PB_Any, right, y+132, half, 28, "Save to or restore from an INI file.")
  TabButton(#GadgetSettingsExport, right, y+170, button, "Export settings")
  TabButton(#GadgetSettingsImport, right+button+12, y+170, button, "Import settings")
  ; The two actions fit on the minimum-width page. Move the explanation
  ; below them when the space alongside would force awkward line breaks.
  y + 244
  TabSection(0, y, w, "Screen saver")
  TabCheck(#GadgetBlankScreen, 0, y+40, 192, "Screen saver mode")
  TabButton(#GadgetScreenSaverSettings, 200, y+38, 184, "Screen saver settings...")
  If w >= 816
    right = 408
  Else
    right = 0 : y + 44
  EndIf
  gScreenSaverHint = TabText(#PB_Any, right, y+40, w-right, 48, "PowerPilot plans keep the display on until sleep. Choose the screen saver in Windows.")
  ProcedureReturn y+88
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
    Case #TabSettings : ProcedureReturn LayoutSettings(w, h)
  EndSelect
EndProcedure

Procedure PopulateTabControls()
  Protected i.i
  For i = 1 To CountString(#TabZoomOptions$, "|")+1
    AddGadgetItem(#GadgetZoom, -1, StringField(#TabZoomOptions$, i, "|")+"%")
  Next
  AddGadgetItem(#GadgetZoom, -1, "Fit")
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
  If gSettings\TabZoom = #TabZoomFit
    SetGadgetState(#GadgetZoom, CountGadgetItems(#GadgetZoom)-1)
    ProcedureReturn
  EndIf
  For i = 0 To CountGadgetItems(#GadgetZoom)-2
    If Val(GetGadgetItemText(#GadgetZoom, i)) = gSettings\TabZoom
      SetGadgetState(#GadgetZoom, i)
      Break
    EndIf
  Next
EndProcedure

; Fit uses the height left under the actual tab rows. Before the window
; exists, estimate a single row to choose a starting font.
Procedure.i EffectiveTabZoom(width.i, height.i, pageTop.i = 54)
  Protected percent.i, vertical.i
  If gSettings\TabZoom <> #TabZoomFit : ProcedureReturn gSettings\TabZoom : EndIf
  percent = (width-40)*100/948
  vertical = (height-pageTop-12)*100/680
  If vertical < percent : percent = vertical : EndIf
  ; Round down in small steps so a few pixels of resize do not churn fonts.
  ProcedureReturn ClampInt((percent/5)*5, 80, 200)
EndProcedure

; Reserve the right end of the strip for both commands. Use the bottom of
; the last native tab row, including DPI rounding, as the page boundary.
; Page zoom is independent of the tab font and the action buttons.
Procedure.i LayoutWindowCommands(width.i)
  Protected hideW.i = 112, exitW.i = 76, gap.i = 8, left.i = 16
  Protected y.i = 12, stripW.i, buttonX.i, buttonY.i, h.i = 32
  Protected tab.i, item.RECT, separate.i
  If width < #MainWindowBaseWidth : hideW = 100 : exitW = 64 : EndIf
  buttonX = width-left-exitW-gap-hideW
  stripW = buttonX-left-12
  ; A work area smaller than the normal minimum must still fit the
  ; longest title. Put the actions together below the tabs in that case.
  separate = Bool(width < #CompactCommandsWidth)
  If separate : stripW = width-2*left : EndIf
  ApplyPanelTabSpacing(width)
  ResizeGadget(#GadgetPanel, left, y, stripW, #PB_Ignore)
  buttonY = y
  For tab = 0 To #MainTabCount-1
    If SendMessage_(GadgetID(#GadgetPanel), #TCM_GETITEMRECT, tab, @item)
      If tab = 0 : buttonY = y + (DesktopUnscaledY(item\top+item\bottom)-32)/2 : EndIf
      If item\bottom > DesktopScaledY(h) : h = DesktopUnscaledY(item\bottom)+1 : EndIf
    EndIf
  Next
  ResizeGadget(#GadgetPanel, #PB_Ignore, #PB_Ignore, #PB_Ignore, h)
  If separate : buttonY = y+h+6 : h + 38 : EndIf
  ResizeGadget(#GadgetHideToTray, buttonX, buttonY, hideW, 32)
  ResizeGadget(#GadgetExit, width-left-exitW, buttonY, exitW, 32)
  ProcedureReturn y+h+8
EndProcedure

Procedure RefreshZoomCaption()
  If IsGadget(#GadgetZoomSummary)
    SetGadgetTextIfChanged(#GadgetZoomSummary, "PowerPilot  " + Str(gLayoutZoom) + "%     /     Windows  " + Str(gLayoutDpiX) + "%")
  EndIf
EndProcedure

; Show the prepared page before hiding the previous one. Keep the scroll
; position and control state of inactive tabs, including cached pages.
Procedure ShowTabPage(page.i)
  If gVisibleTabPage = page : ProcedureReturn : EndIf
  If Not SelectElement(gThemePageContainers(), page-1) : ProcedureReturn : EndIf
  HideGadget(gThemePageContainers(), #False)
  If gVisibleTabPage And SelectElement(gThemePageContainers(), gVisibleTabPage-1)
    HideGadget(gThemePageContainers(), #True)
  EndIf
  gVisibleTabPage = page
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
  Protected available.i
  Protected barW.i = DesktopUnscaledX(GetSystemMetrics_(#SM_CXVSCROLL))+2
  Protected barH.i = DesktopUnscaledY(GetSystemMetrics_(#SM_CYHSCROLL))+2
  If Not SelectElement(gThemePageContainers(), tab) : ProcedureReturn : EndIf
  area = gThemePageContainers()
  ResizeGadget(area, 16, gTabContentY, width, height)
  ; Measure at the selected zoom before placing controls. A second pass
  ; accounts for the vertical scrollbar if it changes the column count.
  gTabMeasuring = #True
  For pass = 0 To 1
    available = Int((width-pass*barW)/gUiScale)
    w = available - #TabMargin*2
    ; Allow a little more space outside the frame on wide pages.
    If w > 752 : w - ClampInt(w-752,0,8) : EndIf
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
  gTabSpread = 0.0
  If used > 0 And used < h
    gTabSpread = (h-used) / (1.0*used)
    used = h
  EndIf
  innerW = UiScaleInt(available)
  If w+#TabMargin*2 > available : innerW = UiScaleInt(w+#TabMargin*2) : EndIf
  innerH = UiScaleInt(used+#TabMargin*2)
  SetGadgetAttribute(area, #PB_ScrollArea_InnerWidth, innerW)
  SetGadgetAttribute(area, #PB_ScrollArea_InnerHeight, innerH)
  ; Cache field positions for the final pass only.
  ClearList(gTabSurfaces(tab+1)\Controls())
  LayoutTabContent(tab, w, h)
  gTabSpread = 0.0
  PositionTabFrames(tab+1, w, used)
  If w+#TabMargin*2 <= available : SetGadgetAttribute(area, #PB_ScrollArea_X, 0) : EndIf
  If used <= h : SetGadgetAttribute(area, #PB_ScrollArea_Y, 0) : EndIf
EndProcedure

; Fit starts with enough room for two columns on a large desktop. Limit
; growth by both dimensions and leave the Windows taskbar and frame clear.
Procedure InitialClientSize(*work.RECT, *size.SIZE)
  Protected width.i = DesktopUnscaledX(*work\right-*work\left)
  Protected height.i = DesktopUnscaledY(*work\bottom-*work\top)
  Protected scale.i = 100
  If gSettings\TabZoom = #TabZoomFit
    scale = ClampInt((height-88)*88/#MainWindowBaseHeight, 100, 180)
    scale = ClampInt((width-64)*88/#MainWindowBaseWidth, 100, scale)
  EndIf
  *size\cx = ClampInt(width-64, 320, #MainWindowBaseWidth*scale/100)
  *size\cy = ClampInt(height-88, 260, #MainWindowBaseHeight*scale/100)
EndProcedure

; Use the real wrapping and scroll-bar metrics on this PC. At Fit's 80%
; floor, reserve a single column plus 32 logical pixels for variations in
; font and system metrics. Keep at least 180 pixels of the page available.
; Run before the first layout, never from inside a native sizing message.
Procedure MeasureCompactWindow()
  Protected bar.i = DesktopUnscaledX(GetSystemMetrics_(#SM_CXVSCROLL))+2
  Protected minW.i = 32 + Round((#TabMinContentWidth+2*#TabMargin)*0.8, #PB_Round_Up) + bar + 32
  Protected minH.i
  gMinimumClientWidth = ClampInt(minW, #MainWindowMinWidth, #MainWindowBaseWidth)
  minH = LayoutWindowCommands(gMinimumClientWidth) + 12 + 180 + 32
  gMinimumClientHeight = ClampInt(minH, #MainWindowMinHeight, #MainWindowBaseHeight)
  gLayoutWidth = 0 ; Rebuild the strip at the actual client width.
EndProcedure

; Convert the measured client minimum to a frame-inclusive size. Use the
; actual frame in normal mode, never the invisible borders of a maximized
; window. The work area always wins on unusually small displays.
Procedure MinimumWindowFrame(hwnd.i, *work.RECT, *minimum.SIZE)
  Protected frame.RECT, client.RECT, borderX.i, borderY.i
  If Not IsZoomed_(hwnd) And Not IsIconic_(hwnd) And GetWindowRect_(hwnd,@frame) And GetClientRect_(hwnd,@client)
    borderX = frame\right-frame\left-client\right
    borderY = frame\bottom-frame\top-client\bottom
  Else
    AdjustWindowRectEx_(@frame, GetWindowLongPtr_(hwnd,#GWL_STYLE) & ~(#WS_MAXIMIZE | #WS_MINIMIZE), #False, GetWindowLongPtr_(hwnd,#GWL_EXSTYLE))
    borderX = frame\right-frame\left
    borderY = frame\bottom-frame\top
  EndIf
  *minimum\cx = ClampInt(DesktopScaledX(gMinimumClientWidth)+borderX, 1, *work\right-*work\left)
  *minimum\cy = ClampInt(DesktopScaledY(gMinimumClientHeight)+borderY, 1, *work\bottom-*work\top)
EndProcedure

Procedure.i WindowMonitor(hwnd.i, *info.PowerPilotMonitorInfo)
  *info\cbSize = SizeOf(PowerPilotMonitorInfo)
  ProcedureReturn GetMonitorInfo_(MonitorFromWindow_(hwnd,#MONITOR_DEFAULTTONEAREST), *info)
EndProcedure

Procedure SetWindowTrackLimits(hwnd.i, *limits.MINMAXINFO)
  Protected info.PowerPilotMonitorInfo, minimum.SIZE
  If *limits And WindowMonitor(hwnd,@info)
    MinimumWindowFrame(hwnd,@info\rcWork,@minimum)
    *limits\ptMinTrackSize\x = minimum\cx
    *limits\ptMinTrackSize\y = minimum\cy
  EndIf
EndProcedure

; All rectangles below include the window frame and use the same device
; coordinates as rcWork. Fit the size first so no edge can escape when
; clamping the position, even above or to the left of the primary screen.
Procedure FitFrameToWorkArea(*frame.RECT, *work.RECT, *minimum.SIZE)
  Protected w.i = *work\right-*work\left, h.i = *work\bottom-*work\top
  If w <= 0 Or h <= 0 : ProcedureReturn : EndIf
  w = ClampInt(*frame\right-*frame\left, ClampInt(*minimum\cx,1,w), w)
  h = ClampInt(*frame\bottom-*frame\top, ClampInt(*minimum\cy,1,h), h)
  *frame\left = ClampInt(*frame\left, *work\left, *work\right-w)
  *frame\top = ClampInt(*frame\top, *work\top, *work\bottom-h)
  *frame\right = *frame\left+w
  *frame\bottom = *frame\top+h
EndProcedure

Procedure KeepMainWindowOnScreen(hwnd.i)
  Protected info.PowerPilotMonitorInfo, frame.RECT, before.RECT, minimum.SIZE
  If gSizingMainWindow Or IsIconic_(hwnd) Or IsZoomed_(hwnd) : ProcedureReturn : EndIf
  If Not WindowMonitor(hwnd,@info) Or Not GetWindowRect_(hwnd,@frame) : ProcedureReturn : EndIf
  before = frame
  MinimumWindowFrame(hwnd,@info\rcWork,@minimum)
  FitFrameToWorkArea(@frame,@info\rcWork,@minimum)
  If Not EqualRect_(@frame,@before)
    SetWindowPos_(hwnd,0,frame\left,frame\top,frame\right-frame\left,frame\bottom-frame\top,#SWP_NOZORDER | #SWP_NOACTIVATE)
  EndIf
EndProcedure

; Wait until Windows has applied its DPI, snap or monitor changes. During
; a drag the pointer can cross monitors freely. Constrain only on release.
Procedure QueueWindowFit(hwnd.i)
  If Not gWindowFitPending And Not gSizingMainWindow
    gWindowFitPending = PostMessage_(hwnd,#WM_POWERPILOT_FIT_WINDOW,0,0)
  EndIf
EndProcedure

Procedure RefreshWindowSummary()
  Protected summary$ = "Opens centered at the default size."
  If gSettings\WindowWidth
    If gSettings\WindowMaximized
      summary$ = "Saved for startup: maximized"
    Else
      summary$ = "Saved for startup: " + Str(gSettings\WindowWidth) + " x " + Str(gSettings\WindowHeight) + " px"
    EndIf
  EndIf
  SetGadgetTextIfChanged(#GadgetWindowSummary, summary$)
  DisableGadget(#GadgetResetWindow, Bool(gSettings\WindowWidth = 0))
  InvalidateRect_(GetParent_(GadgetID(#GadgetResetWindow)),0,#True)
EndProcedure

; Store the restored rectangle as an offset from the monitor's work area,
; not the virtual desktop origin. Windows reports rcNormalPosition in
; workspace coordinates for a normal top-level window (taskbar excluded).
Procedure SaveWindowDefault(reset.i)
  Protected hwnd.i = WindowID(#WindowMain), info.PowerPilotMonitorInfo
  Protected frame.RECT, placement.WINDOWPLACEMENT, minimum.SIZE, maximized.i
  If reset
    gSettings\WindowWidth = 0
    gMaximizeOnReveal = #False
  Else
    If IsIconic_(hwnd) Or Not WindowMonitor(hwnd,@info) : ProcedureReturn : EndIf
    maximized = Bool(IsZoomed_(hwnd))
    If maximized
      placement\length = SizeOf(WINDOWPLACEMENT)
      If Not GetWindowPlacement_(hwnd,@placement) : ProcedureReturn : EndIf
      frame = placement\rcNormalPosition
      OffsetRect_(@frame,info\rcWork\left-info\rcMonitor\left,info\rcWork\top-info\rcMonitor\top)
    Else
      If Not GetWindowRect_(hwnd,@frame) : ProcedureReturn : EndIf
    EndIf
    MinimumWindowFrame(hwnd,@info\rcWork,@minimum)
    FitFrameToWorkArea(@frame,@info\rcWork,@minimum)
    gSettings\WindowDevice = PeekS(@info\device[0])
    gSettings\WindowLeft = frame\left-info\rcWork\left
    gSettings\WindowTop = frame\top-info\rcWork\top
    gSettings\WindowWidth = frame\right-frame\left
    gSettings\WindowHeight = frame\bottom-frame\top
    gSettings\WindowScale = DesktopScaledX(100)
    gSettings\WindowMaximized = maximized
  EndIf
  SaveSettings()
  RefreshWindowSummary()
EndProcedure

Procedure.i FindWindowMonitor(monitor.i, dc.i, *bounds.RECT, *result.PowerPilotMonitorInfo)
  Protected info.PowerPilotMonitorInfo
  info\cbSize = SizeOf(PowerPilotMonitorInfo)
  If GetMonitorInfo_(monitor,@info) And PeekS(@info\device[0]) = gSettings\WindowDevice
    CopyStructure(@info,*result,PowerPilotMonitorInfo)
    ProcedureReturn #False
  EndIf
  ProcedureReturn #True
EndProcedure

Procedure SavedWindowFrame(*work.RECT, *minimum.SIZE, scale.i, *frame.RECT)
  Protected ratio.d = scale / (1.0*ClampInt(gSettings\WindowScale,50,1000))
  *frame\left = *work\left+Round(gSettings\WindowLeft*ratio,#PB_Round_Nearest)
  *frame\top = *work\top+Round(gSettings\WindowTop*ratio,#PB_Round_Nearest)
  *frame\right = *frame\left+Round(gSettings\WindowWidth*ratio,#PB_Round_Nearest)
  *frame\bottom = *frame\top+Round(gSettings\WindowHeight*ratio,#PB_Round_Nearest)
  FitFrameToWorkArea(*frame,*work,*minimum)
EndProcedure

; Prepare the hidden window before the first paint. If the saved display
; is gone, keep the startup monitor. Never overwrite the preferred location
; merely because a laptop was started away from its external display.
Procedure RestoreWindowDefault(hwnd.i)
  Protected info.PowerPilotMonitorInfo, frame.RECT, minimum.SIZE
  gMaximizeOnReveal = #False
  If gSettings\WindowWidth > 0 And WindowMonitor(hwnd,@info)
    EnumDisplayMonitors_(0,0,@FindWindowMonitor(),@info)
    MinimumWindowFrame(hwnd,@info\rcWork,@minimum)
    SavedWindowFrame(@info\rcWork,@minimum,DesktopScaledX(100),@frame)
    SetWindowPos_(hwnd,0,frame\left,frame\top,frame\right-frame\left,frame\bottom-frame\top,#SWP_NOZORDER | #SWP_NOACTIVATE)
    gMaximizeOnReveal = gSettings\WindowMaximized
  EndIf
  KeepMainWindowOnScreen(hwnd)
EndProcedure

; Use physical monitor coordinates throughout placement. The work area may
; begin left of or above the primary monitor and exclude a side taskbar.
Procedure WindowPlacementRect(command.i, *work.RECT, *target.RECT)
  Protected width.i = *work\right-*work\left, height.i = *work\bottom-*work\top
  Protected mid.i = *work\left + width/2, size.SIZE, client.RECT
  Protected w.i = *target\right-*target\left, h.i = *target\bottom-*target\top
  Select command
    Case #MenuLeftHalf, #MenuRightHalf
      *target\top = *work\top : *target\bottom = *work\bottom
      *target\left = *work\left : *target\right = *work\right
      If command = #MenuLeftHalf : *target\right = mid : Else : *target\left = mid : EndIf
      ProcedureReturn
    Case #MenuDefaultSize
      InitialClientSize(*work, @size)
      GetClientRect_(WindowID(#WindowMain), @client)
      w + DesktopScaledX(size\cx)-client\right
      h + DesktopScaledY(size\cy)-client\bottom
  EndSelect
  If w > width : w = width : EndIf
  If h > height : h = height : EndIf
  *target\left = *work\left+(width-w)/2 : *target\right = *target\left+w
  *target\top = *work\top+(height-h)/2 : *target\bottom = *target\top+h
EndProcedure

Procedure PositionMainWindow(command.i)
  Protected hwnd.i = WindowID(#WindowMain), info.PowerPilotMonitorInfo, target.RECT
  If command < #MenuCenter Or command > #MenuRightHalf : ProcedureReturn : EndIf
  info\cbSize = SizeOf(PowerPilotMonitorInfo)
  If Not GetMonitorInfo_(MonitorFromWindow_(hwnd,#MONITOR_DEFAULTTONEAREST), @info) : ProcedureReturn : EndIf
  If IsZoomed_(hwnd) : ShowWindow_(hwnd, #SW_RESTORE) : EndIf
  If Not GetWindowRect_(hwnd, @target) : ProcedureReturn : EndIf
  WindowPlacementRect(command, @info\rcWork, @target)
  SetWindowPos_(hwnd, 0, target\left, target\top, target\right-target\left, target\bottom-target\top, #SWP_NOZORDER | #SWP_NOACTIVATE)
EndProcedure

; Windows owns the system menu. Add only the four placement choices
; it lacks, before Close. Keep IDs below $F000 and space them by 16 so
; masking the reserved WM_SYSCOMMAND bits preserves each choice.
#SystemPlacementFirst = $1B00

Procedure.i WindowMenuId(command.i)
  ProcedureReturn #SystemPlacementFirst + (command-#MenuCenter)*16
EndProcedure

Procedure.i WindowMenuCommand(wParam.i)
  Protected id.i = wParam & $FFF0
  If id >= #SystemPlacementFirst And id <= WindowMenuId(#MenuRightHalf)
    ProcedureReturn #MenuCenter + (id-#SystemPlacementFirst)/16
  EndIf
EndProcedure

Procedure UpdateWindowMenu(hwnd.i, menu.i)
  Protected info.PowerPilotMonitorInfo, state.i = #MF_GRAYED
  info\cbSize = SizeOf(PowerPilotMonitorInfo)
  If GetMonitorInfo_(MonitorFromWindow_(hwnd,#MONITOR_DEFAULTTONEAREST), @info)
    If info\rcWork\right-info\rcWork\left >= DesktopScaledX(2*(gMinimumClientWidth+20))
      state = #MF_ENABLED
    EndIf
  EndIf
  EnableMenuItem_(menu, WindowMenuId(#MenuLeftHalf), #MF_BYCOMMAND | state)
  EnableMenuItem_(menu, WindowMenuId(#MenuRightHalf), #MF_BYCOMMAND | state)
EndProcedure

Procedure AddWindowMenuItems(hwnd.i)
  Protected menu.i = GetSystemMenu_(hwnd, #False)
  ; GetMenuState returns the unsigned 32-bit value $FFFFFFFF if absent.
  If Not menu Or GetMenuState_(menu, WindowMenuId(#MenuCenter), #MF_BYCOMMAND) <> $FFFFFFFF : ProcedureReturn : EndIf
  InsertMenu_(menu, #SC_CLOSE, #MF_BYCOMMAND | #MF_STRING, WindowMenuId(#MenuDefaultSize), "&Default size")
  InsertMenu_(menu, #SC_CLOSE, #MF_BYCOMMAND | #MF_STRING, WindowMenuId(#MenuCenter), "Center &on screen")
  InsertMenu_(menu, #SC_CLOSE, #MF_BYCOMMAND | #MF_STRING, WindowMenuId(#MenuLeftHalf), "&Left half")
  InsertMenu_(menu, #SC_CLOSE, #MF_BYCOMMAND | #MF_STRING, WindowMenuId(#MenuRightHalf), "Right &half")
  InsertMenu_(menu, #SC_CLOSE, #MF_BYCOMMAND | #MF_SEPARATOR, 0, 0)
  UpdateWindowMenu(hwnd, menu)
EndProcedure

; Alt+V and Alt+T open quick choices under the title bar. Read the current
; selection each time so keyboard commands, Settings and imports agree.
Procedure.i BuildViewMenu(command.i)
  Protected popup.i, i.i, label$, colors.i
  Select command
    Case #MenuView  : popup = #PopupView
    Case #MenuTheme : popup = #PopupTheme
    Default : ProcedureReturn 0
  EndSelect
  If IsMenu(popup) : FreeMenu(popup) : EndIf
  If Not CreatePopupMenu(popup) : ProcedureReturn 0 : EndIf
  Select popup
    Case #PopupView
      MenuItem(#MenuFit, "Fit to window")
      MenuBar()
      For i = 0 To CountString(#TabZoomOptions$, "|")
        MenuItem(#MenuScaleFirst+i, StringField(#TabZoomOptions$, i+1, "|")+"%")
      Next
      If gSettings\TabZoom = #TabZoomFit
        SetMenuItemState(popup, #MenuFit, #True)
      Else
        SetMenuItemState(popup, #MenuScaleFirst+GetGadgetState(#GadgetZoom), #True)
      EndIf
    Case #PopupTheme
      For i = #ThemeModeWindows To #ThemeModeLast
        If i = #ThemeModeTeal : MenuBar() : EndIf
        label$ = ThemeModeName(i)
        If i = #ThemeModeWindows : label$ + " (follow system)" : EndIf
        MenuItem(#MenuThemeFirst+i, label$)
      Next
      MenuBar()
      MenuItem(#MenuMild, "Mild colors")
      MenuItem(#MenuStrong, "Strong colors")
      colors = Bool(gSettings\ThemeMode >= #ThemeModeTeal)
      SetMenuItemState(popup, #MenuThemeFirst+gSettings\ThemeMode, #True)
      SetMenuItemState(popup, #MenuMild, Bool(colors And Not gSettings\StrongColors))
      SetMenuItemState(popup, #MenuStrong, Bool(colors And gSettings\StrongColors))
      DisableMenuItem(popup, #MenuMild, Bool(Not colors))
      DisableMenuItem(popup, #MenuStrong, Bool(Not colors))
  EndSelect
  ProcedureReturn popup
EndProcedure

Procedure ShowViewMenu(command.i)
  Protected popup.i = BuildViewMenu(command), point.POINT
  If popup And ClientToScreen_(WindowID(#WindowMain), @point)
    DisplayPopupMenu(popup, WindowID(#WindowMain), DesktopUnscaledX(point\x), DesktopUnscaledY(point\y))
  EndIf
EndProcedure
; Reflow once per client size and effective scale. Other tabs reflow on demand.
Procedure ApplyMainWindowLayoutScale()
  Protected changed.i, page.i, width.i, height.i, updateFonts.i, fontSize.i
  Protected dpiX.i = DesktopScaledX(100), dpiY.i = DesktopScaledY(100)
  If Not IsWindow(#WindowMain) Or ListSize(gThemePageContainers()) <> #MainTabCount : ProcedureReturn : EndIf
  If IsIconic_(WindowID(#WindowMain)) : ProcedureReturn : EndIf
  width = WindowWidth(#WindowMain) : height = WindowHeight(#WindowMain)
  page = GetGadgetState(#GadgetPanel)+1
  If width <= 0 Or height <= 0 Or page < 1 Or page > #MainTabCount : ProcedureReturn : EndIf
  If width <> gLayoutWidth Or dpiX <> gLayoutDpiX Or dpiY <> gLayoutDpiY
    gTabContentY = LayoutWindowCommands(width)
  EndIf
  Protected zoom.i = EffectiveTabZoom(width, height, gTabContentY)
  updateFonts = Bool(gLayoutZoom <> zoom Or dpiX <> gLayoutDpiX Or dpiY <> gLayoutDpiY)
  changed = Bool(width <> gLayoutWidth Or height <> gLayoutHeight Or updateFonts)
  If changed
    Dim gPageLaidOut.i(#MainTabCount)
  ElseIf gPageLaidOut(page)
    ShowTabPage(page)
    ProcedureReturn
  EndIf
  gPageLaidOut(page) = #True
  gLayoutWidth = width : gLayoutHeight = height
  gLayoutDpiX = dpiX : gLayoutDpiY = dpiY
  ; Save manual column drags against the old scale before changing it.
  If gLayoutZoom And gLayoutZoom <> zoom And gSettings\TabZoom = #TabZoomFit
    CaptureBatteryLogColumnWidths()
  EndIf
  gLayoutZoom = zoom
  gUiScale = gLayoutZoom / 100.0
  If updateFonts
    fontSize = Round(#UiFontBaseSize*gUiScale, #PB_Round_Nearest)
    EnsureUiFonts(fontSize)
    ApplyUiFontsToLayout()
    ApplyBatteryLogColumnWidths()
  EndIf
  If changed : RefreshZoomCaption() : EndIf
  LayoutTabViewport(page-1, width-32, height-gTabContentY-12)
  ShowTabPage(page)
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

Procedure SetTabZoom(value.i)
  If value = gSettings\TabZoom : ProcedureReturn : EndIf
  If value <> #TabZoomFit And Not FindString("|"+#TabZoomOptions$+"|", "|"+Str(value)+"|") : ProcedureReturn : EndIf
  CaptureBatteryLogColumnWidths()
  gSettings\TabZoom = value
  SelectTabZoom()
  ApplyMainWindowLayoutScale()
  SaveSettings()
EndProcedure

Procedure ChangeTabZoom()
  If GetGadgetState(#GadgetZoom) = CountGadgetItems(#GadgetZoom)-1
    SetTabZoom(#TabZoomFit)
  Else
    SetTabZoom(Val(GetGadgetText(#GadgetZoom)))
  EndIf
EndProcedure
