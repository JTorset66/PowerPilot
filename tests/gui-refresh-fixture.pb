  ApplySettingsToGui()
  ApplyMainWindowLayoutScale()
EndProcedure

Global mark.q, out.i, k.i, n.i, testFile.i, startDate.q, rowText$
Macro StartSample
  mark=ElapsedMilliseconds()
EndMacro
Macro Sample(label)
  WriteStringN(out, label + " " + Str(ElapsedMilliseconds()-mark) + " ms")
  FlushFileBuffers(out)
EndMacro
If Not SetEnvironmentVariable("APPDATA",GetPathPart(ProgramFilename())+"test") : End 33 : EndIf
CreateDirectory(GetEnvironmentVariable("APPDATA"))
If LCase(SettingsDirectory()) <> LCase(GetPathPart(ProgramFilename())+"test\PowerPilot") : End 34 : EndIf
EnsureSettingsDirectory()
out=CreateFile(#PB_Any,GetPathPart(ProgramFilename())+"metrics.txt")
If Not out : End 35 : EndIf
LoadSettings()
gSettings\TabZoom = 100
gSettings\BatteryLogEnabled=#True
gSettings\BatteryLogShowEvents=#True
gSettings\UsePowerPilotPlans=#False
gSettings\ThrottleMaintenance=#False
testFile=CreateFile(#PB_Any,BatteryLogPath())
If Not testFile : End 36 : EndIf
WriteStringN(testFile, BatteryLogHeader())
startDate=Date()-13400*15
For k=1 To 13400
  If k % 325 = 0
    rowText$=",,,,,,,,,,,,,,,,,app,PowerPilot start,,,"
  Else
    rowText$=",100.00,1,"+Str(k%2)+",0,65512,65512,67144,2.4,0,0,-1,-1,-1,0.00,0.78,0,battery,,,70,0"
  EndIf
  WriteStringN(testFile,IsoTimestamp(startDate+k*15)+rowText$)
Next
CloseFile(testFile)
StartSample
CreateMainWindow(#False)
Sample("create_window")
gWindowPreparingForDisplay=#True
StartSample
LoadBatteryGraphFromLog()
Sample("load_graph")
StartSample
PruneBatteryLog()
Sample("prune_log")
StartSample
QueryBatteryStatus()
Sample("query_battery")
StartSample
QueryScreenBrightnessPercent()
Sample("brightness")
StartSample
RefreshBatteryLogPreview()
Sample("overview_preview")
StartSample
RefreshBatteryStatsSummary()
Sample("overview_stats")
StartSample
PrepareWindowForDisplay()
Sample("tray_prepare")
For k=1 To 3
  StartSample
  RefreshBattery(#True,#True)
  Sample("overview_power_event")
Next
If gLogPreviewCount Or gLogPreviewBytes <> -1 : End 40 : EndIf
SetGadgetState(#GadgetPanel, #TabPowerPilotLog)
StartSample
RefreshBatteryLogPreview()
Sample("log_open")
If gLogPreviewCount <> 13404 Or CountGadgetItems(#GadgetBatteryLogPreview) <> 100 : End 41 : EndIf
If gLogPageStart<>13304 Or GetGadgetState(#GadgetBatteryLogPreview)<>99 : End 42 : EndIf
ShowLogPage(300,#False)
If gLogCells(24,1)<>"APP" Or StringField(BatteryLogPreviewRowText(24), 2, #TAB$) <> "APP" : End 43 : EndIf
If gLogCells(25,1)<>"100.00%" Or gLogCells(25,9)<>"70%" : End 44 : EndIf
; Check the text Windows actually gets through the virtual list callback.
Global request.LVITEM, buffer$ = Space(63)
request\mask = #LVIF_TEXT
request\iItem = 24
request\iSubItem = 1
request\pszText = @buffer$
request\cchTextMax = 64
If Not SendMessage_(GadgetID(#GadgetBatteryLogPreview), #LVM_GETITEM, 0, @request) : End 67 : EndIf
If PeekS(request\pszText) <> "APP" : End 68 : EndIf
SetGadgetItemState(#GadgetBatteryLogPreview, 10, #PB_ListIcon_Selected)
SetGadgetItemState(#GadgetBatteryLogPreview, 55, #PB_ListIcon_Selected)

WriteStringN(out,"log_count "+Str(CountGadgetItems(#GadgetBatteryLogPreview)))
For k=1 To 2
  StartSample
  RefreshBattery(#True,#True)
  Sample("log_power_event")
Next
If gLogPreviewCount<>13406 Or gLogPageStart<>300 Or gLogCells(24,1)<>"APP" : End 45 : EndIf
If Not (GetGadgetItemState(#GadgetBatteryLogPreview,10) & #PB_ListIcon_Selected) Or Not (GetGadgetItemState(#GadgetBatteryLogPreview,55) & #PB_ListIcon_Selected) : End 46 : EndIf
gSettings\BatteryLogShowEvents=#False
RefreshBatteryLogPreview()
ShowLogPage(300,#False)
If gLogPreviewCount<>13365 Or gLogCells(24,1)<>"100.00%" : End 47 : EndIf
gSettings\BatteryLogShowEvents=#True
RefreshBatteryLogPreview()
If gLogPreviewCount <> 13406 Or gLogPageStart <> 13306 : End 48 : EndIf
WriteStringN(out,"All "+Str(gLogPreviewCount)+" rows indexed. Selection, filters and columns passed")

HandleAction(#GadgetLogOldest)
If gLogPageStart <> 0 Or gLogPageCount <> 100 : End 49 : EndIf
ShowLogPage(6, #False)
HandleAction(#GadgetLogOlder)
If gLogPageStart <> 0 Or gLogPageCount <> 6 : End 50 : EndIf
HandleAction(#GadgetLogNewer)
If gLogPageStart <> 6 Or gLogPageCount <> 100 : End 51 : EndIf
ShowLogPage(13300, #False)
HandleAction(#GadgetLogNewer)
If gLogPageStart <> 13400 Or gLogPageCount <> 6 : End 52 : EndIf
HandleAction(#GadgetLogOlder)
If gLogPageStart <> 13300 Or gLogPageCount <> 100 : End 53 : EndIf
HandleAction(#GadgetLogLatest)
If gLogPageStart <> 13306 Or gLogPageCount <> 100 : End 54 : EndIf
ShowLogPage(300,#False)
SetGadgetItemState(#GadgetBatteryLogPreview, 10, #PB_ListIcon_Selected)
SetGadgetItemState(#GadgetBatteryLogPreview, 55, #PB_ListIcon_Selected)
rowText$ = BatteryLogPreviewRowText(10) + #CRLF$ + BatteryLogPreviewRowText(55)
CopyBatteryLogRow()
If clipboard$ <> rowText$ : End 65 : EndIf
; Use the actual list and header windows to verify paint, rather than
; checking palette variables alone. Read away from text and focus lines.
Procedure CheckReportPaint(id.i, selectedRow.i, parity.i)
  Protected hwnd.i = GadgetID(id), header.i = SendMessage_(hwnd,#LVM_GETHEADER,0,0)
  Protected rc.RECT, img.i, dc.i, row.i, expected.i, actual.i, flags.i
  GetClientRect_(hwnd,@rc)
  img = CreateImage(#PB_Any,rc\right,rc\bottom,24)
  If Not img : End 204 : EndIf
  dc = StartDrawing(ImageOutput(img))
  If Not dc Or Not header : End 205 : EndIf
  SendMessage_(hwnd,#LVM_ENSUREVISIBLE,0,0)
  SendMessage_(hwnd,#WM_PRINTCLIENT,dc,#PRF_CLIENT | #PRF_ERASEBKGND)
  For row=0 To 3
    If id = #GadgetPlanList And row = 3 : Break : EndIf
    rc\left = #LVIR_BOUNDS
    If Not SendMessage_(hwnd,#LVM_GETITEMRECT,row,@rc) : End 206 : EndIf
    flags = SendMessage_(hwnd,#LVM_GETITEMSTATE,row,#LVIS_SELECTED)
    If row = selectedRow Or (id = #GadgetBatteryLogPreview And row = 3)
      If Not flags : End 207 : EndIf
      expected = gThemeRowSelected
    Else
      If flags : End 208 : EndIf
      If (row+parity) & 1 : expected = gThemeRowOdd : Else : expected = gThemeRowEven : EndIf
    EndIf
    actual = GetPixel_(dc, DesktopScaledX(34), rc\top+2)
    If actual <> expected
      WriteStringN(out,"Paint mismatch in list "+Str(id)+", row "+Str(row)+", theme "+Str(gSettings\ThemeMode)+": "+Hex(actual)+" vs "+Hex(expected))
      FlushFileBuffers(out)
      End 209
    EndIf
  Next
  SendMessage_(header,#WM_PRINTCLIENT,dc,#PRF_CLIENT | #PRF_ERASEBKGND)
  If GetPixel_(dc,DesktopScaledX(34),2) <> gThemeListHeader : End 210 : EndIf
  StopDrawing()
  FreeImage(img)
EndProcedure

Global palette.i, intensity.i, savedPalette.i = gSettings\ThemeMode, savedStrength.i = gSettings\StrongColors
Global paletteChecks.i, planHeader.i = SendMessage_(GadgetID(#GadgetPlanList),#LVM_GETHEADER,0,0)
If Not (GetWindowLongPtr_(planHeader,#GWL_STYLE) & $0800) : End 211 : EndIf
If GetWindowLongPtr_(SendMessage_(GadgetID(#GadgetBatteryLogPreview),#LVM_GETHEADER,0,0),#GWL_STYLE) & $0800 : End 212 : EndIf
For palette=#ThemeModeWindows To #ThemeModeLast
  For intensity=0 To Bool(palette >= #ThemeModeTeal)
    gSettings\ThemeMode=palette
    gSettings\StrongColors=intensity
    ApplyAppTheme(#True)
    If gThemeRowEven = gThemeRowOdd Or gThemeRowSelected = gThemeRowEven Or gThemeRowSelected = gThemeRowOdd : End 213 : EndIf
    SetGadgetState(#GadgetPanel,1)
    ApplyMainWindowLayoutScale()
    DisableGadget(#GadgetPlanList,#False)
    SetGadgetState(#GadgetPlanList,2)
    CheckReportPaint(#GadgetPlanList,2,0)
    SetGadgetState(#GadgetPanel,#TabPowerPilotLog)
    ApplyMainWindowLayoutScale()
    ShowLogPage(300+intensity,#False)
    SetGadgetState(#GadgetBatteryLogPreview,2)
    SetGadgetItemState(#GadgetBatteryLogPreview,3,#PB_ListIcon_Selected)
    CheckReportPaint(#GadgetBatteryLogPreview,2,intensity)
    paletteChecks + 1
  Next
Next
gSettings\ThemeMode=savedPalette : gSettings\StrongColors=savedStrength
ApplyAppTheme(#True)
UpdateDependentSettingControls()
ShowLogPage(300,#False)
WriteStringN(out, Str(paletteChecks)+" palettes passed painted Log and Plans rows, selection and header checks.")
FlushFileBuffers(out)

; Click the second column in the actual controls. Releasing over another
; row cancels the gesture. One click must not collapse a Log multiselection.
Procedure ClickReportCell(id.i, row.i, releaseDelta.i = 0)
  Protected hwnd.i = GadgetID(id), area.RECT, x.i, y.i
  SendMessage_(hwnd,#LVM_ENSUREVISIBLE,row,0)
  area\top = 1
  If Not SendMessage_(hwnd,#LVM_GETSUBITEMRECT,row,@area) : End 221 : EndIf
  x = (area\left+area\right)/2 : y = (area\top+area\bottom)/2
  ; The native control tracks an ordinary click inside WM_LBUTTONDOWN.
  ; Queue its release before dispatch, without moving the real pointer.
  Protected msg.MSG
  PostMessage_(hwnd,#WM_LBUTTONDOWN,#MK_LBUTTON,(y << 16) | x)
  y + releaseDelta*(area\bottom-area\top)
  PostMessage_(hwnd,#WM_LBUTTONUP,0,(y << 16) | x)
  While PeekMessage_(@msg,hwnd,#WM_LBUTTONDOWN,#WM_LBUTTONUP,#PM_REMOVE)
    DispatchMessage_(@msg)
  Wend
EndProcedure

Global logList.i = GadgetID(#GadgetBatteryLogPreview)
SetGadgetState(#GadgetPanel,#TabPowerPilotLog)
ApplyMainWindowLayoutScale()
SetGadgetState(#GadgetBatteryLogPreview,2)
SetGadgetItemState(#GadgetBatteryLogPreview,72,#PB_ListIcon_Selected)
ClickReportCell(#GadgetBatteryLogPreview,72)
If SendMessage_(logList,#LVM_GETSELECTEDCOUNT,0,0) <> 1 Or GetGadgetState(#GadgetBatteryLogPreview) <> 2 : End 222 : EndIf
ClickReportCell(#GadgetBatteryLogPreview,2,1)
If GetGadgetState(#GadgetBatteryLogPreview) <> 2 : End 223 : EndIf
ClickReportCell(#GadgetBatteryLogPreview,2)
If SendMessage_(logList,#LVM_GETSELECTEDCOUNT,0,0) : End 224 : EndIf
ClickReportCell(#GadgetBatteryLogPreview,7)
If GetGadgetState(#GadgetBatteryLogPreview) <> 7 : End 225 : EndIf
SetGadgetState(#GadgetPanel,1)
ApplyMainWindowLayoutScale()
SetGadgetState(#GadgetUsePowerPilotPlans,#True)
DisableGadget(#GadgetPlanList,#False)
SetGadgetState(#GadgetPlanList,1)
HandleAction(#GadgetPlanList)
SetGadgetText(#GadgetPlanSummary,"Draft")
ClickReportCell(#GadgetPlanList,1)
HandleAction(#GadgetPlanList)
If GetGadgetState(#GadgetPlanList) <> -1 Or Not gPlanRowCleared : End 226 : EndIf
If IsWindowEnabled_(GadgetID(#GadgetPlanSave)) Or IsWindowEnabled_(GadgetID(#GadgetPlanReset)) : End 227 : EndIf
RefreshPlanList()
If GetGadgetState(#GadgetPlanList) <> -1 Or Not IsWindowEnabled_(GadgetID(#GadgetPlanList)) : End 228 : EndIf
ClickReportCell(#GadgetPlanList,1)
HandleAction(#GadgetPlanList)
If Not IsWindowEnabled_(GadgetID(#GadgetPlanSave)) Or GetGadgetText(#GadgetPlanSummary) <> "Draft" : End 229 : EndIf
ClickReportCell(#GadgetPlanList,2)
HandleAction(#GadgetPlanList)
If gSelectedPlan <> 2 Or GetGadgetText(#GadgetPlanSummary) <> gPlans(2)\Description : End 230 : EndIf
SetGadgetState(#GadgetUsePowerPilotPlans,#False)
UpdateDependentSettingControls()
WriteStringN(out,"Click-to-clear passed on scrolled Log cells, several selections, cancelled clicks and the plan editor.")
FlushFileBuffers(out)

n = FileSize(BatteryLogPath())
SetGadgetState(#GadgetPanel, #TabBatteryStats)
SetGadgetState(#GadgetLogShowAverage, #False)
HandleAction(#GadgetLogShowAverage)
If GetGadgetItemAttribute(#GadgetBatteryLogPreview,#PB_Ignore,#PB_ListIcon_ColumnWidth,2) <> 0 : End 55 : EndIf
SetGadgetState(#GadgetLogShowAverage, #True)
HandleAction(#GadgetLogShowAverage)
If GetGadgetItemAttribute(#GadgetBatteryLogPreview,#PB_Ignore,#PB_ListIcon_ColumnWidth,2) <= 0 : End 56 : EndIf
If FileSize(BatteryLogPath()) <> n : End 57 : EndIf
WriteStringN(out,"First, last and partial pages passed. Column toggles added no samples.")

StartSample
RefreshBatteryStatsSummary()
Sample("stats_open")
SetGadgetState(#GadgetPanel, #TabBatteryGraph)
StartSample
DrawBatteryGraph()
Sample("graph_draw")
SetGadgetState(#GadgetPanel, #TabBatteryTest)
StartSample
RefreshBattery(#True)
Sample("battery_test")

; Test CSV export with the fixture's private string in place of the system clipboard.
SetGadgetState(#GadgetPanel, #TabPowerPilotLog)
RefreshBatteryLogPreview()
HandleAction(#GadgetLogLatest)
n = gLogPreviewCount
RefreshBattery(#True,#True)
If gLogPageStart + gLogPageCount <> n + 1 Or GetGadgetState(#GadgetBatteryLogPreview) <> 99 : End 66 : EndIf
n = gLogPreviewCount  ; Copy adds a separate "CSV log copied" marker afterwards.
CopyBatteryLogAll()
If CountString(clipboard$, #LF$) <> n + 1 Or Left(clipboard$, Len(BatteryLogHeader())) <> BatteryLogHeader() : End 58 : EndIf
If Not FindString(clipboard$,gLogPreviewLines(n-1)) : End 59 : EndIf
testFile=CreateFile(#PB_Any,BatteryLogPath())
rowText$ = Mid(gLogPreviewLines(0),20)
WriteStringN(testFile,"timestamp,old-header")
WriteStringN(testFile,IsoTimestamp(Date()-#BatteryLogRetentionSeconds-10)+rowText$)
WriteStringN(testFile,IsoTimestamp(Date())+rowText$)
CloseFile(testFile)
EnsureBatteryLogHeaderCurrent()
testFile=ReadFile(#PB_Any, BatteryLogPath())
rowText$ = ReadString(testFile, #PB_File_IgnoreEOL)
CloseFile(testFile)
If CountString(rowText$, #LF$) <> 3 Or Left(rowText$, Len(BatteryLogHeader())) <> BatteryLogHeader() : End 64 : EndIf
PruneBatteryLog(#True)
RefreshBatteryLogPreview()
If gLogPreviewCount <> 1 Or gLogPageCount <> 1 : End 60 : EndIf
If gBatteryLogNextPrune < Date() + #BatteryLogRetentionSeconds - 60 : End 61 : EndIf
If Not DeleteFile(BatteryLogPath()) : End 62 : EndIf
RefreshBatteryLogPreview()
If gLogPageCount Or gLogPreviewCount Or CountGadgetItems(#GadgetBatteryLogPreview) : End 63 : EndIf
WriteStringN(out,"Full CSV, retention, old header and missing log passed.")

; Read-only process snapshots must work without starting a helper.
Global NewList snapshots.ProcessHandlingSample()
StartSample
CaptureProcessHandlingSamples(snapshots())
Sample("native_process_scan")
If gProcessHandlingLastNativeSeen = 0 Or gProcessHandlingLastFallbackUsed : End 70 : EndIf
n = 0
ForEach snapshots()
  If snapshots()\Pid = GetCurrentProcessId_() And LCase(snapshots()\Name) = LCase(GetFilePart(ProgramFilename()))
    n = 1
  EndIf
Next
If Not n : End 71 : EndIf
If ResumeNameFromMessage("Entering sleep") <> "Wake" : End 72 : EndIf
If ResumeNameFromMessage("Sleep, then hibernation") <> "Return from hibernation" : End 73 : EndIf
If ResumeNameFromMessage("") <> "" : End 74 : EndIf
If Not simulatedBattery
  StartSample
  n = CurrentBootTime()
  Sample("boot_time")
  If n <= 0 Or n > Date() : End 75 : EndIf
  StartSample
  RecentResumeEventName()
  Sample("resume_check")
EndIf

SetGadgetState(#GadgetPanel,0)
If simulatedBattery
  ; Only automatic notifications with no physical change may be coalesced.
  gSettings\BatteryLogIntervalMinutes = 5
  RefreshBattery(#True,#True)
  n = FileSize(BatteryLogPath())
  For k = 1 To 10
    gBattery\Charging = Bool(k % 2)
    RefreshBattery(#True,#False,#True)
  Next
  If FileSize(BatteryLogPath()) <> n : End 76 : EndIf
  gLastBatteryLogTime - 301
  RefreshBattery(#True,#False,#True)
  If FileSize(BatteryLogPath()) <= n : End 77 : EndIf
  n = FileSize(BatteryLogPath())
  gBattery\Connected = #False
  RefreshBattery(#True,#False,#True)
  If FileSize(BatteryLogPath()) <= n : End 78 : EndIf
  n = FileSize(BatteryLogPath())
  gBattery\ChargeRateMW = 1000
  If FullIdleCapacity() <> 0 : End 84 : EndIf
  gBattery\ChargeRateMW = 0
  gBattery\RemainingMWh - 1
  If FullIdleCapacity() <> 0 : End 85 : EndIf
  RefreshBattery(#True,#False,#True)
  If FileSize(BatteryLogPath()) <= n : End 86 : EndIf
  n = FileSize(BatteryLogPath())
  RefreshBattery(#True,#True)
  If FileSize(BatteryLogPath()) <= n : End 79 : EndIf
  WriteStringN(out,"Idle flags, scheduled logging, charge rate, capacity, reconnect and manual refresh passed.")
EndIf

; Fixed zoom follows the saved setting. Fit also responds to client size.
Global Dim widths.i(#MainTabCount-1)
Global pass.i, container.i
Global initialButtonHeight.i = GadgetHeight(#GadgetScreenSaverSettings)
Global initialFont.i = gUiFontSize
Global initialShellHeight.i = GadgetHeight(#GadgetExit)
Global selectedZoom.i, originalWidth.i, originalHeight.i, rowCount.i, zoomIndex.i, viewport.i
If CountGadgetItems(#GadgetPanel) <> 10 Or ListSize(gThemePageContainers()) <> #MainTabCount : End 80 : EndIf
If GetGadgetItemText(#GadgetPanel,#MainTabCount-1) <> "Settings" : End 174 : EndIf
; Verify the actual native parents. A hidden control on its old tab would
; otherwise pass geometry checks on the new page.
Global settingsHost.i = gTabSurfaces(#TabSettings+1)\Host
ForEach gUiLayout()
  Select gUiLayout()\Gadget
    Case #GadgetZoom, #GadgetThemeMode, #GadgetStrongColors, #GadgetShowToolTips, #GadgetAutoStart, #GadgetKeepSettings, #GadgetSettingsExport, #GadgetSettingsImport, #GadgetSaveWindow, #GadgetResetWindow, #GadgetWindowSummary
      If gUiLayout()\Parent <> settingsHost : End 175 : EndIf
    Case #GadgetBlankScreen, #GadgetScreenSaverSettings
      If gUiLayout()\Parent <> settingsHost : End 176 : EndIf
    Case #GadgetBatteryAnalysisRefresh, #GadgetLogShowAverage
      If gUiLayout()\Parent <> gTabSurfaces(#TabBatteryStats+1)\Host : End 177 : EndIf
  EndSelect
Next
If GetGadgetText(#GadgetZoom) <> "100%" Or initialFont <> #UiFontBaseSize : End 84 : EndIf
If GetGadgetText(#GadgetBlankScreen) <> "Screen saver mode" : End 85 : EndIf
For pass = 0 To 2
  ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,#MainWindowBaseWidth+(pass%2)*100,#MainWindowBaseHeight+(pass%2)*90)
  For k = 0 To #MainTabCount-1
    SetGadgetState(#GadgetPanel,k)
    RefreshSelectedTab()
    If Not gPageLaidOut(k+1) : End 81 : EndIf
    If gUiFontSize <> initialFont Or GadgetHeight(#GadgetScreenSaverSettings) <> initialButtonHeight : End 86 : EndIf
    SelectElement(gThemePageContainers(),k)
    container = gThemePageContainers()
    Select pass
      Case 0
        widths(k) = GadgetWidth(container)
      Case 1
        If GadgetWidth(container) <= widths(k) : End 82 : EndIf
      Case 2
        If Abs(GadgetWidth(container) - widths(k)) > 1 : End 83 : EndIf
    EndSelect
  Next
Next
WriteStringN(out,"All ten tabs grew and returned to their base width.")
SetGadgetState(#GadgetPanel,0)
StartSample
For k=1 To 20
  ResizeWindow(#WindowMain, #PB_Ignore, #PB_Ignore, #MainWindowBaseWidth+k*3, #MainWindowBaseHeight+k*3)
  ApplyMainWindowLayoutScale()
Next
Sample("resize20")

; Simulate clicks on the measured native captions, including the second
; and third rows. Do not send any input to the desktop or the tray app.
Global tid.i = GadgetID(#GadgetPanel), caption.RECT, bounds.RECT, hitX.i, hitY.i, packedPoint.i
Global testWidth.i, tabIndex.i, prevRows.i = 99, actionBounds.RECT
For testWidth = 512 To 1052 Step 20
  ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,testWidth,720)
  ApplyMainWindowLayoutScale()
  GetClientRect_(tid,@bounds)
  GetWindowRect_(GadgetID(#GadgetHideToTray),@actionBounds)
  MapWindowPoints_(0,tid,@actionBounds,2)
  If bounds\right > actionBounds\left Or GadgetY(#GadgetExit) <> GadgetY(#GadgetHideToTray) : End 197 : EndIf
  rowCount = SendMessage_(tid,#TCM_GETROWCOUNT,0,0)
  If rowCount > prevRows Or (testWidth >= 1012 And rowCount <> 1) : End 198 : EndIf
  prevRows = rowCount
  For tabIndex=0 To #MainTabCount-1
    If Not SendMessage_(tid,#TCM_GETITEMRECT,tabIndex,@caption) : End 199 : EndIf
    If caption\left < 0 Or caption\top < 0 Or caption\bottom > bounds\bottom Or caption\right > bounds\right : End 200 : EndIf
    hitX=(caption\left+caption\right)/2 : hitY=(caption\top+caption\bottom)/2
    packedPoint=(hitY << 16) | hitX
    SendMessage_(tid,#WM_LBUTTONDOWN,#MK_LBUTTON,packedPoint)
    SendMessage_(tid,#WM_LBUTTONUP,0,packedPoint)
    If GetGadgetState(#GadgetPanel) <> tabIndex : End 201 : EndIf
  Next
  ApplyMainWindowLayoutScale()
  If gVisibleTabPage <> #TabSettings+1 : End 202 : EndIf
Next
SetGadgetState(#GadgetPanel,0)
SendMessage_(tid,#WM_KEYDOWN,#VK_RIGHT,0)
SendMessage_(tid,#WM_KEYDOWN,#VK_SPACE,0)
SendMessage_(tid,#WM_KEYUP,#VK_SPACE,0)
If GetGadgetState(#GadgetPanel) <> 1 : End 203 : EndIf
WriteStringN(out,"280 tab clicks across 28 widths passed. Header commands, wrapping and keyboard selection passed.")
FlushFileBuffers(out)

; Exercise the same command as the Settings combo box, including persistence.
; A tab can wrap into two rows and the panel content must still fit below it.
Global pageRect.RECT, panelRect.RECT, itemRect.RECT, activeParent.i
Global outer.RECT, section.RECT, overlap.RECT, sectionCount.i, sectionIndex.i
Global Dim sections.RECT(ListSize(gThemeFrames()))
Global previousColumn.i = BatteryLogColumnWidth(0)
Global pageCount.i
Global fit.i
; Let the hidden test window exceed the current desktop, so an ultrawide
; viewport is tested even on a laptop. The production limits stay intact.
WindowBounds(#WindowMain,#MainWindowMinWidth,#MainWindowMinHeight,7680,2160)
For zoomIndex=0 To CountGadgetItems(#GadgetZoom)-1
  SetGadgetState(#GadgetPanel,0)
  ApplyMainWindowLayoutScale()
  originalWidth = WindowWidth(#WindowMain)
  originalHeight = WindowHeight(#WindowMain)
  selectedZoom = Val(GetGadgetItemText(#GadgetZoom,zoomIndex))
  fit = Bool(zoomIndex = CountGadgetItems(#GadgetZoom)-1)
  If fit : selectedZoom = #TabZoomFit : EndIf
  SetGadgetState(#GadgetZoom,zoomIndex)
  HandleAction(#GadgetZoom)
  If selectedZoom <> gSettings\TabZoom Or Abs(gUiScale*100-EffectiveTabZoom(originalWidth,originalHeight,gTabContentY)) > 0.01 : End 87 : EndIf
  If WindowWidth(#WindowMain) <> originalWidth Or WindowHeight(#WindowMain) <> originalHeight : End 88 : EndIf
  If GadgetHeight(#GadgetExit) <> initialShellHeight : End 90 : EndIf
  If Not OpenPreferences(SettingsPath()) : End 91 : EndIf
  If ReadPreferenceInteger("TabZoom",0) <> selectedZoom : End 92 : EndIf
  ClosePreferences()
  ; Exercise a larger window followed by Restore Down and a narrower size.
  ; The restored client at 125% has room for two compact columns, even
  ; though its unzoomed content is narrower than the old 848 pixel cutoff.
  For viewport=0 To 7
    Select viewport
      Case 0 : ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,540,580)
      Case 1 : ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,1160,820)
      Case 2 : ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,#MainWindowBaseWidth,#MainWindowBaseHeight)
      Case 3 : ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,900,680)
      Case 4 : ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,1920,1030)
      Case 5 : ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,3440,1080)
      ; At 150% Windows scaling this client covers 7680 x 2160 device pixels.
      Case 6 : ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,5120,1440)
      Case 7 : ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,1706,996)
    EndSelect
    For k=0 To #MainTabCount-1
      SetGadgetState(#GadgetPanel,k)
      ApplyMainWindowLayoutScale()
      If gUiFontSize <> Round(#UiFontBaseSize*gUiScale,#PB_Round_Nearest) : End 93 : EndIf
      If Not fit And Abs(gUiScale*100-selectedZoom) > 0.01 : End 147 : EndIf
      If fit
        If viewport = 0 And gLayoutZoom <> 80 : End 148 : EndIf
        If viewport = 2 And gLayoutZoom <> 100 : End 149 : EndIf
        If viewport = 5 And gLayoutZoom <> 145 : End 150 : EndIf
        If viewport = 6 And (gLayoutZoom <> 200 Or Abs(WindowWidth(#WindowMain)-5120) > 1) : End 170 : EndIf
        If k = 0
          WriteStringN(out, "Fit " + Str(WindowWidth(#WindowMain))+" x "+Str(WindowHeight(#WindowMain))+" @ "+Str(DesktopScaledX(100))+"% -> "+Str(gLayoutZoom)+"% (vp "+Str(viewport)+")")
          FlushFileBuffers(out)
        EndIf
        If viewport >= 5 And k = #TabBatteryGraph And GadgetWidth(#GadgetBatteryGraph) < WindowWidth(#WindowMain)-240 : End 151 : EndIf
        If viewport >= 5 And k = #TabPowerPilotLog And GadgetWidth(#GadgetBatteryLogPreview) < WindowWidth(#WindowMain)-240 : End 152 : EndIf
      EndIf
      If GadgetX(#GadgetHideToTray)+GadgetWidth(#GadgetHideToTray) >= GadgetX(#GadgetExit) : End 153 : EndIf
      If Abs(GadgetX(#GadgetExit)+GadgetWidth(#GadgetExit)-WindowWidth(#WindowMain)+16) > 1 : End 154 : EndIf
      If gSettings\TabZoom <> selectedZoom Or GadgetHeight(#GadgetExit) <> initialShellHeight : End 94 : EndIf
      SelectElement(gThemePageContainers(),k)
      container = gThemePageContainers()
      If k = 0 And ((viewport = 2 And selectedZoom = 100) Or (viewport = 7 And selectedZoom >= 80 And selectedZoom <= 125))
        If GetGadgetAttribute(container,#PB_ScrollArea_InnerHeight) > GadgetHeight(container) : End 185 : EndIf
      EndIf
      ; At the transition from four status values to four summary
      ; columns, the last card must still reach the right-hand margin.
      If k = 0
        If Abs(GadgetX(#GadgetOverviewDisplay)+GadgetWidth(#GadgetOverviewDisplay)-GadgetX(gFrameState)-GadgetWidth(gFrameState)) > UiScaleInt(5) : End 220 : EndIf
      EndIf
      If k = #TabSettings
        If Abs(GadgetHeight(#GadgetScreenSaverSettings)-UiScaleInt(32)) > 1 : End 89 : EndIf
        If GetParent_(GadgetID(gScreenSaverHint)) <> settingsHost : End 214 : EndIf
        If GadgetY(#GadgetBlankScreen) <= GadgetY(#GadgetSettingsImport)+GadgetHeight(#GadgetSettingsImport) : End 215 : EndIf
        If GadgetX(#GadgetBlankScreen)+GadgetWidth(#GadgetBlankScreen) > GadgetX(#GadgetScreenSaverSettings) : End 216 : EndIf
        If GadgetY(gScreenSaverHint) < GadgetY(#GadgetScreenSaverSettings)+GadgetHeight(#GadgetScreenSaverSettings) And GadgetX(gScreenSaverHint) < GadgetX(#GadgetScreenSaverSettings)+GadgetWidth(#GadgetScreenSaverSettings) : End 217 : EndIf
      EndIf
      If k = #TabSettings And Not FindString(GetGadgetText(#GadgetZoomSummary), Str(gLayoutZoom)+"%") : End 186 : EndIf
      If viewport = 2 And selectedZoom = 125
        If GetGadgetAttribute(container,#PB_ScrollArea_InnerWidth) > GadgetWidth(container) : End 102 : EndIf
        If k = #TabSettings And GadgetX(#GadgetZoom) < GadgetWidth(#GadgetThemeMode) : End 187 : EndIf
        Select k
          Case 0
            If GadgetY(gFrameProcessor) <> GadgetY(gFrameOverviewBattery) Or GadgetX(gFrameProcessor) <= GadgetX(gFrameOverviewBattery)+GadgetWidth(gFrameOverviewBattery) : End 103 : EndIf
          Case 1
            If GadgetX(#GadgetPlanDcBoost) <= GadgetX(#GadgetPlanAcBoost)+GadgetWidth(#GadgetPlanAcBoost) : End 106 : EndIf
          Case 2
            If GadgetX(#GadgetThrottleMaintenance) <= GadgetX(#GadgetEnergySaverMode)+GadgetWidth(#GadgetEnergySaverMode) : End 107 : EndIf
          Case 3
            If GadgetX(#GadgetBatteryLogMinutes) <= GadgetX(#GadgetBatteryLogEnabled)+GadgetWidth(#GadgetBatteryLogEnabled) : End 108 : EndIf
          Case 4
            If GadgetY(gFrameBatteryStatus) <> GadgetY(gFrameBatteryEstimate) : End 109 : EndIf
          Case 5
            If GadgetX(#GadgetBatteryOffLossSummary) <= GadgetX(#GadgetBatterySessionSummary)+GadgetWidth(#GadgetBatterySessionSummary) : End 110 : EndIf
            If GadgetX(#GadgetBatteryAnalysisRefresh) <= GadgetX(#GadgetLogShowAverage)+GadgetWidth(#GadgetLogShowAverage) : End 111 : EndIf
          Case 6
            If GadgetX(#GadgetPowerUseStatus) <= GadgetX(#GadgetPowerUseSummary)+GadgetWidth(#GadgetPowerUseSummary) : End 112 : EndIf
          Case 7
            If GadgetX(#GadgetBatteryTestGuide) <= GadgetX(#GadgetBatteryTestEnd)+GadgetWidth(#GadgetBatteryTestEnd) : End 113 : EndIf
            If GadgetY(#GadgetBatteryTestElapsed) <= GadgetY(#GadgetBatteryTestPhase) : End 114 : EndIf
          Case 8
            If GadgetX(#GadgetAboutData) <= GadgetX(#GadgetAboutOperation)+GadgetWidth(#GadgetAboutOperation) : End 115 : EndIf
          Case #TabSettings
            If GadgetX(#GadgetZoom) <= GadgetX(#GadgetThemeMode)+GadgetWidth(#GadgetThemeMode) : End 104 : EndIf
            If GadgetX(#GadgetSettingsImport) <= GadgetX(#GadgetSettingsExport)+GadgetWidth(#GadgetSettingsExport) : End 178 : EndIf
            If GadgetY(gScreenSaverHint) <= GadgetY(#GadgetScreenSaverSettings)+GadgetHeight(#GadgetScreenSaverSettings) : End 105 : EndIf
        EndSelect
      EndIf
      ; The header shares its row with both commands. The separate page
      ; starts below the lowest row and uses the former footer as well.
      GetWindowRect_(GadgetID(#GadgetPanel), @panelRect)
      GetWindowRect_(GadgetID(container), @pageRect)
      MapWindowPoints_(0,WindowID(#WindowMain),@pageRect,2)
      If GadgetY(container) < GadgetY(#GadgetPanel)+GadgetHeight(#GadgetPanel) Or GadgetY(container) < GadgetY(#GadgetExit)+GadgetHeight(#GadgetExit) : End 95 : EndIf
      If Abs(pageRect\bottom-DesktopScaledY(WindowHeight(#WindowMain)-12)) > 3 Or Abs(GadgetWidth(container)-WindowWidth(#WindowMain)+32) > 2 : End 188 : EndIf
      If GetParent_(GadgetID(container)) <> WindowID(#WindowMain) Or gVisibleTabPage <> k+1 : End 189 : EndIf
      ForEach gThemePageContainers()
        If Bool(GetWindowLongPtr_(GadgetID(gThemePageContainers()),#GWL_STYLE) & #WS_VISIBLE) <> Bool(gThemePageContainers() = container) : End 190 : EndIf
      Next
      If viewport=0 And GetGadgetAttribute(container,#PB_ScrollArea_InnerHeight) <= GadgetHeight(container) And selectedZoom >= 100 : End 96 : EndIf
      ; Compare painted edges with the actual scroll child in device pixels.
      activeParent = gTabSurfaces(k+1)\Host
      outer = gTabSurfaces(k+1)\Bounds
      If Not activeParent Or outer\left < 0 Or outer\top < 0 : End 133 : EndIf
      ; Every page must fill its viewport or scroll. Fixed percentages
      ; must not reintroduce a content cap or a large centered margin.
      If outer\left > UiDpiScaleX(12) Or outer\top > UiDpiScaleY(8) : End 179 : EndIf
      If outer\right < DesktopScaledX(GadgetWidth(container)-28)-UiDpiScaleX(12) Or outer\bottom < DesktopScaledY(GadgetHeight(container)-28)-UiDpiScaleY(8) : End 180 : EndIf
      If Abs(outer\left+outer\right-DesktopScaledX(GetGadgetAttribute(container,#PB_ScrollArea_InnerWidth))) > DesktopScaledX(5) Or Abs(outer\top+outer\bottom-DesktopScaledY(GetGadgetAttribute(container,#PB_ScrollArea_InnerHeight))) > DesktopScaledY(5)
        WriteStringN(out,"Off-center page "+Str(k)+" zoom "+Str(selectedZoom)+" viewport "+Str(viewport))
        FlushFileBuffers(out)
        End 134
      EndIf
      sectionCount = 0
      ForEach gThemeFrames()
        If gThemeFrames()\Page <> k+1 : Continue : EndIf
        If GetParent_(GadgetID(gThemeFrames()\Gadget)) <> activeParent : End 135 : EndIf
        section = gThemeFrames()\Bounds
        If IsRectEmpty_(@section) Or section\left <= outer\left Or section\top <= outer\top Or section\right >= outer\right Or section\bottom >= outer\bottom : End 136 : EndIf
        For sectionIndex = 0 To sectionCount-1
          If IntersectRect_(@overlap,@section,@sections(sectionIndex)) : End 137 : EndIf
        Next
        sections(sectionCount) = section
        sectionCount + 1
      Next
      If sectionCount = 0 : End 138 : EndIf
      ForEach gUiLayout()
        If gUiLayout()\Parent <> activeParent : Continue : EndIf
        GetWindowRect_(gUiLayout()\Hwnd,@itemRect)
        MapWindowPoints_(0,activeParent,@itemRect,2)
        If itemRect\right > DesktopScaledX(GetGadgetAttribute(container,#PB_ScrollArea_InnerWidth))+3 Or itemRect\bottom > DesktopScaledY(GetGadgetAttribute(container,#PB_ScrollArea_InnerHeight))+3
          WriteStringN(out,"Out of bounds tab "+Str(k)+" zoom "+Str(selectedZoom)+" control "+Str(gUiLayout()\Gadget)+" right "+Str(itemRect\right)+" bottom "+Str(itemRect\bottom))
          FlushFileBuffers(out)
          End 97
        EndIf
        If GetWindowLongPtr_(gUiLayout()\Hwnd,#GWL_STYLE) & #WS_VISIBLE
          For sectionIndex = 0 To sectionCount-1
            section = sections(sectionIndex)
            If itemRect\left > section\left And itemRect\top > section\top And itemRect\right < section\right And itemRect\bottom < section\bottom : Break : EndIf
          Next
          If sectionIndex = sectionCount
            WriteStringN(out,"Outside section tab "+Str(k)+" zoom "+Str(selectedZoom)+" viewport "+Str(viewport)+" control "+Str(gUiLayout()\Gadget)+" at "+Str(itemRect\left)+","+Str(itemRect\top)+" to "+Str(itemRect\right)+","+Str(itemRect\bottom))
            FlushFileBuffers(out)
            End 139
          EndIf
        EndIf
      Next
      pageCount + 1
    Next
    If viewport = 0
      rowCount = SendMessage_(GadgetID(#GadgetPanel),#TCM_GETROWCOUNT,0,0)
      If rowCount < 2 : End 98 : EndIf
      If GadgetY(gFrameProcessor) <= GadgetY(gFrameOverviewBattery) : End 99 : EndIf
    ElseIf viewport = 3 And selectedZoom = 125
      If GadgetX(#GadgetZoom) <> GadgetX(#GadgetThemeMode) Or GadgetY(gFrameProcessor) <> GadgetY(gFrameOverviewBattery) : End 116 : EndIf
    ElseIf selectedZoom <= 110
      If GadgetY(gFrameProcessor) <> GadgetY(gFrameOverviewBattery) : End 100 : EndIf
    EndIf
  Next
Next
SetGadgetState(#GadgetPanel,0)
SetGadgetState(#GadgetZoom,2)
HandleAction(#GadgetZoom)
If gSettings\TabZoom <> 100 Or Abs(BatteryLogColumnWidth(0)-previousColumn) > 1 : End 101 : EndIf
WriteStringN(out,Str(pageCount)+" layouts passed. Pages filled the viewport. Sections and controls fit inside.")
WriteStringN(out,"Fixed zoom, Fit, wide data views, compact columns and narrow windows passed.")

; Send native wheel messages directly to each dropdown, including controls
; that would normally still have focus after the user chose a value.
Global combo.i, comboCount.i, beforeSelection.i, previousY.i, wheelPoint.i, clickPoint.i
Global info.COMBOBOXINFO, optionRect.RECT
Global wheelDown.i = (-120 & $FFFF) << 16, wheelUp.i = 120 << 16
ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,630,450)
For k = 0 To #MainTabCount-1
  SetGadgetState(#GadgetPanel,k)
  ApplyMainWindowLayoutScale()
  SelectElement(gThemePageContainers(),k)
  container = gThemePageContainers()
  ForEach gUiLayout()
    If gUiLayout()\Page <> k+1 : Continue : EndIf
    combo = gUiLayout()\Hwnd
    If Not IsGadget(gUiLayout()\Gadget) Or GadgetID(gUiLayout()\Gadget) <> combo Or GadgetType(gUiLayout()\Gadget) <> #PB_GadgetType_ComboBox
      Continue
    EndIf
    comboCount + 1
    beforeSelection = SendMessage_(combo,#CB_GETCURSEL,0,0)
    SendMessage_(combo,#CB_SETCURSEL,0,0)
    SetGadgetAttribute(container,#PB_ScrollArea_Y,0)
    GetWindowRect_(combo,@itemRect)
    wheelPoint = ((itemRect\top+6)<<16) | ((itemRect\left+8)&$FFFF)
    SendMessage_(combo,#WM_MOUSEWHEEL,wheelDown,wheelPoint)
    previousY = GetGadgetAttribute(container,#PB_ScrollArea_Y)
    If SendMessage_(combo,#CB_GETCURSEL,0,0) <> 0 Or previousY <= 0 : End 117 : EndIf
    SendMessage_(combo,#CB_SETCURSEL,1,0)
    SendMessage_(combo,#WM_MOUSEWHEEL,wheelUp,wheelPoint)
    If SendMessage_(combo,#CB_GETCURSEL,0,0) <> 1 Or GetGadgetAttribute(container,#PB_ScrollArea_Y) >= previousY : End 118 : EndIf
    SendMessage_(combo,#CB_SETCURSEL,beforeSelection,0)
  Next
Next
If comboCount <> 10 : End 119 : EndIf
WriteStringN(out,Str(comboCount)+" closed dropdowns scrolled their own pages in both directions without changing selection.")

; Even when the whole page fits, the combo must not consume a wheel notch.
SetGadgetState(#GadgetPanel,#TabSettings)
ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,1160,820)
ApplyMainWindowLayoutScale()
combo = GadgetID(#GadgetZoom)
GetWindowRect_(combo,@itemRect)
wheelPoint = ((itemRect\top+6)<<16) | ((itemRect\left+8)&$FFFF)
SendMessage_(combo,#WM_MOUSEWHEEL,wheelDown,wheelPoint)
SendMessage_(combo,#WM_KEYDOWN,#VK_DOWN,0)
SendMessage_(combo,#WM_CHAR,Asc("8"),0)
If GetGadgetState(#GadgetZoom) <> 2 Or SendMessage_(combo,#CB_GETDROPPEDSTATE,0,0) : End 120 : EndIf

; Click to open, scroll the open list and deliberately choose 110%.
clickPoint = (DesktopScaledY(12)<<16) | DesktopScaledX(20)
SendMessage_(combo,#WM_LBUTTONDOWN,#MK_LBUTTON,clickPoint)
SendMessage_(combo,#WM_LBUTTONUP,0,clickPoint)
If Not SendMessage_(combo,#CB_GETDROPPEDSTATE,0,0) : End 121 : EndIf
SendMessage_(combo,#WM_MOUSEWHEEL,wheelDown,wheelPoint)
If GetGadgetState(#GadgetZoom) <> 2 : End 122 : EndIf
info\cbSize = SizeOf(COMBOBOXINFO)
If Not GetComboBoxInfo_(combo,@info) Or SendMessage_(info\hwndList,#LB_GETITEMRECT,3,@optionRect) = #LB_ERR : End 123 : EndIf
clickPoint = ((optionRect\top+5)<<16) | (optionRect\left+5)
SendMessage_(info\hwndList,#WM_LBUTTONDOWN,#MK_LBUTTON,clickPoint)
SendMessage_(info\hwndList,#WM_LBUTTONUP,0,clickPoint)
If SendMessage_(combo,#CB_GETDROPPEDSTATE,0,0) Or GetGadgetState(#GadgetZoom) <> 3 : End 124 : EndIf
SendMessage_(combo,#WM_MOUSEWHEEL,wheelUp,wheelPoint)
If GetGadgetState(#GadgetZoom) <> 3 : End 125 : EndIf
HandleAction(#GadgetZoom)
If gSettings\TabZoom <> 110 : End 126 : EndIf
SendMessage_(combo,#WM_KEYDOWN,#VK_F4,0)
SendMessage_(combo,#WM_KEYUP,#VK_F4,0)
If Not SendMessage_(combo,#CB_GETDROPPEDSTATE,0,0) : End 127 : EndIf
; Exercise the window's Enter shortcut too. Sending Enter directly to
; the combo would bypass the application's keyboard accelerator.
Global keyEvent.i
PostMessage_(combo,#WM_KEYDOWN,#VK_UP,0)
PostMessage_(combo,#WM_KEYUP,#VK_UP,0)
PostMessage_(combo,#WM_KEYDOWN,#VK_RETURN,0)
PostMessage_(combo,#WM_KEYUP,#VK_RETURN,0)
Repeat
  keyEvent = WindowEvent()
  If keyEvent = #PB_Event_Menu And EventMenu() = #MenuMainEnter
    HandleMenu(#MenuMainEnter)
  EndIf
Until keyEvent = 0
If GetGadgetState(#GadgetZoom) <> 2 Or SendMessage_(combo,#CB_GETDROPPEDSTATE,0,0) : End 128 : EndIf
HandleAction(#GadgetZoom)
WriteStringN(out,"Click selection, keyboard opening, open-list scrolling and wheel after closing passed.")

; With a restored window at 125%, scrolling over the battery graph must
; move the page by exactly the same amount as scrolling beside the graph.
Global graphCanvas.i = GadgetID(#GadgetBatteryGraph), graphStart.i, graphDown.i
Global graphHours.i = GetGadgetState(#GadgetBatteryGraphHours)
Global graphMarkers.i = GetGadgetState(#GadgetBatteryGraphShowMarkers)
SetGadgetState(#GadgetZoom,4)
HandleAction(#GadgetZoom)
ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,#MainWindowBaseWidth,#MainWindowBaseHeight)
SetGadgetState(#GadgetPanel,#TabBatteryGraph)
ApplyMainWindowLayoutScale()
SelectElement(gThemePageContainers(),#TabBatteryGraph)
container = gThemePageContainers()
SetGadgetAttribute(container,#PB_ScrollArea_Y,0)
GetWindowRect_(graphCanvas,@itemRect)
wheelPoint = (((itemRect\top+itemRect\bottom)/2)<<16) | (((itemRect\left+itemRect\right)/2)&$FFFF)
graphStart = GetGadgetAttribute(container,#PB_ScrollArea_Y)
SendMessage_(GetParent_(graphCanvas),#WM_MOUSEWHEEL,wheelDown,wheelPoint)
graphDown = GetGadgetAttribute(container,#PB_ScrollArea_Y)
If graphDown <= graphStart : End 129 : EndIf
SetGadgetAttribute(container,#PB_ScrollArea_Y,graphStart)
SendMessage_(graphCanvas,#WM_MOUSEWHEEL,wheelDown,wheelPoint)
If GetGadgetAttribute(container,#PB_ScrollArea_Y) <> graphDown : End 130 : EndIf
SendMessage_(graphCanvas,#WM_MOUSEWHEEL,wheelUp,wheelPoint)
If GetGadgetAttribute(container,#PB_ScrollArea_Y) <> graphStart : End 131 : EndIf
If gSettings\TabZoom <> 125 Or GetGadgetState(#GadgetBatteryGraphHours) <> graphHours Or GetGadgetState(#GadgetBatteryGraphShowMarkers) <> graphMarkers : End 132 : EndIf
SetGadgetState(#GadgetPanel,0)
SetGadgetState(#GadgetZoom,2)
HandleAction(#GadgetZoom)
WriteStringN(out,"Battery graph wheel matched page scrolling in both directions. Zoom, history and markers stayed unchanged.")

; Verify the native paint callbacks too. Sample the centers of straight
; edges, away from rounded corners, caption text and child controls.
Global rendered.i, paintDC.i, themeIndex.i, midX.i, tabRect.RECT
For themeIndex = #ThemeModeWindows To #ThemeModeLast
  gSettings\ThemeMode = themeIndex
  ApplyAppTheme(#True)
  GetClientRect_(WindowID(#WindowMain),@panelRect)
  rendered = CreateImage(#PB_Any,panelRect\right,panelRect\bottom,24)
  If Not rendered : End 140 : EndIf
  paintDC = StartDrawing(ImageOutput(rendered))
  If Not paintDC : End 141 : EndIf
  SendMessage_(GadgetID(#GadgetPanel),#WM_PRINTCLIENT,paintDC,#PRF_CLIENT)
  SendMessage_(GadgetID(#GadgetPanel),#TCM_GETITEMRECT,0,@tabRect)
  midX = (tabRect\left+tabRect\right)/2
  ; GDI leaves the last scan line outside a rounded fill with a null pen.
  If GetPixel_(paintDC,midX,tabRect\bottom-2) <> gThemeAccentColor : End 142 : EndIf
  SendMessage_(gTabSurfaces(1)\Host,#WM_PRINTCLIENT,paintDC,#PRF_CLIENT)
  outer = gTabSurfaces(1)\Bounds
  midX = (outer\left+outer\right)/2
  If GetPixel_(paintDC,midX,outer\top) <> gThemePageEdge : End 143 : EndIf
  If GetPixel_(paintDC,midX,outer\top+UiDpiScaleY(4)) <> gThemePageColor : End 144 : EndIf
  FirstElement(gThemeFrames())
  section = gThemeFrames()\Bounds
  If GetPixel_(paintDC,midX,section\top) <> gThemeSectionEdge : End 145 : EndIf
  If GetPixel_(paintDC,midX,section\top+UiDpiScaleY(4)) <> gThemeSectionColor : End 146 : EndIf
  ; The theme must also outline live controls in the Settings host.
  SetGadgetState(#GadgetPanel,#TabSettings)
  ApplyMainWindowLayoutScale()
  SendMessage_(settingsHost,#WM_PRINTCLIENT,paintDC,#PRF_CLIENT)
  midX = DesktopScaledX(GadgetX(#GadgetThemeMode)+GadgetWidth(#GadgetThemeMode)/2)
  If GetPixel_(paintDC,midX,DesktopScaledY(GadgetY(#GadgetThemeMode))-1) <> gThemeControlEdge : End 218 : EndIf
  If ListSize(gTabSurfaces(#TabSettings+1)\Controls()) <> 7
    WriteStringN(out,"Outline count "+Str(ListSize(gTabSurfaces(#TabSettings+1)\Controls())))
    ForEach gTabSurfaces(#TabSettings+1)\Controls()
      WriteStringN(out,"Control "+Str(GetDlgCtrlID_(gTabSurfaces(#TabSettings+1)\Controls()\Hwnd)))
    Next
    FlushFileBuffers(out)
    End 219
  EndIf
  SetGadgetState(#GadgetPanel,0)
  ApplyMainWindowLayoutScale()
  StopDrawing()
  FreeImage(rendered)
Next
WriteStringN(out,"All themes passed tab accent, page, section border and shading checks.")

; Exercise the same dispatch path as a real menu click. A theme command
; must never call the plan or power event handlers in this hidden fixture.
Global mildPage.i, savedMode.i = gSettings\UsePowerPilotPlans
HandleMenu(#MenuThemeFirst+#ThemeModeTeal)
HandleMenu(#MenuMild)
mildPage = gThemePageColor
If BuildViewMenu(#MenuTheme) <> #PopupTheme Or Not GetMenuItemState(#PopupTheme,#MenuMild) : End 155 : EndIf
HandleMenu(#MenuStrong)
If gThemePageColor = mildPage Or GetGadgetState(#GadgetThemeMode) <> #ThemeModeTeal : End 156 : EndIf
If Not GetGadgetState(#GadgetStrongColors) : End 181 : EndIf
SetGadgetState(#GadgetStrongColors,#False)
HandleAction(#GadgetStrongColors)
If gThemePageColor <> mildPage Or gSettings\StrongColors : End 182 : EndIf
HandleMenu(#MenuStrong)
HandleMenu(#MenuThemeFirst+#ThemeModeDark)
If IsWindowEnabled_(GadgetID(#GadgetStrongColors)) Or GetGadgetState(#GadgetStrongColors) : End 183 : EndIf
BuildViewMenu(#MenuTheme)
If Not gThemeDarkActive Or GetMenuItemState(#PopupTheme,#MenuStrong) : End 157 : EndIf
HandleMenu(#MenuMild)
If Not gSettings\StrongColors : End 158 : EndIf
HandleMenu(#MenuThemeFirst+#ThemeModeAmber)
If Not IsWindowEnabled_(GadgetID(#GadgetStrongColors)) Or Not GetGadgetState(#GadgetStrongColors) : End 184 : EndIf
HandleMenu(#MenuFit)
If BuildViewMenu(#MenuView) <> #PopupView Or Not GetMenuItemState(#PopupView,#MenuFit) : End 159 : EndIf
If GetGadgetText(#GadgetZoom) <> "Fit" Or gSettings\UsePowerPilotPlans <> savedMode : End 160 : EndIf
If Not OpenPreferences(SettingsPath()) : End 161 : EndIf
If ReadPreferenceInteger("TabZoom",0) <> #TabZoomFit Or ReadPreferenceInteger("ThemeMode",0) <> #ThemeModeAmber Or Not ReadPreferenceInteger("StrongColors",0) : End 162 : EndIf
ClosePreferences()
If EffectiveTabZoom(7680,2160) <> 200 Or EffectiveTabZoom(5120,1440) <> 200 Or EffectiveTabZoom(1024,2160) <> 100 : End 163 : EndIf
HandleMenu(#MenuScaleFirst+2)
If GetGadgetText(#GadgetZoom) <> "100%" Or BuildViewMenu(#MenuView) <> #PopupView Or GetMenuItemState(#PopupView,#MenuFit) : End 164 : EndIf
WriteStringN(out,"Menu commands, saved theme, strength, fixed zoom and Fit up to 7680 x 2160 passed.")

Global work.RECT, target.RECT, flags.i = GetWindowLongPtr_(WindowID(#WindowMain),#GWL_STYLE)
If (flags & #WS_THICKFRAME) = 0 Or (flags & #WS_MAXIMIZEBOX) = 0 : End 165 : EndIf
Global systemMenu.i = GetSystemMenu_(WindowID(#WindowMain), #False)
Global entries.i = GetMenuItemCount_(systemMenu), id.i
If Not systemMenu Or entries < 12 : End 166 : EndIf
AddWindowMenuItems(WindowID(#WindowMain))
If GetMenuItemCount_(systemMenu) <> entries : End 191 : EndIf
For id = #MenuCenter To #MenuRightHalf
  If GetMenuState_(systemMenu,WindowMenuId(id),#MF_BYCOMMAND) = $FFFFFFFF Or WindowMenuCommand(WindowMenuId(id)|$F) <> id : End 192 : EndIf
Next
For id = #SC_SIZE To #SC_MAXIMIZE Step 16
  If GetMenuState_(systemMenu,id,#MF_BYCOMMAND) = $FFFFFFFF Or WindowMenuCommand(id) : End 193 : EndIf
Next
If GetMenuState_(systemMenu,#SC_CLOSE,#MF_BYCOMMAND) = $FFFFFFFF Or GetMenuState_(systemMenu,#SC_RESTORE,#MF_BYCOMMAND) = $FFFFFFFF Or WindowMenuCommand(#SC_CLOSE) : End 194 : EndIf
WriteStringN(out,"Native icon menu retained the system commands and added each of the four placements once.")
work\left = -3839 : work\right = 0 : work\top = -1080 : work\bottom = 1000
WindowPlacementRect(#MenuLeftHalf,@work,@target)
If target\left <> work\left Or target\right <> -1920 Or target\top <> work\top Or target\bottom <> work\bottom : End 167 : EndIf
WindowPlacementRect(#MenuRightHalf,@work,@target)
If target\left <> -1920 Or target\right <> work\right : End 168 : EndIf
WindowPlacementRect(#MenuCenter,@work,@target)
If Abs(target\left+target\right-work\left-work\right) > 1 Or target\right-target\left <> 1920 : End 169 : EndIf
WriteStringN(out,"Native resize and maximize styles, centering and monitor halves at a negative origin passed.")
; Reload the test profile, including the auto-fit sentinel, after changing
; in-memory preferences. No power settings are applied by LoadSettings.
HandleMenu(#MenuFit)
gSettings\ThemeMode = #ThemeModeWindows : gSettings\TabZoom = 80 : gSettings\StrongColors = #False
LoadSettings()
If gSettings\TabZoom <> #TabZoomFit Or gSettings\ThemeMode <> #ThemeModeAmber Or Not gSettings\StrongColors : End 171 : EndIf
WriteStringN(out,"Fit, theme and color strength survived a profile reload.")

; Check native placement in the hidden window. Never maximize it, since
; Windows would bring the test onto the user's desktop.
Global monitorInfo.PowerPilotMonitorInfo, expected.RECT, command.i
HideWindow(#WindowMain, #True)
monitorInfo\cbSize = SizeOf(PowerPilotMonitorInfo)
If Not GetMonitorInfo_(MonitorFromWindow_(WindowID(#WindowMain),#MONITOR_DEFAULTTONEAREST), @monitorInfo) : End 172 : EndIf
work = monitorInfo\rcWork
If MainWindowCallback(WindowID(#WindowMain),#WM_INITMENUPOPUP,systemMenu,0) <> #PB_ProcessPureBasicEvents : End 195 : EndIf
For command = #MenuCenter To #MenuRightHalf
  If command >= #MenuLeftHalf And work\right-work\left < DesktopScaledX(2*(#MainWindowMinWidth+20)) : Continue : EndIf
  GetWindowRect_(WindowID(#WindowMain),@expected)
  WindowPlacementRect(command,@work,@expected)
  If MainWindowCallback(WindowID(#WindowMain),#WM_SYSCOMMAND,WindowMenuId(command)|1,0) <> 0 : End 196 : EndIf
  GetWindowRect_(WindowID(#WindowMain),@target)
  If Abs(target\left-expected\left)>1 Or Abs(target\top-expected\top)>1 Or Abs(target\right-expected\right)>1 Or Abs(target\bottom-expected\bottom)>1 : End 173 : EndIf
Next
WriteStringN(out,"Hidden window matched the available native placement commands.")

; Measure all pages with real scroll areas, tabs and font metrics. The
; compact size allows vertical scrolling. At the larger sizes the content
; must fit with no page scrollbars (the Log still scrolls within its list).
Global compactCase.i, clientW.i, clientH.i, minFrame.SIZE, actualWindow.i = WindowID(#WindowMain)
Global limits.MINMAXINFO, remembered.RECT, checkWork.RECT, fakeScale.i, edge.i
For compactCase = 0 To 2
  Select compactCase
    Case 0 : clientW = gMinimumClientWidth : clientH = gMinimumClientHeight : SetTabZoom(#TabZoomFit)
    Case 1 : clientW = 664 : clientH = 696 : SetTabZoom(#TabZoomFit)
    Case 2 : clientW = 816 : clientH = 840 : SetTabZoom(100)
  EndSelect
  ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,clientW,clientH)
  For k=0 To #MainTabCount-1
    SetGadgetState(#GadgetPanel,k)
    ApplyMainWindowLayoutScale()
    SelectElement(gThemePageContainers(),k)
    container = gThemePageContainers()
    If GadgetHeight(container)<180 Or GetGadgetAttribute(container,#PB_ScrollArea_InnerWidth)>GadgetWidth(container)+1 : End 231 : EndIf
    If compactCase And GetGadgetAttribute(container,#PB_ScrollArea_InnerHeight)>GadgetHeight(container)+1 : End 232 : EndIf
    If k = #TabSettings
      If GadgetX(#GadgetSaveWindow)+GadgetWidth(#GadgetSaveWindow)>=GadgetX(#GadgetResetWindow) : End 233 : EndIf
      If GadgetY(#GadgetWindowSummary)+GadgetHeight(#GadgetWindowSummary)>GadgetY(#GadgetSaveWindow) : End 234 : EndIf
    EndIf
  Next
  WriteStringN(out,"Measured "+Str(WindowWidth(#WindowMain))+" x "+Str(WindowHeight(#WindowMain))+" at "+Str(gLayoutZoom)+"%, page height "+Str(GadgetHeight(container))+" across ten tabs.")
Next
FlushFileBuffers(out)

; The main regression intentionally bypasses the callback for virtual
; desktops larger than the local monitor. Reconnect it for the native
; track limits and persistence checks. The test window stays hidden.
SetWindowCallback(@MainWindowCallback(),#WindowMain)
MinimumWindowFrame(actualWindow,@work,@minFrame)
SendMessage_(actualWindow,#WM_GETMINMAXINFO,0,@limits)
If limits\ptMinTrackSize\x <> minFrame\cx Or limits\ptMinTrackSize\y <> minFrame\cy : End 235 : EndIf
SetWindowPos_(actualWindow,0,work\left+37,work\top+31,minFrame\cx+70,minFrame\cy+90,#SWP_NOACTIVATE | #SWP_NOZORDER)
KeepMainWindowOnScreen(actualWindow)
GetWindowRect_(actualWindow,@remembered)
HandleAction(#GadgetSaveWindow)
If Not IsWindowEnabled_(GadgetID(#GadgetResetWindow)) Or gSettings\WindowDevice = "" : End 236 : EndIf
PositionMainWindow(#MenuDefaultSize)
SaveSettings()
gSettings\WindowWidth = 0 : gSettings\WindowDevice = ""
LoadSettings()
If gSettings\WindowDevice = "" : End 237 : EndIf
Global matched.PowerPilotMonitorInfo
EnumDisplayMonitors_(0,0,@FindWindowMonitor(),@matched)
If PeekS(@matched\device[0]) <> gSettings\WindowDevice Or Not EqualRect_(@matched\rcWork,@work) : End 247 : EndIf
RestoreWindowDefault(actualWindow)
GetWindowRect_(actualWindow,@target)
If Not EqualRect_(@target,@remembered) : End 238 : EndIf
WriteStringN(out,"Saved frame, monitor, unrelated settings save, reload and native minimum passed.")
FlushFileBuffers(out)

; Model work areas including negative coordinates, a side taskbar, an
; ultrawide and an area even smaller than the normal minimum.
For edge = 0 To 3
  Select edge
    Case 0 : SetRect_(@checkWork,-3780,-1080,0,1040)
    Case 1 : SetRect_(@checkWork,0,50,7680,2160)
    Case 2 : SetRect_(@checkWork,1980,40,2280,240)
    Case 3 : SetRect_(@checkWork,-1920,0,-64,1024)
  EndSelect
  For fakeScale=100 To 250 Step 25
    gSettings\WindowScale = 100
    gSettings\WindowLeft = 9000 : gSettings\WindowTop = 8000
    gSettings\WindowWidth = 720 : gSettings\WindowHeight = 560
    SavedWindowFrame(@checkWork,@minFrame,fakeScale,@target)
    If target\right <> checkWork\right Or target\bottom <> checkWork\bottom : End 239 : EndIf
    If target\left < checkWork\left Or target\top < checkWork\top : End 240 : EndIf
    If edge = 1 And target\right-target\left <> ClampInt(720*fakeScale/100,minFrame\cx,7680) : End 241 : EndIf
    SetRect_(@target,-32000,-32000,32000,32000)
    FitFrameToWorkArea(@target,@checkWork,@minFrame)
    If Not EqualRect_(@target,@checkWork) : End 242 : EndIf
  Next
Next
gSettings\WindowDevice = "Disconnected test display"
gSettings\WindowMaximized = #True
RestoreWindowDefault(actualWindow)
GetWindowRect_(actualWindow,@target)
If Not gMaximizeOnReveal Or IsWindowVisible_(actualWindow) : End 243 : EndIf
If target\left < work\left Or target\right > work\right Or target\top < work\top Or target\bottom > work\bottom : End 244 : EndIf
HandleAction(#GadgetResetWindow)
LoadSettings()
If gSettings\WindowWidth Or gMaximizeOnReveal Or IsWindowEnabled_(GadgetID(#GadgetResetWindow)) : End 245 : EndIf
SendMessage_(actualWindow,#WM_ENTERSIZEMOVE,0,0)
SetWindowPos_(actualWindow,0,work\left-80,work\top-90,minFrame\cx,minFrame\cy,#SWP_NOACTIVATE | #SWP_NOZORDER)
SendMessage_(actualWindow,#WM_EXITSIZEMOVE,0,0)
GetWindowRect_(actualWindow,@target)
If target\left <> work\left Or target\top <> work\top : End 246 : EndIf
WriteStringN(out,"28 simulated work-area and scale combinations, disconnected monitor, deferred maximize, reset and drag release passed.")

; PureBasic forwards child notifications to the window callback. Pump the
; posted fit messages before checking the real, scrolled child rectangle.
; Checking gadget coordinates inside the child would miss a displaced page.
Procedure CheckScrollHost(tab.i, report.i)
  Protected area.i, view.i, child.i, actual.RECT, w.i, h.i, x.i, y.i
  While WindowEvent() : Wend
  SelectElement(gThemePageContainers(),tab)
  area = gThemePageContainers()
  view = GadgetID(area)
  child = gTabSurfaces(tab+1)\Host
  GetWindowRect_(child,@actual)
  MapWindowPoints_(0,view,@actual,2)
  w = DesktopScaledX(GetGadgetAttribute(area,#PB_ScrollArea_InnerWidth))
  h = DesktopScaledY(GetGadgetAttribute(area,#PB_ScrollArea_InnerHeight))
  x = GetScrollPos_(view,#SB_HORZ)
  y = GetScrollPos_(view,#SB_VERT)
  If actual\left <> -x Or actual\top <> -y Or Abs(actual\right-actual\left-w)>1 Or Abs(actual\bottom-actual\top-h)>1
    WriteStringN(report,PanelTabTitle(tab)+" at "+Str(gLayoutZoom)+"%: page "+Str(actual\left)+","+Str(actual\top)+" "+Str(actual\right-actual\left)+"x"+Str(actual\bottom-actual\top)+" expected "+Str(-x)+","+Str(-y)+" "+Str(w)+"x"+Str(h))
    FlushFileBuffers(report)
    End 248
  EndIf
EndProcedure

; Reproduce 200% Settings at 150% Windows scale, then a narrow window
; with both scrollbars and a return to Fit. Keep the test window hidden.
Global scrollPass.i, scrollView.i, scrollTab.i, scrollCount.i
For scrollPass=0 To 2
  If scrollPass = 1
    ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,540,580)
  Else
    ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,1020,811)
  EndIf
  While WindowEvent() : Wend
  SetGadgetState(#GadgetPanel,#TabSettings)
  ApplyMainWindowLayoutScale()
  While WindowEvent() : Wend
  If scrollPass=2 : SetTabZoom(#TabZoomFit) : Else : SetTabZoom(200) : EndIf
  For scrollTab=#MainTabCount-1 To 0 Step -1
    SetGadgetState(#GadgetPanel,scrollTab)
    ApplyMainWindowLayoutScale()
    CheckScrollHost(scrollTab,out)
    SelectElement(gThemePageContainers(),scrollTab)
    scrollView = GadgetID(gThemePageContainers())
    SendMessage_(scrollView,#WM_VSCROLL,#SB_THUMBTRACK | (1543 << 16),0)
    If scrollPass=1 : SendMessage_(scrollView,#WM_HSCROLL,#SB_RIGHT,0) : EndIf
    CheckScrollHost(scrollTab,out)
    If scrollPass=0 And scrollTab=#TabSettings And GetScrollPos_(scrollView,#SB_VERT)=0 : End 249 : EndIf
    SendMessage_(scrollView,#WM_VSCROLL,#SB_BOTTOM,0)
    CheckScrollHost(scrollTab,out)
    SendMessage_(scrollView,#WM_VSCROLL,#SB_TOP,0)
    If scrollPass=1 : SendMessage_(scrollView,#WM_HSCROLL,#SB_LEFT,0) : EndIf
    CheckScrollHost(scrollTab,out)
    scrollCount + 4
  Next
Next
WriteStringN(out,Str(scrollCount)+" native page size and position checks passed at 200% and Fit with the main-window callback active.")
CloseFile(out)
End 0
