; Windows power APIs, powercfg plan management, and process throttling.

Procedure.i RunPowerCfg(arguments$)
  PlanFollowBusyPulse("Working")
  ProcedureReturn RunExitCode("powercfg.exe", arguments$)
EndProcedure

Procedure.s RunPowerCfgCapture(arguments$)
  PlanFollowBusyPulse("Working")
  ProcedureReturn RunCapture("powercfg.exe", arguments$)
EndProcedure

; Extract the first GUID from powercfg output.
Procedure.s FindGuidInText(text$)
  Protected re.i
  Protected result$
  re = CreateRegularExpression(#PB_Any, "[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}")
  If re
    If ExamineRegularExpression(re, text$)
      If NextRegularExpressionMatch(re)
        result$ = RegularExpressionMatchString(re)
      EndIf
    EndIf
    FreeRegularExpression(re)
  EndIf
  ProcedureReturn LCase(result$)
EndProcedure

; Helpers for converting GUID pointers returned by powrprof.dll into strings.
Procedure.s HexPart(value.q, width.i)
  ProcedureReturn RSet(LCase(Hex(value)), width, "0")
EndProcedure

Procedure.s GuidPointerText(*guid)
  Protected text$
  If *guid = 0
    ProcedureReturn ""
  EndIf

  text$ = HexPart(PeekL(*guid) & $FFFFFFFF, 8)
  text$ + "-" + HexPart(PeekW(*guid + 4) & $FFFF, 4)
  text$ + "-" + HexPart(PeekW(*guid + 6) & $FFFF, 4)
  text$ + "-" + HexPart(PeekA(*guid + 8) & $FF, 2) + HexPart(PeekA(*guid + 9) & $FF, 2)
  text$ + "-" + HexPart(PeekA(*guid + 10) & $FF, 2) + HexPart(PeekA(*guid + 11) & $FF, 2)
  text$ + HexPart(PeekA(*guid + 12) & $FF, 2) + HexPart(PeekA(*guid + 13) & $FF, 2)
  text$ + HexPart(PeekA(*guid + 14) & $FF, 2) + HexPart(PeekA(*guid + 15) & $FF, 2)
  ProcedureReturn text$
EndProcedure

Procedure.i SetGuidFromText(guidText$, *guid.GuidValue)
  Protected compact$ = RemoveString(LCase(guidText$), "-")
  Protected i.i
  If *guid = 0 Or Len(compact$) <> 32
    ProcedureReturn #False
  EndIf
  *guid\Data1 = Val("$" + Mid(compact$, 1, 8))
  *guid\Data2 = Val("$" + Mid(compact$, 9, 4))
  *guid\Data3 = Val("$" + Mid(compact$, 13, 4))
  For i = 0 To 7
    *guid\Data4[i] = Val("$" + Mid(compact$, 17 + (i * 2), 2))
  Next
  ProcedureReturn #True
EndProcedure

; Load powrprof lazily. Some Windows builds expose different overlay APIs, so
; GetWindowsPowerModeGuid falls back between them.
Procedure EnsurePowerApi()
  If gPowerApiTried
    ProcedureReturn
  EndIf
  gPowerApiTried = #True
  gPowrProfLibrary = OpenLibrary(#PB_Any, "powrprof.dll")
  If gPowrProfLibrary
    gPowerGetActiveScheme = GetFunction(gPowrProfLibrary, "PowerGetActiveScheme")
    gPowerSetActiveScheme = GetFunction(gPowrProfLibrary, "PowerSetActiveScheme")
    gPowerGetEffectiveOverlayScheme = GetFunction(gPowrProfLibrary, "PowerGetEffectiveOverlayScheme")
    gPowerGetUserConfiguredACPowerMode = GetFunction(gPowrProfLibrary, "PowerGetUserConfiguredACPowerMode")
    gPowerGetUserConfiguredDCPowerMode = GetFunction(gPowrProfLibrary, "PowerGetUserConfiguredDCPowerMode")
    gPowerReadACValueIndex = GetFunction(gPowrProfLibrary, "PowerReadACValueIndex")
    gPowerReadDCValueIndex = GetFunction(gPowrProfLibrary, "PowerReadDCValueIndex")
  EndIf
EndProcedure

Procedure.i SetActiveSchemeByGuid(schemeGuid$)
  Protected guid.GuidValue
  Protected heldBrightness.i = CurrentScreenBrightnessForPlanActivation()
  Protected activated.i
  EnsurePowerApi()
  PreserveCurrentBrightnessForScheme(schemeGuid$, heldBrightness)
  ; Prefer the native powrprof activation path. On some Windows 11 systems the
  ; same normal user can activate the scheme through PowerSetActiveScheme while
  ; `powercfg /SETACTIVE` returns "Access is denied"; keeping powercfg as a
  ; fallback still helps older or unusual builds where the API entry point is
  ; unavailable.
  If gPowerSetActiveScheme And SetGuidFromText(schemeGuid$, @guid)
    If gPowerSetActiveScheme(0, @guid) = #ERROR_SUCCESS
      If heldBrightness >= 0 And heldBrightness <= 100
        SetScreenBrightnessPercent(heldBrightness)
      EndIf
      ProcedureReturn #True
    EndIf
  EndIf
  activated = Bool(RunPowerCfg("/SETACTIVE " + schemeGuid$) = 0)
  If activated And heldBrightness >= 0 And heldBrightness <= 100
    SetScreenBrightnessPercent(heldBrightness)
  EndIf
  ProcedureReturn activated
EndProcedure

; Read a GUID from one of the powrprof overlay callbacks.
Procedure.s ReadPowerGuidValue(callback.PowerGetGuidValueProto)
  Protected *guid
  Protected result$
  If callback = 0
    ProcedureReturn ""
  EndIf
  *guid = AllocateMemory(16)
  If *guid
    If callback(*guid) = #ERROR_SUCCESS
      result$ = GuidPointerText(*guid)
    EndIf
    FreeMemory(*guid)
  EndIf
  ProcedureReturn result$
EndProcedure

; API path for active plan GUID. powercfg text parsing is kept as fallback.
Procedure.s GetActiveSchemeGuidByApi()
  Protected activeScheme.i
  Protected guid$
  EnsurePowerApi()
  If gPowerGetActiveScheme And gPowerGetActiveScheme(0, @activeScheme) = #ERROR_SUCCESS And activeScheme
    guid$ = GuidPointerText(activeScheme)
    LocalFree_(activeScheme)
  EndIf
  ProcedureReturn guid$
EndProcedure

; Use GetSystemPowerStatus for a cheap AC/DC check when choosing AC/DC overlay.
Procedure.i CurrentPowerSupplyIsBattery()
  Protected cheap.CheapPowerStatus
  If QueryCheapPowerStatus(@cheap) And cheap\AcKnown
    ProcedureReturn Bool(cheap\Connected = #False)
  EndIf
  If gBattery\Valid
    ProcedureReturn Bool(gBattery\Connected = #False)
  EndIf
  ProcedureReturn #False
EndProcedure

; Resolve Windows power mode overlay. Prefer the effective overlay; fall back to
; the user-configured AC/DC overlay when effective overlay is unavailable.
Procedure.s GetWindowsPowerModeGuid()
  Protected guid$
  EnsurePowerApi()

  guid$ = ReadPowerGuidValue(gPowerGetEffectiveOverlayScheme)
  If guid$ <> ""
    ProcedureReturn guid$
  EndIf

  If CurrentPowerSupplyIsBattery()
    guid$ = ReadPowerGuidValue(gPowerGetUserConfiguredDCPowerMode)
  Else
    guid$ = ReadPowerGuidValue(gPowerGetUserConfiguredACPowerMode)
  EndIf
  ProcedureReturn guid$
EndProcedure

; Load process-throttling APIs lazily. If unavailable, maintenance throttling is
; simply skipped.
Procedure EnsureProcessThrottleApi()
  If gThrottleApiTried
    ProcedureReturn
  EndIf
  gThrottleApiTried = #True
  gKernelLibrary = OpenLibrary(#PB_Any, "kernel32.dll")
  If gKernelLibrary
    gSetProcessInformation = GetFunction(gKernelLibrary, "SetProcessInformation")
    gGetProcessInformation = GetFunction(gKernelLibrary, "GetProcessInformation")
  EndIf
EndProcedure

; Avoid throttling the foreground process, even if its exe name matches a
; maintenance process pattern.
Procedure.i ForegroundProcessId()
  Protected hwnd.i = GetForegroundWindow_()
  Protected pid.i
  If hwnd
    GetWindowThreadProcessId_(hwnd, @pid)
  EndIf
  ProcedureReturn pid
EndProcedure

; Conservative allowlist of background maintenance processes that are safe to
; place in EcoQoS while Windows is in efficiency mode.
Procedure.i IsMaintenanceThrottleProcessName(exeName$)
  Select LCase(exeName$)
    Case "searchindexer.exe", "searchprotocolhost.exe", "searchfilterhost.exe"
      ProcedureReturn #True
    Case "sdxhelper.exe", "officec2rclient.exe", "officeclicktorun.exe"
      ProcedureReturn #True
    Case "microsoftedgeupdate.exe"
      ProcedureReturn #True
  EndSelect
  ProcedureReturn #False
EndProcedure

Procedure.i IsHighCpuThrottleExcludedProcessName(exeName$)
  Protected name$ = LCase(exeName$)
  If name$ = "" Or name$ = "[system process]"
    ProcedureReturn #True
  EndIf
  If Left(name$, 11) = "powerpilot_" Or name$ = "powerpilot.exe"
    ProcedureReturn #True
  EndIf
  Select name$
    Case "system", "idle", "registry", "smss.exe", "csrss.exe", "wininit.exe", "winlogon.exe"
      ProcedureReturn #True
    Case "services.exe", "lsass.exe", "fontdrvhost.exe", "dwm.exe", "explorer.exe", "sihost.exe"
      ProcedureReturn #True
    Case "taskhostw.exe", "startmenuexperiencehost.exe", "shellexperiencehost.exe", "textinputhost.exe"
      ProcedureReturn #True
  EndSelect
  ProcedureReturn #False
EndProcedure

Procedure.i HighCpuBatterySaverThrottleEligible()
  If Not gSettings\ThrottleMaintenance Or Not gSettings\UsePowerPilotPlans
    ProcedureReturn #False
  EndIf
  If NormalizePlanName(GetSchemeNameByGuid(GetActiveSchemeGuid())) <> #PlanBattery$
    ProcedureReturn #False
  EndIf
  ProcedureReturn WindowsEnergySaverActive()
EndProcedure

; Apply or clear EcoQoS execution-speed throttling on one process.
Procedure.i SetProcessEcoThrottle(pid.i, enable.i)
  Protected processHandle.i
  Protected state.ProcessPowerThrottlingState
  Protected stateSize.i = SizeOf(ProcessPowerThrottlingState)
  Protected queried.i
  Protected result.i

  If pid <= 0
    ProcedureReturn #False
  EndIf
  EnsureProcessThrottleApi()
  If gSetProcessInformation = 0
    ProcedureReturn #False
  EndIf

  processHandle = OpenProcess_(#PROCESS_SET_INFORMATION | #PROCESS_QUERY_LIMITED_INFORMATION, #False, pid)
  If processHandle = 0
    ProcedureReturn #False
  EndIf

  state\Version = #PROCESS_POWER_THROTTLING_CURRENT_VERSION
  If gGetProcessInformation
    queried = gGetProcessInformation(processHandle, #ProcessPowerThrottling, @state, stateSize)
  EndIf
  If queried = #False
    state\Version = #PROCESS_POWER_THROTTLING_CURRENT_VERSION
    state\ControlMask = 0
    state\StateMask = 0
  EndIf

  If enable
    state\ControlMask = state\ControlMask | #PROCESS_POWER_THROTTLING_EXECUTION_SPEED
    state\StateMask = state\StateMask | #PROCESS_POWER_THROTTLING_EXECUTION_SPEED
  Else
    If state\ControlMask & #PROCESS_POWER_THROTTLING_EXECUTION_SPEED
      state\ControlMask = state\ControlMask ! #PROCESS_POWER_THROTTLING_EXECUTION_SPEED
    EndIf
    If state\StateMask & #PROCESS_POWER_THROTTLING_EXECUTION_SPEED
      state\StateMask = state\StateMask ! #PROCESS_POWER_THROTTLING_EXECUTION_SPEED
    EndIf
  EndIf

  result = gSetProcessInformation(processHandle, #ProcessPowerThrottling, @state, stateSize)
  CloseHandle_(processHandle)
  ProcedureReturn Bool(result)
EndProcedure

Procedure.i QueryProcessEcoThrottle(pid.i)
  Protected processHandle.i
  Protected state.ProcessPowerThrottlingState
  Protected stateSize.i = SizeOf(ProcessPowerThrottlingState)
  Protected result.i

  If pid <= 0
    ProcedureReturn -1
  EndIf
  EnsureProcessThrottleApi()
  If gGetProcessInformation = 0
    ProcedureReturn -1
  EndIf

  processHandle = OpenProcess_(#PROCESS_QUERY_LIMITED_INFORMATION, #False, pid)
  If processHandle = 0
    ProcedureReturn -1
  EndIf

  state\Version = #PROCESS_POWER_THROTTLING_CURRENT_VERSION
  result = gGetProcessInformation(processHandle, #ProcessPowerThrottling, @state, stateSize)
  CloseHandle_(processHandle)
  If result = #False
    ProcedureReturn -1
  EndIf
  ProcedureReturn Bool(state\StateMask & #PROCESS_POWER_THROTTLING_EXECUTION_SPEED)
EndProcedure

Procedure.i CurrentProcessIsElevated()
  Protected token.i
  Protected elevation.PowerPilotTokenElevation
  Protected returnedSize.l

  If gCurrentProcessElevationKnown
    ProcedureReturn gCurrentProcessElevated
  EndIf

  gCurrentProcessElevationKnown = #True
  gCurrentProcessElevated = #False
  If OpenProcessToken_(GetCurrentProcess_(), #TOKEN_QUERY, @token)
    If GetTokenInformation_(token, #TokenElevation, @elevation, SizeOf(PowerPilotTokenElevation), @returnedSize)
      gCurrentProcessElevated = Bool(elevation\TokenIsElevated <> 0)
    EndIf
    CloseHandle_(token)
  EndIf
  ProcedureReturn gCurrentProcessElevated
EndProcedure

Procedure.s ProcessEcoWorkerPath(directory$, token$, suffix$)
  directory$ = Trim(directory$)
  token$ = Trim(token$)
  If directory$ = ""
    directory$ = SettingsDirectory()
  EndIf
  If Right(directory$, 1) <> "\"
    directory$ + "\"
  EndIf
  ProcedureReturn directory$ + "process-eco-" + token$ + suffix$
EndProcedure

Procedure.s ProcessEcoWorkerCommandPath()
  ProcedureReturn ProcessEcoWorkerPath(gProcessEcoWorkerDirectory$, gProcessEcoWorkerToken$, ".cmd")
EndProcedure

Procedure.s ProcessEcoWorkerResultPath()
  ProcedureReturn ProcessEcoWorkerPath(gProcessEcoWorkerDirectory$, gProcessEcoWorkerToken$, ".result")
EndProcedure

Procedure.s ProcessEcoWorkerReadyPath()
  ProcedureReturn ProcessEcoWorkerPath(gProcessEcoWorkerDirectory$, gProcessEcoWorkerToken$, ".ready")
EndProcedure

Procedure.s ProcessEcoWorkerStopPath()
  ProcedureReturn ProcessEcoWorkerPath(gProcessEcoWorkerDirectory$, gProcessEcoWorkerToken$, ".stop")
EndProcedure

Procedure.i WriteProcessEcoWorkerLine(path$, line$)
  Protected file.i
  Protected tempPath$
  If Trim(path$) = ""
    ProcedureReturn #False
  EndIf
  tempPath$ = path$ + ".tmp"
  DeleteFile(tempPath$)
  file = CreateFile(#PB_Any, tempPath$)
  If file = 0
    ProcedureReturn #False
  EndIf
  WriteStringN(file, line$, #PB_UTF8)
  CloseFile(file)
  DeleteFile(path$)
  ProcedureReturn RenameFile(tempPath$, path$)
EndProcedure

Procedure.s ReadProcessEcoWorkerLine(path$)
  Protected file.i
  Protected line$
  If FileSize(path$) < 0
    ProcedureReturn ""
  EndIf
  file = ReadFile(#PB_Any, path$)
  If file
    line$ = ReadString(file, #PB_UTF8)
    CloseFile(file)
  EndIf
  ProcedureReturn Trim(line$)
EndProcedure

Procedure.s NewProcessEcoWorkerToken()
  ProcedureReturn LCase(Hex(Date())) + "-" + LCase(Hex(ElapsedMilliseconds() & $7FFFFFFF)) + "-" + LCase(Hex(Random($7FFFFFFF)))
EndProcedure

Procedure.i ProcessEcoWorkerReady()
  If gProcessEcoWorkerToken$ = ""
    ProcedureReturn #False
  EndIf
  ProcedureReturn Bool(FileSize(ProcessEcoWorkerReadyPath()) >= 0)
EndProcedure

Procedure.i ProcessEcoWorkerCanHandleProtected()
  If CurrentProcessIsElevated()
    ProcedureReturn #True
  EndIf
  If gProcessEcoWorkerToken$ <> "" And gProcessEcoWorkerLaunchFailed = #False
    ProcedureReturn #True
  EndIf
  ProcedureReturn #False
EndProcedure

Procedure.s ProcessEcoWorkerStatusText()
  If CurrentProcessIsElevated()
    ProcedureReturn "Running elevated."
  EndIf
  If gProcessEcoWorkerToken$ <> "" And gProcessEcoWorkerLaunchFailed = #False
    If ProcessEcoWorkerReady()
      ProcedureReturn "Elevated helper active."
    EndIf
    ProcedureReturn "Approve UAC for protected processes."
  EndIf
  If gProcessEcoWorkerLaunchFailed
    ProcedureReturn "Elevated helper not approved."
  EndIf
  ProcedureReturn "Protected processes may need UAC."
EndProcedure

Procedure.i EnsureProcessEcoWorker()
  Protected arguments$
  Protected launch.i

  If CurrentProcessIsElevated()
    ProcedureReturn #True
  EndIf
  If gProcessEcoWorkerToken$ <> "" And gProcessEcoWorkerLaunchFailed = #False
    ProcedureReturn #True
  EndIf
  If gProcessEcoWorkerLaunchTried And gProcessEcoWorkerLaunchFailed
    ProcedureReturn #False
  EndIf

  EnsureSettingsDirectory()
  gProcessEcoWorkerDirectory$ = SettingsDirectory()
  gProcessEcoWorkerToken$ = NewProcessEcoWorkerToken()
  DeleteFile(ProcessEcoWorkerCommandPath())
  DeleteFile(ProcessEcoWorkerResultPath())
  DeleteFile(ProcessEcoWorkerReadyPath())
  DeleteFile(ProcessEcoWorkerStopPath())

  arguments$ = "/process-eco-worker " + QuoteArgument(gProcessEcoWorkerToken$) + " " + QuoteArgument(gProcessEcoWorkerDirectory$)
  gProcessEcoWorkerLaunchTried = #True
  gProcessEcoWorkerLaunchFailed = #False
  launch = ShellExecute_(0, "runas", ProgramFilename(), arguments$, GetPathPart(ProgramFilename()), 0)
  If launch <= 32
    gProcessEcoWorkerLaunchFailed = #True
    gProcessEcoWorkerToken$ = ""
    gProcessEcoWorkerDirectory$ = ""
    LogAction("Process Handling elevated helper was not approved.")
    ProcedureReturn #False
  EndIf
  LogAction("Process Handling elevated helper requested.")
  ProcedureReturn #True
EndProcedure

Procedure StopProcessEcoWorker()
  If gProcessEcoWorkerToken$ <> "" And gProcessEcoWorkerDirectory$ <> ""
    WriteProcessEcoWorkerLine(ProcessEcoWorkerStopPath(), "stop")
    DeleteFile(ProcessEcoWorkerCommandPath())
    DeleteFile(ProcessEcoWorkerResultPath())
    DeleteFile(ProcessEcoWorkerReadyPath())
  EndIf
  gProcessEcoWorkerToken$ = ""
  gProcessEcoWorkerDirectory$ = ""
  gProcessEcoWorkerLaunchTried = #False
  gProcessEcoWorkerLaunchFailed = #False
EndProcedure

Procedure.i ProcessEcoWorkerRequest(command$, pid.i, enable.i, *state.Integer)
  Protected nonce$
  Protected line$
  Protected resultLine$
  Protected startTick.q
  Protected result.i = -1
  Protected state.i = -1

  If pid <= 0 Or EnsureProcessEcoWorker() = #False
    ProcedureReturn -1
  EndIf

  nonce$ = LCase(Hex(Date())) + "-" + LCase(Hex(ElapsedMilliseconds() & $7FFFFFFF)) + "-" + LCase(Hex(Random($7FFFFFFF)))
  DeleteFile(ProcessEcoWorkerResultPath())
  line$ = UCase(command$) + "|" + nonce$ + "|" + Str(pid) + "|" + Str(Bool(enable))
  If WriteProcessEcoWorkerLine(ProcessEcoWorkerCommandPath(), line$) = #False
    ProcedureReturn -1
  EndIf

  startTick = ElapsedMilliseconds()
  Repeat
    resultLine$ = ReadProcessEcoWorkerLine(ProcessEcoWorkerResultPath())
    If StringField(resultLine$, 1, "|") = nonce$
      result = Val(StringField(resultLine$, 2, "|"))
      state = Val(StringField(resultLine$, 3, "|"))
      If *state
        *state\i = state
      EndIf
      DeleteFile(ProcessEcoWorkerResultPath())
      ProcedureReturn result
    EndIf
    Delay(#ProcessEcoWorkerPollMs)
  Until ElapsedMilliseconds() - startTick >= #ProcessEcoWorkerCommandTimeoutMs

  ProcedureReturn -1
EndProcedure

Procedure.i ProcessHandlingCurrentEcoState(pid.i)
  Protected state.i = QueryProcessEcoThrottle(pid)
  If state = -1 And ProcessEcoWorkerCanHandleProtected()
    ProcessEcoWorkerRequest("QUERY", pid, #False, @state)
  EndIf
  ProcedureReturn state
EndProcedure

Procedure.i ProcessHandlingApplyEcoThrottle(pid.i, enable.i, *state.Integer)
  Protected result.i
  Protected workerResult.i
  Protected currentState.i

  If pid <= 0
    If *state : *state\i = -1 : EndIf
    ProcedureReturn #False
  EndIf

  If CurrentProcessIsElevated() = #False And ProcessEcoWorkerCanHandleProtected()
    workerResult = ProcessEcoWorkerRequest("SET", pid, enable, @currentState)
    If workerResult >= 0
      If *state : *state\i = currentState : EndIf
      ProcedureReturn Bool(workerResult)
    EndIf
  EndIf

  result = SetProcessEcoThrottle(pid, enable)
  currentState = QueryProcessEcoThrottle(pid)
  If currentState = -1 And result
    currentState = Bool(enable)
  EndIf
  If *state : *state\i = currentState : EndIf
  ProcedureReturn Bool(result)
EndProcedure

Procedure.i RunProcessEcoWorker()
  Protected token$
  Protected directory$
  Protected commandPath$
  Protected resultPath$
  Protected readyPath$
  Protected stopPath$
  Protected line$
  Protected lastLine$
  Protected command$
  Protected nonce$
  Protected pid.i
  Protected enable.i
  Protected result.i
  Protected state.i
  Protected lastActive.q

  If CountProgramParameters() < 3
    ProcedureReturn #False
  EndIf
  token$ = Trim(ProgramParameter(1))
  directory$ = Trim(ProgramParameter(2))
  If token$ = "" Or directory$ = ""
    ProcedureReturn #False
  EndIf
  If FileSize(directory$) <> -2
    CreateDirectory(directory$)
  EndIf

  commandPath$ = ProcessEcoWorkerPath(directory$, token$, ".cmd")
  resultPath$ = ProcessEcoWorkerPath(directory$, token$, ".result")
  readyPath$ = ProcessEcoWorkerPath(directory$, token$, ".ready")
  stopPath$ = ProcessEcoWorkerPath(directory$, token$, ".stop")
  DeleteFile(resultPath$)
  DeleteFile(stopPath$)
  WriteProcessEcoWorkerLine(readyPath$, "ready|" + Str(Date()))
  lastActive = ElapsedMilliseconds()

  Repeat
    If FileSize(stopPath$) >= 0
      DeleteFile(stopPath$)
      Break
    EndIf

    line$ = ReadProcessEcoWorkerLine(commandPath$)
    If line$ <> "" And line$ <> lastLine$
      lastLine$ = line$
      command$ = UCase(StringField(line$, 1, "|"))
      nonce$ = StringField(line$, 2, "|")
      pid = Val(StringField(line$, 3, "|"))
      enable = Val(StringField(line$, 4, "|"))
      result = #False
      state = -1
      If command$ = "SET"
        result = SetProcessEcoThrottle(pid, enable)
        state = QueryProcessEcoThrottle(pid)
        If state = -1 And result
          state = Bool(enable)
        EndIf
      ElseIf command$ = "QUERY"
        state = QueryProcessEcoThrottle(pid)
        result = Bool(state <> -1)
      EndIf
      If nonce$ <> ""
        WriteProcessEcoWorkerLine(resultPath$, nonce$ + "|" + Str(Bool(result)) + "|" + Str(state))
      EndIf
      DeleteFile(commandPath$)
      lastActive = ElapsedMilliseconds()
    EndIf

    If ElapsedMilliseconds() - lastActive >= #ProcessEcoWorkerIdleTimeoutMs
      Break
    EndIf
    Delay(#ProcessEcoWorkerPollMs)
  ForEver

  DeleteFile(readyPath$)
  DeleteFile(commandPath$)
  ProcedureReturn #True
EndProcedure

Procedure.q ProcessCpuTime100Ns(pid.i, *started.Quad = 0)
  Protected processHandle.i
  Protected created.FILETIME
  Protected exited.FILETIME
  Protected kernel.FILETIME
  Protected user.FILETIME
  Protected cpuTime.q
  If pid <= 0
    ProcedureReturn -1
  EndIf
  processHandle = OpenProcess_(#PROCESS_QUERY_LIMITED_INFORMATION, #False, pid)
  If processHandle = 0
    ProcedureReturn -1
  EndIf
  If GetProcessTimes_(processHandle, @created, @exited, @kernel, @user)
    If *started : *started\q = FileTimeValue100Ns(@created) : EndIf
    cpuTime = FileTimeValue100Ns(@kernel) + FileTimeValue100Ns(@user)
  Else
    cpuTime = -1
  EndIf
  CloseHandle_(processHandle)
  ProcedureReturn cpuTime
EndProcedure

Procedure AddProcessHandlingSample(List samples.ProcessHandlingSample(), pid.i, name$, cpuTime.q)
  If pid <= 0
    ProcedureReturn
  EndIf
  name$ = Trim(name$)
  If name$ = ""
    name$ = "PID " + Str(pid)
  EndIf
  AddElement(samples())
  samples()\Pid = pid
  samples()\Name = name$
  samples()\CpuTime100Ns = cpuTime
  samples()\CpuReadable = Bool(cpuTime >= 0)
EndProcedure

Procedure AddPowerShellProcessHandlingSamples(List samples.ProcessHandlingSample())
  Protected command$
  Protected output$
  Protected line$
  Protected lineCount.i
  Protected i.i
  Protected pid.i
  Protected name$
  Protected cpuSeconds.d
  command$ = "$ErrorActionPreference='SilentlyContinue'; Get-Process | ForEach-Object { $cpu=0; if ($null -ne $_.CPU) { $cpu=[double]$_.CPU }; [string]$_.Id + '|' + $_.ProcessName + '|' + [string]$cpu }"
  output$ = Trim(PowerShellCapture(command$, 3000))
  If output$ = ""
    ProcedureReturn
  EndIf
  output$ = ReplaceString(output$, #CRLF$, #LF$)
  output$ = ReplaceString(output$, #CR$, #LF$)
  lineCount = CountString(output$, #LF$) + 1
  For i = 1 To lineCount
    line$ = Trim(StringField(output$, i, #LF$))
    If line$ <> ""
      pid = Val(StringField(line$, 1, "|"))
      name$ = StringField(line$, 2, "|")
      cpuSeconds = ValD(StringField(line$, 3, "|"))
      AddProcessHandlingSample(samples(), pid, name$, Int(cpuSeconds * 10000000.0))
    EndIf
  Next
EndProcedure

Procedure CaptureProcessHandlingSamples(List samples.ProcessHandlingSample(), allowPowerShellFallback.i = #False)
  Protected snapshot.i
  Protected entry.PowerPilotProcessEntry32
  Protected exeName$
  Protected cpuTime.q
  Protected nativeSeen.i
  Protected nativeListed.i
  Protected cpuUnreadable.i
  ClearList(samples())
  gProcessHandlingLastNativeSeen = 0
  gProcessHandlingLastListed = 0
  gProcessHandlingLastCpuUnreadable = 0
  gProcessHandlingLastFallbackUsed = #False
  snapshot = CreateToolhelp32Snapshot_(#TH32CS_SNAPPROCESS, 0)
  If snapshot = #INVALID_HANDLE_VALUE
    If allowPowerShellFallback = #False
      ProcedureReturn
    EndIf
  Else
    entry\dwSize = SizeOf(PowerPilotProcessEntry32)
    If Process32First_(snapshot, @entry)
      Repeat
        exeName$ = PeekS(@entry\szExeFile[0])
        If entry\th32ProcessID > 0
          nativeSeen + 1
          cpuTime = ProcessCpuTime100Ns(entry\th32ProcessID)
          If cpuTime < 0
            cpuUnreadable + 1
          EndIf
          AddProcessHandlingSample(samples(), entry\th32ProcessID, exeName$, cpuTime)
          nativeListed + 1
        EndIf
      Until Process32Next_(snapshot, @entry) = #False
    EndIf
    CloseHandle_(snapshot)
  EndIf
  gProcessHandlingLastNativeSeen = nativeSeen
  gProcessHandlingLastListed = nativeListed
  gProcessHandlingLastCpuUnreadable = cpuUnreadable
  If ListSize(samples()) = 0 And allowPowerShellFallback
    gProcessHandlingLastFallbackUsed = #True
    AddPowerShellProcessHandlingSamples(samples())
    gProcessHandlingLastListed = ListSize(samples())
  EndIf
  If ListSize(samples()) = 0 And allowPowerShellFallback
    AddProcessHandlingSample(samples(), GetCurrentProcessId_(), GetFilePart(ProgramFilename()), CurrentProcessCpuTime100Ns())
    gProcessHandlingLastListed = ListSize(samples())
  EndIf
EndProcedure

Procedure.s ProcessHandlingEcoText(state.i)
  Select state
    Case 1 : ProcedureReturn "On"
    Case 0 : ProcedureReturn "Off"
  EndSelect
  ProcedureReturn "Unknown"
EndProcedure

Procedure.s ProcessHandlingThrottleSourceText(pid.i, ecoState.i)
  Protected key$ = Str(pid)
  If FindMapElement(gProcessEcoThrottleUserPids(), key$)
    If ecoState = 1
      ProcedureReturn "User"
    EndIf
    ProcedureReturn "User stale"
  EndIf
  If FindMapElement(gAutoThrottlePids(), key$)
    If ecoState = 1
      ProcedureReturn "Auto"
    EndIf
    ProcedureReturn "Auto stale"
  EndIf
  If FindMapElement(gProcessEcoThrottleOptOutPids(), key$)
    ProcedureReturn "Kept off"
  EndIf
  If ecoState = 1
    ProcedureReturn "External"
  EndIf
  If ecoState = -1
    ProcedureReturn "Unreadable"
  EndIf
  ProcedureReturn ""
EndProcedure

Procedure.i ProcessHandlingSlowGhosted(pid.i, ecoState.i)
  Protected key$ = Str(pid)
  If pid <= 0
    ProcedureReturn #True
  EndIf
  If FindMapElement(gProcessEcoThrottleUserPids(), key$)
    ProcedureReturn #False
  EndIf
  If FindMapElement(gAutoThrottlePids(), key$) And ecoState = 1
    ProcedureReturn #True
  EndIf
  If ecoState = 1
    ProcedureReturn #True
  EndIf
  If ecoState = -1
    ProcedureReturn Bool(ProcessEcoWorkerCanHandleProtected() = #False)
  EndIf
  ProcedureReturn #False
EndProcedure

Procedure.i ProcessHandlingStartCpu(pid.i)
  ForEach gProcessHandlingStartSamples()
    If gProcessHandlingStartSamples()\Pid = pid
      ProcedureReturn ListIndex(gProcessHandlingStartSamples())
    EndIf
  Next
  ProcedureReturn -1
EndProcedure

Procedure.i ProcessHandlingHideProcess(pid.i, name$)
  Protected exeName$ = LCase(GetFilePart(Trim(name$)))
  If pid = GetCurrentProcessId_()
    ProcedureReturn #True
  EndIf
  If exeName$ = "powerpilot.exe"
    ProcedureReturn #True
  EndIf
  If IsPowerPilotVersionedExeName(exeName$)
    ProcedureReturn #True
  EndIf
  ProcedureReturn #False
EndProcedure

Procedure PopulateProcessHandlingList()
  Protected row.i
  Protected slowedSeen.i
  Protected dividerAdded.i
  Protected isSlowed.i
  If IsGadget(#GadgetProcessHandlingList) = #False
    ProcedureReturn
  EndIf
  gProcessHandlingPopulating = #True
  gProcessHandlingRowCount = 0

  ForEach gProcessHandlingRows()
    If row >= #ProcessHandlingMaxRows
      Break
    EndIf
    isSlowed = Bool(gProcessHandlingRows()\EcoState = 1)
    If slowedSeen And isSlowed = #False And dividerAdded = #False
      gProcessHandlingRowPid(row) = -1
      gProcessHandlingRowName(row) = "Other processes"
      row + 1
      dividerAdded = #True
      If row >= #ProcessHandlingMaxRows
        Break
      EndIf
    EndIf
    If isSlowed
      slowedSeen = #True
    EndIf
    gProcessHandlingRowPid(row) = gProcessHandlingRows()\Pid
    gProcessHandlingRowName(row) = gProcessHandlingRows()\Name
    row + 1
  Next

  gProcessHandlingRowCount = row
  ClampProcessHandlingScroll()
  DrawProcessHandlingCanvas()
  gProcessHandlingPopulating = #False
EndProcedure

Procedure StartProcessHandlingScan()
  Protected helperText$
  If IsWindow(#WindowProcessHandling) = #False
    ProcedureReturn
  EndIf
  gProcessHandlingScanning = #True
  gProcessHandlingStartTick = ElapsedMilliseconds()
  ClearList(gProcessHandlingRows())
  gProcessHandlingRowCount = 0
  gProcessHandlingScrollRow = 0
  SetProcessHandlingSpinner(#True)
  CaptureProcessHandlingSamples(gProcessHandlingStartSamples(), #True)
  If IsGadget(#GadgetProcessHandlingList)
    DrawProcessHandlingCanvas()
  EndIf
  If IsGadget(#GadgetProcessHandlingStatus)
    helperText$ = ProcessEcoWorkerStatusText()
    If helperText$ <> ""
      SetGadgetText(#GadgetProcessHandlingStatus, helperText$ + " Sampling live CPU use.")
    Else
      SetGadgetText(#GadgetProcessHandlingStatus, "Sampling live CPU use.")
    EndIf
  EndIf
  If IsGadget(#GadgetProcessHandlingRefresh)
    DisableGadget(#GadgetProcessHandlingRefresh, #True)
  EndIf
  RemoveWindowTimer(#WindowProcessHandling, #TimerProcessScanFinish)
  AddWindowTimer(#WindowProcessHandling, #TimerProcessScanFinish, #ProcessHandlingSampleMs)
EndProcedure

Procedure FinishProcessHandlingScan()
  Protected NewList endSamples.ProcessHandlingSample()
  Protected NewMap startCpu.q()
  Protected elapsedSeconds.d
  Protected delta.q
  Protected cpuSeconds.d
  Protected count.i
  Protected autoCount.i
  Protected userCount.i
  Protected externalCount.i
  Protected visibleIndex.i
  Protected cpuOrder.q
  Protected helperText$
  If IsWindow(#WindowProcessHandling) = #False
    ProcedureReturn
  EndIf
  RemoveWindowTimer(#WindowProcessHandling, #TimerProcessScanFinish)
  gProcessHandlingScanning = #False
  SetProcessHandlingSpinner(#False)
  elapsedSeconds = (ElapsedMilliseconds() - gProcessHandlingStartTick) / 1000.0
  If elapsedSeconds <= 0.0
    elapsedSeconds = #ProcessHandlingSampleMs / 1000.0
  EndIf

  ForEach gProcessHandlingStartSamples()
    startCpu(Str(gProcessHandlingStartSamples()\Pid)) = gProcessHandlingStartSamples()\CpuTime100Ns
  Next
  CaptureProcessHandlingSamples(endSamples(), #True)
  ClearList(gProcessHandlingRows())

  ForEach endSamples()
    If FindMapElement(startCpu(), Str(endSamples()\Pid))
      If ProcessHandlingHideProcess(endSamples()\Pid, endSamples()\Name)
        Continue
      EndIf
      If endSamples()\CpuTime100Ns >= 0 And startCpu() >= 0
        delta = endSamples()\CpuTime100Ns - startCpu()
      Else
        delta = 0
      EndIf
      cpuSeconds = delta / 10000000.0
      AddElement(gProcessHandlingRows())
      gProcessHandlingRows()\Pid = endSamples()\Pid
      gProcessHandlingRows()\Name = endSamples()\Name
      gProcessHandlingRows()\CpuSeconds = cpuSeconds
      gProcessHandlingRows()\CpuPercent = (cpuSeconds / elapsedSeconds) * 100.0
      gProcessHandlingRows()\EcoState = QueryProcessEcoThrottle(endSamples()\Pid)
      If gProcessHandlingRows()\EcoState = 1
        gProcessHandlingRows()\SortKey = "0|" + LCase(gProcessHandlingRows()\Name) + "|" + RSet(Str(gProcessHandlingRows()\Pid), 10, "0")
      Else
        cpuOrder = 999999999999 - Int(gProcessHandlingRows()\CpuSeconds * 1000000.0)
        If cpuOrder < 0
          cpuOrder = 0
        EndIf
        gProcessHandlingRows()\SortKey = "1|" + RSet(Str(cpuOrder), 12, "0") + "|" + LCase(gProcessHandlingRows()\Name) + "|" + RSet(Str(gProcessHandlingRows()\Pid), 10, "0")
      EndIf
      gProcessHandlingRows()\Status = ""
    EndIf
  Next

  SortStructuredList(gProcessHandlingRows(), #PB_Sort_Ascending, OffsetOf(ProcessHandlingRow\SortKey), TypeOf(ProcessHandlingRow\SortKey))
  PopulateProcessHandlingList()
  If IsGadget(#GadgetProcessHandlingRefresh)
    DisableGadget(#GadgetProcessHandlingRefresh, #False)
  EndIf
  If IsGadget(#GadgetProcessHandlingStatus)
    count = ListSize(gProcessHandlingRows())
    If count > #ProcessHandlingMaxRows : count = #ProcessHandlingMaxRows : EndIf
    ForEach gProcessHandlingRows()
      If visibleIndex >= #ProcessHandlingMaxRows
        Break
      EndIf
      If FindMapElement(gProcessEcoThrottleUserPids(), Str(gProcessHandlingRows()\Pid))
        userCount + 1
      ElseIf FindMapElement(gAutoThrottlePids(), Str(gProcessHandlingRows()\Pid))
        autoCount + 1
      ElseIf gProcessHandlingRows()\EcoState = 1
        externalCount + 1
      EndIf
      visibleIndex + 1
    Next
    helperText$ = ProcessEcoWorkerStatusText()
    If helperText$ <> ""
      helperText$ + " "
    EndIf
    SetGadgetText(#GadgetProcessHandlingStatus, helperText$ + "Listed " + Str(count) + ". Native " + Str(gProcessHandlingLastNativeSeen) + ", unreadable CPU " + Str(gProcessHandlingLastCpuUnreadable) + ", fallback " + YesNo(gProcessHandlingLastFallbackUsed) + ". Auto " + Str(autoCount) + ", user " + Str(userCount) + ", external " + Str(externalCount) + ".")
  EndIf
EndProcedure

Procedure.i ProcessHandlingListClickedColumn()
  If IsGadget(#GadgetProcessHandlingList) = #False
    ProcedureReturn -1
  EndIf
  ProcedureReturn ProcessHandlingCanvasColumnAt(GetGadgetAttribute(#GadgetProcessHandlingList, #PB_Canvas_MouseX))
EndProcedure

Procedure UpdateProcessHandlingListRow(row.i, state.i, status$)
  Protected pid.i
  If IsGadget(#GadgetProcessHandlingList) = #False Or row < 0 Or row >= gProcessHandlingRowCount
    ProcedureReturn
  EndIf
  pid = gProcessHandlingRowPid(row)
  gProcessHandlingPopulating = #True
  ForEach gProcessHandlingRows()
    If gProcessHandlingRows()\Pid = pid
      gProcessHandlingRows()\EcoState = state
      gProcessHandlingRows()\Status = status$
      Break
    EndIf
  Next
  DrawProcessHandlingCanvas()
  gProcessHandlingPopulating = #False
EndProcedure

Procedure HandleProcessHandlingListChange()
  Protected row.i
  Protected column.i
  Protected pid.i
  Protected keep.i
  Protected state.i
  Protected result.i
  Protected status$
  If gProcessHandlingPopulating Or gProcessHandlingScanning
    ProcedureReturn
  EndIf
  If IsGadget(#GadgetProcessHandlingList) = #False
    ProcedureReturn
  EndIf
  row = ProcessHandlingCanvasDisplayRowAt(GetGadgetAttribute(#GadgetProcessHandlingList, #PB_Canvas_MouseY))
  If row < 0 Or row >= gProcessHandlingRowCount
    ProcedureReturn
  EndIf
  pid = gProcessHandlingRowPid(row)
  If pid <= 0
    ProcedureReturn
  EndIf
  column = ProcessHandlingListClickedColumn()
  If column = 2
    state = ProcessHandlingCurrentEcoState(pid)
    If ProcessHandlingSlowGhosted(pid, state)
      SetGadgetText(#GadgetProcessHandlingStatus, gProcessHandlingRowName(row) + ": User slow is not available for this row; Auto and Other are observed state.")
      ProcedureReturn
    EndIf
    If FindMapElement(gProcessEcoThrottleUserPids(), Str(pid))
      result = ProcessHandlingApplyEcoThrottle(pid, #False, @state)
      If result
        DeleteMapElement(gProcessEcoThrottleUserPids(), Str(pid))
        status$ = ProcessHandlingThrottleSourceText(pid, state)
        LogAction("Efficiency mode cleared for " + gProcessHandlingRowName(row) + ".")
      Else
        status$ = "Denied"
      EndIf
    Else
      result = ProcessHandlingApplyEcoThrottle(pid, #True, @state)
      If result
        DeleteMapElement(gAutoThrottlePids(), Str(pid))
        DeleteMapElement(gProcessEcoThrottleOptOutPids(), Str(pid))
        gProcessEcoThrottleUserPids(Str(pid)) = #True
        status$ = "User"
        LogAction("Efficiency mode enabled for " + gProcessHandlingRowName(row) + ".")
      Else
        status$ = "Denied"
      EndIf
    EndIf
  ElseIf column = 5
    keep = Bool(FindMapElement(gProcessEcoThrottleOptOutPids(), Str(pid)) = #False)
    If keep
      result = ProcessHandlingApplyEcoThrottle(pid, #False, @state)
      If result
        DeleteMapElement(gAutoThrottlePids(), Str(pid))
        DeleteMapElement(gProcessEcoThrottleUserPids(), Str(pid))
        gProcessEcoThrottleOptOutPids(Str(pid)) = #True
        status$ = "Kept off"
        LogAction("Efficiency mode kept off for " + gProcessHandlingRowName(row) + ".")
      Else
        status$ = "Denied"
      EndIf
    Else
      DeleteMapElement(gProcessEcoThrottleOptOutPids(), Str(pid))
      state = ProcessHandlingCurrentEcoState(pid)
      status$ = ProcessHandlingThrottleSourceText(pid, state)
      LogAction("Efficiency mode keep-off cleared for " + gProcessHandlingRowName(row) + ".")
    EndIf
  Else
    ProcedureReturn
  EndIf

  If status$ = ""
    status$ = ProcessHandlingThrottleSourceText(pid, state)
  EndIf
  If status$ = ""
    status$ = "Not slowed"
  EndIf
  UpdateProcessHandlingListRow(row, state, status$)
  If IsGadget(#GadgetProcessHandlingStatus)
    SetGadgetText(#GadgetProcessHandlingStatus, gProcessHandlingRowName(row) + ": " + status$ + ".")
  EndIf
EndProcedure

; Both automatic policies share ownership. Never undo a manual or external
; throttle, or clear a reused PID that now belongs to a different process.
Procedure.i UpdateAutoThrottle(pid.i, reason.i, enable.i, foregroundPid.i)
  Protected key$ = Str(pid), started.q, owned.i
  If pid <= 0 Or pid = GetCurrentProcessId_() : ProcedureReturn #False : EndIf
  If pid = foregroundPid
    enable = #False
    reason = #AutoMaintenance | #AutoHighCpu
  EndIf
  If FindMapElement(gProcessEcoThrottleOptOutPids(), key$) Or FindMapElement(gProcessEcoThrottleUserPids(), key$)
    DeleteMapElement(gAutoThrottlePids(), key$)
    ProcedureReturn #False
  EndIf
  owned = Bool(FindMapElement(gAutoThrottlePids(), key$))
  If Not owned And Not enable : ProcedureReturn #False : EndIf
  ProcessCpuTime100Ns(pid, @started)
  If owned And started <> gAutoThrottlePids()\Started
    DeleteMapElement(gAutoThrottlePids(), key$)
    owned = #False
  EndIf
  If started = 0 : ProcedureReturn #False : EndIf
  If enable
    If owned
      gAutoThrottlePids()\Reasons | reason
    ElseIf QueryProcessEcoThrottle(pid) = 0 And SetProcessEcoThrottle(pid, #True)
      gAutoThrottlePids(key$)\Started = started
      gAutoThrottlePids()\Reasons = reason
      ProcedureReturn #True
    EndIf
  ElseIf owned
    gAutoThrottlePids()\Reasons & ~reason
    If gAutoThrottlePids()\Reasons = 0 And SetProcessEcoThrottle(pid, #False)
      DeleteMapElement(gAutoThrottlePids(), key$)
      ProcedureReturn #True
    EndIf
  EndIf
  ProcedureReturn #False
EndProcedure

Procedure ReleaseAutoThrottles(reasons.i)
  Protected NewList pending.i()
  ForEach gAutoThrottlePids()
    If (gAutoThrottlePids()\Reasons & reasons) Or gAutoThrottlePids()\Reasons = 0
      AddElement(pending())
      pending() = Val(MapKey(gAutoThrottlePids()))
    EndIf
  Next
  ForEach pending()
    UpdateAutoThrottle(pending(), reasons, #False, 0)
  Next
EndProcedure

Procedure StartHighCpuBatterySaverThrottleScan(force.i = #False)
  Protected now.q = ElapsedMilliseconds()
  If HighCpuBatterySaverThrottleEligible() = #False
    If gHighCpuThrottleSampling
      RemoveWindowTimer(#WindowMain, #TimerHighCpuThrottleFinish)
      gHighCpuThrottleSampling = #False
    EndIf
    ReleaseAutoThrottles(#AutoHighCpu)
    ProcedureReturn
  EndIf
  If gHighCpuThrottleSampling
    ProcedureReturn
  EndIf
  If force = #False And gHighCpuThrottleLastScan > 0 And now - gHighCpuThrottleLastScan < #HighCpuThrottleScanMs
    ProcedureReturn
  EndIf
  CaptureProcessHandlingSamples(gHighCpuThrottleStartSamples())
  gHighCpuThrottleStartTick = now
  gHighCpuThrottleSampling = #True
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerHighCpuThrottleFinish)
    AddWindowTimer(#WindowMain, #TimerHighCpuThrottleFinish, #HighCpuThrottleSampleMs)
  EndIf
EndProcedure

Procedure FinishHighCpuBatterySaverThrottleScan()
  Protected NewList endSamples.ProcessHandlingSample()
  Protected NewMap startCpu.q()
  Protected elapsedSeconds.d
  Protected delta.q
  Protected cpuSeconds.d
  Protected cpuPercent.d
  Protected key$
  Protected foregroundPid.i = ForegroundProcessId()
  Protected changed.i
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerHighCpuThrottleFinish)
  EndIf
  gHighCpuThrottleSampling = #False
  gHighCpuThrottleLastScan = ElapsedMilliseconds()
  If HighCpuBatterySaverThrottleEligible() = #False
    ReleaseAutoThrottles(#AutoHighCpu)
    ProcedureReturn
  EndIf
  elapsedSeconds = (ElapsedMilliseconds() - gHighCpuThrottleStartTick) / 1000.0
  If elapsedSeconds <= 0.0
    elapsedSeconds = #HighCpuThrottleSampleMs / 1000.0
  EndIf
  ForEach gHighCpuThrottleStartSamples()
    startCpu(Str(gHighCpuThrottleStartSamples()\Pid)) = gHighCpuThrottleStartSamples()\CpuTime100Ns
  Next
  CaptureProcessHandlingSamples(endSamples())
  ForEach endSamples()
    key$ = Str(endSamples()\Pid)
    If FindMapElement(startCpu(), key$)
      If FindMapElement(gProcessEcoThrottleOptOutPids(), key$)
        Continue
      EndIf
      If endSamples()\Pid = foregroundPid Or endSamples()\Pid = GetCurrentProcessId_()
        UpdateAutoThrottle(endSamples()\Pid, #AutoHighCpu, #False, foregroundPid)
        Continue
      EndIf
      If IsHighCpuThrottleExcludedProcessName(endSamples()\Name)
        Continue
      EndIf
      If endSamples()\CpuTime100Ns >= 0 And startCpu() >= 0
        delta = endSamples()\CpuTime100Ns - startCpu()
      Else
        delta = 0
      EndIf
      cpuSeconds = delta / 10000000.0
      cpuPercent = (cpuSeconds / elapsedSeconds) * 100.0
      If cpuPercent >= #HighCpuThrottleThresholdPercent
        changed + UpdateAutoThrottle(endSamples()\Pid, #AutoHighCpu, #True, foregroundPid)
      Else
        UpdateAutoThrottle(endSamples()\Pid, #AutoHighCpu, #False, foregroundPid)
      EndIf
    EndIf
  Next
  If changed > 0
    LogAction("Auto Efficiency mode applied to " + Str(changed) + " high-CPU background process(es).")
  EndIf
EndProcedure

; Scan processes at a modest cadence and apply EcoQoS only to the allowlist.
Procedure.i ApplyMaintenanceThrottling(enable.i, force.i = #False)
  Protected now.q = ElapsedMilliseconds()
  Protected snapshot.i
  Protected entry.PowerPilotProcessEntry32
  Protected foregroundPid.i = ForegroundProcessId()
  Protected exeName$
  Protected changed.i

  If gSettings\ThrottleMaintenance = #False
    enable = #False
  EndIf
  ; Foreground changes take priority over the slower maintenance cadence.
  UpdateAutoThrottle(foregroundPid, #AutoMaintenance, #False, foregroundPid)
  If Not enable
    ReleaseAutoThrottles(#AutoMaintenance)
    gMaintenanceThrottleActive = #False
    ProcedureReturn 0
  EndIf
  If force = #False And enable And gMaintenanceThrottleActive And now - gLastMaintenanceThrottleScan < #ThrottleScanMs
    ProcedureReturn 0
  EndIf

  EnsureProcessThrottleApi()
  If gSetProcessInformation = 0
    ProcedureReturn 0
  EndIf

  snapshot = CreateToolhelp32Snapshot_(#TH32CS_SNAPPROCESS, 0)
  If snapshot = #INVALID_HANDLE_VALUE
    ProcedureReturn 0
  EndIf

  entry\dwSize = SizeOf(PowerPilotProcessEntry32)
  If Process32First_(snapshot, @entry)
    Repeat
      exeName$ = PeekS(@entry\szExeFile[0])
      If IsMaintenanceThrottleProcessName(exeName$)
        changed + UpdateAutoThrottle(entry\th32ProcessID, #AutoMaintenance, #True, foregroundPid)
      EndIf
    Until Process32Next_(snapshot, @entry) = #False
  EndIf
  CloseHandle_(snapshot)

  gMaintenanceThrottleActive = Bool(enable)
  gLastMaintenanceThrottleScan = now
  ProcedureReturn changed
EndProcedure

; Deep idle saver also marks PowerPilot itself as background/EcoQoS while the
; window is hidden. Clear it when visible so the GUI stays responsive.
Procedure ApplySelfDeepIdleThrottle()
  Protected enable.i = Bool(gSettings\DeepIdleSaver And MainWindowVisible() = #False)
  If enable = gSelfEcoThrottleActive
    ProcedureReturn
  EndIf
  If SetProcessEcoThrottle(GetCurrentProcessId_(), enable)
    gSelfEcoThrottleActive = enable
  EndIf
EndProcedure

; powercfg /L prints plan names in parentheses; this extracts the display name.
Procedure.s SchemeNameFromPowerCfgLine(line$)
  Protected p1.i = FindString(line$, "(", 1)
  Protected p2.i
  If p1
    ; The name itself can contain parentheses, followed by an active marker.
    p2 = Len(line$)
    While p2 > p1 And Mid(line$, p2, 1) <> ")"
      p2 - 1
    Wend
    If p2 > p1
      ProcedureReturn Mid(line$, p1 + 1, p2 - p1 - 1)
    EndIf
  EndIf
  ProcedureReturn ""
EndProcedure

; Any plan create/delete/rename can invalidate both name->GUID and GUID->name.
Procedure InvalidateSchemeCache()
  gSchemeCacheValid = #False
  gCachedActiveName$ = ""
  ClearMap(gSchemeGuidByName())
  ClearMap(gSchemeNameByGuid())
EndProcedure

; Rebuild the scheme maps from powercfg /L.
Procedure RefreshSchemeCache()
  Protected output$ = ReplaceString(RunPowerCfgCapture("/L"), #CR$, "")
  Protected line$
  Protected guid$
  Protected name$
  Protected i.i

  ClearMap(gSchemeGuidByName())
  ClearMap(gSchemeNameByGuid())
  For i = 1 To CountString(output$, #LF$) + 1
    line$ = StringField(output$, i, #LF$)
    guid$ = FindGuidInText(line$)
    name$ = SchemeNameFromPowerCfgLine(line$)
    If guid$ <> "" And name$ <> ""
      gSchemeNameByGuid(guid$) = name$
      gSchemeGuidByName(LCase(name$)) = guid$
    EndIf
  Next
  gSchemeCacheValid = Bool(MapSize(gSchemeNameByGuid()) > 0)
EndProcedure

; Active plan GUID is read from powrprof when possible, then from powercfg.
Procedure.s GetActiveSchemeGuid()
  Protected guid$ = GetActiveSchemeGuidByApi()
  If guid$ = ""
    guid$ = FindGuidInText(RunPowerCfgCapture("/GETACTIVESCHEME"))
  EndIf
  ProcedureReturn guid$
EndProcedure

; Resolve a Windows plan GUID from its display name, refreshing once on miss.
Procedure.s GetSchemeGuidByName(planName$, forceRefresh.i = #False)
  Protected key$ = LCase(planName$)
  If forceRefresh Or gSchemeCacheValid = #False
    RefreshSchemeCache()
  EndIf
  If FindMapElement(gSchemeGuidByName(), key$)
    ProcedureReturn gSchemeGuidByName()
  EndIf
  If forceRefresh = #False
    RefreshSchemeCache()
    If FindMapElement(gSchemeGuidByName(), key$)
      ProcedureReturn gSchemeGuidByName()
    EndIf
  EndIf
  ProcedureReturn ""
EndProcedure

; Resolve a Windows plan name from its GUID, refreshing once on miss.
Procedure.s GetSchemeNameByGuid(schemeGuid$, forceRefresh.i = #False)
  schemeGuid$ = LCase(schemeGuid$)
  If forceRefresh Or gSchemeCacheValid = #False
    RefreshSchemeCache()
  EndIf
  If FindMapElement(gSchemeNameByGuid(), schemeGuid$)
    ProcedureReturn gSchemeNameByGuid()
  EndIf
  If forceRefresh = #False
    RefreshSchemeCache()
    If FindMapElement(gSchemeNameByGuid(), schemeGuid$)
      ProcedureReturn gSchemeNameByGuid()
    EndIf
  EndIf
  ProcedureReturn ""
EndProcedure

Procedure.i ParsePowerCfgIndex(value$, fallback.i)
  value$ = Trim(value$)
  If value$ = ""
    ProcedureReturn fallback
  EndIf
  If Left(LCase(value$), 2) = "0x"
    ProcedureReturn Val("$" + Mid(value$, 3))
  EndIf
  ProcedureReturn Val(value$)
EndProcedure

Procedure.i LooksLikeGuidText(value$)
  ProcedureReturn Bool(Len(RemoveString(LCase(Trim(value$)), "-")) = 32)
EndProcedure

Procedure.s ResolveSchemeGuidForApi(schemeGuid$)
  Protected guid$ = Trim(schemeGuid$)
  If LooksLikeGuidText(guid$)
    ProcedureReturn guid$
  EndIf
  If guid$ = "SCHEME_CURRENT" : ProcedureReturn GetActiveSchemeGuid() : EndIf
  If guid$ = "SCHEME_BALANCED" : ProcedureReturn "381b4222-f694-41f0-9685-ff5bb260df2e" : EndIf
  ProcedureReturn FindGuidInText(RunPowerCfgCapture("/QUERY " + guid$))
EndProcedure

; A successful command alone does not establish which scheme is now active.
Procedure.i ActivateVerifiedScheme(schemeGuid$)
  Protected expected$ = LCase(ResolveSchemeGuidForApi(schemeGuid$))
  If expected$ = "" Or Not SetActiveSchemeByGuid(expected$) : ProcedureReturn #False : EndIf
  ProcedureReturn Bool(LCase(GetActiveSchemeGuid()) = expected$)
EndProcedure

; A single /QH includes hidden aliases omitted by /ALIASES. Cache identifiers
; only, never values. On unsupported systems keep the existing powercfg path.
Procedure.s ResolvePowerSettingGuid(name$)
  Static NewMap aliases.s()
  Static loaded.i
  Protected output$, previous$, line$, guid$, alias$, pos.i = 1, eol.i
  If LooksLikeGuidText(name$) : ProcedureReturn name$ : EndIf
  If Not loaded
    loaded = #True
    output$ = ReplaceString(RunPowerCfgCapture("/QH SCHEME_CURRENT"), #CR$, "")
    While pos <= Len(output$)
      eol = FindString(output$, #LF$, pos)
      If eol = 0 : eol = Len(output$) + 1 : EndIf
      line$ = Trim(Mid(output$, pos, eol - pos))
      pos = eol + 1
      If Left(line$, 11) = "GUID Alias:"
        guid$ = FindGuidInText(previous$)
        alias$ = Trim(Mid(line$, 12))
        If guid$ <> "" And alias$ <> "" : aliases(alias$) = guid$ : EndIf
      EndIf
      previous$ = line$
    Wend
  EndIf
  If FindMapElement(aliases(), name$) : ProcedureReturn aliases() : EndIf
  ProcedureReturn ""
EndProcedure

Procedure.i ReadSchemeValueByApi(schemeGuid$, acMode.i, subgroup$, setting$, *value.Long)
  Protected schemeGuid.GuidValue
  Protected subgroupGuid.GuidValue
  Protected settingGuid.GuidValue
  Protected resolvedScheme$ = ResolveSchemeGuidForApi(schemeGuid$)
  Protected result.i
  EnsurePowerApi()
  subgroup$ = ResolvePowerSettingGuid(subgroup$)
  setting$ = ResolvePowerSettingGuid(setting$)
  If *value = 0 Or resolvedScheme$ = "" Or subgroup$ = "" Or setting$ = ""
    ProcedureReturn #False
  EndIf
  If SetGuidFromText(resolvedScheme$, @schemeGuid) = #False Or SetGuidFromText(subgroup$, @subgroupGuid) = #False Or SetGuidFromText(setting$, @settingGuid) = #False
    ProcedureReturn #False
  EndIf
  If acMode
    If gPowerReadACValueIndex = 0
      ProcedureReturn #False
    EndIf
    result = gPowerReadACValueIndex(0, @schemeGuid, @subgroupGuid, @settingGuid, *value)
  Else
    If gPowerReadDCValueIndex = 0
      ProcedureReturn #False
    EndIf
    result = gPowerReadDCValueIndex(0, @schemeGuid, @subgroupGuid, @settingGuid, *value)
  EndIf
  ProcedureReturn Bool(result = #ERROR_SUCCESS)
EndProcedure

; Avoid a separate process for every setting already at the requested value.
; Changed, unsupported and unreadable settings still use the original writer.
Procedure.i SetSchemeValue(schemeGuid$, acMode.i, subgroup$, setting$, value.i)
  Protected mode$ = "/SETDCVALUEINDEX "
  Protected current.l
  If ReadSchemeValueByApi(schemeGuid$, acMode, subgroup$, setting$, @current) And current = value
    ProcedureReturn 0
  EndIf
  If acMode
    mode$ = "/SETACVALUEINDEX "
  EndIf
  ProcedureReturn RunPowerCfg(mode$ + schemeGuid$ + " " + subgroup$ + " " + setting$ + " " + Str(value))
EndProcedure

Procedure.i ReadSchemeValue(schemeGuid$, acMode.i, subgroup$, setting$, fallback.i)
  Protected output$
  Protected line$
  Protected label$ = "Current DC Power Setting Index:"
  Protected lowerLabel$
  Protected i.i
  Protected pos.i
  Protected apiValue.l
  If ReadSchemeValueByApi(schemeGuid$, acMode, subgroup$, setting$, @apiValue)
    ProcedureReturn apiValue & $FFFFFFFF
  EndIf
  output$ = ReplaceString(RunPowerCfgCapture("/QUERY " + schemeGuid$ + " " + subgroup$ + " " + setting$), #CR$, "")
  If acMode
    label$ = "Current AC Power Setting Index:"
  EndIf
  lowerLabel$ = LCase(label$)
  For i = 1 To CountString(output$, #LF$) + 1
    line$ = Trim(StringField(output$, i, #LF$))
    pos = FindString(LCase(line$), lowerLabel$, 1)
    If pos = 1
      ProcedureReturn ParsePowerCfgIndex(Mid(line$, Len(label$) + 1), fallback)
    EndIf
  Next
  ProcedureReturn fallback
EndProcedure

Procedure.i CurrentScreenBrightnessForPlanActivation()
  Protected brightness.i = -1
  Protected acMode.i = Bool(CurrentPowerSupplyIsBattery() = #False)

  If ShouldQueryScreenBrightness()
    brightness = QueryScreenBrightnessPercent()
  EndIf
  If brightness < 0 And gLastScreenBrightnessPercent >= 0 And gLastScreenBrightnessPercent <= 100
    brightness = gLastScreenBrightnessPercent
  EndIf
  If brightness < 0
    brightness = ReadSchemeValue("SCHEME_CURRENT", acMode, #DisplaySubgroup$, #DisplayBrightnessSetting$, -1)
  EndIf
  If brightness < 0 Or brightness > 100
    ProcedureReturn -1
  EndIf
  ProcedureReturn brightness
EndProcedure

; Windows can apply the target scheme's saved display-brightness value during a
; plan switch. Stamp the current visible brightness into the target scheme for
; the current power source first, so switching plans does not jump to 100%.
Procedure.i PreserveCurrentBrightnessForScheme(schemeGuid$, brightness.i = -1)
  Protected acMode.i = Bool(CurrentPowerSupplyIsBattery() = #False)
  Protected dimBrightness.i
  Protected changed.i

  If brightness < 0
    brightness = CurrentScreenBrightnessForPlanActivation()
  EndIf
  If schemeGuid$ = "" Or brightness < 0 Or brightness > 100
    ProcedureReturn #False
  EndIf
  If SetSchemeValue(schemeGuid$, acMode, #DisplaySubgroup$, #DisplayBrightnessSetting$, brightness) = 0
    changed = #True
  EndIf
  If brightness < 100
    dimBrightness = ReadSchemeValue(schemeGuid$, acMode, #DisplaySubgroup$, #DisplayDimBrightnessSetting$, brightness)
    If dimBrightness > brightness
      If SetSchemeValue(schemeGuid$, acMode, #DisplaySubgroup$, #DisplayDimBrightnessSetting$, brightness) = 0
        changed = #True
      EndIf
    EndIf
  EndIf
  ProcedureReturn changed
EndProcedure

Procedure.i ReadNormalSchemeValue(acMode.i, subgroup$, setting$, fallback.i)
  Protected normalGuid$ = PreferredNormalPowerPlanGuid()
  If normalGuid$ = ""
    ProcedureReturn fallback
  EndIf
  ProcedureReturn ReadSchemeValue(normalGuid$, acMode, subgroup$, setting$, fallback)
EndProcedure

Procedure.i CopyNormalSchemeValue(schemeGuid$, acMode.i, subgroup$, setting$, fallback.i)
  Protected value.i
  If schemeGuid$ = ""
    ProcedureReturn #False
  EndIf
  value = ReadNormalSchemeValue(acMode, subgroup$, setting$, fallback)
  TrySetSchemeValue(schemeGuid$, acMode, subgroup$, setting$, value)
  ProcedureReturn #True
EndProcedure

Procedure.i FollowWindowsBatteryAction(schemeGuid$, setting$, fallbackAction.i)
  Protected action.i
  If schemeGuid$ = ""
    ProcedureReturn #False
  EndIf
  action = ReadNormalSchemeValue(#False, "SUB_BATTERY", setting$, fallbackAction)
  action = ClampInt(action, #BatteryActionDoNothing, #BatteryActionShutdown)
  TrySetSchemeValue(schemeGuid$, #False, "SUB_BATTERY", setting$, action)
  ProcedureReturn #True
EndProcedure

; Some processor settings are not available on every CPU/firmware combination.
; Optional writes intentionally ignore the result.
Procedure TrySetSchemeValue(schemeGuid$, acMode.i, subgroup$, setting$, value.i)
  SetSchemeValue(schemeGuid$, acMode, subgroup$, setting$, value)
EndProcedure

; Windows exposes several generation-specific maximum-frequency aliases.
Procedure SetFrequencyCaps(schemeGuid$, acMode.i, mhz.i)
  TrySetSchemeValue(schemeGuid$, acMode, "SUB_PROCESSOR", "PROCFREQMAX", mhz)
  TrySetSchemeValue(schemeGuid$, acMode, "SUB_PROCESSOR", "PROCFREQMAX1", mhz)
  TrySetSchemeValue(schemeGuid$, acMode, "SUB_PROCESSOR", "PROCFREQMAX2", mhz)
EndProcedure

; Windows low/reserve/critical battery settings are controlled on PowerPilot's
; managed plans. They stay separate from PowerPilot's estimate-only Empty at.
; Only DC values are written because these thresholds matter while the device is
; on battery. "Follow Windows levels" copies low/reserve/critical levels and
; flags from the saved normal Windows plan. The user can also choose "Follow
; Windows" for low/critical actions, which copies the normal plan's action
; instead of forcing PowerPilot's own action choice. When levels are managed
; directly, they are kept ordered so Windows accepts the plan values.
; Reserve uses the raw Windows GUID because the short BATLEVELRESERVE alias is
; not available on every system. If Windows protects that write for the current
; user, the installer or an elevated refresh can apply it later.
Procedure.i ConfigureBatterySleepFloor(schemeGuid$)
  Protected floor.i = ClampInt(gSettings\BatteryCriticalPercent, 1, 99)
  Protected lowWarning.i = ClampInt(gSettings\BatteryLowWarningPercent, floor + 1, 100)
  Protected reserve.i = ClampInt(gSettings\BatteryReservePercent, floor, 100)
  Protected lowAction.i = ClampBatteryAction(gSettings\BatteryLowAction)
  Protected criticalAction.i = ClampBatteryAction(gSettings\BatteryCriticalAction)
  If schemeGuid$ = ""
    ProcedureReturn #False
  EndIf
  If gSettings\BatteryFollowWindowsLevels
    CopyNormalSchemeValue(schemeGuid$, #False, "SUB_BATTERY", "BATFLAGSLOW", 1)
    CopyNormalSchemeValue(schemeGuid$, #False, "SUB_BATTERY", "BATLEVELLOW", lowWarning)
  Else
    TrySetSchemeValue(schemeGuid$, #False, "SUB_BATTERY", "BATFLAGSLOW", 1)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_BATTERY", "BATLEVELLOW", lowWarning)
  EndIf
  If lowAction = #BatteryActionFollowWindows
    FollowWindowsBatteryAction(schemeGuid$, "BATACTIONLOW", #BatteryActionDoNothing)
  Else
    TrySetSchemeValue(schemeGuid$, #False, "SUB_BATTERY", "BATACTIONLOW", lowAction)
  EndIf
  If gSettings\BatteryFollowWindowsLevels
    CopyNormalSchemeValue(schemeGuid$, #False, "SUB_BATTERY", "BATFLAGSCRIT", 1)
  Else
    TrySetSchemeValue(schemeGuid$, #False, "SUB_BATTERY", "BATFLAGSCRIT", 1)
  EndIf
  If criticalAction = #BatteryActionFollowWindows
    FollowWindowsBatteryAction(schemeGuid$, "BATACTIONCRIT", #BatteryActionSleep)
  Else
    TrySetSchemeValue(schemeGuid$, #False, "SUB_BATTERY", "BATACTIONCRIT", criticalAction)
  EndIf
  If gSettings\BatteryFollowWindowsLevels
    CopyNormalSchemeValue(schemeGuid$, #False, "SUB_BATTERY", "BATLEVELCRIT", floor)
    reserve = ReadNormalSchemeValue(#False, "SUB_BATTERY", #BatteryReserveLevelSetting$, reserve)
  Else
    TrySetSchemeValue(schemeGuid$, #False, "SUB_BATTERY", "BATLEVELCRIT", floor)
  EndIf
  If SetSchemeValue(schemeGuid$, #False, "SUB_BATTERY", #BatteryReserveLevelSetting$, reserve) <> 0
    LogAction("Reserve battery level needs elevated Windows permission; installer can apply it.")
  EndIf
  ProcedureReturn #True
EndProcedure

; Windows Energy Saver is a hidden power setting. Threshold 100 alone can make
; Settings show "turns on at 100%" while the always-use policy stays off, so
; PowerPilot writes both the threshold and policy values for its plans.
; Follow Windows copies the saved normal Windows plan values. In controlled
; mode the Battery plan uses policy=aggressive and threshold=100; Maximum and
; Balanced use a zero DC threshold so they do not unexpectedly force Energy
; Saver. In automatic mode all plans use the configured threshold.
Procedure.i ConfigureEnergySaverPolicy(planName$, schemeGuid$)
  Protected acThreshold.i = 0
  Protected dcThreshold.i = ClampInt(gSettings\EnergySaverThreshold, 0, 100)
  Protected acPolicy.i = #EnergySaverPolicyUser
  Protected dcPolicy.i = #EnergySaverPolicyUser
  Protected brightness.i = ClampInt(gSettings\EnergySaverBrightness, 0, 100)
  If schemeGuid$ = ""
    ProcedureReturn #False
  EndIf
  If gSettings\EnergySaverMode = #EnergySaverFollowWindows
    CopyNormalSchemeValue(schemeGuid$, #True, #EnergySaverSubgroup$, #EnergySaverPolicySetting$, #EnergySaverPolicyUser)
    CopyNormalSchemeValue(schemeGuid$, #False, #EnergySaverSubgroup$, #EnergySaverPolicySetting$, #EnergySaverPolicyUser)
    CopyNormalSchemeValue(schemeGuid$, #True, #EnergySaverSubgroup$, #EnergySaverThresholdSetting$, 0)
    CopyNormalSchemeValue(schemeGuid$, #False, #EnergySaverSubgroup$, #EnergySaverThresholdSetting$, #EnergySaverWindowsThreshold)
    CopyNormalSchemeValue(schemeGuid$, #True, #EnergySaverSubgroup$, #EnergySaverBrightnessSetting$, brightness)
    CopyNormalSchemeValue(schemeGuid$, #False, #EnergySaverSubgroup$, #EnergySaverBrightnessSetting$, brightness)
    ProcedureReturn #True
  EndIf
  If gSettings\EnergySaverMode = #EnergySaverPowerPilotControlled
    If planName$ = #PlanBattery$
      acThreshold = 100
      dcThreshold = 100
      acPolicy = #EnergySaverPolicyAggressive
      dcPolicy = #EnergySaverPolicyAggressive
    Else
      dcThreshold = 0
    EndIf
  EndIf
  TrySetSchemeValue(schemeGuid$, #True, #EnergySaverSubgroup$, #EnergySaverPolicySetting$, acPolicy)
  TrySetSchemeValue(schemeGuid$, #False, #EnergySaverSubgroup$, #EnergySaverPolicySetting$, dcPolicy)
  TrySetSchemeValue(schemeGuid$, #True, #EnergySaverSubgroup$, #EnergySaverThresholdSetting$, acThreshold)
  TrySetSchemeValue(schemeGuid$, #False, #EnergySaverSubgroup$, #EnergySaverThresholdSetting$, dcThreshold)
  If gSettings\EnergySaverBrightnessEnabled
    TrySetSchemeValue(schemeGuid$, #True, #EnergySaverSubgroup$, #EnergySaverBrightnessSetting$, brightness)
    TrySetSchemeValue(schemeGuid$, #False, #EnergySaverSubgroup$, #EnergySaverBrightnessSetting$, brightness)
  EndIf
  ProcedureReturn #True
EndProcedure

; Apply the non-processor Windows platform-saving knobs.
; These are intentionally profile-level choices:
; - All plans keep the Balanced personality so they remain valid on Modern
;   Standby systems, where Windows allows only Balanced-derived schemes.
; - Maximum avoids device/GPU idle bias.
; - Balanced uses low-power GPU only on DC.
; - Battery intentionally crawls on DC to cut spikes during ordinary battery
;   use, while staying Balanced-derived for Modern Standby compatibility. It
;   keeps PowerPilot's DC hibernate floor to avoid long idle battery loss.
; The values complement the visible processor controls without adding more UI.
Procedure.i ConfigurePlatformPowerPolicy(planName$, schemeGuid$)
  If schemeGuid$ = ""
    ProcedureReturn #False
  EndIf

  Select planName$
    Case #PlanFull$
      TrySetSchemeValue(schemeGuid$, #True, #NoSubgroup$, #PowerPlanPersonalitySetting$, #PowerPlanPersonalityBalanced)
      TrySetSchemeValue(schemeGuid$, #False, #NoSubgroup$, #PowerPlanPersonalitySetting$, #PowerPlanPersonalityBalanced)
      TrySetSchemeValue(schemeGuid$, #True, #NoSubgroup$, #DeviceIdleSetting$, #DeviceIdlePerformance)
      TrySetSchemeValue(schemeGuid$, #False, #NoSubgroup$, #DeviceIdleSetting$, #DeviceIdlePerformance)
      TrySetSchemeValue(schemeGuid$, #True, #GraphicsSubgroup$, #GpuPreferencePolicySetting$, #GpuPreferenceDefault)
      TrySetSchemeValue(schemeGuid$, #False, #GraphicsSubgroup$, #GpuPreferencePolicySetting$, #GpuPreferenceDefault)
      TrySetSchemeValue(schemeGuid$, #True, #PciExpressSubgroup$, #PciExpressLinkStateSetting$, #PciExpressLinkOff)
      TrySetSchemeValue(schemeGuid$, #False, #PciExpressSubgroup$, #PciExpressLinkStateSetting$, #PciExpressLinkModerate)

    Case #PlanBalanced$
      TrySetSchemeValue(schemeGuid$, #True, #NoSubgroup$, #PowerPlanPersonalitySetting$, #PowerPlanPersonalityBalanced)
      TrySetSchemeValue(schemeGuid$, #False, #NoSubgroup$, #PowerPlanPersonalitySetting$, #PowerPlanPersonalityBalanced)
      TrySetSchemeValue(schemeGuid$, #True, #NoSubgroup$, #DeviceIdleSetting$, #DeviceIdlePerformance)
      TrySetSchemeValue(schemeGuid$, #False, #NoSubgroup$, #DeviceIdleSetting$, #DeviceIdlePowerSavings)
      TrySetSchemeValue(schemeGuid$, #True, #GraphicsSubgroup$, #GpuPreferencePolicySetting$, #GpuPreferenceDefault)
      TrySetSchemeValue(schemeGuid$, #False, #GraphicsSubgroup$, #GpuPreferencePolicySetting$, #GpuPreferenceLowPower)
      TrySetSchemeValue(schemeGuid$, #True, #PciExpressSubgroup$, #PciExpressLinkStateSetting$, #PciExpressLinkModerate)
      TrySetSchemeValue(schemeGuid$, #False, #PciExpressSubgroup$, #PciExpressLinkStateSetting$, #PciExpressLinkMaximum)

    Case #PlanBattery$
      TrySetSchemeValue(schemeGuid$, #True, #NoSubgroup$, #PowerPlanPersonalitySetting$, #PowerPlanPersonalityBalanced)
      TrySetSchemeValue(schemeGuid$, #False, #NoSubgroup$, #PowerPlanPersonalitySetting$, #PowerPlanPersonalityBalanced)
      TrySetSchemeValue(schemeGuid$, #True, #NoSubgroup$, #DeviceIdleSetting$, #DeviceIdlePowerSavings)
      TrySetSchemeValue(schemeGuid$, #False, #NoSubgroup$, #DeviceIdleSetting$, #DeviceIdlePowerSavings)
      TrySetSchemeValue(schemeGuid$, #True, #NoSubgroup$, #DisconnectedStandbyModeSetting$, #DisconnectedStandbyNormal)
      TrySetSchemeValue(schemeGuid$, #False, #NoSubgroup$, #DisconnectedStandbyModeSetting$, #DisconnectedStandbyNormal)
      TrySetSchemeValue(schemeGuid$, #True, #NoSubgroup$, #ConnectivityStandbySetting$, #StandbyNetworkingEnabled)
      TrySetSchemeValue(schemeGuid$, #False, #NoSubgroup$, #ConnectivityStandbySetting$, #StandbyNetworkingManaged)
      TrySetSchemeValue(schemeGuid$, #True, #GraphicsSubgroup$, #GpuPreferencePolicySetting$, #GpuPreferenceDefault)
      TrySetSchemeValue(schemeGuid$, #False, #GraphicsSubgroup$, #GpuPreferencePolicySetting$, #GpuPreferenceLowPower)
      TrySetSchemeValue(schemeGuid$, #True, #PciExpressSubgroup$, #PciExpressLinkStateSetting$, #PciExpressLinkMaximum)
      TrySetSchemeValue(schemeGuid$, #False, #PciExpressSubgroup$, #PciExpressLinkStateSetting$, #PciExpressLinkMaximum)
      TrySetSchemeValue(schemeGuid$, #True, #DiskSubgroup$, #DiskIdleSetting$, #BatteryPlanDiskSeconds)
      TrySetSchemeValue(schemeGuid$, #False, #DiskSubgroup$, #DiskIdleSetting$, #BatteryPlanDiskSeconds)
      If Not gBlankScreen
        TrySetSchemeValue(schemeGuid$, #True, #DisplaySubgroup$, #DisplayIdleSetting$, #BatteryPlanDisplayAcSeconds)
        TrySetSchemeValue(schemeGuid$, #False, #DisplaySubgroup$, #DisplayIdleSetting$, #BatteryPlanDisplayDcSeconds)
      EndIf
      TrySetSchemeValue(schemeGuid$, #True, #SleepSubgroup$, #SleepIdleSetting$, #BatteryPlanSleepAcSeconds)
      TrySetSchemeValue(schemeGuid$, #False, #SleepSubgroup$, #SleepIdleSetting$, #BatteryPlanSleepDcSeconds)
      TrySetSchemeValue(schemeGuid$, #True, #SleepSubgroup$, #HibernateIdleSetting$, 0)
      TrySetSchemeValue(schemeGuid$, #False, #SleepSubgroup$, #HibernateIdleSetting$, #BatteryPlanHibernateDcSeconds)
      TrySetSchemeValue(schemeGuid$, #True, #SleepSubgroup$, #WakeTimersSetting$, #WakeTimersEnabled)
      TrySetSchemeValue(schemeGuid$, #False, #SleepSubgroup$, #WakeTimersSetting$, #WakeTimersDisabled)
  EndSelect

  ProcedureReturn #True
EndProcedure

; Apply all PowerPilot-owned processor settings to one Windows scheme. The
; visible plan editor controls the headline values; this routine also sets
; hidden ramp, boost-policy, cooling, and parking values for consistency.
Procedure.i ConfigureScheme(*plan.PlanDefinition, schemeGuid$)
  Protected acMinState.i = 5
  Protected dcMinState.i = 5
  Protected acCoreParkingMin.i = 100
  Protected dcCoreParkingMin.i = 25
  Protected acCoreParkingMin1.i = 100
  Protected dcCoreParkingMin1.i = 25
  Protected acCoreParkingMin2.i = 100
  Protected dcCoreParkingMin2.i = 25

  If schemeGuid$ = ""
    ProcedureReturn #False
  EndIf

  ; Core parking differs by profile. Battery parks conservatively instead of
  ; forcing every core parked; Maximum keeps cores awake for responsiveness.
  If *plan\Name = #PlanBattery$
    acCoreParkingMin = #BatteryPlanCrawlCoreParkingMin
    dcCoreParkingMin = #BatteryPlanCrawlCoreParkingMin
    acCoreParkingMin1 = #BatteryPlanCrawlClassCoreParkingMin
    dcCoreParkingMin1 = #BatteryPlanCrawlClassCoreParkingMin
    acCoreParkingMin2 = #BatteryPlanCrawlClassCoreParkingMin
    dcCoreParkingMin2 = #BatteryPlanCrawlClassCoreParkingMin
  ElseIf *plan\Name = #PlanBalanced$
    acCoreParkingMin1 = 0
    dcCoreParkingMin1 = 0
    acCoreParkingMin2 = 0
    dcCoreParkingMin2 = 0
  ElseIf *plan\Name = #PlanFull$
    acMinState = 20
    dcMinState = 10
    dcCoreParkingMin = 100
    dcCoreParkingMin1 = 100
    dcCoreParkingMin2 = 100
  EndIf

  ; AC values.
  SetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFEPP", *plan\AcEpp)
  TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFEPP1", *plan\AcEpp)
  TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFEPP2", *plan\AcEpp)
  SetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFBOOSTMODE", *plan\AcBoostMode)
  SetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PROCTHROTTLEMAX", *plan\AcMaxState)
  TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PROCTHROTTLEMAX1", *plan\AcMaxState)
  TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PROCTHROTTLEMAX2", *plan\AcMaxState)
  TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PROCTHROTTLEMIN", acMinState)
  TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PROCTHROTTLEMIN1", acMinState)
  TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PROCTHROTTLEMIN2", acMinState)
  TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "CPMINCORES", acCoreParkingMin)
  TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "CPMINCORES1", acCoreParkingMin1)
  TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "CPMINCORES2", acCoreParkingMin2)
  SetFrequencyCaps(schemeGuid$, #True, *plan\AcFreqMHz)
  SetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "SYSCOOLPOL", *plan\AcCooling)

  ; DC values.
  SetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFEPP", *plan\DcEpp)
  TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFEPP1", *plan\DcEpp)
  TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFEPP2", *plan\DcEpp)
  SetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFBOOSTMODE", *plan\DcBoostMode)
  SetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PROCTHROTTLEMAX", *plan\DcMaxState)
  TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PROCTHROTTLEMAX1", *plan\DcMaxState)
  TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PROCTHROTTLEMAX2", *plan\DcMaxState)
  TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PROCTHROTTLEMIN", dcMinState)
  TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PROCTHROTTLEMIN1", dcMinState)
  TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PROCTHROTTLEMIN2", dcMinState)
  TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "CPMINCORES", dcCoreParkingMin)
  TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "CPMINCORES1", dcCoreParkingMin1)
  TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "CPMINCORES2", dcCoreParkingMin2)
  SetFrequencyCaps(schemeGuid$, #False, *plan\DcFreqMHz)
  SetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "SYSCOOLPOL", *plan\DcCooling)
  ConfigureBatterySleepFloor(schemeGuid$)
  ConfigureEnergySaverPolicy(*plan\Name, schemeGuid$)
  ConfigurePlatformPowerPolicy(*plan\Name, schemeGuid$)
  If gBlankScreen And ApplyBlankScreenTimers(schemeGuid$, #True) = #False
    ProcedureReturn #False
  EndIf

  ; Profile-specific hidden boost/ramp tuning. These calls are optional because
  ; many firmware packages hide or omit some aliases.
  If *plan\Name = #PlanBattery$
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "IDLEDISABLE", 0)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "IDLEDISABLE", 0)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFBOOSTPOL", 0)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFBOOSTPOL", 0)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFINCTHRESHOLD", #BatteryPlanCrawlIncreaseThreshold)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFINCTHRESHOLD", #BatteryPlanCrawlIncreaseThreshold)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFINCTHRESHOLD1", #BatteryPlanCrawlIncreaseThreshold)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFINCTHRESHOLD1", #BatteryPlanCrawlIncreaseThreshold)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFDECTHRESHOLD", #BatteryPlanCrawlDecreaseThreshold)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFDECTHRESHOLD", #BatteryPlanCrawlDecreaseThreshold)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFDECTHRESHOLD1", #BatteryPlanCrawlDecreaseThreshold)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFDECTHRESHOLD1", #BatteryPlanCrawlDecreaseThreshold)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFINCTIME", #BatteryPlanCrawlIncreaseTime)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFINCTIME", #BatteryPlanCrawlIncreaseTime)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFINCTIME1", #BatteryPlanCrawlIncreaseTime)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFINCTIME1", #BatteryPlanCrawlIncreaseTime)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFDECTIME", #BatteryPlanCrawlDecreaseTime)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFDECTIME", #BatteryPlanCrawlDecreaseTime)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFDECTIME1", #BatteryPlanCrawlDecreaseTime)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFDECTIME1", #BatteryPlanCrawlDecreaseTime)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "LATENCYHINTEPP", 100)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "LATENCYHINTEPP", 100)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "LATENCYHINTEPP1", 100)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "LATENCYHINTEPP1", 100)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "LATENCYHINTEPP2", 100)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "LATENCYHINTEPP2", 100)
  ElseIf *plan\Name = #PlanBalanced$
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "IDLEDISABLE", 0)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "IDLEDISABLE", 0)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFBOOSTPOL", 60)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFBOOSTPOL", 40)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFBOOSTPOL1", 60)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFBOOSTPOL1", 40)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFINCTHRESHOLD", 30)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFINCTHRESHOLD", 90)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFINCTHRESHOLD1", 30)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFINCTHRESHOLD1", 90)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFDECTHRESHOLD", 10)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFDECTHRESHOLD", 30)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFDECTHRESHOLD1", 10)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFDECTHRESHOLD1", 30)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFINCTIME", 1)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFINCTIME", 1)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFINCTIME1", 1)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFINCTIME1", 1)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFDECTIME", 1)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFDECTIME", 1)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFDECTIME1", 1)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFDECTIME1", 1)
  ElseIf *plan\Name = #PlanFull$
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "IDLEDISABLE", 0)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "IDLEDISABLE", 0)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFBOOSTPOL", 100)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFBOOSTPOL", 80)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFBOOSTPOL1", 100)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFBOOSTPOL1", 80)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFINCTHRESHOLD", 10)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFINCTHRESHOLD", 20)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFINCTHRESHOLD1", 10)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFINCTHRESHOLD1", 20)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFDECTHRESHOLD", 5)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFDECTHRESHOLD", 10)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFDECTHRESHOLD1", 5)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFDECTHRESHOLD1", 10)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFINCTIME", 1)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFINCTIME", 1)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFINCTIME1", 1)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFINCTIME1", 1)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFDECTIME", 3)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFDECTIME", 2)
    TrySetSchemeValue(schemeGuid$, #True, "SUB_PROCESSOR", "PERFDECTIME1", 3)
    TrySetSchemeValue(schemeGuid$, #False, "SUB_PROCESSOR", "PERFDECTIME1", 2)
  EndIf

  ProcedureReturn #True
EndProcedure

; Duplicate the selected base Windows plan, then rename it into a PowerPilot
; fixed plan. This preserves OEM hidden defaults where possible.
Procedure.s DuplicateBaseScheme(baseGuid$, planName$, description$)
  Protected output$
  Protected newGuid$
  If baseGuid$ = ""
    baseGuid$ = "SCHEME_BALANCED"
  EndIf
  output$ = RunPowerCfgCapture("/DUPLICATESCHEME " + baseGuid$)
  newGuid$ = FindGuidInText(output$)
  If newGuid$ <> ""
    If LCase(newGuid$) = LCase(baseGuid$) Or FindMapElement(gSchemeNameByGuid(), LCase(newGuid$))
      ProcedureReturn ""
    EndIf
    InvalidateSchemeCache()
    If RunPowerCfg("/CHANGENAME " + newGuid$ + " " + QuoteArgument(planName$) + " " + QuoteArgument(description$)) <> 0
      ProcedureReturn ""
    EndIf
  EndIf
  ProcedureReturn newGuid$
EndProcedure

; Create a missing plan or refresh an existing fixed plan in place.
Procedure.i EnsurePlanInstalled(index.i, baseGuid$)
  Protected guid$ = GetSchemeGuidByName(gPlans(index)\Name)
  If guid$ = ""
    guid$ = DuplicateBaseScheme(baseGuid$, gPlans(index)\Name, gPlans(index)\Description)
  EndIf
  If guid$ = ""
    ProcedureReturn #False
  EndIf
  ProcedureReturn ConfigureScheme(@gPlans(index), guid$)
EndProcedure

; Delete only PowerPilot-owned and old prototype-owned plans.
Procedure.i DeleteManagedPlanCopies()
  Protected activeGuid$, ok.i = #True
  RefreshSchemeCache()
  activeGuid$ = LCase(GetActiveSchemeGuid())
  If Not FindMapElement(gSchemeNameByGuid(), activeGuid$) Or IsManagedPlanName(gSchemeNameByGuid())
    ProcedureReturn #False
  EndIf
  ForEach gSchemeNameByGuid()
    If IsManagedPlanName(gSchemeNameByGuid())
      If RunPowerCfg("/DELETE " + MapKey(gSchemeNameByGuid())) <> 0 : ok = #False : EndIf
    EndIf
  Next
  InvalidateSchemeCache()
  ProcedureReturn ok
EndProcedure

; Create or refresh the three fixed plans from a chosen base. During force
; rebase, switch away from any managed plan before deleting old copies.
Procedure.i CreateManagedPlansFromBase(baseGuid$, forceRebase.i = #False)
  Protected baseName$ = GetSchemeNameByGuid(baseGuid$, #True)
  Protected activeGuid$
  Protected activeName$
  Protected i.i

  If baseGuid$ = "" Or IsManagedPlanName(baseName$)
    baseGuid$ = "SCHEME_BALANCED"
  EndIf

  If forceRebase
    activeGuid$ = GetActiveSchemeGuid()
    activeName$ = GetSchemeNameByGuid(activeGuid$, #True)
    If activeGuid$ = "" Or activeName$ = "" : ProcedureReturn #False : EndIf
    If IsManagedPlanName(activeName$)
      If Not ActivateVerifiedScheme(baseGuid$) : ProcedureReturn #False : EndIf
      gCachedActiveGuid$ = ""
      gCachedActiveName$ = ""
      gLastObservedActiveGuid$ = ""
    EndIf
    If Not DeleteManagedPlanCopies() : ProcedureReturn #False : EndIf
  EndIf

  For i = 0 To 2
    If EnsurePlanInstalled(i, baseGuid$) = #False
      LogAction("Failed to create or refresh " + gPlans(i)\Name + ".")
      ProcedureReturn #False
    EndIf
  Next
  RefreshSchemeCache()
  LogAction("PowerPilot plans refreshed from the selected Windows plan.")
  ProcedureReturn #True
EndProcedure

Procedure.i CreateManagedPlans()
  ProcedureReturn CreateManagedPlansFromBase(GetActiveSchemeGuid(), #True)
EndProcedure

; Fast installer/update check: if all three plans exist, avoid recreating them.
Procedure.i ManagedPlansInstalled()
  Protected i.i
  RefreshSchemeCache()
  For i = 0 To 2
    If GetSchemeGuidByName(gPlans(i)\Name) = ""
      ProcedureReturn #False
    EndIf
  Next
  ProcedureReturn #True
EndProcedure

; Re-select the active PowerPilot plan after bulk writes. Most powercfg values
; take effect immediately, but reactivating the current scheme nudges Windows to
; reload the whole policy set and clears PowerPilot's cached active-plan state.
Procedure ReactivateActiveManagedPlanIfNeeded()
  Protected activeGuid$ = GetActiveSchemeGuid()
  Protected activeName$ = GetSchemeNameByGuid(activeGuid$, #True)
  If IsManagedPlanName(activeName$)
    SetActiveSchemeByGuid(activeGuid$)
    gCachedActiveGuid$ = ""
    gCachedActiveName$ = ""
    gLastObservedActiveGuid$ = ""
  EndIf
EndProcedure

; Reapply the full current plan definition to all existing managed plans. This
; is used by installer/update repair so new hidden settings reach already
; installed plans without forcing a destructive rebase or changing GUIDs.
Procedure.i ApplyFullPlanSettingsToManagedPlans()
  Protected i.i
  Protected guid$
  Protected changed.i
  RefreshSchemeCache()
  For i = 0 To 2
    guid$ = GetSchemeGuidByName(gPlans(i)\Name)
    If guid$ = ""
      ProcedureReturn 0
    EndIf
    If ConfigureScheme(@gPlans(i), guid$)
      changed + 1
    EndIf
  Next
  If changed > 0
    ReactivateActiveManagedPlanIfNeeded()
  EndIf
  ProcedureReturn changed
EndProcedure

; Reapply only the Windows battery sleep floor to existing managed plans. This
; keeps Min percent changes quick while avoiding a full processor-plan rewrite.
Procedure.i ApplyBatterySleepFloorToManagedPlans()
  Protected i.i
  Protected guid$
  Protected changed.i
  For i = 0 To 2
    guid$ = GetSchemeGuidByName(gPlans(i)\Name)
    If guid$ <> ""
      If ConfigureBatterySleepFloor(guid$)
        changed + 1
      EndIf
    EndIf
  Next
  ProcedureReturn changed
EndProcedure

; Reapply only Windows Energy Saver settings to existing managed plans when the
; Plans tab Energy Saver mode changes.
Procedure.i ApplyEnergySaverPolicyToManagedPlans()
  Protected i.i
  Protected guid$
  Protected changed.i
  For i = 0 To 2
    guid$ = GetSchemeGuidByName(gPlans(i)\Name)
    If guid$ <> ""
      If ConfigureEnergySaverPolicy(gPlans(i)\Name, guid$)
        changed + 1
      EndIf
    EndIf
  Next
  If changed > 0
    ReactivateActiveManagedPlanIfNeeded()
  EndIf
  ProcedureReturn changed
EndProcedure

Procedure RememberNormalPowerPlan(schemeGuid$, schemeName$)
  If schemeGuid$ = ""
    ProcedureReturn
  EndIf
  If schemeName$ = ""
    schemeName$ = GetSchemeNameByGuid(schemeGuid$, #True)
  EndIf
  If schemeName$ = "" Or IsManagedPlanName(schemeName$)
    ProcedureReturn
  EndIf
  schemeGuid$ = LCase(schemeGuid$)
  If LCase(gSettings\NormalPlanGuid) <> schemeGuid$ Or gSettings\NormalPlanName <> schemeName$
    gSettings\NormalPlanGuid = schemeGuid$
    gSettings\NormalPlanName = schemeName$
    SaveSettings()
    RefreshBatterySaverSummary()
  EndIf
EndProcedure

Procedure.s PreferredNormalPowerPlanGuid()
  Protected guid$ = LCase(gSettings\NormalPlanGuid)
  Protected name$
  If guid$ <> ""
    name$ = GetSchemeNameByGuid(guid$)
    If name$ <> "" And IsManagedPlanName(name$) = #False
      ProcedureReturn guid$
    EndIf
  EndIf
  If gSettings\NormalPlanName <> ""
    guid$ = GetSchemeGuidByName(gSettings\NormalPlanName)
    If guid$ <> ""
      name$ = GetSchemeNameByGuid(guid$)
      If name$ <> "" And IsManagedPlanName(name$) = #False
        ProcedureReturn guid$
      EndIf
    EndIf
  EndIf
  ProcedureReturn "SCHEME_BALANCED"
EndProcedure

Procedure.i RestoreNormalPowerPlanForExit()
  Protected activeGuid$ = GetActiveSchemeGuid()
  Protected activeName$ = GetSchemeNameByGuid(activeGuid$, #True)
  Protected normalGuid$
  If gSettings\RestoreNormalPlanOnExit = #False
    ProcedureReturn #False
  EndIf
  If IsManagedPlanName(activeName$) = #False
    ProcedureReturn #False
  EndIf
  normalGuid$ = PreferredNormalPowerPlanGuid()
  If normalGuid$ <> "" And ActivateVerifiedScheme(normalGuid$)
    gCachedActiveGuid$ = ""
    gCachedActiveName$ = ""
    gLastObservedActiveGuid$ = ""
    LogAction("Normal Windows power plan restored.")
    ProcedureReturn #True
  EndIf
  ProcedureReturn #False
EndProcedure

Procedure.i RestoreNormalPowerPlanForStandardFollow()
  Protected activeGuid$ = GetActiveSchemeGuid()
  Protected activeName$ = GetSchemeNameByGuid(activeGuid$, #True)
  Protected normalGuid$
  If activeGuid$ = "" Or activeName$ = "" : ProcedureReturn #False : EndIf
  If Not IsManagedPlanName(activeName$)
    RememberNormalPowerPlan(activeGuid$, activeName$)
    ProcedureReturn #True
  EndIf
  normalGuid$ = PreferredNormalPowerPlanGuid()
  If normalGuid$ <> "" And ActivateVerifiedScheme(normalGuid$)
    gCachedActiveGuid$ = ""
    gCachedActiveName$ = ""
    gLastObservedActiveGuid$ = ""
    LogAction("Standard Windows plan follow enabled.")
    ProcedureReturn #True
  EndIf
  LogAction("Could not switch back to a standard Windows plan.")
  ProcedureReturn #False
EndProcedure

; Installer entry point. Persist the user's startup preference. When PowerPilot
; plan use is enabled, create missing managed plans and refresh their policy.
; The installer owns the actual Windows startup registration.
Procedure.i InstallRefresh()
  gSettings\AutoStartWithApp = #True
  SaveSettings()
  If gSettings\UsePowerPilotPlans = #False
    ProcedureReturn RestoreNormalPowerPlanForStandardFollow()
  EndIf
  If ManagedPlansInstalled() = #False
    ProcedureReturn CreateManagedPlansFromBase(GetActiveSchemeGuid(), #False)
  EndIf
  If ApplyFullPlanSettingsToManagedPlans() = 3
    ProcedureReturn #True
  EndIf
  ProcedureReturn #False
EndProcedure

; Runs plan-follow changes outside the interactive window. The GUI launches this
; as a hidden helper so the main event loop, resizing, and spinner animation stay
; responsive while powercfg applies the plan changes.
Procedure.i ApplyPlanFollowSettingOnce()
  Protected i.i, baseGuid$, baseName$
  If gSettings\UsePowerPilotPlans = #False
    ProcedureReturn RestoreNormalPowerPlanForStandardFollow()
  EndIf
  If ManagedPlansInstalled() = #False
    If Not gSchemeCacheValid : ProcedureReturn #False : EndIf
    baseGuid$ = GetActiveSchemeGuid()
    baseName$ = GetSchemeNameByGuid(baseGuid$)
    If baseName$ = "" : ProcedureReturn #False : EndIf
    If IsManagedPlanName(baseName$)
      baseGuid$ = PreferredNormalPowerPlanGuid()
    Else
      RememberNormalPowerPlan(baseGuid$, baseName$)
    EndIf
    For i = 0 To 2
      If GetSchemeGuidByName(gPlans(i)\Name) = "" And Not EnsurePlanInstalled(i, baseGuid$)
        ProcedureReturn #False
      EndIf
    Next
  EndIf
  ; Interactive plan-follow toggles should be quick. Full managed-plan refresh
  ; is handled by install, hidden startup, and settings save paths; the toggle
  ; only needs the plans to exist, then activates the current Windows-mode match.
  ProcedureReturn ApplyWindowsPowerFollow(#True)
EndProcedure

; Hidden app launches are used after install and from the Windows startup entry.
; Reapply saved PowerPilot settings there so plan values, battery floors,
; Energy Saver policy, and hidden platform tuning are current when PowerPilot
; plan use is enabled.
Procedure.i ApplyHiddenStartupSettings()
  If gSettings\UsePowerPilotPlans = #False
    ProcedureReturn RestoreNormalPowerPlanForStandardFollow()
  EndIf
  If ManagedPlansInstalled() = #False
    ProcedureReturn CreateManagedPlansFromBase(GetActiveSchemeGuid(), #False)
  EndIf
  ProcedureReturn Bool(ApplyFullPlanSettingsToManagedPlans() = 3)
EndProcedure

; Switch away from managed plans and verify the actual target before cleanup.
Procedure.i CleanupManagedPlans()
  Protected activeGuid$ = GetActiveSchemeGuid()
  Protected active$ = GetSchemeNameByGuid(activeGuid$, #True)
  If activeGuid$ = "" Or active$ = "" : ProcedureReturn #False : EndIf
  If IsManagedPlanName(active$)
    If Not ActivateVerifiedScheme(PreferredNormalPowerPlanGuid()) : ProcedureReturn #False : EndIf
    gCachedActiveGuid$ = ""
    gCachedActiveName$ = ""
  EndIf
  If Not DeleteManagedPlanCopies() : ProcedureReturn #False : EndIf
  LogAction("Managed PowerPilot and legacy Codex plans removed.")
  ProcedureReturn #True
EndProcedure

; Activate a fixed PowerPilot plan, recreating missing managed plans if needed.
Procedure.i ActivatePlanByName(planName$)
  Protected guid$ = GetSchemeGuidByName(planName$)
  Protected index.i
  If guid$ = ""
    index = PlanIndexByName(planName$)
    If index < 0 Or Not gSchemeCacheValid : ProcedureReturn #False : EndIf
    If Not EnsurePlanInstalled(index, PreferredNormalPowerPlanGuid()) : ProcedureReturn #False : EndIf
    guid$ = GetSchemeGuidByName(planName$)
  EndIf
  If guid$ = ""
    LogAction("Plan is not installed: " + planName$)
    ProcedureReturn #False
  EndIf
  If ActivateVerifiedScheme(guid$)
    gSettings\LastPlan = NormalizePlanName(planName$)
    SaveSettings()
    gCachedActiveGuid$ = ""
    gCachedActiveName$ = ""
    LogAction(planName$ + " activated.")
    ProcedureReturn #True
  EndIf
  LogAction("Failed to activate " + planName$ + ".")
  ProcedureReturn #False
EndProcedure

; UI helpers. PureBasic gadgets are plain child windows, so View scaling is
; handled by remembering each gadget's base rectangle and applying one scale
; factor to the child HWNDs. That keeps the source layout readable in base
; coordinates while still allowing the user to resize the whole app.
