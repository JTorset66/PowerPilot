; UI scaling, custom theme surfaces, popup layout, and process popup chrome.

Procedure.i MainWindowVisible()
  If IsWindow(#WindowMain) = #False
    ProcedureReturn #False
  EndIf
  If gWindowPreparingForDisplay
    ProcedureReturn #True
  EndIf
  ProcedureReturn Bool(IsWindowVisible_(WindowID(#WindowMain)) <> 0)
EndProcedure

Procedure.i EnsureSingleInstance()
  gSingleInstanceMutex = CreateMutex_(0, #True, "Local\PowerPilot.SingleInstance")
  If gSingleInstanceMutex And GetLastError_() = #ERROR_ALREADY_EXISTS
    CloseHandle_(gSingleInstanceMutex)
    gSingleInstanceMutex = 0
    ProcedureReturn #False
  EndIf
  ProcedureReturn #True
EndProcedure

Procedure.i FindRunningPowerPilotWindowCallback(hwnd.i, lParam.i)
  Protected title$ = Space(128)
  If GetWindowText_(hwnd, @title$, 128)
    title$ = Trim(title$)
    If title$ = #AppFullName$ Or Left(title$, Len(#AppName$ + " v")) = #AppName$ + " v"
      gFoundPowerPilotWindow = hwnd
      ProcedureReturn #False
    EndIf
  EndIf
  ProcedureReturn #True
EndProcedure

Procedure.i FindRunningPowerPilotWindow()
  gFoundPowerPilotWindow = 0
  EnumWindows_(@FindRunningPowerPilotWindowCallback(), 0)
  ProcedureReturn gFoundPowerPilotWindow
EndProcedure

Procedure.i SignalRunningInstanceToShow()
  Protected hwnd.i = FindRunningPowerPilotWindow()
  If hwnd
    PostMessage_(hwnd, #WM_POWERPILOT_SHOW, 0, 0)
    ProcedureReturn #True
  EndIf
  ProcedureReturn #False
EndProcedure

Procedure.i BatteryGraphTabVisible()
  If MainWindowVisible() = #False Or IsGadget(#GadgetPanel) = #False
    ProcedureReturn #False
  EndIf
  ProcedureReturn Bool(GetGadgetState(#GadgetPanel) = #TabBatteryGraph)
EndProcedure

Procedure.i BatteryTestTabVisible()
  If MainWindowVisible() = #False Or IsGadget(#GadgetPanel) = #False
    ProcedureReturn #False
  EndIf
  ProcedureReturn Bool(GetGadgetState(#GadgetPanel) = #TabBatteryTest)
EndProcedure

Procedure SetGadgetTextIfChanged(gadget.i, text$)
  If IsGadget(gadget) And GetGadgetText(gadget) <> text$
    SetGadgetText(gadget, text$)
  EndIf
EndProcedure

; Coordinate helpers keep three concerns separate:
; - logical UI scale from the user's window size
; - Windows DPI scale reported by PureBasic/DesktopScaled*
; - drawing stroke scale for canvas content such as the battery graph
Procedure.i UiScaledCoord(value.i, scale.d)
  ProcedureReturn Round(value * scale, #PB_Round_Nearest)
EndProcedure

Procedure.i UiScaleInt(value.i)
  ProcedureReturn UiScaledCoord(value, gUiScale)
EndProcedure

Procedure.i UiDpiScaleX(value.i)
  ProcedureReturn DesktopScaledX(UiScaleInt(value))
EndProcedure

Procedure.i UiDpiScaleY(value.i)
  ProcedureReturn DesktopScaledY(UiScaleInt(value))
EndProcedure

Procedure.d UiDpiStrokeScale()
  ProcedureReturn gUiScale * ((DesktopResolutionX() + DesktopResolutionY()) / 2.0)
EndProcedure

XIncludeFile "PowerPilot_ProcessHandlingCanvas.pb"

Procedure EnsureUiFonts(fontSize.i = #UiFontBaseSize)
  Protected newUi.i
  Protected newBold.i
  Protected oldUi.i
  Protected oldBold.i
  fontSize = ClampInt(fontSize, #UiFontMinSize, #UiFontMaxSize)
  If gUiFontSize <> fontSize Or gFontUi = 0 Or gFontBold = 0
    newUi = LoadFont(#PB_Any, "Segoe UI", fontSize)
    newBold = LoadFont(#PB_Any, "Segoe UI", fontSize, #PB_Font_Bold)
    If newUi And newBold
      oldUi = gFontUi
      oldBold = gFontBold
      gFontUi = newUi
      gFontBold = newBold
      gUiFontSize = fontSize
      If oldUi : FreeFont(oldUi) : EndIf
      If oldBold : FreeFont(oldBold) : EndIf
    Else
      If newUi : FreeFont(newUi) : EndIf
      If newBold : FreeFont(newBold) : EndIf
    EndIf
  EndIf
  If gFontUi
    SetGadgetFont(#PB_Default, FontID(gFontUi))
  EndIf
EndProcedure

; Keep track of bold text when the user changes the tab zoom.
Procedure UseBoldFont(gadget.i)
  If IsGadget(gadget) And gFontBold
    SetGadgetFont(gadget, FontID(gFontBold))
    ForEach gUiBoldHwnds()
      If gUiBoldHwnds() = GadgetID(gadget)
        ProcedureReturn
      EndIf
    Next
    AddElement(gUiBoldHwnds())
    gUiBoldHwnds() = GadgetID(gadget)
  EndIf
EndProcedure

Procedure ApplyUiFontsToLayout()
  If gFontUi = 0
    ProcedureReturn
  EndIf
  ForEach gUiLayout()
    If IsWindow_(gUiLayout()\Hwnd)
      If gUiLayout()\Page = 0 And gFontShell
        SendMessage_(gUiLayout()\Hwnd, #WM_SETFONT, FontID(gFontShell), #False)
      Else
        SendMessage_(gUiLayout()\Hwnd, #WM_SETFONT, FontID(gFontUi), #False)
      EndIf
    EndIf
  Next
  If gFontBold
    ForEach gUiBoldHwnds()
      If IsWindow_(gUiBoldHwnds())
        SendMessage_(gUiBoldHwnds(), #WM_SETFONT, FontID(gFontBold), #True)
      EndIf
    Next
  EndIf
EndProcedure

; Only remember handles for theme and font changes. The layout is calculated
; from logical page dimensions, never from previous device-pixel rectangles.
Procedure.i StoreUiChildLayoutCallback(hwnd.i, lParam.i)
  AddElement(gUiLayout())
  gUiLayout()\Hwnd = hwnd
  gUiLayout()\Gadget = GetDlgCtrlID_(hwnd)
  gUiLayout()\Parent = GetParent_(hwnd)
  ForEach gThemePageContainers()
    If GadgetID(gThemePageContainers()) = hwnd Or IsChild_(GadgetID(gThemePageContainers()), hwnd)
      gUiLayout()\Page = ListIndex(gThemePageContainers()) + 1
      Break
    EndIf
  Next
  ProcedureReturn #True
EndProcedure

Procedure StoreUiBaseLayout()
  ClearList(gUiLayout())
  gLayoutWidth = 0
  gLayoutHeight = 0
  gThemeInitialized = #False
  EnumChildWindows_(WindowID(#WindowMain), @StoreUiChildLayoutCallback(), 0)
EndProcedure

Procedure ApplyPlanListColumnWidths()
  Protected planWidth.i
  Protected installedWidth.i
  Protected purposeWidth.i
  Protected client.RECT
  If IsGadget(#GadgetPlanList) = #False
    ProcedureReturn
  EndIf
  ; The Purpose text is the useful part of this list, so it receives all spare
  ; width after the fixed Plan and Installed columns are sized for their labels.
  GetClientRect_(GadgetID(#GadgetPlanList), @client)
  planWidth = UiScaledCoord(156, gUiScale)
  installedWidth = UiScaledCoord(80, gUiScale)
  purposeWidth = DesktopUnscaledX(client\right) - planWidth - installedWidth - 1
  If purposeWidth < UiScaledCoord(96, gUiScale)
    purposeWidth = UiScaledCoord(96, gUiScale)
  EndIf
  SetGadgetItemAttribute(#GadgetPlanList, #PB_Ignore, #PB_ListIcon_ColumnWidth, planWidth, 0)
  SetGadgetItemAttribute(#GadgetPlanList, #PB_Ignore, #PB_ListIcon_ColumnWidth, installedWidth, 1)
  SetGadgetItemAttribute(#GadgetPlanList, #PB_Ignore, #PB_ListIcon_ColumnWidth, purposeWidth, 2)
EndProcedure


Procedure ApplyPanelTabSpacing(width.i)
  Protected paddingX.i = DesktopScaledX(10)
  Protected paddingY.i = DesktopScaledY(7)
  If IsGadget(#GadgetPanel) = #False
    ProcedureReturn
  EndIf
  ; Allow closer captions in a narrow window. Windows still measures and
  ; wraps the labels in the shell font at the current display scale.
  If width < #MainWindowBaseWidth : paddingX = DesktopScaledX(6) : EndIf
  ; TCM_SETMINTABWIDTH keeps short titles such as Log from taking as
  ; much space as longer ones when the header is narrow.
  SendMessage_(GadgetID(#GadgetPanel), $1331, 0, DesktopScaledX(46))
  SendMessage_(GadgetID(#GadgetPanel), $132B, 0, (paddingX & $FFFF) | ((paddingY & $FFFF) << 16))
  InvalidateRect_(GadgetID(#GadgetPanel), 0, #True)
EndProcedure

Procedure BeginThemeTab()
  Protected container.i
  container = ScrollAreaGadget(#PB_Any, 0, 0, 600, 400, 600, 400, 32, #PB_ScrollArea_BorderLess)
  AddElement(gThemePageContainers())
  gThemePageContainers() = container
  HideGadget(container, #True)
EndProcedure

Procedure.s PanelTabTitle(index.i)
  Select index
    Case 0 : ProcedureReturn "Overview"
    Case 1 : ProcedureReturn "Plans"
    Case 2 : ProcedureReturn "Battery saver"
    Case 3 : ProcedureReturn "Log"
    Case 4 : ProcedureReturn "Graph"
    Case 5 : ProcedureReturn "Stats"
    Case 6 : ProcedureReturn "Power use"
    Case 7 : ProcedureReturn "Battery test"
    Case 8 : ProcedureReturn "About"
    Case #TabSettings : ProcedureReturn "Settings"
  EndSelect
  ProcedureReturn ""
EndProcedure

; Windows measures and hit-tests each caption. Only the header is painted
; here. Each full-width page paints its own background and sections.
Procedure PaintPanelTabs(hwnd.i, dc.i)
  Protected saved.i, rc.RECT, item.RECT, title$, i.i
  Protected active.i = SendMessage_(hwnd, #TCM_GETCURSEL, 0, 0)
  Protected focus.i = -1, mid.i, span.i = DesktopScaledX(14)
  Protected corner.i = DesktopScaledX(12), accent.i = DesktopScaledY(2)
  Protected brush.i = GetStockObject_(#DC_BRUSH)
  If Not dc : ProcedureReturn : EndIf
  saved = SaveDC_(dc)
  GetClientRect_(hwnd,@rc)
  SelectObject_(dc, GetStockObject_(#NULL_PEN))
  SelectObject_(dc, brush)
  SetDCBrushColor_(dc, gThemeBackColor)
  FillRect_(dc, @rc, brush)
  SetBkMode_(dc, #TRANSPARENT)
  If gFontShell : SelectObject_(dc, FontID(gFontShell)) : EndIf
  If GetFocus_() = hwnd And (SendMessage_(hwnd,#WM_QUERYUISTATE,0,0) & #UISF_HIDEFOCUS) = 0
    focus = SendMessage_(hwnd,#TCM_GETCURFOCUS,0,0)
  EndIf
  For i = 0 To SendMessage_(hwnd,#TCM_GETITEMCOUNT,0,0)-1
    If Not SendMessage_(hwnd,#TCM_GETITEMRECT,i,@item) Or Not RectVisible_(dc,@item) : Continue : EndIf
    title$ = PanelTabTitle(i)
    If i = active
      SetDCBrushColor_(dc, gThemeSectionColor)
      RoundRect_(dc, item\left, item\top, item\right, item\bottom, corner, corner)
      mid = (item\left + item\right)/2
      SetDCBrushColor_(dc, gThemeAccentColor)
      RoundRect_(dc, mid-span, item\bottom-accent, mid+span, item\bottom, accent, accent)
      SetTextColor_(dc, gThemeTextColor)
    Else
      SetTextColor_(dc, gThemeSubtleTextColor)
    EndIf
    DrawText_(dc, title$, Len(title$), @item, #DT_CENTER | #DT_VCENTER | #DT_SINGLELINE)
    If i = focus
      InflateRect_(@item,-accent*2,-accent*2)
      DrawFocusRect_(dc,@item)
    EndIf
  Next
  RestoreDC_(dc,saved)
EndProcedure

; Paint on the scroll area's own background. No canvas sits above a
; control or intercepts mouse input, focus, tooltips or wheel messages.
Procedure PaintRoundedPanel(dc.i, *box.RECT, radius.i, stroke.i, edge.i, fill.i, shadow.i)
  Protected d.i = radius*2
  With *box
    SetDCBrushColor_(dc, gThemeShadowColor)
    RoundRect_(dc, \left, \top+shadow, \right, \bottom+shadow, d, d)
    SetDCBrushColor_(dc, edge)
    RoundRect_(dc, \left, \top, \right, \bottom, d, d)
    SetDCBrushColor_(dc, fill)
    RoundRect_(dc, \left+stroke, \top+stroke, \right-stroke, \bottom-stroke, d-2*stroke, d-2*stroke)
  EndWith
EndProcedure

; Draw just beyond the control edge on its parent. Leave native focus
; rings, text, keyboard behavior and button states untouched.
Procedure PaintControlOutlines(page.i, dc.i)
  Protected *surface.TabPageSurface = @gTabSurfaces(page)
  Protected rc.RECT, edge.i = ClampInt(DesktopScaledX(2)/2, 1, 3)
  ForEach *surface\Controls()
    rc = *surface\Controls()\Bounds
    InflateRect_(@rc, edge, edge)
    If Not RectVisible_(dc, @rc) : Continue : EndIf
    If IsWindowEnabled_(*surface\Controls()\Hwnd)
      SetDCBrushColor_(dc, gThemeControlEdge)
    Else
      SetDCBrushColor_(dc, gThemeRuleColor)
    EndIf
    RoundRect_(dc, rc\left, rc\top, rc\right+1, rc\bottom+1, edge*4, edge*4)
  Next
EndProcedure

Procedure PaintTabSurface(page.i, dc.i)
  Protected *surface.TabPageSurface = @gTabSurfaces(page)
  Protected rc.RECT, rule.RECT, saved.i
  Protected edge.i = ClampInt(DesktopScaledX(1),1,3)
  Protected thin.i = ClampInt(DesktopScaledX(2)/2,1,3)
  Protected accent.i = ClampInt(UiDpiScaleY(2),2,6)
  Protected radius.i = UiDpiScaleX(9)
  Protected brush.i = GetStockObject_(#DC_BRUSH)
  If dc = 0 : ProcedureReturn : EndIf
  saved = SaveDC_(dc)
  SelectObject_(dc, GetStockObject_(#NULL_PEN))
  SelectObject_(dc, brush)
  GetClientRect_(*surface\Host, @rc)
  SetDCBrushColor_(dc, gThemeBackColor)
  FillRect_(dc, @rc, brush)
  If *surface\Bounds\right > 0
    PaintRoundedPanel(dc, @*surface\Bounds, UiDpiScaleX(16), edge, gThemePageEdge, gThemePageColor, thin)
    ForEach gThemeFrames()
      If gThemeFrames()\Page <> page : Continue : EndIf
      rc = gThemeFrames()\Bounds
      If Not RectVisible_(dc,@rc) : Continue : EndIf
      PaintRoundedPanel(dc, @rc, radius, edge, gThemeSectionEdge, gThemeSectionColor, thin)
      rule\left = rc\left + *surface\Inset
      rule\right = rc\right - *surface\Inset
      rule\top = rc\top + UiDpiScaleY(35)
      rule\bottom = rule\top + thin
      SetDCBrushColor_(dc, gThemeRuleColor)
      FillRect_(dc, @rule, brush)
      SetDCBrushColor_(dc, gThemeAccentColor)
      RoundRect_(dc, rule\left, rule\top, rule\left+UiDpiScaleX(28), rule\top+accent, accent, accent)
    Next
    PaintControlOutlines(page, dc)
  EndIf
  RestoreDC_(dc, saved)
EndProcedure

Procedure DrawThemeFrames(page.i = 0)
  If page = 0 And IsGadget(#GadgetPanel) : page = GetGadgetState(#GadgetPanel)+1 : EndIf
  If page >= 1 And page <= #MainTabCount And gTabSurfaces(page)\Host
    InvalidateRect_(gTabSurfaces(page)\Host, 0, #True)
  EndIf
EndProcedure

Procedure DrawThemeSurfaces(drawGraph.i = #True)
  If drawGraph And BatteryGraphTabVisible() And IsGadget(#GadgetBatteryGraph)
    DrawBatteryGraph()
  EndIf
  DrawThemeFrames()
EndProcedure

Procedure SetThemeFrameTitle(gadget.i, title$)
  If GetGadgetText(gadget) <> title$ : SetGadgetText(gadget, title$) : EndIf
EndProcedure

Procedure.i WindowsAppsUseDarkTheme()
  Protected key.i
  Protected value.l = 1
  Protected valueType.l
  Protected valueSize.l = SizeOf(value)
  Protected result.i = #False
  If RegOpenKeyEx_(#HKEY_CURRENT_USER, "Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", 0, #KEY_QUERY_VALUE, @key) = #ERROR_SUCCESS
    If RegQueryValueEx_(key, "AppsUseLightTheme", 0, @valueType, @value, @valueSize) = #ERROR_SUCCESS And valueType = #REG_DWORD
      result = Bool(value = 0)
    EndIf
    RegCloseKey_(key)
  EndIf
  ProcedureReturn result
EndProcedure

Procedure.i ThemeUsesDarkMode()
  If gSettings\ThemeMode = #ThemeModeWindows : ProcedureReturn WindowsAppsUseDarkTheme() : EndIf
  ProcedureReturn Bool(gSettings\ThemeMode = #ThemeModeDark)
EndProcedure

Procedure.s ThemeModeName(mode.i)
  ProcedureReturn StringField(#ThemeNames$, ClampInt(mode, #ThemeModeWindows, #ThemeModeLast)+1, "|")
EndProcedure

Procedure.i ThemeBlend(base.i, tint.i, percent.i)
  Protected rest.i = 100-percent
  ProcedureReturn RGB((Red(base)*rest + Red(tint)*percent)/100,
                      (Green(base)*rest + Green(tint)*percent)/100,
                      (Blue(base)*rest + Blue(tint)*percent)/100)
EndProcedure

; Coinflip's seven color families use dark ink on paper. Tint the surrounds
; and dividers more strongly than the reading surfaces. Native Windows modes
; keep their own contrast and ignore the strength preference.
Procedure ApplyColorPalette()
  Protected tint.i, ink.i, accent.i, paper.i = RGB(255,255,255)
  Protected strength.i = 1 + Bool(gSettings\StrongColors)
  Select gSettings\ThemeMode
    Case #ThemeModeTeal
      tint = RGB(0,176,171) : ink = RGB(24,44,66) : accent = RGB(0,96,99)
    Case #ThemeModeSky
      tint = RGB(24,130,240) : ink = RGB(27,54,87) : accent = RGB(0,74,151)
    Case #ThemeModeSage
      tint = RGB(41,171,94) : ink = RGB(34,62,51) : accent = RGB(16,87,48)
    Case #ThemeModeLavender
      tint = RGB(141,73,235) : ink = RGB(54,41,79) : accent = RGB(90,37,152)
    Case #ThemeModeRose
      tint = RGB(236,59,120) : ink = RGB(80,43,60) : accent = RGB(148,19,73)
    Case #ThemeModePeach
      tint = RGB(255,117,56) : ink = RGB(79,52,41) : accent = RGB(151,46,13)
    Case #ThemeModeAmber
      tint = RGB(255,177,0) : ink = RGB(69,48,13) : accent = RGB(125,69,0)
    Default
      ProcedureReturn
  EndSelect
  gThemeTextColor = ink
  gThemeSubtleTextColor = ThemeBlend(ink, paper, 18)
  gThemeAccentColor = accent
  gThemeBackColor = ThemeBlend(RGB(244,247,251), tint, 6*strength)
  gThemePageColor = ThemeBlend(paper, tint, 12*strength)
  gThemePageEdge = ThemeBlend(paper, accent, 36+10*strength)
  gThemeSectionEdge = ThemeBlend(paper, accent, 26+10*strength)
  gThemeRuleColor = ThemeBlend(paper, accent, 16+10*strength)
  gThemeShadowColor = ThemeBlend(gThemePageColor, ink, 6+4*strength)
  gThemeBorderColor = gThemePageEdge
  gThemeControlEdge = ThemeBlend(paper, accent, 52+8*strength)
  gThemeRowEven = ThemeBlend(paper, tint, 3*strength)
  gThemeRowOdd = ThemeBlend(paper, tint, 7+7*strength)
  gThemeListHeader = ThemeBlend(paper, tint, 14+9*strength)
  gThemeTabRestColor = gThemeBackColor
EndProcedure

Procedure ApplyWindowTitleTheme(hwnd.i, dark.i)
  Protected library.i
  Protected value.l = Bool(dark)
  Protected corner.l = 2
  Protected backdrop.l = 2
  Protected captionColor.l
  Protected textColor.l
  Protected borderColor.l
  If hwnd = 0
    ProcedureReturn
  EndIf
  library = OpenLibrary(#PB_Any, "dwmapi.dll")
  If library
    If CallFunction(library, "DwmSetWindowAttribute", hwnd, 20, @value, SizeOf(value)) <> 0
      CallFunction(library, "DwmSetWindowAttribute", hwnd, 19, @value, SizeOf(value))
    EndIf
    captionColor = gThemeBackColor
    textColor = gThemeTextColor
    borderColor = gThemeBorderColor
    If gSettings\ThemeMode >= #ThemeModeTeal
      captionColor = gThemeTextColor
      textColor = RGB(255,255,255)
    EndIf
    ; Windows 11 honors these as rounded-corner/title/backdrop hints. Older
    ; builds ignore them, leaving the normal native frame in place.
    CallFunction(library, "DwmSetWindowAttribute", hwnd, 33, @corner, SizeOf(corner))
    CallFunction(library, "DwmSetWindowAttribute", hwnd, 34, @borderColor, SizeOf(borderColor))
    CallFunction(library, "DwmSetWindowAttribute", hwnd, 35, @captionColor, SizeOf(captionColor))
    CallFunction(library, "DwmSetWindowAttribute", hwnd, 36, @textColor, SizeOf(textColor))
    CallFunction(library, "DwmSetWindowAttribute", hwnd, 38, @backdrop, SizeOf(backdrop))
    CloseLibrary(library)
  EndIf
EndProcedure

Procedure ApplyThemeFieldGadget(gadget.i, dark.i)
  If IsGadget(gadget) = #False
    ProcedureReturn
  EndIf
  If dark
    SetGadgetColor(gadget, #PB_Gadget_BackColor, gThemeFieldBackColor)
    SetGadgetColor(gadget, #PB_Gadget_FrontColor, gThemeTextColor)
  Else
    SetGadgetColor(gadget, #PB_Gadget_BackColor, #PB_Default)
    SetGadgetColor(gadget, #PB_Gadget_FrontColor, #PB_Default)
  EndIf
EndProcedure

Procedure CenterPopupOverMain(window.i)
  Protected childHwnd.i
  Protected parentHwnd.i
  Protected childRc.RECT
  Protected parentRc.RECT
  Protected monitorInfo.PowerPilotMonitorInfo
  Protected monitor.i
  Protected workWidth.i
  Protected workHeight.i
  Protected childWidth.i
  Protected childHeight.i
  Protected x.i
  Protected y.i
  If IsWindow(window) = #False Or IsWindow(#WindowMain) = #False
    ProcedureReturn
  EndIf
  childHwnd = WindowID(window)
  parentHwnd = WindowID(#WindowMain)
  If GetWindowRect_(childHwnd, @childRc) = #False Or GetWindowRect_(parentHwnd, @parentRc) = #False
    ProcedureReturn
  EndIf
  childWidth = childRc\right - childRc\left
  childHeight = childRc\bottom - childRc\top
  If childWidth <= 0 Or childHeight <= 0
    ProcedureReturn
  EndIf
  x = parentRc\left + ((parentRc\right - parentRc\left) - childWidth) / 2
  y = parentRc\top + ((parentRc\bottom - parentRc\top) - childHeight) / 2

  monitor = MonitorFromWindow_(parentHwnd, #MONITOR_DEFAULTTONEAREST)
  If monitor
    monitorInfo\cbSize = SizeOf(PowerPilotMonitorInfo)
    If GetMonitorInfo_(monitor, @monitorInfo)
      workWidth = monitorInfo\rcWork\right - monitorInfo\rcWork\left
      workHeight = monitorInfo\rcWork\bottom - monitorInfo\rcWork\top
      If workWidth > 0
        If childWidth >= workWidth
          x = monitorInfo\rcWork\left
        ElseIf x < monitorInfo\rcWork\left
          x = monitorInfo\rcWork\left
        ElseIf x + childWidth > monitorInfo\rcWork\right
          x = monitorInfo\rcWork\right - childWidth
        EndIf
      EndIf
      If workHeight > 0
        If childHeight >= workHeight
          y = monitorInfo\rcWork\top
        ElseIf y < monitorInfo\rcWork\top
          y = monitorInfo\rcWork\top
        ElseIf y + childHeight > monitorInfo\rcWork\bottom
          y = monitorInfo\rcWork\bottom - childHeight
        EndIf
      EndIf
    EndIf
  EndIf
  SetWindowPos_(childHwnd, 0, x, y, 0, 0, #SWP_NOSIZE | #SWP_NOZORDER | #SWP_NOACTIVATE)
EndProcedure

Procedure LayoutBatteryCompareWindow()
  If IsWindow(#WindowBatteryCompare) = #False
    ProcedureReturn
  EndIf
  ResizeWindow(#WindowBatteryCompare, #PB_Ignore, #PB_Ignore, 474, 294)
  If gFontShell
    If IsGadget(#GadgetBatteryCompareInfo) : SetGadgetFont(#GadgetBatteryCompareInfo, FontID(gFontShell)) : EndIf
    If IsGadget(#GadgetBatteryCompareStage) : SetGadgetFont(#GadgetBatteryCompareStage, FontID(gFontShell)) : EndIf
    If IsGadget(#GadgetBatteryCompareCountdown) : SetGadgetFont(#GadgetBatteryCompareCountdown, FontID(gFontShell)) : EndIf
    If IsGadget(#GadgetBatteryCompareCancel) : SetGadgetFont(#GadgetBatteryCompareCancel, FontID(gFontShell)) : EndIf
  EndIf
  If IsGadget(#GadgetBatteryCompareInfo) : ResizeGadget(#GadgetBatteryCompareInfo, 16, 18, 442, 142) : EndIf
  If IsGadget(#GadgetBatteryCompareStage) : ResizeGadget(#GadgetBatteryCompareStage, 16, 174, 442, 28) : EndIf
  If IsGadget(#GadgetBatteryCompareCountdown) : ResizeGadget(#GadgetBatteryCompareCountdown, 16, 210, 442, 28) : EndIf
  If IsGadget(#GadgetBatteryCompareCancel) : ResizeGadget(#GadgetBatteryCompareCancel, 340, 248, 104, 28) : EndIf
  CenterPopupOverMain(#WindowBatteryCompare)
EndProcedure

Procedure ApplyBatteryCompareWindowTheme()
  Protected dark.i = Bool(gThemeDarkActive)
  Protected themeLibrary.i
  Protected darkTheme$ = "DarkMode_Explorer"
  Protected emptyTheme$ = ""
  If IsWindow(#WindowBatteryCompare) = #False
    ProcedureReturn
  EndIf

  LayoutBatteryCompareWindow()
  SetWindowColor(#WindowBatteryCompare, gThemeBackColor)
  ApplyWindowTitleTheme(WindowID(#WindowBatteryCompare), dark)
  SubclassThemePage(WindowID(#WindowBatteryCompare))

  themeLibrary = OpenLibrary(#PB_Any, "uxtheme.dll")
  If themeLibrary
    If dark
      CallFunction(themeLibrary, "SetWindowTheme", GadgetID(#GadgetBatteryCompareInfo), @emptyTheme$, @emptyTheme$)
      CallFunction(themeLibrary, "SetWindowTheme", GadgetID(#GadgetBatteryCompareStage), @emptyTheme$, @emptyTheme$)
      CallFunction(themeLibrary, "SetWindowTheme", GadgetID(#GadgetBatteryCompareCountdown), @emptyTheme$, @emptyTheme$)
      CallFunction(themeLibrary, "SetWindowTheme", GadgetID(#GadgetBatteryCompareCancel), @darkTheme$, 0)
    Else
      CallFunction(themeLibrary, "SetWindowTheme", GadgetID(#GadgetBatteryCompareInfo), 0, 0)
      CallFunction(themeLibrary, "SetWindowTheme", GadgetID(#GadgetBatteryCompareStage), 0, 0)
      CallFunction(themeLibrary, "SetWindowTheme", GadgetID(#GadgetBatteryCompareCountdown), 0, 0)
      CallFunction(themeLibrary, "SetWindowTheme", GadgetID(#GadgetBatteryCompareCancel), 0, 0)
    EndIf
    CloseLibrary(themeLibrary)
  EndIf

  If dark
    SetGadgetColor(#GadgetBatteryCompareInfo, #PB_Gadget_FrontColor, gThemeTextColor)
    SetGadgetColor(#GadgetBatteryCompareInfo, #PB_Gadget_BackColor, gThemeBackColor)
    SetGadgetColor(#GadgetBatteryCompareStage, #PB_Gadget_FrontColor, gThemeTextColor)
    SetGadgetColor(#GadgetBatteryCompareStage, #PB_Gadget_BackColor, gThemeBackColor)
    SetGadgetColor(#GadgetBatteryCompareCountdown, #PB_Gadget_FrontColor, gThemeSubtleTextColor)
    SetGadgetColor(#GadgetBatteryCompareCountdown, #PB_Gadget_BackColor, gThemeBackColor)
  Else
    SetGadgetColor(#GadgetBatteryCompareInfo, #PB_Gadget_FrontColor, #PB_Default)
    SetGadgetColor(#GadgetBatteryCompareInfo, #PB_Gadget_BackColor, #PB_Default)
    SetGadgetColor(#GadgetBatteryCompareStage, #PB_Gadget_FrontColor, #PB_Default)
    SetGadgetColor(#GadgetBatteryCompareStage, #PB_Gadget_BackColor, #PB_Default)
    SetGadgetColor(#GadgetBatteryCompareCountdown, #PB_Gadget_FrontColor, #PB_Default)
    SetGadgetColor(#GadgetBatteryCompareCountdown, #PB_Gadget_BackColor, #PB_Default)
  EndIf
  RedrawWindow_(WindowID(#WindowBatteryCompare), 0, 0, #RDW_INVALIDATE | #RDW_ERASE | #RDW_ALLCHILDREN | #RDW_UPDATENOW)
EndProcedure

Procedure LayoutThemedNoticeWindow()
  If IsWindow(#WindowThemedNotice) = #False
    ProcedureReturn
  EndIf
  ResizeWindow(#WindowThemedNotice, #PB_Ignore, #PB_Ignore, 440, 158)
  If gFontShell
    If IsGadget(#GadgetThemedNoticeMessage) : SetGadgetFont(#GadgetThemedNoticeMessage, FontID(gFontShell)) : EndIf
    If IsGadget(#GadgetThemedNoticeOk) : SetGadgetFont(#GadgetThemedNoticeOk, FontID(gFontShell)) : EndIf
  EndIf
  If IsGadget(#GadgetThemedNoticeMessage) : ResizeGadget(#GadgetThemedNoticeMessage, 24, 34, 392, 48) : EndIf
  If IsGadget(#GadgetThemedNoticeOk) : ResizeGadget(#GadgetThemedNoticeOk, 324, 104, 92, 28) : EndIf
  CenterPopupOverMain(#WindowThemedNotice)
EndProcedure

Procedure ApplyThemedNoticeWindowTheme()
  Protected dark.i = Bool(gThemeDarkActive)
  Protected themeLibrary.i
  Protected darkTheme$ = "DarkMode_Explorer"
  Protected emptyTheme$ = ""
  If IsWindow(#WindowThemedNotice) = #False
    ProcedureReturn
  EndIf

  LayoutThemedNoticeWindow()
  SetWindowColor(#WindowThemedNotice, gThemeBackColor)
  ApplyWindowTitleTheme(WindowID(#WindowThemedNotice), dark)
  SubclassThemePage(WindowID(#WindowThemedNotice))

  themeLibrary = OpenLibrary(#PB_Any, "uxtheme.dll")
  If themeLibrary
    If dark
      CallFunction(themeLibrary, "SetWindowTheme", GadgetID(#GadgetThemedNoticeMessage), @emptyTheme$, @emptyTheme$)
      CallFunction(themeLibrary, "SetWindowTheme", GadgetID(#GadgetThemedNoticeOk), @darkTheme$, 0)
    Else
      CallFunction(themeLibrary, "SetWindowTheme", GadgetID(#GadgetThemedNoticeMessage), 0, 0)
      CallFunction(themeLibrary, "SetWindowTheme", GadgetID(#GadgetThemedNoticeOk), 0, 0)
    EndIf
    CloseLibrary(themeLibrary)
  EndIf

  If dark
    SetGadgetColor(#GadgetThemedNoticeMessage, #PB_Gadget_FrontColor, gThemeTextColor)
    SetGadgetColor(#GadgetThemedNoticeMessage, #PB_Gadget_BackColor, gThemeBackColor)
  Else
    SetGadgetColor(#GadgetThemedNoticeMessage, #PB_Gadget_FrontColor, #PB_Default)
    SetGadgetColor(#GadgetThemedNoticeMessage, #PB_Gadget_BackColor, #PB_Default)
  EndIf
  RedrawWindow_(WindowID(#WindowThemedNotice), 0, 0, #RDW_INVALIDATE | #RDW_ERASE | #RDW_ALLCHILDREN | #RDW_UPDATENOW)
EndProcedure

Procedure ShowThemedInfo(message$)
  If IsWindow(#WindowThemedNotice)
    SetGadgetTextIfChanged(#GadgetThemedNoticeMessage, message$)
    HideWindow(#WindowThemedNotice, #False)
    LayoutThemedNoticeWindow()
    ApplyThemedNoticeWindowTheme()
    SetActiveWindow(#WindowThemedNotice)
    ProcedureReturn
  EndIf

  OpenWindow(#WindowThemedNotice, 0, 0, 440, 158, #AppName$, #PB_Window_SystemMenu | #PB_Window_WindowCentered, WindowID(#WindowMain))
  TextGadget(#GadgetThemedNoticeMessage, 24, 34, 392, 48, message$)
  ButtonGadget(#GadgetThemedNoticeOk, 324, 104, 92, 28, "OK")
  LayoutThemedNoticeWindow()
  ApplyThemedNoticeWindowTheme()
  SetActiveGadget(#GadgetThemedNoticeOk)
EndProcedure

Procedure LayoutProcessHandlingWindow()
  If IsWindow(#WindowProcessHandling) = #False
    ProcedureReturn
  EndIf
  ResizeWindow(#WindowProcessHandling, #PB_Ignore, #PB_Ignore, 860, 458)
  If gFontShell
    If IsGadget(#GadgetProcessHandlingInfo) : SetGadgetFont(#GadgetProcessHandlingInfo, FontID(gFontShell)) : EndIf
    If IsGadget(#GadgetProcessHandlingStatus) : SetGadgetFont(#GadgetProcessHandlingStatus, FontID(gFontShell)) : EndIf
    If IsGadget(#GadgetProcessHandlingList) : SetGadgetFont(#GadgetProcessHandlingList, FontID(gFontShell)) : EndIf
    If IsGadget(#GadgetProcessHandlingRefresh) : SetGadgetFont(#GadgetProcessHandlingRefresh, FontID(gFontShell)) : EndIf
    If IsGadget(#GadgetProcessHandlingClose) : SetGadgetFont(#GadgetProcessHandlingClose, FontID(gFontShell)) : EndIf
  EndIf
  If IsGadget(#GadgetProcessHandlingInfo) : ResizeGadget(#GadgetProcessHandlingInfo, 18, 16, 824, 48) : EndIf
  If IsGadget(#GadgetProcessHandlingList) : ResizeGadget(#GadgetProcessHandlingList, 18, 78, 824, 286) : EndIf
  If IsGadget(#GadgetProcessHandlingStatus) : ResizeGadget(#GadgetProcessHandlingStatus, 18, 376, 824, 22) : EndIf
  If IsGadget(#GadgetProcessHandlingRefresh) : ResizeGadget(#GadgetProcessHandlingRefresh, 618, 414, 104, 28) : EndIf
  If IsGadget(#GadgetProcessHandlingClose) : ResizeGadget(#GadgetProcessHandlingClose, 738, 414, 104, 28) : EndIf
  LayoutProcessHandlingSpinner()
  If IsGadget(#GadgetProcessHandlingList)
    DrawProcessHandlingCanvas()
  EndIf
  CenterPopupOverMain(#WindowProcessHandling)
EndProcedure

Procedure ApplyProcessHandlingWindowTheme()
  Protected dark.i = Bool(gThemeDarkActive)
  Protected themeLibrary.i
  Protected darkTheme$ = "DarkMode_Explorer"
  Protected emptyTheme$ = ""
  If IsWindow(#WindowProcessHandling) = #False
    ProcedureReturn
  EndIf

  LayoutProcessHandlingWindow()
  SetWindowColor(#WindowProcessHandling, gThemeBackColor)
  ApplyWindowTitleTheme(WindowID(#WindowProcessHandling), dark)
  SubclassThemePage(WindowID(#WindowProcessHandling))

  themeLibrary = OpenLibrary(#PB_Any, "uxtheme.dll")
  If themeLibrary
    If dark
      If IsGadget(#GadgetProcessHandlingInfo) : CallFunction(themeLibrary, "SetWindowTheme", GadgetID(#GadgetProcessHandlingInfo), @emptyTheme$, @emptyTheme$) : EndIf
      If IsGadget(#GadgetProcessHandlingStatus) : CallFunction(themeLibrary, "SetWindowTheme", GadgetID(#GadgetProcessHandlingStatus), @emptyTheme$, @emptyTheme$) : EndIf
      If IsGadget(#GadgetProcessHandlingRefresh) : CallFunction(themeLibrary, "SetWindowTheme", GadgetID(#GadgetProcessHandlingRefresh), @darkTheme$, 0) : EndIf
      If IsGadget(#GadgetProcessHandlingClose) : CallFunction(themeLibrary, "SetWindowTheme", GadgetID(#GadgetProcessHandlingClose), @darkTheme$, 0) : EndIf
    Else
      If IsGadget(#GadgetProcessHandlingInfo) : CallFunction(themeLibrary, "SetWindowTheme", GadgetID(#GadgetProcessHandlingInfo), 0, 0) : EndIf
      If IsGadget(#GadgetProcessHandlingStatus) : CallFunction(themeLibrary, "SetWindowTheme", GadgetID(#GadgetProcessHandlingStatus), 0, 0) : EndIf
      If IsGadget(#GadgetProcessHandlingRefresh) : CallFunction(themeLibrary, "SetWindowTheme", GadgetID(#GadgetProcessHandlingRefresh), 0, 0) : EndIf
      If IsGadget(#GadgetProcessHandlingClose) : CallFunction(themeLibrary, "SetWindowTheme", GadgetID(#GadgetProcessHandlingClose), 0, 0) : EndIf
    EndIf
    CloseLibrary(themeLibrary)
  EndIf

  If dark
    If IsGadget(#GadgetProcessHandlingInfo)
      SetGadgetColor(#GadgetProcessHandlingInfo, #PB_Gadget_FrontColor, gThemeTextColor)
      SetGadgetColor(#GadgetProcessHandlingInfo, #PB_Gadget_BackColor, gThemeBackColor)
    EndIf
    If IsGadget(#GadgetProcessHandlingStatus)
      SetGadgetColor(#GadgetProcessHandlingStatus, #PB_Gadget_FrontColor, gThemeSubtleTextColor)
      SetGadgetColor(#GadgetProcessHandlingStatus, #PB_Gadget_BackColor, gThemeBackColor)
    EndIf
  Else
    If IsGadget(#GadgetProcessHandlingInfo)
      SetGadgetColor(#GadgetProcessHandlingInfo, #PB_Gadget_FrontColor, #PB_Default)
      SetGadgetColor(#GadgetProcessHandlingInfo, #PB_Gadget_BackColor, #PB_Default)
    EndIf
    If IsGadget(#GadgetProcessHandlingStatus)
      SetGadgetColor(#GadgetProcessHandlingStatus, #PB_Gadget_FrontColor, #PB_Default)
      SetGadgetColor(#GadgetProcessHandlingStatus, #PB_Gadget_BackColor, #PB_Default)
    EndIf
  EndIf
  DrawProcessHandlingCanvas()
  If gProcessHandlingScanning
    ProcessHandlingSpinnerPulse()
  EndIf
  RedrawWindow_(WindowID(#WindowProcessHandling), 0, 0, #RDW_INVALIDATE | #RDW_ERASE | #RDW_ALLCHILDREN | #RDW_UPDATENOW)
EndProcedure

Procedure ShowProcessHandlingWindow()
  Protected info$
  If IsWindow(#WindowProcessHandling)
    HideWindow(#WindowProcessHandling, #False)
    LayoutProcessHandlingWindow()
    ApplyProcessHandlingWindowTheme()
    SetActiveWindow(#WindowProcessHandling)
    EnsureProcessEcoWorker()
    StartProcessHandlingScan()
    ProcedureReturn
  EndIf

  OpenWindow(#WindowProcessHandling, 0, 0, 860, 458, "PowerPilot Process Handling", #PB_Window_SystemMenu | #PB_Window_WindowCentered, WindowID(#WindowMain))
  info$ = "Sample processes, then use User slow or Keep off for user control." + #CRLF$
  info$ + "Approve UAC once for protected processes; Auto and Other are observed states."
  TextGadget(#GadgetProcessHandlingInfo, 18, 16, 824, 48, info$)
  CanvasGadget(#GadgetProcessHandlingList, 18, 78, 824, 286, #PB_Canvas_Keyboard)
  TextGadget(#GadgetProcessHandlingStatus, 18, 376, 824, 22, "")
  ButtonGadget(#GadgetProcessHandlingRefresh, 618, 414, 104, 28, "Refresh")
  ButtonGadget(#GadgetProcessHandlingClose, 738, 414, 104, 28, "Close")
  CanvasGadget(#GadgetProcessHandlingSpinner, 0, 0, 42, 42)
  HideGadget(#GadgetProcessHandlingSpinner, #True)
  LayoutProcessHandlingWindow()
  ApplyProcessHandlingWindowTheme()
  EnsureProcessEcoWorker()
  StartProcessHandlingScan()
EndProcedure


Procedure SubclassThemePage(hwnd.i)
  Protected key$ = Str(hwnd)
  Protected oldProc.i
  If hwnd = 0
    ProcedureReturn
  EndIf
  If FindMapElement(gThemePageOldProc(), key$)
    ProcedureReturn
  EndIf
  oldProc = SetWindowLongPtr_(hwnd, #GWL_WNDPROC, @ThemePageCallback())
  If oldProc
    gThemePageOldProc(key$) = oldProc
  EndIf
EndProcedure

Structure LogDisplayRequest
  header.NMHDR
  item.LVITEM
EndStructure

; Both native report views send NM_CUSTOMDRAW to their scroll-area host.
; Color only visible rows. The log keeps the same stripe when a different
; range is shown, without storing colors in the virtual list or its CSV.
Procedure.i PaintReportRow(*draw.NMLVCUSTOMDRAW, firstRow.i)
  Protected row.i, dc.i, rc.RECT, brush.i, previous.i
  Select *draw\nmcd\dwDrawStage
    Case #CDDS_PREPAINT
      ProcedureReturn #CDRF_NOTIFYITEMDRAW
    Case #CDDS_ITEMPREPAINT
      row = *draw\nmcd\dwItemSpec
      *draw\clrText = gThemeTextColor
      If (firstRow+row) & 1
        *draw\clrTextBk = gThemeRowOdd
      Else
        *draw\clrTextBk = gThemeRowEven
      EndIf
      ; During WM_PRINTCLIENT the draw flags can mark every item as
      ; selected. Query the real selection, including multiple log rows.
      *draw\nmcd\uItemState & ~#CDIS_SELECTED
      If Not IsWindowEnabled_(*draw\nmcd\hdr\hwndFrom)
        *draw\clrText = gThemeDisabledTextColor
      ElseIf SendMessage_(*draw\nmcd\hdr\hwndFrom, #LVM_GETITEMSTATE, row, #LVIS_SELECTED)
        *draw\clrText = gThemeRowSelectedText
        *draw\clrTextBk = gThemeRowSelected
      EndIf
      ; Carry the stripe into the margin after the last visible column.
      dc = *draw\nmcd\hdc
      GetClientRect_(*draw\nmcd\hdr\hwndFrom, @rc)
      rc\top = *draw\nmcd\rc\top : rc\bottom = *draw\nmcd\rc\bottom
      brush = GetStockObject_(#DC_BRUSH)
      previous = SetDCBrushColor_(dc, *draw\clrTextBk)
      FillRect_(dc, @rc, brush)
      SetDCBrushColor_(dc, previous)
      ProcedureReturn #CDRF_NEWFONT
  EndSelect
  ProcedureReturn #CDRF_DODEFAULT
EndProcedure

Procedure ApplyReportTheme(id.i)
  Protected hwnd.i = GadgetID(id)
  SendMessage_(hwnd, #LVM_SETBKCOLOR, 0, gThemeRowEven)
  SendMessage_(hwnd, #LVM_SETTEXTBKCOLOR, 0, gThemeRowEven)
  SendMessage_(hwnd, #LVM_SETTEXTCOLOR, 0, gThemeTextColor)
  InvalidateRect_(hwnd, 0, #True)
EndProcedure

Procedure.i ThemePageCallback(hwnd.i, message.i, wParam.i, lParam.i)
  Protected rc.RECT
  Protected paint.PAINTSTRUCT, dc.i
  Protected key$ = Str(hwnd)
  Protected oldProc.i
  Protected page.i
  Protected *request.LogDisplayRequest
  Select message
    Case #WM_PAINT
      If IsGadget(#GadgetPanel) And hwnd = GadgetID(#GadgetPanel)
        dc = BeginPaint_(hwnd,@paint)
        PaintPanelTabs(hwnd,dc)
        EndPaint_(hwnd,@paint)
        ProcedureReturn 0
      EndIf

    Case #WM_NOTIFY
      *request = lParam
      If *request And *request\header\code = #NM_CUSTOMDRAW
        If IsGadget(#GadgetBatteryLogPreview) And *request\header\hwndFrom = GadgetID(#GadgetBatteryLogPreview)
          ProcedureReturn PaintReportRow(lParam, gLogPageStart)
        ElseIf IsGadget(#GadgetPlanList) And *request\header\hwndFrom = GadgetID(#GadgetPlanList)
          ProcedureReturn PaintReportRow(lParam, 0)
        EndIf
      EndIf
      If *request And *request\header\code = #LVN_GETDISPINFO And IsGadget(#GadgetBatteryLogPreview) And *request\header\hwndFrom = GadgetID(#GadgetBatteryLogPreview)
        If (*request\item\mask & #LVIF_TEXT) And *request\item\pszText And *request\item\cchTextMax > 0
          If *request\item\iItem >= 0 And *request\item\iItem < gLogPageCount And *request\item\iSubItem >= 0 And *request\item\iSubItem < #BatteryLogVisibleColumns
            lstrcpyn_(*request\item\pszText, gLogCells(*request\item\iItem, *request\item\iSubItem), *request\item\cchTextMax)
          Else
            PokeW(*request\item\pszText, 0)
          EndIf
        EndIf
        ProcedureReturn 0
      EndIf

    Case #WM_ERASEBKGND, #WM_PRINTCLIENT
      If IsGadget(#GadgetPanel) And hwnd = GadgetID(#GadgetPanel)
        If message = #WM_PRINTCLIENT : PaintPanelTabs(hwnd,wParam) : EndIf
        ProcedureReturn 1
      EndIf
      page = GetProp_(hwnd, "PowerPilotTabPage")
      If page
        PaintTabSurface(page, wParam)
        ProcedureReturn 1
      EndIf
      If message = #WM_ERASEBKGND And gThemeDarkActive And gThemeBackBrush
        GetClientRect_(hwnd, @rc)
        FillRect_(wParam, @rc, gThemeBackBrush)
        ProcedureReturn 1
      EndIf

    Case #WM_CTLCOLOREDIT, #WM_CTLCOLORLISTBOX
      If gThemeDarkActive And gThemeFieldBackBrush
        If lParam And IsWindowEnabled_(lParam) = #False
          SetTextColor_(wParam, gThemeDisabledTextColor)
        Else
          SetTextColor_(wParam, gThemeTextColor)
        EndIf
        SetBkColor_(wParam, gThemeFieldBackColor)
        ProcedureReturn gThemeFieldBackBrush
      EndIf

    Case #WM_CTLCOLORSTATIC, #WM_CTLCOLORBTN
      If gThemeSectionBrush And GetProp_(hwnd, "PowerPilotTabPage")
        If lParam And IsWindowEnabled_(lParam) = #False
          SetTextColor_(wParam, gThemeDisabledTextColor)
        ElseIf gSettings\ThemeMode >= #ThemeModeTeal And GetProp_(lParam, "PowerPilotHeading")
          SetTextColor_(wParam, gThemeAccentColor)
        Else
          SetTextColor_(wParam, gThemeTextColor)
        EndIf
        SetBkColor_(wParam, gThemeSectionColor)
        ProcedureReturn gThemeSectionBrush
      EndIf
      If gThemeDarkActive And gThemeBackBrush
        If lParam And IsWindowEnabled_(lParam) = #False
          SetTextColor_(wParam, gThemeDisabledTextColor)
        Else
          SetTextColor_(wParam, gThemeTextColor)
        EndIf
        SetBkColor_(wParam, gThemeBackColor)
        ProcedureReturn gThemeBackBrush
      EndIf
  EndSelect
  If FindMapElement(gThemePageOldProc(), key$)
    oldProc = gThemePageOldProc()
    ProcedureReturn CallWindowProc_(oldProc, hwnd, message, wParam, lParam)
  EndIf
  ProcedureReturn DefWindowProc_(hwnd, message, wParam, lParam)
EndProcedure

Declare ApplyMainWindowLayoutScale()

Procedure ApplyAppTheme(redraw.i = #True, drawCustomSurfaces.i = #True)
  Protected dark.i = ThemeUsesDarkMode()
  Protected gadget.i
  Protected themeLibrary.i
  Protected darkTheme$ = "DarkMode_Explorer"
  Protected emptyTheme$ = ""
  Protected page.i
  If gThemeSectionBrush : DeleteObject_(gThemeSectionBrush) : gThemeSectionBrush = 0 : EndIf
  If gThemeBackBrush
    DeleteObject_(gThemeBackBrush)
    gThemeBackBrush = 0
  EndIf
  If gThemeFieldBackBrush
    DeleteObject_(gThemeFieldBackBrush)
    gThemeFieldBackBrush = 0
  EndIf

  gThemeDarkActive = dark
  gThemeInitialized = #True
  gAppliedTheme = gSettings\ThemeMode
  gAppliedStrongColors = gSettings\StrongColors
  If dark
    gThemeBackColor = RGB(32, 32, 32)
    gThemePageColor = RGB(32, 36, 43)
    gThemePageEdge = RGB(109, 125, 145)
    gThemeSectionColor = RGB(44, 48, 56)
    gThemeSectionEdge = RGB(105, 122, 144)
    gThemeRuleColor = RGB(91, 110, 132)
    gThemeControlEdge = RGB(139, 158, 180)
    gThemeRowEven = RGB(38, 43, 51)
    gThemeRowOdd = RGB(54, 64, 77)
    gThemeListHeader = RGB(65, 80, 99)
    gThemeShadowColor = RGB(23, 26, 32)
    gThemeFieldBackColor = RGB(43, 43, 43)
    gThemeTextColor = RGB(245, 245, 245)
    gThemeSubtleTextColor = RGB(200, 200, 200)
    gThemeDisabledTextColor = RGB(135, 135, 135)
    gThemeBorderColor = RGB(74, 74, 74)
    gThemeAccentColor = RGB(96, 205, 255)
    gThemeTabRestColor = RGB(35, 35, 35)
    gThemeBackBrush = CreateSolidBrush_(gThemeBackColor)
    gThemeFieldBackBrush = CreateSolidBrush_(gThemeFieldBackColor)
  Else
    gThemeBackColor = RGB(243, 243, 243)
    gThemePageColor = RGB(235, 240, 246)
    gThemePageEdge = RGB(124, 146, 173)
    gThemeSectionColor = RGB(255, 255, 255)
    gThemeSectionEdge = RGB(150, 170, 194)
    gThemeRuleColor = RGB(177, 194, 213)
    gThemeControlEdge = RGB(102, 125, 151)
    gThemeRowEven = RGB(251, 253, 255)
    gThemeRowOdd = RGB(228, 238, 249)
    gThemeListHeader = RGB(213, 228, 246)
    gThemeShadowColor = RGB(214, 222, 233)
    gThemeFieldBackColor = RGB(255, 255, 255)
    gThemeTextColor = RGB(32, 32, 32)
    gThemeSubtleTextColor = RGB(90, 90, 90)
    gThemeDisabledTextColor = RGB(120, 120, 120)
    gThemeBorderColor = RGB(210, 210, 210)
    gThemeAccentColor = RGB(0, 95, 184)
    gThemeTabRestColor = RGB(245, 245, 245)
    ApplyColorPalette()
  EndIf
  gThemeRowSelected = gThemeAccentColor
  If dark
    gThemeRowSelectedText = RGB(15, 32, 46)
  Else
    gThemeRowSelectedText = RGB(255, 255, 255)
  EndIf

  gThemeSectionBrush = CreateSolidBrush_(gThemeSectionColor)
  If IsWindow(#WindowMain)
    SetWindowColor(#WindowMain, gThemeBackColor)
    ApplyWindowTitleTheme(WindowID(#WindowMain), dark)
  EndIf
  If IsGadget(#GadgetPanel)
    SubclassThemePage(GadgetID(#GadgetPanel))
  EndIf
  ForEach gThemePageContainers()
    If IsGadget(gThemePageContainers())
      SubclassThemePage(GadgetID(gThemePageContainers()))
    EndIf
  Next
  ; A ScrollArea owns a separate inner HWND. It receives WM_NOTIFY for
  ; the virtual log as well as background and label color requests.
  For page = 1 To #MainTabCount
    SetProp_(gTabSurfaces(page)\Host, "PowerPilotTabPage", page)
    SubclassThemePage(gTabSurfaces(page)\Host)
  Next

  themeLibrary = OpenLibrary(#PB_Any, "uxtheme.dll")
  ForEach gUiLayout()
    If IsWindow_(gUiLayout()\Hwnd)
      If IsGadget(#GadgetPanel) And gUiLayout()\Parent = GadgetID(#GadgetPanel) And gUiLayout()\Gadget = 0
        SubclassThemePage(gUiLayout()\Hwnd)
      EndIf
      gadget = gUiLayout()\Gadget
      If themeLibrary
        If dark
          ; Our fixed plan table supplies its own highlight. Explorer's
          ; dark list overlay would tint that selection a second time.
          If gadget = #GadgetPanel Or gadget = #GadgetPlanList Or (IsGadget(gadget) And GadgetType(gadget) = #PB_GadgetType_Frame)
            CallFunction(themeLibrary, "SetWindowTheme", gUiLayout()\Hwnd, @emptyTheme$, @emptyTheme$)
          Else
            CallFunction(themeLibrary, "SetWindowTheme", gUiLayout()\Hwnd, @darkTheme$, 0)
          EndIf
        Else
          CallFunction(themeLibrary, "SetWindowTheme", gUiLayout()\Hwnd, 0, 0)
        EndIf
      EndIf
      If IsGadget(gadget)
        If gUiLayout()\Page And (GadgetType(gadget) = #PB_GadgetType_Text Or GadgetType(gadget) = #PB_GadgetType_CheckBox)
          SetGadgetColor(gadget, #PB_Gadget_FrontColor, gThemeTextColor)
          SetGadgetColor(gadget, #PB_Gadget_BackColor, gThemeSectionColor)
        ElseIf dark
          SetGadgetColor(gadget, #PB_Gadget_FrontColor, gThemeTextColor)
          SetGadgetColor(gadget, #PB_Gadget_BackColor, gThemeBackColor)
        Else
          SetGadgetColor(gadget, #PB_Gadget_FrontColor, #PB_Default)
          SetGadgetColor(gadget, #PB_Gadget_BackColor, #PB_Default)
        EndIf
      EndIf
    EndIf
  Next
  If themeLibrary
    CloseLibrary(themeLibrary)
  EndIf

  ForEach gThemePageContainers()
    If IsGadget(gThemePageContainers())
      If dark
        SetGadgetColor(gThemePageContainers(), #PB_Gadget_BackColor, gThemeBackColor)
        SetGadgetColor(gThemePageContainers(), #PB_Gadget_FrontColor, gThemeTextColor)
      Else
        SetGadgetColor(gThemePageContainers(), #PB_Gadget_BackColor, #PB_Default)
        SetGadgetColor(gThemePageContainers(), #PB_Gadget_FrontColor, #PB_Default)
      EndIf
    EndIf
  Next
  ApplyThemeFieldGadget(#GadgetZoom, dark)
  ApplyThemeFieldGadget(#GadgetThemeMode, dark)
  ; Both the Alt+T menu and Settings use the same preference. Keep it
  ; when switching to Windows colors, where tint strength has no effect.
  DisableGadget(#GadgetStrongColors, Bool(gSettings\ThemeMode < #ThemeModeTeal))
  SetGadgetState(#GadgetStrongColors, Bool(gSettings\ThemeMode >= #ThemeModeTeal And gSettings\StrongColors))
  ApplyReportTheme(#GadgetPlanList)
  ApplyThemeFieldGadget(#GadgetPlanSummary, dark)
  ApplyThemeFieldGadget(#GadgetPlanAcEpp, dark)
  ApplyThemeFieldGadget(#GadgetPlanDcEpp, dark)
  ApplyThemeFieldGadget(#GadgetPlanAcBoost, dark)
  ApplyThemeFieldGadget(#GadgetPlanDcBoost, dark)
  ApplyThemeFieldGadget(#GadgetPlanAcState, dark)
  ApplyThemeFieldGadget(#GadgetPlanDcState, dark)
  ApplyThemeFieldGadget(#GadgetPlanAcFreq, dark)
  ApplyThemeFieldGadget(#GadgetPlanDcFreq, dark)
  ApplyThemeFieldGadget(#GadgetPlanAcCooling, dark)
  ApplyThemeFieldGadget(#GadgetPlanDcCooling, dark)
  ApplyThemeFieldGadget(#GadgetEnergySaverMode, dark)
  ApplyThemeFieldGadget(#GadgetEnergySaverThreshold, dark)
  ApplyThemeFieldGadget(#GadgetEnergySaverBrightness, dark)
  ApplyThemeFieldGadget(#GadgetBatteryLowWarningPercent, dark)
  ApplyThemeFieldGadget(#GadgetBatteryReservePercent, dark)
  ApplyThemeFieldGadget(#GadgetBatteryLowAction, dark)
  ApplyThemeFieldGadget(#GadgetBatteryCriticalPercent, dark)
  ApplyThemeFieldGadget(#GadgetBatteryCriticalAction, dark)
  ApplyThemeFieldGadget(#GadgetPowerPilotAverageMinutes, dark)
  ApplyThemeFieldGadget(#GadgetBatteryGraphHours, dark)
  ApplyThemeFieldGadget(#GadgetBatteryLogMinutes, dark)
  ApplyThemeFieldGadget(#GadgetBatteryRefreshSeconds, dark)
  ApplyThemeFieldGadget(#GadgetBatteryMinPercent, dark)
  ApplyThemeFieldGadget(#GadgetBatteryMaxPercent, dark)
  ApplyThemeFieldGadget(#GadgetBatteryLimiterMaxPercent, dark)
  ApplyThemeFieldGadget(#GadgetBatterySmoothingMinutes, dark)
  ApplyThemeFieldGadget(#GadgetBatteryStartupDrain, dark)
  ApplyReportTheme(#GadgetBatteryLogPreview)
  ApplyThemeFieldGadget(#GadgetBatteryCompareIdleMinutes, dark)
  ApplyThemeFieldGadget(#GadgetBatteryCompareMeasureMinutes, dark)
  ApplyThemeFieldGadget(#GadgetBatteryLoadMinutes, dark)
  ApplyBatteryCompareWindowTheme()
  ApplyThemedNoticeWindowTheme()
  ApplyProcessHandlingWindowTheme()
  ; Drawing the native tabs differently can change the page bounds.
  gLayoutWidth = 0
  ApplyMainWindowLayoutScale()
  If gPlanFollowBusy
    DrawPlanFollowSpinner()
  EndIf

  If redraw And IsWindow(#WindowMain)
    If IsGadget(#GadgetPanel)
      RedrawWindow_(GadgetID(#GadgetPanel), 0, 0, #RDW_INVALIDATE | #RDW_ERASE | #RDW_ALLCHILDREN)
    EndIf
    ForEach gThemePageContainers()
      If IsGadget(gThemePageContainers())
        RedrawWindow_(GadgetID(gThemePageContainers()), 0, 0, #RDW_INVALIDATE | #RDW_ERASE | #RDW_ALLCHILDREN)
      EndIf
    Next
    If drawCustomSurfaces
      DrawThemeSurfaces(#True)
    EndIf
    InvalidateRect_(WindowID(#WindowMain), 0, #True)
    RedrawWindow_(WindowID(#WindowMain), 0, 0, #RDW_INVALIDATE | #RDW_ERASE | #RDW_ALLCHILDREN | #RDW_UPDATENOW)
  ElseIf drawCustomSurfaces
    DrawThemeSurfaces(#True)
  EndIf
EndProcedure

Procedure RedrawNativeThemeChildren()
  If IsWindow(#WindowMain) = #False
    ProcedureReturn
  EndIf
  If IsGadget(#GadgetPanel)
    RedrawWindow_(GadgetID(#GadgetPanel), 0, 0, #RDW_INVALIDATE | #RDW_ERASE | #RDW_ALLCHILDREN | #RDW_UPDATENOW)
  EndIf
  ForEach gThemePageContainers()
    If IsGadget(gThemePageContainers())
      RedrawWindow_(GadgetID(gThemePageContainers()), 0, 0, #RDW_INVALIDATE | #RDW_ERASE | #RDW_ALLCHILDREN | #RDW_UPDATENOW)
    EndIf
  Next
  ForEach gUiLayout()
    If IsWindow_(gUiLayout()\Hwnd)
      RedrawWindow_(gUiLayout()\Hwnd, 0, 0, #RDW_INVALIDATE | #RDW_ERASE | #RDW_ALLCHILDREN | #RDW_UPDATENOW)
    EndIf
  Next
EndProcedure

Procedure ApplyAppThemeVisibleRefresh()
  Protected hwnd.i
  Protected locked.i
  If IsWindow(#WindowMain) = #False
    ApplyAppTheme(#True)
    ProcedureReturn
  EndIf
  hwnd = WindowID(#WindowMain)
  If IsWindowVisible_(hwnd)
    locked = LockWindowUpdate_(hwnd)
  EndIf
  ApplyAppTheme(#True, #False)
  If locked
    LockWindowUpdate_(0)
  EndIf
  RedrawNativeThemeChildren()
  DrawThemeSurfaces(#True)
  InvalidateRect_(hwnd, 0, #True)
  RedrawWindow_(hwnd, 0, 0, #RDW_INVALIDATE | #RDW_ERASE | #RDW_ALLCHILDREN | #RDW_UPDATENOW)
EndProcedure

XIncludeFile "PowerPilot_TabLayout.pb"

; Minimal x64 CPUID wrapper. RBX is preserved because it is nonvolatile on
; Windows x64 and PureBasic expects it to survive inline assembly blocks.
