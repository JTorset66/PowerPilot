; The restore file is local to this Windows account. It deliberately stays
; outside exported settings and survives tray exits and installer refreshes.
#BlankVideoGroup$ = "7516b95f-f776-4464-8c53-06167f40cc99"
#BlankIdleTimer$  = "3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e"
#BlankLockTimer$  = "8ec4b3a5-6868-48c2-be75-4f3044be88a7"
#BlankNotify = #SPIF_UPDATEINIFILE | $02 ; SPIF_SENDCHANGE

Procedure.s BlankScreenFile()
  ProcedureReturn SettingsDirectory() + "\blank-screen.ini"
EndProcedure

Procedure.s BlankScreenValue(section$, key$)
  Protected value$ = Space(4096)
  GetPrivateProfileString_(section$, key$, "", @value$, Len(value$), BlankScreenFile())
  ProcedureReturn PeekS(@value$)
EndProcedure

Procedure.i BlankScreenEnabled()
  ProcedureReturn Bool(BlankScreenValue("Saver", "Ready") = "1")
EndProcedure

Procedure RefreshBlankScreenControls()
  SetGadgetState(#GadgetBlankScreen, gBlankScreen)
  ; The existing stay-awake mode injects mouse movement, which would dismiss Blank.
  SetGadgetState(#GadgetKeepScreenAwake, Bool(gSettings\KeepScreenAwake And Not gBlankScreen))
  DisableGadget(#GadgetKeepScreenAwake, gBlankScreen)
EndProcedure

Procedure.i ApplyBlankScreenTimers(schemeGuid$, enable.i)
  Protected setting$, key$, original$, ac.i, locked.i, seconds.l, target.i
  For locked = 0 To 1
    setting$ = #BlankIdleTimer$
    If locked : setting$ = #BlankLockTimer$ : EndIf
    For ac = 0 To 1
      key$ = "Idle"
      If locked : key$ = "Lock" : EndIf
      If ac : key$ + "AC" : Else : key$ + "DC" : EndIf
      original$ = BlankScreenValue(schemeGuid$, key$)
      If Not enable And original$ = "" : Continue : EndIf
      If Not ReadSchemeValueByApi(schemeGuid$, ac, #BlankVideoGroup$, setting$, @seconds)
        ProcedureReturn #False
      EndIf
      If enable
        ; Save before the first write, including on a newly created plan.
        If original$ = "" And Not WritePrivateProfileString_(schemeGuid$, key$, Str(seconds), BlankScreenFile())
          ProcedureReturn #False
        EndIf
        target = 0
      Else
        If seconds <> 0 : Continue : EndIf ; Preserve a later manual change.
        target = Val(original$)
      EndIf
      If seconds <> target
        If SetSchemeValue(schemeGuid$, ac, #BlankVideoGroup$, setting$, target) <> 0
          ProcedureReturn #False
        EndIf
      EndIf
    Next
  Next
  ProcedureReturn #True
EndProcedure

Procedure.i SaveBlankScreenState(previous$, active.l, seconds.l)
  Protected file.i, path$ = BlankScreenFile()
  EnsureSettingsDirectory()
  file = CreateFile(#PB_Any, path$ + ".tmp")
  If Not file : ProcedureReturn #False : EndIf
  WriteStringFormat(file, #PB_Unicode)
  WriteStringN(file, "[Saver]", #PB_Unicode)
  ; A prefix protects quoted paths from the Windows INI reader.
  WriteStringN(file, "Previous=!" + previous$, #PB_Unicode)
  WriteStringN(file, "Active=" + Str(active), #PB_Unicode)
  WriteStringN(file, "Seconds=" + Str(seconds), #PB_Unicode)
  WriteStringN(file, "Ready=1", #PB_Unicode)
  CloseFile(file)
  If Not MoveFileEx_(path$ + ".tmp", path$, #MOVEFILE_REPLACE_EXISTING)
    ProcedureReturn #False
  EndIf
  ProcedureReturn Bool(BlankScreenEnabled() And BlankScreenValue("Saver", "Previous") = "!" + previous$)
EndProcedure

Procedure.i ChangeBlankSaver(enable.i)
  Protected key.i, size.l, result.l, active.l, seconds.l, kind.l
  Protected current$ = Space(2048), target$, saver$ = Space(#MAX_PATH)
  GetSystemDirectory_(@saver$, #MAX_PATH)
  saver$ = PeekS(@saver$) + "\scrnsave.scr"
  If enable And FileSize(saver$) < 1 : ProcedureReturn #False : EndIf
  If Not SystemParametersInfo_(#SPI_GETSCREENSAVEACTIVE, 0, @active, 0) Or Not SystemParametersInfo_(#SPI_GETSCREENSAVETIMEOUT, 0, @seconds, 0)
    ProcedureReturn #False
  EndIf
  If RegOpenKeyEx_(#HKEY_CURRENT_USER, "Control Panel\Desktop", 0, #KEY_QUERY_VALUE | #KEY_SET_VALUE, @key) <> #ERROR_SUCCESS
    ProcedureReturn #False
  EndIf
  size = StringByteLength(current$)
  result = RegQueryValueEx_(key, "SCRNSAVE.EXE", 0, @kind, @current$, @size)
  If result = #ERROR_FILE_NOT_FOUND
    current$ = ""
  ElseIf result = #ERROR_SUCCESS And kind = #REG_SZ
    current$ = PeekS(@current$)
  Else
    RegCloseKey_(key)
    ProcedureReturn #False
  EndIf
  If enable
    If Not SaveBlankScreenState(current$, active, seconds)
      RegCloseKey_(key)
      ProcedureReturn #False
    EndIf
    target$ = saver$
    active = #True
    If seconds <= 0 : seconds = 900 : EndIf
  Else
    If LCase(current$) <> LCase(saver$)
      RegCloseKey_(key)
      ProcedureReturn #True ; The user selected a different screen saver.
    EndIf
    target$ = BlankScreenValue("Saver", "Previous")
    If Left(target$, 1) <> "!"
      RegCloseKey_(key)
      ProcedureReturn #False
    EndIf
    target$ = Mid(target$, 2)
    active = Val(BlankScreenValue("Saver", "Active"))
    If seconds = 900 And Val(BlankScreenValue("Saver", "Seconds")) = 0 : seconds = 0 : EndIf
  EndIf
  If target$ = ""
    result = RegDeleteValue_(key, "SCRNSAVE.EXE")
  Else
    result = RegSetValueEx_(key, "SCRNSAVE.EXE", 0, #REG_SZ, @target$, StringByteLength(target$) + 2)
  EndIf
  RegCloseKey_(key)
  If result <> #ERROR_SUCCESS : ProcedureReturn #False : EndIf
  ; Never write ScreenSaverIsSecure. Keep Windows sign-in policy intact.
  If Val(BlankScreenValue("Saver", "Seconds")) = 0
    If Not SystemParametersInfo_(#SPI_SETSCREENSAVETIMEOUT, seconds, 0, #BlankNotify)
      ProcedureReturn #False
    EndIf
  EndIf
  ProcedureReturn SystemParametersInfo_(#SPI_SETSCREENSAVEACTIVE, active, 0, #BlankNotify)
EndProcedure

Procedure.i ChangeBlankTimers(enable.i)
  Protected i.i, guid$, ok.i = #True, count.i
  RefreshSchemeCache()
  If MapSize(gSchemeGuidByName()) = 0 : ProcedureReturn #False : EndIf
  For i = 0 To 2
    guid$ = GetSchemeGuidByName(gPlans(i)\Name)
    If guid$ <> ""
      count + 1
      If Not ApplyBlankScreenTimers(guid$, enable) : ok = #False : EndIf
    EndIf
  Next
  ReactivateActiveManagedPlanIfNeeded()
  ProcedureReturn Bool(ok And (count > 0 Or Not enable))
EndProcedure

Procedure.i SetBlankScreen(enable.i)
  Protected success.i
  If enable = BlankScreenEnabled() : ProcedureReturn #True : EndIf
  If enable
    If ChangeBlankSaver(#True) And ChangeBlankTimers(#True)
      gBlankScreen = #True
      ProcedureReturn #True
    EndIf
    If Not BlankScreenEnabled() : ProcedureReturn #False : EndIf
    ; Roll back partial writes. Keep recovery data if Windows blocks a restore.
  EndIf
  success = ChangeBlankTimers(#False)
  If ChangeBlankSaver(#False) And success
    success = DeleteFile(BlankScreenFile())
  Else
    success = #False
  EndIf
  gBlankScreen = BlankScreenEnabled()
  ProcedureReturn Bool(success And Not enable)
EndProcedure
