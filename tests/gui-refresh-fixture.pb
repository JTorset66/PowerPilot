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

; Every tab must scale on first visit and return to its original geometry.
Global Dim widths.i(8)
Global pass.i, container.i
If CountGadgetItems(#GadgetPanel) <> 9 Or ListSize(gThemePageContainers()) <> 9 : End 80 : EndIf
For pass = 0 To 2
  ResizeWindow(#WindowMain,#PB_Ignore,#PB_Ignore,#MainWindowBaseWidth+(pass%2)*100,#MainWindowBaseHeight+(pass%2)*90)
  For k = 0 To 8
    SetGadgetState(#GadgetPanel,k)
    RefreshSelectedTab()
    If Not gPageLaidOut(k+1) : End 81 : EndIf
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
CloseFile(out)
End 0
