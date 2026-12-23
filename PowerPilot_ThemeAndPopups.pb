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

; Bold gadgets are tracked separately because resizing can reload the shared
; Segoe UI fonts. PureBasic does not remember which gadgets were manually
; bolded after the default font changes, so this list reapplies them.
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
      SendMessage_(gUiLayout()\Hwnd, #WM_SETFONT, FontID(gFontUi), #True)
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

Procedure.i StoreUiChildLayoutCallback(hwnd.i, lParam.i)
  Protected rc.RECT
  Protected pt.POINT
  Protected parent.i = GetParent_(hwnd)
  If parent = 0
    ProcedureReturn #True
  EndIf
  If GetWindowRect_(hwnd, @rc)
    pt\x = rc\left
    pt\y = rc\top
    ScreenToClient_(parent, @pt)
    AddElement(gUiLayout())
    gUiLayout()\Hwnd = hwnd
    gUiLayout()\Gadget = GetDlgCtrlID_(hwnd)
    gUiLayout()\Parent = parent
    ; Zero is the shared window chrome. Pages are numbered from one.
    ForEach gThemePageContainers()
      If GadgetID(gThemePageContainers()) = hwnd Or IsChild_(GadgetID(gThemePageContainers()), hwnd)
        gUiLayout()\Page = ListIndex(gThemePageContainers()) + 1
        Break
      EndIf
    Next
    gUiLayout()\X = pt\x
    gUiLayout()\Y = pt\y
    gUiLayout()\Width = rc\right - rc\left
    gUiLayout()\Height = rc\bottom - rc\top
  EndIf
  ProcedureReturn #True
EndProcedure

Procedure StoreUiBaseLayout()
  Protected rc.RECT
  ClearList(gUiLayout())
  gLayoutWidth = 0
  gLayoutHeight = 0
  gThemeInitialized = #False
  If IsWindow(#WindowMain)
    If GetClientRect_(WindowID(#WindowMain), @rc)
      gUiBaseClientWidth = rc\right - rc\left
      gUiBaseClientHeight = rc\bottom - rc\top
    Else
      gUiBaseClientWidth = DesktopScaledX(#MainWindowBaseWidth)
      gUiBaseClientHeight = DesktopScaledY(#MainWindowBaseHeight)
    EndIf
    EnumChildWindows_(WindowID(#WindowMain), @StoreUiChildLayoutCallback(), 0)
  EndIf
EndProcedure

Procedure ApplyPlanListColumnWidths()
  Protected listWidth.i
  Protected listX.i
  Protected headerY.i
  Protected headerHeight.i
  Protected planWidth.i
  Protected installedWidth.i
  Protected purposeWidth.i
  Protected inset.i
  If IsGadget(#GadgetPlanList) = #False
    ProcedureReturn
  EndIf
  HidePlanListNativeHeader()
  ; The Purpose text is the useful part of this list, so it receives all spare
  ; width after the fixed Plan and Installed columns are sized for their labels.
  listWidth = GadgetWidth(#GadgetPlanList)
  listX = GadgetX(#GadgetPlanList)
  inset = UiScaledCoord(4, gUiScale)
  planWidth = UiScaledCoord(176, gUiScale)
  installedWidth = UiScaledCoord(78, gUiScale)
  purposeWidth = listWidth - planWidth - installedWidth - UiScaledCoord(12, gUiScale)
  If purposeWidth < UiScaledCoord(260, gUiScale)
    purposeWidth = UiScaledCoord(260, gUiScale)
  EndIf
  SetGadgetItemAttribute(#GadgetPlanList, #PB_Ignore, #PB_ListIcon_ColumnWidth, planWidth, 0)
  SetGadgetItemAttribute(#GadgetPlanList, #PB_Ignore, #PB_ListIcon_ColumnWidth, installedWidth, 1)
  SetGadgetItemAttribute(#GadgetPlanList, #PB_Ignore, #PB_ListIcon_ColumnWidth, purposeWidth, 2)
  If IsGadget(#GadgetPlanListHeaderPlan) And IsGadget(#GadgetPlanListHeaderInstalled) And IsGadget(#GadgetPlanListHeaderPurpose)
    headerY = GadgetY(#GadgetPlanListHeaderPlan)
    headerHeight = GadgetHeight(#GadgetPlanListHeaderPlan)
    ResizeGadget(#GadgetPlanListHeaderPlan, listX + inset, headerY, planWidth - inset, headerHeight)
    ResizeGadget(#GadgetPlanListHeaderInstalled, listX + planWidth, headerY, installedWidth, headerHeight)
    ResizeGadget(#GadgetPlanListHeaderPurpose, listX + planWidth + installedWidth, headerY, purposeWidth, headerHeight)
  EndIf
EndProcedure

Procedure HidePlanListNativeHeader()
  Protected style.i
  If IsGadget(#GadgetPlanList) = #False
    ProcedureReturn
  EndIf
  style = GetWindowLongPtr_(GadgetID(#GadgetPlanList), #GWL_STYLE)
  If (style & #LVS_NOCOLUMNHEADER) = 0
    SetWindowLongPtr_(GadgetID(#GadgetPlanList), #GWL_STYLE, style | #LVS_NOCOLUMNHEADER)
    SetWindowPos_(GadgetID(#GadgetPlanList), 0, 0, 0, 0, 0, #SWP_NOMOVE | #SWP_NOSIZE | #SWP_NOZORDER | #SWP_NOACTIVATE | #SWP_FRAMECHANGED)
  EndIf
EndProcedure

Procedure ApplyPanelTabSpacing()
  Protected paddingX.i = UiDpiScaleX(6)
  Protected paddingY.i = UiDpiScaleY(3)
  If IsGadget(#GadgetPanel) = #False
    ProcedureReturn
  EndIf
  ; TCM_SETPADDING spaces the native tab captions without changing tab styles.
  ; Style mutations such as TCS_BUTTONS can disturb TextGadget backgrounds on
  ; PureBasic panel pages.
  SendMessage_(GadgetID(#GadgetPanel), $132B, 0, (paddingX & $FFFF) | ((paddingY & $FFFF) << 16))
  InvalidateRect_(GadgetID(#GadgetPanel), 0, #True)
EndProcedure

Procedure BeginThemeTab()
  Protected container.i
  Protected width.i = #MainWindowBaseWidth - 24
  Protected height.i = #MainWindowBaseHeight - 94
  If IsGadget(#GadgetPanel)
    width = GetGadgetAttribute(#GadgetPanel, #PB_Panel_ItemWidth)
    height = GetGadgetAttribute(#GadgetPanel, #PB_Panel_ItemHeight)
  EndIf
  If width <= 0 : width = #MainWindowBaseWidth - 24 : EndIf
  If height <= 0 : height = #MainWindowBaseHeight - 94 : EndIf
  ; A borderless container gives each tab a real paintable surface. It avoids
  ; relying on the native tab control's white page background in dark mode.
  ; Keep it inside PureBasic's documented panel item area so the outer tab
  ; frame remains visible; oversizing this container hides the panel frame.
  container = ContainerGadget(#PB_Any, 0, 0, width, height, #PB_Container_BorderLess)
  If IsGadget(container)
    AddElement(gThemePageContainers())
    gThemePageContainers() = container
  EndIf
EndProcedure

Procedure.s PanelTabTitle(index.i)
  Select index
    Case 0 : ProcedureReturn "Overview"
    Case 1 : ProcedureReturn "Plans"
    Case 2 : ProcedureReturn "Battery Saver"
    Case 3 : ProcedureReturn "PowerPilot Log"
    Case 4 : ProcedureReturn "Battery Graph"
    Case 5 : ProcedureReturn "Battery Stats"
    Case 6 : ProcedureReturn "Power Use"
    Case 7 : ProcedureReturn "Battery Test"
    Case 8 : ProcedureReturn "About"
  EndSelect
  ProcedureReturn ""
EndProcedure

Procedure.i TabBarTotalWidth(padX.i, gap.i)
  Protected i.i
  Protected total.i
  Protected title$
  For i = 0 To 8
    title$ = PanelTabTitle(i)
    total + TextWidth(title$) + (padX * 2)
    If i < 8
      total + gap
    EndIf
  Next
  ProcedureReturn total
EndProcedure

Procedure UseFittedTabFont(width.i, padX.i, gap.i)
  Protected maxSize.i
  Protected candidate.i
  Protected testFont.i
  Protected total.i
  Protected chosen.i

  maxSize = #UiFontBaseSize
  If maxSize < #UiFontMinSize
    maxSize = #UiFontMinSize
  EndIf

  For candidate = maxSize To #UiFontMinSize Step -1
    testFont = LoadFont(#PB_Any, "Segoe UI", candidate)
    If testFont
      DrawingFont(FontID(testFont))
      total = TabBarTotalWidth(padX, gap)
      If total <= width Or candidate = #UiFontMinSize
        chosen = candidate
        If gFontTab And gTabFontSize <> chosen
          FreeFont(gFontTab)
          gFontTab = 0
          gTabFontSize = 0
        EndIf
        If gFontTab = 0
          gFontTab = testFont
          gTabFontSize = chosen
          testFont = 0
        EndIf
        If testFont
          FreeFont(testFont)
        EndIf
        DrawingFont(FontID(gFontTab))
        ProcedureReturn
      EndIf
      FreeFont(testFont)
    EndIf
  Next

  If gFontUi
    DrawingFont(FontID(gFontUi))
  EndIf
EndProcedure

Procedure UseTabDrawingFont()
  If gFontUi
    DrawingFont(FontID(gFontUi))
  EndIf
EndProcedure

Procedure SetPanelOwnerDraw(enabled.i)
  Protected style.i
  If IsGadget(#GadgetPanel) = #False
    ProcedureReturn
  EndIf
  style = GetWindowLongPtr_(GadgetID(#GadgetPanel), #GWL_STYLE)
  If enabled
    If (style & #TCS_OWNERDRAWFIXED) = 0
      SetWindowLongPtr_(GadgetID(#GadgetPanel), #GWL_STYLE, style | #TCS_OWNERDRAWFIXED)
    EndIf
  Else
    If style & #TCS_OWNERDRAWFIXED
      SetWindowLongPtr_(GadgetID(#GadgetPanel), #GWL_STYLE, style - #TCS_OWNERDRAWFIXED)
    EndIf
  EndIf
  SetWindowPos_(GadgetID(#GadgetPanel), 0, 0, 0, 0, 0, #SWP_NOMOVE | #SWP_NOSIZE | #SWP_NOZORDER | #SWP_NOACTIVATE | #SWP_FRAMECHANGED)
EndProcedure

Procedure.i DrawThemePanelTab(*draw.DrawItemStruct)
  Protected title$ = PanelTabTitle(*draw\itemID)
  Protected rc.RECT
  Protected accentRc.RECT
  Protected back.i
  Protected text.i
  Protected border.i
  Protected brush.i
  Protected borderBrush.i
  Protected accentBrush.i
  Protected accentHeight.i
  Protected selected.i
  Protected oldFont.i

  If gThemeDarkActive = #False
    ProcedureReturn #False
  EndIf
  If title$ = ""
    ProcedureReturn #False
  EndIf

  rc = *draw\rcItem
  rc\left - 1
  rc\top - 1
  rc\right + 1
  rc\bottom + 1
  selected = Bool(*draw\itemState & #ODS_SELECTED)
  If selected
    back = gThemeTabSelectedColor
    text = gThemeTextColor
  Else
    back = gThemeTabRestColor
    text = gThemeSubtleTextColor
  EndIf
  border = gThemeBorderColor

  brush = CreateSolidBrush_(back)
  If brush
    FillRect_(*draw\hDC, @rc, brush)
    DeleteObject_(brush)
  EndIf
  borderBrush = CreateSolidBrush_(border)
  If borderBrush
    FrameRect_(*draw\hDC, @rc, borderBrush)
    DeleteObject_(borderBrush)
  EndIf
  If selected
    accentHeight = UiDpiScaleY(2)
    If accentHeight < 2 : accentHeight = 2 : EndIf
    accentRc = rc
    accentRc\top = accentRc\bottom - accentHeight
    accentBrush = CreateSolidBrush_(gThemeAccentColor)
    If accentBrush
      FillRect_(*draw\hDC, @accentRc, accentBrush)
      DeleteObject_(accentBrush)
    EndIf
  EndIf
  SetBkMode_(*draw\hDC, #TRANSPARENT)
  SetTextColor_(*draw\hDC, text)
  If selected And gFontBold
    oldFont = SelectObject_(*draw\hDC, FontID(gFontBold))
  ElseIf gFontUi
    oldFont = SelectObject_(*draw\hDC, FontID(gFontUi))
  EndIf
  rc\top + 1
  rc\bottom - UiDpiScaleY(1)
  DrawText_(*draw\hDC, title$, Len(title$), @rc, #DT_CENTER | #DT_VCENTER | #DT_SINGLELINE)
  If oldFont
    SelectObject_(*draw\hDC, oldFont)
  EndIf
  ProcedureReturn #True
EndProcedure

Procedure DrawDarkTabBar()
  Protected selected.i
  Protected width.i
  Protected height.i
  Protected x.i
  Protected i.i
  Protected tabWidth.i
  Protected title$
  Protected back.i
  Protected border.i
  Protected text.i
  Protected padX.i
  Protected gap.i

  If gThemeDarkActive = #False
    ProcedureReturn
  EndIf
  If IsGadget(#GadgetDarkTabBar) = #False
    ProcedureReturn
  EndIf
  If StartDrawing(CanvasOutput(#GadgetDarkTabBar)) = 0
    ProcedureReturn
  EndIf
  width = OutputWidth()
  height = OutputHeight()
  selected = GetGadgetState(#GadgetPanel)
  padX = UiScaledCoord(4, gUiScale)
  gap = UiScaledCoord(1, gUiScale)
  If gap < 1 : gap = 1 : EndIf
  If padX < 2 : padX = 2 : EndIf
  UseTabDrawingFont()
  If gThemeDarkActive
    border = gThemeBorderColor
    text = gThemeTextColor
  Else
    border = RGB(220, 220, 220)
    text = RGB(0, 0, 0)
  EndIf
  Box(0, 0, width, height, gThemeBackColor)
  For i = 0 To 8
    title$ = PanelTabTitle(i)
    tabWidth = TextWidth(title$) + (padX * 2)
    If i = selected
      back = gThemeTabSelectedColor
      text = gThemeTextColor
    Else
      back = gThemeTabRestColor
      text = gThemeSubtleTextColor
    EndIf
    Box(x, 0, tabWidth, height, back)
    LineXY(x, 0, x + tabWidth - 1, 0, border)
    LineXY(x, 0, x, height - 1, border)
    LineXY(x + tabWidth - 1, 0, x + tabWidth - 1, height - 1, border)
    LineXY(x, height - 1, x + tabWidth - 1, height - 1, border)
    If i = selected
      Box(x + 1, height - UiScaledCoord(3, gUiScale), tabWidth - 2, UiScaledCoord(2, gUiScale), gThemeAccentColor)
    EndIf
    DrawText(x + padX, (height - TextHeight(title$)) / 2, title$, text, back)
    x + tabWidth + gap
    If x > width
      Break
    EndIf
  Next
  StopDrawing()
EndProcedure

Procedure ResizeDarkPanelChrome()
  Protected panelX.i
  Protected panelY.i
  Protected panelW.i
  Protected panelH.i
  Protected tabH.i
  Protected lineSize.i
  Protected topY.i
  Protected bottomY.i
  Protected rightX.i
  Protected height.i

  If IsGadget(#GadgetPanel) = #False
    ProcedureReturn
  EndIf
  panelX = GadgetX(#GadgetPanel)
  panelY = GadgetY(#GadgetPanel)
  panelW = GadgetWidth(#GadgetPanel)
  panelH = GadgetHeight(#GadgetPanel)
  tabH = GetGadgetAttribute(#GadgetPanel, #PB_Panel_TabHeight)
  If tabH <= 0
    tabH = UiScaledCoord(27, gUiScale)
  EndIf
  lineSize = UiScaledCoord(1, gUiScale)
  If lineSize < 1 : lineSize = 1 : EndIf
  topY = panelY + tabH
  bottomY = panelY + panelH - lineSize
  rightX = panelX + panelW - lineSize
  height = bottomY - topY + lineSize
  If height < lineSize : height = lineSize : EndIf

  If IsGadget(#GadgetDarkPanelTopBorder)
    ResizeGadget(#GadgetDarkPanelTopBorder, panelX, topY, panelW, lineSize)
  EndIf
  If IsGadget(#GadgetDarkPanelLeftBorder)
    ResizeGadget(#GadgetDarkPanelLeftBorder, panelX, topY, lineSize, height)
  EndIf
  If IsGadget(#GadgetDarkPanelRightBorder)
    ResizeGadget(#GadgetDarkPanelRightBorder, rightX, topY, lineSize, height)
  EndIf
  If IsGadget(#GadgetDarkPanelBottomBorder)
    ResizeGadget(#GadgetDarkPanelBottomBorder, panelX, bottomY, panelW, lineSize)
  EndIf
EndProcedure

Procedure DrawDarkPanelBorderLines()
  Protected color.i

  If gThemeDarkActive = #False
    ProcedureReturn
  EndIf
  ResizeDarkPanelChrome()
  color = gThemeBorderColor

  If IsGadget(#GadgetDarkPanelTopBorder)
    If StartDrawing(CanvasOutput(#GadgetDarkPanelTopBorder))
      Box(0, 0, OutputWidth(), OutputHeight(), color)
      StopDrawing()
    EndIf
  EndIf

  If IsGadget(#GadgetDarkPanelLeftBorder)
    If StartDrawing(CanvasOutput(#GadgetDarkPanelLeftBorder))
      Box(0, 0, OutputWidth(), OutputHeight(), color)
      StopDrawing()
    EndIf
  EndIf

  If IsGadget(#GadgetDarkPanelRightBorder)
    If StartDrawing(CanvasOutput(#GadgetDarkPanelRightBorder))
      Box(0, 0, OutputWidth(), OutputHeight(), color)
      StopDrawing()
    EndIf
  EndIf

  If IsGadget(#GadgetDarkPanelBottomBorder)
    If StartDrawing(CanvasOutput(#GadgetDarkPanelBottomBorder))
      Box(0, 0, OutputWidth(), OutputHeight(), color)
      StopDrawing()
    EndIf
  EndIf
EndProcedure

Procedure SetDarkPanelChromeVisible(visible.i)
  Protected hidden.i = Bool(visible = #False)
  If IsGadget(#GadgetDarkTabBar)
    ; Native owner-drawn tabs handle clicks more reliably than a canvas overlay.
    HideGadget(#GadgetDarkTabBar, #True)
  EndIf
  If visible
    ResizeDarkPanelChrome()
  EndIf
  If IsGadget(#GadgetDarkPanelTopBorder)
    HideGadget(#GadgetDarkPanelTopBorder, hidden)
  EndIf
  If IsGadget(#GadgetDarkPanelLeftBorder)
    HideGadget(#GadgetDarkPanelLeftBorder, hidden)
  EndIf
  If IsGadget(#GadgetDarkPanelRightBorder)
    HideGadget(#GadgetDarkPanelRightBorder, hidden)
  EndIf
  If IsGadget(#GadgetDarkPanelBottomBorder)
    HideGadget(#GadgetDarkPanelBottomBorder, hidden)
  EndIf
EndProcedure

Procedure.i DarkTabIndexAt(mouseX.i)
  Protected x.i
  Protected width.i
  Protected i.i
  Protected tabWidth.i
  Protected title$
  Protected padX.i
  Protected gap.i
  If gThemeDarkActive = #False
    ProcedureReturn -1
  EndIf
  If IsGadget(#GadgetDarkTabBar) = #False
    ProcedureReturn -1
  EndIf
  If StartDrawing(CanvasOutput(#GadgetDarkTabBar)) = 0
    ProcedureReturn -1
  EndIf
  width = OutputWidth()
  padX = UiScaledCoord(4, gUiScale)
  gap = UiScaledCoord(1, gUiScale)
  If gap < 1 : gap = 1 : EndIf
  If padX < 2 : padX = 2 : EndIf
  UseTabDrawingFont()
  For i = 0 To 8
    title$ = PanelTabTitle(i)
    tabWidth = TextWidth(title$) + (padX * 2)
    If mouseX >= x And mouseX < x + tabWidth
      StopDrawing()
      ProcedureReturn i
    EndIf
    x + tabWidth + gap
  Next
  StopDrawing()
  ProcedureReturn -1
EndProcedure

Procedure DrawFrameLine(gadget.i, color.i)
  If IsGadget(gadget)
    If StartDrawing(CanvasOutput(gadget))
      Box(0, 0, OutputWidth(), OutputHeight(), color)
      StopDrawing()
    EndIf
  EndIf
EndProcedure

Procedure DrawThemeFrame(*frame.ThemeFrameLayout)
  Protected border.i
  Protected textColor.i
  Protected titleWidth.i
  Protected titleHeight.i
  Protected frameX.i
  Protected frameRight.i
  Protected titleX.i
  Protected titleY.i
  Protected maxTitleWidth.i
  Protected topRightX.i
  Protected topLeftWidth.i
  Protected topRightWidth.i

  If *frame = 0
    ProcedureReturn
  EndIf

  If gThemeDarkActive
    border = gThemeBorderColor
    textColor = gThemeTextColor
  Else
    border = gThemeBorderColor
    textColor = RGB(32, 32, 32)
  EndIf

  If IsGadget(*frame\Gadget)
    If GetGadgetText(*frame\Gadget) <> *frame\Title
      *frame\Title = GetGadgetText(*frame\Gadget)
    EndIf
  EndIf

  If IsGadget(*frame\TitleGadget)
    HideGadget(*frame\TitleGadget, #False)
  EndIf
  If IsGadget(*frame\TopLeft) : HideGadget(*frame\TopLeft, #False) : EndIf
  If IsGadget(*frame\TopRight) : HideGadget(*frame\TopRight, #False) : EndIf
  If IsGadget(*frame\Left) : HideGadget(*frame\Left, #False) : EndIf
  If IsGadget(*frame\Right) : HideGadget(*frame\Right, #False) : EndIf
  If IsGadget(*frame\Bottom) : HideGadget(*frame\Bottom, #False) : EndIf

  If IsGadget(*frame\TitleGadget) And IsGadget(*frame\Left) And IsGadget(*frame\Right)
    If IsWindowEnabled_(GadgetID(*frame\TitleGadget)) = #False
      textColor = gThemeDisabledTextColor
    EndIf
    If gFontBold
      SetGadgetFont(*frame\TitleGadget, FontID(gFontBold))
    ElseIf gFontUi
      SetGadgetFont(*frame\TitleGadget, FontID(gFontUi))
    EndIf
    SetGadgetText(*frame\TitleGadget, *frame\Title)
    SetGadgetColor(*frame\TitleGadget, #PB_Gadget_FrontColor, textColor)
    SetGadgetColor(*frame\TitleGadget, #PB_Gadget_BackColor, gThemeBackColor)

    titleWidth = UiScaledCoord(16 + (Len(*frame\Title) * 9), gUiScale)
    titleHeight = UiScaledCoord(24, gUiScale)

    frameX = GadgetX(*frame\Left)
    frameRight = GadgetX(*frame\Right)
    titleX = frameX + UiScaledCoord(8, gUiScale)
    titleY = GadgetY(*frame\Gadget)
    maxTitleWidth = frameRight - titleX - UiScaledCoord(4, gUiScale)
    If maxTitleWidth < UiScaledCoord(40, gUiScale)
      maxTitleWidth = UiScaledCoord(40, gUiScale)
    EndIf
    If titleWidth > maxTitleWidth
      titleWidth = maxTitleWidth
    EndIf
    If titleHeight < UiScaledCoord(20, gUiScale)
      titleHeight = UiScaledCoord(20, gUiScale)
    EndIf
    ResizeGadget(*frame\TitleGadget, titleX, titleY, titleWidth, titleHeight)

    topLeftWidth = titleX - frameX - UiScaledCoord(2, gUiScale)
    If topLeftWidth < 1 : topLeftWidth = 1 : EndIf
    ResizeGadget(*frame\TopLeft, frameX, GadgetY(*frame\TopLeft), topLeftWidth, GadgetHeight(*frame\TopLeft))
    topRightX = titleX + titleWidth
    topRightWidth = frameRight - topRightX + 1
    If topRightWidth < 1 : topRightWidth = 1 : EndIf
    ResizeGadget(*frame\TopRight, topRightX, GadgetY(*frame\TopRight), topRightWidth, GadgetHeight(*frame\TopRight))
  EndIf

  DrawFrameLine(*frame\TopLeft, border)
  DrawFrameLine(*frame\TopRight, border)
  DrawFrameLine(*frame\Left, border)
  DrawFrameLine(*frame\Right, border)
  DrawFrameLine(*frame\Bottom, border)
EndProcedure

Procedure DrawThemeFrames(page.i = 0)
  ForEach gThemeFrames()
    If page = 0 Or gThemeFrames()\Page = page
      DrawThemeFrame(@gThemeFrames())
    EndIf
  Next
EndProcedure

Procedure SendThemeFramesToBack()
  ForEach gThemeFrames()
    ; Line-only frames live outside the active controls. Keeping their natural
    ; creation order avoids native FrameGadget z-order problems in panels.
  Next
EndProcedure

Procedure DrawThemeSurfaces(drawGraph.i = #True)
  If drawGraph And BatteryGraphTabVisible() And IsGadget(#GadgetBatteryGraph)
    DrawBatteryGraph()
  EndIf
  DrawThemeFrames()
  SendThemeFramesToBack()
  DrawDarkTabBar()
  DrawDarkPanelBorderLines()
EndProcedure

Procedure SetThemeFrameTitle(gadget.i, title$)
  ForEach gThemeFrames()
    If gThemeFrames()\Gadget = gadget
      If gThemeFrames()\Title <> title$
        gThemeFrames()\Title = title$
      EndIf
      DrawThemeFrame(@gThemeFrames())
      ProcedureReturn
    EndIf
  Next
EndProcedure

Procedure.i ThemedFrameGadget(x.i, y.i, width.i, height.i, title$)
  Protected titleGadget.i
  Protected lineY.i = y + 12
  Protected titleWidth.i = 120
  ; Native FrameGadget borders repaint inconsistently inside the themed tab
  ; container, especially when switching Light/Dark. Use 1-pixel line gadgets
  ; plus a title label instead of a full overlay canvas so controls stay active.
  titleGadget = TextGadget(#PB_Any, x + 8, y, titleWidth, 22, title$)
  If IsGadget(titleGadget)
    AddElement(gThemeFrames())
    gThemeFrames()\Gadget = titleGadget
    gThemeFrames()\Page = ListSize(gThemePageContainers())
    gThemeFrames()\TitleGadget = titleGadget
    gThemeFrames()\TopLeft = CanvasGadget(#PB_Any, x, lineY, 6, 1)
    gThemeFrames()\TopRight = CanvasGadget(#PB_Any, x + 8 + titleWidth, lineY, width - titleWidth - 8, 1)
    gThemeFrames()\Left = CanvasGadget(#PB_Any, x, lineY, 1, height - 13)
    gThemeFrames()\Right = CanvasGadget(#PB_Any, x + width - 1, lineY, 1, height - 13)
    gThemeFrames()\Bottom = CanvasGadget(#PB_Any, x, y + height - 2, width, 1)
    gThemeFrames()\Title = title$
    DrawThemeFrame(@gThemeFrames())
    SendThemeFramesToBack()
  EndIf
  ProcedureReturn titleGadget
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
  Select ClampInt(gSettings\ThemeMode, #ThemeModeWindows, #ThemeModeDark)
    Case #ThemeModeDark
      ProcedureReturn #True
    Case #ThemeModeLight
      ProcedureReturn #False
  EndSelect
  ProcedureReturn WindowsAppsUseDarkTheme()
EndProcedure

Procedure.s ThemeModeName(mode.i)
  Select ClampInt(mode, #ThemeModeWindows, #ThemeModeDark)
    Case #ThemeModeLight
      ProcedureReturn "Light"
    Case #ThemeModeDark
      ProcedureReturn "Dark"
  EndSelect
  ProcedureReturn "Windows"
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
  ResizeWindow(#WindowBatteryCompare, #PB_Ignore, #PB_Ignore, UiScaleInt(474), UiScaleInt(294))
  If gFontUi
    If IsGadget(#GadgetBatteryCompareInfo) : SetGadgetFont(#GadgetBatteryCompareInfo, FontID(gFontUi)) : EndIf
    If IsGadget(#GadgetBatteryCompareStage) : SetGadgetFont(#GadgetBatteryCompareStage, FontID(gFontUi)) : EndIf
    If IsGadget(#GadgetBatteryCompareCountdown) : SetGadgetFont(#GadgetBatteryCompareCountdown, FontID(gFontUi)) : EndIf
    If IsGadget(#GadgetBatteryCompareCancel) : SetGadgetFont(#GadgetBatteryCompareCancel, FontID(gFontUi)) : EndIf
  EndIf
  If IsGadget(#GadgetBatteryCompareInfo) : ResizeGadget(#GadgetBatteryCompareInfo, UiScaleInt(16), UiScaleInt(18), UiScaleInt(442), UiScaleInt(142)) : EndIf
  If IsGadget(#GadgetBatteryCompareStage) : ResizeGadget(#GadgetBatteryCompareStage, UiScaleInt(16), UiScaleInt(174), UiScaleInt(442), UiScaleInt(28)) : EndIf
  If IsGadget(#GadgetBatteryCompareCountdown) : ResizeGadget(#GadgetBatteryCompareCountdown, UiScaleInt(16), UiScaleInt(210), UiScaleInt(442), UiScaleInt(28)) : EndIf
  If IsGadget(#GadgetBatteryCompareCancel) : ResizeGadget(#GadgetBatteryCompareCancel, UiScaleInt(340), UiScaleInt(248), UiScaleInt(104), UiScaleInt(28)) : EndIf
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
  ResizeWindow(#WindowThemedNotice, #PB_Ignore, #PB_Ignore, UiScaleInt(440), UiScaleInt(158))
  If gFontUi
    If IsGadget(#GadgetThemedNoticeMessage) : SetGadgetFont(#GadgetThemedNoticeMessage, FontID(gFontUi)) : EndIf
    If IsGadget(#GadgetThemedNoticeOk) : SetGadgetFont(#GadgetThemedNoticeOk, FontID(gFontUi)) : EndIf
  EndIf
  If IsGadget(#GadgetThemedNoticeMessage) : ResizeGadget(#GadgetThemedNoticeMessage, UiScaleInt(24), UiScaleInt(34), UiScaleInt(392), UiScaleInt(48)) : EndIf
  If IsGadget(#GadgetThemedNoticeOk) : ResizeGadget(#GadgetThemedNoticeOk, UiScaleInt(324), UiScaleInt(104), UiScaleInt(92), UiScaleInt(28)) : EndIf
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
  ResizeWindow(#WindowProcessHandling, #PB_Ignore, #PB_Ignore, UiScaleInt(860), UiScaleInt(458))
  If gFontUi
    If IsGadget(#GadgetProcessHandlingInfo) : SetGadgetFont(#GadgetProcessHandlingInfo, FontID(gFontUi)) : EndIf
    If IsGadget(#GadgetProcessHandlingStatus) : SetGadgetFont(#GadgetProcessHandlingStatus, FontID(gFontUi)) : EndIf
    If IsGadget(#GadgetProcessHandlingList) : SetGadgetFont(#GadgetProcessHandlingList, FontID(gFontUi)) : EndIf
    If IsGadget(#GadgetProcessHandlingRefresh) : SetGadgetFont(#GadgetProcessHandlingRefresh, FontID(gFontUi)) : EndIf
    If IsGadget(#GadgetProcessHandlingClose) : SetGadgetFont(#GadgetProcessHandlingClose, FontID(gFontUi)) : EndIf
  EndIf
  If IsGadget(#GadgetProcessHandlingInfo) : ResizeGadget(#GadgetProcessHandlingInfo, UiScaleInt(18), UiScaleInt(16), UiScaleInt(824), UiScaleInt(48)) : EndIf
  If IsGadget(#GadgetProcessHandlingList) : ResizeGadget(#GadgetProcessHandlingList, UiScaleInt(18), UiScaleInt(78), UiScaleInt(824), UiScaleInt(286)) : EndIf
  If IsGadget(#GadgetProcessHandlingStatus) : ResizeGadget(#GadgetProcessHandlingStatus, UiScaleInt(18), UiScaleInt(376), UiScaleInt(824), UiScaleInt(22)) : EndIf
  If IsGadget(#GadgetProcessHandlingRefresh) : ResizeGadget(#GadgetProcessHandlingRefresh, UiScaleInt(618), UiScaleInt(414), UiScaleInt(104), UiScaleInt(28)) : EndIf
  If IsGadget(#GadgetProcessHandlingClose) : ResizeGadget(#GadgetProcessHandlingClose, UiScaleInt(738), UiScaleInt(414), UiScaleInt(104), UiScaleInt(28)) : EndIf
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

Procedure SetMainWindowRedrawEnabled(enabled.i)
  Protected redraw.i = Bool(enabled)
  If IsWindow(#WindowMain) = #False
    ProcedureReturn
  EndIf
  ForEach gUiLayout()
    If IsWindow_(gUiLayout()\Hwnd)
      SendMessage_(gUiLayout()\Hwnd, #WM_SETREDRAW, redraw, 0)
    EndIf
  Next
  ForEach gThemePageContainers()
    If IsGadget(gThemePageContainers())
      SendMessage_(GadgetID(gThemePageContainers()), #WM_SETREDRAW, redraw, 0)
    EndIf
  Next
  If IsGadget(#GadgetPanel)
    SendMessage_(GadgetID(#GadgetPanel), #WM_SETREDRAW, redraw, 0)
  EndIf
  SendMessage_(WindowID(#WindowMain), #WM_SETREDRAW, redraw, 0)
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

Procedure.i ThemePageCallback(hwnd.i, message.i, wParam.i, lParam.i)
  Protected rc.RECT
  Protected key$ = Str(hwnd)
  Protected oldProc.i
  Protected *request.LogDisplayRequest
  Select message
    Case #WM_NOTIFY
      *request = lParam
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

    Case #WM_ERASEBKGND
      If gThemeDarkActive And gThemeBackBrush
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

Procedure ApplyAppTheme(redraw.i = #True, drawCustomSurfaces.i = #True)
  Protected dark.i = ThemeUsesDarkMode()
  Protected gadget.i
  Protected themeLibrary.i
  Protected darkTheme$ = "DarkMode_Explorer"
  Protected emptyTheme$ = ""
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
  If dark
    gThemeBackColor = RGB(32, 32, 32)
    gThemeFieldBackColor = RGB(43, 43, 43)
    gThemeTextColor = RGB(245, 245, 245)
    gThemeSubtleTextColor = RGB(200, 200, 200)
    gThemeDisabledTextColor = RGB(135, 135, 135)
    gThemeBorderColor = RGB(74, 74, 74)
    gThemeAccentColor = RGB(96, 205, 255)
    gThemeTabSelectedColor = RGB(45, 45, 45)
    gThemeTabRestColor = RGB(35, 35, 35)
    gThemeBackBrush = CreateSolidBrush_(gThemeBackColor)
    gThemeFieldBackBrush = CreateSolidBrush_(gThemeFieldBackColor)
  Else
    gThemeBackColor = RGB(243, 243, 243)
    gThemeFieldBackColor = RGB(255, 255, 255)
    gThemeTextColor = RGB(32, 32, 32)
    gThemeSubtleTextColor = RGB(90, 90, 90)
    gThemeDisabledTextColor = RGB(120, 120, 120)
    gThemeBorderColor = RGB(210, 210, 210)
    gThemeAccentColor = RGB(0, 95, 184)
    gThemeTabSelectedColor = RGB(255, 255, 255)
    gThemeTabRestColor = RGB(245, 245, 245)
  EndIf

  If IsWindow(#WindowMain)
    SetWindowColor(#WindowMain, gThemeBackColor)
    ApplyWindowTitleTheme(WindowID(#WindowMain), dark)
  EndIf
  SetDarkPanelChromeVisible(dark)
  If IsGadget(#GadgetPanel)
    SetPanelOwnerDraw(dark)
    SubclassThemePage(GadgetID(#GadgetPanel))
  EndIf
  ForEach gThemePageContainers()
    If IsGadget(gThemePageContainers())
      SubclassThemePage(GadgetID(gThemePageContainers()))
    EndIf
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
          If gadget = #GadgetPanel Or (IsGadget(gadget) And GadgetType(gadget) = #PB_GadgetType_Frame)
            CallFunction(themeLibrary, "SetWindowTheme", gUiLayout()\Hwnd, @emptyTheme$, @emptyTheme$)
          Else
            CallFunction(themeLibrary, "SetWindowTheme", gUiLayout()\Hwnd, @darkTheme$, 0)
          EndIf
        Else
          CallFunction(themeLibrary, "SetWindowTheme", gUiLayout()\Hwnd, 0, 0)
        EndIf
      EndIf
      If IsGadget(gadget)
        If dark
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
  ApplyThemeFieldGadget(#GadgetThemeMode, dark)
  ApplyThemeFieldGadget(#GadgetPlanList, dark)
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
  ApplyThemeFieldGadget(#GadgetBatteryLogPreview, dark)
  ApplyThemeFieldGadget(#GadgetBatteryCompareIdleMinutes, dark)
  ApplyThemeFieldGadget(#GadgetBatteryCompareMeasureMinutes, dark)
  ApplyThemeFieldGadget(#GadgetBatteryLoadMinutes, dark)
  ApplyBatteryCompareWindowTheme()
  ApplyThemedNoticeWindowTheme()
  ApplyProcessHandlingWindowTheme()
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
    ForEach gUiLayout()
      If IsGadget(#GadgetPanel) And gUiLayout()\Parent = GadgetID(#GadgetPanel) And gUiLayout()\Gadget = 0
        RedrawWindow_(gUiLayout()\Hwnd, 0, 0, #RDW_INVALIDATE | #RDW_ERASE | #RDW_ALLCHILDREN)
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

Procedure ApplyMainWindowLayoutScale()
  Protected rc.RECT
  Protected changed.i, page.i
  Protected dpiX.i = DesktopScaledX(100), dpiY.i = DesktopScaledY(100)
  Protected updateFonts.i
  Protected width.i
  Protected height.i
  Protected shellScaleX.d
  Protected shellScaleY.d
  Protected contentScaleX.d
  Protected contentScaleY.d
  Protected gadgetScaleX.d
  Protected gadgetScaleY.d
  Protected fontScale.d
  Protected fontSize.i
  If IsWindow(#WindowMain) = #False Or ListSize(gUiLayout()) = 0
    ProcedureReturn
  EndIf
  If IsIconic_(WindowID(#WindowMain))
    ProcedureReturn
  EndIf
  If GetClientRect_(WindowID(#WindowMain), @rc)
    width = rc\right - rc\left
    height = rc\bottom - rc\top
  Else
    width = DesktopScaledX(WindowWidth(#WindowMain))
    height = DesktopScaledY(WindowHeight(#WindowMain))
  EndIf
  If width <= 0 Or height <= 0
    ProcedureReturn
  EndIf
  ; Resize the selected page now. Each other page catches up once on entry.
  page = GetGadgetState(#GadgetPanel) + 1
  changed = Bool(width <> gLayoutWidth Or height <> gLayoutHeight Or dpiX <> gLayoutDpiX Or dpiY <> gLayoutDpiY)
  If changed
    Dim gPageLaidOut.i(ListSize(gThemePageContainers()))
  ElseIf page >= 0 And page <= ArraySize(gPageLaidOut()) And gPageLaidOut(page)
    ProcedureReturn
  EndIf
  If page > 0 And page <= ArraySize(gPageLaidOut()) : gPageLaidOut(page) = #True : EndIf
  updateFonts = Bool(gLayoutWidth = 0 Or dpiX <> gLayoutDpiX Or dpiY <> gLayoutDpiY)
  gLayoutWidth = width
  gLayoutHeight = height
  gLayoutDpiX = dpiX
  gLayoutDpiY = dpiY
  If gUiBaseClientWidth <= 0 : gUiBaseClientWidth = DesktopScaledX(#MainWindowBaseWidth) : EndIf
  If gUiBaseClientHeight <= 0 : gUiBaseClientHeight = DesktopScaledY(#MainWindowBaseHeight) : EndIf
  shellScaleX = width / gUiBaseClientWidth
  shellScaleY = height / gUiBaseClientHeight
  If shellScaleX < #MainWindowMinScale : shellScaleX = #MainWindowMinScale : EndIf
  If shellScaleY < #MainWindowMinScale : shellScaleY = #MainWindowMinScale : EndIf
  contentScaleX = shellScaleX
  contentScaleY = shellScaleY
  fontScale = contentScaleX
  If contentScaleY < fontScale : fontScale = contentScaleY : EndIf
  gUiScale = fontScale
  fontSize = ClampInt(Round(#UiFontBaseSize * fontScale, #PB_Round_Nearest), #UiFontMinSize, #UiFontMaxSize)
  If gUiFontSize <> fontSize : updateFonts = #True : EndIf
  EnsureUiFonts(fontSize)
  ForEach gUiLayout()
    If gUiLayout()\Page <> page And (gUiLayout()\Page <> 0 Or Not changed) : Continue : EndIf
    If IsWindow_(gUiLayout()\Hwnd)
      gadgetScaleX = contentScaleX
      gadgetScaleY = contentScaleY
      If gUiLayout()\Parent = WindowID(#WindowMain)
        gadgetScaleX = shellScaleX
        gadgetScaleY = shellScaleY
      EndIf
      SetWindowPos_(gUiLayout()\Hwnd, 0, UiScaledCoord(gUiLayout()\X, gadgetScaleX), UiScaledCoord(gUiLayout()\Y, gadgetScaleY), UiScaledCoord(gUiLayout()\Width, gadgetScaleX), UiScaledCoord(gUiLayout()\Height, gadgetScaleY), #SWP_NOZORDER | #SWP_NOACTIVATE | #SWP_NOREDRAW)
    EndIf
  Next
  If updateFonts : ApplyUiFontsToLayout() : EndIf
  SetDarkPanelChromeVisible(gThemeDarkActive)
  DrawThemeFrames(page)
  SendThemeFramesToBack()
  DrawDarkTabBar()
  DrawDarkPanelBorderLines()
  ApplyPlanListColumnWidths()
  LayoutPlanFollowSpinner()
  LayoutBatteryCompareWindow()
  LayoutThemedNoticeWindow()
  LayoutProcessHandlingWindow()
  If changed And BatteryGraphTabVisible() And IsGadget(#GadgetBatteryGraph)
    DrawBatteryGraph()
  EndIf
  ; Repaint the final positions together, including the native controls.
  RedrawWindow_(WindowID(#WindowMain), 0, 0, #RDW_INVALIDATE | #RDW_ERASE | #RDW_FRAME | #RDW_ALLCHILDREN)
EndProcedure

; Minimal x64 CPUID wrapper. RBX is preserved because it is nonvolatile on
; Windows x64 and PureBasic expects it to survive inline assembly blocks.
