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

; The viewport follows the window, while text and controls follow only Zoom.
Global Dim widths.i(8)
Global pass.i, container.i
Global initialButtonHeight.i = GadgetHeight(#GadgetScreenSaverSettings)
Global initialFont.i = gUiFontSize
Global initialShellHeight.i = GadgetHeight(#GadgetExit)
Global selectedZoom.i, originalWidth.i, originalHeight.i, rowCount.i, zoomIndex.i, viewport.i
If CountGadgetItems(#GadgetPanel) <> 9 Or ListSize(gThemePageContainers()) <> 9 : End 80 : EndIf
If GetGadgetText(#GadgetZoom) <> "100%" Or initialFont <> #UiFontBaseSize : End 84 : EndIf
If GetGadgetText(#GadgetBlankScreen) <> "Screen saver mode" : End 85 : EndIf
For pass = 0 To 2
  ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,#MainWindowBaseWidth+(pass%2)*100,#MainWindowBaseHeight+(pass%2)*90)
  For k = 0 To 8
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
WriteStringN(out,"All nine tabs grew and returned to their base width.")
SetGadgetState(#GadgetPanel,0)
StartSample
For k=1 To 20
  ResizeWindow(#WindowMain, #PB_Ignore, #PB_Ignore, #MainWindowBaseWidth+k*3, #MainWindowBaseHeight+k*3)
  ApplyMainWindowLayoutScale()
Next
Sample("resize20")

; Exercise the same command as the Overview combo box, including persistence.
; A tab can wrap into two rows and the panel content must still fit below it.
Global pageRect.RECT, panelRect.RECT, itemRect.RECT, activeParent.i
Global outer.RECT, section.RECT, overlap.RECT, sectionCount.i, sectionIndex.i
Global Dim sections.RECT(ListSize(gThemeFrames()))
Global previousColumn.i = BatteryLogColumnWidth(0)
Global pageCount.i
For zoomIndex=0 To CountGadgetItems(#GadgetZoom)-1
  SetGadgetState(#GadgetPanel,0)
  ApplyMainWindowLayoutScale()
  originalWidth = WindowWidth(#WindowMain)
  originalHeight = WindowHeight(#WindowMain)
  selectedZoom = Val(GetGadgetItemText(#GadgetZoom,zoomIndex))
  SetGadgetState(#GadgetZoom,zoomIndex)
  HandleAction(#GadgetZoom)
  If selectedZoom <> gSettings\TabZoom Or Abs(gUiScale*100-selectedZoom) > 0.01 : End 87 : EndIf
  If WindowWidth(#WindowMain) <> originalWidth Or WindowHeight(#WindowMain) <> originalHeight : End 88 : EndIf
  If Abs(GadgetHeight(#GadgetScreenSaverSettings)-UiScaleInt(32)) > 1 : End 89 : EndIf
  If GadgetHeight(#GadgetExit) <> initialShellHeight : End 90 : EndIf
  If Not OpenPreferences(SettingsPath()) : End 91 : EndIf
  If ReadPreferenceInteger("TabZoom",0) <> selectedZoom : End 92 : EndIf
  ClosePreferences()
  ; Exercise a larger window followed by Restore Down and a narrower size.
  ; The restored client at 125% has room for two compact columns, even
  ; though its unzoomed content is narrower than the old 848 pixel cutoff.
  For viewport=0 To 3
    Select viewport
      Case 0 : ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,540,580)
      Case 1 : ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,1160,820)
      Case 2 : ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,#MainWindowBaseWidth,#MainWindowBaseHeight)
      Case 3 : ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,900,680)
    EndSelect
    For k=0 To 8
      SetGadgetState(#GadgetPanel,k)
      ApplyMainWindowLayoutScale()
      If gUiFontSize <> Round(#UiFontBaseSize*selectedZoom/100.0,#PB_Round_Nearest) : End 93 : EndIf
      If gSettings\TabZoom <> selectedZoom Or GadgetHeight(#GadgetExit) <> initialShellHeight : End 94 : EndIf
      SelectElement(gThemePageContainers(),k)
      container = gThemePageContainers()
      If viewport = 2 And selectedZoom = 125
        If GetGadgetAttribute(container,#PB_ScrollArea_InnerWidth) > GadgetWidth(container) : End 102 : EndIf
        Select k
          Case 0
            If GadgetY(gFrameProcessor) <> GadgetY(gFrameOverviewBattery) Or GadgetX(gFrameProcessor) <= GadgetX(gFrameOverviewBattery)+GadgetWidth(gFrameOverviewBattery) : End 103 : EndIf
            If GadgetY(#GadgetAutoStart) <> GadgetY(#GadgetZoom) Or GadgetX(#GadgetAutoStart) <= GadgetX(#GadgetZoom)+GadgetWidth(#GadgetZoom) : End 104 : EndIf
            If GadgetX(gIntroOverview) <= GadgetX(#GadgetScreenSaverSettings)+GadgetWidth(#GadgetScreenSaverSettings) : End 105 : EndIf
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
            If GadgetX(#GadgetBatteryAnalysisRefresh) <= GadgetX(#GadgetSettingsImport)+GadgetWidth(#GadgetSettingsImport) : End 111 : EndIf
          Case 6
            If GadgetX(#GadgetPowerUseStatus) <= GadgetX(#GadgetPowerUseSummary)+GadgetWidth(#GadgetPowerUseSummary) : End 112 : EndIf
          Case 7
            If GadgetX(#GadgetBatteryTestGuide) <= GadgetX(#GadgetBatteryTestEnd)+GadgetWidth(#GadgetBatteryTestEnd) : End 113 : EndIf
            If GadgetY(#GadgetBatteryTestElapsed) <= GadgetY(#GadgetBatteryTestPhase) : End 114 : EndIf
          Case 8
            If GadgetX(#GadgetAboutData) <= GadgetX(#GadgetAboutOperation)+GadgetWidth(#GadgetAboutOperation) : End 115 : EndIf
        EndSelect
      EndIf
      GetClientRect_(GadgetID(#GadgetPanel), @panelRect)
      SendMessage_(GadgetID(#GadgetPanel), #TCM_ADJUSTRECT, 0, @panelRect)
      GetWindowRect_(GadgetID(container), @pageRect)
      MapWindowPoints_(0,GadgetID(#GadgetPanel),@pageRect,2)
      If pageRect\top < panelRect\top-3 Or pageRect\bottom > panelRect\bottom+3 : End 95 : EndIf
      If viewport=0 And GetGadgetAttribute(container,#PB_ScrollArea_InnerHeight) <= GadgetHeight(container) And selectedZoom >= 100 : End 96 : EndIf
      ; Compare painted edges with the actual scroll child in device pixels.
      activeParent = gTabSurfaces(k+1)\Host
      outer = gTabSurfaces(k+1)\Bounds
      If Not activeParent Or outer\left < 0 Or outer\top < 0 : End 133 : EndIf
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
      If GadgetY(#GadgetAutoStart) <= GadgetY(#GadgetZoom) Or GadgetY(gFrameProcessor) <> GadgetY(gFrameOverviewBattery) : End 116 : EndIf
    ElseIf selectedZoom <= 110
      If GadgetY(gFrameProcessor) <> GadgetY(gFrameOverviewBattery) : End 100 : EndIf
    EndIf
  Next
Next
SetGadgetState(#GadgetPanel,0)
SetGadgetState(#GadgetZoom,2)
HandleAction(#GadgetZoom)
If gSettings\TabZoom <> 100 Or Abs(BatteryLogColumnWidth(0)-previousColumn) > 1 : End 101 : EndIf
WriteStringN(out,Str(pageCount)+" layouts passed. Page frames centered, sections stayed separate and visible controls fit inside.")
WriteStringN(out,"Restored windows kept compact columns, narrow groups stacked and zoom stayed fixed.")

; Send native wheel messages directly to each dropdown, including controls
; that would normally still have focus after the user chose a value.
Global combo.i, comboCount.i, beforeSelection.i, previousY.i, wheelPoint.i, clickPoint.i
Global info.COMBOBOXINFO, optionRect.RECT
Global wheelDown.i = (-120 & $FFFF) << 16, wheelUp.i = 120 << 16
ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,630,450)
For k = 0 To 8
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
SetGadgetState(#GadgetPanel,0)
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
For themeIndex = #ThemeModeLight To #ThemeModeDark
  gSettings\ThemeMode = themeIndex
  ApplyAppTheme(#True)
  GetClientRect_(GadgetID(#GadgetPanel),@panelRect)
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
  StopDrawing()
  FreeImage(rendered)
Next
WriteStringN(out,"Light and dark tab accents, page borders, section borders and shading passed.")
CloseFile(out)
End 0
