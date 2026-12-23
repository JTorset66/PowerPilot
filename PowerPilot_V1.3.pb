EnableExplicit

; PowerPilot v1.3
; PureBasic-only Windows power-plan manager with local CPU/GPU identification.
; Copyright: Dofta.
;
; Design contract:
; - PowerPilot owns only its three named Windows power plans. Normal Windows plans
;   are read as base templates or restored on exit, but they are not tuned.
; - Runtime settings are local to the signed-in Windows user. Installer helper
;   commands may run elevated, but the tray app should persist HKCU/AppData data.
; - Battery data comes from Windows battery/display APIs and local retained CSV
;   rows. PowerPilot does not send telemetry or depend on a background service.
; - The UI is one fixed tab window with DPI/View scaling. Keep control labels
;   concise and let tooltips/README carry secondary explanation.
;
; Source layout:
; - Constants, structures, globals, and forward declarations.
; - Settings, fixed-plan model, battery telemetry, retained log, and estimates.
; - Heavy feature regions are split into XIncludeFile units:
;   PowerPilot_BatteryTest.pb, PowerPilot_PlanProcessPowerApi.pb,
;   PowerPilot_ThemeAndPopups.pb, PowerPilot_DisplayAndGraph.pb, and
;   PowerPilot_ProcessHandlingCanvas.pb.
; - Hardware summary helpers for CPU/GPU display text.
; - GUI construction, event dispatch, tray behavior, and command-line entry.

#AppName$            = "PowerPilot"
#AppVersion$         = "1.3.2612.32377"
#AppFullName$        = #AppName$ + " v" + #AppVersion$
#AppRunKey$          = "PowerPilot"
#SettingsFolderName$ = "PowerPilot"
#SettingsFileName$   = "settings.ini"
#SettingsVersion     = 35
#TrayTooltip$        = #AppFullName$

; PowerPilot owns three current plans. Cleanup also recognizes the exact
; legacy names in IsManagedPlanName.
#PlanFull$      = "PowerPilot Maximum"
#PlanBalanced$  = "PowerPilot Balanced"
#PlanBattery$   = "PowerPilot Battery"

; Windows power-mode overlay GUIDs. Balanced is the all-zero overlay GUID used
; by Windows when no explicit performance/efficiency overlay is selected.
; The overlay is observed, then mapped to one of the three managed plans when
; PowerPilot plan use is enabled. Windows power mode remains the user-facing
; selector.
#PowerModeEfficiency$ = "961cc777-2547-4f9d-8174-7d86181b8a7a"
#PowerModeBalanced$   = "00000000-0000-0000-0000-000000000000"
#PowerModePerformance$ = "ded574b5-45a0-4f42-8737-46345c09c238"

; Windows Energy Saver is controlled through hidden power settings on each
; managed plan. PowerPilot writes both the policy and the threshold so the
; Battery plan can force Energy Saver while Maximum/Balanced can still follow
; the regular Windows threshold.
#EnergySaverFollowWindows = 0
#EnergySaverAutomaticThreshold = 1
#EnergySaverPowerPilotControlled = 2
#EnergySaverWindowsThreshold = 20
#EnergySaverDefaultBrightness = 70
#EnergySaverSubgroup$ = "de830923-a562-41af-a086-e3a2c6bad2da"
#EnergySaverPolicySetting$ = "5c5bb349-ad29-4ee2-9d0b-2b25270f7a81"
#EnergySaverThresholdSetting$ = "e69653ca-cf7f-4f05-aa73-cb833fa90ad4"
#EnergySaverBrightnessSetting$ = "13d09884-f74e-474a-a852-b6bde8ad03a8"
#EnergySaverPolicyUser = 0
#EnergySaverPolicyAggressive = 1

; Hidden Windows power-policy settings that sit outside the visible CPU plan
; editor. These values let the three fixed PowerPilot schemes behave like real
; Windows power personalities instead of only changing processor sliders. Most
; are written with TrySetSchemeValue because OEM firmware can omit individual
; settings, and a missing hidden setting should never break plan creation.
#NoSubgroup$ = "SUB_NONE"
#PowerPlanPersonalitySetting$ = "PERSONALITY"
#DeviceIdleSetting$ = "DEVICEIDLE"
#DisconnectedStandbyModeSetting$ = "DISCONNECTEDSTANDBYMODE"
#ConnectivityStandbySetting$ = "CONNECTIVITYINSTANDBY"
#PowerPlanPersonalityBalanced = 2
#DeviceIdlePerformance = 0
#DeviceIdlePowerSavings = 1
#DisconnectedStandbyNormal = 0
#DisconnectedStandbyAggressive = 1
#StandbyNetworkingDisabled = 0
#StandbyNetworkingEnabled = 1
#StandbyNetworkingManaged = 2

#GraphicsSubgroup$ = "SUB_GRAPHICS"
#GpuPreferencePolicySetting$ = "GPUPREFERENCEPOLICY"
#GpuPreferenceDefault = 0
#GpuPreferenceLowPower = 1

#PciExpressSubgroup$ = "SUB_PCIEXPRESS"
#PciExpressLinkStateSetting$ = "ASPM"
#PciExpressLinkOff = 0
#PciExpressLinkModerate = 1
#PciExpressLinkMaximum = 2

#DiskSubgroup$ = "SUB_DISK"
#DiskIdleSetting$ = "DISKIDLE"
#DisplaySubgroup$ = "SUB_VIDEO"
#DisplayIdleSetting$ = "VIDEOIDLE"
#DisplayDimIdleSetting$ = "17aaa29b-8b43-4b94-aafe-35f64daaf1ee"
#DisplayBrightnessSetting$ = "VIDEONORMALLEVEL"
#DisplayDimBrightnessSetting$ = "f1fbfde2-a960-4165-9f88-50667911ce96"
#SleepSubgroup$ = "SUB_SLEEP"
#SleepIdleSetting$ = "STANDBYIDLE"
#HibernateIdleSetting$ = "HIBERNATEIDLE"
#WakeTimersSetting$ = "RTCWAKE"
#WakeTimersDisabled = 0
#WakeTimersEnabled = 1

#BatteryPlanDisplayAcSeconds = 300
#BatteryPlanDisplayDcSeconds = 180
#BatteryPlanDiskSeconds = 30
#BatteryPlanSleepAcSeconds = 300
#BatteryPlanSleepDcSeconds = 180
#BatteryPlanHibernateDcSeconds = 1800
#BatteryPlanCrawlAcEpp = 70
#BatteryPlanCrawlDcEpp = 95
#BatteryPlanCrawlBoostMode = 0
#BatteryPlanCrawlAcMaxState = 70
#BatteryPlanCrawlDcMaxState = 45
#BatteryPlanCrawlAcFreqMHz = 2200
#BatteryPlanCrawlDcFreqMHz = 1400
#BatteryPlanCrawlCooling = 0
#BatteryPlanCrawlCoreParkingMin = 10
#BatteryPlanCrawlClassCoreParkingMin = 0
#BatteryPlanCrawlIncreaseThreshold = 90
#BatteryPlanCrawlDecreaseThreshold = 60
#BatteryPlanCrawlIncreaseTime = 3
#BatteryPlanCrawlDecreaseTime = 1
#BatteryLowWarningDefaultPercent = 10
#BatteryReserveDefaultPercent = 7
#BatteryCriticalDefaultPercent = 5
#BatteryReserveLevelSetting$ = "f3c5027d-cd16-4930-aa6b-90db844a8f00"
#BatteryActionFollowWindows = -1
#BatteryActionDoNothing = 0
#BatteryActionSleep = 1
#BatteryActionHibernate = 2
#BatteryActionShutdown = 3

#ERROR_SUCCESS = 0
#ERROR_ALREADY_EXISTS = 183

; Display-device and setup/battery IO constants used by the native Windows
; battery path. If native reads fail, PowerPilot falls back to WMI battery data.
#EDD_GET_DEVICE_INTERFACE_NAME = 1

#WindowMain = 1
#WindowBatteryCompare = 2
#WindowThemedNotice = 3
#WindowProcessHandling = 4
#MainWindowBaseWidth = 760
#MainWindowBaseHeight = 560
#MainWindowMinScale = 0.585
#MainWindowMinWidth = 445
#MainWindowMinHeight = 328
#UiFontMinSize = 5
#UiFontBaseSize = 8
#UiFontMaxSize = 16
#TooltipWrapColumn = 72
#ImageTray = 1
#TrayIconMain = 1
#PopupTray = 1
#TimerRefresh = 1
#TimerBatterySettingsApply = 2
#TimerDeferredShowRefresh = 3
#TimerThemeApply = 4
#TimerPlanFollowStart = 5
#TimerPlanFollowPoll = 6
#TimerBatteryCompare = 7
#TimerToolTipsStart = 8
#TimerAutoStartStart = 9
#TimerKeepSettingsStart = 10
#TimerThrottleStart = 11
#TimerDeepIdleStart = 12
#TimerProcessScanFinish = 13
#TimerHighCpuThrottleFinish = 14
#TimerProcessScanSpinner = 15
#TimerScreenAwakeStart = 16
#TimerScreenAwakeNudge = 17
#RefreshVisibleMs = 5000
#RefreshBatteryTestTabMs = 1000
#RefreshHiddenMs = 30000
#RefreshHiddenDeepIdleMs = 300000
#RefreshStartupTrayRetryMs = 5000
#ShowFromTrayRefreshDelayMs = 1000
#ShowFromTrayFreshDisplayMs = 60000
#BatterySettingsApplyDelayMs = 1500
#PlanFollowStartDelayMs = 250
#PlanFollowPollMs = 120
#PlanFollowWorkerTimeoutMs = 300000
#ToolTipsStartDelayMs = 100
#ProgramTimeoutMs = 10000
#ThrottleScanMs = 30000
#ProcessHandlingSampleMs = 2000
#ProcessHandlingSpinnerMs = 100
#ProcessHandlingMaxRows = 80
#ProcessEcoWorkerPollMs = 50
#ProcessEcoWorkerCommandTimeoutMs = 6000
#ProcessEcoWorkerIdleTimeoutMs = 3600000
#HighCpuThrottleSampleMs = 2000
#HighCpuThrottleScanMs = 30000
#HighCpuThrottleThresholdPercent = 1.0

; Battery graph/log sizing. The CSV retention cap is the source of truth for
; how much history the PowerPilot Log tab and startup graph reload can show.
#BatteryGraphMaxPoints = 60000
#BatteryGraphDefaultHours = 24
#BatteryLogRetentionSeconds = 604800
#BatteryGraphMaxWindowHours = 168
#BatteryGraphMaxWindowSeconds = #BatteryLogRetentionSeconds
#BatteryGraphLongAppGapSeconds = 3600
#BatteryStaticRefreshSeconds = 86400
#BatteryDefaultLogMinutes = 5
#BatteryDefaultRefreshSeconds = 60
#BatteryHiddenRefreshSeconds = 300
#BatteryAverageMinSeconds = 300
#BatteryDuplicateEventSeconds = 10
#BatteryShutdownRequestGraceSeconds = 120
#BatteryChargeLearningCap = 32
#BatteryWmiTimeoutMs = 15000
#BatteryLogRowBattery$ = "battery"
#BatteryLogRowEvent$ = "event"
#BatteryLogRowApp$ = "app"
#BatteryLogRowScreen$ = "screen"
#BatteryLogRowEnergy$ = "energy"
#BatteryLogRowTest$ = "test"
#BatteryTestSampleSeconds = 60
#BatteryCompareDefaultIdleMinutes = 5
#BatteryCompareDefaultMeasureMinutes = 10
#BatteryCompareMinIdleMinutes = 1
#BatteryCompareMaxIdleMinutes = 60
#BatteryCompareMinMeasureMinutes = 1
#BatteryCompareMaxMeasureMinutes = 240
#BatteryCompareDisplayNudgeLeadSeconds = 5
#BatteryCompareBrightnessCheckSeconds = 30
#BatteryCompareBrightnessTolerancePercent = 2
#BatteryAutoDrainAdjustSeconds = 10
#BatteryDrainHelperTraceSeconds = 10
#BatteryCalibrationDefaultDrainMinutes = 120
#BatteryStableCapacityMinSamples = 3
#BatteryCapacityRecalibrationThreshold = 0.02
#BatteryLowGaugePercent = 7
#BatteryRuntimeDisplayMaxMinutes = 4320
#BatteryRollingMaxSamples = 96
#BatteryAutoDrainMinHoldSeconds = 20
#BatteryAutoDrainMaxStep = 10
#PowerPilotUseWindowSeconds = 60
#PowerPilotUseAverageDefaultMinutes = 10
#PowerPilotUseAverageMinMinutes = 1
#PowerPilotUseAverageMaxMinutes = 60
#PowerPilotUseMaxPoints = 4096
#TabPowerPilotLog = 3
#TabBatteryGraph = 4
#TabBatteryStats = 5
#TabBatteryTest = 7

#BatteryPhaseUnknown = 0
#BatteryPhaseOnBatteryNormal = 1
#BatteryPhaseCharging = 2
#BatteryPhasePluggedDischargingCalibration = 3
#BatteryPhasePluggedIdleOrFull = 4

#BatteryCompareInactive = 0
#BatteryCompareStandardIdle = 1
#BatteryCompareStandardMeasure = 2
#BatteryComparePowerPilotIdle = 3
#BatteryComparePowerPilotMeasure = 4
#BatteryCompareComplete = 5

#BatteryUseScreenOff = 1
#BatteryUseLowBrightness = 2
#BatteryUseActive = 3
#BatteryUseHighLoad = 4

#ThemeModeWindows = 0
#ThemeModeLight = 1
#ThemeModeDark = 2

; Window and power-broadcast messages used to distinguish real PC power events
; from installer/restart-manager app closes. CLOSEAPP is intentionally ignored
; as a PC shutdown marker elsewhere in the code.
#WM_QUERYENDSESSION = $0011
#WM_ENDSESSION = $0016
#WM_ERASEBKGND = $0014
#WM_SETTINGCHANGE = $001A
#WM_SETREDRAW = $000B
#WM_SETFONT = $0030
#WM_POWERBROADCAST = $0218
#WM_CTLCOLOREDIT = $0133
#WM_CTLCOLORLISTBOX = $0134
#WM_CTLCOLORBTN = $0135
#WM_CTLCOLORSTATIC = $0138
#WM_DRAWITEM = $002B
#WM_APP = $8000
#WM_POWERPILOT_UPDATE_CLOSE = #WM_APP + $66
#WM_POWERPILOT_SHOW = #WM_APP + $67
#ENDSESSION_CLOSEAPP = $00000001
#PBT_APMSUSPEND = $0004
#PBT_APMRESUMECRITICAL = $0006
#PBT_APMRESUMESUSPEND = $0007
#PBT_APMPOWERSTATUSCHANGE = $000A
#PBT_APMRESUMEAUTOMATIC = $0012
#PBT_POWERSETTINGCHANGE = $8013
#DEVICE_NOTIFY_WINDOW_HANDLE = 0
#HWND_BOTTOM = 1
#SWP_NOSIZE = $0001
#SWP_NOMOVE = $0002
#SWP_NOZORDER = $0004
#SWP_NOACTIVATE = $0010
#SWP_FRAMECHANGED = $0020
#SW_RESTORE = 9
#GWL_WNDPROC = -4
#GWL_STYLE = -16
#LVS_NOCOLUMNHEADER = $4000
#TCS_FLATBUTTONS = $0008
#TCS_BUTTONS = $0100
#TCS_OWNERDRAWFIXED = $2000
#ODS_SELECTED = $0001
#DT_CENTER = $00000001
#DT_VCENTER = $00000004
#DT_SINGLELINE = $00000020
#TRANSPARENT = 1
#RDW_INVALIDATE = $0001
#RDW_ERASE = $0004
#RDW_ALLCHILDREN = $0080
#RDW_UPDATENOW = $0100
#DisplayStateOff = 0
#DisplayStateOn = 1
#DisplayStateDimmed = 2
#BatteryLogVisibleColumns = 10
#BatteryLogPageSize = 100

#BatteryIoctlQueryTag = $294040
#BatteryIoctlQueryInformation = $294044
#BatteryIoctlQueryStatus = $29404C
#BatteryInfoLevelInformation = 0
#BatteryInfoLevelEstimatedTime = 3
#BatteryPowerOnline = $00000001
#BatteryPowerDischarging = $00000002
#BatteryPowerCharging = $00000004
#BatteryCapacityRelative = $40000000
#SetupDigcfPresent = $00000002
#SetupDigcfDeviceInterface = $00000010
#SetupErrorNoMoreItems = 259
#BatteryFileShareRead = $00000001
#BatteryFileShareWrite = $00000002
#BatteryOpenExisting = 3
#BatteryGenericRead = $80000000
#BatteryGenericWrite = $40000000
#HKEY_CURRENT_USER = $80000001
#KEY_QUERY_VALUE = $0001
#ERROR_SUCCESS = 0
#REG_DWORD = 4

; Process and EcoQoS constants. These stay deliberately minimal; the Process
; Handling popup can launch a temporary elevated copy of PowerPilot as a helper.
#TH32CS_SNAPPROCESS = $00000002
#PROCESS_TERMINATE = $0001
#PROCESS_SET_INFORMATION = $0200
#PROCESS_QUERY_LIMITED_INFORMATION = $1000
#ProcessPowerThrottling = 4
#PROCESS_POWER_THROTTLING_CURRENT_VERSION = 1
#PROCESS_POWER_THROTTLING_EXECUTION_SPEED = $1
#TOKEN_QUERY = $0008
#TokenElevation = 20
#INVALID_HANDLE_VALUE = -1
#ES_SYSTEM_REQUIRED = $00000001
#ES_DISPLAY_REQUIRED = $00000002
#ES_CONTINUOUS = $80000000
#MOUSEEVENTF_MOVE = $0001
#MONITOR_DEFAULTTONEAREST = 2

Structure PowerPilotMonitorInfo
  cbSize.l
  rcMonitor.RECT
  rcWork.RECT
  dwFlags.l
EndStructure

Prototype.i PowerGetActiveSchemeProto(userRoot.i, *activeScheme)
Prototype.i PowerSetActiveSchemeProto(userRoot.i, *schemeGuid)
Prototype.i PowerGetGuidValueProto(*guid)
Prototype.i PowerReadValueIndexProto(userRoot.i, *schemeGuid, *subGroupGuid, *powerSettingGuid, *valueIndex)
Prototype.i RegisterPowerSettingNotificationProto(hRecipient.i, *powerSettingGuid, flags.l)
Prototype.i UnregisterPowerSettingNotificationProto(handle.i)
Prototype.i SetProcessInformationProto(processHandle.i, informationClass.i, *processInformation, processInformationSize.i)
Prototype.i GetProcessInformationProto(processHandle.i, informationClass.i, *processInformation, processInformationSize.i)
Prototype.i SetupDiGetClassDevsProto(*classGuid, enumerator.i, hwndParent.i, flags.l)
Prototype.i SetupDiEnumDeviceInterfacesProto(deviceInfoSet.i, deviceInfoData.i, *interfaceClassGuid, memberIndex.l, *deviceInterfaceData)
Prototype.i SetupDiGetDeviceInterfaceDetailProto(deviceInfoSet.i, *deviceInterfaceData, *deviceInterfaceDetailData, deviceInterfaceDetailDataSize.l, *requiredSize, deviceInfoData.i)
Prototype.i SetupDiDestroyDeviceInfoListProto(deviceInfoSet.i)

; Tray menu ids.
Enumeration 100
  #MenuOpen
  #MenuExit
  #MenuCommitBatteryLoadTarget
EndEnumeration

; Gadget ids are centralized because PureBasic uses integer ids for event
; dispatch. Keep this list aligned with CreateMainWindow and HandleAction.
Enumeration 200
  #GadgetPanel
  #GadgetDarkTabBar
  #GadgetDarkPanelTopBorder
  #GadgetDarkPanelLeftBorder
  #GadgetDarkPanelRightBorder
  #GadgetDarkPanelBottomBorder
  #GadgetCpuInfo
  #GadgetGpuInfo
  #GadgetOverviewDisplay
  #GadgetActivePlan
  #GadgetPowerSource
  #GadgetLastAction
  #GadgetOverviewBatteryState
  #GadgetOverviewSaverState
  #GadgetOverviewRuntime
  #GadgetOverviewPowerPilot
  #GadgetPlanList
  #GadgetPlanListHeaderPlan
  #GadgetPlanListHeaderInstalled
  #GadgetPlanListHeaderPurpose
  #GadgetPlanSummary
  #GadgetPlanAcEpp
  #GadgetPlanDcEpp
  #GadgetPlanAcBoost
  #GadgetPlanDcBoost
  #GadgetPlanAcState
  #GadgetPlanDcState
  #GadgetPlanAcFreq
  #GadgetPlanDcFreq
  #GadgetPlanAcCooling
  #GadgetPlanDcCooling
  #GadgetPlanSave
  #GadgetPlanReset
  #GadgetUsePowerPilotPlans
  #GadgetPlanFollowBusy
  #GadgetAutoStart
  #GadgetKeepSettings
  #GadgetKeepScreenAwake
  #GadgetBlankScreen
  #GadgetThrottleMaintenance
  #GadgetDeepIdleSaver
  #GadgetEnergySaverMode
  #GadgetEnergySaverThreshold
  #GadgetEnergySaverBrightnessEnabled
  #GadgetEnergySaverBrightness
  #GadgetBatteryFollowWindowsLevels
  #GadgetBatteryLowWarningPercent
  #GadgetBatteryReservePercent
  #GadgetBatteryLowAction
  #GadgetBatteryCriticalPercent
  #GadgetBatteryCriticalAction
  #GadgetRestoreNormalPlanOnExit
  #GadgetBatterySaverSummary
  #GadgetShowToolTips
  #GadgetThemeMode
  #GadgetHideToTray
  #GadgetExit
  #GadgetBatteryPercent
  #GadgetBatteryConnection
  #GadgetBatteryCharging
  #GadgetBatteryCapacity
  #GadgetBatteryRates
  #GadgetBatteryVoltage
  #GadgetPowerPilotDraw
  #GadgetPowerPilotDrawAverage
  #GadgetPowerPilotAverageMinutes
  #GadgetBatteryEstimate
  #GadgetBatteryInstantEstimate
  #GadgetBatteryRuntime
  #GadgetBatteryFullEstimate
  #GadgetBatteryWear
  #GadgetBatteryNominalEstimate
  #GadgetBatteryMaxCapacity
  #GadgetBatteryCycle
  #GadgetBatteryGraphHours
  #GadgetBatteryGraphShowMarkers
  #GadgetBatteryGraph
  #GadgetBatteryLogEnabled
  #GadgetBatteryLogMinutes
  #GadgetBatteryRefreshSeconds
  #GadgetBatteryMinPercent
  #GadgetBatteryMaxPercent
  #GadgetBatteryLimiterEnabled
  #GadgetBatteryLimiterMaxPercent
  #GadgetBatterySmoothingMinutes
  #GadgetBatteryStartupDrain
  #GadgetBatteryStatsReset
  #GadgetBatteryLogCopyRow
  #GadgetBatteryLogCopyAll
  #GadgetBatteryLogPreview
  #GadgetLogOldest
  #GadgetLogOlder
  #GadgetLogNewer
  #GadgetLogLatest
  #GadgetLogRange
  #GadgetBatterySessionSummary
  #GadgetBatteryDailySummary
  #GadgetBatteryOffLossSummary
  #GadgetBatteryAnalysisSummary
  #GadgetBatteryAnalysisRefresh
  #GadgetSettingsExport
  #GadgetSettingsImport
  #GadgetLogShowAverage
  #GadgetLogShowInstant
  #GadgetLogShowWindows
  #GadgetLogShowConnected
  #GadgetLogShowPower
  #GadgetLogShowScreen
  #GadgetLogShowBrightness
  #GadgetLogShowEvents
  #GadgetBatteryTestPhase
  #GadgetBatteryTestPercent
  #GadgetBatteryTestRemaining
  #GadgetBatteryTestWatts
  #GadgetBatteryTestEstimate
  #GadgetBatteryTestElapsed
  #GadgetBatteryTestStart
  #GadgetBatteryCompareTest
  #GadgetBatteryCompareIdleLabel
  #GadgetBatteryCompareIdleMinutes
  #GadgetBatteryCompareIdleUnit
  #GadgetBatteryCompareMeasureLabel
  #GadgetBatteryCompareMeasureMinutes
  #GadgetBatteryCompareMeasureUnit
  #GadgetBatteryTestLenovo
  #GadgetBatteryTestEnd
  #GadgetBatteryTestCopy
  #GadgetBatteryTestOpenReport
  #GadgetBatteryTestMode
  #GadgetBatteryTestGuide
  #GadgetBatteryTestSummary
  #GadgetBatteryLoadStatus
  #GadgetBatteryLoadStep
  #GadgetBatteryLoadStop
  #GadgetBatteryLoadMinutes
  #GadgetBatteryLoadAuto
  #GadgetBatteryLoadAutoStatus
  #GadgetBatteryLoadTestMode
  #GadgetBatteryLoadNote
  #GadgetBatteryCompareInfo
  #GadgetBatteryCompareStage
  #GadgetBatteryCompareCountdown
  #GadgetBatteryCompareCancel
  #GadgetThemedNoticeMessage
  #GadgetThemedNoticeOk
  #GadgetPowerUseSummary
  #GadgetPowerUseStatus
  #GadgetPowerUseInterpretation
  #GadgetPowerUseIdleChecklist
  #GadgetProcessHandlingButton
  #GadgetAboutPurpose
  #GadgetAboutOperation
  #GadgetAboutData
  #GadgetAboutVersion
  #GadgetAboutLicense
  #GadgetAboutOpenManual
  #GadgetAboutOpenReadme
  #GadgetAboutOpenLicense
  #GadgetAboutBoundaries
  #GadgetPlanLabelNote
  #GadgetPlanHeaderAc
  #GadgetPlanHeaderDc
  #GadgetPlanLabelEnergy
  #GadgetPlanLabelBoost
  #GadgetPlanLabelMaxCpu
  #GadgetPlanLabelFreq
  #GadgetPlanLabelCooling
  #GadgetPlanHeaderCoolingAc
  #GadgetPlanHeaderCoolingDc
  #GadgetEnergySaverSectionLabel
  #GadgetEnergySaverModeLabel
  #GadgetEnergySaverThresholdLabel
  #GadgetEnergySaverThresholdPercent
  #GadgetEnergySaverBrightnessPercent
  #GadgetBatteryGuardSectionLabel
  #GadgetBatteryLowWarningLabel
  #GadgetBatteryLowWarningPercentLabel
  #GadgetBatteryCriticalLabel
  #GadgetBatteryCriticalPercentLabel
  #GadgetBatteryReserveLabel
  #GadgetBatteryReservePercentLabel
  #GadgetBatteryLowActionLabel
  #GadgetBatteryCriticalActionLabel
  #GadgetBatteryReserveActionNote
  #GadgetBatteryReserveHelper
  #GadgetBatteryLogEveryLabel
  #GadgetBatteryLogEveryUnit
  #GadgetBatteryLimiterPercentLabel
  #GadgetProcessHandlingInfo
  #GadgetProcessHandlingStatus
  #GadgetProcessHandlingList
  #GadgetProcessHandlingSpinner
  #GadgetProcessHandlingRefresh
  #GadgetProcessHandlingClose
EndEnumeration

; CPUID returns four 32-bit registers; q is used here to make bit operations
; and string extraction straightforward in PureBasic.
Structure CpuidRegs
  Eax.q
  Ebx.q
  Ecx.q
  Edx.q
EndStructure

; A fixed plan definition stores only the settings PowerPilot owns. Additional
; hidden Windows plan settings are applied in ConfigureScheme.
Structure PlanDefinition
  Name.s
  Description.s
  AcEpp.i
  AcBoostMode.i
  AcMaxState.i
  AcFreqMHz.i
  AcCooling.i
  DcEpp.i
  DcBoostMode.i
  DcMaxState.i
  DcFreqMHz.i
  DcCooling.i
EndStructure

; User settings live in %APPDATA%\PowerPilot\settings.ini. SettingsVersion is
; used by UpgradeSettingsIfNeeded to safely adjust defaults between releases.
; The structure is intentionally flat because PureBasic preference files are
; flat key/value stores. Keep field names stable: older settings files can omit
; new keys, and LoadDefaultSettings supplies the current default before reading.
Structure AppSettings
  ; Startup, installer, and UI preferences.
  AutoStartWithApp.i
  UsePowerPilotPlans.i
  KeepSettingsOnReinstall.i
  ThrottleMaintenance.i
  DeepIdleSaver.i
  KeepScreenAwake.i
  ShowToolTips.i
  ThemeMode.i

  ; Battery Saver tab. These values are written to PowerPilot-owned Windows
  ; plans while the tray app is running, then normal-plan restore can switch the
  ; user back to the last non-PowerPilot plan on exit.
  EnergySaverMode.i
  EnergySaverThreshold.i
  EnergySaverBrightnessEnabled.i
  EnergySaverBrightness.i
  BatteryFollowWindowsLevels.i
  BatteryLowWarningPercent.i
  BatteryReservePercent.i
  BatteryLowAction.i
  BatteryCriticalPercent.i
  BatteryCriticalAction.i
  RestoreNormalPlanOnExit.i

  ; PowerPilot Log and Battery Graph settings. Empty/Full are estimate bounds;
  ; Windows low/critical battery actions belong to the Battery Saver fields.
  BatteryLogEnabled.i
  BatteryLogIntervalMinutes.i
  BatteryRefreshSeconds.i
  BatteryMinPercent.i
  BatteryMaxPercent.i
  BatteryLimiterEnabled.i
  BatteryLimiterMaxPercent.i
  BatterySmoothingMinutes.i
  BatteryStartupDrainPctPerHour.d
  BatteryLastDrainPctPerHour.d
  BatteryLastChargePctPerHour.d
  BatteryChargeLearningCount.i
  BatteryLastStaticQuery.q
  PowerPilotUseAverageMinutes.i

  ; Battery Test and graph presentation.
  BatteryCalibrationDrainMinutes.i
  BatteryCompareIdleMinutes.i
  BatteryCompareMeasureMinutes.i
  BatteryGraphHours.i
  BatteryGraphShowMarkers.i

  ; Battery Stats column visibility and retained column widths. Widths are
  ; stored individually rather than in an array so settings remain readable.
  BatteryLogShowAverage.i
  BatteryLogShowInstant.i
  BatteryLogShowWindows.i
  BatteryLogShowConnected.i
  BatteryLogShowPower.i
  BatteryLogShowScreen.i
  BatteryLogShowBrightness.i
  BatteryLogShowEvents.i
  BatteryLogColumn0Width.i
  BatteryLogColumn1Width.i
  BatteryLogColumn2Width.i
  BatteryLogColumn3Width.i
  BatteryLogColumn4Width.i
  BatteryLogColumn5Width.i
  BatteryLogColumn6Width.i
  BatteryLogColumn7Width.i
  BatteryLogColumn8Width.i
  BatteryLogColumn9Width.i

  ; LastBootTime prevents duplicate startup/shutdown summaries. NormalPlan* is
  ; the last non-PowerPilot plan seen, used only when restore-on-exit is enabled.
  LastBootTime.q
  SettingsVersion.i
  NormalPlanGuid.s
  NormalPlanName.s
  LastPlan.s
EndStructure

; Live battery state combines the native battery driver, WMI fallback,
; Win32_Battery runtime fallback, static capacity data, and PowerPilot estimate
; calculations. Values are deliberately cached here so all tabs render from the
; same snapshot and do not trigger separate battery-provider reads.
Structure BatteryTelemetry
  Valid.i
  Timestamp.q
  Percent.d
  Connected.i
  Charging.i
  DisconnectedBattery.i
  RemainingMWh.d
  FullMWh.d
  DesignMWh.d
  WearPercent.d
  DischargeRateMW.d
  ChargeRateMW.d
  VoltageMV.d
  CycleCount.i
  RuntimeMinutes.i
  RuntimeValid.i
  EstimateMinutes.i
  EstimateValid.i
  InstantEstimateMinutes.i
  InstantEstimateValid.i
  InstantDrainPctPerHour.d
  SmoothedDrainPctPerHour.d
  SmoothedChargePctPerHour.d
  EnergySaverOn.i
  StableFullMWh.d
  StableWearPercent.d
  EstimateLowConfidence.i
  LowBatteryPlateau.i
  Phase.i
EndStructure

; Cheap Windows power status is used as a fast state probe between detailed
; battery-driver reads. It is not precise enough for watts or mWh calculations.
Structure CheapPowerStatus
  Valid.i
  AcKnown.i
  Connected.i
  ChargingKnown.i
  Charging.i
  PercentValid.i
  Percent.i
  RuntimeValid.i
  RuntimeMinutes.i
  SystemStatusFlag.i
EndStructure

; The graph keeps the battery state needed to color each interval. Event/app
; break arrays are separate so they can affect averages and drawing differently.
Structure BatteryGraphPoint
  Timestamp.q
  Percent.d
  Connected.i
  Charging.i
  DisconnectedBattery.i
  RemainingMWh.d
  FullMWh.d
  DischargeRateMW.d
  ChargeRateMW.d
  EnergySaverOn.i
  Phase.i
  ScreenOnKnown.i
  ScreenOn.i
  BrightnessPercent.i
EndStructure

Structure BatteryLogRow
  Timestamp.q
  BatteryPercent.d
  Connected.i
  Charging.i
  DisconnectedBattery.i
  RemainingMWh.d
  FullMWh.d
  DesignMWh.d
  WearPercent.d
  DischargeRateMW.d
  ChargeRateMW.d
  RuntimeMinutes.i
  AverageEstimateMinutes.i
  InstantEstimateMinutes.i
  InstantDrainPctPerHour.d
  SmoothedDrainPctPerHour.d
  CycleCount.i
  RowType.s
  EventName.s
  ScreenEvent.s
  ScreenBrightnessPercent.i
  EnergySaverOn.i
  Phase.i
EndStructure

Structure BatteryPowerEstimate
  Watts.d
  Count.i
  Valid.i
EndStructure

Structure BatteryAnalysis
  AnalysisTimestamp.q
  FirstBatteryTimestamp.q
  LastBatteryTimestamp.q
  BatteryRows.i
  ScreenRows.i
  TestRows.i
  EventRows.i
  NormalSpans.i
  ScreenOffSpans.i
  ScreenOnSpans.i
  ChargingSpans.i
  LatestStableFullMWh.d
  DesignMWh.d
  WearPercent.d
  NormalWatts.d
  ScreenOffWatts.d
  ScreenOnWatts.d
  LowPowerRuntimeMinutes.i
  ActiveRuntimeMinutes.i
  CalibrationSessions.i
  RecalibrationCount.i
  ChargingWatts.d
  ChargingSamples.i
  LowBatteryPlateau.i
  Warnings.s
EndStructure

Structure PowerPilotUsePoint
  Timestamp.q
  CpuTime100Ns.q
EndStructure

Structure PowerPilotUseWindowResult
  Valid.i
  ElapsedSeconds.d
  CpuWindowSeconds.d
  CpuTotalPercent.d
  Milliwatts.d
  SecondsCost.q
EndStructure

; PC power events are graph markers. App lifecycle/status rows stay in the CSV
; and average-break list, but are not drawn as PC shutdown/sleep markers.
Structure BatteryEventPoint
  Timestamp.q
  Name.s
EndStructure

; Windows PROCESS_POWER_THROTTLING_STATE layout for SetProcessInformation.
Structure ProcessPowerThrottlingState
  Version.l
  ControlMask.l
  StateMask.l
EndStructure

Structure PowerPilotTokenElevation
  TokenIsElevated.l
EndStructure

Structure ProcessHandlingSample
  Pid.i
  Name.s
  CpuTime100Ns.q
  CpuReadable.i
EndStructure

Structure ProcessHandlingRow
  Pid.i
  Name.s
  CpuSeconds.d
  CpuPercent.d
  EcoState.i
  SortKey.s
  Status.s
EndStructure

Structure GuidValue
  Data1.l
  Data2.w
  Data3.w
  Data4.a[8]
EndStructure

Structure DeviceInterfaceData
  cbSize.l
  InterfaceClassGuid.GuidValue
  Flags.l
  Reserved.i
EndStructure

Structure DeviceInterfaceDetailData
  cbSize.l
  DevicePath.c[1024]
EndStructure

Structure BatteryQueryInformation
  BatteryTag.l
  InformationLevel.l
  AtRate.l
EndStructure

Structure BatteryInformation
  Capabilities.l
  Technology.a
  Reserved.a[3]
  Chemistry.a[4]
  DesignedCapacity.l
  FullChargedCapacity.l
  DefaultAlert1.l
  DefaultAlert2.l
  CriticalBias.l
  CycleCount.l
EndStructure

Structure BatteryWaitStatus
  BatteryTag.l
  Timeout.l
  PowerState.l
  LowCapacity.l
  HighCapacity.l
EndStructure

Structure BatteryStatus
  PowerState.l
  Capacity.l
  Voltage.l
  Rate.l
EndStructure

; Match the native pointer alignment in PROCESSENTRY32W. A packed structure
; makes Process32First fail and forces each process sample through PowerShell.
Structure PowerPilotProcessEntry32 Align #PB_Structure_AlignC
  dwSize.l
  cntUsage.l
  th32ProcessID.l
  *th32DefaultHeapID
  th32ModuleID.l
  cntThreads.l
  th32ParentProcessID.l
  pcPriClassBase.l
  dwFlags.l
  szExeFile.c[#MAX_PATH]
EndStructure

Structure UiChildLayout
  Hwnd.i
  Gadget.i
  Parent.i
  Page.i
  X.i
  Y.i
  Width.i
  Height.i
EndStructure

Structure ThemeFrameLayout
  Gadget.i
  Page.i
  TitleGadget.i
  TopLeft.i
  TopRight.i
  Left.i
  Right.i
  Bottom.i
  Title.s
EndStructure

Structure PowerPilotDrawItemStruct
  CtlType.l
  CtlID.l
  itemID.l
  itemAction.l
  itemState.l
  hwndItem.i
  hDC.i
  rcItem.RECT
  itemData.i
EndStructure

; Fixed plans and application state.
Global Dim gPlans.PlanDefinition(2)
Global gSettings.AppSettings
Global gSelectedPlan.i
Global gTrayReady.i
Global gStartedInTrayMode.i
Global gLastAction$
Global gCachedCpuInfo$
Global gCachedGpuInfo$
Global gCachedActiveGuid$
Global gCachedActiveName$
Global gCachedPowerModeGuid$
Global gCachedPowerModeText$
Global gSchemeCacheValid.i
Global gFoundPowerPilotWindow.i

; Timer state is intentionally tiny. The desired cadence is recalculated each
; time the window is shown/hidden or Battery Test becomes active, so the app
; only needs to remember whether a window timer currently exists.
Global gRefreshTimerActive.i
Global gBatterySettingsApplyPending.i
Global gDeferredShowRefreshActive.i
Global gThemeApplyPending.i
Global gPlanFollowBusy.i
Global gPlanFollowApplyPending.i
Global gPlanFollowRequestedUse.i
Global gPlanFollowSpinnerIndex.i
Global gPlanFollowWorker.i
Global gPlanFollowWorkerRequestedUse.i
Global gPlanFollowWorkerStartTick.q
Global gToolTipsApplyPending.i
Global gToolTipsRequestedEnabled.i
Global gAutoStartApplyPending.i
Global gAutoStartRequestedEnabled.i
Global gKeepSettingsApplyPending.i
Global gKeepSettingsRequestedEnabled.i
Global gThrottleApplyPending.i
Global gThrottleRequestedEnabled.i
Global gDeepIdleApplyPending.i
Global gDeepIdleRequestedEnabled.i
Global gScreenAwakeApplyPending.i
Global gBlankScreen.i
Global gScreenAwakeRequestedEnabled.i
Global gScreenAwakeActive.i
Global gScreenAwakeLastDisplayNudge.q
Global gScreenAwakeDisplayNudgeInterval.q
Global gLastWindowDisplayPrepareTick.q

; UI scaling uses the original gadget rectangles captured after construction.
; The base list is rebuilt only when the window is created; resizing then scales
; every child window from those stable coordinates to avoid cumulative drift.
Global gFontUi.i
Global gFontBold.i
Global gFontTab.i
Global gTabFontSize.i
Global gUiFontSize.i
Global gUiScale.d = 1.0
Global gUiBaseClientWidth.i
Global gUiBaseClientHeight.i
Global gLayoutWidth.i, gLayoutHeight.i, gLayoutDpiX.i, gLayoutDpiY.i
Global Dim gPageLaidOut.i(0)
Global gSizingMainWindow.i
Global gThemeInitialized.i
Global gThemeDarkActive.i
Global gThemeBackBrush.i
Global gThemeFieldBackBrush.i
Global gThemeBackColor.i = RGB(240, 240, 240)
Global gThemeFieldBackColor.i = RGB(255, 255, 255)
Global gThemeTextColor.i = RGB(0, 0, 0)
Global gThemeSubtleTextColor.i = RGB(70, 70, 70)
Global gThemeDisabledTextColor.i = RGB(120, 120, 120)
Global gThemeBorderColor.i = RGB(160, 160, 160)
Global gThemeAccentColor.i = RGB(0, 95, 184)
Global gThemeTabSelectedColor.i = RGB(255, 255, 255)
Global gThemeTabRestColor.i = RGB(245, 245, 245)
Global gPowrProfLibrary.i
Global gPowerApiTried.i
Global gPowerGetActiveScheme.PowerGetActiveSchemeProto
Global gPowerSetActiveScheme.PowerSetActiveSchemeProto
Global gPowerGetEffectiveOverlayScheme.PowerGetGuidValueProto
Global gPowerGetUserConfiguredACPowerMode.PowerGetGuidValueProto
Global gPowerGetUserConfiguredDCPowerMode.PowerGetGuidValueProto
Global gPowerReadACValueIndex.PowerReadValueIndexProto
Global gPowerReadDCValueIndex.PowerReadValueIndexProto
Global gKernelLibrary.i
Global gThrottleApiTried.i
Global gSetProcessInformation.SetProcessInformationProto
Global gGetProcessInformation.GetProcessInformationProto
Global gSetupApiLibrary.i
Global gSetupApiTried.i
Global gSetupDiGetClassDevs.SetupDiGetClassDevsProto
Global gSetupDiEnumDeviceInterfaces.SetupDiEnumDeviceInterfacesProto
Global gSetupDiGetDeviceInterfaceDetail.SetupDiGetDeviceInterfaceDetailProto
Global gSetupDiDestroyDeviceInfoList.SetupDiDestroyDeviceInfoListProto
Global gBatteryDevicePath$
Global gUser32PowerLibrary.i
Global gDisplayNotifyTried.i
Global gDisplayPowerNotifyHandle.i
Global gEnergySaverNotifyHandle.i
Global gRegisterPowerSettingNotification.RegisterPowerSettingNotificationProto
Global gUnregisterPowerSettingNotification.UnregisterPowerSettingNotificationProto
Global gLastScreenEvent$
Global gLastScreenBrightnessPercent.i = -1
Global gEnergySaverStateKnown.i
Global gEnergySaverStateOn.i

; Automatic plan following and optional maintenance throttling state.
Global gMonitorInitialized.i
Global gLastObservedActiveGuid$
Global gLastObservedPowerModeGuid$
Global gMaintenanceThrottleActive.i
Global gLastMaintenanceThrottleScan.q
Global gSelfEcoThrottleActive.i
Global gHighCpuThrottleSampling.i
Global gHighCpuThrottleStartTick.q
Global gHighCpuThrottleLastScan.q
Global NewList gHighCpuThrottleStartSamples.ProcessHandlingSample()
#AutoMaintenance = 1
#AutoHighCpu = 2
Structure AutoThrottle
  Started.q
  Reasons.i
EndStructure
Global NewMap gAutoThrottlePids.AutoThrottle()
Global NewMap gProcessEcoThrottleUserPids.i()
Global NewMap gProcessEcoThrottleOptOutPids.i()
Global gProcessHandlingScanning.i
Global gProcessHandlingPopulating.i
Global gProcessHandlingStartTick.q
Global gProcessHandlingSpinnerIndex.i
Global gProcessHandlingLastNativeSeen.i
Global gProcessHandlingLastListed.i
Global gProcessHandlingLastCpuUnreadable.i
Global gProcessHandlingLastFallbackUsed.i
Global NewList gProcessHandlingStartSamples.ProcessHandlingSample()
Global NewList gProcessHandlingRows.ProcessHandlingRow()
Global Dim gProcessHandlingRowPid.i(#ProcessHandlingMaxRows)
Global Dim gProcessHandlingRowName.s(#ProcessHandlingMaxRows)
Global gProcessHandlingRowCount.i
Global gProcessHandlingScrollRow.i
Global gCurrentProcessElevationKnown.i
Global gCurrentProcessElevated.i
Global gProcessEcoWorkerToken$
Global gProcessEcoWorkerDirectory$
Global gProcessEcoWorkerLaunchTried.i
Global gProcessEcoWorkerLaunchFailed.i

; Battery samples, retained-log reload state, and break/event arrays. Sleep,
; hibernate, shutdown, startup, and app lifecycle rows are represented as
; separate break arrays so estimates can exclude non-active time. The graph
; arrays are fixed-size to keep the tray app predictable and allocation-free
; during normal periodic refresh.
Global gBattery.BatteryTelemetry
Global gLastBatteryRefresh.q
Global gBatteryLogNextPrune.q
Global gLogPreviewBytes.q = -1
Global gLogPreviewCount.i
Global gLogPreviewEvents.i
Global gLogPageStart.i
Global gLogPageCount.i
Global Dim gLogCells.s(#BatteryLogPageSize - 1, #BatteryLogVisibleColumns - 1)
Global Dim gLogPreviewLines.s(1023)
Global gLastBatteryLogTime.q
Global gBatteryLastSampleTime.q
Global gBatteryLastSamplePercent.d
Global gBatteryOnBatterySince.q
Global gBatteryPowerStateKnown.i
Global gBatteryPowerStateConnected.i
Global gBatteryPowerStateCharging.i
Global gBatteryNativeFallbackUsed.i
Global gPowerPilotCpuWindowValid.i
Global gPowerPilotCpuWindowSeconds.d
Global gPowerPilotCpuWindowTotalPercent.d
Global gPowerPilotCpuWindowMw.d
Global gPowerPilotCpuWindowSecondsCost.q
Global gPowerPilotCpuWindowDrainBasisMW.d
Global gPowerPilotCpuWindowDrainBasisEstimated.i
Global gPowerPilotCpuWindowDrainBasisPctPerHour.d
Global gPowerPilotCpuAverageValid.i
Global gPowerPilotCpuAverageSeconds.d
Global gPowerPilotCpuAverageTotalPercent.d
Global gPowerPilotCpuAverageMw.d
Global gPowerPilotCpuAverageSecondsCost.q
Global gLastSuspendTime.q
Global gShutdownLogged.i
Global gBatteryTestActive.i
Global gBatteryTestHasSummary.i
Global gBatteryTestStartTime.q
Global gBatteryTestEndTime.q
Global gBatteryTestLastTime.q
Global gBatteryTestLastLogTime.q
Global gBatteryTestStartPercent.d
Global gBatteryTestEndPercent.d
Global gBatteryTestStartRemainingMWh.d
Global gBatteryTestEndRemainingMWh.d
Global gBatteryTestLastRemainingMWh.d
Global gBatteryTestUsedMWh.d
Global gBatteryTestChargedMWh.d
Global gBatteryTestDischargeSeconds.q
Global gBatteryTestChargeSeconds.q
Global gBatteryTestDischargeWattSeconds.d
Global gBatteryTestChargeWattSeconds.d
Global gBatteryTestCalibrationActive.i
Global gBatteryTestCalibrationKnown.i
Global gBatteryTestVendorAuto.i
Global gBatteryTestLenovoReset.i
Global gBatteryTestLenovoSawPluggedDrain.i
Global gBatteryTestLenovoSawCharging.i
Global gBatteryTestWorkflow$
Global gBatteryTestReportPath$
Global gBatteryCompareStage.i
Global gBatteryCompareStageStart.q
Global gBatteryCompareStageEnd.q
Global gBatteryCompareOriginalUsePlans.i
Global gBatteryComparePlanGuid$
Global gBatteryCompareStandardStartMWh.d
Global gBatteryCompareStandardEndMWh.d
Global gBatteryComparePowerPilotStartMWh.d
Global gBatteryComparePowerPilotEndMWh.d
Global gBatteryCompareStandardSeconds.q
Global gBatteryComparePowerPilotSeconds.q
Global gBatteryCompareLastRefresh.q
Global gBatteryCompareLastDisplayNudge.q
Global gBatteryCompareDisplayNudgeInterval.q
Global gBatteryCompareLastBrightnessCheck.q
Global gBatteryCompareStandardEnergySaver.i = -1
Global gBatteryComparePowerPilotEnergySaver.i = -1
Global gBatteryCompareStandardBrightness.i = -1
Global gBatteryComparePowerPilotBrightness.i = -1
Global gBatteryCompareHeldBrightness.i = -1
Global gBatteryCompareRestoreBrightnessAfterPlanWorker.i
Global gBatteryCompareRestoreModePending.i
Global gBatteryCompareStandardWatts.d
Global gBatteryComparePowerPilotWatts.d
Global gBatteryCompareResultText$
Global gBatteryCpuLoadTarget.i
Global gBatteryCpuLoadStop.i
Global gBatteryCpuLoadThreadCount.i
Global gBatteryAutoDrainActive.i
Global gBatteryAutoDrainMinutes.i = 120
Global gBatteryAutoDrainEndTime.q
Global gBatteryAutoDrainLastAdjust.q
Global gBatteryAutoDrainIntegral.d
Global gBatteryAutoDrainFilteredW.d
Global gBatteryAutoDrainReason$
Global gBatteryDrainHelperTestMode.i
Global gBatteryDrainHelperTraceLastTime.q
Global gBatteryLastSampleRemainingMWh.d
Global gBatteryFlatSampleCount.i
Global gBatteryStableFullMWh.d
Global gBatteryStableDesignMWh.d
Global gBatteryStableWearPercent.d
Global gBatteryCapacityCandidateMWh.d
Global gBatteryCapacityCandidateStartTime.q
Global gBatteryCapacityCandidateCount.i
Global gBatteryCapacityRecalibrationDetected.i
Global gBatteryScreenOffEstimate.BatteryPowerEstimate
Global gBatteryLowBrightnessEstimate.BatteryPowerEstimate
Global gBatteryActiveEstimate.BatteryPowerEstimate
Global gBatteryHighLoadEstimate.BatteryPowerEstimate
Global gBatteryNormalEstimate.BatteryPowerEstimate
Global gSingleInstanceMutex.i
Global Dim gBatteryCpuLoadThreads.i(63)
Global Dim gBatteryGraph.BatteryGraphPoint(#BatteryGraphMaxPoints - 1)
Global gBatteryGraphCount.i
Global Dim gBatteryAverageBreakTime.q(#BatteryGraphMaxPoints - 1)
Global gBatteryAverageBreakCount.i
Global Dim gBatteryAppBreakTime.q(#BatteryGraphMaxPoints - 1)
Global gBatteryAppBreakCount.i
Global Dim gBatteryEvents.BatteryEventPoint(#BatteryGraphMaxPoints - 1)
Global gBatteryEventCount.i
Global Dim gPowerPilotUsePoints.PowerPilotUsePoint(#PowerPilotUseMaxPoints - 1)
Global gPowerPilotUsePointCount.i
Global gIntroOverview.i
Global gIntroPlans.i
Global gFrameProcessor.i
Global gFrameState.i
Global gFrameOverviewBattery.i
Global gFrameStartup.i
Global gFrameManagedPlans.i
Global gFramePlanSettings.i
Global gFrameEnergySaver.i
Global gFrameLowBatteryGuard.i
Global gFrameBatteryStatus.i
Global gFrameBatteryEstimate.i
Global gFrameBatteryGraph.i
Global gFrameBatterySettings.i
Global gWindowPreparingForDisplay.i
Global NewList gUiLayout.UiChildLayout()
Global NewList gUiBoldHwnds.i()
Global NewList gThemePageContainers.i()
Global NewList gThemeFrames.ThemeFrameLayout()
Global NewMap gThemePageOldProc.i()

; Windows scheme cache maps both directions because UI refreshes often need
; names while plan application paths usually need GUIDs.
Global NewMap gSchemeGuidByName.s()
Global NewMap gSchemeNameByGuid.s()

Declare RefreshDisplay(force.i = #False)
Declare RefreshPlanList(force.i = #False)
Declare RefreshPlanEditor()
Declare ApplySettingsToGui()
Declare SaveSettingsFromGui()
Declare SaveSettings()
Declare.i CaptureBatteryLogColumnWidths(saveIfChanged.i = #False)
Declare ApplyBatteryLogColumnWidths()
Declare RefreshBattery(force.i = #False, forceLog.i = #False, powerChange.i = #False)
Declare RefreshBatteryDisplay()
Declare UpdateDependentSettingControls()
Declare DrawBatteryGraph()
Declare RefreshPowerPilotDrawDisplay()
Declare RefreshPowerUseDetails()
Declare RefreshBatteryLogPreview()
Declare.s FormatBatteryLogLine(line$)
Declare ShowLogPage(first.i, latest.i)
Declare RefreshBatteryTest()
Declare RefreshBatteryTestDisplay()
Declare.s GetActiveSchemeGuid()
Declare.s GetSchemeNameByGuid(schemeGuid$, forceRefresh.i = #False)
Declare StartBatteryTestLog()
Declare StartBatteryCompareTest()
Declare.i BatteryCompareIdleMinutesFromGui(updateGui.i = #True)
Declare.i BatteryCompareMeasureMinutesFromGui(updateGui.i = #True)
Declare.i BatteryCompareIdleSeconds()
Declare.i BatteryCompareMeasureSeconds()
Declare.i BatteryCompareTotalMinutes()
Declare SaveBatteryCompareTimingFromGui()
Declare SetPowerPilotExecutionState(flags.i)
Declare ApplyScreenAwakeRuntime(logChange.i = #False)
Declare SaveScreenAwakeModeFromGui()
Declare RunQueuedScreenAwakeModeChange()
Declare ScheduleScreenAwakeNudgeTimer()
Declare NudgeScreenAwakeDisplayIdle()
Declare ResetBatteryCompareDisplayIdle()
Declare AbortBatteryCompareTest(reason$)
Declare StartLenovoCalibrationReset()
Declare EndBatteryTestLog()
Declare CancelBatteryCompareTest()
Declare ResetBatteryCompareState()
Declare UpdateBatteryCompareTest()
Declare LayoutBatteryCompareWindow()
Declare ApplyBatteryCompareWindowTheme()
Declare ShowProcessHandlingWindow()
Declare LayoutProcessHandlingWindow()
Declare ApplyProcessHandlingWindowTheme()
Declare LayoutProcessHandlingSpinner()
Declare ProcessHandlingSpinnerPulse()
Declare SetProcessHandlingSpinner(active.i)
Declare.i RunProcessEcoWorker()
Declare.i EnsureProcessEcoWorker()
Declare StopProcessEcoWorker()
Declare.s ProcessEcoWorkerStatusText()
Declare StartProcessHandlingScan()
Declare FinishProcessHandlingScan()
Declare HandleProcessHandlingListChange()
Declare DrawProcessHandlingCanvas()
Declare ClampProcessHandlingScroll()
Declare.i ProcessHandlingCanvasColumnAt(x.i)
Declare.i ProcessHandlingCanvasDisplayRowAt(y.i)
Declare ProcessHandlingCanvasWheel(delta.i)
Declare StartHighCpuBatterySaverThrottleScan(force.i = #False)
Declare FinishHighCpuBatterySaverThrottleScan()
Declare ShowThemedInfo(message$)
Declare LayoutThemedNoticeWindow()
Declare ApplyThemedNoticeWindowTheme()
Declare SubclassThemePage(hwnd.i)
Declare CopyBatteryTestReport()
Declare OpenLatestBatteryTestReport()
Declare StepBatteryCpuLoad()
Declare StartAutoDrainTarget()
Declare ToggleAutoDrainTarget()
Declare UpdateAutoDrainTarget(force.i = #False)
Declare StopBatteryCpuLoad(logEvent.i = #True)
Declare SetBatteryDrainHelperTestMode(enabled.i)
Declare WriteBatteryDrainHelperTrace(reason$, targetMinutes.d, currentMinutes.d, errorMinutes.d, measuredW.d, usableMWh.d, selectedLoad.i, force.i = #False, targetW.d = 0.0, errorW.d = 0.0, phase$ = "")
Declare RefreshBatteryCpuLoadDisplay()
Declare.i BatteryCalibrationTargetMinutesFromGui(updateGui.i = #True)
Declare ApplyBatteryCalibrationTargetMinutes(updateActive.i = #True)
Declare SaveBatterySettingsFromGui()
Declare SaveBatteryGraphDisplaySettingsFromGui()
Declare RefreshBatterySaverSummary()
Declare.i NormalizeBatteryGraphHours(hours.i)
Declare.i BatteryGraphHoursIndex(hours.i)
Declare.i BatteryGraphHoursFromIndex(index.i)
Declare.q BatteryGraphWindowSeconds()
Declare.s BatteryGraphWindowTitle()
Declare ResetBatteryStats()
Declare CopyBatteryLogRow()
Declare CopyBatteryLogAll()
Declare ExportSettings()
Declare ImportSettings()
Declare WriteBatteryAppEvent(eventName$)
Declare WriteBatteryEvent(eventName$)
Declare.i BatteryEventIsSleepHibernate(eventName$)
Declare.s BatteryEventShortName(eventName$)
Declare.i BatteryEventDuplicateNear(timestamp.q, eventName$, windowSeconds.i = #BatteryDuplicateEventSeconds)
Declare WriteBatteryScreenEvent(eventName$)
Declare WriteBatteryEnergySaverEvent(energySaverOn.i)
Declare WriteBatteryTestRow(eventName$, includeBattery.i = #True)
Declare LogStartupPowerEvents()
Declare CleanupAppCloseShutdownEvents(bootTime.q)
Declare AutoSetInitialBatteryDrainFromLog()
Declare RefreshBatteryAnalysisNow()
Declare RefreshBatteryAnalysisSummary()
Declare DrawBatteryGraph()
Declare RefreshBatteryStatsSummary()
Declare PruneBatteryLog(force.i = #False)
Declare HidePlanListNativeHeader()
Declare ApplyToolTips()
Declare SetGadgetTextIfChanged(gadget.i, text$)
Declare RefreshActiveTimer()
Declare EnsurePowerApi()
Declare.i CurrentPowerSupplyIsBattery()
Declare.i BatteryGraphTabVisible()
Declare.i BatteryTestTabVisible()
Declare.i SetStartupRegistry(enabled.i)
Declare.i CurrentScreenBrightnessForPlanActivation()
Declare.i SetScreenBrightnessPercent(brightness.i)
Declare.i BatteryCompareBrightnessStillHeld(force.i = #False, context$ = "")
Declare.i RestoreBatteryCompareHeldBrightness()
Declare.i CreateManagedPlans()
Declare.i CreateManagedPlansFromBase(baseGuid$, forceRebase.i = #False)
Declare.i CleanupManagedPlans()
Declare.i ApplyBatterySleepFloorToManagedPlans()
Declare.i ApplyEnergySaverPolicyToManagedPlans()
Declare.i ApplyBlankScreenTimers(schemeGuid$, enable.i)
Declare TrySetSchemeValue(schemeGuid$, acMode.i, subgroup$, setting$, value.i)
Declare.i PreserveCurrentBrightnessForScheme(schemeGuid$, brightness.i = -1)
Declare.s PreferredNormalPowerPlanGuid()
Declare RememberNormalPowerPlan(schemeGuid$, schemeName$)
Declare.i RestoreNormalPowerPlanForExit()
Declare.i ApplyWindowsPowerFollow(force.i = #False)
Declare.i ActivatePlanByName(planName$)
Declare.i InstallRefresh()
Declare.i ApplyPlanFollowSettingOnce()
Declare LayoutCheckboxSpinner(checkboxGadget.i, spinnerGadget.i)
Declare DrawSpinnerCanvas(spinnerGadget.i, spinnerIndex.i, backgroundColor.i = -1)
Declare LayoutPlanFollowSpinner()
Declare DrawPlanFollowSpinner()
Declare PlanFollowBusyPulse(text$ = "")
Declare SetPlanFollowBusy(active.i, text$ = "Working")
Declare PollPlanFollowWorker()
Declare RunQueuedPlanFollowModeChange()
Declare SaveToolTipsModeFromGui()
Declare RunQueuedToolTipsModeChange()
Declare SaveAutoStartModeFromGui()
Declare RunQueuedAutoStartModeChange()
Declare SaveKeepSettingsModeFromGui()
Declare RunQueuedKeepSettingsModeChange()
Declare SaveThrottleModeFromGui()
Declare RunQueuedThrottleModeChange()
Declare SaveDeepIdleModeFromGui()
Declare RunQueuedDeepIdleModeChange()
Declare.i CleanupOldPowerPilotVersions(deleteFiles.i = #False, logEvent.i = #True)
Declare.i LogUpdateCloseIfSameExeRunning()
Declare.i LogUpdateCloseIfAnyPowerPilotRunning()
Declare.i MainWindowVisible()
Declare.i EnsureSingleInstance()
Declare.i SignalRunningInstanceToShow()
Declare.i ThemePageCallback(hwnd.i, message.i, wParam.i, lParam.i)
Declare.s RunPowerCfgCapture(arguments$)

; Quotes command arguments for RunProgram calls. The app builds its own command
; strings for powercfg and PowerShell rather than invoking a shell pipeline.
Procedure.s QuoteArgument(value$)
  ProcedureReturn Chr(34) + value$ + Chr(34)
EndProcedure

; Settings are stored per user. This is important because the installer can be
; elevated, but the tray app should run and persist settings as the local user.
Procedure.s SettingsDirectory()
  Protected path$ = GetEnvironmentVariable("APPDATA")
  If path$ = ""
    path$ = GetCurrentDirectory()
  Else
    path$ + "\" + #SettingsFolderName$
  EndIf
  ProcedureReturn path$
EndProcedure

Procedure.s SettingsPath()
  ProcedureReturn SettingsDirectory() + "\" + #SettingsFileName$
EndProcedure

Procedure EnsureSettingsDirectory()
  If FileSize(SettingsDirectory()) <> -2
    CreateDirectory(SettingsDirectory())
  EndIf
EndProcedure

Procedure RuntimeErrorHandler()
  Protected path$ = GetEnvironmentVariable("APPDATA")
  If path$ = ""
    path$ = GetCurrentDirectory()
  Else
    path$ + "\" + #SettingsFolderName$
  EndIf
  If FileSize(path$) <> -2
    CreateDirectory(path$)
  EndIf
  If CreateFile(0, path$ + "\runtime-error.txt")
    WriteStringN(0, FormatDate("%yyyy-%mm-%dd %hh:%ii:%ss", Date()))
    WriteStringN(0, "Message: " + ErrorMessage())
    WriteStringN(0, "Line: " + Str(ErrorLine()))
    WriteStringN(0, "Address: " + Str(ErrorAddress()))
    CloseFile(0)
  EndIf
  End 1
EndProcedure

Procedure.s BatteryReportDirectory()
  ProcedureReturn SettingsDirectory() + "\reports"
EndProcedure

Procedure EnsureBatteryReportDirectory()
  EnsureSettingsDirectory()
  If FileSize(BatteryReportDirectory()) <> -2
    CreateDirectory(BatteryReportDirectory())
  EndIf
EndProcedure

Procedure.s BatteryReportFileName(prefix$)
  Protected name$ = prefix$ + "_" + FormatDate("%yyyy-%mm-%dd_%hh-%ii-%ss", Date()) + ".txt"
  name$ = ReplaceString(name$, " ", "_")
  name$ = ReplaceString(name$, ",", "")
  name$ = ReplaceString(name$, ":", "-")
  ProcedureReturn name$
EndProcedure

Procedure.s LatestBatteryReportPath()
  Protected dir$ = BatteryReportDirectory()
  Protected latestPath$
  Protected latestTime.q = -1
  Protected entry$
  Protected path$
  Protected modified.q
  If FileSize(dir$) <> -2
    ProcedureReturn gBatteryTestReportPath$
  EndIf
  If ExamineDirectory(0, dir$, "*.txt")
    While NextDirectoryEntry(0)
      If DirectoryEntryType(0) = #PB_DirectoryEntry_File
        entry$ = DirectoryEntryName(0)
        path$ = dir$ + "\" + entry$
        modified = GetFileDate(path$, #PB_Date_Modified)
        If modified > latestTime
          latestTime = modified
          latestPath$ = path$
        EndIf
      EndIf
    Wend
    FinishDirectory(0)
  EndIf
  If latestPath$ <> ""
    ProcedureReturn latestPath$
  EndIf
  ProcedureReturn gBatteryTestReportPath$
EndProcedure

; Keep plan names/descriptions single-line so powercfg output parsing and list
; rows remain predictable.
Procedure.s CleanPlanText(text$)
  text$ = ReplaceString(text$, #CR$, " ")
  text$ = ReplaceString(text$, #LF$, " ")
  text$ = ReplaceString(text$, #TAB$, " ")
  While FindString(text$, "  ", 1)
    text$ = ReplaceString(text$, "  ", " ")
  Wend
  ProcedureReturn Trim(text$)
EndProcedure

; Small helper used throughout UI and settings load/save to keep user-editable
; numeric values within the ranges the rest of the code expects.
Procedure.i ClampInt(value.i, minValue.i, maxValue.i)
  If value < minValue : ProcedureReturn minValue : EndIf
  If value > maxValue : ProcedureReturn maxValue : EndIf
  ProcedureReturn value
EndProcedure

Procedure.i ClampBatteryAction(action.i)
  ProcedureReturn ClampInt(action, #BatteryActionFollowWindows, #BatteryActionShutdown)
EndProcedure

Procedure.i BatteryActionComboState(action.i)
  ProcedureReturn ClampBatteryAction(action) - #BatteryActionFollowWindows
EndProcedure

Procedure.i BatteryActionFromComboState(state.i)
  ProcedureReturn ClampInt(state, 0, #BatteryActionShutdown - #BatteryActionFollowWindows) + #BatteryActionFollowWindows
EndProcedure

Procedure.s BatteryActionName(action.i)
  Select ClampBatteryAction(action)
    Case #BatteryActionFollowWindows
      ProcedureReturn "Follow Windows"
    Case #BatteryActionSleep
      ProcedureReturn "Sleep"
    Case #BatteryActionHibernate
      ProcedureReturn "Hibernate"
    Case #BatteryActionShutdown
      ProcedureReturn "Shut down"
  EndSelect
  ProcedureReturn "Do nothing"
EndProcedure

Procedure.s EnergySaverModeName(mode.i)
  Select ClampInt(mode, #EnergySaverFollowWindows, #EnergySaverPowerPilotControlled)
    Case #EnergySaverAutomaticThreshold
      ProcedureReturn "Automatic threshold"
    Case #EnergySaverPowerPilotControlled
      ProcedureReturn "Battery plan always"
  EndSelect
  ProcedureReturn "Follow Windows"
EndProcedure

Procedure.s EnergySaverBrightnessText()
  If gSettings\EnergySaverMode = #EnergySaverFollowWindows
    ProcedureReturn "brightness follows Windows"
  EndIf
  If gSettings\EnergySaverBrightnessEnabled
    ProcedureReturn "brightness " + Str(ClampInt(gSettings\EnergySaverBrightness, 0, 100)) + "%"
  EndIf
  ProcedureReturn "brightness untouched"
EndProcedure

Procedure.s OnOffText(value.i)
  If value
    ProcedureReturn "on"
  EndIf
  ProcedureReturn "off"
EndProcedure

Procedure.s PercentOrUnknownText(value.i)
  If value >= 0 And value <= 100
    ProcedureReturn Str(value) + "%"
  EndIf
  ProcedureReturn "unknown"
EndProcedure

; Default PowerPilot Log column widths are deliberately below the full list
; width so the vertical scrollbar does not force a horizontal scrollbar.
Procedure.i BatteryLogDefaultColumnWidth(column.i)
  Select column
    Case 0 : ProcedureReturn 142
    Case 1 : ProcedureReturn 55
    Case 2 : ProcedureReturn 145
    Case 3 : ProcedureReturn 72
    Case 4 : ProcedureReturn 64
    Case 5 : ProcedureReturn 64
    Case 6 : ProcedureReturn 58
    Case 7 : ProcedureReturn 76
    Case 8 : ProcedureReturn 74
    Case 9 : ProcedureReturn 78
  EndSelect
  ProcedureReturn 60
EndProcedure

; Store user-resized log column widths in named fields instead of an array so
; settings.ini remains simple and PureBasic's structure layout stays explicit.
Procedure.i BatteryLogColumnWidth(column.i)
  Select column
    Case 0 : ProcedureReturn ClampInt(gSettings\BatteryLogColumn0Width, 40, 240)
    Case 1 : ProcedureReturn ClampInt(gSettings\BatteryLogColumn1Width, 35, 160)
    Case 2 : ProcedureReturn ClampInt(gSettings\BatteryLogColumn2Width, 50, 260)
    Case 3 : ProcedureReturn ClampInt(gSettings\BatteryLogColumn3Width, 45, 200)
    Case 4 : ProcedureReturn ClampInt(gSettings\BatteryLogColumn4Width, 45, 180)
    Case 5 : ProcedureReturn ClampInt(gSettings\BatteryLogColumn5Width, 45, 180)
    Case 6 : ProcedureReturn ClampInt(gSettings\BatteryLogColumn6Width, 35, 160)
    Case 7 : ProcedureReturn ClampInt(gSettings\BatteryLogColumn7Width, 50, 180)
    Case 8 : ProcedureReturn ClampInt(gSettings\BatteryLogColumn8Width, 50, 180)
    Case 9 : ProcedureReturn ClampInt(gSettings\BatteryLogColumn9Width, 55, 180)
  EndSelect
  ProcedureReturn BatteryLogDefaultColumnWidth(column)
EndProcedure

Procedure SetBatteryLogColumnWidthSetting(column.i, width.i)
  width = ClampInt(width, 35, 260)
  Select column
    Case 0 : gSettings\BatteryLogColumn0Width = width
    Case 1 : gSettings\BatteryLogColumn1Width = width
    Case 2 : gSettings\BatteryLogColumn2Width = width
    Case 3 : gSettings\BatteryLogColumn3Width = width
    Case 4 : gSettings\BatteryLogColumn4Width = width
    Case 5 : gSettings\BatteryLogColumn5Width = width
    Case 6 : gSettings\BatteryLogColumn6Width = width
    Case 7 : gSettings\BatteryLogColumn7Width = width
    Case 8 : gSettings\BatteryLogColumn8Width = width
    Case 9 : gSettings\BatteryLogColumn9Width = width
  EndSelect
EndProcedure

; Populate one of the three fixed in-memory plan definitions.
Procedure AddPlan(index.i, name$, description$, acEpp.i, acBoost.i, acState.i, acFreq.i, acCooling.i, dcEpp.i, dcBoost.i, dcState.i, dcFreq.i, dcCooling.i)
  gPlans(index)\Name = CleanPlanText(name$)
  gPlans(index)\Description = CleanPlanText(description$)
  gPlans(index)\AcEpp = acEpp
  gPlans(index)\AcBoostMode = acBoost
  gPlans(index)\AcMaxState = acState
  gPlans(index)\AcFreqMHz = acFreq
  gPlans(index)\AcCooling = acCooling
  gPlans(index)\DcEpp = dcEpp
  gPlans(index)\DcBoostMode = dcBoost
  gPlans(index)\DcMaxState = dcState
  gPlans(index)\DcFreqMHz = dcFreq
  gPlans(index)\DcCooling = dcCooling
EndProcedure

; Defaults are conservative: Maximum favors plugged-in performance, Balanced
; mirrors Windows Balanced, and Battery uses a deliberately slow-use profile.
; Modern CPUs are fast enough that a modest cap can save spikes without making
; ordinary battery work unpleasant.
Procedure LoadDefaultPlan(index.i)
  Select index
    Case 0
      AddPlan(0, #PlanFull$, "Highest performance profile.", 0, 2, 100, 0, 1, 60, 1, 100, 0, 1)
    Case 1
      AddPlan(1, #PlanBalanced$, "Balanced daily profile.", 33, 1, 100, 0, 1, 50, 0, 100, 0, 0)
    Case 2
      AddPlan(2, #PlanBattery$, "Battery-saving profile.", #BatteryPlanCrawlAcEpp, #BatteryPlanCrawlBoostMode, #BatteryPlanCrawlAcMaxState, #BatteryPlanCrawlAcFreqMHz, #BatteryPlanCrawlCooling, #BatteryPlanCrawlDcEpp, #BatteryPlanCrawlBoostMode, #BatteryPlanCrawlDcMaxState, #BatteryPlanCrawlDcFreqMHz, #BatteryPlanCrawlCooling)
  EndSelect
EndProcedure

Procedure LoadDefaultPlans()
  LoadDefaultPlan(0)
  LoadDefaultPlan(1)
  LoadDefaultPlan(2)
EndProcedure

; Return -1 for unknown names so callers can fall back to Balanced.
Procedure.i PlanIndexByName(planName$)
  Protected i.i
  If planName$ = "" : ProcedureReturn -1 : EndIf
  For i = 0 To 2
    If LCase(gPlans(i)\Name) = LCase(planName$)
      ProcedureReturn i
    EndIf
  Next
  ProcedureReturn -1
EndProcedure

; Persisted plan selection is normalized because old or hand-edited settings can
; refer to plans that no longer exist in the fixed three-plan model.
Procedure.s NormalizePlanName(planName$)
  Protected index.i = PlanIndexByName(planName$)
  If index >= 0
    ProcedureReturn gPlans(index)\Name
  EndIf
  ProcedureReturn #PlanBalanced$
EndProcedure

; PowerPilot cleans both current and prototype-owned plans, but never arbitrary
; user-created Windows plans.
Procedure.i IsManagedPlanName(planName$)
  If PlanIndexByName(planName$) >= 0 : ProcedureReturn #True : EndIf
  Select LCase(planName$)
    Case "powerpilot", "powerpilot battery saver", "powerpilot plugged in", "powerpilot full power"
      ProcedureReturn #True
    Case "powerpilot cool 12w", "powerpilot cool 15w", "powerpilot cool 18w", "powerpilot cool 21w", "powerpilot cool 24w"
      ProcedureReturn #True
    Case "codex battery saver", "codex plugged in", "codex full power"
      ProcedureReturn #True
    Case "codex gamecool 12w", "codex gamecool 15w", "codex gamecool 18w", "codex gamecool 21w", "codex gamecool 24w"
      ProcedureReturn #True
  EndSelect
  ProcedureReturn #False
EndProcedure

; Convert Windows overlay GUIDs into the fixed PowerPilot plan target.
Procedure.i IsEfficiencyPowerMode(guid$)
  ProcedureReturn Bool(LCase(guid$) = #PowerModeEfficiency$)
EndProcedure

; Map the active Windows overlay to user-facing text for the Overview tab.
Procedure.s PowerModeTextFromGuid(guid$)
  Select LCase(guid$)
    Case #PowerModeEfficiency$
      ProcedureReturn "Best power efficiency"
    Case #PowerModePerformance$
      ProcedureReturn "Best performance"
    Case #PowerModeBalanced$
      ProcedureReturn "Balanced"
  EndSelect
  ProcedureReturn ""
EndProcedure

; Map the active Windows overlay directly to the fixed plan PowerPilot should
; activate while following Windows power mode.
Procedure.s TargetPlanForPowerModeGuid(guid$)
  Select LCase(guid$)
    Case #PowerModeEfficiency$
      ProcedureReturn #PlanBattery$
    Case #PowerModePerformance$
      ProcedureReturn #PlanFull$
    Case #PowerModeBalanced$
      ProcedureReturn #PlanBalanced$
  EndSelect
  ProcedureReturn ""
EndProcedure

; When creating plans from a user-selected base plan, use the base plan name as
; a hint for which PowerPilot plan should become active.
Procedure.s TargetPlanForWindowsPlan(planName$)
  Protected lower$ = LCase(planName$)
  Static ecoPattern.i
  If PlanIndexByName(planName$) >= 0 : ProcedureReturn NormalizePlanName(planName$) : EndIf
  ; Match Eco as a label. Both "Recommended" and "Recording" contain "eco".
  If FindString(lower$, "eco")
    If Not ecoPattern : ecoPattern = CreateRegularExpression(#PB_Any, "(^|[^a-z0-9])eco(nomy)?($|[^a-z0-9])") : EndIf
    If ecoPattern And MatchRegularExpression(ecoPattern, lower$) : ProcedureReturn #PlanBattery$ : EndIf
  EndIf
  If FindString(lower$, "power saver", 1) Or FindString(lower$, "powersaver", 1) Or FindString(lower$, "efficiency", 1) Or FindString(lower$, "efficient", 1) Or FindString(lower$, "energy saver", 1) Or FindString(lower$, "battery saver", 1)
    ProcedureReturn #PlanBattery$
  EndIf
  If FindString(lower$, "balanced", 1)
    ProcedureReturn #PlanBalanced$
  EndIf
  If FindString(lower$, "ultimate", 1) Or FindString(lower$, "maximum", 1) Or FindString(lower$, "high performance", 1) Or FindString(lower$, "performance", 1)
    ProcedureReturn #PlanFull$
  EndIf
  ProcedureReturn #PlanBalanced$
EndProcedure

; Guard rails for every power-plan value that can be imported, edited, or read
; from older settings files.
Procedure ClampPlanValues(*plan.PlanDefinition)
  *plan\AcEpp = ClampInt(*plan\AcEpp, 0, 100)
  *plan\DcEpp = ClampInt(*plan\DcEpp, 0, 100)
  *plan\AcBoostMode = ClampInt(*plan\AcBoostMode, 0, 6)
  *plan\DcBoostMode = ClampInt(*plan\DcBoostMode, 0, 6)
  *plan\AcMaxState = ClampInt(*plan\AcMaxState, 1, 100)
  *plan\DcMaxState = ClampInt(*plan\DcMaxState, 1, 100)
  *plan\AcFreqMHz = ClampInt(*plan\AcFreqMHz, 0, 6000)
  *plan\DcFreqMHz = ClampInt(*plan\DcFreqMHz, 0, 6000)
  *plan\AcCooling = ClampInt(*plan\AcCooling, 0, 1)
  *plan\DcCooling = ClampInt(*plan\DcCooling, 0, 1)
EndProcedure

; Used by migrations to detect old default profiles. If the user has changed a
; profile, migration leaves that edited plan alone.
Procedure.i PlanMatchesValues(*plan.PlanDefinition, acEpp.i, acBoost.i, acState.i, acFreq.i, acCooling.i, dcEpp.i, dcBoost.i, dcState.i, dcFreq.i, dcCooling.i)
  If *plan\AcEpp <> acEpp : ProcedureReturn #False : EndIf
  If *plan\AcBoostMode <> acBoost : ProcedureReturn #False : EndIf
  If *plan\AcMaxState <> acState : ProcedureReturn #False : EndIf
  If *plan\AcFreqMHz <> acFreq : ProcedureReturn #False : EndIf
  If *plan\AcCooling <> acCooling : ProcedureReturn #False : EndIf
  If *plan\DcEpp <> dcEpp : ProcedureReturn #False : EndIf
  If *plan\DcBoostMode <> dcBoost : ProcedureReturn #False : EndIf
  If *plan\DcMaxState <> dcState : ProcedureReturn #False : EndIf
  If *plan\DcFreqMHz <> dcFreq : ProcedureReturn #False : EndIf
  If *plan\DcCooling <> dcCooling : ProcedureReturn #False : EndIf
  ProcedureReturn #True
EndProcedure

; Settings upgrades are intentionally narrow. Only old unchanged defaults are
; refreshed, avoiding accidental overwrites of user tuning.
Procedure.i UpgradeSettingsIfNeeded(savedVersion.i)
  Protected upgraded.i
  If savedVersion < 2
    If PlanMatchesValues(@gPlans(2), 85, 0, 70, 2500, 0, 95, 0, 60, 1800, 0)
      LoadDefaultPlan(2)
      upgraded = #True
    EndIf
  EndIf
  If savedVersion < 5
    If PlanMatchesValues(@gPlans(0), 5, 2, 100, 0, 1, 60, 1, 100, 0, 1)
      LoadDefaultPlan(0)
      upgraded = #True
    EndIf
    If PlanMatchesValues(@gPlans(1), 55, 1, 85, 0, 1, 75, 1, 80, 0, 1)
      LoadDefaultPlan(1)
      upgraded = #True
    EndIf
  EndIf
  If savedVersion < 10
    If gSettings\BatteryLogColumn8Width <= 0
      gSettings\BatteryLogColumn8Width = BatteryLogDefaultColumnWidth(8)
      upgraded = #True
    EndIf
    If gSettings\BatteryLogColumn9Width <= 0
      gSettings\BatteryLogColumn9Width = BatteryLogDefaultColumnWidth(9)
      upgraded = #True
    EndIf
  EndIf
  If savedVersion < 11 And gSettings\BatteryRefreshSeconds = 120
    gSettings\BatteryRefreshSeconds = #BatteryDefaultRefreshSeconds
    upgraded = #True
  EndIf
  If savedVersion < 12 And gSettings\BatteryRefreshSeconds = 30
    gSettings\BatteryRefreshSeconds = #BatteryDefaultRefreshSeconds
    upgraded = #True
  EndIf
  If savedVersion < 15 And gSettings\BatteryMinPercent = 1
    gSettings\BatteryMinPercent = 0
    upgraded = #True
  EndIf
  If savedVersion < 17 And gSettings\BatteryCalibrationDrainMinutes <= 0
    gSettings\BatteryCalibrationDrainMinutes = #BatteryCalibrationDefaultDrainMinutes
    upgraded = #True
  EndIf
  If savedVersion > 0 And savedVersion < 19
    gSettings\BatteryCriticalPercent = ClampInt(gSettings\BatteryMinPercent, 1, 99)
    gSettings\BatteryLowWarningPercent = ClampInt(gSettings\BatteryCriticalPercent + 1, 1, 100)
    If gSettings\BatteryReservePercent < gSettings\BatteryCriticalPercent
      gSettings\BatteryReservePercent = ClampInt(gSettings\BatteryLowWarningPercent, gSettings\BatteryCriticalPercent, 100)
    EndIf
    upgraded = #True
  EndIf
  If savedVersion > 0 And savedVersion < 20
    ; Tighten only the old untouched Battery default. If the user already tuned
    ; the Battery profile, preserve it exactly and apply only the hidden plan
    ; policy from ConfigureScheme during the next refresh/install.
    If PlanMatchesValues(@gPlans(2), 90, 0, 65, 2200, 0, 98, 0, 55, 1600, 0)
      LoadDefaultPlan(2)
      upgraded = #True
    EndIf
  EndIf
  If savedVersion > 0 And savedVersion < 26
    If gSettings\EnergySaverMode = 1
      gSettings\EnergySaverMode = #EnergySaverPowerPilotControlled
      upgraded = #True
    EndIf
  EndIf
  If savedVersion > 0 And savedVersion < 28
    If gSettings\BatteryRefreshSeconds < #BatteryDefaultRefreshSeconds
      gSettings\BatteryRefreshSeconds = #BatteryDefaultRefreshSeconds
      upgraded = #True
    EndIf
  EndIf
  If savedVersion > 0 And savedVersion < 30
    ; Replace the old untouched Battery CPU cap profile with the Windows Power
    ; Saver-style active-idle default. User-tuned Battery plans are preserved.
    If PlanMatchesValues(@gPlans(2), 90, 0, 65, 2200, 0, 100, 0, 30, 1100, 0)
      LoadDefaultPlan(2)
      upgraded = #True
    EndIf
  EndIf
  If savedVersion > 0 And savedVersion < 31
    ; Replace the short-lived Power Saver clone with a foreground-efficient
    ; Battery profile.
    If PlanMatchesValues(@gPlans(2), 60, 2, 100, 0, 0, 60, 2, 100, 0, 0)
      LoadDefaultPlan(2)
      upgraded = #True
    EndIf
  EndIf
  If savedVersion > 0 And savedVersion < 32
    ; v31 introduced Efficient Enabled boost, but older UI clamping limited the
    ; saved/default value to Aggressive. Migrate that exact untouched profile.
    If PlanMatchesValues(@gPlans(2), 60, 2, 100, 0, 0, 80, 2, 100, 0, 0)
      LoadDefaultPlan(2)
      upgraded = #True
    EndIf
  EndIf
  If savedVersion > 0 And savedVersion < 34
    ; v34 makes the default Battery profile intentionally slow on battery.
    ; Version 33 existed briefly without a matching migration, so this catches
    ; older local settings that were stamped before the crawl profile landed.
    ; User-tuned plans are preserved; only the untouched v32 default migrates.
    If PlanMatchesValues(@gPlans(2), 60, 3, 100, 0, 0, 80, 3, 100, 0, 0)
      LoadDefaultPlan(2)
      upgraded = #True
    EndIf
  EndIf
  If gSettings\SettingsVersion <> #SettingsVersion
    gSettings\SettingsVersion = #SettingsVersion
    upgraded = #True
  EndIf
  ProcedureReturn upgraded
EndProcedure

; Load defaults first, then overlay settings.ini. That makes missing keys safe
; and keeps new settings backward compatible with older installed versions.
Procedure LoadSettings()
  Protected i.i
  Protected savedVersion.i = 0
  Protected upgraded.i
  LoadDefaultPlans()
  gSettings\AutoStartWithApp = #True
  gSettings\UsePowerPilotPlans = #True
  gSettings\KeepSettingsOnReinstall = #False
  gSettings\ThrottleMaintenance = #True
  gSettings\DeepIdleSaver = #True
  gSettings\KeepScreenAwake = #False
  gSettings\EnergySaverMode = #EnergySaverFollowWindows
  gSettings\EnergySaverThreshold = #EnergySaverWindowsThreshold
  gSettings\EnergySaverBrightnessEnabled = #True
  gSettings\EnergySaverBrightness = #EnergySaverDefaultBrightness
  gSettings\BatteryFollowWindowsLevels = #True
  gSettings\BatteryLowWarningPercent = #BatteryLowWarningDefaultPercent
  gSettings\BatteryReservePercent = #BatteryReserveDefaultPercent
  gSettings\BatteryLowAction = #BatteryActionFollowWindows
  gSettings\BatteryCriticalPercent = #BatteryCriticalDefaultPercent
  gSettings\BatteryCriticalAction = #BatteryActionFollowWindows
  gSettings\RestoreNormalPlanOnExit = #True
  gSettings\ShowToolTips = #True
  gSettings\ThemeMode = #ThemeModeWindows
  gSettings\BatteryLogEnabled = #True
  gSettings\BatteryLogIntervalMinutes = #BatteryDefaultLogMinutes
  gSettings\BatteryRefreshSeconds = #BatteryDefaultRefreshSeconds
  gSettings\BatteryMinPercent = 0
  gSettings\BatteryMaxPercent = 100
  gSettings\BatteryLimiterEnabled = #False
  gSettings\BatteryLimiterMaxPercent = 80
  gSettings\BatterySmoothingMinutes = 60
  gSettings\BatteryStartupDrainPctPerHour = 12.0
  gSettings\BatteryLastDrainPctPerHour = 12.0
  gSettings\BatteryLastChargePctPerHour = 0.0
  gSettings\BatteryChargeLearningCount = 0
  gSettings\BatteryLastStaticQuery = 0
  gSettings\PowerPilotUseAverageMinutes = #PowerPilotUseAverageDefaultMinutes
  gSettings\BatteryCalibrationDrainMinutes = #BatteryCalibrationDefaultDrainMinutes
  gSettings\BatteryCompareIdleMinutes = #BatteryCompareDefaultIdleMinutes
  gSettings\BatteryCompareMeasureMinutes = #BatteryCompareDefaultMeasureMinutes
  gSettings\BatteryGraphHours = #BatteryGraphDefaultHours
  gSettings\BatteryGraphShowMarkers = #True
  gSettings\BatteryLogShowAverage = #True
  gSettings\BatteryLogShowInstant = #True
  gSettings\BatteryLogShowWindows = #True
  gSettings\BatteryLogShowConnected = #True
  gSettings\BatteryLogShowPower = #True
  gSettings\BatteryLogShowScreen = #True
  gSettings\BatteryLogShowBrightness = #True
  gSettings\BatteryLogShowEvents = #True
  gSettings\BatteryLogColumn0Width = BatteryLogDefaultColumnWidth(0)
  gSettings\BatteryLogColumn1Width = BatteryLogDefaultColumnWidth(1)
  gSettings\BatteryLogColumn2Width = BatteryLogDefaultColumnWidth(2)
  gSettings\BatteryLogColumn3Width = BatteryLogDefaultColumnWidth(3)
  gSettings\BatteryLogColumn4Width = BatteryLogDefaultColumnWidth(4)
  gSettings\BatteryLogColumn5Width = BatteryLogDefaultColumnWidth(5)
  gSettings\BatteryLogColumn6Width = BatteryLogDefaultColumnWidth(6)
  gSettings\BatteryLogColumn7Width = BatteryLogDefaultColumnWidth(7)
  gSettings\BatteryLogColumn8Width = BatteryLogDefaultColumnWidth(8)
  gSettings\BatteryLogColumn9Width = BatteryLogDefaultColumnWidth(9)
  gSettings\SettingsVersion = #SettingsVersion
  gSettings\LastPlan = #PlanBalanced$

  If OpenPreferences(SettingsPath())
    savedVersion = ReadPreferenceInteger("SettingsVersion", 0)
    gSettings\SettingsVersion = savedVersion
    gSettings\AutoStartWithApp = ReadPreferenceInteger("AutoStartWithApp", gSettings\AutoStartWithApp)
    gSettings\UsePowerPilotPlans = ReadPreferenceInteger("UsePowerPilotPlans", gSettings\UsePowerPilotPlans)
    gSettings\KeepSettingsOnReinstall = ReadPreferenceInteger("KeepSettingsOnReinstall", gSettings\KeepSettingsOnReinstall)
    gSettings\ThrottleMaintenance = ReadPreferenceInteger("ThrottleMaintenance", gSettings\ThrottleMaintenance)
    gSettings\DeepIdleSaver = ReadPreferenceInteger("DeepIdleSaver", gSettings\DeepIdleSaver)
    gSettings\KeepScreenAwake = ReadPreferenceInteger("KeepScreenAwake", gSettings\KeepScreenAwake)
    gSettings\EnergySaverMode = ReadPreferenceInteger("EnergySaverMode", gSettings\EnergySaverMode)
    gSettings\EnergySaverThreshold = ReadPreferenceInteger("EnergySaverThreshold", gSettings\EnergySaverThreshold)
    gSettings\EnergySaverBrightnessEnabled = ReadPreferenceInteger("EnergySaverBrightnessEnabled", gSettings\EnergySaverBrightnessEnabled)
    gSettings\EnergySaverBrightness = ReadPreferenceInteger("EnergySaverBrightness", gSettings\EnergySaverBrightness)
    gSettings\BatteryFollowWindowsLevels = ReadPreferenceInteger("BatteryFollowWindowsLevels", gSettings\BatteryFollowWindowsLevels)
    gSettings\BatteryLowWarningPercent = ReadPreferenceInteger("BatteryLowWarningPercent", gSettings\BatteryLowWarningPercent)
    gSettings\BatteryReservePercent = ReadPreferenceInteger("BatteryReservePercent", gSettings\BatteryReservePercent)
    gSettings\BatteryLowAction = ReadPreferenceInteger("BatteryLowAction", gSettings\BatteryLowAction)
    gSettings\BatteryCriticalPercent = ReadPreferenceInteger("BatteryCriticalPercent", gSettings\BatteryCriticalPercent)
    gSettings\BatteryCriticalAction = ReadPreferenceInteger("BatteryCriticalAction", gSettings\BatteryCriticalAction)
    gSettings\RestoreNormalPlanOnExit = ReadPreferenceInteger("RestoreNormalPlanOnExit", gSettings\RestoreNormalPlanOnExit)
    gSettings\ShowToolTips = ReadPreferenceInteger("ShowToolTips", gSettings\ShowToolTips)
    gSettings\ThemeMode = ReadPreferenceInteger("ThemeMode", gSettings\ThemeMode)
    gSettings\BatteryLogEnabled = ReadPreferenceInteger("BatteryLogEnabled", gSettings\BatteryLogEnabled)
    gSettings\BatteryLogIntervalMinutes = ReadPreferenceInteger("BatteryLogIntervalMinutes", gSettings\BatteryLogIntervalMinutes)
    gSettings\BatteryRefreshSeconds = ReadPreferenceInteger("BatteryRefreshSeconds", gSettings\BatteryRefreshSeconds)
    gSettings\BatteryMinPercent = ReadPreferenceInteger("BatteryMinPercent", gSettings\BatteryMinPercent)
    gSettings\BatteryMaxPercent = ReadPreferenceInteger("BatteryMaxPercent", gSettings\BatteryMaxPercent)
    gSettings\BatteryLimiterEnabled = ReadPreferenceInteger("BatteryLimiterEnabled", gSettings\BatteryLimiterEnabled)
    gSettings\BatteryLimiterMaxPercent = ReadPreferenceInteger("BatteryLimiterMaxPercent", gSettings\BatteryLimiterMaxPercent)
    gSettings\BatterySmoothingMinutes = ReadPreferenceInteger("BatterySmoothingMinutes", gSettings\BatterySmoothingMinutes)
    gSettings\BatteryStartupDrainPctPerHour = ValD(ReadPreferenceString("BatteryStartupDrainPctPerHour", StrD(gSettings\BatteryStartupDrainPctPerHour, 2)))
    gSettings\BatteryLastDrainPctPerHour = ValD(ReadPreferenceString("BatteryLastDrainPctPerHour", StrD(gSettings\BatteryLastDrainPctPerHour, 2)))
    gSettings\BatteryLastChargePctPerHour = ValD(ReadPreferenceString("BatteryLastChargePctPerHour", StrD(gSettings\BatteryLastChargePctPerHour, 2)))
    gSettings\BatteryChargeLearningCount = ReadPreferenceInteger("BatteryChargeLearningCount", gSettings\BatteryChargeLearningCount)
    gSettings\BatteryLastStaticQuery = Val(ReadPreferenceString("BatteryLastStaticQuery", Str(gSettings\BatteryLastStaticQuery)))
    gSettings\PowerPilotUseAverageMinutes = ReadPreferenceInteger("PowerPilotUseAverageMinutes", gSettings\PowerPilotUseAverageMinutes)
    gSettings\BatteryCalibrationDrainMinutes = ReadPreferenceInteger("BatteryCalibrationDrainMinutes", gSettings\BatteryCalibrationDrainMinutes)
    gSettings\BatteryCompareIdleMinutes = ReadPreferenceInteger("BatteryCompareIdleMinutes", gSettings\BatteryCompareIdleMinutes)
    gSettings\BatteryCompareMeasureMinutes = ReadPreferenceInteger("BatteryCompareMeasureMinutes", gSettings\BatteryCompareMeasureMinutes)
    gSettings\BatteryGraphHours = ReadPreferenceInteger("BatteryGraphHours", gSettings\BatteryGraphHours)
    gSettings\BatteryGraphShowMarkers = ReadPreferenceInteger("BatteryGraphShowMarkers", gSettings\BatteryGraphShowMarkers)
    gSettings\BatteryLogShowAverage = ReadPreferenceInteger("BatteryLogShowAverage", gSettings\BatteryLogShowAverage)
    gSettings\BatteryLogShowInstant = ReadPreferenceInteger("BatteryLogShowInstant", gSettings\BatteryLogShowInstant)
    gSettings\BatteryLogShowWindows = ReadPreferenceInteger("BatteryLogShowWindows", gSettings\BatteryLogShowWindows)
    gSettings\BatteryLogShowConnected = ReadPreferenceInteger("BatteryLogShowConnected", gSettings\BatteryLogShowConnected)
    gSettings\BatteryLogShowPower = ReadPreferenceInteger("BatteryLogShowPower", gSettings\BatteryLogShowPower)
    gSettings\BatteryLogShowScreen = ReadPreferenceInteger("BatteryLogShowScreen", gSettings\BatteryLogShowScreen)
    gSettings\BatteryLogShowBrightness = ReadPreferenceInteger("BatteryLogShowBrightness", gSettings\BatteryLogShowBrightness)
    gSettings\BatteryLogShowEvents = ReadPreferenceInteger("BatteryLogShowEvents", gSettings\BatteryLogShowEvents)
    gSettings\BatteryLogColumn0Width = ReadPreferenceInteger("BatteryLogColumn0Width", gSettings\BatteryLogColumn0Width)
    gSettings\BatteryLogColumn1Width = ReadPreferenceInteger("BatteryLogColumn1Width", gSettings\BatteryLogColumn1Width)
    gSettings\BatteryLogColumn2Width = ReadPreferenceInteger("BatteryLogColumn2Width", gSettings\BatteryLogColumn2Width)
    gSettings\BatteryLogColumn3Width = ReadPreferenceInteger("BatteryLogColumn3Width", gSettings\BatteryLogColumn3Width)
    gSettings\BatteryLogColumn4Width = ReadPreferenceInteger("BatteryLogColumn4Width", gSettings\BatteryLogColumn4Width)
    gSettings\BatteryLogColumn5Width = ReadPreferenceInteger("BatteryLogColumn5Width", gSettings\BatteryLogColumn5Width)
    gSettings\BatteryLogColumn6Width = ReadPreferenceInteger("BatteryLogColumn6Width", gSettings\BatteryLogColumn6Width)
    gSettings\BatteryLogColumn7Width = ReadPreferenceInteger("BatteryLogColumn7Width", gSettings\BatteryLogColumn7Width)
    gSettings\BatteryLogColumn8Width = ReadPreferenceInteger("BatteryLogColumn8Width", gSettings\BatteryLogColumn8Width)
    gSettings\BatteryLogColumn9Width = ReadPreferenceInteger("BatteryLogColumn9Width", gSettings\BatteryLogColumn9Width)
    gSettings\LastBootTime = Val(ReadPreferenceString("LastBootTime", Str(gSettings\LastBootTime)))
    gSettings\NormalPlanGuid = LCase(ReadPreferenceString("NormalPlanGuid", gSettings\NormalPlanGuid))
    gSettings\NormalPlanName = ReadPreferenceString("NormalPlanName", gSettings\NormalPlanName)
    gSettings\LastPlan = ReadPreferenceString("LastPlan", gSettings\LastPlan)
    ; Plan sections are stored under their visible plan names. This keeps the
    ; settings file readable and lets each plan migrate independently.
    For i = 0 To 2
      PreferenceGroup(gPlans(i)\Name)
      gPlans(i)\Description = ReadPreferenceString("Description", gPlans(i)\Description)
      gPlans(i)\AcEpp = ReadPreferenceInteger("AcEpp", gPlans(i)\AcEpp)
      gPlans(i)\AcBoostMode = ReadPreferenceInteger("AcBoostMode", gPlans(i)\AcBoostMode)
      gPlans(i)\AcMaxState = ReadPreferenceInteger("AcMaxState", gPlans(i)\AcMaxState)
      gPlans(i)\AcFreqMHz = ReadPreferenceInteger("AcFreqMHz", gPlans(i)\AcFreqMHz)
      gPlans(i)\AcCooling = ReadPreferenceInteger("AcCooling", gPlans(i)\AcCooling)
      gPlans(i)\DcEpp = ReadPreferenceInteger("DcEpp", gPlans(i)\DcEpp)
      gPlans(i)\DcBoostMode = ReadPreferenceInteger("DcBoostMode", gPlans(i)\DcBoostMode)
      gPlans(i)\DcMaxState = ReadPreferenceInteger("DcMaxState", gPlans(i)\DcMaxState)
      gPlans(i)\DcFreqMHz = ReadPreferenceInteger("DcFreqMHz", gPlans(i)\DcFreqMHz)
      gPlans(i)\DcCooling = ReadPreferenceInteger("DcCooling", gPlans(i)\DcCooling)
      PreferenceGroup("")
      ClampPlanValues(@gPlans(i))
    Next
    ClosePreferences()
  EndIf

  gSettings\LastPlan = NormalizePlanName(gSettings\LastPlan)
  gSettings\UsePowerPilotPlans = Bool(gSettings\UsePowerPilotPlans)
  gSettings\BatteryLogIntervalMinutes = ClampInt(gSettings\BatteryLogIntervalMinutes, 1, 1440)
  gSettings\BatteryRefreshSeconds = ClampInt(gSettings\BatteryRefreshSeconds, 5, 3600)
  gSettings\EnergySaverMode = ClampInt(gSettings\EnergySaverMode, #EnergySaverFollowWindows, #EnergySaverPowerPilotControlled)
  gSettings\EnergySaverThreshold = ClampInt(gSettings\EnergySaverThreshold, 0, 100)
  gSettings\EnergySaverBrightnessEnabled = Bool(gSettings\EnergySaverBrightnessEnabled)
  gSettings\EnergySaverBrightness = ClampInt(gSettings\EnergySaverBrightness, 0, 100)
  gSettings\BatteryFollowWindowsLevels = Bool(gSettings\BatteryFollowWindowsLevels)
  gSettings\BatteryCriticalPercent = ClampInt(gSettings\BatteryCriticalPercent, 1, 99)
  gSettings\BatteryLowWarningPercent = ClampInt(gSettings\BatteryLowWarningPercent, gSettings\BatteryCriticalPercent + 1, 100)
  gSettings\BatteryReservePercent = ClampInt(gSettings\BatteryReservePercent, gSettings\BatteryCriticalPercent, 100)
  gSettings\BatteryLowAction = ClampBatteryAction(gSettings\BatteryLowAction)
  gSettings\BatteryCriticalAction = ClampBatteryAction(gSettings\BatteryCriticalAction)
  gSettings\RestoreNormalPlanOnExit = Bool(gSettings\RestoreNormalPlanOnExit)
  gSettings\KeepScreenAwake = Bool(gSettings\KeepScreenAwake)
  gSettings\ThemeMode = ClampInt(gSettings\ThemeMode, #ThemeModeWindows, #ThemeModeDark)
  gSettings\BatteryMinPercent = ClampInt(gSettings\BatteryMinPercent, 0, 99)
  gSettings\BatteryMaxPercent = ClampInt(gSettings\BatteryMaxPercent, gSettings\BatteryMinPercent + 1, 100)
  gSettings\BatteryLimiterMaxPercent = ClampInt(gSettings\BatteryLimiterMaxPercent, gSettings\BatteryMinPercent + 1, 100)
  gSettings\BatterySmoothingMinutes = ClampInt(gSettings\BatterySmoothingMinutes, 5, 240)
  gSettings\PowerPilotUseAverageMinutes = ClampInt(gSettings\PowerPilotUseAverageMinutes, #PowerPilotUseAverageMinMinutes, #PowerPilotUseAverageMaxMinutes)
  gSettings\BatteryCalibrationDrainMinutes = ClampInt(gSettings\BatteryCalibrationDrainMinutes, 15, 720)
  gSettings\BatteryCompareIdleMinutes = ClampInt(gSettings\BatteryCompareIdleMinutes, #BatteryCompareMinIdleMinutes, #BatteryCompareMaxIdleMinutes)
  gSettings\BatteryCompareMeasureMinutes = ClampInt(gSettings\BatteryCompareMeasureMinutes, #BatteryCompareMinMeasureMinutes, #BatteryCompareMaxMeasureMinutes)
  gSettings\BatteryGraphHours = NormalizeBatteryGraphHours(gSettings\BatteryGraphHours)
  gSettings\BatteryGraphShowMarkers = Bool(gSettings\BatteryGraphShowMarkers)
  SetBatteryLogColumnWidthSetting(0, gSettings\BatteryLogColumn0Width)
  SetBatteryLogColumnWidthSetting(1, gSettings\BatteryLogColumn1Width)
  SetBatteryLogColumnWidthSetting(2, gSettings\BatteryLogColumn2Width)
  SetBatteryLogColumnWidthSetting(3, gSettings\BatteryLogColumn3Width)
  SetBatteryLogColumnWidthSetting(4, gSettings\BatteryLogColumn4Width)
  SetBatteryLogColumnWidthSetting(5, gSettings\BatteryLogColumn5Width)
  SetBatteryLogColumnWidthSetting(6, gSettings\BatteryLogColumn6Width)
  SetBatteryLogColumnWidthSetting(7, gSettings\BatteryLogColumn7Width)
  SetBatteryLogColumnWidthSetting(8, gSettings\BatteryLogColumn8Width)
  SetBatteryLogColumnWidthSetting(9, gSettings\BatteryLogColumn9Width)
  If gSettings\BatteryStartupDrainPctPerHour <= 0.0
    gSettings\BatteryStartupDrainPctPerHour = 12.0
  EndIf
  If gSettings\BatteryLastDrainPctPerHour <= 0.0
    gSettings\BatteryLastDrainPctPerHour = gSettings\BatteryStartupDrainPctPerHour
  EndIf
  If gSettings\BatteryLastChargePctPerHour < 0.0 Or gSettings\BatteryLastChargePctPerHour > 200.0
    gSettings\BatteryLastChargePctPerHour = 0.0
  EndIf
  gSettings\BatteryChargeLearningCount = ClampInt(gSettings\BatteryChargeLearningCount, 0, #BatteryChargeLearningCap)
  ; Clamp and migrate after reading all values so old or hand-edited settings
  ; cannot leak invalid values into UI controls or powercfg calls.
  upgraded = UpgradeSettingsIfNeeded(savedVersion)
  If upgraded
    SaveSettings()
  EndIf
EndProcedure

; Save only PowerPilot-owned settings. Windows power-plan GUIDs are intentionally
; not persisted because plans can be deleted and recreated by Windows or setup.
Procedure SaveSettings()
  Protected i.i
  CaptureBatteryLogColumnWidths(#False)
  EnsureSettingsDirectory()
  If CreatePreferences(SettingsPath())
    WritePreferenceInteger("AutoStartWithApp", Bool(gSettings\AutoStartWithApp))
    ; A comparison temporarily changes the mode in memory. Incidental saves
    ; during either stage must preserve the user's preference on disk.
    If (gBatteryTestActive And gBatteryTestWorkflow$ = "Plan comparison") Or gBatteryCompareRestoreModePending
      WritePreferenceInteger("UsePowerPilotPlans", Bool(gBatteryCompareOriginalUsePlans))
    Else
      WritePreferenceInteger("UsePowerPilotPlans", Bool(gSettings\UsePowerPilotPlans))
    EndIf
    WritePreferenceInteger("KeepSettingsOnReinstall", Bool(gSettings\KeepSettingsOnReinstall))
    WritePreferenceInteger("ThrottleMaintenance", Bool(gSettings\ThrottleMaintenance))
    WritePreferenceInteger("DeepIdleSaver", Bool(gSettings\DeepIdleSaver))
    WritePreferenceInteger("KeepScreenAwake", Bool(gSettings\KeepScreenAwake))
    WritePreferenceInteger("EnergySaverMode", ClampInt(gSettings\EnergySaverMode, #EnergySaverFollowWindows, #EnergySaverPowerPilotControlled))
    WritePreferenceInteger("EnergySaverThreshold", ClampInt(gSettings\EnergySaverThreshold, 0, 100))
    WritePreferenceInteger("EnergySaverBrightnessEnabled", Bool(gSettings\EnergySaverBrightnessEnabled))
    WritePreferenceInteger("EnergySaverBrightness", ClampInt(gSettings\EnergySaverBrightness, 0, 100))
    WritePreferenceInteger("BatteryFollowWindowsLevels", Bool(gSettings\BatteryFollowWindowsLevels))
    WritePreferenceInteger("BatteryLowWarningPercent", ClampInt(gSettings\BatteryLowWarningPercent, gSettings\BatteryCriticalPercent + 1, 100))
    WritePreferenceInteger("BatteryReservePercent", ClampInt(gSettings\BatteryReservePercent, gSettings\BatteryCriticalPercent, 100))
    WritePreferenceInteger("BatteryLowAction", ClampBatteryAction(gSettings\BatteryLowAction))
    WritePreferenceInteger("BatteryCriticalPercent", ClampInt(gSettings\BatteryCriticalPercent, 1, 99))
    WritePreferenceInteger("BatteryCriticalAction", ClampBatteryAction(gSettings\BatteryCriticalAction))
    WritePreferenceInteger("RestoreNormalPlanOnExit", Bool(gSettings\RestoreNormalPlanOnExit))
    WritePreferenceInteger("ShowToolTips", Bool(gSettings\ShowToolTips))
    WritePreferenceInteger("ThemeMode", ClampInt(gSettings\ThemeMode, #ThemeModeWindows, #ThemeModeDark))
    WritePreferenceInteger("BatteryLogEnabled", Bool(gSettings\BatteryLogEnabled))
    WritePreferenceInteger("BatteryLogIntervalMinutes", ClampInt(gSettings\BatteryLogIntervalMinutes, 1, 1440))
    WritePreferenceInteger("BatteryRefreshSeconds", ClampInt(gSettings\BatteryRefreshSeconds, 5, 3600))
    WritePreferenceInteger("BatteryMinPercent", ClampInt(gSettings\BatteryMinPercent, 0, 99))
    WritePreferenceInteger("BatteryMaxPercent", ClampInt(gSettings\BatteryMaxPercent, gSettings\BatteryMinPercent + 1, 100))
    WritePreferenceInteger("BatteryLimiterEnabled", Bool(gSettings\BatteryLimiterEnabled))
    WritePreferenceInteger("BatteryLimiterMaxPercent", ClampInt(gSettings\BatteryLimiterMaxPercent, gSettings\BatteryMinPercent + 1, 100))
    WritePreferenceInteger("BatterySmoothingMinutes", ClampInt(gSettings\BatterySmoothingMinutes, 5, 240))
    WritePreferenceString("BatteryStartupDrainPctPerHour", StrD(gSettings\BatteryStartupDrainPctPerHour, 2))
    WritePreferenceString("BatteryLastDrainPctPerHour", StrD(gSettings\BatteryLastDrainPctPerHour, 2))
    WritePreferenceString("BatteryLastChargePctPerHour", StrD(gSettings\BatteryLastChargePctPerHour, 2))
    WritePreferenceInteger("BatteryChargeLearningCount", ClampInt(gSettings\BatteryChargeLearningCount, 0, #BatteryChargeLearningCap))
    WritePreferenceString("BatteryLastStaticQuery", Str(gSettings\BatteryLastStaticQuery))
    WritePreferenceInteger("PowerPilotUseAverageMinutes", ClampInt(gSettings\PowerPilotUseAverageMinutes, #PowerPilotUseAverageMinMinutes, #PowerPilotUseAverageMaxMinutes))
    WritePreferenceInteger("BatteryCalibrationDrainMinutes", ClampInt(gSettings\BatteryCalibrationDrainMinutes, 15, 720))
    WritePreferenceInteger("BatteryCompareIdleMinutes", ClampInt(gSettings\BatteryCompareIdleMinutes, #BatteryCompareMinIdleMinutes, #BatteryCompareMaxIdleMinutes))
    WritePreferenceInteger("BatteryCompareMeasureMinutes", ClampInt(gSettings\BatteryCompareMeasureMinutes, #BatteryCompareMinMeasureMinutes, #BatteryCompareMaxMeasureMinutes))
    WritePreferenceInteger("BatteryGraphHours", NormalizeBatteryGraphHours(gSettings\BatteryGraphHours))
    WritePreferenceInteger("BatteryGraphShowMarkers", Bool(gSettings\BatteryGraphShowMarkers))
    WritePreferenceInteger("BatteryLogShowAverage", Bool(gSettings\BatteryLogShowAverage))
    WritePreferenceInteger("BatteryLogShowInstant", Bool(gSettings\BatteryLogShowInstant))
    WritePreferenceInteger("BatteryLogShowWindows", Bool(gSettings\BatteryLogShowWindows))
    WritePreferenceInteger("BatteryLogShowConnected", Bool(gSettings\BatteryLogShowConnected))
    WritePreferenceInteger("BatteryLogShowPower", Bool(gSettings\BatteryLogShowPower))
    WritePreferenceInteger("BatteryLogShowScreen", Bool(gSettings\BatteryLogShowScreen))
    WritePreferenceInteger("BatteryLogShowBrightness", Bool(gSettings\BatteryLogShowBrightness))
    WritePreferenceInteger("BatteryLogShowEvents", Bool(gSettings\BatteryLogShowEvents))
    WritePreferenceInteger("BatteryLogColumn0Width", BatteryLogColumnWidth(0))
    WritePreferenceInteger("BatteryLogColumn1Width", BatteryLogColumnWidth(1))
    WritePreferenceInteger("BatteryLogColumn2Width", BatteryLogColumnWidth(2))
    WritePreferenceInteger("BatteryLogColumn3Width", BatteryLogColumnWidth(3))
    WritePreferenceInteger("BatteryLogColumn4Width", BatteryLogColumnWidth(4))
    WritePreferenceInteger("BatteryLogColumn5Width", BatteryLogColumnWidth(5))
    WritePreferenceInteger("BatteryLogColumn6Width", BatteryLogColumnWidth(6))
    WritePreferenceInteger("BatteryLogColumn7Width", BatteryLogColumnWidth(7))
    WritePreferenceInteger("BatteryLogColumn8Width", BatteryLogColumnWidth(8))
    WritePreferenceInteger("BatteryLogColumn9Width", BatteryLogColumnWidth(9))
    WritePreferenceString("LastBootTime", Str(gSettings\LastBootTime))
    WritePreferenceString("NormalPlanGuid", LCase(gSettings\NormalPlanGuid))
    WritePreferenceString("NormalPlanName", CleanPlanText(gSettings\NormalPlanName))
    WritePreferenceInteger("SettingsVersion", #SettingsVersion)
    WritePreferenceString("LastPlan", NormalizePlanName(gSettings\LastPlan))
    ; Persist all three plan definitions, including user-edited description text
    ; and AC/DC processor behavior values.
    For i = 0 To 2
      ClampPlanValues(@gPlans(i))
      PreferenceGroup(gPlans(i)\Name)
      WritePreferenceString("Description", gPlans(i)\Description)
      WritePreferenceInteger("AcEpp", gPlans(i)\AcEpp)
      WritePreferenceInteger("AcBoostMode", gPlans(i)\AcBoostMode)
      WritePreferenceInteger("AcMaxState", gPlans(i)\AcMaxState)
      WritePreferenceInteger("AcFreqMHz", gPlans(i)\AcFreqMHz)
      WritePreferenceInteger("AcCooling", gPlans(i)\AcCooling)
      WritePreferenceInteger("DcEpp", gPlans(i)\DcEpp)
      WritePreferenceInteger("DcBoostMode", gPlans(i)\DcBoostMode)
      WritePreferenceInteger("DcMaxState", gPlans(i)\DcMaxState)
      WritePreferenceInteger("DcFreqMHz", gPlans(i)\DcFreqMHz)
      WritePreferenceInteger("DcCooling", gPlans(i)\DcCooling)
      PreferenceGroup("")
    Next
    ClosePreferences()
  EndIf
EndProcedure

; The visible bottom status field was removed. Shortened action text now becomes
; an app row in the PowerPilot Log, while the full text remains on Overview.
Procedure.s ShortStatusLogText(text$)
  Protected short$ = Trim(text$)
  short$ = ReplaceString(short$, "PowerPilot ", "")
  short$ = ReplaceString(short$, "Managed ", "")
  short$ = ReplaceString(short$, " and applied to Windows", "")
  short$ = ReplaceString(short$, " from the selected Windows plan", "")
  short$ = ReplaceString(short$, "PowerPilot log", "log", #PB_String_NoCase)
  short$ = ReplaceString(short$, "Battery log", "Log")
  short$ = ReplaceString(short$, "Settings ", "Settings ")
  short$ = ReplaceString(short$, "No PowerPilot log row to copy.", "No row to copy.")
  short$ = ReplaceString(short$, "PowerPilot log row copied.", "Row copied.")
  short$ = ReplaceString(short$, "PowerPilot CSV log copied.", "CSV copied.")
  short$ = ReplaceString(short$, "Settings export failed.", "Export failed.")
  short$ = ReplaceString(short$, "Settings import failed.", "Import failed.")
  short$ = ReplaceString(short$, "Settings exported.", "Settings exported.")
  short$ = ReplaceString(short$, "Settings imported.", "Settings imported.")
  short$ = ReplaceString(short$, "Battery stats reset.", "Stats reset.")
  short$ = ReplaceString(short$, "Tray icon unavailable. Window stays visible.", "Tray unavailable.")
  If Len(short$) > 42
    short$ = Left(short$, 39) + "..."
  EndIf
ProcedureReturn short$
EndProcedure

Procedure.s OldItemCountText(count.i, singular$)
  If count <= 0
    ProcedureReturn ""
  EndIf
  If count = 1
    ProcedureReturn "1 old " + singular$
  EndIf
  ProcedureReturn Str(count) + " old " + singular$ + "s"
EndProcedure

Procedure.s CleanupOldPowerPilotText(processes.i, files.i)
  Protected processText$ = OldItemCountText(processes, "app")
  Protected fileText$ = OldItemCountText(files, "file")
  If processText$ <> "" And fileText$ <> ""
    ProcedureReturn "Cleaned " + processText$ + ", " + fileText$
  EndIf
  If processText$ <> ""
    ProcedureReturn "Cleaned " + processText$
  EndIf
  If fileText$ <> ""
    ProcedureReturn "Cleaned " + fileText$
  EndIf
  ProcedureReturn ""
EndProcedure

; Central UI/app feedback path. This updates the Overview tab and records a
; compact app-status row in the retained CSV log when the GUI is available.
Procedure LogAction(text$)
  Protected logText$ = ShortStatusLogText(text$)
  gLastAction$ = FormatDate("%hh:%ii:%ss", Date()) + "  " + text$
  If IsGadget(#GadgetLastAction)
    SetGadgetText(#GadgetLastAction, gLastAction$)
  EndIf
  If logText$ <> ""
    WriteBatteryAppEvent(logText$)
  EndIf
EndProcedure

Procedure.i ProgramWaitTimedOut(startTick.q, timeoutMs.i)
  If timeoutMs <= 0
    ProcedureReturn #False
  EndIf
  ProcedureReturn Bool(ElapsedMilliseconds() - startTick >= timeoutMs)
EndProcedure

; Run a child process and return its exit code while draining stdout. Draining
; prevents hidden powercfg/PowerShell calls from blocking on a full output pipe.
Procedure.i RunExitCode(program$, arguments$, workingDir$ = "", timeoutMs.i = #ProgramTimeoutMs)
  Protected handle.i
  Protected code.i = -1
  Protected startTick.q
  Protected lastPulse.q
  Protected timedOut.i

  handle = RunProgram(program$, arguments$, workingDir$, #PB_Program_Open | #PB_Program_Read | #PB_Program_Hide)
  If handle
    startTick = ElapsedMilliseconds()
    lastPulse = startTick
    While ProgramRunning(handle)
      While AvailableProgramOutput(handle)
        ReadProgramString(handle)
      Wend
      If gPlanFollowBusy And ElapsedMilliseconds() - lastPulse >= 120
        PlanFollowBusyPulse()
        lastPulse = ElapsedMilliseconds()
      EndIf
      If ProgramWaitTimedOut(startTick, timeoutMs)
        timedOut = #True
        KillProgram(handle)
        Break
      EndIf
      Delay(10)
    Wend
    While AvailableProgramOutput(handle)
      ReadProgramString(handle)
    Wend
    If timedOut
      code = -2
    Else
      code = ProgramExitCode(handle)
    EndIf
    CloseProgram(handle)
  EndIf
  ProcedureReturn code
EndProcedure

; Capture stdout from small helper commands. This is used for powercfg, WMI
; PowerShell calls, and system event queries where a structured Windows API is
; either unavailable from PureBasic or too verbose for this utility.
Procedure.s RunCapture(program$, arguments$, workingDir$ = "", timeoutMs.i = #ProgramTimeoutMs, *exitCode.Integer = 0)
  Protected handle.i
  Protected output$
  Protected startTick.q
  Protected lastPulse.q

  If *exitCode : *exitCode\i = -1 : EndIf
  handle = RunProgram(program$, arguments$, workingDir$, #PB_Program_Open | #PB_Program_Read | #PB_Program_Hide)
  If handle
    startTick = ElapsedMilliseconds()
    lastPulse = startTick
    While ProgramRunning(handle)
      While AvailableProgramOutput(handle)
        output$ + ReadProgramString(handle) + #LF$
      Wend
      If gPlanFollowBusy And ElapsedMilliseconds() - lastPulse >= 120
        PlanFollowBusyPulse()
        lastPulse = ElapsedMilliseconds()
      EndIf
      If ProgramWaitTimedOut(startTick, timeoutMs)
        KillProgram(handle)
        Break
      EndIf
      Delay(10)
    Wend
    While AvailableProgramOutput(handle)
      output$ + ReadProgramString(handle) + #LF$
    Wend
    If *exitCode : *exitCode\i = ProgramExitCode(handle) : EndIf
    CloseProgram(handle)
  EndIf
  ProcedureReturn output$
EndProcedure

; Compatibility path for WMI and event-log reads.
Procedure.s PowerShellCapture(command$, timeoutMs.i = #BatteryWmiTimeoutMs)
  ProcedureReturn RunCapture("powershell.exe", "-NoProfile -ExecutionPolicy Bypass -Command " + QuoteArgument(command$), "", timeoutMs)
EndProcedure

; The retained CSV combines battery sample rows, PC power-event rows, and app
; status/lifecycle rows. It is deliberately under APPDATA for non-elevated use.
Procedure.s BatteryLogPath()
  ProcedureReturn SettingsDirectory() + "\battery-log.csv"
EndProcedure

; ISO-like timestamps sort lexically and are easy to parse from PowerShell,
; PureBasic, and spreadsheet tools.
Procedure.s IsoTimestamp(timestamp.q)
  ProcedureReturn FormatDate("%yyyy-%mm-%ddT%hh:%ii:%ss", timestamp)
EndProcedure

Procedure.s DisplayTimestamp(timestamp.q)
  ProcedureReturn FormatDate("%yyyy-%mm-%dd %hh:%ii:%ss", timestamp)
EndProcedure

Procedure.s DisplayShortTimestamp(timestamp.q)
  ProcedureReturn FormatDate("%mm-%dd %hh:%ii", timestamp)
EndProcedure

Procedure.s BatteryLogTimestampForDisplay(timestamp$)
  Protected parsed.q
  parsed = ParseDate("%yyyy-%mm-%ddT%hh:%ii:%ss", timestamp$)
  If parsed <= 0
    parsed = ParseDate("%yyyy-%mm-%dd %hh:%ii:%ss", timestamp$)
  EndIf
  If parsed > 0
    ProcedureReturn DisplayTimestamp(parsed)
  EndIf
  ProcedureReturn ReplaceString(timestamp$, "T", " ")
EndProcedure

; Keep the header stable. Older rows can have missing or legacy fields, so all
; CSV readers in this file check field counts before reading newer columns.
Procedure.s BatteryLogHeader()
  ProcedureReturn "timestamp,battery_percent,connected,charging,disconnected_battery,remaining_mwh,full_mwh,design_mwh,wear_percent,discharge_rate_mw,charge_rate_mw,runtime_minutes,average_estimate_minutes,instant_estimate_minutes,instant_drain_pct_hour,smoothed_drain_pct_hour,cycle_count,row_type,event_name,screen_event,screen_brightness_percent,energy_saver_on"
EndProcedure

Procedure EnsureBatteryLogHeaderCurrent()
  Protected path$ = BatteryLogPath()
  Protected firstLine$
  Protected text$
  If FileSize(path$) <= 0
    ProcedureReturn
  EndIf
  If ReadFile(0, path$)
    firstLine$ = ReadString(0)
    If firstLine$ = BatteryLogHeader() Or Left(firstLine$, 9) <> "timestamp"
      CloseFile(0)
      ProcedureReturn
    EndIf
    text$ = BatteryLogHeader() + #CRLF$ + ReadString(0, #PB_File_IgnoreEOL)
    If Right(text$, 1) <> #LF$ : text$ + #CRLF$ : EndIf
    CloseFile(0)
    If CreateFile(0, path$)
      WriteString(0, text$)
      CloseFile(0)
      gLogPreviewBytes = -1
    EndIf
  EndIf
EndProcedure

Procedure.s BatteryLogBrightnessText()
  If gLastScreenBrightnessPercent >= 0 And gLastScreenBrightnessPercent <= 100
    ProcedureReturn Str(gLastScreenBrightnessPercent)
  EndIf
  ProcedureReturn ""
EndProcedure

Procedure.i ShouldQueryScreenBrightness()
  ProcedureReturn Bool(LCase(gLastScreenEvent$) <> "screen off")
EndProcedure

; Return a single WMI property only when the provider returned exactly one row.
; An empty result lets each caller retain its existing compatibility fallback.
Procedure.s SingleWmiProperty(namespace$, query$, property$, expectedType.i)
  Protected locator.IWbemLocator, service.IWbemServices, rows.IEnumWbemClassObject
  Protected panel.IWbemClassObject, clsid.CLSID, iid.IID, value.VARIANT
  Protected init.l = CoInitialize_(0), result$, count.l, status.l
  Protected namespace.i, language.i, query.i
  If init < 0 And (init & $FFFFFFFF) <> $80010106 : ProcedureReturn "" : EndIf
  CLSIDFromString_("{4590F811-1D3A-11D0-891F-00AA004B2E24}", @clsid)
  IIDFromString_("{DC12A687-737F-11CF-884D-00AA004B2E24}", @iid)
  If CoCreateInstance_(@clsid, 0, #CLSCTX_INPROC_SERVER, @iid, @locator) = #S_OK
    namespace = SysAllocString_(namespace$)
    status = locator\ConnectServer(namespace, 0, 0, 0, 0, 0, 0, @service)
    SysFreeString_(namespace)
    locator\Release()
    If status = #S_OK
      ; Local WMI uses the calling user's identity (WinNT, call, impersonate).
      CoSetProxyBlanket_(service, 10, 0, 0, 3, 3, 0, 0)
      language = SysAllocString_("WQL")
      query = SysAllocString_(query$)
      status = service\ExecQuery(language, query, $30, 0, @rows)
      SysFreeString_(query)
      SysFreeString_(language)
      If status = #S_OK
        If rows\Next(150, 1, @panel, @count) = #S_OK And count = 1
          If panel\Get(@property$, 0, @value, 0, 0) = #S_OK
            If value\vt = expectedType
              Select expectedType
                Case #VT_UI1
                  result$ = Str(value\bVal)
                Case #VT_BSTR
                  If value\bstrVal : result$ = PeekS(value\bstrVal) : EndIf
              EndSelect
            EndIf
            VariantClear_(@value)
          EndIf
          panel\Release()
          panel = 0
          If rows\Next(150, 1, @panel, @count) <> 1 ; WBEM_S_FALSE means end of enumeration.
            result$ = ""
          EndIf
          If panel : panel\Release() : EndIf
        EndIf
        rows\Release()
      EndIf
      service\Release()
    EndIf
  EndIf
  If init >= 0 : CoUninitialize_() : EndIf
  ProcedureReturn result$
EndProcedure

Procedure.i SinglePanelBrightness()
  Protected brightness$ = SingleWmiProperty("ROOT\WMI", "SELECT CurrentBrightness FROM WmiMonitorBrightness", "CurrentBrightness", #VT_UI1)
  If brightness$ = "" Or Val(brightness$) > 100 : ProcedureReturn -1 : EndIf
  ProcedureReturn Val(brightness$)
EndProcedure

; Laptop-panel brightness is sampled only when a normal retained CSV row is
; written. Match WmiMonitorBrightness to WmiMonitorConnectionParams so external
; displays do not replace the built-in panel value when they are active.
Procedure.i QueryScreenBrightnessPercent()
  Protected direct.i = SinglePanelBrightness()
  If direct >= 0 : ProcedureReturn direct : EndIf
  Protected output$ = Trim(PowerShellCapture("$ErrorActionPreference='SilentlyContinue'; $b=@(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorBrightness); $c=@(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorConnectionParams); $internal=@([uint32]2147483648,[uint32]6,[uint32]11,[uint32]13); $target=$null; foreach($cp in @($c | Where-Object { $internal -contains [uint32]$_.VideoOutputTechnology })) { $target=@($b | Where-Object { $_.InstanceName -eq $cp.InstanceName } | Select-Object -First 1); if($target) { break } }; if(-not $target -and $b.Count -eq 1) { $target=$b[0] }; if($target -and $null -ne $target.CurrentBrightness) { [int]$target.CurrentBrightness; exit }; $active=@($c | Where-Object { $_.Active -ne $false }); $internalActive=@($active | Where-Object { $internal -contains [uint32]$_.VideoOutputTechnology }); $externalActive=@($active | Where-Object { $internal -notcontains [uint32]$_.VideoOutputTechnology }); $allowDxva=(($c.Count -gt 0 -and $internalActive.Count -eq 1 -and $externalActive.Count -eq 0) -or ($c.Count -eq 0 -and @(Get-CimInstance -ClassName Win32_Battery).Count -gt 0)); if(-not $allowDxva) { exit }; $q=[char]34; $sig='using System; using System.Runtime.InteropServices; public static class PPMon { public delegate bool MonitorEnumProc(IntPtr hMonitor, IntPtr hdcMonitor, IntPtr lprcMonitor, IntPtr dwData); [DllImport('+$q+'user32.dll'+$q+')] public static extern bool EnumDisplayMonitors(IntPtr hdc, IntPtr lprcClip, MonitorEnumProc lpfnEnum, IntPtr dwData); [DllImport('+$q+'dxva2.dll'+$q+', SetLastError=true)] public static extern bool GetNumberOfPhysicalMonitorsFromHMONITOR(IntPtr hMonitor, out uint count); [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] public struct PHYSICAL_MONITOR { public IntPtr hPhysicalMonitor; [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string szPhysicalMonitorDescription; } [DllImport('+$q+'dxva2.dll'+$q+', SetLastError=true)] public static extern bool GetPhysicalMonitorsFromHMONITOR(IntPtr hMonitor, uint count, [Out] PHYSICAL_MONITOR[] monitors); [DllImport('+$q+'dxva2.dll'+$q+', SetLastError=true)] public static extern bool DestroyPhysicalMonitors(uint count, PHYSICAL_MONITOR[] monitors); [DllImport('+$q+'dxva2.dll'+$q+', SetLastError=true)] public static extern bool GetMonitorBrightness(IntPtr hMonitor, out uint min, out uint cur, out uint max); }'; Add-Type $sig; $vals=New-Object System.Collections.Generic.List[int]; $cb=[PPMon+MonitorEnumProc]{ param([IntPtr]$h,[IntPtr]$hdc,[IntPtr]$r,[IntPtr]$d) $n=0; if([PPMon]::GetNumberOfPhysicalMonitorsFromHMONITOR($h,[ref]$n) -and $n -gt 0) { $m=New-Object PPMon+PHYSICAL_MONITOR[] $n; if([PPMon]::GetPhysicalMonitorsFromHMONITOR($h,$n,$m)) { foreach($p in $m) { $min=0; $cur=0; $max=0; if([PPMon]::GetMonitorBrightness($p.hPhysicalMonitor,[ref]$min,[ref]$cur,[ref]$max) -and $max -gt $min) { $pct=[int][Math]::Round((($cur-$min)*100.0)/($max-$min)); if($pct -ge 0 -and $pct -le 100) { $vals.Add($pct) } } }; [PPMon]::DestroyPhysicalMonitors($n,$m) | Out-Null } }; return $true }; [PPMon]::EnumDisplayMonitors([IntPtr]::Zero,[IntPtr]::Zero,$cb,[IntPtr]::Zero) | Out-Null; $u=@($vals | Select-Object -Unique); if($u.Count -eq 1) { [int]$u[0] }", 6000))
  Protected value.i
  If output$ = ""
    ProcedureReturn -1
  EndIf
  value = Val(StringField(output$, 1, #LF$))
  If value < 0 Or value > 100
    ProcedureReturn -1
  EndIf
  ProcedureReturn value
EndProcedure

Procedure.i SetScreenBrightnessPercent(brightness.i)
  Protected ps$
  brightness = ClampInt(brightness, 0, 100)
  ps$ = "$ErrorActionPreference='SilentlyContinue'; $value=" + Str(brightness) + "; $methods=@(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorBrightnessMethods); if($methods.Count -le 0) { exit 1 }; $ok=0; foreach($m in $methods) { try { Invoke-CimMethod -InputObject $m -MethodName WmiSetBrightness -Arguments @{Timeout=1;Brightness=$value} | Out-Null; $ok++ } catch {} }; if($ok -gt 0) { exit 0 } else { exit 1 }"
  ProcedureReturn Bool(RunExitCode("powershell.exe", "-NoProfile -ExecutionPolicy Bypass -Command " + QuoteArgument(ps$), "", 6000) = 0)
EndProcedure

Procedure.s BatteryLogListRow(c0$, c1$, c2$, c3$, c4$, c5$, c6$, c7$, c8$, c9$)
  ProcedureReturn c0$ + Chr(10) + c1$ + Chr(10) + c2$ + Chr(10) + c3$ + Chr(10) + c4$ + Chr(10) + c5$ + Chr(10) + c6$ + Chr(10) + c7$ + Chr(10) + c8$ + Chr(10) + c9$
EndProcedure

; Event names live in a CSV cell, so remove separators/control characters but
; preserve enough text for user-visible PowerPilot Log messages.
Procedure.s CleanBatteryEventName(eventName$)
  eventName$ = ReplaceString(eventName$, ",", " ")
  eventName$ = ReplaceString(eventName$, #CR$, " ")
  eventName$ = ReplaceString(eventName$, #LF$, " ")
  eventName$ = ReplaceString(eventName$, #TAB$, " ")
  While FindString(eventName$, "  ", 1)
    eventName$ = ReplaceString(eventName$, "  ", " ")
  Wend
  ProcedureReturn Trim(eventName$)
EndProcedure

; Escape a PowerShell single-quoted literal. This avoids interpreting user or
; filesystem text as script when passing paths to helper commands.
Procedure.s PowerShellLiteral(value$)
  ProcedureReturn "'" + ReplaceString(value$, "'", "''") + "'"
EndProcedure

; Parse key=value pairs from the compact pipe-separated PowerShell output used
; by battery WMI queries.
Procedure.s BatteryFieldValue(line$, key$)
  Protected token$ = key$ + "="
  Protected pos.i = FindString(line$, token$, 1)
  Protected endPos.i
  If pos = 0
    ProcedureReturn ""
  EndIf
  pos + Len(token$)
  endPos = FindString(line$, "|", pos)
  If endPos = 0
    endPos = Len(line$) + 1
  EndIf
  ProcedureReturn Mid(line$, pos, endPos - pos)
EndProcedure

; PowerShell Boolean string normalization.
Procedure.i BatteryBool(value$)
  value$ = LCase(Trim(value$))
  ProcedureReturn Bool(value$ = "true" Or value$ = "1" Or value$ = "yes")
EndProcedure

Procedure.q BatteryParseTimestamp(timestamp$)
  Protected parsed.q
  timestamp$ = Trim(timestamp$)
  parsed = ParseDate("%yyyy-%mm-%ddT%hh:%ii:%ss", timestamp$)
  If parsed <= 0
    parsed = ParseDate("%yyyy-%mm-%dd %hh:%ii:%ss", timestamp$)
  EndIf
  ProcedureReturn parsed
EndProcedure

Procedure.i BatteryOperatingPhase(connected.i, charging.i, disconnectedBattery.i)
  connected = Bool(connected)
  charging = Bool(charging)
  disconnectedBattery = Bool(disconnectedBattery)
  If connected = #False And disconnectedBattery
    ProcedureReturn #BatteryPhaseOnBatteryNormal
  EndIf
  If connected And charging
    ProcedureReturn #BatteryPhaseCharging
  EndIf
  If connected And charging = #False And disconnectedBattery
    ProcedureReturn #BatteryPhasePluggedDischargingCalibration
  EndIf
  If connected And charging = #False And disconnectedBattery = #False
    ProcedureReturn #BatteryPhasePluggedIdleOrFull
  EndIf
  ProcedureReturn #BatteryPhaseUnknown
EndProcedure

Procedure.s BatteryPhaseName(phase.i)
  Select phase
    Case #BatteryPhaseOnBatteryNormal
      ProcedureReturn "OnBatteryNormal"
    Case #BatteryPhaseCharging
      ProcedureReturn "Charging"
    Case #BatteryPhasePluggedDischargingCalibration
      ProcedureReturn "PluggedDischargingCalibration"
    Case #BatteryPhasePluggedIdleOrFull
      ProcedureReturn "PluggedIdleOrFull"
  EndSelect
  ProcedureReturn "Unknown"
EndProcedure

Procedure.i ParseBatteryLogRow(line$, *row.BatteryLogRow)
  Protected fieldCount.i
  Protected brightness$
  If *row = 0 Or Trim(line$) = "" Or Left(line$, 9) = "timestamp"
    ProcedureReturn #False
  EndIf
  fieldCount = CountString(line$, ",") + 1
  If fieldCount < 1
    ProcedureReturn #False
  EndIf
  InitializeStructure(*row, BatteryLogRow)
  *row\Timestamp = BatteryParseTimestamp(StringField(line$, 1, ","))
  *row\BatteryPercent = ValD(StringField(line$, 2, ","))
  *row\Connected = Val(StringField(line$, 3, ","))
  *row\Charging = Val(StringField(line$, 4, ","))
  *row\DisconnectedBattery = Val(StringField(line$, 5, ","))
  *row\RemainingMWh = ValD(StringField(line$, 6, ","))
  *row\FullMWh = ValD(StringField(line$, 7, ","))
  *row\DesignMWh = ValD(StringField(line$, 8, ","))
  *row\WearPercent = ValD(StringField(line$, 9, ","))
  *row\DischargeRateMW = ValD(StringField(line$, 10, ","))
  *row\ChargeRateMW = ValD(StringField(line$, 11, ","))
  *row\RuntimeMinutes = Val(StringField(line$, 12, ","))
  *row\AverageEstimateMinutes = Val(StringField(line$, 13, ","))
  *row\InstantEstimateMinutes = Val(StringField(line$, 14, ","))
  *row\InstantDrainPctPerHour = ValD(StringField(line$, 15, ","))
  *row\SmoothedDrainPctPerHour = ValD(StringField(line$, 16, ","))
  *row\CycleCount = Val(StringField(line$, 17, ","))
  If fieldCount >= 18
    *row\RowType = LCase(Trim(StringField(line$, 18, ",")))
  EndIf
  If *row\RowType = ""
    *row\RowType = #BatteryLogRowBattery$
  EndIf
  If fieldCount >= 19 : *row\EventName = StringField(line$, 19, ",") : EndIf
  If fieldCount >= 20 : *row\ScreenEvent = StringField(line$, 20, ",") : EndIf
  *row\ScreenBrightnessPercent = -1
  If fieldCount >= 21
    brightness$ = Trim(StringField(line$, 21, ","))
    If brightness$ <> ""
      *row\ScreenBrightnessPercent = Val(brightness$)
    EndIf
  EndIf
  If fieldCount >= 22
    *row\EnergySaverOn = Val(StringField(line$, 22, ","))
  EndIf
  *row\Phase = BatteryOperatingPhase(*row\Connected, *row\Charging, *row\DisconnectedBattery)
  ProcedureReturn Bool(*row\Timestamp > 0)
EndProcedure

; Stable capacity is preferred over the latest instantaneous FullMWh because
; firmware can expose temporary gauge recalibration values. If no stable value
; has been learned yet, fall back through the live snapshot to raw FullMWh.
Procedure.d BatteryRuntimeFullMWh()
  If gBatteryStableFullMWh > 0.0
    ProcedureReturn gBatteryStableFullMWh
  EndIf
  If gBattery\StableFullMWh > 0.0
    ProcedureReturn gBattery\StableFullMWh
  EndIf
  ProcedureReturn gBattery\FullMWh
EndProcedure

Procedure.i BatteryCurrentScreenOnKnown()
  Protected screen$ = LCase(gLastScreenEvent$)
  ProcedureReturn Bool(screen$ = "screen off" Or screen$ = "screen on" Or screen$ = "screen dimmed")
EndProcedure

Procedure.i BatteryCurrentScreenOn()
  Protected screen$ = LCase(gLastScreenEvent$)
  ProcedureReturn Bool(screen$ = "screen on" Or screen$ = "screen dimmed")
EndProcedure

; Battery use buckets are a local heuristic used for analysis summaries. They
; deliberately avoid making hardware claims: the buckets only describe the
; context PowerPilot can observe, such as screen state, brightness, Energy
; Saver state, and total battery watts.
Procedure.i BatteryUseCategory(screenOnKnown.i, screenOn.i, brightness.i, watts.d, energySaverOn.i)
  If watts >= 15.0
    ProcedureReturn #BatteryUseHighLoad
  EndIf
  If screenOnKnown And screenOn = #False
    ProcedureReturn #BatteryUseScreenOff
  EndIf
  If screenOnKnown And screenOn
    If brightness >= 0 And brightness <= 35
      ProcedureReturn #BatteryUseLowBrightness
    EndIf
    ProcedureReturn #BatteryUseActive
  EndIf
  If energySaverOn And watts > 0.0 And watts < 8.0
    ProcedureReturn #BatteryUseLowBrightness
  EndIf
  ProcedureReturn #BatteryUseActive
EndProcedure

Procedure.d RobustAverageWatts(Array values.d(1), count.i)
  Protected i.i
  Protected j.i
  Protected trim.i
  Protected first.i
  Protected last.i
  Protected used.i
  Protected total.d
  Protected tempValue.d
  If count <= 0
    ProcedureReturn 0.0
  EndIf
  For i = 0 To count - 2
    For j = i + 1 To count - 1
      If values(j) < values(i)
        tempValue = values(i)
        values(i) = values(j)
        values(j) = tempValue
      EndIf
    Next
  Next
  trim = count / 10
  first = trim
  last = count - trim - 1
  If first > last
    first = 0
    last = count - 1
  EndIf
  For i = first To last
    total + values(i)
    used + 1
  Next
  If used <= 0
    ProcedureReturn 0.0
  EndIf
  ProcedureReturn total / used
EndProcedure

Procedure SetBatteryEstimate(*estimate.BatteryPowerEstimate, watts.d, count.i)
  If *estimate = 0
    ProcedureReturn
  EndIf
  *estimate\Watts = watts
  *estimate\Count = count
  *estimate\Valid = Bool(watts > 0.0 And count > 0)
EndProcedure

; Windows battery firmware can change FullChargedCapacity abruptly after a
; calibration run. Treat the first jump as a candidate instead of immediately
; rewriting the stable capacity used by estimates. After the same new capacity
; appears enough times, accept it as the new stable value. This keeps one-off
; firmware spikes from making the runtime and wear displays jump around.
Procedure UpdateBatteryCapacityHealth(timestamp.q, fullMWh.d, designMWh.d)
  Protected changeRatio.d
  If designMWh > 0.0
    gBatteryStableDesignMWh = designMWh
  EndIf
  If fullMWh <= 0.0
    ProcedureReturn
  EndIf
  If gBatteryStableFullMWh <= 0.0
    gBatteryStableFullMWh = fullMWh
    gBatteryCapacityCandidateMWh = fullMWh
    gBatteryCapacityCandidateStartTime = timestamp
    gBatteryCapacityCandidateCount = 1
  Else
    changeRatio = Abs(fullMWh - gBatteryStableFullMWh) / gBatteryStableFullMWh
    If changeRatio > #BatteryCapacityRecalibrationThreshold
      gBatteryCapacityRecalibrationDetected = #True
      If gBatteryCapacityCandidateMWh > 0.0 And Abs(fullMWh - gBatteryCapacityCandidateMWh) / gBatteryCapacityCandidateMWh <= #BatteryCapacityRecalibrationThreshold
        gBatteryCapacityCandidateCount + 1
      Else
        gBatteryCapacityCandidateMWh = fullMWh
        gBatteryCapacityCandidateStartTime = timestamp
        gBatteryCapacityCandidateCount = 1
      EndIf
      If gBatteryCapacityCandidateCount >= #BatteryStableCapacityMinSamples
        gBatteryStableFullMWh = gBatteryCapacityCandidateMWh
      EndIf
    Else
      gBatteryCapacityCandidateMWh = fullMWh
      gBatteryCapacityCandidateStartTime = timestamp
      gBatteryCapacityCandidateCount = #BatteryStableCapacityMinSamples
      gBatteryStableFullMWh = ((gBatteryStableFullMWh * 2.0) + fullMWh) / 3.0
    EndIf
  EndIf
  If gBatteryStableFullMWh > 0.0 And gBatteryStableDesignMWh > 0.0
    gBatteryStableWearPercent = 100.0 - ((gBatteryStableFullMWh / gBatteryStableDesignMWh) * 100.0)
    If gBatteryStableWearPercent < 0.0 : gBatteryStableWearPercent = 0.0 : EndIf
  EndIf
  gBattery\StableFullMWh = gBatteryStableFullMWh
  gBattery\StableWearPercent = gBatteryStableWearPercent
EndProcedure

; The graph/estimate "full" point can be a user maximum or a limiter-reported
; charge maximum. The minimum percent is handled separately as the empty floor.
Procedure.d BatteryEffectiveMaxPercent()
  Protected maxPercent.i = gSettings\BatteryMaxPercent
  If gSettings\BatteryLimiterEnabled
    maxPercent = gSettings\BatteryLimiterMaxPercent
  EndIf
  If maxPercent <= gSettings\BatteryMinPercent
    maxPercent = gSettings\BatteryMinPercent + 1
  EndIf
  ProcedureReturn maxPercent
EndProcedure

; Format minute estimates consistently across live display and PowerPilot Log.
Procedure.s FormatBatteryMinutes(minutes.i)
  Protected hours.i
  Protected mins.i
  If minutes < 0
    ProcedureReturn "Unknown"
  EndIf
  hours = minutes / 60
  mins = minutes % 60
  ProcedureReturn Str(hours) + "h " + RSet(Str(mins), 2, "0") + "m"
EndProcedure

Procedure.i BatteryRuntimeEstimateDisplayable(minutes.d, drainPctPerHour.d)
  If minutes <= 0.0 Or drainPctPerHour <= 0.0
    ProcedureReturn #False
  EndIf
  If minutes > #BatteryRuntimeDisplayMaxMinutes
    ProcedureReturn #False
  EndIf
  ProcedureReturn #True
EndProcedure

Procedure.s FormatBatteryRuntimeMinutes(minutes.i, connected.i)
  If minutes <= 0 And connected
    ProcedureReturn "Plugged in"
  EndIf
  ProcedureReturn FormatBatteryMinutes(minutes)
EndProcedure

Procedure.d BatterySignedWatts(dischargeRateMW.d, chargeRateMW.d)
  If chargeRateMW > 0.0
    ProcedureReturn chargeRateMW / 1000.0
  EndIf
  If dischargeRateMW > 0.0
    ProcedureReturn -dischargeRateMW / 1000.0
  EndIf
  ProcedureReturn 0.0
EndProcedure

Procedure.s FormatSignedBatteryWatts(dischargeRateMW.d, chargeRateMW.d)
  Protected watts.d = BatterySignedWatts(dischargeRateMW, chargeRateMW)
  If watts > 0.0
    ProcedureReturn "Charging " + StrD(watts, 2) + " W"
  EndIf
  If watts < 0.0
    ProcedureReturn "Discharging " + StrD(Abs(watts), 2) + " W"
  EndIf
  ProcedureReturn "Idle 0.00 W"
EndProcedure

Procedure RememberBatteryPowerState(connected.i, charging.i)
  gBatteryPowerStateKnown = #True
  gBatteryPowerStateConnected = Bool(connected)
  gBatteryPowerStateCharging = Bool(charging)
EndProcedure

Procedure.i QueryCheapPowerStatus(*cheap.CheapPowerStatus)
  Protected status.SYSTEM_POWER_STATUS
  If *cheap = 0
    ProcedureReturn #False
  EndIf
  *cheap\Valid = #False
  *cheap\AcKnown = #False
  *cheap\Connected = #False
  *cheap\ChargingKnown = #False
  *cheap\Charging = #False
  *cheap\PercentValid = #False
  *cheap\Percent = -1
  *cheap\RuntimeValid = #False
  *cheap\RuntimeMinutes = -1
  *cheap\SystemStatusFlag = 0
  If GetSystemPowerStatus_(@status) = #False
    ProcedureReturn #False
  EndIf
  *cheap\Valid = #True
  *cheap\SystemStatusFlag = status\SystemStatusFlag
  If status\ACLineStatus = 0 Or status\ACLineStatus = 1
    *cheap\AcKnown = #True
    *cheap\Connected = Bool(status\ACLineStatus = 1)
  EndIf
  If status\BatteryFlag <> 255
    *cheap\ChargingKnown = #True
    *cheap\Charging = Bool(status\BatteryFlag & 8)
  EndIf
  If status\BatteryLifePercent <= 100
    *cheap\PercentValid = #True
    *cheap\Percent = status\BatteryLifePercent
  EndIf
  If status\BatteryLifeTime > 0 And status\BatteryLifeTime < 864000
    *cheap\RuntimeValid = #True
    *cheap\RuntimeMinutes = status\BatteryLifeTime / 60
  EndIf
  ProcedureReturn #True
EndProcedure

Procedure.i BatteryPowerStateChangedFromSystem()
  Protected cheap.CheapPowerStatus
  Protected changed.i
  If QueryCheapPowerStatus(@cheap) = #False Or cheap\AcKnown = #False
    ProcedureReturn #True
  EndIf
  If cheap\ChargingKnown = #False
    changed = Bool(gBatteryPowerStateKnown = #False Or cheap\Connected <> gBatteryPowerStateConnected)
    RememberBatteryPowerState(cheap\Connected, gBatteryPowerStateCharging)
    ProcedureReturn changed
  EndIf
  changed = Bool(gBatteryPowerStateKnown = #False Or cheap\Connected <> gBatteryPowerStateConnected Or cheap\Charging <> gBatteryPowerStateCharging)
  RememberBatteryPowerState(cheap\Connected, cheap\Charging)
  ProcedureReturn changed
EndProcedure

Procedure.i PowerPilotControlledEnergySaverActive()
  Protected activeGuid$
  If Not gSettings\UsePowerPilotPlans Or gSettings\EnergySaverMode <> #EnergySaverPowerPilotControlled
    ProcedureReturn #False
  EndIf
  activeGuid$ = GetActiveSchemeGuid()
  If activeGuid$ = "" : ProcedureReturn #False : EndIf
  ProcedureReturn Bool(NormalizePlanName(GetSchemeNameByGuid(activeGuid$)) = #PlanBattery$)
EndProcedure

Procedure SetEnergySaverSubgroupGuid(*guid.GuidValue)
  *guid\Data1 = $DE830923
  *guid\Data2 = $A562
  *guid\Data3 = $41AF
  *guid\Data4[0] = $A0
  *guid\Data4[1] = $86
  *guid\Data4[2] = $E3
  *guid\Data4[3] = $A2
  *guid\Data4[4] = $C6
  *guid\Data4[5] = $BA
  *guid\Data4[6] = $D2
  *guid\Data4[7] = $DA
EndProcedure

Procedure SetEnergySaverPolicyGuid(*guid.GuidValue)
  *guid\Data1 = $5C5BB349
  *guid\Data2 = $AD29
  *guid\Data3 = $4EE2
  *guid\Data4[0] = $9D
  *guid\Data4[1] = $0B
  *guid\Data4[2] = $2B
  *guid\Data4[3] = $25
  *guid\Data4[4] = $27
  *guid\Data4[5] = $0F
  *guid\Data4[6] = $7A
  *guid\Data4[7] = $81
EndProcedure

Procedure SetEnergySaverThresholdGuid(*guid.GuidValue)
  *guid\Data1 = $E69653CA
  *guid\Data2 = $CF7F
  *guid\Data3 = $4F05
  *guid\Data4[0] = $AA
  *guid\Data4[1] = $73
  *guid\Data4[2] = $CB
  *guid\Data4[3] = $83
  *guid\Data4[4] = $3F
  *guid\Data4[5] = $A9
  *guid\Data4[6] = $0A
  *guid\Data4[7] = $D4
EndProcedure

Procedure.i ReadActiveEnergySaverSetting(*settingGuid.GuidValue, *value.Long)
  Protected activeScheme.i
  Protected subGroup.GuidValue
  Protected result.i
  EnsurePowerApi()
  If gPowerGetActiveScheme = 0 Or gPowerReadACValueIndex = 0 Or gPowerReadDCValueIndex = 0
    ProcedureReturn #False
  EndIf
  If gPowerGetActiveScheme(0, @activeScheme) <> #ERROR_SUCCESS Or activeScheme = 0
    ProcedureReturn #False
  EndIf
  SetEnergySaverSubgroupGuid(@subGroup)
  If CurrentPowerSupplyIsBattery()
    result = gPowerReadDCValueIndex(0, activeScheme, @subGroup, *settingGuid, *value)
  Else
    result = gPowerReadACValueIndex(0, activeScheme, @subGroup, *settingGuid, *value)
  EndIf
  LocalFree_(activeScheme)
  ProcedureReturn Bool(result = #ERROR_SUCCESS)
EndProcedure

Procedure.i WindowsEnergySaverPolicyActive()
  Protected policyGuid.GuidValue
  Protected thresholdGuid.GuidValue
  Protected cheap.CheapPowerStatus
  Protected policy.l
  Protected threshold.l
  SetEnergySaverPolicyGuid(@policyGuid)
  If ReadActiveEnergySaverSetting(@policyGuid, @policy)
    If policy = #EnergySaverPolicyAggressive
      ProcedureReturn #True
    EndIf
  EndIf
  SetEnergySaverThresholdGuid(@thresholdGuid)
  If ReadActiveEnergySaverSetting(@thresholdGuid, @threshold)
    If threshold > 0
      If QueryCheapPowerStatus(@cheap) And cheap\AcKnown And cheap\Connected = #False And cheap\PercentValid And cheap\Percent <= threshold
        ProcedureReturn #True
      EndIf
      If gBattery\Valid And gBattery\Connected = #False And gBattery\Percent <= threshold
        ProcedureReturn #True
      EndIf
    EndIf
  EndIf
  ProcedureReturn #False
EndProcedure

Procedure.i WindowsEnergySaverActive()
  Protected cheap.CheapPowerStatus
  If QueryCheapPowerStatus(@cheap)
    If cheap\SystemStatusFlag & 1
      ProcedureReturn #True
    EndIf
  EndIf
  If WindowsEnergySaverPolicyActive()
    ProcedureReturn #True
  EndIf
  ProcedureReturn PowerPilotControlledEnergySaverActive()
EndProcedure

Procedure UpdateEnergySaverLogState(energySaverOn.i)
  energySaverOn = Bool(energySaverOn)
  If gEnergySaverStateKnown = #False
    gEnergySaverStateKnown = #True
    gEnergySaverStateOn = energySaverOn
    If energySaverOn
      WriteBatteryEnergySaverEvent(#True)
    EndIf
    ProcedureReturn
  EndIf
  If energySaverOn <> gEnergySaverStateOn
    gEnergySaverStateOn = energySaverOn
    WriteBatteryEnergySaverEvent(energySaverOn)
  EndIf
EndProcedure

Procedure TrackEnergySaverLogState()
  If gBattery\Valid = #False
    ProcedureReturn
  EndIf
  UpdateEnergySaverLogState(gBattery\EnergySaverOn)
EndProcedure

Procedure.q FileTimeValue100Ns(*time.FILETIME)
  ProcedureReturn ((*time\dwHighDateTime & $FFFFFFFF) << 32) | (*time\dwLowDateTime & $FFFFFFFF)
EndProcedure

Procedure.q CurrentProcessCpuTime100Ns()
  Protected created.FILETIME
  Protected exited.FILETIME
  Protected kernel.FILETIME
  Protected user.FILETIME
  If GetProcessTimes_(GetCurrentProcess_(), @created, @exited, @kernel, @user)
    ProcedureReturn FileTimeValue100Ns(@kernel) + FileTimeValue100Ns(@user)
  EndIf
  ProcedureReturn 0
EndProcedure

; Keep a rolling CPU-time series for the Power Use tab. The app compares the
; first and last points in the selected window, normalizes by logical CPU
; capacity, then estimates how much of the observed/learned battery drain is
; attributable to this process. The raw points are tiny, so an array is simpler
; and more predictable than a list for a tray app.
Procedure AddPowerPilotUsePoint(timestamp.q, cpuTime100Ns.q)
  Protected i.i
  Protected cutoff.q = timestamp - (#PowerPilotUseAverageMaxMinutes * 60)
  Protected removeCount.i
  If timestamp <= 0 Or cpuTime100Ns <= 0
    ProcedureReturn
  EndIf
  If gPowerPilotUsePointCount > 0 And gPowerPilotUsePoints(gPowerPilotUsePointCount - 1)\Timestamp = timestamp
    gPowerPilotUsePoints(gPowerPilotUsePointCount - 1)\CpuTime100Ns = cpuTime100Ns
  ElseIf gPowerPilotUsePointCount < #PowerPilotUseMaxPoints
    gPowerPilotUsePoints(gPowerPilotUsePointCount)\Timestamp = timestamp
    gPowerPilotUsePoints(gPowerPilotUsePointCount)\CpuTime100Ns = cpuTime100Ns
    gPowerPilotUsePointCount + 1
  Else
    For i = 1 To #PowerPilotUseMaxPoints - 1
      gPowerPilotUsePoints(i - 1) = gPowerPilotUsePoints(i)
    Next
    gPowerPilotUsePoints(#PowerPilotUseMaxPoints - 1)\Timestamp = timestamp
    gPowerPilotUsePoints(#PowerPilotUseMaxPoints - 1)\CpuTime100Ns = cpuTime100Ns
  EndIf
  While removeCount < gPowerPilotUsePointCount - 1 And gPowerPilotUsePoints(removeCount)\Timestamp < cutoff
    removeCount + 1
  Wend
  If removeCount > 0
    For i = removeCount To gPowerPilotUsePointCount - 1
      gPowerPilotUsePoints(i - removeCount) = gPowerPilotUsePoints(i)
    Next
    gPowerPilotUsePointCount - removeCount
  EndIf
EndProcedure

Procedure.s FormatPowerPilotUseEstimate(milliwatts.d, secondsCost.q)
  ProcedureReturn StrD(milliwatts, 2) + " mW, " + Str(secondsCost) + " sec"
EndProcedure

Procedure CalculatePowerPilotUseWindow(windowSeconds.i, now.q, nowCpu.q, drainBasisMW.d, runtimeFullMWh.d, *result.PowerPilotUseWindowResult)
  Protected windowStart.q
  Protected startIndex.i = -1
  Protected endIndex.i = -1
  Protected spanSeconds.d
  Protected interpolation.d
  Protected cpuStart.d
  Protected elapsedSeconds.d
  Protected cpuSeconds.d
  Protected totalLogicalCpuSeconds.d
  Protected processCpuShare.d
  Protected windowMinutes.d
  Protected i.i
  If *result = 0
    ProcedureReturn
  EndIf
  *result\Valid = #False
  *result\ElapsedSeconds = 0.0
  *result\CpuWindowSeconds = 0.0
  *result\CpuTotalPercent = 0.0
  *result\Milliwatts = 0.0
  *result\SecondsCost = 0
  If windowSeconds <= 0 Or now <= 0 Or nowCpu <= 0 Or gPowerPilotUsePointCount < 2
    ProcedureReturn
  EndIf
  windowStart = now - windowSeconds
  For i = gPowerPilotUsePointCount - 1 To 0 Step -1
    If gPowerPilotUsePoints(i)\Timestamp <= windowStart
      startIndex = i
      Break
    EndIf
  Next
  If startIndex < 0
    startIndex = 0
  EndIf
  If gPowerPilotUsePoints(startIndex)\Timestamp < windowStart And startIndex + 1 < gPowerPilotUsePointCount
    endIndex = startIndex + 1
    spanSeconds = gPowerPilotUsePoints(endIndex)\Timestamp - gPowerPilotUsePoints(startIndex)\Timestamp
    If spanSeconds > 0.0
      interpolation = (windowStart - gPowerPilotUsePoints(startIndex)\Timestamp) / spanSeconds
      If interpolation < 0.0 : interpolation = 0.0 : EndIf
      If interpolation > 1.0 : interpolation = 1.0 : EndIf
      cpuStart = gPowerPilotUsePoints(startIndex)\CpuTime100Ns + ((gPowerPilotUsePoints(endIndex)\CpuTime100Ns - gPowerPilotUsePoints(startIndex)\CpuTime100Ns) * interpolation)
      elapsedSeconds = now - windowStart
    EndIf
  EndIf
  If elapsedSeconds <= 0.0
    cpuStart = gPowerPilotUsePoints(startIndex)\CpuTime100Ns
    elapsedSeconds = now - gPowerPilotUsePoints(startIndex)\Timestamp
  EndIf
  If elapsedSeconds <= 0.0
    ProcedureReturn
  EndIf
  cpuSeconds = (nowCpu - cpuStart) / 10000000.0
  If cpuSeconds < 0.0
    cpuSeconds = 0.0
  EndIf
  totalLogicalCpuSeconds = elapsedSeconds * CountCPUs()
  If totalLogicalCpuSeconds > 0.0
    processCpuShare = cpuSeconds / totalLogicalCpuSeconds
    If processCpuShare < 0.0 : processCpuShare = 0.0 : EndIf
    If processCpuShare > 1.0 : processCpuShare = 1.0 : EndIf
    *result\CpuTotalPercent = processCpuShare * 100.0
    *result\CpuWindowSeconds = elapsedSeconds * processCpuShare
    If *result\CpuWindowSeconds > windowSeconds
      *result\CpuWindowSeconds = windowSeconds
    EndIf
  EndIf
  If drainBasisMW > 0.0
    *result\Milliwatts = drainBasisMW * processCpuShare
    If *result\Milliwatts > 0.0 And runtimeFullMWh > 0.0
      windowMinutes = (((BatteryEffectiveMaxPercent() - gSettings\BatteryMinPercent) / 100.0) * runtimeFullMWh / drainBasisMW) * 60.0
      *result\SecondsCost = Round(windowMinutes * 60.0 * (*result\Milliwatts / drainBasisMW), #PB_Round_Nearest)
    EndIf
  EndIf
  *result\ElapsedSeconds = elapsedSeconds
  *result\Valid = #True
EndProcedure

; GUID_DEVCLASS_BATTERY is filled manually so the source stays PureBasic-only
; and does not depend on importing a Windows SDK header.
Procedure SetBatteryClassGuid(*guid.GuidValue)
  *guid\Data1 = $72631E54
  *guid\Data2 = $78A4
  *guid\Data3 = $11D0
  *guid\Data4[0] = $BC
  *guid\Data4[1] = $F7
  *guid\Data4[2] = $00
  *guid\Data4[3] = $AA
  *guid\Data4[4] = $00
  *guid\Data4[5] = $B7
  *guid\Data4[6] = $B3
  *guid\Data4[7] = $2A
EndProcedure

Procedure.i EnsureSetupApi()
  If gSetupApiTried
    ProcedureReturn Bool(gSetupDiGetClassDevs And gSetupDiEnumDeviceInterfaces And gSetupDiGetDeviceInterfaceDetail And gSetupDiDestroyDeviceInfoList)
  EndIf
  gSetupApiTried = #True
  gSetupApiLibrary = OpenLibrary(#PB_Any, "setupapi.dll")
  If gSetupApiLibrary
    gSetupDiGetClassDevs = GetFunction(gSetupApiLibrary, "SetupDiGetClassDevsW")
    gSetupDiEnumDeviceInterfaces = GetFunction(gSetupApiLibrary, "SetupDiEnumDeviceInterfaces")
    gSetupDiGetDeviceInterfaceDetail = GetFunction(gSetupApiLibrary, "SetupDiGetDeviceInterfaceDetailW")
    gSetupDiDestroyDeviceInfoList = GetFunction(gSetupApiLibrary, "SetupDiDestroyDeviceInfoList")
  EndIf
  ProcedureReturn Bool(gSetupDiGetClassDevs And gSetupDiEnumDeviceInterfaces And gSetupDiGetDeviceInterfaceDetail And gSetupDiDestroyDeviceInfoList)
EndProcedure

; Native battery reads need the device interface path for GUID_DEVCLASS_BATTERY.
; SetupAPI enumeration is cached after the first successful path because laptop
; battery devices rarely change while the app is running. If enumeration fails,
; the higher-level refresh path falls back to WMI rather than surfacing an error
; in the UI.
Procedure.s NativeBatteryDevicePath()
  Protected guid.GuidValue
  Protected hdev.i
  Protected index.i
  Protected ifaceData.DeviceInterfaceData
  Protected detail.DeviceInterfaceDetailData
  Protected requiredSize.l
  Protected path$
  If gBatteryDevicePath$ <> ""
    ProcedureReturn gBatteryDevicePath$
  EndIf
  If EnsureSetupApi() = #False
    ProcedureReturn ""
  EndIf
  SetBatteryClassGuid(@guid)
  hdev = gSetupDiGetClassDevs(@guid, 0, 0, #SetupDigcfPresent | #SetupDigcfDeviceInterface)
  If hdev = #INVALID_HANDLE_VALUE
    ProcedureReturn ""
  EndIf
  For index = 0 To 99
    FillMemory(@ifaceData, SizeOf(DeviceInterfaceData), 0)
    ifaceData\cbSize = SizeOf(DeviceInterfaceData)
    If gSetupDiEnumDeviceInterfaces(hdev, 0, @guid, index, @ifaceData) = #False
      If GetLastError_() = #SetupErrorNoMoreItems
        Break
      EndIf
      Continue
    EndIf
    requiredSize = 0
    gSetupDiGetDeviceInterfaceDetail(hdev, @ifaceData, 0, 0, @requiredSize, 0)
    If requiredSize > SizeOf(DeviceInterfaceDetailData)
      Continue
    EndIf
    FillMemory(@detail, SizeOf(DeviceInterfaceDetailData), 0)
    CompilerIf #PB_Compiler_Processor = #PB_Processor_x64
      detail\cbSize = 8
    CompilerElse
      detail\cbSize = 6
    CompilerEndIf
    If gSetupDiGetDeviceInterfaceDetail(hdev, @ifaceData, @detail, SizeOf(DeviceInterfaceDetailData), @requiredSize, 0)
      path$ = PeekS(@detail\DevicePath[0])
      If path$ <> ""
        gBatteryDevicePath$ = path$
        Break
      EndIf
    EndIf
  Next
  gSetupDiDestroyDeviceInfoList(hdev)
  ProcedureReturn gBatteryDevicePath$
EndProcedure

Procedure.i NativeBatteryHandle()
  Protected path$ = NativeBatteryDevicePath()
  Protected handle.i
  If path$ = ""
    ProcedureReturn 0
  EndIf
  handle = CreateFile_(path$, #BatteryGenericRead | #BatteryGenericWrite, #BatteryFileShareRead | #BatteryFileShareWrite, 0, #BatteryOpenExisting, 0, 0)
  If handle = #INVALID_HANDLE_VALUE
    gBatteryDevicePath$ = ""
    ProcedureReturn 0
  EndIf
  ProcedureReturn handle
EndProcedure

Procedure.i QueryNativeBatteryData()
  Protected handle.i
  Protected waitInput.l
  Protected tag.l
  Protected bytes.l
  Protected query.BatteryQueryInformation
  Protected info.BatteryInformation
  Protected wait.BatteryWaitStatus
  Protected status.BatteryStatus
  Protected estimatedSeconds.l
  Protected signedRate.l
  Protected relative.i
  Protected percent.d
  handle = NativeBatteryHandle()
  If handle = 0
    ProcedureReturn #False
  EndIf
  If DeviceIoControl_(handle, #BatteryIoctlQueryTag, @waitInput, SizeOf(Long), @tag, SizeOf(Long), @bytes, 0) = #False Or tag = 0
    CloseHandle_(handle)
    ProcedureReturn #False
  EndIf

  query\BatteryTag = tag
  query\InformationLevel = #BatteryInfoLevelInformation
  query\AtRate = 0
  If DeviceIoControl_(handle, #BatteryIoctlQueryInformation, @query, SizeOf(BatteryQueryInformation), @info, SizeOf(BatteryInformation), @bytes, 0)
    relative = Bool(info\Capabilities & #BatteryCapacityRelative)
    If relative = #False
      If info\FullChargedCapacity > 0 And info\FullChargedCapacity <> -1
        gBattery\FullMWh = info\FullChargedCapacity
      EndIf
      If info\DesignedCapacity > 0 And info\DesignedCapacity <> -1
        gBattery\DesignMWh = info\DesignedCapacity
      EndIf
      If gBattery\DesignMWh > 0.0 And gBattery\FullMWh > 0.0
        gBattery\WearPercent = 100.0 - ((gBattery\FullMWh / gBattery\DesignMWh) * 100.0)
        If gBattery\WearPercent < 0.0 : gBattery\WearPercent = 0.0 : EndIf
      EndIf
      UpdateBatteryCapacityHealth(Date(), gBattery\FullMWh, gBattery\DesignMWh)
    EndIf
    If info\CycleCount > 0 And info\CycleCount <> -1
      gBattery\CycleCount = info\CycleCount
    EndIf
  EndIf

  query\BatteryTag = tag
  query\InformationLevel = #BatteryInfoLevelEstimatedTime
  query\AtRate = 0
  If DeviceIoControl_(handle, #BatteryIoctlQueryInformation, @query, SizeOf(BatteryQueryInformation), @estimatedSeconds, SizeOf(Long), @bytes, 0)
    If estimatedSeconds > 0 And estimatedSeconds <> -1 And estimatedSeconds < 864000
      gBattery\RuntimeValid = #True
      gBattery\RuntimeMinutes = estimatedSeconds / 60
    Else
      gBattery\RuntimeValid = #False
      gBattery\RuntimeMinutes = -1
    EndIf
  Else
    gBattery\RuntimeValid = #False
    gBattery\RuntimeMinutes = -1
  EndIf

  wait\BatteryTag = tag
  wait\Timeout = 0
  wait\PowerState = 0
  wait\LowCapacity = 0
  wait\HighCapacity = 0
  If DeviceIoControl_(handle, #BatteryIoctlQueryStatus, @wait, SizeOf(BatteryWaitStatus), @status, SizeOf(BatteryStatus), @bytes, 0) = #False
    CloseHandle_(handle)
    ProcedureReturn #False
  EndIf
  CloseHandle_(handle)

  gBattery\Valid = #True
  gBattery\Timestamp = Date()
  gBattery\Connected = Bool(status\PowerState & #BatteryPowerOnline)
  gBattery\Charging = Bool(status\PowerState & #BatteryPowerCharging)
  gBattery\EnergySaverOn = WindowsEnergySaverActive()
  RememberBatteryPowerState(gBattery\Connected, gBattery\Charging)
  If relative = #False And status\Capacity > 0 And status\Capacity <> -1
    gBattery\RemainingMWh = status\Capacity
  EndIf
  If status\Voltage > 0 And status\Voltage <> -1
    gBattery\VoltageMV = status\Voltage
  EndIf
  signedRate = status\Rate
  If signedRate <> -1 And relative = #False
    If signedRate < 0
      gBattery\DischargeRateMW = -signedRate
      gBattery\ChargeRateMW = 0.0
    ElseIf signedRate > 0
      gBattery\ChargeRateMW = signedRate
      gBattery\DischargeRateMW = 0.0
    Else
      gBattery\ChargeRateMW = 0.0
      gBattery\DischargeRateMW = 0.0
    EndIf
  EndIf
  gBattery\DisconnectedBattery = Bool((status\PowerState & #BatteryPowerOnline) = 0 Or (status\PowerState & #BatteryPowerDischarging) Or gBattery\DischargeRateMW > 0.0)
  If gBattery\FullMWh > 0.0 And gBattery\RemainingMWh > 0.0
    percent = (gBattery\RemainingMWh / gBattery\FullMWh) * 100.0
    If percent > 100.0 : percent = 100.0 : EndIf
    gBattery\Percent = percent
  EndIf
  ProcedureReturn #True
EndProcedure

; Compact elapsed-duration display for session, off-time, and daily summaries.
Procedure.s FormatDurationSeconds(seconds.q)
  Protected hours.q
  Protected mins.q
  If seconds < 0
    seconds = 0
  EndIf
  hours = seconds / 3600
  mins = (seconds % 3600) / 60
  If hours >= 24
    ProcedureReturn Str(hours / 24) + "d " + Str(hours % 24) + "h"
  EndIf
  If hours > 0
    ProcedureReturn Str(hours) + "h " + RSet(Str(mins), 2, "0") + "m"
  EndIf
  ProcedureReturn Str(mins) + "m"
EndProcedure

Procedure.i NormalizeBatteryGraphHours(hours.i)
  Select hours
    Case 1, 3, 6, 12, 18, 24, 36, 48, 60, 72, #BatteryGraphMaxWindowHours
      ProcedureReturn hours
    Case 35
      ProcedureReturn 36
  EndSelect
  ProcedureReturn #BatteryGraphDefaultHours
EndProcedure

Procedure.i BatteryGraphHoursIndex(hours.i)
  Select NormalizeBatteryGraphHours(hours)
    Case 1 : ProcedureReturn 0
    Case 3 : ProcedureReturn 1
    Case 6 : ProcedureReturn 2
    Case 12 : ProcedureReturn 3
    Case 18 : ProcedureReturn 4
    Case 24 : ProcedureReturn 5
    Case 36 : ProcedureReturn 6
    Case 48 : ProcedureReturn 7
    Case 60 : ProcedureReturn 8
    Case 72 : ProcedureReturn 9
    Case #BatteryGraphMaxWindowHours : ProcedureReturn 10
  EndSelect
  ProcedureReturn 5
EndProcedure

Procedure.i BatteryGraphHoursFromIndex(index.i)
  Select index
    Case 0 : ProcedureReturn 1
    Case 1 : ProcedureReturn 3
    Case 2 : ProcedureReturn 6
    Case 3 : ProcedureReturn 12
    Case 4 : ProcedureReturn 18
    Case 5 : ProcedureReturn 24
    Case 6 : ProcedureReturn 36
    Case 7 : ProcedureReturn 48
    Case 8 : ProcedureReturn 60
    Case 9 : ProcedureReturn 72
    Case 10 : ProcedureReturn #BatteryGraphMaxWindowHours
  EndSelect
  ProcedureReturn #BatteryGraphDefaultHours
EndProcedure

Procedure.q BatteryGraphWindowSeconds()
  ProcedureReturn NormalizeBatteryGraphHours(gSettings\BatteryGraphHours) * 3600
EndProcedure

Procedure.s BatteryGraphWindowTitle()
  Protected hours.i = NormalizeBatteryGraphHours(gSettings\BatteryGraphHours)
  If hours = #BatteryGraphMaxWindowHours
    ProcedureReturn "Max Battery Graph"
  EndIf
  ProcedureReturn Str(hours) + "h Battery Graph"
EndProcedure

; In-memory graph points are capped by both count and the largest selectable
; graph window. The CSV remains the durable source and is reloaded at startup.
Procedure PruneBatteryGraph(now.q)
  Protected cutoff.q = now - #BatteryGraphMaxWindowSeconds
  Protected removeCount.i
  Protected i.i
  While removeCount < gBatteryGraphCount - 1 And gBatteryGraph(removeCount)\Timestamp < cutoff
    removeCount + 1
  Wend
  If removeCount > 0
    For i = removeCount To gBatteryGraphCount - 1
      gBatteryGraph(i - removeCount) = gBatteryGraph(i)
    Next
    gBatteryGraphCount - removeCount
  EndIf
EndProcedure

; Add one visible graph point. Duplicate timestamps are ignored because WMI
; refresh and forced logging can happen in the same second during startup.
Procedure AddBatteryGraphPoint(timestamp.q, percent.d, connected.i, charging.i, energySaverOn.i = #False, disconnectedBattery.i = -1, remainingMWh.d = 0.0, fullMWh.d = 0.0, dischargeRateMW.d = 0.0, chargeRateMW.d = 0.0, screenOnKnown.i = #False, screenOn.i = #False, brightnessPercent.i = -1)
  Protected i.i
  Protected phase.i
  If percent < 0.0
    ProcedureReturn
  EndIf
  If disconnectedBattery < 0
    disconnectedBattery = Bool(connected = #False)
  EndIf
  phase = BatteryOperatingPhase(connected, charging, disconnectedBattery)
  If gBatteryGraphCount > 0 And gBatteryGraph(gBatteryGraphCount - 1)\Timestamp = timestamp
    gBatteryGraph(gBatteryGraphCount - 1)\Percent = percent
    gBatteryGraph(gBatteryGraphCount - 1)\Connected = connected
    gBatteryGraph(gBatteryGraphCount - 1)\Charging = charging
    gBatteryGraph(gBatteryGraphCount - 1)\DisconnectedBattery = disconnectedBattery
    gBatteryGraph(gBatteryGraphCount - 1)\RemainingMWh = remainingMWh
    gBatteryGraph(gBatteryGraphCount - 1)\FullMWh = fullMWh
    gBatteryGraph(gBatteryGraphCount - 1)\DischargeRateMW = dischargeRateMW
    gBatteryGraph(gBatteryGraphCount - 1)\ChargeRateMW = chargeRateMW
    gBatteryGraph(gBatteryGraphCount - 1)\EnergySaverOn = Bool(energySaverOn)
    gBatteryGraph(gBatteryGraphCount - 1)\Phase = phase
    gBatteryGraph(gBatteryGraphCount - 1)\ScreenOnKnown = Bool(screenOnKnown)
    gBatteryGraph(gBatteryGraphCount - 1)\ScreenOn = Bool(screenOn)
    gBatteryGraph(gBatteryGraphCount - 1)\BrightnessPercent = brightnessPercent
    ProcedureReturn
  EndIf
  If gBatteryGraphCount < #BatteryGraphMaxPoints
    gBatteryGraph(gBatteryGraphCount)\Timestamp = timestamp
    gBatteryGraph(gBatteryGraphCount)\Percent = percent
    gBatteryGraph(gBatteryGraphCount)\Connected = connected
    gBatteryGraph(gBatteryGraphCount)\Charging = charging
    gBatteryGraph(gBatteryGraphCount)\DisconnectedBattery = disconnectedBattery
    gBatteryGraph(gBatteryGraphCount)\RemainingMWh = remainingMWh
    gBatteryGraph(gBatteryGraphCount)\FullMWh = fullMWh
    gBatteryGraph(gBatteryGraphCount)\DischargeRateMW = dischargeRateMW
    gBatteryGraph(gBatteryGraphCount)\ChargeRateMW = chargeRateMW
    gBatteryGraph(gBatteryGraphCount)\EnergySaverOn = Bool(energySaverOn)
    gBatteryGraph(gBatteryGraphCount)\Phase = phase
    gBatteryGraph(gBatteryGraphCount)\ScreenOnKnown = Bool(screenOnKnown)
    gBatteryGraph(gBatteryGraphCount)\ScreenOn = Bool(screenOn)
    gBatteryGraph(gBatteryGraphCount)\BrightnessPercent = brightnessPercent
    gBatteryGraphCount + 1
  Else
    For i = 1 To #BatteryGraphMaxPoints - 1
      gBatteryGraph(i - 1) = gBatteryGraph(i)
    Next
    gBatteryGraph(#BatteryGraphMaxPoints - 1)\Timestamp = timestamp
    gBatteryGraph(#BatteryGraphMaxPoints - 1)\Percent = percent
    gBatteryGraph(#BatteryGraphMaxPoints - 1)\Connected = connected
    gBatteryGraph(#BatteryGraphMaxPoints - 1)\Charging = charging
    gBatteryGraph(#BatteryGraphMaxPoints - 1)\DisconnectedBattery = disconnectedBattery
    gBatteryGraph(#BatteryGraphMaxPoints - 1)\RemainingMWh = remainingMWh
    gBatteryGraph(#BatteryGraphMaxPoints - 1)\FullMWh = fullMWh
    gBatteryGraph(#BatteryGraphMaxPoints - 1)\DischargeRateMW = dischargeRateMW
    gBatteryGraph(#BatteryGraphMaxPoints - 1)\ChargeRateMW = chargeRateMW
    gBatteryGraph(#BatteryGraphMaxPoints - 1)\EnergySaverOn = Bool(energySaverOn)
    gBatteryGraph(#BatteryGraphMaxPoints - 1)\Phase = phase
    gBatteryGraph(#BatteryGraphMaxPoints - 1)\ScreenOnKnown = Bool(screenOnKnown)
    gBatteryGraph(#BatteryGraphMaxPoints - 1)\ScreenOn = Bool(screenOn)
    gBatteryGraph(#BatteryGraphMaxPoints - 1)\BrightnessPercent = brightnessPercent
  EndIf
  PruneBatteryGraph(timestamp)
EndProcedure

; Average-breaks mark intervals that must not count as active battery drain:
; PC power events, app restarts, reinstall closes, or manual reset boundaries.
Procedure PruneBatteryAverageBreaks(now.q)
  Protected cutoff.q = now - #BatteryGraphMaxWindowSeconds
  Protected removeCount.i
  Protected i.i
  While removeCount < gBatteryAverageBreakCount And gBatteryAverageBreakTime(removeCount) < cutoff
    removeCount + 1
  Wend
  If removeCount > 0
    For i = removeCount To gBatteryAverageBreakCount - 1
      gBatteryAverageBreakTime(i - removeCount) = gBatteryAverageBreakTime(i)
    Next
    gBatteryAverageBreakCount - removeCount
  EndIf
EndProcedure

; App breaks are tracked separately from power breaks. They reset averages but
; do not create PC-off loss summaries or graph event markers.
Procedure PruneBatteryAppBreaks(now.q)
  Protected cutoff.q = now - #BatteryGraphMaxWindowSeconds
  Protected removeCount.i
  Protected i.i
  While removeCount < gBatteryAppBreakCount And gBatteryAppBreakTime(removeCount) < cutoff
    removeCount + 1
  Wend
  If removeCount > 0
    For i = removeCount To gBatteryAppBreakCount - 1
      gBatteryAppBreakTime(i - removeCount) = gBatteryAppBreakTime(i)
    Next
    gBatteryAppBreakCount - removeCount
  EndIf
EndProcedure

; Mark a timestamp where active-drain averaging should restart.
Procedure AddBatteryAverageBreak(timestamp.q)
  Protected i.i
  If timestamp <= 0
    ProcedureReturn
  EndIf
  If gBatteryAverageBreakCount > 0 And gBatteryAverageBreakTime(gBatteryAverageBreakCount - 1) = timestamp
    ProcedureReturn
  EndIf
  If gBatteryAverageBreakCount < #BatteryGraphMaxPoints
    gBatteryAverageBreakTime(gBatteryAverageBreakCount) = timestamp
    gBatteryAverageBreakCount + 1
  Else
    For i = 1 To #BatteryGraphMaxPoints - 1
      gBatteryAverageBreakTime(i - 1) = gBatteryAverageBreakTime(i)
    Next
    gBatteryAverageBreakTime(#BatteryGraphMaxPoints - 1) = timestamp
  EndIf
  PruneBatteryAverageBreaks(timestamp)
EndProcedure

; Mark an app lifecycle/status boundary. These rows stay visible in the log.
Procedure AddBatteryAppBreak(timestamp.q)
  Protected i.i
  If timestamp <= 0
    ProcedureReturn
  EndIf
  If gBatteryAppBreakCount > 0 And gBatteryAppBreakTime(gBatteryAppBreakCount - 1) = timestamp
    ProcedureReturn
  EndIf
  If gBatteryAppBreakCount < #BatteryGraphMaxPoints
    gBatteryAppBreakTime(gBatteryAppBreakCount) = timestamp
    gBatteryAppBreakCount + 1
  Else
    For i = 1 To #BatteryGraphMaxPoints - 1
      gBatteryAppBreakTime(i - 1) = gBatteryAppBreakTime(i)
    Next
    gBatteryAppBreakTime(#BatteryGraphMaxPoints - 1) = timestamp
  EndIf
  PruneBatteryAppBreaks(timestamp)
EndProcedure

; Power event markers are kept for graph labels and session summaries.
Procedure PruneBatteryEvents(now.q)
  Protected cutoff.q = now - #BatteryGraphMaxWindowSeconds
  Protected removeCount.i
  Protected i.i
  While removeCount < gBatteryEventCount And gBatteryEvents(removeCount)\Timestamp < cutoff
    removeCount + 1
  Wend
  If removeCount > 0
    For i = removeCount To gBatteryEventCount - 1
      gBatteryEvents(i - removeCount) = gBatteryEvents(i)
    Next
    gBatteryEventCount - removeCount
  EndIf
EndProcedure

; Add a PC power-event marker to the in-memory graph/event list.
Procedure AddBatteryEventPoint(timestamp.q, eventName$)
  Protected i.i
  eventName$ = CleanBatteryEventName(eventName$)
  If timestamp <= 0 Or eventName$ = ""
    ProcedureReturn
  EndIf
  If gBatteryEventCount > 0 And gBatteryEvents(gBatteryEventCount - 1)\Timestamp = timestamp And gBatteryEvents(gBatteryEventCount - 1)\Name = eventName$
    ProcedureReturn
  EndIf
  If BatteryEventDuplicateNear(timestamp, eventName$)
    ProcedureReturn
  EndIf
  If gBatteryEventCount < #BatteryGraphMaxPoints
    gBatteryEvents(gBatteryEventCount)\Timestamp = timestamp
    gBatteryEvents(gBatteryEventCount)\Name = eventName$
    gBatteryEventCount + 1
  Else
    For i = 1 To #BatteryGraphMaxPoints - 1
      gBatteryEvents(i - 1) = gBatteryEvents(i)
    Next
    gBatteryEvents(#BatteryGraphMaxPoints - 1)\Timestamp = timestamp
    gBatteryEvents(#BatteryGraphMaxPoints - 1)\Name = eventName$
  EndIf
  PruneBatteryEvents(timestamp)
EndProcedure

; These event rows represent time when the machine was not actively running, so
; active drain calculations must not bridge across them.
Procedure.i BatteryEventBreaksAverage(eventName$)
  Protected lower$ = LCase(eventName$)
  ProcedureReturn Bool(FindString(lower$, "sleep", 1) Or FindString(lower$, "hibernate", 1) Or FindString(lower$, "wake", 1) Or FindString(lower$, "shutdown", 1) Or FindString(lower$, "startup", 1) Or FindString(lower$, "improper", 1))
EndProcedure

; Test whether a time interval crosses a break. All interval helpers use sorted
; timestamp arrays and are intentionally inclusive to avoid edge leakage.
Procedure.i BatteryIntervalHasAverageBreak(startTime.q, endTime.q)
  Protected i.i
  If endTime < startTime
    ProcedureReturn #True
  EndIf
  For i = gBatteryAverageBreakCount - 1 To 0 Step -1
    If gBatteryAverageBreakTime(i) <= startTime
      ProcedureReturn #False
    EndIf
    If gBatteryAverageBreakTime(i) <= endTime
      ProcedureReturn #True
    EndIf
  Next
  ProcedureReturn #False
EndProcedure

; App breaks reset rolling average samples without counting as sleep/shutdown.
Procedure.i BatteryIntervalHasAppBreak(startTime.q, endTime.q)
  Protected i.i
  If endTime < startTime
    ProcedureReturn #True
  EndIf
  For i = gBatteryAppBreakCount - 1 To 0 Step -1
    If gBatteryAppBreakTime(i) <= startTime
      ProcedureReturn #False
    EndIf
    If gBatteryAppBreakTime(i) <= endTime
      ProcedureReturn #True
    EndIf
  Next
  ProcedureReturn #False
EndProcedure

; Power breaks are the subset used by graph off-time markers and off-loss stats.
Procedure.i BatteryIntervalHasPowerBreak(startTime.q, endTime.q)
  Protected i.i
  If endTime < startTime
    ProcedureReturn #True
  EndIf
  For i = gBatteryEventCount - 1 To 0 Step -1
    If gBatteryEvents(i)\Timestamp <= startTime
      ProcedureReturn #False
    EndIf
    If gBatteryEvents(i)\Timestamp <= endTime And BatteryEventBreaksAverage(gBatteryEvents(i)\Name)
      ProcedureReturn #True
    EndIf
  Next
  ProcedureReturn #False
EndProcedure

Procedure.i BatteryIntervalHasSleepHibernateBreak(startTime.q, endTime.q)
  Protected i.i
  If endTime < startTime
    ProcedureReturn #False
  EndIf
  For i = gBatteryEventCount - 1 To 0 Step -1
    If gBatteryEvents(i)\Timestamp <= startTime
      ProcedureReturn #False
    EndIf
    If gBatteryEvents(i)\Timestamp <= endTime And BatteryEventIsSleepHibernate(gBatteryEvents(i)\Name)
      ProcedureReturn #True
    EndIf
  Next
  ProcedureReturn #False
EndProcedure

Procedure.i BatteryIntervalHasSleepHibernateMarkerNearX(startTime.q, endTime.q, markerX.i, graphStartTime.q, graphLeft.i, graphXScale.d, markerThreshold.i)
  Protected i.i
  Protected eventX.i
  Protected shortLabel$
  If endTime < startTime
    ProcedureReturn #False
  EndIf
  For i = gBatteryEventCount - 1 To 0 Step -1
    If gBatteryEvents(i)\Timestamp < startTime
      ProcedureReturn #False
    EndIf
    If gBatteryEvents(i)\Timestamp <= endTime
      shortLabel$ = BatteryEventShortName(gBatteryEvents(i)\Name)
      If shortLabel$ = "Z" Or shortLabel$ = "H" Or BatteryEventIsSleepHibernate(gBatteryEvents(i)\Name)
        eventX = Round(graphLeft + ((gBatteryEvents(i)\Timestamp - graphStartTime) * graphXScale), #PB_Round_Nearest)
        If Abs(eventX - markerX) <= markerThreshold
          ProcedureReturn #True
        EndIf
      EndIf
    EndIf
  Next
  ProcedureReturn #False
EndProcedure

; Missing samples beyond this threshold are candidates for offline-looking gaps.
Procedure.i BatteryGraphFlatGapSeconds()
  Protected gap.i = (ClampInt(gSettings\BatteryLogIntervalMinutes, 1, 1440) * 120) + 60
  Protected refreshGap.i = ClampInt(gSettings\BatteryRefreshSeconds, 5, 3600) * 4
  If refreshGap > gap
    gap = refreshGap
  EndIf
  If gap < 600
    gap = 600
  EndIf
  ProcedureReturn gap
EndProcedure

; Decide whether two visible battery samples should be joined as offline/event
; time. Short PowerPilot restarts are not red, but long app-closed gaps still
; mean the graph had no active samples and should not inherit blue/green state.
Procedure.i BatteryGraphOfflineGap(startTime.q, endTime.q)
  Protected elapsed.q
  If endTime < startTime
    ProcedureReturn #True
  EndIf
  If BatteryIntervalHasPowerBreak(startTime, endTime)
    ProcedureReturn #True
  EndIf
  elapsed = endTime - startTime
  If elapsed <= BatteryGraphFlatGapSeconds()
    ProcedureReturn #False
  EndIf
  If BatteryIntervalHasAppBreak(startTime, endTime)
    ProcedureReturn Bool(elapsed >= #BatteryGraphLongAppGapSeconds)
  EndIf
  ProcedureReturn #True
EndProcedure

; Reset the simple last-sample pair used by instant measured-percent drain.
Procedure ResetBatteryAverageSamples()
  gBatteryLastSampleTime = 0
  gBatteryLastSamplePercent = 0.0
  gBatteryLastSampleRemainingMWh = 0.0
  gBatteryFlatSampleCount = 0
  gBatteryOnBatterySince = 0
EndProcedure

; Versioned exe names let installers use side-by-side updates while the newly
; started app closes/removes older builds in the background.
Procedure.i IsPowerPilotVersionedExeName(exeName$)
  exeName$ = LCase(exeName$)
  ProcedureReturn Bool(Left(exeName$, 12) = "powerpilot_v" And Right(exeName$, 4) = ".exe" And FindString(exeName$, "_setup", 1) = 0)
EndProcedure

; Extract only the version part from PowerPilot_Vx.y...exe.
Procedure.s PowerPilotVersionFromExeName(exeName$)
  If IsPowerPilotVersionedExeName(exeName$) = #False
    ProcedureReturn ""
  EndIf
  ProcedureReturn Left(Mid(exeName$, 13), Len(exeName$) - 16)
EndProcedure

; Numeric dotted-version compare for app filenames. Missing segments are
; treated as zero, so both short and four-part versions compare cleanly.
Procedure.i CompareVersionStrings(leftVersion$, rightVersion$)
  Protected i.i
  Protected leftPart.i
  Protected rightPart.i
  For i = 1 To 4
    leftPart = Val(StringField(leftVersion$, i, "."))
    rightPart = Val(StringField(rightVersion$, i, "."))
    If leftPart < rightPart
      ProcedureReturn -1
    ElseIf leftPart > rightPart
      ProcedureReturn 1
    EndIf
  Next
  ProcedureReturn 0
EndProcedure

; Same-version reinstalls must overwrite the running exe, so setup still has to
; stop that exact process before copying files. This helper is called by setup
; first, as the original user, to leave a truthful lifecycle row in the log.
Procedure.i LogUpdateCloseIfSameExeRunning()
  Protected ownPid.i = GetCurrentProcessId_()
  Protected ownName$ = LCase(GetFilePart(ProgramFilename()))
  Protected command$
  Protected output$
  Protected snapshot.i
  Protected entry.PowerPilotProcessEntry32
  Protected foundRunningCopy.i
  command$ = "$ownPid=" + Str(ownPid) + "; $ownName=" + PowerShellLiteral(ownName$) + "; @((Get-Process PowerPilot_V* -ErrorAction SilentlyContinue) | Where-Object { $_.Id -ne $ownPid -and (($_.ProcessName + '.exe').ToLowerInvariant()) -eq $ownName }).Count"
  output$ = Trim(PowerShellCapture(command$, 5000))
  If Val(output$) > 0
    WriteBatteryAppEvent("PowerPilot update close")
    ProcedureReturn #True
  EndIf

  snapshot = CreateToolhelp32Snapshot_(#TH32CS_SNAPPROCESS, 0)
  If snapshot <> #INVALID_HANDLE_VALUE
    entry\dwSize = SizeOf(PowerPilotProcessEntry32)
    If Process32First_(snapshot, @entry)
      Repeat
        If entry\th32ProcessID <> ownPid And LCase(PeekS(@entry\szExeFile[0])) = ownName$
          foundRunningCopy = #True
          Break
        EndIf
      Until Process32Next_(snapshot, @entry) = #False
    EndIf
    CloseHandle_(snapshot)
  EndIf
  If foundRunningCopy
    WriteBatteryAppEvent("PowerPilot update close")
  EndIf
  ProcedureReturn foundRunningCopy
EndProcedure

; Normal version upgrades install the new exe side-by-side, then close the old
; tray app. Setup calls this helper before cleanup starts so the log gets the
; update-close row even if Windows later requires a force-stop to unlock files.
Procedure.i LogUpdateCloseIfAnyPowerPilotRunning()
  Protected ownPid.i = GetCurrentProcessId_()
  Protected command$
  Protected output$
  Protected snapshot.i
  Protected entry.PowerPilotProcessEntry32
  Protected exeName$
  Protected foundRunningCopy.i
  command$ = "$ownPid=" + Str(ownPid) + "; @((Get-Process PowerPilot_V* -ErrorAction SilentlyContinue) | Where-Object { $_.Id -ne $ownPid -and $_.ProcessName -notmatch '_Setup$' }).Count"
  output$ = Trim(PowerShellCapture(command$, 5000))
  If Val(output$) > 0
    WriteBatteryAppEvent("PowerPilot update close")
    ProcedureReturn #True
  EndIf

  snapshot = CreateToolhelp32Snapshot_(#TH32CS_SNAPPROCESS, 0)
  If snapshot <> #INVALID_HANDLE_VALUE
    entry\dwSize = SizeOf(PowerPilotProcessEntry32)
    If Process32First_(snapshot, @entry)
      Repeat
        exeName$ = LCase(PeekS(@entry\szExeFile[0]))
        If entry\th32ProcessID <> ownPid And PowerPilotVersionFromExeName(exeName$) <> ""
          foundRunningCopy = #True
          Break
        EndIf
      Until Process32Next_(snapshot, @entry) = #False
    EndIf
    CloseHandle_(snapshot)
  EndIf
  If foundRunningCopy
    WriteBatteryAppEvent("PowerPilot update close")
  EndIf
  ProcedureReturn foundRunningCopy
EndProcedure

; Normal startup only needs cleanup if an older executable is actually running.
; When snapshot enumeration fails, leave the existing cleanup path in charge.
Procedure.i OlderPowerPilotMayBeRunning()
  Protected snapshot.i = CreateToolhelp32Snapshot_(#TH32CS_SNAPPROCESS, 0)
  Protected entry.PowerPilotProcessEntry32, version$, needed.i = #True
  If snapshot = #INVALID_HANDLE_VALUE : ProcedureReturn #True : EndIf
  entry\dwSize = SizeOf(PowerPilotProcessEntry32)
  If Process32First_(snapshot, @entry)
    Repeat
      version$ = PowerPilotVersionFromExeName(PeekS(@entry\szExeFile[0]))
      If entry\th32ProcessID <> GetCurrentProcessId_() And version$ <> "" And CompareVersionStrings(version$, #AppVersion$) < 0
        Break
      EndIf
      If Not Process32Next_(snapshot, @entry)
        needed = Bool(GetLastError_() <> #ERROR_NO_MORE_FILES)
        Break
      EndIf
    ForEver
  EndIf
  CloseHandle_(snapshot)
  ProcedureReturn needed
EndProcedure

; Close older running PowerPilot versions and optionally delete old app files.
; The current process and exact current exe name are excluded so an install
; refresh can launch the new app before cleanup completes.
Procedure.i CleanupOldPowerPilotVersions(deleteFiles.i = #False, logEvent.i = #True)
  Protected ownPid.i = GetCurrentProcessId_()
  Protected ownName$ = LCase(GetFilePart(ProgramFilename()))
  Protected ownVersion$ = #AppVersion$
  Protected dq$ = Chr(34)
  Protected command$
  Protected output$
  Protected line$
  Protected i.i
  Protected snapshot.i
  Protected entry.PowerPilotProcessEntry32
  Protected exeName$
  Protected exeVersion$
  Protected processHandle.i
  Protected closed.i
  Protected forced.i
  Protected removed.i
  Protected cleanupText$
  Protected directory.i
  Protected fileName$
  Protected fullPath$

  If Not deleteFiles And Not OlderPowerPilotMayBeRunning()
    ProcedureReturn #True
  EndIf

  ; Prefer PowerShell for process cleanup because it handles version parsing and
  ; elevated Program Files deletion better than manual Toolhelp loops. Before
  ; force-stopping anything, send PowerPilot's private update-close message to
  ; older builds. Fixed builds can then write "PowerPilot update close" to the
  ; log, while older builds still get cleaned up by the fallback stop.
  command$ = "$ErrorActionPreference='SilentlyContinue'; $own=" + PowerShellLiteral(ownName$) + "; $ownVersion=[version]" + PowerShellLiteral(ownVersion$) + "; $app=" + PowerShellLiteral(GetPathPart(ProgramFilename())) + "; $closed=0; $forced=0; $removed=0; "
  command$ + "$targets=@(Get-Process PowerPilot_V* | Where-Object { try { $name=$_.ProcessName + '.exe'; if ($name -ne $own -and $_.ProcessName -notmatch '_Setup$') { $v=[version](($_.ProcessName -replace '^PowerPilot_V','')); $v -lt $ownVersion } else { $false } } catch { $false } }); "
  command$ + "if($targets.Count -gt 0) { $sig='using System; using System.Runtime.InteropServices; public static class PPWin { public delegate bool EnumWindowsProc(IntPtr h, IntPtr l); [DllImport(" + dq$ + "user32.dll" + dq$ + ")] public static extern bool EnumWindows(EnumWindowsProc cb, IntPtr l); [DllImport(" + dq$ + "user32.dll" + dq$ + ")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p); [DllImport(" + dq$ + "user32.dll" + dq$ + ")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l); }'; Add-Type $sig; foreach($p in $targets) { $script:targetPid=[uint32]$p.Id; $callback=[PPWin+EnumWindowsProc]{ param([IntPtr]$h,[IntPtr]$l) $pid=0; [PPWin]::GetWindowThreadProcessId($h,[ref]$pid) | Out-Null; if($pid -eq $script:targetPid) { [PPWin]::PostMessage($h," + Str(#WM_POWERPILOT_UPDATE_CLOSE) + ",[IntPtr]::Zero,[IntPtr]::Zero) | Out-Null }; return $true }; [PPWin]::EnumWindows($callback,[IntPtr]::Zero) | Out-Null }; Start-Sleep -Milliseconds 1200; foreach($p in $targets) { try { $p.Refresh(); if($p.HasExited) { $closed++ } else { Stop-Process -Id $p.Id -Force; $closed++; $forced++ } } catch { $closed++ } } }; "
  If deleteFiles
    command$ + "Start-Sleep -Milliseconds 500; Get-ChildItem -LiteralPath $app -Filter 'PowerPilot_V*.exe' | ForEach-Object { try { if ($_.Name -ne $own -and $_.Name -notlike '*_Setup.exe') { $v=[version](($_.BaseName -replace '^PowerPilot_V','')); if ($v -lt $ownVersion) { Remove-Item -LiteralPath $_.FullName -Force; $removed++ } } } catch {} }; "
  EndIf
  command$ + "'cleanup|closed=' + $closed + '|forced=' + $forced + '|removed=' + $removed"
  output$ = PowerShellCapture(command$, 8000)
  For i = 1 To CountString(output$, #LF$) + 1
    line$ = Trim(StringField(output$, i, #LF$))
    If Left(line$, 8) = "cleanup|"
      closed = Val(BatteryFieldValue(line$, "closed"))
      forced = Val(BatteryFieldValue(line$, "forced"))
      removed = Val(BatteryFieldValue(line$, "removed"))
      If logEvent And (closed > 0 Or removed > 0)
        If forced > 0
          WriteBatteryAppEvent("PowerPilot update close")
        EndIf
        cleanupText$ = CleanupOldPowerPilotText(closed, removed)
        If cleanupText$ <> ""
          WriteBatteryAppEvent(cleanupText$)
        EndIf
      EndIf
      ProcedureReturn #True
    EndIf
  Next

  ; If PowerShell is unavailable or blocked, fall back to native process
  ; enumeration. The fallback can close processes and delete files when rights
  ; allow, but does not rely on shell command availability.
  snapshot = CreateToolhelp32Snapshot_(#TH32CS_SNAPPROCESS, 0)
  If snapshot <> #INVALID_HANDLE_VALUE
    entry\dwSize = SizeOf(PowerPilotProcessEntry32)
    If Process32First_(snapshot, @entry)
      Repeat
        exeName$ = PeekS(@entry\szExeFile[0])
        exeVersion$ = PowerPilotVersionFromExeName(exeName$)
        If exeVersion$ <> "" And LCase(exeName$) <> ownName$ And entry\th32ProcessID <> ownPid And CompareVersionStrings(exeVersion$, ownVersion$) < 0
          processHandle = OpenProcess_(#PROCESS_TERMINATE | #PROCESS_QUERY_LIMITED_INFORMATION, #False, entry\th32ProcessID)
          If processHandle
            If TerminateProcess_(processHandle, 0)
              closed + 1
            EndIf
            CloseHandle_(processHandle)
          EndIf
        EndIf
      Until Process32Next_(snapshot, @entry) = #False
    EndIf
    CloseHandle_(snapshot)
  EndIf

  If deleteFiles
    Delay(500)
    directory = ExamineDirectory(#PB_Any, GetPathPart(ProgramFilename()), "PowerPilot_V*.exe")
    If directory
      While NextDirectoryEntry(directory)
        If DirectoryEntryType(directory) = #PB_DirectoryEntry_File
          fileName$ = DirectoryEntryName(directory)
          exeVersion$ = PowerPilotVersionFromExeName(fileName$)
          If exeVersion$ <> "" And LCase(fileName$) <> ownName$ And CompareVersionStrings(exeVersion$, ownVersion$) < 0
            fullPath$ = GetPathPart(ProgramFilename()) + fileName$
            If DeleteFile(fullPath$)
              removed + 1
            EndIf
          EndIf
        EndIf
      Wend
      FinishDirectory(directory)
    EndIf
  EndIf

  If logEvent And (closed > 0 Or removed > 0)
    cleanupText$ = CleanupOldPowerPilotText(closed, removed)
    If cleanupText$ <> ""
      WriteBatteryAppEvent(cleanupText$)
    EndIf
  EndIf
  ProcedureReturn #True
EndProcedure

; Locate the graph point at or before an event time for session summary text.
Procedure.i BatteryGraphIndexBefore(timestamp.q)
  Protected i.i
  For i = gBatteryGraphCount - 1 To 0 Step -1
    If gBatteryGraph(i)\Timestamp <= timestamp
      ProcedureReturn i
    EndIf
  Next
  ProcedureReturn -1
EndProcedure

; Locate the graph point at or after an event time for session summary text.
Procedure.i BatteryGraphIndexAfter(timestamp.q)
  Protected i.i
  For i = 0 To gBatteryGraphCount - 1
    If gBatteryGraph(i)\Timestamp >= timestamp
      ProcedureReturn i
    EndIf
  Next
  ProcedureReturn -1
EndProcedure

; Compact event labels for graph markers and summaries.
Procedure.i BatteryEventIsSleepHibernate(eventName$)
  Protected lower$ = LCase(eventName$)
  ProcedureReturn Bool((FindString(lower$, "sleep", 1) Or FindString(lower$, "suspend", 1)) And (FindString(lower$, "hibernate", 1) Or FindString(lower$, "hibernation", 1)))
EndProcedure

Procedure.s BatteryEventShortName(eventName$)
  Protected lower$ = LCase(eventName$)
  Protected label$
  Protected wakeLike.i = Bool(FindString(lower$, "wake", 1) Or FindString(lower$, "resume", 1) Or FindString(lower$, "return", 1))
  Protected sleepLike.i = Bool(FindString(lower$, "sleep", 1) Or FindString(lower$, "suspend", 1))
  Protected hibernateLike.i = Bool(FindString(lower$, "hibernate", 1) Or FindString(lower$, "hibernation", 1))
  If FindString(lower$, "improper", 1)
    label$ + "!"
  EndIf
  If wakeLike
    label$ + "W"
  ElseIf hibernateLike
    label$ + "H"
  ElseIf sleepLike
    label$ + "Z"
  EndIf
  If FindString(lower$, "shutdown", 1)
    label$ + "S"
  EndIf
  If FindString(lower$, "startup", 1)
    label$ + "P"
  EndIf
  If label$ <> ""
    ProcedureReturn label$
  EndIf
  ProcedureReturn "E"
EndProcedure

Procedure.s BatteryEventDuplicateKey(eventName$)
  Protected label$ = BatteryEventShortName(eventName$)
  If label$ = "W"
    ProcedureReturn "W"
  EndIf
  If BatteryEventIsSleepHibernate(eventName$) Or label$ = "Z" Or label$ = "H"
    ProcedureReturn "SLEEP"
  EndIf
  ProcedureReturn ""
EndProcedure

Procedure.i BatteryEventDuplicateNear(timestamp.q, eventName$, windowSeconds.i = #BatteryDuplicateEventSeconds)
  Protected duplicateKey$ = BatteryEventDuplicateKey(eventName$)
  Protected i.i
  If timestamp <= 0 Or duplicateKey$ = ""
    ProcedureReturn #False
  EndIf
  For i = gBatteryEventCount - 1 To 0 Step -1
    If timestamp - gBatteryEvents(i)\Timestamp > windowSeconds
      ProcedureReturn #False
    EndIf
    If Abs(timestamp - gBatteryEvents(i)\Timestamp) <= windowSeconds
      If BatteryEventDuplicateKey(gBatteryEvents(i)\Name) = duplicateKey$
        ProcedureReturn #True
      EndIf
    EndIf
  Next
  ProcedureReturn #False
EndProcedure

Procedure.i BatteryLogEventDuplicateNear(timestamp.q, eventName$, windowSeconds.i = #BatteryDuplicateEventSeconds)
  Protected duplicateKey$ = BatteryEventDuplicateKey(eventName$)
  Protected path$ = BatteryLogPath()
  Protected line$
  Protected row.BatteryLogRow
  If timestamp <= 0 Or duplicateKey$ = "" Or FileSize(path$) <= 0
    ProcedureReturn #False
  EndIf
  If ReadFile(0, path$)
    While Eof(0) = 0
      line$ = ReadString(0)
      If ParseBatteryLogRow(line$, @row) And row\RowType = #BatteryLogRowEvent$
        If Abs(timestamp - row\Timestamp) <= windowSeconds And BatteryEventDuplicateKey(row\EventName) = duplicateKey$
          CloseFile(0)
          ProcedureReturn #True
        EndIf
      EndIf
    Wend
    CloseFile(0)
  EndIf
  ProcedureReturn #False
EndProcedure

Procedure.i BatteryGraphSegmentVisible(index.i, startTime.q, endTime.q)
  If index <= 0 Or index >= gBatteryGraphCount
    ProcedureReturn #False
  EndIf
  ProcedureReturn Bool(gBatteryGraph(index - 1)\Timestamp <= endTime And gBatteryGraph(index)\Timestamp >= startTime)
EndProcedure

Procedure.d BatteryGraphSegmentPercentAt(index.i, timestamp.q)
  Protected startSample.q
  Protected endSample.q
  Protected fraction.d
  If index <= 0 Or index >= gBatteryGraphCount
    ProcedureReturn 0.0
  EndIf
  startSample = gBatteryGraph(index - 1)\Timestamp
  endSample = gBatteryGraph(index)\Timestamp
  If endSample <= startSample
    ProcedureReturn gBatteryGraph(index)\Percent
  EndIf
  If timestamp <= startSample
    ProcedureReturn gBatteryGraph(index - 1)\Percent
  EndIf
  If timestamp >= endSample
    ProcedureReturn gBatteryGraph(index)\Percent
  EndIf
  fraction = (timestamp - startSample) * 1.0 / (endSample - startSample)
  ProcedureReturn gBatteryGraph(index - 1)\Percent + ((gBatteryGraph(index)\Percent - gBatteryGraph(index - 1)\Percent) * fraction)
EndProcedure

; Build the Battery Stats tab text from in-memory graph/event data. Active drain
; excludes intervals broken by power events, app lifecycle rows, or large gaps.
Procedure RefreshBatteryStatsSummary()
  If Not MainWindowVisible() Or GetGadgetState(#GadgetPanel) <> #TabBatteryStats
    ProcedureReturn
  EndIf
  Protected now.q = Date()
  Protected dayStart.q = ParseDate("%yyyy-%mm-%dd %hh:%ii:%ss", FormatDate("%yyyy-%mm-%dd 00:00:00", now))
  Protected i.i
  Protected elapsed.q
  Protected activeElapsed.q
  Protected activeDrain.d
  Protected offLoss.d
  Protected offCount.i
  Protected minPct.d = 101.0
  Protected maxPct.d = -1.0
  Protected lastEvent$
  Protected lastEventTime.q
  Protected session$
  Protected daily$
  Protected off$
  Protected beforeIndex.i
  Protected afterIndex.i
  Protected lastGap$
  Protected change.d
  If IsGadget(#GadgetBatterySessionSummary) = #False
    ProcedureReturn
  EndIf
  PruneBatteryAppBreaks(now)
  For i = 0 To gBatteryEventCount - 1
    If gBatteryEvents(i)\Timestamp > 0
      lastEvent$ = gBatteryEvents(i)\Name
      lastEventTime = gBatteryEvents(i)\Timestamp
    EndIf
  Next
  If lastEvent$ <> ""
    session$ = "Latest event: " + lastEvent$ + " at " + DisplayTimestamp(lastEventTime) + " (" + FormatDurationSeconds(now - lastEventTime) + " ago)"
    beforeIndex = BatteryGraphIndexBefore(lastEventTime)
    afterIndex = BatteryGraphIndexAfter(lastEventTime)
    If beforeIndex >= 0 And afterIndex >= 0 And afterIndex <> beforeIndex
      change = gBatteryGraph(afterIndex)\Percent - gBatteryGraph(beforeIndex)\Percent
      session$ + #CRLF$ + "Battery around event: " + StrD(gBatteryGraph(beforeIndex)\Percent, 1) + "% -> " + StrD(gBatteryGraph(afterIndex)\Percent, 1) + "% (" + StrD(change, 1) + "%)"
    EndIf
  Else
    session$ = "No sleep, wake, shutdown, or startup event recorded yet."
  EndIf
  ; Daily min/max can include all graph points from today. Active drain below is
  ; more selective because it should reflect awake/on-battery runtime only.
  For i = 0 To gBatteryGraphCount - 1
    If gBatteryGraph(i)\Timestamp >= dayStart
      If gBatteryGraph(i)\Percent < minPct : minPct = gBatteryGraph(i)\Percent : EndIf
      If gBatteryGraph(i)\Percent > maxPct : maxPct = gBatteryGraph(i)\Percent : EndIf
    EndIf
    If i > 0 And gBatteryGraph(i)\Timestamp >= dayStart
      elapsed = gBatteryGraph(i)\Timestamp - gBatteryGraph(i - 1)\Timestamp
      If elapsed > 0
        If BatteryGraphOfflineGap(gBatteryGraph(i - 1)\Timestamp, gBatteryGraph(i)\Timestamp)
          If gBatteryGraph(i - 1)\Percent > gBatteryGraph(i)\Percent
            change = gBatteryGraph(i - 1)\Percent - gBatteryGraph(i)\Percent
            offLoss + change
            offCount + 1
            lastGap$ = FormatDurationSeconds(elapsed) + ": " + StrD(change, 1) + "% lost"
          EndIf
        ElseIf gBatteryGraph(i - 1)\Connected = #False And gBatteryGraph(i)\Connected = #False
          activeElapsed + elapsed
          If gBatteryGraph(i - 1)\Percent > gBatteryGraph(i)\Percent
            activeDrain + (gBatteryGraph(i - 1)\Percent - gBatteryGraph(i)\Percent)
          EndIf
        EndIf
      EndIf
    EndIf
  Next
  If minPct <= 100.0
    daily$ = "Today: " + StrD(minPct, 1) + "% min, " + StrD(maxPct, 1) + "% max, " + FormatDurationSeconds(activeElapsed) + " active battery time"
    If activeElapsed >= 60 And activeDrain > 0.0
      daily$ + #CRLF$ + "Avg active drain: " + StrD((activeDrain * 3600.0) / activeElapsed, 1) + "%/h while awake on battery"
      daily$ + #CRLF$ + "Total battery used today: " + StrD(activeDrain, 1) + "% (recharging can make this over 100%)"
    Else
      daily$ + #CRLF$ + "Active drain: waiting for more on-battery samples"
    EndIf
    If gBatteryStableFullMWh > 0.0 And gBatteryStableDesignMWh > 0.0
      daily$ + #CRLF$ + "Health: " + StrD(gBatteryStableWearPercent, 1) + "% wear stable, " + Str(gBattery\CycleCount) + " cycles"
    ElseIf gBattery\WearPercent >= 0.0
      daily$ + #CRLF$ + "Health: " + StrD(gBattery\WearPercent, 1) + "% wear, " + Str(gBattery\CycleCount) + " cycles"
    EndIf
  Else
    daily$ = "Today: waiting for battery samples."
  EndIf
  If offCount > 0
    off$ = "Sleep/off loss today: " + StrD(offLoss, 1) + "% across " + Str(offCount) + " gap(s)"
    If lastGap$ <> ""
      off$ + #CRLF$ + "Latest gap: " + lastGap$
    EndIf
  Else
    off$ = "Sleep/off loss today: none detected from retained samples."
  EndIf
  SetGadgetText(#GadgetBatterySessionSummary, session$)
  SetGadgetText(#GadgetBatteryDailySummary, daily$)
  SetGadgetText(#GadgetBatteryOffLossSummary, off$)
  RefreshBatteryAnalysisSummary()
EndProcedure

; Rehydrate the graph and break/event arrays from retained CSV rows at startup
; so the graph and summaries have useful history before the next scheduled log.
Procedure LoadBatteryGraphFromLog()
  Protected line$
  Protected row.BatteryLogRow
  Protected lastScreenEvent$
  Protected screenOnKnown.i
  Protected screenOn.i
  gBatteryGraphCount = 0
  gBatteryAverageBreakCount = 0
  gBatteryAppBreakCount = 0
  gBatteryEventCount = 0
  PruneBatteryLog()
  If ReadFile(0, BatteryLogPath())
    While Eof(0) = 0
      line$ = ReadString(0)
      If ParseBatteryLogRow(line$, @row)
        ; Event rows become graph/session markers. App rows only become break
        ; points, which prevents reinstall/app restarts from looking like PC
        ; shutdowns or sleep gaps.
        If row\RowType = #BatteryLogRowEvent$
          AddBatteryEventPoint(row\Timestamp, row\EventName)
          If BatteryEventBreaksAverage(row\EventName)
            AddBatteryAverageBreak(row\Timestamp)
          EndIf
        ElseIf row\RowType = #BatteryLogRowApp$
          AddBatteryAverageBreak(row\Timestamp)
          AddBatteryAppBreak(row\Timestamp)
        ElseIf row\RowType = #BatteryLogRowScreen$
          lastScreenEvent$ = LCase(row\ScreenEvent)
        ElseIf row\RowType = #BatteryLogRowEnergy$ Or row\RowType = #BatteryLogRowTest$
          Continue
        Else
          screenOnKnown = Bool(lastScreenEvent$ = "screen off" Or lastScreenEvent$ = "screen on" Or lastScreenEvent$ = "screen dimmed")
          screenOn = Bool(lastScreenEvent$ = "screen on" Or lastScreenEvent$ = "screen dimmed")
          UpdateBatteryCapacityHealth(row\Timestamp, row\FullMWh, row\DesignMWh)
          AddBatteryGraphPoint(row\Timestamp, row\BatteryPercent, row\Connected, row\Charging, row\EnergySaverOn, row\DisconnectedBattery, row\RemainingMWh, row\FullMWh, row\DischargeRateMW, row\ChargeRateMW, screenOnKnown, screenOn, row\ScreenBrightnessPercent)
        EndIf
      EndIf
    Wend
    CloseFile(0)
  EndIf
EndProcedure

; Normalize at startup and for PC events. Between those passes the oldest
; retained timestamp tells us when another row can actually expire.
Procedure PruneBatteryLog(force.i = #False)
  Protected path$ = BatteryLogPath()
  Protected tempPath$ = path$ + ".tmp"
  Protected cutoff.q = Date() - #BatteryLogRetentionSeconds
  Protected oldest.q = Date()
  Protected input.i
  Protected output.i
  Protected line$
  Protected timestamp.q
  Protected header$
  Protected wroteHeader.i
  Protected row.BatteryLogRow
  Protected eventDuplicateKey$
  Protected lastEventDuplicateKey$
  Protected lastEventTime.q
  Protected eventNameLower$
  Protected pendingShutdownRequest.i
  Protected pendingShutdownRequestLine$
  Protected pendingShutdownRequestTime.q
  Protected skipRow.i
  If Not force And Date() < gBatteryLogNextPrune
    ProcedureReturn
  EndIf
  If FileSize(path$) <= 0
    ProcedureReturn
  EndIf
  input = ReadFile(#PB_Any, path$)
  If input = 0
    ProcedureReturn
  EndIf
  output = CreateFile(#PB_Any, tempPath$)
  If output = 0
    CloseFile(input)
    ProcedureReturn
  EndIf
  WriteStringN(output, BatteryLogHeader())
  wroteHeader = #True
  While Eof(input) = 0
    line$ = ReadString(input)
    If Left(line$, 9) = "timestamp"
      header$ = line$
      If wroteHeader = #False
        WriteStringN(output, header$)
        wroteHeader = #True
      EndIf
    ElseIf Trim(line$) <> ""
      timestamp = ParseDate("%yyyy-%mm-%ddT%hh:%ii:%ss", StringField(line$, 1, ","))
      If timestamp = 0 Or timestamp >= cutoff
        If wroteHeader = #False
          WriteStringN(output, BatteryLogHeader())
          wroteHeader = #True
        EndIf
        skipRow = #False
        If ParseBatteryLogRow(line$, @row) And row\RowType = #BatteryLogRowEvent$
          eventNameLower$ = LCase(row\EventName)
          If pendingShutdownRequest
            If eventNameLower$ = "shutdown" And row\Timestamp >= pendingShutdownRequestTime And row\Timestamp - pendingShutdownRequestTime <= #BatteryShutdownRequestGraceSeconds
              pendingShutdownRequest = #False
            Else
              WriteStringN(output, pendingShutdownRequestLine$)
              pendingShutdownRequest = #False
            EndIf
          EndIf
          If eventNameLower$ = "shutdown requested"
            pendingShutdownRequest = #True
            pendingShutdownRequestLine$ = line$
            pendingShutdownRequestTime = row\Timestamp
            skipRow = #True
          EndIf
          eventDuplicateKey$ = BatteryEventDuplicateKey(row\EventName)
          If eventDuplicateKey$ <> "" And eventDuplicateKey$ = lastEventDuplicateKey$ And Abs(row\Timestamp - lastEventTime) <= #BatteryDuplicateEventSeconds
            skipRow = #True
          ElseIf skipRow = #False
            lastEventDuplicateKey$ = eventDuplicateKey$
            lastEventTime = row\Timestamp
          EndIf
        ElseIf pendingShutdownRequest
          WriteStringN(output, pendingShutdownRequestLine$)
          pendingShutdownRequest = #False
        EndIf
        If skipRow = #False
          WriteStringN(output, line$)
        EndIf
        If timestamp > 0 And timestamp < oldest : oldest = timestamp : EndIf
      EndIf
    EndIf
  Wend
  If pendingShutdownRequest
    WriteStringN(output, pendingShutdownRequestLine$)
  EndIf
  CloseFile(input)
  CloseFile(output)
  If MoveFileEx_(tempPath$, path$, #MOVEFILE_REPLACE_EXISTING)
    gBatteryLogNextPrune = oldest + #BatteryLogRetentionSeconds + 1
    gLogPreviewBytes = -1
  Else
    DeleteFile(tempPath$)
  EndIf
EndProcedure

; Return the latest PC power-event row. App rows are ignored so a normal app
; restart does not mask whether the last terminal PC event was Shutdown.
Procedure.s LastBatteryEventName()
  Protected line$
  Protected eventName$
  Protected fieldCount.i
  If ReadFile(0, BatteryLogPath())
    While Eof(0) = 0
      line$ = ReadString(0)
      fieldCount = CountString(line$, ",") + 1
      If fieldCount >= 19 And LCase(StringField(line$, 18, ",")) = "event"
        eventName$ = StringField(line$, 19, ",")
      EndIf
    Wend
    CloseFile(0)
  EndIf
  ProcedureReturn eventName$
EndProcedure

; Windows boot time distinguishes a real PC startup from a PowerPilot restart or
; reinstall inside the same boot session.
Procedure.q CurrentBootTime()
  Protected output$
  Protected line$
  Protected i.i
  Protected boot.q
  ; WMI supplies local calendar fields followed by fractions and UTC offset.
  output$ = SingleWmiProperty("ROOT\CIMV2", "SELECT LastBootUpTime FROM Win32_OperatingSystem", "LastBootUpTime", #VT_BSTR)
  If Len(output$) >= 14
    boot = Date(Val(Left(output$, 4)), Val(Mid(output$, 5, 2)), Val(Mid(output$, 7, 2)), Val(Mid(output$, 9, 2)), Val(Mid(output$, 11, 2)), Val(Mid(output$, 13, 2)))
    If boot > 0 And boot <= Date() : ProcedureReturn boot : EndIf
  EndIf
  output$ = PowerShellCapture("$ErrorActionPreference='SilentlyContinue'; $os=Get-CimInstance -ClassName Win32_OperatingSystem | Select-Object -First 1; if ($os) { 'boot|' + $os.LastBootUpTime.ToString('yyyy-MM-ddTHH:mm:ss') }", 5000)
  For i = 1 To CountString(output$, #LF$) + 1
    line$ = Trim(StringField(output$, i, #LF$))
    If Left(line$, 5) = "boot|"
      boot = ParseDate("%yyyy-%mm-%ddT%hh:%ii:%ss", Mid(line$, 6))
      If boot > 0
        ProcedureReturn boot
      EndIf
    EndIf
  Next
  If gSettings\LastBootTime > 0
    ProcedureReturn gSettings\LastBootTime
  EndIf
  ProcedureReturn Date()
EndProcedure

Procedure.s ResumeNameFromMessage(message$)
  message$ = LCase(message$)
  If FindString(message$, "hibernate") Or FindString(message$, "hibernation")
    ProcedureReturn "Return from hibernation"
  EndIf
  If FindString(message$, "sleep") Or FindString(message$, "suspend") Or FindString(message$, "standby")
    ProcedureReturn "Wake"
  EndIf
  ProcedureReturn ""
EndProcedure

; Query the same 12-hour event window without starting PowerShell on every wake.
Procedure.s RecentResumeEventName()
  Protected output$
  Protected command$
  Protected line$
  Protected i.i
  Protected exitCode.i, pos.i, last.i
  command$ = "*[System[Provider[@Name='Microsoft-Windows-Kernel-Power'] and (EventID=42) and TimeCreated[timediff(@SystemTime) <= 43200000]]]"
  output$ = RunCapture(GetEnvironmentVariable("SystemRoot") + "\System32\wevtutil.exe", "qe System /rd:true /c:1 /f:RenderedXml /q:" + QuoteArgument(command$), "", 1000, @exitCode)
  If exitCode = 0
    If Trim(output$) = "" : ProcedureReturn "" : EndIf
    pos = FindString(output$, "<Message>")
    If pos
      pos + Len("<Message>")
      last = FindString(output$, "</Message>", pos)
      If last : ProcedureReturn ResumeNameFromMessage(Mid(output$, pos, last - pos)) : EndIf
    EndIf
  EndIf
  ; Retain the previous reader if the utility failed or omitted rendered text.
  command$ = "$ErrorActionPreference='SilentlyContinue'; $since=(Get-Date).AddHours(-12); "
  command$ + "$sleep=Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-Kernel-Power'; StartTime=$since; Id=42} -MaxEvents 1; "
  command$ + "$text=if($sleep){$sleep.Message}else{''}; "
  command$ + "if ($text -match '(?i)hibernate|hibernation') {'resume|Return from hibernation'} elseif ($text -match '(?i)sleep|suspend|standby') {'resume|Wake'} else {'resume|'}"
  output$ = PowerShellCapture(command$, 4000)
  For i = 1 To CountString(output$, #LF$) + 1
    line$ = Trim(StringField(output$, i, #LF$))
    If Left(line$, 7) = "resume|"
      ProcedureReturn Mid(line$, 8)
    EndIf
  Next
  ProcedureReturn ""
EndProcedure

; Older builds could log installer/app close as Shutdown. On startup, remove
; same-boot false shutdown rows before graph and stats are loaded.
Procedure CleanupAppCloseShutdownEvents(bootTime.q)
  Protected path$ = BatteryLogPath()
  Protected tempPath$ = path$ + ".tmp"
  Protected input.i
  Protected output.i
  Protected line$
  Protected timestamp.q
  Protected fieldCount.i
  Protected eventName$
  Protected previousPowerEvent$
  Protected removed.i
  If bootTime <= 0 Or FileSize(path$) <= 0
    ProcedureReturn
  EndIf
  input = ReadFile(#PB_Any, path$)
  If input = 0
    ProcedureReturn
  EndIf
  output = CreateFile(#PB_Any, tempPath$)
  If output = 0
    CloseFile(input)
    ProcedureReturn
  EndIf
  WriteStringN(output, BatteryLogHeader())
  While Eof(input) = 0
    line$ = ReadString(input)
    If Left(line$, 9) = "timestamp" Or Trim(line$) = ""
      Continue
    EndIf
    fieldCount = CountString(line$, ",") + 1
    timestamp = ParseDate("%yyyy-%mm-%ddT%hh:%ii:%ss", StringField(line$, 1, ","))
    eventName$ = ""
    If fieldCount >= 19 And LCase(StringField(line$, 18, ",")) = "event"
      eventName$ = LCase(StringField(line$, 19, ","))
    EndIf
    If timestamp >= bootTime And (eventName$ = "shutdown requested" Or eventName$ = "shutdown")
      removed + 1
    ElseIf timestamp >= bootTime And eventName$ = "pc startup" And previousPowerEvent$ <> "shutdown" And previousPowerEvent$ <> "improper shutdown"
      removed + 1
    Else
      WriteStringN(output, line$)
      If eventName$ <> ""
        previousPowerEvent$ = eventName$
      EndIf
    EndIf
  Wend
  CloseFile(input)
  CloseFile(output)
  If removed > 0
    If DeleteFile(path$)
      RenameFile(tempPath$, path$)
    Else
      DeleteFile(tempPath$)
    EndIf
  Else
    DeleteFile(tempPath$)
  EndIf
EndProcedure

Procedure RecalculateBatteryPowerEstimates(now.q)
  Protected i.i
  Protected elapsed.q
  Protected watts.d
  Protected deltaMWh.d
  Protected category.i
  Protected maxInterval.i = BatteryGraphFlatGapSeconds()
  Protected runtimeFullMWh.d = BatteryRuntimeFullMWh()
  Protected normalCount.i
  Protected offCount.i
  Protected lowCount.i
  Protected activeCount.i
  Protected highCount.i
  Dim normalWatts.d(#BatteryRollingMaxSamples - 1)
  Dim offWatts.d(#BatteryRollingMaxSamples - 1)
  Dim lowWatts.d(#BatteryRollingMaxSamples - 1)
  Dim activeWatts.d(#BatteryRollingMaxSamples - 1)
  Dim highWatts.d(#BatteryRollingMaxSamples - 1)
  If gBatteryGraphCount < 2
    ProcedureReturn
  EndIf
  For i = gBatteryGraphCount - 1 To 1 Step -1
    If gBatteryGraph(i)\Timestamp < now - (ClampInt(gSettings\BatterySmoothingMinutes, 5, 240) * 60)
      Break
    EndIf
    If gBatteryGraph(i - 1)\Phase <> #BatteryPhaseOnBatteryNormal Or gBatteryGraph(i)\Phase <> #BatteryPhaseOnBatteryNormal
      Continue
    EndIf
    elapsed = gBatteryGraph(i)\Timestamp - gBatteryGraph(i - 1)\Timestamp
    If elapsed < 10 Or elapsed > maxInterval
      Continue
    EndIf
    If BatteryIntervalHasAverageBreak(gBatteryGraph(i - 1)\Timestamp, gBatteryGraph(i)\Timestamp) Or BatteryIntervalHasAppBreak(gBatteryGraph(i - 1)\Timestamp, gBatteryGraph(i)\Timestamp)
      Continue
    EndIf
    deltaMWh = gBatteryGraph(i - 1)\RemainingMWh - gBatteryGraph(i)\RemainingMWh
    If deltaMWh <= 0.0 And runtimeFullMWh > 0.0 And gBatteryGraph(i - 1)\Percent > gBatteryGraph(i)\Percent
      deltaMWh = ((gBatteryGraph(i - 1)\Percent - gBatteryGraph(i)\Percent) / 100.0) * runtimeFullMWh
    EndIf
    If deltaMWh <= 0.0
      Continue
    EndIf
    watts = (deltaMWh / (elapsed / 3600.0)) / 1000.0
    If watts <= 0.0 Or watts > 60.0
      Continue
    EndIf
    category = BatteryUseCategory(gBatteryGraph(i)\ScreenOnKnown, gBatteryGraph(i)\ScreenOn, gBatteryGraph(i)\BrightnessPercent, watts, gBatteryGraph(i)\EnergySaverOn)
    If watts < 15.0 And normalCount < #BatteryRollingMaxSamples
      normalWatts(normalCount) = watts
      normalCount + 1
    EndIf
    Select category
      Case #BatteryUseScreenOff
        If offCount < #BatteryRollingMaxSamples
          offWatts(offCount) = watts
          offCount + 1
        EndIf
      Case #BatteryUseLowBrightness
        If lowCount < #BatteryRollingMaxSamples
          lowWatts(lowCount) = watts
          lowCount + 1
        EndIf
      Case #BatteryUseHighLoad
        If highCount < #BatteryRollingMaxSamples
          highWatts(highCount) = watts
          highCount + 1
        EndIf
      Default
        If activeCount < #BatteryRollingMaxSamples
          activeWatts(activeCount) = watts
          activeCount + 1
        EndIf
    EndSelect
  Next
  SetBatteryEstimate(@gBatteryNormalEstimate, RobustAverageWatts(normalWatts(), normalCount), normalCount)
  SetBatteryEstimate(@gBatteryScreenOffEstimate, RobustAverageWatts(offWatts(), offCount), offCount)
  SetBatteryEstimate(@gBatteryLowBrightnessEstimate, RobustAverageWatts(lowWatts(), lowCount), lowCount)
  SetBatteryEstimate(@gBatteryActiveEstimate, RobustAverageWatts(activeWatts(), activeCount), activeCount)
  SetBatteryEstimate(@gBatteryHighLoadEstimate, RobustAverageWatts(highWatts(), highCount), highCount)
EndProcedure

Procedure.d BatteryPreferredRuntimeWatts()
  Protected measuredW.d
  Protected category.i
  If gBattery\DischargeRateMW > 0.0
    measuredW = gBattery\DischargeRateMW / 1000.0
  EndIf
  category = BatteryUseCategory(BatteryCurrentScreenOnKnown(), BatteryCurrentScreenOn(), gLastScreenBrightnessPercent, measuredW, gBattery\EnergySaverOn)
  Select category
    Case #BatteryUseScreenOff
      If gBatteryScreenOffEstimate\Valid : ProcedureReturn gBatteryScreenOffEstimate\Watts : EndIf
    Case #BatteryUseLowBrightness
      If gBatteryLowBrightnessEstimate\Valid : ProcedureReturn gBatteryLowBrightnessEstimate\Watts : EndIf
    Case #BatteryUseHighLoad
      If gBatteryHighLoadEstimate\Valid : ProcedureReturn gBatteryHighLoadEstimate\Watts : EndIf
    Default
      If gBatteryActiveEstimate\Valid : ProcedureReturn gBatteryActiveEstimate\Watts : EndIf
  EndSelect
  If gBatteryNormalEstimate\Valid
    ProcedureReturn gBatteryNormalEstimate\Watts
  EndIf
  If gBatteryActiveEstimate\Valid
    ProcedureReturn gBatteryActiveEstimate\Watts
  EndIf
  If measuredW > 0.0 And measuredW < 15.0
    ProcedureReturn measuredW
  EndIf
  ProcedureReturn 0.0
EndProcedure

Procedure.i BuildBatteryAnalysisFromLog(*analysis.BatteryAnalysis)
  Protected line$
  Protected row.BatteryLogRow
  Protected previous.BatteryLogRow
  Protected hasPrevious.i
  Protected lastScreenEvent$
  Protected screenOnKnown.i
  Protected screenOn.i
  Protected elapsed.q
  Protected deltaMWh.d
  Protected watts.d
  Protected category.i
  Protected normalCount.i
  Protected offCount.i
  Protected onCount.i
  Protected chargeCount.i
  Protected fullClusterCount.i
  Protected stableFull.d
  Protected clusterFull.d
  Protected recalCount.i
  Protected calibrationActive.i
  Protected plateauCount.i
  Dim normalWatts.d(#BatteryRollingMaxSamples - 1)
  Dim offWatts.d(#BatteryRollingMaxSamples - 1)
  Dim onWatts.d(#BatteryRollingMaxSamples - 1)
  Dim chargeWatts.d(#BatteryRollingMaxSamples - 1)
  If *analysis = 0
    ProcedureReturn #False
  EndIf
  InitializeStructure(*analysis, BatteryAnalysis)
  *analysis\AnalysisTimestamp = Date()
  If ReadFile(0, BatteryLogPath()) = 0
    ProcedureReturn #False
  EndIf
  While Eof(0) = 0
    line$ = ReadString(0)
    If ParseBatteryLogRow(line$, @row) = #False
      Continue
    EndIf
    If row\DesignMWh > 0.0
      *analysis\DesignMWh = row\DesignMWh
    EndIf
    If row\RowType = #BatteryLogRowScreen$
      *analysis\ScreenRows + 1
      lastScreenEvent$ = LCase(row\ScreenEvent)
      Continue
    EndIf
    If row\RowType = #BatteryLogRowTest$
      *analysis\TestRows + 1
      hasPrevious = #False
      Continue
    EndIf
    If row\RowType = #BatteryLogRowApp$ Or row\RowType = #BatteryLogRowEvent$
      *analysis\EventRows + 1
      hasPrevious = #False
      Continue
    EndIf
    If row\RowType <> #BatteryLogRowBattery$
      Continue
    EndIf
    *analysis\BatteryRows + 1
    If *analysis\FirstBatteryTimestamp <= 0
      *analysis\FirstBatteryTimestamp = row\Timestamp
    EndIf
    *analysis\LastBatteryTimestamp = row\Timestamp
    If row\FullMWh > 0.0
      If stableFull <= 0.0
        stableFull = row\FullMWh
        clusterFull = row\FullMWh
        fullClusterCount = 1
      ElseIf Abs(row\FullMWh - clusterFull) / clusterFull <= #BatteryCapacityRecalibrationThreshold
        clusterFull = ((clusterFull * fullClusterCount) + row\FullMWh) / (fullClusterCount + 1)
        fullClusterCount + 1
        If fullClusterCount >= #BatteryStableCapacityMinSamples
          stableFull = clusterFull
        EndIf
      Else
        recalCount + 1
        clusterFull = row\FullMWh
        fullClusterCount = 1
      EndIf
    EndIf
    If row\Phase = #BatteryPhasePluggedDischargingCalibration And calibrationActive = #False
      *analysis\CalibrationSessions + 1
      calibrationActive = #True
    ElseIf row\Phase <> #BatteryPhasePluggedDischargingCalibration
      calibrationActive = #False
    EndIf
    screenOnKnown = Bool(lastScreenEvent$ = "screen off" Or lastScreenEvent$ = "screen on" Or lastScreenEvent$ = "screen dimmed")
    screenOn = Bool(lastScreenEvent$ = "screen on" Or lastScreenEvent$ = "screen dimmed")
    If hasPrevious And previous\Phase = #BatteryPhaseOnBatteryNormal And row\Phase = #BatteryPhaseOnBatteryNormal
      elapsed = row\Timestamp - previous\Timestamp
      If elapsed >= 10 And elapsed <= BatteryGraphFlatGapSeconds()
        deltaMWh = previous\RemainingMWh - row\RemainingMWh
        If deltaMWh <= 0.0 And stableFull > 0.0 And previous\BatteryPercent > row\BatteryPercent
          deltaMWh = ((previous\BatteryPercent - row\BatteryPercent) / 100.0) * stableFull
        EndIf
        If deltaMWh > 0.0
          watts = (deltaMWh / (elapsed / 3600.0)) / 1000.0
          If watts > 0.0 And watts < 60.0
            category = BatteryUseCategory(screenOnKnown, screenOn, row\ScreenBrightnessPercent, watts, row\EnergySaverOn)
            If watts < 15.0 And normalCount < #BatteryRollingMaxSamples
              normalWatts(normalCount) = watts
              normalCount + 1
              *analysis\NormalSpans + 1
            EndIf
            If category = #BatteryUseScreenOff And offCount < #BatteryRollingMaxSamples
              offWatts(offCount) = watts
              offCount + 1
              *analysis\ScreenOffSpans + 1
            ElseIf category <> #BatteryUseScreenOff And category <> #BatteryUseHighLoad And onCount < #BatteryRollingMaxSamples
              onWatts(onCount) = watts
              onCount + 1
              *analysis\ScreenOnSpans + 1
            EndIf
          EndIf
        ElseIf row\BatteryPercent < #BatteryLowGaugePercent And previous\DischargeRateMW > 0.0 And Abs(previous\BatteryPercent - row\BatteryPercent) < 0.02 And Abs(previous\RemainingMWh - row\RemainingMWh) < 1.0
          plateauCount + 1
        Else
          plateauCount = 0
        EndIf
      EndIf
    ElseIf hasPrevious And previous\Phase = #BatteryPhaseCharging And row\Phase = #BatteryPhaseCharging
      elapsed = row\Timestamp - previous\Timestamp
      If elapsed >= 10 And elapsed <= BatteryGraphFlatGapSeconds()
        deltaMWh = row\RemainingMWh - previous\RemainingMWh
        If deltaMWh > 0.0
          watts = (deltaMWh / (elapsed / 3600.0)) / 1000.0
          If watts > 0.0 And watts < 120.0 And chargeCount < #BatteryRollingMaxSamples
            chargeWatts(chargeCount) = watts
            chargeCount + 1
            *analysis\ChargingSpans + 1
          EndIf
        EndIf
      EndIf
    EndIf
    If plateauCount >= 2
      *analysis\LowBatteryPlateau = #True
    EndIf
    previous = row
    hasPrevious = #True
  Wend
  CloseFile(0)
  *analysis\LatestStableFullMWh = stableFull
  *analysis\RecalibrationCount = recalCount
  *analysis\NormalWatts = RobustAverageWatts(normalWatts(), normalCount)
  *analysis\ScreenOffWatts = RobustAverageWatts(offWatts(), offCount)
  *analysis\ScreenOnWatts = RobustAverageWatts(onWatts(), onCount)
  *analysis\ChargingWatts = RobustAverageWatts(chargeWatts(), chargeCount)
  *analysis\ChargingSamples = chargeCount
  If *analysis\LatestStableFullMWh <= 0.0
    *analysis\LatestStableFullMWh = gBatteryStableFullMWh
  EndIf
  If *analysis\DesignMWh <= 0.0
    *analysis\DesignMWh = gBatteryStableDesignMWh
  EndIf
  If *analysis\LatestStableFullMWh > 0.0 And *analysis\DesignMWh > 0.0
    *analysis\WearPercent = 100.0 - ((*analysis\LatestStableFullMWh / *analysis\DesignMWh) * 100.0)
    If *analysis\WearPercent < 0.0 : *analysis\WearPercent = 0.0 : EndIf
  EndIf
  If *analysis\LatestStableFullMWh > 0.0 And *analysis\ScreenOffWatts > 0.0
    *analysis\LowPowerRuntimeMinutes = ((*analysis\LatestStableFullMWh / 1000.0) / *analysis\ScreenOffWatts) * 60.0
  EndIf
  If *analysis\LatestStableFullMWh > 0.0 And *analysis\ScreenOnWatts > 0.0
    *analysis\ActiveRuntimeMinutes = ((*analysis\LatestStableFullMWh / 1000.0) / *analysis\ScreenOnWatts) * 60.0
  EndIf
  If *analysis\LowBatteryPlateau
    *analysis\Warnings = "Low-battery gauge plateau detected; estimate may be unreliable."
  EndIf
  If recalCount > 0
    If *analysis\Warnings <> "" : *analysis\Warnings + " " : EndIf
    *analysis\Warnings + "Capacity gauge recalibration detected."
  EndIf
  If *analysis\LatestStableFullMWh > 0.0
    UpdateBatteryCapacityHealth(Date(), *analysis\LatestStableFullMWh, *analysis\DesignMWh)
  EndIf
  ProcedureReturn #True
EndProcedure

Procedure.s FormatWh(mWh.d)
  If mWh <= 0.0
    ProcedureReturn "Unknown"
  EndIf
  ProcedureReturn StrD(mWh / 1000.0, 1) + " Wh"
EndProcedure

Procedure.s FormatWattsOrUnknown(watts.d)
  If watts <= 0.0
    ProcedureReturn "Unknown"
  EndIf
  ProcedureReturn StrD(watts, 1) + " W"
EndProcedure

Procedure.s BatteryAnalysisIntervalText(*analysis.BatteryAnalysis)
  Protected interval.q
  If *analysis = 0 Or *analysis\FirstBatteryTimestamp <= 0 Or *analysis\LastBatteryTimestamp <= 0
    ProcedureReturn "no retained battery interval"
  EndIf
  interval = *analysis\LastBatteryTimestamp - *analysis\FirstBatteryTimestamp
  If interval < 0
    interval = 0
  EndIf
  ProcedureReturn DisplayShortTimestamp(*analysis\FirstBatteryTimestamp) + " -> " + DisplayShortTimestamp(*analysis\LastBatteryTimestamp) + " (" + FormatDurationSeconds(interval) + ")"
EndProcedure

Procedure.s BatteryAnalysisPulledText(*analysis.BatteryAnalysis)
  Protected text$
  If *analysis = 0
    ProcedureReturn "Rows: no retained log data"
  EndIf
  text$ = "Rows: " + Str(*analysis\BatteryRows) + " batt"
  If *analysis\ScreenRows > 0
    text$ + ", " + Str(*analysis\ScreenRows) + " screen"
  EndIf
  text$ + "; " + Str(*analysis\NormalSpans) + " drain, " + Str(*analysis\ChargingSpans) + " charge"
  ProcedureReturn text$
EndProcedure

Procedure.s BatteryAnalysisHelperText(*analysis.BatteryAnalysis)
  Protected flags$
  If *analysis = 0
    ProcedureReturn "Status: waiting for retained battery data."
  EndIf
  If *analysis\Warnings <> ""
    If *analysis\LowBatteryPlateau
      flags$ = "low gauge"
    EndIf
    If *analysis\RecalibrationCount > 0
      If flags$ <> "" : flags$ + "; " : EndIf
      flags$ + "recalibration"
    EndIf
    If flags$ <> ""
      ProcedureReturn "Flags: " + flags$
    EndIf
    ProcedureReturn "Flags: review retained battery data"
  EndIf
  If *analysis\LatestStableFullMWh <= 0.0
    ProcedureReturn "Need: more capacity rows"
  EndIf
  If *analysis\NormalWatts <= 0.0
    ProcedureReturn "Need: longer battery session"
  EndIf
  If *analysis\ScreenOffWatts > 0.0 And *analysis\ScreenOnWatts > 0.0
    If *analysis\ScreenOffWatts >= *analysis\ScreenOnWatts * 0.85
      ProcedureReturn "Hint: screen-off drain near active"
    EndIf
    If *analysis\ScreenOnWatts >= *analysis\ScreenOffWatts * 1.6
      ProcedureReturn "Hint: active/display drain dominates"
    EndIf
  EndIf
  If *analysis\ChargingSamples < 2
    ProcedureReturn "Need: more charging spans"
  EndIf
  If *analysis\WearPercent >= 20.0
    ProcedureReturn "Flag: capacity wear notable"
  EndIf
  ProcedureReturn "Status: retained stats steady"
EndProcedure

Procedure RefreshBatteryAnalysisNow()
  RefreshBattery(#True, #True)
  If Not gBattery\Valid : RefreshBatteryAnalysisSummary() : EndIf
EndProcedure

Procedure RefreshBatteryAnalysisSummary()
  Protected analysis.BatteryAnalysis
  Protected text$
  If IsGadget(#GadgetBatteryAnalysisSummary) = #False
    ProcedureReturn
  EndIf
  If BuildBatteryAnalysisFromLog(@analysis) = #False
    SetGadgetTextIfChanged(#GadgetBatteryAnalysisSummary, "Waiting for retained battery rows.")
    ProcedureReturn
  EndIf
  text$ = "Updated " + FormatDate("%hh:%ii", analysis\AnalysisTimestamp) + " | " + BatteryAnalysisIntervalText(@analysis)
  text$ + #CRLF$ + BatteryAnalysisPulledText(@analysis)
  text$ + #CRLF$ + "Capacity: " + FormatWh(analysis\LatestStableFullMWh) + " / design " + FormatWh(analysis\DesignMWh)
  If analysis\WearPercent > 0.0
    text$ + ", wear " + StrD(analysis\WearPercent, 1) + "%"
  EndIf
  text$ + #CRLF$ + "Power: normal " + FormatWattsOrUnknown(analysis\NormalWatts) + ", off " + FormatWattsOrUnknown(analysis\ScreenOffWatts) + ", on " + FormatWattsOrUnknown(analysis\ScreenOnWatts)
  text$ + #CRLF$ + "Runtime: low " + FormatBatteryMinutes(analysis\LowPowerRuntimeMinutes) + ", active " + FormatBatteryMinutes(analysis\ActiveRuntimeMinutes) + "; charge " + FormatWattsOrUnknown(analysis\ChargingWatts)
  If gBattery\EstimateLowConfidence And analysis\Warnings = ""
    analysis\Warnings = "Low-battery gauge plateau detected; estimate may be unreliable."
    analysis\LowBatteryPlateau = #True
  EndIf
  text$ + #CRLF$ + "Cal " + Str(analysis\CalibrationSessions) + ", recal " + Str(analysis\RecalibrationCount) + " | " + BatteryAnalysisHelperText(@analysis)
  SetGadgetTextIfChanged(#GadgetBatteryAnalysisSummary, text$)
EndProcedure

; Learn an initial drain rate from retained history. Only continuous on-battery
; sample spans count; power/app/event breaks and large gaps are skipped.
Procedure.d BatteryFullLogDrainPctPerHour()
  Protected file.i
  Protected line$
  Protected row.BatteryLogRow
  Protected previous.BatteryLogRow
  Protected previousTime.q
  Protected elapsed.q
  Protected hasPrevious.i
  Protected activeElapsed.q
  Protected drainMWhTotal.d
  Protected intervalMWh.d
  Protected runtimeFullMWh.d
  Protected drainPctPerHour.d
  Protected maxGap.i = BatteryGraphFlatGapSeconds()
  PruneBatteryLog()
  file = ReadFile(#PB_Any, BatteryLogPath())
  If file = 0
    ProcedureReturn 0.0
  EndIf
  While Eof(file) = 0
    line$ = ReadString(file)
    If ParseBatteryLogRow(line$, @row) = #False
      Continue
    EndIf
    If row\RowType = #BatteryLogRowEvent$ Or row\RowType = #BatteryLogRowApp$
      hasPrevious = #False
      Continue
    EndIf
    If row\RowType = #BatteryLogRowScreen$ Or row\RowType = #BatteryLogRowEnergy$ Or row\RowType = #BatteryLogRowTest$
      Continue
    EndIf
    If row\Timestamp <= 0 Or row\BatteryPercent <= 0.0
      hasPrevious = #False
      Continue
    EndIf
    If hasPrevious And previous\Phase = #BatteryPhaseOnBatteryNormal And row\Phase = #BatteryPhaseOnBatteryNormal
      elapsed = row\Timestamp - previousTime
      If elapsed >= 10 And elapsed <= maxGap
        intervalMWh = previous\RemainingMWh - row\RemainingMWh
        If intervalMWh <= 0.0 And previous\FullMWh > 0.0 And previous\BatteryPercent > row\BatteryPercent
          intervalMWh = ((previous\BatteryPercent - row\BatteryPercent) / 100.0) * previous\FullMWh
        EndIf
        If intervalMWh > 0.0 And intervalMWh < 12000.0
          drainMWhTotal + intervalMWh
          activeElapsed + elapsed
        EndIf
      EndIf
    EndIf
    previousTime = row\Timestamp
    previous = row
    hasPrevious = #True
  Wend
  CloseFile(file)
  runtimeFullMWh = BatteryRuntimeFullMWh()
  If runtimeFullMWh <= 0.0 And gBattery\FullMWh > 0.0
    runtimeFullMWh = gBattery\FullMWh
  EndIf
  If activeElapsed >= 300 And drainMWhTotal > 0.0 And runtimeFullMWh > 0.0
    drainPctPerHour = ((drainMWhTotal * 3600.0) / activeElapsed / runtimeFullMWh) * 100.0
    If drainPctPerHour > 0.0 And drainPctPerHour < 200.0
      ProcedureReturn drainPctPerHour
    EndIf
  EndIf
  ProcedureReturn 0.0
EndProcedure

; Apply the learned drain to both startup and last-known drain settings. The
; saved value makes early-session estimates useful before a full glide window.
Procedure AutoSetInitialBatteryDrainFromLog()
  Protected learnedDrain.d = BatteryFullLogDrainPctPerHour()
  If learnedDrain > 0.0 And learnedDrain < 200.0
    If Abs(gSettings\BatteryStartupDrainPctPerHour - learnedDrain) >= 0.05 Or Abs(gSettings\BatteryLastDrainPctPerHour - learnedDrain) >= 0.05
      gSettings\BatteryStartupDrainPctPerHour = learnedDrain
      gSettings\BatteryLastDrainPctPerHour = learnedDrain
      If gBattery\SmoothedDrainPctPerHour <= 0.0
        gBattery\SmoothedDrainPctPerHour = learnedDrain
      EndIf
      SaveSettings()
    EndIf
  EndIf
EndProcedure

Procedure.i BatteryAppEventDebounceSeconds(eventName$)
  Protected lower$ = LCase(eventName$)
  If lower$ = "powerpilot start" Or lower$ = "powerpilot update close" Or Left(lower$, 8) = "cleaned "
    ProcedureReturn 60
  EndIf
  ProcedureReturn 0
EndProcedure

Procedure.i RecentBatteryAppEvent(eventName$, seconds.i)
  Protected line$
  Protected row.BatteryLogRow
  Protected latest.q
  If seconds <= 0 Or FileSize(BatteryLogPath()) <= 0
    ProcedureReturn #False
  EndIf
  If ReadFile(0, BatteryLogPath())
    While Eof(0) = 0
      line$ = ReadString(0)
      If ParseBatteryLogRow(line$, @row) And row\RowType = #BatteryLogRowApp$ And LCase(row\EventName) = LCase(eventName$)
        latest = row\Timestamp
      EndIf
    Wend
    CloseFile(0)
  EndIf
  ProcedureReturn Bool(latest > 0 And Date() - latest <= seconds)
EndProcedure

; App rows include lifecycle and short status messages. They reset averages and
; appear in the PowerPilot Log, but are not PC power events.
Procedure WriteBatteryAppEvent(eventName$)
  Protected path$ = BatteryLogPath()
  Protected file.i
  Protected writeHeader.i
  Protected line$
  Protected timestamp.q = Date()
  Protected i.i
  eventName$ = CleanBatteryEventName(eventName$)
  If eventName$ = ""
    ProcedureReturn
  EndIf
  If RecentBatteryAppEvent(eventName$, BatteryAppEventDebounceSeconds(eventName$))
    ProcedureReturn
  EndIf
  EnsureSettingsDirectory()
  EnsureBatteryLogHeaderCurrent()
  writeHeader = Bool(FileSize(path$) <= 0)
  file = OpenFile(#PB_Any, path$)
  If file
    FileSeek(file, Lof(file))
    If writeHeader
      WriteStringN(file, BatteryLogHeader())
    EndIf
    line$ = IsoTimestamp(timestamp)
    For i = 1 To 17
      line$ + ","
    Next
    line$ + #BatteryLogRowApp$ + "," + eventName$ + ",,,"
    WriteStringN(file, line$)
    CloseFile(file)
    AddBatteryAverageBreak(timestamp)
    AddBatteryAppBreak(timestamp)
    ResetBatteryAverageSamples()
    PruneBatteryLog()
    RefreshBatteryLogPreview()
  EndIf
EndProcedure

; PC power-event rows are separate from battery samples. They are used for graph
; markers, session summaries, off-time loss, and average-drain breaks.
Procedure WriteBatteryEvent(eventName$)
  Protected path$ = BatteryLogPath()
  Protected file.i
  Protected writeHeader.i
  Protected line$
  Protected timestamp.q = Date()
  Protected i.i
  eventName$ = CleanBatteryEventName(eventName$)
  If eventName$ = ""
    ProcedureReturn
  EndIf
  If BatteryEventDuplicateNear(timestamp, eventName$) Or BatteryLogEventDuplicateNear(timestamp, eventName$)
    ProcedureReturn
  EndIf
  EnsureSettingsDirectory()
  EnsureBatteryLogHeaderCurrent()
  writeHeader = Bool(FileSize(path$) <= 0)
  file = OpenFile(#PB_Any, path$)
  If file
    FileSeek(file, Lof(file))
    If writeHeader
      WriteStringN(file, BatteryLogHeader())
    EndIf
    line$ = IsoTimestamp(timestamp)
    For i = 1 To 17
      line$ + ","
    Next
    line$ + #BatteryLogRowEvent$ + "," + eventName$ + ",,,"
    WriteStringN(file, line$)
    CloseFile(file)
    AddBatteryEventPoint(timestamp, eventName$)
    If BatteryEventBreaksAverage(eventName$)
      AddBatteryAverageBreak(timestamp)
      ResetBatteryAverageSamples()
    EndIf
    PruneBatteryLog(#True)
    RefreshBatteryLogPreview()
    RefreshBatteryStatsSummary()
  EndIf
EndProcedure

; Screen rows capture display state transitions without treating them as PC
; sleep/shutdown events or app breaks. Brightness is the last scheduled sample.
Procedure WriteBatteryScreenEvent(eventName$)
  Protected path$ = BatteryLogPath()
  Protected file.i
  Protected writeHeader.i
  Protected line$
  Protected timestamp.q = Date()
  Protected i.i
  eventName$ = CleanBatteryEventName(eventName$)
  If eventName$ = "" Or eventName$ = gLastScreenEvent$
    ProcedureReturn
  EndIf
  EnsureSettingsDirectory()
  EnsureBatteryLogHeaderCurrent()
  writeHeader = Bool(FileSize(path$) <= 0)
  file = OpenFile(#PB_Any, path$)
  If file
    FileSeek(file, Lof(file))
    If writeHeader
      WriteStringN(file, BatteryLogHeader())
    EndIf
    line$ = IsoTimestamp(timestamp)
    For i = 1 To 17
      line$ + ","
    Next
    line$ + #BatteryLogRowScreen$ + ",," + eventName$ + "," + BatteryLogBrightnessText() + ","
    WriteStringN(file, line$)
    CloseFile(file)
    gLastScreenEvent$ = eventName$
    PruneBatteryLog()
    RefreshBatteryLogPreview()
  EndIf
EndProcedure

; Energy Saver rows show when Windows Energy Saver turns on/off. They do not
; break battery averages because the laptop is still awake and measurable.
Procedure WriteBatteryEnergySaverEvent(energySaverOn.i)
  Protected path$ = BatteryLogPath()
  Protected file.i
  Protected writeHeader.i
  Protected line$
  Protected timestamp.q = Date()
  Protected i.i
  Protected eventName$
  energySaverOn = Bool(energySaverOn)
  If energySaverOn
    eventName$ = "Energy Saver on"
  Else
    eventName$ = "Energy Saver off"
  EndIf
  EnsureSettingsDirectory()
  EnsureBatteryLogHeaderCurrent()
  writeHeader = Bool(FileSize(path$) <= 0)
  file = OpenFile(#PB_Any, path$)
  If file
    FileSeek(file, Lof(file))
    If writeHeader
      WriteStringN(file, BatteryLogHeader())
    EndIf
    line$ = IsoTimestamp(timestamp)
    For i = 1 To 17
      line$ + ","
    Next
    line$ + #BatteryLogRowEnergy$ + "," + eventName$ + ",,," + Str(energySaverOn)
    WriteStringN(file, line$)
    CloseFile(file)
    PruneBatteryLog()
    RefreshBatteryLogPreview()
  EndIf
EndProcedure

XIncludeFile "PowerPilot_BatteryTest.pb"

Procedure LogStartupPowerEvents()
  Protected bootTime.q = CurrentBootTime()
  Protected lastEvent$ = LastBatteryEventName()
  Protected newBoot.i = Bool(gSettings\LastBootTime = 0 Or Abs(bootTime - gSettings\LastBootTime) > 120)
  CleanupAppCloseShutdownEvents(bootTime)
  If newBoot
    If gSettings\LastBootTime <> 0
      If LCase(lastEvent$) <> "shutdown"
        WriteBatteryEvent("Improper shutdown")
      EndIf
      WriteBatteryEvent("PC startup")
    EndIf
    gSettings\LastBootTime = bootTime
    SaveSettings()
  EndIf
EndProcedure

; Static battery data changes slowly, so query it once a day or on forced
; startup refresh. Design capacity may require a batteryreport fallback.
Procedure QueryBatteryStatic(force.i = #False)
  Protected now.q = Date()
  Protected output$
  Protected line$
  Protected i.i
  Protected full.d
  Protected design.d
  Protected cycle.i
  If force = #False And gSettings\BatteryLastStaticQuery > 0 And now - gSettings\BatteryLastStaticQuery < #BatteryStaticRefreshSeconds
    ProcedureReturn
  EndIf
  If QueryNativeBatteryData()
    gSettings\BatteryLastStaticQuery = now
    SaveSettings()
    ProcedureReturn
  EndIf
  ; root\wmi normally provides full-charge capacity and cycle count. Design
  ; capacity is less consistent across devices, so the command falls back
  ; through BatteryStaticData, Win32_Battery, then powercfg /batteryreport.
  output$ = PowerShellCapture("$ErrorActionPreference='SilentlyContinue'; $full=Get-CimInstance -Namespace root\wmi -ClassName BatteryFullChargedCapacity | Select-Object -First 1; $cycle=Get-CimInstance -Namespace root\wmi -ClassName BatteryCycleCount | Select-Object -First 1; $static=Get-CimInstance -Namespace root\wmi -ClassName BatteryStaticData | Select-Object -First 1; $win=Get-CimInstance -ClassName Win32_Battery | Select-Object -First 1; $design=0; if ($static -and $static.DesignedCapacity) {$design=$static.DesignedCapacity}; if (-not $design -and $static -and $static.DesignCapacity) {$design=$static.DesignCapacity}; if (-not $design -and $win -and $win.DesignCapacity) {$design=$win.DesignCapacity}; if (-not $design) {$path=Join-Path $env:TEMP 'PowerPilot_battery_report.html'; powercfg /batteryreport /output $path | Out-Null; if (Test-Path $path) {$html=Get-Content -LiteralPath $path -Raw; $m=[regex]::Match($html,'DESIGN CAPACITY</span></td><td>([\d,]+) mWh'); if ($m.Success) {$design=[int](($m.Groups[1].Value) -replace ',','')}}}; if ($full) { 'static|FullChargedCapacity=' + $full.FullChargedCapacity + '|DesignCapacity=' + $design + '|CycleCount=' + $(if ($cycle) {$cycle.CycleCount} else {-1}) }")
  For i = 1 To CountString(output$, #LF$) + 1
    line$ = Trim(StringField(output$, i, #LF$))
    If Left(line$, 7) = "static|"
      full = ValD(BatteryFieldValue(line$, "FullChargedCapacity"))
      design = ValD(BatteryFieldValue(line$, "DesignCapacity"))
      cycle = Val(BatteryFieldValue(line$, "CycleCount"))
      If full > 0.0
        gBattery\FullMWh = full
      EndIf
      If design > 0.0
        gBattery\DesignMWh = design
        If gBattery\FullMWh > 0.0
          gBattery\WearPercent = 100.0 - ((gBattery\FullMWh / gBattery\DesignMWh) * 100.0)
          If gBattery\WearPercent < 0.0 : gBattery\WearPercent = 0.0 : EndIf
        EndIf
      EndIf
      UpdateBatteryCapacityHealth(now, gBattery\FullMWh, gBattery\DesignMWh)
      If cycle >= 0
        gBattery\CycleCount = cycle
      EndIf
      gSettings\BatteryLastStaticQuery = now
      SaveSettings()
      ProcedureReturn
    EndIf
  Next
EndProcedure

; Live WMI read. BatteryRuntime.EstimatedRuntime is seconds on this machine,
; while Win32_Battery.EstimatedRunTime is minutes, so both units are handled.
Procedure QueryBatteryStatus()
  Protected output$
  Protected line$
  Protected i.i
  Protected cheap.CheapPowerStatus
  Protected percent.d
  Protected runtimeSeconds.q
  Protected runtimeMinutes.q
  Protected discharging.i
  If QueryNativeBatteryData()
    gBatteryNativeFallbackUsed = #False
    ProcedureReturn
  EndIf
  gBatteryNativeFallbackUsed = #True
  output$ = PowerShellCapture("$ErrorActionPreference='SilentlyContinue'; $s=Get-CimInstance -Namespace root\wmi -ClassName BatteryStatus | Select-Object -First 1; $r=Get-CimInstance -Namespace root\wmi -ClassName BatteryRuntime | Select-Object -First 1; $w=Get-CimInstance -ClassName Win32_Battery | Select-Object -First 1; if ($s) { 'status|Active=' + $s.Active + '|PowerOnline=' + $s.PowerOnline + '|Charging=' + $s.Charging + '|Discharging=' + $s.Discharging + '|RemainingCapacity=' + $s.RemainingCapacity + '|ChargeRate=' + $s.ChargeRate + '|DischargeRate=' + $s.DischargeRate + '|Voltage=' + $s.Voltage + '|EstimatedRuntimeSeconds=' + $(if ($r) {$r.EstimatedRuntime} else {-1}) + '|Win32EstimatedMinutes=' + $(if ($w) {$w.EstimatedRunTime} else {-1}) }")
  For i = 1 To CountString(output$, #LF$) + 1
    line$ = Trim(StringField(output$, i, #LF$))
    If Left(line$, 7) = "status|"
      gBattery\Valid = #True
      gBattery\Timestamp = Date()
      gBattery\Connected = BatteryBool(BatteryFieldValue(line$, "PowerOnline"))
      gBattery\Charging = BatteryBool(BatteryFieldValue(line$, "Charging"))
      discharging = BatteryBool(BatteryFieldValue(line$, "Discharging"))
      gBattery\EnergySaverOn = WindowsEnergySaverActive()
      RememberBatteryPowerState(gBattery\Connected, gBattery\Charging)
      gBattery\RemainingMWh = ValD(BatteryFieldValue(line$, "RemainingCapacity"))
      gBattery\ChargeRateMW = ValD(BatteryFieldValue(line$, "ChargeRate"))
      gBattery\DischargeRateMW = ValD(BatteryFieldValue(line$, "DischargeRate"))
      gBattery\DisconnectedBattery = Bool(gBattery\Connected = #False Or discharging Or gBattery\DischargeRateMW > 0.0)
      gBattery\VoltageMV = ValD(BatteryFieldValue(line$, "Voltage"))
      runtimeSeconds = Val(BatteryFieldValue(line$, "EstimatedRuntimeSeconds"))
      runtimeMinutes = Val(BatteryFieldValue(line$, "Win32EstimatedMinutes"))
      ; Prefer root\wmi runtime when it is usable, then fall back to Win32.
      gBattery\RuntimeValid = Bool(runtimeSeconds > 0 And runtimeSeconds < 864000)
      If gBattery\RuntimeValid
        gBattery\RuntimeMinutes = runtimeSeconds / 60
      ElseIf runtimeMinutes > 0 And runtimeMinutes < 14400
        gBattery\RuntimeValid = #True
        gBattery\RuntimeMinutes = runtimeMinutes
      Else
        gBattery\RuntimeMinutes = -1
      EndIf
      If gBattery\FullMWh > 0.0 And gBattery\RemainingMWh > 0.0
        percent = (gBattery\RemainingMWh / gBattery\FullMWh) * 100.0
        If percent > 100.0 : percent = 100.0 : EndIf
        gBattery\Percent = percent
      ElseIf QueryCheapPowerStatus(@cheap) And cheap\PercentValid
        gBattery\Percent = cheap\Percent
      EndIf
      ProcedureReturn
    EndIf
  Next

  If QueryCheapPowerStatus(@cheap)
    gBattery\Valid = #True
    gBattery\Timestamp = Date()
    If cheap\AcKnown
      gBattery\Connected = cheap\Connected
    EndIf
    If cheap\ChargingKnown
      gBattery\Charging = cheap\Charging
    EndIf
    gBattery\EnergySaverOn = WindowsEnergySaverActive()
    RememberBatteryPowerState(gBattery\Connected, gBattery\Charging)
    If cheap\PercentValid
      gBattery\Percent = cheap\Percent
    EndIf
    gBattery\RuntimeValid = cheap\RuntimeValid
    If gBattery\RuntimeValid
      gBattery\RuntimeMinutes = cheap\RuntimeMinutes
    Else
      gBattery\RuntimeMinutes = -1
    EndIf
    gBattery\DisconnectedBattery = Bool((cheap\AcKnown And cheap\Connected = #False) Or (gBattery\Charging = #False And gBattery\RuntimeValid))
  EndIf
EndProcedure

; Calculate the rolling average drain from recent graph points. Until a full
; glide window exists, the elapsed available active-battery time is used.
Procedure.d BatteryAverageDrainPctPerHour(now.q)
  Protected windowStart.q = now - (ClampInt(gSettings\BatterySmoothingMinutes, 5, 240) * 60)
  Protected i.i
  Protected previousTime.q = now
  Protected previousPercent.d = gBattery\Percent
  Protected elapsed.q
  Protected drain.d
  Protected totalDrain.d
  Protected activeElapsed.q
  Protected maxInterval.i = (ClampInt(gSettings\BatteryLogIntervalMinutes, 1, 1440) * 120) + 60
  Protected refreshInterval.i = ClampInt(gSettings\BatteryRefreshSeconds, 5, 3600) * 4
  If refreshInterval > maxInterval
    maxInterval = refreshInterval
  EndIf
  If maxInterval < 600
    maxInterval = 600
  EndIf
  PruneBatteryAverageBreaks(now)
  ; Walk backward from the current point and stop at charging/idle AC power, a
  ; break row, a large gap, or the configured glide-window boundary. Some
  ; vendor calibration modes stay plugged in while deliberately discharging.
  For i = gBatteryGraphCount - 1 To 0 Step -1
    If gBatteryGraph(i)\Timestamp <= 0 Or gBatteryGraph(i)\Timestamp > previousTime
      Continue
    EndIf
    If gBatteryGraph(i)\Connected And (gBatteryGraph(i)\Charging Or gBatteryGraph(i)\Percent <= previousPercent)
      Break
    EndIf
    If gBatteryGraph(i)\Timestamp < windowStart
      Break
    EndIf
    If BatteryIntervalHasAverageBreak(gBatteryGraph(i)\Timestamp, previousTime)
      Break
    EndIf
    elapsed = previousTime - gBatteryGraph(i)\Timestamp
    If elapsed > maxInterval
      Break
    EndIf
    If elapsed >= 10
      drain = gBatteryGraph(i)\Percent - previousPercent
      If drain > 0.0
        totalDrain + drain
      EndIf
      activeElapsed + elapsed
    EndIf
    previousTime = gBatteryGraph(i)\Timestamp
    previousPercent = gBatteryGraph(i)\Percent
  Next
  ; If the graph has not yet been updated, fall back to the last live sample so
  ; the estimate can start moving before the first scheduled log interval.
  If activeElapsed = 0 And gBatteryLastSampleTime > 0 And gBatteryLastSampleTime < now And BatteryIntervalHasAverageBreak(gBatteryLastSampleTime, now) = #False
    elapsed = now - gBatteryLastSampleTime
    If elapsed >= 10 And elapsed <= maxInterval And gBatteryLastSamplePercent > gBattery\Percent
      totalDrain = gBatteryLastSamplePercent - gBattery\Percent
      activeElapsed = elapsed
    EndIf
  EndIf
  If activeElapsed >= #BatteryAverageMinSeconds And totalDrain > 0.0
    drain = (totalDrain * 3600.0) / activeElapsed
    If drain > 0.0 And drain < 200.0
      ProcedureReturn drain
    EndIf
  EndIf
  ProcedureReturn 0.0
EndProcedure

Procedure.d BatteryAverageChargePctPerHour(now.q)
  Protected windowStart.q = now - (ClampInt(gSettings\BatterySmoothingMinutes, 5, 240) * 60)
  Protected i.i
  Protected previousTime.q = now
  Protected previousPercent.d = gBattery\Percent
  Protected elapsed.q
  Protected charge.d
  Protected totalCharge.d
  Protected activeElapsed.q
  Protected maxInterval.i = (ClampInt(gSettings\BatteryLogIntervalMinutes, 1, 1440) * 120) + 60
  Protected refreshInterval.i = ClampInt(gSettings\BatteryRefreshSeconds, 5, 3600) * 4
  If refreshInterval > maxInterval
    maxInterval = refreshInterval
  EndIf
  If maxInterval < 600
    maxInterval = 600
  EndIf
  PruneBatteryAverageBreaks(now)
  For i = gBatteryGraphCount - 1 To 0 Step -1
    If gBatteryGraph(i)\Timestamp <= 0 Or gBatteryGraph(i)\Timestamp > previousTime
      Continue
    EndIf
    If gBatteryGraph(i)\Connected = #False Or gBatteryGraph(i)\Charging = #False
      Break
    EndIf
    If gBatteryGraph(i)\Timestamp < windowStart
      Break
    EndIf
    If BatteryIntervalHasAverageBreak(gBatteryGraph(i)\Timestamp, previousTime)
      Break
    EndIf
    elapsed = previousTime - gBatteryGraph(i)\Timestamp
    If elapsed > maxInterval
      Break
    EndIf
    If elapsed >= 10
      charge = previousPercent - gBatteryGraph(i)\Percent
      If charge > 0.0
        totalCharge + charge
      EndIf
      activeElapsed + elapsed
    EndIf
    previousTime = gBatteryGraph(i)\Timestamp
    previousPercent = gBatteryGraph(i)\Percent
  Next
  If activeElapsed = 0 And gBatteryLastSampleTime > 0 And gBatteryLastSampleTime < now And BatteryIntervalHasAverageBreak(gBatteryLastSampleTime, now) = #False
    elapsed = now - gBatteryLastSampleTime
    If elapsed >= 10 And elapsed <= maxInterval And gBatteryLastSamplePercent < gBattery\Percent
      totalCharge = gBattery\Percent - gBatteryLastSamplePercent
      activeElapsed = elapsed
    EndIf
  EndIf
  If activeElapsed >= 60 And totalCharge > 0.0
    charge = (totalCharge * 3600.0) / activeElapsed
    If charge > 0.0 And charge < 200.0
      ProcedureReturn charge
    EndIf
  EndIf
  ProcedureReturn 0.0
EndProcedure

Procedure.d BatteryChargingTaperFactor(percent.d, targetPercent.d)
  Protected ratio.d
  Protected factor.d
  If targetPercent <= 0.0
    ProcedureReturn 1.0
  EndIf
  ratio = percent / targetPercent
  If ratio < 0.0 : ratio = 0.0 : EndIf
  If ratio > 1.0 : ratio = 1.0 : EndIf
  factor = 1.0 - (0.72 * ratio * ratio * ratio)
  If factor < 0.18 : factor = 0.18 : EndIf
  ProcedureReturn factor
EndProcedure

Procedure.d BatteryChargingTaperAdjustedRatePctPerHour(ratePctPerHour.d, currentPercent.d, previousPercent.d, targetPercent.d)
  Protected currentFactor.d
  Protected targetFactor.d
  Protected previousFactor.d
  Protected futureAverageFactor.d
  Protected observedNextFactor.d
  Protected adjustedFactor.d
  If ratePctPerHour <= 0.0
    ProcedureReturn 0.0
  EndIf
  If targetPercent <= currentPercent
    ProcedureReturn ratePctPerHour
  EndIf
  currentFactor = BatteryChargingTaperFactor(currentPercent, targetPercent)
  targetFactor = BatteryChargingTaperFactor(targetPercent, targetPercent)
  futureAverageFactor = (currentFactor + targetFactor) / 2.0
  If previousPercent > 0.0 And previousPercent < currentPercent
    previousFactor = BatteryChargingTaperFactor(previousPercent, targetPercent)
    If previousFactor > 0.0
      observedNextFactor = currentFactor * (currentFactor / previousFactor)
      If observedNextFactor < targetFactor
        observedNextFactor = targetFactor
      EndIf
      futureAverageFactor = (futureAverageFactor + ((observedNextFactor + targetFactor) / 2.0)) / 2.0
    EndIf
  EndIf
  If currentFactor <= 0.0
    ProcedureReturn ratePctPerHour
  EndIf
  adjustedFactor = futureAverageFactor / currentFactor
  If adjustedFactor < 0.20 : adjustedFactor = 0.20 : EndIf
  If adjustedFactor > 1.00 : adjustedFactor = 1.00 : EndIf
  ProcedureReturn ratePctPerHour * adjustedFactor
EndProcedure

Procedure.i RememberLearnedChargingRate(ratePctPerHour.d)
  Protected count.i
  Protected weight.i
  Protected learned.d
  If ratePctPerHour <= 0.0 Or ratePctPerHour >= 200.0
    ProcedureReturn #False
  EndIf
  count = ClampInt(gSettings\BatteryChargeLearningCount, 0, #BatteryChargeLearningCap)
  If count <= 0 Or gSettings\BatteryLastChargePctPerHour <= 0.0
    learned = ratePctPerHour
    count = 1
  Else
    weight = count
    If weight >= #BatteryChargeLearningCap
      weight = #BatteryChargeLearningCap - 1
    EndIf
    learned = ((gSettings\BatteryLastChargePctPerHour * weight) + ratePctPerHour) / (weight + 1)
    If count < #BatteryChargeLearningCap
      count + 1
    EndIf
  EndIf
  If Abs(gSettings\BatteryLastChargePctPerHour - learned) >= 0.05 Or gSettings\BatteryChargeLearningCount <> count
    gSettings\BatteryLastChargePctPerHour = learned
    gSettings\BatteryChargeLearningCount = count
    ProcedureReturn #True
  EndIf
  ProcedureReturn #False
EndProcedure

; Combine firmware/WMI charge/discharge rates, measured percent movement, and
; retained-log learning into average and instant time estimates.
Procedure UpdateBatteryEstimate()
  Protected now.q = gBattery\Timestamp
  Protected elapsed.q
  Protected liveDrain.d
  Protected sampleDrain.d
  Protected instantDrain.d
  Protected averageDrain.d
  Protected liveCharge.d
  Protected sampleCharge.d
  Protected instantCharge.d
  Protected averageCharge.d
  Protected adjustedInstantCharge.d
  Protected adjustedAverageCharge.d
  Protected remainingPercent.d
  Protected targetPercent.d
  Protected chargeRemainingPercent.d
  Protected runtimeFullMWh.d
  Protected estimateWatts.d
  Protected usableMWh.d
  Protected phase.i
  If gBattery\Valid = #False
    ProcedureReturn
  EndIf
  phase = BatteryOperatingPhase(gBattery\Connected, gBattery\Charging, gBattery\DisconnectedBattery)
  gBattery\Phase = phase
  UpdateBatteryCapacityHealth(now, gBattery\FullMWh, gBattery\DesignMWh)
  runtimeFullMWh = BatteryRuntimeFullMWh()

  ; Seed discharge display from retained history or user setting so startup does
  ; not show "Calculating" until a full active-battery window has passed.
  If gBattery\SmoothedDrainPctPerHour <= 0.0
    If gSettings\BatteryLastDrainPctPerHour > 0.0
      gBattery\SmoothedDrainPctPerHour = gSettings\BatteryLastDrainPctPerHour
    Else
      gBattery\SmoothedDrainPctPerHour = gSettings\BatteryStartupDrainPctPerHour
    EndIf
  EndIf

  ; Normal battery discharge and vendor calibration discharge both reduce the
  ; battery while Windows can expose a useful discharge rate. Treat both phases
  ; as time-to-empty situations; pure AC idle/full stays in the neutral branch
  ; below because there is no active charge or drain event to time.
  If phase = #BatteryPhaseOnBatteryNormal Or phase = #BatteryPhasePluggedDischargingCalibration
    If gBatteryOnBatterySince = 0
      gBatteryOnBatterySince = now
    EndIf
    RecalculateBatteryPowerEstimates(now)
    ; Instant drain prefers current WMI discharge rate because it reflects the
    ; present workload. Measured percent drop is used to stabilize/fill gaps.
    If runtimeFullMWh > 0.0 And gBattery\DischargeRateMW > 0.0
      liveDrain = (gBattery\DischargeRateMW / runtimeFullMWh) * 100.0
      instantDrain = liveDrain
    EndIf
    If gBatteryLastSampleTime > 0 And gBatteryLastSamplePercent > gBattery\Percent
      elapsed = now - gBatteryLastSampleTime
      If elapsed >= 10
        If gBatteryLastSampleRemainingMWh > 0.0 And gBattery\RemainingMWh > 0.0 And gBatteryLastSampleRemainingMWh > gBattery\RemainingMWh And runtimeFullMWh > 0.0
          sampleDrain = (((gBatteryLastSampleRemainingMWh - gBattery\RemainingMWh) / runtimeFullMWh) * 100.0 * 3600.0) / elapsed
        Else
          sampleDrain = ((gBatteryLastSamplePercent - gBattery\Percent) * 3600.0) / elapsed
        EndIf
        If sampleDrain > 0.0 And sampleDrain < 200.0
          If instantDrain <= 0.0
            instantDrain = sampleDrain
          EndIf
          If liveDrain > 0.0
            liveDrain = (liveDrain + sampleDrain) / 2.0
          Else
            liveDrain = sampleDrain
          EndIf
        EndIf
      EndIf
    EndIf
    estimateWatts = BatteryPreferredRuntimeWatts()
    If estimateWatts > 0.0 And estimateWatts < 60.0 And runtimeFullMWh > 0.0
      averageDrain = ((estimateWatts * 1000.0) / runtimeFullMWh) * 100.0
      gBattery\SmoothedDrainPctPerHour = averageDrain
    ElseIf liveDrain > 0.0 And liveDrain < 200.0
      averageDrain = BatteryAverageDrainPctPerHour(now)
      If averageDrain > 0.0
        gBattery\SmoothedDrainPctPerHour = averageDrain
      EndIf
    EndIf
    ; Remaining time is calculated to the configured empty floor, which is 0%
    ; by default but can be raised by the user.
    remainingPercent = gBattery\Percent - gSettings\BatteryMinPercent
    If remainingPercent > 0.0 And instantDrain > 0.0 And instantDrain < 200.0
      gBattery\InstantDrainPctPerHour = instantDrain
      gBattery\InstantEstimateMinutes = (remainingPercent / instantDrain) * 60.0
      gBattery\InstantEstimateValid = #True
    Else
      gBattery\InstantDrainPctPerHour = 0.0
      gBattery\InstantEstimateMinutes = -1
      gBattery\InstantEstimateValid = #False
    EndIf
    usableMWh = BatteryTestUsableMWh()
    If usableMWh > 0.0 And estimateWatts > 0.0
      gBattery\EstimateMinutes = ((usableMWh / 1000.0) / estimateWatts) * 60.0
      gBattery\EstimateValid = #True
    ElseIf remainingPercent > 0.0 And gBattery\SmoothedDrainPctPerHour > 0.0
      gBattery\EstimateMinutes = (remainingPercent / gBattery\SmoothedDrainPctPerHour) * 60.0
      gBattery\EstimateValid = #True
    Else
      gBattery\EstimateMinutes = -1
      gBattery\EstimateValid = #False
    EndIf
    gBattery\LowBatteryPlateau = #False
    If gBatteryLastSampleTime > 0 And gBattery\DischargeRateMW > 0.0
      If Abs(gBatteryLastSamplePercent - gBattery\Percent) < 0.02 And Abs(gBatteryLastSampleRemainingMWh - gBattery\RemainingMWh) < 1.0
        gBatteryFlatSampleCount + 1
      Else
        gBatteryFlatSampleCount = 0
      EndIf
      If gBatteryFlatSampleCount >= 2
        gBattery\LowBatteryPlateau = #True
      EndIf
    EndIf
    gBattery\EstimateLowConfidence = Bool(gBattery\Percent < #BatteryLowGaugePercent Or gBattery\LowBatteryPlateau)
  ElseIf gBattery\Charging
    gBatteryOnBatterySince = 0
    gBatteryFlatSampleCount = 0
    gBattery\EstimateLowConfidence = #False
    gBattery\LowBatteryPlateau = #False
    targetPercent = BatteryEffectiveMaxPercent()
    chargeRemainingPercent = targetPercent - gBattery\Percent
    If gBattery\SmoothedChargePctPerHour <= 0.0 And gSettings\BatteryLastChargePctPerHour > 0.0
      gBattery\SmoothedChargePctPerHour = gSettings\BatteryLastChargePctPerHour
    EndIf

    If runtimeFullMWh > 0.0 And gBattery\ChargeRateMW > 0.0
      liveCharge = (gBattery\ChargeRateMW / runtimeFullMWh) * 100.0
      instantCharge = liveCharge
    EndIf
    If gBatteryLastSampleTime > 0 And gBatteryLastSamplePercent < gBattery\Percent
      elapsed = now - gBatteryLastSampleTime
      If elapsed >= 10
        sampleCharge = ((gBattery\Percent - gBatteryLastSamplePercent) * 3600.0) / elapsed
        If sampleCharge > 0.0 And sampleCharge < 200.0
          If instantCharge <= 0.0
            instantCharge = sampleCharge
          EndIf
          If liveCharge > 0.0
            liveCharge = (liveCharge + sampleCharge) / 2.0
          Else
            liveCharge = sampleCharge
          EndIf
        EndIf
      EndIf
    EndIf

    averageCharge = BatteryAverageChargePctPerHour(now)
    If averageCharge <= 0.0
      averageCharge = liveCharge
    EndIf
    If averageCharge <= 0.0 And gSettings\BatteryLastChargePctPerHour > 0.0
      averageCharge = gSettings\BatteryLastChargePctPerHour
    EndIf
    If averageCharge > 0.0 And averageCharge < 200.0
      gBattery\SmoothedChargePctPerHour = averageCharge
    EndIf

    adjustedInstantCharge = BatteryChargingTaperAdjustedRatePctPerHour(instantCharge, gBattery\Percent, gBatteryLastSamplePercent, targetPercent)
    adjustedAverageCharge = BatteryChargingTaperAdjustedRatePctPerHour(gBattery\SmoothedChargePctPerHour, gBattery\Percent, gBatteryLastSamplePercent, targetPercent)
    If chargeRemainingPercent <= 0.0
      gBattery\InstantDrainPctPerHour = 0.0
      gBattery\InstantEstimateMinutes = 0
      gBattery\InstantEstimateValid = #True
      gBattery\EstimateMinutes = 0
      gBattery\EstimateValid = #True
    Else
      If adjustedInstantCharge > 0.0 And adjustedInstantCharge < 200.0
        gBattery\InstantDrainPctPerHour = adjustedInstantCharge
        gBattery\InstantEstimateMinutes = (chargeRemainingPercent / adjustedInstantCharge) * 60.0
        gBattery\InstantEstimateValid = #True
      Else
        gBattery\InstantDrainPctPerHour = 0.0
        gBattery\InstantEstimateMinutes = -1
        gBattery\InstantEstimateValid = #False
      EndIf
      If adjustedAverageCharge > 0.0 And adjustedAverageCharge < 200.0
        gBattery\EstimateMinutes = (chargeRemainingPercent / adjustedAverageCharge) * 60.0
        gBattery\EstimateValid = #True
      Else
        gBattery\EstimateMinutes = -1
        gBattery\EstimateValid = #False
      EndIf
    EndIf
  Else
    gBatteryOnBatterySince = 0
    gBatteryFlatSampleCount = 0
    gBattery\EstimateLowConfidence = #False
    gBattery\LowBatteryPlateau = #False
    gBattery\EstimateMinutes = -1
    gBattery\EstimateValid = #False
    gBattery\InstantDrainPctPerHour = 0.0
    gBattery\InstantEstimateMinutes = -1
    gBattery\InstantEstimateValid = #False
  EndIf

  gBatteryLastSampleTime = now
  gBatteryLastSamplePercent = gBattery\Percent
  gBatteryLastSampleRemainingMWh = gBattery\RemainingMWh
EndProcedure

; Write a battery sample row when the interval elapses, or immediately on
; forced startup/refresh. App and event rows are written by separate functions.
Procedure WriteBatteryLog(force.i = #False)
  Protected path$ = BatteryLogPath()
  Protected file.i
  Protected writeHeader.i
  Protected line$
  Protected smoothedRateForLog.d
  Protected intervalSeconds.i = ClampInt(gSettings\BatteryLogIntervalMinutes, 1, 1440) * 60
  If gSettings\BatteryLogEnabled = #False Or gBattery\Valid = #False
    ProcedureReturn
  EndIf
  If force = #False And gLastBatteryLogTime > 0 And gBattery\Timestamp - gLastBatteryLogTime < intervalSeconds
    ProcedureReturn
  EndIf
  If ShouldQueryScreenBrightness()
    gLastScreenBrightnessPercent = QueryScreenBrightnessPercent()
  Else
    gLastScreenBrightnessPercent = -1
  EndIf
  EnsureSettingsDirectory()
  EnsureBatteryLogHeaderCurrent()
  writeHeader = Bool(FileSize(path$) <= 0)
  file = OpenFile(#PB_Any, path$)
  If file
    If gBattery\Charging
      smoothedRateForLog = gBattery\SmoothedChargePctPerHour
    Else
      smoothedRateForLog = gBattery\SmoothedDrainPctPerHour
    EndIf
    FileSeek(file, Lof(file))
    If writeHeader
      WriteStringN(file, BatteryLogHeader())
    EndIf
    ; CSV order must match BatteryLogHeader. Runtime minutes is the direct
    ; Windows estimate; average/instant values are PowerPilot estimates.
    line$ = IsoTimestamp(gBattery\Timestamp)
    line$ + "," + StrD(gBattery\Percent, 2)
    line$ + "," + Str(gBattery\Connected)
    line$ + "," + Str(gBattery\Charging)
    line$ + "," + Str(gBattery\DisconnectedBattery)
    line$ + "," + StrD(gBattery\RemainingMWh, 0)
    line$ + "," + StrD(gBattery\FullMWh, 0)
    line$ + "," + StrD(gBattery\DesignMWh, 0)
    line$ + "," + StrD(gBattery\WearPercent, 1)
    line$ + "," + StrD(gBattery\DischargeRateMW, 0)
    line$ + "," + StrD(gBattery\ChargeRateMW, 0)
    line$ + "," + Str(gBattery\RuntimeMinutes)
    line$ + "," + Str(gBattery\EstimateMinutes)
    line$ + "," + Str(gBattery\InstantEstimateMinutes)
    line$ + "," + StrD(gBattery\InstantDrainPctPerHour, 2)
    line$ + "," + StrD(smoothedRateForLog, 2)
    line$ + "," + Str(gBattery\CycleCount)
    line$ + "," + #BatteryLogRowBattery$ + ",,," + BatteryLogBrightnessText()
    line$ + "," + Str(gBattery\EnergySaverOn)
    WriteStringN(file, line$)
    CloseFile(file)
    PruneBatteryLog()
    gLastBatteryLogTime = gBattery\Timestamp
    If gBattery\Charging And smoothedRateForLog > 0.0
      If RememberLearnedChargingRate(smoothedRateForLog)
        SaveSettings()
      EndIf
    ElseIf gBattery\DisconnectedBattery And gBattery\SmoothedDrainPctPerHour > 0.0
      gSettings\BatteryLastDrainPctPerHour = gBattery\SmoothedDrainPctPerHour
      SaveSettings()
    EndIf
    AddBatteryGraphPoint(gBattery\Timestamp, gBattery\Percent, gBattery\Connected, gBattery\Charging, gBattery\EnergySaverOn, gBattery\DisconnectedBattery, gBattery\RemainingMWh, gBattery\FullMWh, gBattery\DischargeRateMW, gBattery\ChargeRateMW, BatteryCurrentScreenOnKnown(), BatteryCurrentScreenOn(), gLastScreenBrightnessPercent)
    RefreshBatteryLogPreview()
  EndIf
EndProcedure

; Use two cadences: the visible window follows the user setting, while tray mode
; backs off to a slower floor to reduce idle wakeups and battery-driver reads.
Procedure.i DesiredBatteryRefreshSeconds()
  Protected seconds.i = ClampInt(gSettings\BatteryRefreshSeconds, 5, 3600)
  If BatteryTestTabVisible()
    If gBatteryTestWorkflow$ = "Plan comparison" And gBatteryCompareStage <> #BatteryCompareInactive And gBatteryCompareStage <> #BatteryCompareComplete
      ProcedureReturn seconds
    EndIf
    ProcedureReturn 1
  EndIf
  If MainWindowVisible() = #False And seconds < #BatteryHiddenRefreshSeconds
    seconds = #BatteryHiddenRefreshSeconds
  EndIf
  ProcedureReturn seconds
EndProcedure

; Some controllers toggle the charging flag every few seconds at exactly full
; capacity with zero power flow. Keep live readings, but let the ordinary CSV
; interval govern these notifications. Tests and actual power changes stay live.
Procedure.d FullIdleCapacity()
  If Not gBattery\Valid Or Not gBattery\Connected Or gBattery\DisconnectedBattery : ProcedureReturn 0 : EndIf
  If gBattery\ChargeRateMW <> 0 Or gBattery\DischargeRateMW <> 0 : ProcedureReturn 0 : EndIf
  If gBattery\FullMWh <= 0 Or gBattery\RemainingMWh <> gBattery\FullMWh : ProcedureReturn 0 : EndIf
  ProcedureReturn gBattery\FullMWh
EndProcedure

; Refresh detailed battery data on the configured cadence. Static capacity data is
; queried only when missing or once per day to keep startup/refresh light.
Procedure RefreshBattery(force.i = #False, forceLog.i = #False, powerChange.i = #False)
  Protected now.q = Date()
  Protected previousIdle.d, previousSaver.i
  If force = #False And gLastBatteryRefresh > 0 And now - gLastBatteryRefresh < DesiredBatteryRefreshSeconds()
    If BatteryPowerStateChangedFromSystem()
      powerChange = #True
    Else
      ProcedureReturn
    EndIf
  EndIf
  If powerChange
    previousIdle = FullIdleCapacity()
    previousSaver = gBattery\EnergySaverOn
  EndIf
  QueryBatteryStatic(Bool(gBattery\FullMWh <= 0.0))
  QueryBatteryStatus()
  If gBattery\Valid
    If powerChange And Not forceLog
      forceLog = Bool(previousIdle = 0 Or previousIdle <> FullIdleCapacity() Or previousSaver <> gBattery\EnergySaverOn)
      If gBatteryTestActive Or gBatteryAutoDrainActive : forceLog = #True : EndIf
    EndIf
    TrackEnergySaverLogState()
    UpdateBatteryEstimate()
    AddBatteryGraphPoint(gBattery\Timestamp, gBattery\Percent, gBattery\Connected, gBattery\Charging, gBattery\EnergySaverOn, gBattery\DisconnectedBattery, gBattery\RemainingMWh, gBattery\FullMWh, gBattery\DischargeRateMW, gBattery\ChargeRateMW, BatteryCurrentScreenOnKnown(), BatteryCurrentScreenOn(), gLastScreenBrightnessPercent)
    WriteBatteryLog(forceLog)
    RefreshBatteryTest()
  EndIf
  gLastBatteryRefresh = now
  RefreshBatteryDisplay()
EndProcedure

; powercfg wrappers keep all plan manipulation in one place.
XIncludeFile "PowerPilot_PlanProcessPowerApi.pb"
XIncludeFile "PowerPilot_BlankScreen.pb"

XIncludeFile "PowerPilot_ThemeAndPopups.pb"

Procedure Cpuid(leaf.i, subleaf.i, *regs.CpuidRegs)
  Protected eax.q
  Protected ebx.q
  Protected ecx.q
  Protected edx.q
  Protected saveRbx.q

  !MOV [p.v_saveRbx], rbx
  !MOV eax, [p.v_leaf]
  !MOV ecx, [p.v_subleaf]
  !CPUID
  !MOV [p.v_eax], rax
  !MOV [p.v_ebx], rbx
  !MOV [p.v_ecx], rcx
  !MOV [p.v_edx], rdx
  !MOV rbx, [p.v_saveRbx]

  *regs\Eax = eax & $FFFFFFFF
  *regs\Ebx = ebx & $FFFFFFFF
  *regs\Ecx = ecx & $FFFFFFFF
  *regs\Edx = edx & $FFFFFFFF
EndProcedure

; XCR0 tells us whether the OS has enabled AVX/AVX-512 register state.
Procedure.q XGetBv0()
  Protected value.q
  !XOR rcx, rcx
  !XGETBV
  !MOV [p.v_value], rax
  ProcedureReturn value
EndProcedure

Procedure.i HasBit(value.q, bit.i)
  Protected mask.q = 1
  mask << bit
  ProcedureReturn Bool((value & mask) <> 0)
EndProcedure

; CPUID leaf 0 vendor string.
Procedure.s CpuVendor()
  Protected regs.CpuidRegs
  Protected *buf = AllocateMemory(13)
  Protected vendor$
  Cpuid(0, 0, @regs)
  If *buf
    PokeL(*buf + 0, regs\Ebx)
    PokeL(*buf + 4, regs\Edx)
    PokeL(*buf + 8, regs\Ecx)
    PokeB(*buf + 12, 0)
    vendor$ = PeekS(*buf, -1, #PB_Ascii)
    FreeMemory(*buf)
  EndIf
  ProcedureReturn vendor$
EndProcedure

; CPUID extended brand string.
Procedure.s CpuBrand()
  Protected maxExt.q
  Protected regs.CpuidRegs
  Protected *buf = AllocateMemory(49)
  Protected brand$
  Protected leaf.i
  Cpuid($80000000, 0, @regs)
  maxExt = regs\Eax
  If maxExt >= $80000004 And *buf
    For leaf = $80000002 To $80000004
      Cpuid(leaf, 0, @regs)
      PokeL(*buf + ((leaf - $80000002) * 16) + 0, regs\Eax)
      PokeL(*buf + ((leaf - $80000002) * 16) + 4, regs\Ebx)
      PokeL(*buf + ((leaf - $80000002) * 16) + 8, regs\Ecx)
      PokeL(*buf + ((leaf - $80000002) * 16) + 12, regs\Edx)
    Next
    PokeB(*buf + 48, 0)
    brand$ = Trim(PeekS(*buf, -1, #PB_Ascii))
    FreeMemory(*buf)
  EndIf
  If brand$ = ""
    brand$ = "Unknown CPU"
  EndIf
  ProcedureReturn brand$
EndProcedure

; Decode family/model/stepping using Intel/AMD CPUID rules.
Procedure.s CpuFamilyModelText()
  Protected regs.CpuidRegs
  Protected stepping.i
  Protected baseModel.i
  Protected baseFamily.i
  Protected extModel.i
  Protected extFamily.i
  Protected family.i
  Protected model.i
  Cpuid(1, 0, @regs)
  stepping = regs\Eax & $F
  baseModel = (regs\Eax >> 4) & $F
  baseFamily = (regs\Eax >> 8) & $F
  extModel = (regs\Eax >> 16) & $F
  extFamily = (regs\Eax >> 20) & $FF
  family = baseFamily
  If baseFamily = $F
    family + extFamily
  EndIf
  model = baseModel
  If baseFamily = $6 Or baseFamily = $F
    model + (extModel << 4)
  EndIf
  ProcedureReturn "Family " + Str(family) + ", model " + Str(model) + ", stepping " + Str(stepping)
EndProcedure

; Prefer modern topology leaves; fall back to AMD extended core count and then
; PureBasic's logical processor count.
Procedure.s CpuTopologyText()
  Protected regs.CpuidRegs
  Protected maxBasic.q
  Protected maxExt.q
  Protected leaf.i
  Protected level.i
  Protected domainType.i
  Protected smtLogical.i = 0
  Protected packageLogical.i = 0
  Protected cores.i = 0
  Protected logical.i = CountCPUs()

  Cpuid(0, 0, @regs)
  maxBasic = regs\Eax
  If maxBasic >= $1F
    leaf = $1F
  ElseIf maxBasic >= $0B
    leaf = $0B
  EndIf

  If leaf
    For level = 0 To 7
      Cpuid(leaf, level, @regs)
      If regs\Ebx = 0
        Break
      EndIf
      domainType = (regs\Ecx >> 8) & $FF
      If domainType = 1
        smtLogical = regs\Ebx & $FFFF
      ElseIf domainType = 2
        packageLogical = regs\Ebx & $FFFF
      EndIf
    Next
    If smtLogical > 0 And packageLogical >= smtLogical
      cores = packageLogical / smtLogical
    EndIf
  EndIf

  If cores = 0
    Cpuid($80000000, 0, @regs)
    maxExt = regs\Eax
    If maxExt >= $80000008
      Cpuid($80000008, 0, @regs)
      cores = (regs\Ecx & $FF) + 1
    EndIf
  EndIf

  If cores > 0
    ProcedureReturn Str(cores) + " cores / " + Str(logical) + " logical processors"
  EndIf
  ProcedureReturn Str(logical) + " logical processors"
EndProcedure

Procedure.s AddFeature(text$, label$)
  If text$ <> ""
    text$ + ", "
  EndIf
  ProcedureReturn text$ + label$
EndProcedure

; Build a compact feature summary. AVX/AVX-512 are reported only when both CPU
; support and OS xstate support are present.
Procedure.s CpuFeatureText()
  Protected r1.CpuidRegs
  Protected r7.CpuidRegs
  Protected re.CpuidRegs
  Protected maxBasic.q
  Protected maxExt.q
  Protected xcr0.q
  Protected features$
  Protected avxUsable.i
  Protected avx512Usable.i
  Protected bmi1.i
  Protected bmi2.i

  Cpuid(0, 0, @r7)
  maxBasic = r7\Eax
  Cpuid(1, 0, @r1)
  If HasBit(r1\Ecx, 27)
    xcr0 = XGetBv0()
    avxUsable = Bool((xcr0 & $6) = $6)
    avx512Usable = Bool((xcr0 & $E6) = $E6)
  EndIf

  If HasBit(r1\Ecx, 20)
    features$ = AddFeature(features$, "SSE-SSE4.2")
  Else
    If HasBit(r1\Edx, 25) : features$ = AddFeature(features$, "SSE") : EndIf
    If HasBit(r1\Edx, 26) : features$ = AddFeature(features$, "SSE2") : EndIf
    If HasBit(r1\Ecx, 0) : features$ = AddFeature(features$, "SSE3") : EndIf
    If HasBit(r1\Ecx, 9) : features$ = AddFeature(features$, "SSSE3") : EndIf
    If HasBit(r1\Ecx, 19) : features$ = AddFeature(features$, "SSE4.1") : EndIf
  EndIf
  If HasBit(r1\Ecx, 25) : features$ = AddFeature(features$, "AES") : EndIf
  If HasBit(r1\Ecx, 12) : features$ = AddFeature(features$, "FMA") : EndIf
  If HasBit(r1\Ecx, 23) : features$ = AddFeature(features$, "POPCNT") : EndIf
  If HasBit(r1\Ecx, 28) And avxUsable : features$ = AddFeature(features$, "AVX") : EndIf

  If maxBasic >= 7
    Cpuid(7, 0, @r7)
    bmi1 = HasBit(r7\Ebx, 3)
    bmi2 = HasBit(r7\Ebx, 8)
    If bmi1 And bmi2
      features$ = AddFeature(features$, "BMI1/2")
    ElseIf bmi1
      features$ = AddFeature(features$, "BMI1")
    ElseIf bmi2
      features$ = AddFeature(features$, "BMI2")
    EndIf
    If HasBit(r7\Ebx, 5) And avxUsable : features$ = AddFeature(features$, "AVX2") : EndIf
    If HasBit(r7\Ebx, 18) : features$ = AddFeature(features$, "RDSEED") : EndIf
    If HasBit(r7\Ebx, 29) : features$ = AddFeature(features$, "SHA") : EndIf
    If HasBit(r7\Ebx, 16) And avx512Usable : features$ = AddFeature(features$, "AVX-512F") : EndIf
    If HasBit(r7\Ecx, 5) : features$ = AddFeature(features$, "WAITPKG") : EndIf
  EndIf

  Cpuid($80000000, 0, @re)
  maxExt = re\Eax
  If maxExt >= $80000001
    Cpuid($80000001, 0, @re)
    If HasBit(re\Edx, 29) : features$ = AddFeature(features$, "x64") : EndIf
    If HasBit(re\Edx, 27) : features$ = AddFeature(features$, "RDTSCP") : EndIf
    If HasBit(re\Edx, 26) : features$ = AddFeature(features$, "1GB pg") : EndIf
    If HasBit(re\Ecx, 2) : features$ = AddFeature(features$, "SVM") : EndIf
  EndIf
  If HasBit(r1\Ecx, 5) : features$ = AddFeature(features$, "VMX") : EndIf
  If features$ = "" : features$ = "No CPUID feature summary available" : EndIf
  ProcedureReturn features$
EndProcedure

Procedure.s FormatBytes(bytes.q)
  Protected gb.d = bytes / 1073741824.0
  If gb >= 1.0
    ProcedureReturn StrD(gb, 1) + " GB"
  EndIf
  ProcedureReturn Str(bytes) + " bytes"
EndProcedure

Procedure.s SystemMemoryText()
  Protected memory.MEMORYSTATUSEX
  memory\dwLength = SizeOf(MEMORYSTATUSEX)
  If GlobalMemoryStatusEx_(@memory)
    ProcedureReturn FormatBytes(memory\ullTotalPhys) + " RAM"
  EndIf
  ProcedureReturn "RAM unavailable"
EndProcedure

Procedure.s FormatCacheSize(bytes.q)
  If bytes >= 1048576
    ProcedureReturn StrD(bytes / 1048576.0, 1) + " MB"
  EndIf
  ProcedureReturn Str(bytes / 1024) + " KB"
EndProcedure

; Deterministic cache parameters are available through leaf 4 on Intel and
; 8000001D on many AMD CPUs.
Procedure.s CpuCacheText()
  Protected regs.CpuidRegs
  Protected maxBasic.q
  Protected maxExt.q
  Protected vendor$ = CpuVendor()
  Protected leaf.i
  Protected sub.i
  Protected cacheType.i
  Protected level.i
  Protected lineSize.q
  Protected partitions.q
  Protected ways.q
  Protected sets.q
  Protected size.q
  Protected text$

  Cpuid(0, 0, @regs)
  maxBasic = regs\Eax
  Cpuid($80000000, 0, @regs)
  maxExt = regs\Eax

  If FindString(vendor$, "AuthenticAMD", 1) And maxExt >= $8000001D
    leaf = $8000001D
  ElseIf maxBasic >= 4
    leaf = 4
  EndIf
  If leaf = 0
    ProcedureReturn "Cache details unavailable"
  EndIf

  For sub = 0 To 15
    Cpuid(leaf, sub, @regs)
    cacheType = regs\Eax & $1F
    If cacheType = 0
      Break
    EndIf
    level = (regs\Eax >> 5) & $7
    lineSize = (regs\Ebx & $FFF) + 1
    partitions = ((regs\Ebx >> 12) & $3FF) + 1
    ways = ((regs\Ebx >> 22) & $3FF) + 1
    sets = regs\Ecx + 1
    size = lineSize * partitions * ways * sets
    If text$ <> "" : text$ + ", " : EndIf
    text$ + "L" + Str(level) + " " + FormatCacheSize(size)
  Next

  If text$ = "" : text$ = "Cache details unavailable" : EndIf
  ProcedureReturn text$
EndProcedure

; Compose the multi-line CPU/Memory text shown on the Overview tab.
Procedure.s BuildCpuInfo()
  Protected text$
  text$ = CpuBrand()
  text$ + #LF$ + CpuVendor() + " | " + CpuFamilyModelText()
  text$ + #LF$ + CpuTopologyText()
  text$ + #LF$ + "Cache: " + CpuCacheText() + " | " + SystemMemoryText()
  text$ + #LF$ + "Features: " + CpuFeatureText()
  ProcedureReturn text$
EndProcedure

; Normalize CPU names so GPU inference can match model families reliably.
Procedure.s BuildCpuMatchText(cpuName$)
  Protected cleaned$ = LCase(Trim(cpuName$))
  If cleaned$ = ""
    ProcedureReturn ""
  EndIf

  cleaned$ = ReplaceString(cleaned$, "-", " ")
  cleaned$ = ReplaceString(cleaned$, "/", " ")
  cleaned$ = ReplaceString(cleaned$, ",", " ")
  cleaned$ = ReplaceString(cleaned$, "(", " ")
  cleaned$ = ReplaceString(cleaned$, ")", " ")
  cleaned$ = ReplaceString(cleaned$, "[", " ")
  cleaned$ = ReplaceString(cleaned$, "]", " ")
  cleaned$ = ReplaceString(cleaned$, "+", " ")
  While FindString(cleaned$, "  ", 1)
    cleaned$ = ReplaceString(cleaned$, "  ", " ")
  Wend
  ProcedureReturn " " + Trim(cleaned$) + " "
EndProcedure

; Match a normalized CPU token string against a comma-separated pattern list.
Procedure.i CpuMatchAny(cpuMatchText$, patternList$)
  Protected itemCount.i = CountString(patternList$, ",") + 1
  Protected i.i
  Protected pattern$
  For i = 1 To itemCount
    pattern$ = Trim(StringField(patternList$, i, ","))
    If pattern$ <> "" And FindString(cpuMatchText$, " " + LCase(pattern$) + " ", 1)
      ProcedureReturn #True
    EndIf
  Next
  ProcedureReturn #False
EndProcedure

; Windows often reports AMD iGPUs generically. If so, infer a more useful CU
; count from the CPU family below.
Procedure.i IsGenericAmdIntegratedGpuName(hardwareName$)
  Protected lowered$ = LCase(Trim(hardwareName$))
  ProcedureReturn Bool(lowered$ = "amd radeon graphics" Or lowered$ = "radeon graphics" Or lowered$ = "amd radeon(tm) graphics" Or lowered$ = "radeon(tm) graphics")
EndProcedure

; Generic AMD Radeon Graphics plus CU count fallback.
Procedure.s ResolveAmdGraphicsCuName(cuCount.i)
  If cuCount <= 0
    ProcedureReturn "AMD Radeon Graphics"
  EndIf
  ProcedureReturn "AMD Radeon Graphics (" + Str(cuCount) + " CUs)"
EndProcedure

; CPU-family lookup table for AMD integrated GPU marketing names. This is only
; used when Windows reports a generic "AMD Radeon Graphics" display name.
Procedure.s ResolveAmdIntegratedGpuName(cpuName$)
  Protected cpuMatchText$ = BuildCpuMatchText(cpuName$)
  If cpuMatchText$ = "" Or FindString(cpuMatchText$, " amd ", 1) = 0
    ProcedureReturn ""
  EndIf

  If CpuMatchAny(cpuMatchText$, "ryzen ai 9 hx 370,ryzen ai 9 hx pro 370,ryzen ai 9 hx 375,ryzen ai 9 hx pro 375")
    ProcedureReturn "AMD Radeon 890M"
  EndIf
  If CpuMatchAny(cpuMatchText$, "ryzen ai 9 365,ryzen ai 7 360,ryzen ai 7 pro 360")
    ProcedureReturn "AMD Radeon 880M"
  EndIf
  If CpuMatchAny(cpuMatchText$, "ryzen ai 7 350,ryzen ai 7 pro 350")
    ProcedureReturn "AMD Radeon 860M"
  EndIf
  If CpuMatchAny(cpuMatchText$, "ryzen ai 5 340,ryzen ai 5 pro 340")
    ProcedureReturn "AMD Radeon 840M"
  EndIf
  If CpuMatchAny(cpuMatchText$, "ryzen ai max 395,ryzen ai max pro 395")
    ProcedureReturn "AMD Radeon 8060S Graphics"
  EndIf
  If CpuMatchAny(cpuMatchText$, "ryzen ai max 390,ryzen ai max 385,ryzen ai max pro 390,ryzen ai max pro 385")
    ProcedureReturn "AMD Radeon 8050S Graphics"
  EndIf
  If CpuMatchAny(cpuMatchText$, "ryzen ai max pro 380")
    ProcedureReturn "AMD Radeon 8040S Graphics"
  EndIf
  If CpuMatchAny(cpuMatchText$, "ryzen z1 extreme,7840u,7840hs,7940hs,8700g,8700ge,8945hs,8840u,8840hs,8845hs")
    ProcedureReturn "AMD Radeon 780M"
  EndIf
  If CpuMatchAny(cpuMatchText$, "7640u,7640hs,8600g,8600ge,8540u,8540hs,8640u,8640hs")
    ProcedureReturn "AMD Radeon 760M"
  EndIf
  If CpuMatchAny(cpuMatchText$, "ryzen z1,7440u,7440hs,7540u,7540hs,8300g,8305g,8440u,8440hs,8500g")
    ProcedureReturn "AMD Radeon 740M"
  EndIf
  If CpuMatchAny(cpuMatchText$, "7120u,7220u,7320u,7520u")
    ProcedureReturn "AMD Radeon 610M"
  EndIf
  If CpuMatchAny(cpuMatchText$, "6600u,6600h,6600hs,6650u,6650h,6650hs,7335u,7535u,7535hs")
    ProcedureReturn "AMD Radeon 660M"
  EndIf
  If CpuMatchAny(cpuMatchText$, "6800u,6800h,6800hs,6850u,6850h,6850hs,6860z,6900hs,6900hx,6980hs,6980hx,7735u,7735hs,7736u")
    ProcedureReturn "AMD Radeon 680M"
  EndIf
  If CpuMatchAny(cpuMatchText$, "2200g,2500u,3200g,3500u,3550h")
    ProcedureReturn "AMD Radeon Vega 8 Graphics"
  EndIf
  If CpuMatchAny(cpuMatchText$, "2300u")
    ProcedureReturn "AMD Radeon Vega 6 Graphics"
  EndIf
  If CpuMatchAny(cpuMatchText$, "3200u,3250u,300u")
    ProcedureReturn "AMD Radeon Vega 3 Graphics"
  EndIf
  If CpuMatchAny(cpuMatchText$, "2400g,3400g")
    ProcedureReturn "AMD Radeon RX Vega 11 Graphics"
  EndIf
  If CpuMatchAny(cpuMatchText$, "2700u,3700u,3750h")
    ProcedureReturn "AMD Radeon RX Vega 10 Graphics"
  EndIf
  If CpuMatchAny(cpuMatchText$, "4300u,4450u")
    ProcedureReturn ResolveAmdGraphicsCuName(5)
  EndIf
  If CpuMatchAny(cpuMatchText$, "4350g,4350ge,4500u,4600u,4600h,4600hs,4650u,5300u,5355g,5355ge,5400u,7330u")
    ProcedureReturn ResolveAmdGraphicsCuName(6)
  EndIf
  If CpuMatchAny(cpuMatchText$, "4650g,4700u,4700h,4700hs,4750u,5500u,5500h,5600u,5600h,5600hs,5600g,5625u,5650u,7430u,7530u")
    ProcedureReturn ResolveAmdGraphicsCuName(7)
  EndIf
  If CpuMatchAny(cpuMatchText$, "4750g,4750ge,4800u,4800h,4800hs,4900h,4900hs,5700u,5700g,5800u,5800h,5800hs,5825u,5850u,5875u,5900hs,5900hx,5980hs,5980hx,7730u")
    ProcedureReturn ResolveAmdGraphicsCuName(8)
  EndIf
  ProcedureReturn ""
EndProcedure

; Intel Windows adapter names can be generic ("Intel Graphics" or
; "Intel Arc Graphics"). When the CPU brand gives a safe SKU hint, replace that
; generic text with the actual integrated GPU marketing name.
Procedure.i IsGenericIntelIntegratedGpuName(hardwareName$)
  Protected lowered$ = LCase(Trim(hardwareName$))
  ProcedureReturn Bool(lowered$ = "intel graphics" Or lowered$ = "intel arc graphics" Or lowered$ = "intel uhd graphics" Or lowered$ = "intel hd graphics")
EndProcedure

Procedure.s ResolveIntelIntegratedGpuName(cpuName$)
  Protected cpuMatchText$ = BuildCpuMatchText(cpuName$)
  If cpuMatchText$ = "" Or FindString(cpuMatchText$, " intel ", 1) = 0
    ProcedureReturn ""
  EndIf

  ; Core Ultra Series 2 "V" laptop processors, formerly Lunar Lake.
  If CpuMatchAny(cpuMatchText$, "ultra 9 288v,ultra 7 268v,ultra 7 266v,ultra 7 258v,ultra 7 256v")
    ProcedureReturn "Intel Arc 140V GPU"
  EndIf
  If CpuMatchAny(cpuMatchText$, "ultra 5 238v,ultra 5 236v,ultra 5 228v,ultra 5 226v")
    ProcedureReturn "Intel Arc 130V GPU"
  EndIf

  ; Core Ultra Series 2 H laptop processors expose named 140T/130T iGPUs.
  If CpuMatchAny(cpuMatchText$, "ultra 9 285h,ultra 7 265h,ultra 7 255h")
    ProcedureReturn "Intel Arc 140T GPU"
  EndIf
  If CpuMatchAny(cpuMatchText$, "ultra 5 235h,ultra 5 225h")
    ProcedureReturn "Intel Arc 130T GPU"
  EndIf

  ; Core Ultra Series 1 H laptop processors use built-in Intel Arc Graphics.
  If CpuMatchAny(cpuMatchText$, "ultra 9 185h,ultra 7 165h,ultra 7 155h,ultra 5 135h,ultra 5 125h")
    ProcedureReturn "Intel Arc Graphics"
  EndIf

  ; Recent mobile Core i5/i7/i9 parts often report generic graphics names. Use
  ; Intel's official "eligible" wording where the exact branding depends on SKU
  ; and memory configuration.
  If CpuMatchAny(cpuMatchText$, "13th gen intel core i9,13th gen intel core i7,13th gen intel core i5,12th gen intel core i9,12th gen intel core i7,12th gen intel core i5,11th gen intel core i7,11th gen intel core i5")
    ProcedureReturn "Intel Iris Xe Graphics eligible"
  EndIf
  If CpuMatchAny(cpuMatchText$, "14th gen intel core")
    ProcedureReturn "Intel UHD Graphics for 14th Gen Intel Processors"
  EndIf
  If CpuMatchAny(cpuMatchText$, "13th gen intel core i3,12th gen intel core i3")
    ProcedureReturn "Intel UHD Graphics"
  EndIf
  If CpuMatchAny(cpuMatchText$, "11th gen intel core i3")
    ProcedureReturn "Intel UHD Graphics for 11th Gen Intel Processors"
  EndIf
  ProcedureReturn ""
EndProcedure

Procedure.s CpuInferredIntegratedGpuName()
  Protected resolved$ = ResolveAmdIntegratedGpuName(CpuBrand())
  If resolved$ = ""
    resolved$ = ResolveIntelIntegratedGpuName(CpuBrand())
  EndIf
  ProcedureReturn resolved$
EndProcedure

; Clean Windows display adapter names and replace generic integrated GPU names
; when a CPU-family inference is available.
Procedure.s NormalizeGpuHardwareName(hardwareName$)
  Protected cleaned$ = Trim(hardwareName$)
  Protected resolved$
  If cleaned$ = ""
    ProcedureReturn ""
  EndIf

  cleaned$ = ReplaceString(cleaned$, #CR$, " ")
  cleaned$ = ReplaceString(cleaned$, #LF$, " ")
  cleaned$ = ReplaceString(cleaned$, "(TM)", "")
  cleaned$ = ReplaceString(cleaned$, "(R)", "")
  cleaned$ = ReplaceString(cleaned$, "Microsoft Corporation ", "")
  While FindString(cleaned$, "  ", 1)
    cleaned$ = ReplaceString(cleaned$, "  ", " ")
  Wend

  If IsGenericAmdIntegratedGpuName(cleaned$)
    resolved$ = CpuInferredIntegratedGpuName()
    If resolved$ <> ""
      cleaned$ = resolved$
    EndIf
  ElseIf IsGenericIntelIntegratedGpuName(cleaned$)
    resolved$ = CpuInferredIntegratedGpuName()
    If resolved$ <> ""
      cleaned$ = resolved$
    EndIf
  EndIf
  ProcedureReturn Trim(cleaned$)
EndProcedure

; Used to annotate likely integrated GPUs in the Overview tab.
Procedure.i IsLikelyIntegratedGpuName(name$)
  Protected lower$ = LCase(name$)
  If FindString(lower$, "iris xe max", 1)
    ProcedureReturn #False
  EndIf
  ProcedureReturn Bool(FindString(lower$, "radeon 680m", 1) Or FindString(lower$, "radeon 660m", 1) Or FindString(lower$, "radeon 610m", 1) Or FindString(lower$, "radeon 740m", 1) Or FindString(lower$, "radeon 760m", 1) Or FindString(lower$, "radeon 780m", 1) Or FindString(lower$, "radeon 840m", 1) Or FindString(lower$, "radeon 860m", 1) Or FindString(lower$, "radeon 880m", 1) Or FindString(lower$, "radeon 890m", 1) Or FindString(lower$, "vega", 1) Or FindString(lower$, "uhd", 1) Or FindString(lower$, "iris", 1) Or FindString(lower$, "xe graphics", 1) Or FindString(lower$, "intel graphics", 1) Or FindString(lower$, "intel arc graphics", 1) Or FindString(lower$, "arc 130v", 1) Or FindString(lower$, "arc 140v", 1) Or FindString(lower$, "arc 130t", 1) Or FindString(lower$, "arc 140t", 1) Or FindString(lower$, "arc b370", 1) Or FindString(lower$, "arc b390", 1))
EndProcedure

; Used to annotate common separate laptop/desktop GPUs without changing the
; Windows active/primary connection flags collected by BuildGpuInfo().
Procedure.i IsLikelyDiscreteGpuName(name$, vendor$ = "")
  Protected lower$ = LCase(name$)
  Protected lowerVendor$ = LCase(vendor$)

  If IsLikelyIntegratedGpuName(name$)
    ProcedureReturn #False
  EndIf
  If lowerVendor$ = "nvidia" Or FindString(lower$, "nvidia", 1) Or FindString(lower$, "geforce", 1) Or FindString(lower$, "quadro", 1)
    ProcedureReturn #True
  EndIf
  If FindString(lower$, "radeon rx", 1) Or FindString(lower$, "radeon pro", 1)
    ProcedureReturn #True
  EndIf
  If FindString(lower$, "intel arc a", 1) Or FindString(lower$, "intel arc pro", 1) Or FindString(lower$, "iris xe max", 1)
    ProcedureReturn #True
  EndIf
  ProcedureReturn #False
EndProcedure

; Vendor decoding from PCI vendor id fragments exposed by DISPLAY_DEVICE.
Procedure.s VendorNameFromPciId(id$)
  Protected upper$ = UCase(id$)
  If FindString(upper$, "VEN_1002", 1) Or FindString(upper$, "VEN_1022", 1)
    ProcedureReturn "AMD"
  EndIf
  If FindString(upper$, "VEN_10DE", 1)
    ProcedureReturn "NVIDIA"
  EndIf
  If FindString(upper$, "VEN_8086", 1)
    ProcedureReturn "Intel"
  EndIf
  ProcedureReturn "Unknown vendor"
EndProcedure

; Keep only VEN_xxxx and DEV_xxxx so GPU rows stay compact.
Procedure.s PciSummary(id$)
  Protected upper$ = UCase(id$)
  Protected ven.i = FindString(upper$, "VEN_", 1)
  Protected dev.i = FindString(upper$, "DEV_", 1)
  Protected text$
  If ven
    text$ = Mid(upper$, ven, 8)
  EndIf
  If dev
    If text$ <> "" : text$ + " " : EndIf
    text$ + Mid(upper$, dev, 8)
  EndIf
  ProcedureReturn text$
EndProcedure

; Filter out virtual/basic display adapters that add noise for users.
Procedure.i IsUsefulGpuName(name$)
  Protected lower$ = LCase(name$)
  If Trim(name$) = "" : ProcedureReturn #False : EndIf
  If FindString(lower$, "mirage", 1) : ProcedureReturn #False : EndIf
  If FindString(lower$, "remote display", 1) : ProcedureReturn #False : EndIf
  If FindString(lower$, "basic render", 1) : ProcedureReturn #False : EndIf
  ProcedureReturn #True
EndProcedure

; Enumerate Windows display adapters, normalize names, deduplicate, and include
; PCI/vendor/active/primary details where exposed.
Procedure.s BuildGpuInfo()
  Protected dd.DISPLAY_DEVICE
  Protected index.i
  Protected rawName$
  Protected name$
  Protected id$
  Protected pci$
  Protected vendor$
  Protected flags$
  Protected line$
  Protected key$
  Protected text$
  Protected isIntegrated.i
  Protected foundIntegrated.i
  Protected inferredName$
  NewMap seenGpu.i()

  Repeat
    FillMemory(@dd, SizeOf(DISPLAY_DEVICE), 0)
    dd\cb = SizeOf(DISPLAY_DEVICE)
    If EnumDisplayDevices_(0, index, @dd, #EDD_GET_DEVICE_INTERFACE_NAME) = 0
      Break
    EndIf
    rawName$ = Trim(PeekS(@dd\DeviceString[0]))
    name$ = NormalizeGpuHardwareName(rawName$)
    id$ = Trim(PeekS(@dd\DeviceID[0]))
    key$ = LCase(name$)
    If IsUsefulGpuName(name$) And FindMapElement(seenGpu(), key$) = #False
      seenGpu(key$) = #True
      vendor$ = VendorNameFromPciId(id$)
      pci$ = PciSummary(id$)
      flags$ = ""
      If dd\StateFlags & 1 : flags$ = "active" : EndIf
      If dd\StateFlags & 4
        If flags$ <> "" : flags$ + ", " : EndIf
        flags$ + "primary"
      EndIf
      line$ = name$
      isIntegrated = IsLikelyIntegratedGpuName(name$)
      If isIntegrated
        line$ + " [iGPU]"
        foundIntegrated = #True
      ElseIf IsLikelyDiscreteGpuName(name$, vendor$)
        line$ + " [dGPU]"
      EndIf
      If vendor$ <> "Unknown vendor" And FindString(LCase(line$), LCase(vendor$), 1) = 0
        line$ + " (" + vendor$ + ")"
      EndIf
      If pci$ <> ""
        line$ + " - " + pci$
      EndIf
      If flags$ <> ""
        line$ + " [" + flags$ + "]"
      EndIf
      If text$ <> "" : text$ + #LF$ : EndIf
      text$ + line$
    EndIf
    index + 1
  ForEver

  inferredName$ = CpuInferredIntegratedGpuName()
  If text$ <> "" And foundIntegrated = #False And inferredName$ <> "" And FindMapElement(seenGpu(), LCase(inferredName$)) = #False
    text$ + #LF$ + inferredName$ + " [iGPU, inferred]"
  EndIf

  If text$ = ""
    name$ = inferredName$
    If name$ <> ""
      text$ = name$ + " [iGPU, CPU inferred]"
    Else
      text$ = "No display adapter names exposed by Windows."
    EndIf
  EndIf
  ProcedureReturn text$
EndProcedure

; CPU/GPU strings are cached because they are static and relatively expensive.
Procedure.s CpuInfo()
  If gCachedCpuInfo$ = ""
    gCachedCpuInfo$ = BuildCpuInfo()
  EndIf
  ProcedureReturn gCachedCpuInfo$
EndProcedure

Procedure.s GpuInfo()
  If gCachedGpuInfo$ = ""
    gCachedGpuInfo$ = BuildGpuInfo()
  EndIf
  ProcedureReturn gCachedGpuInfo$
EndProcedure

; Per-user startup registration. The installer is elevated, but the app startup
; entry must be HKCU so PowerPilot runs non-elevated for the local user.
Procedure.i SetStartupRegistry(enabled.i)
  Protected ps$
  If enabled
    ps$ = "$q=[char]34; $cmd=$q + " + PowerShellLiteral(ProgramFilename()) + " + $q + ' /startup'; New-Item -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Force | Out-Null; Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name " + PowerShellLiteral(#AppRunKey$) + " -Value $cmd"
  Else
    ps$ = "Remove-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name " + PowerShellLiteral(#AppRunKey$) + " -ErrorAction SilentlyContinue"
  EndIf
  ProcedureReturn Bool(RunExitCode("powershell.exe", "-NoProfile -ExecutionPolicy Bypass -Command " + QuoteArgument(ps$), "", 10000) = 0)
EndProcedure

; Installer/uninstaller helper for removing user settings when requested.
Procedure.i CleanupSettingsData()
  If gBlankScreen And SetBlankScreen(#False) = #False
    ProcedureReturn #False ; Keep the recovery file if Windows refused a restore.
  EndIf
  SetStartupRegistry(#False)
  If FileSize(SettingsDirectory()) = -2
    ProcedureReturn DeleteDirectory(SettingsDirectory(), "", #PB_FileSystem_Recursive | #PB_FileSystem_Force)
  EndIf
  ProcedureReturn #True
EndProcedure

; Copy plan editor gadget values into the selected in-memory plan.
Procedure ReadPlanEditor()
  If gSelectedPlan < 0 Or gSelectedPlan > 2
    ProcedureReturn
  EndIf
  If IsGadget(#GadgetPlanSummary) : gPlans(gSelectedPlan)\Description = CleanPlanText(GetGadgetText(#GadgetPlanSummary)) : EndIf
  If IsGadget(#GadgetPlanAcEpp) : gPlans(gSelectedPlan)\AcEpp = GetGadgetState(#GadgetPlanAcEpp) : EndIf
  If IsGadget(#GadgetPlanDcEpp) : gPlans(gSelectedPlan)\DcEpp = GetGadgetState(#GadgetPlanDcEpp) : EndIf
  If IsGadget(#GadgetPlanAcBoost) : gPlans(gSelectedPlan)\AcBoostMode = GetGadgetState(#GadgetPlanAcBoost) : EndIf
  If IsGadget(#GadgetPlanDcBoost) : gPlans(gSelectedPlan)\DcBoostMode = GetGadgetState(#GadgetPlanDcBoost) : EndIf
  If IsGadget(#GadgetPlanAcState) : gPlans(gSelectedPlan)\AcMaxState = GetGadgetState(#GadgetPlanAcState) : EndIf
  If IsGadget(#GadgetPlanDcState) : gPlans(gSelectedPlan)\DcMaxState = GetGadgetState(#GadgetPlanDcState) : EndIf
  If IsGadget(#GadgetPlanAcFreq) : gPlans(gSelectedPlan)\AcFreqMHz = GetGadgetState(#GadgetPlanAcFreq) : EndIf
  If IsGadget(#GadgetPlanDcFreq) : gPlans(gSelectedPlan)\DcFreqMHz = GetGadgetState(#GadgetPlanDcFreq) : EndIf
  If IsGadget(#GadgetPlanAcCooling) : gPlans(gSelectedPlan)\AcCooling = GetGadgetState(#GadgetPlanAcCooling) : EndIf
  If IsGadget(#GadgetPlanDcCooling) : gPlans(gSelectedPlan)\DcCooling = GetGadgetState(#GadgetPlanDcCooling) : EndIf
  ClampPlanValues(@gPlans(gSelectedPlan))
EndProcedure

; Copy selected in-memory plan values into the editor gadgets.
Procedure RefreshPlanEditor()
  If gSelectedPlan < 0 Or gSelectedPlan > 2
    gSelectedPlan = 1
  EndIf
  SetGadgetText(#GadgetPlanSummary, gPlans(gSelectedPlan)\Description)
  SetGadgetState(#GadgetPlanAcEpp, gPlans(gSelectedPlan)\AcEpp)
  SetGadgetState(#GadgetPlanDcEpp, gPlans(gSelectedPlan)\DcEpp)
  SetGadgetState(#GadgetPlanAcBoost, gPlans(gSelectedPlan)\AcBoostMode)
  SetGadgetState(#GadgetPlanDcBoost, gPlans(gSelectedPlan)\DcBoostMode)
  SetGadgetState(#GadgetPlanAcState, gPlans(gSelectedPlan)\AcMaxState)
  SetGadgetState(#GadgetPlanDcState, gPlans(gSelectedPlan)\DcMaxState)
  SetGadgetState(#GadgetPlanAcFreq, gPlans(gSelectedPlan)\AcFreqMHz)
  SetGadgetState(#GadgetPlanDcFreq, gPlans(gSelectedPlan)\DcFreqMHz)
  SetGadgetState(#GadgetPlanAcCooling, gPlans(gSelectedPlan)\AcCooling)
  SetGadgetState(#GadgetPlanDcCooling, gPlans(gSelectedPlan)\DcCooling)
EndProcedure

Procedure.i CurrentPlanListSelectionIndex()
  Protected activeGuid$ = GetActiveSchemeGuid()
  Protected activeName$
  Protected activeIndex.i
  Protected targetPlan$
  Protected targetIndex.i
  Protected fallbackIndex.i

  If activeGuid$ <> ""
    activeName$ = GetSchemeNameByGuid(activeGuid$)
    activeIndex = PlanIndexByName(activeName$)
    If activeIndex >= 0
      ProcedureReturn activeIndex
    EndIf
  EndIf

  If gSettings\UsePowerPilotPlans = #False
    ProcedureReturn -1
  EndIf

  targetPlan$ = TargetPlanForPowerModeGuid(GetWindowsPowerModeGuid())
  If targetPlan$ = ""
    targetPlan$ = TargetPlanForWindowsPlan(activeName$)
  EndIf
  targetIndex = PlanIndexByName(targetPlan$)
  If targetIndex >= 0
    ProcedureReturn targetIndex
  EndIf

  If gSelectedPlan >= 0 And gSelectedPlan <= 2
    ProcedureReturn gSelectedPlan
  EndIf
  fallbackIndex = PlanIndexByName(gSettings\LastPlan)
  If fallbackIndex >= 0
    ProcedureReturn fallbackIndex
  EndIf
  ProcedureReturn 1
EndProcedure

; Refresh the fixed-plan list and whether each plan exists in Windows.
Procedure RefreshPlanList(force.i = #False)
  Protected i.i
  Protected installed$
  Protected oldSelectedPlan.i = gSelectedPlan
  Protected selectedPlan.i
  If force Or gSchemeCacheValid = #False
    RefreshSchemeCache()
  EndIf
  ClearGadgetItems(#GadgetPlanList)
  For i = 0 To 2
    installed$ = "No"
    If GetSchemeGuidByName(gPlans(i)\Name) <> ""
      installed$ = "Yes"
    EndIf
    AddGadgetItem(#GadgetPlanList, -1, gPlans(i)\Name + Chr(10) + installed$ + Chr(10) + gPlans(i)\Description)
  Next
  selectedPlan = CurrentPlanListSelectionIndex()
  If selectedPlan >= 0 And selectedPlan <= 2
    gSelectedPlan = selectedPlan
    SetGadgetState(#GadgetPlanList, gSelectedPlan)
    If gSelectedPlan <> oldSelectedPlan
      RefreshPlanEditor()
    EndIf
  Else
    SetGadgetState(#GadgetPlanList, -1)
  EndIf
EndProcedure

Procedure RefreshBatterySaverSummary()
  Protected text$
  Protected normalName$ = gSettings\NormalPlanName
  If IsGadget(#GadgetBatterySaverSummary) = #False
    ProcedureReturn
  EndIf
  If normalName$ = ""
    normalName$ = "Windows Balanced"
  EndIf
  If gSettings\UsePowerPilotPlans = #False
    text$ = "Use PowerPilot plans is off. Managed-plan Energy Saver and Low Battery Guard settings are saved for later, but standard Windows plans stay active."
    SetGadgetTextIfChanged(#GadgetBatterySaverSummary, text$)
    ProcedureReturn
  EndIf
  If gSettings\EnergySaverMode = #EnergySaverFollowWindows
    text$ = "Energy Saver: Follow Windows; policy copied from " + normalName$ + "." + #CRLF$
  Else
    text$ = "Energy Saver: " + EnergySaverModeName(gSettings\EnergySaverMode)
    text$ + ", " + Str(ClampInt(gSettings\EnergySaverThreshold, 0, 100)) + "%; " + EnergySaverBrightnessText() + "." + #CRLF$
  EndIf
  If gSettings\BatteryFollowWindowsLevels
    text$ + "Guard: levels follow Windows; low -> " + BatteryActionName(gSettings\BatteryLowAction) + "; reserve warning only." + #CRLF$
  Else
    text$ + "Guard: low " + Str(ClampInt(gSettings\BatteryLowWarningPercent, gSettings\BatteryCriticalPercent + 1, 100)) + "% -> " + BatteryActionName(gSettings\BatteryLowAction)
    text$ + "; reserve " + Str(ClampInt(gSettings\BatteryReservePercent, gSettings\BatteryCriticalPercent, 100)) + "% warning only." + #CRLF$
  EndIf
  If gSettings\BatteryFollowWindowsLevels
    text$ + "Critical -> " + BatteryActionName(gSettings\BatteryCriticalAction) + ". "
  Else
    text$ + "Critical " + Str(ClampInt(gSettings\BatteryCriticalPercent, 1, 99)) + "% -> " + BatteryActionName(gSettings\BatteryCriticalAction) + ". "
  EndIf
  If gSettings\RestoreNormalPlanOnExit
    text$ + "Exit restores " + normalName$ + "."
  Else
    text$ + "Exit leaves active plan."
  EndIf
  SetGadgetTextIfChanged(#GadgetBatterySaverSummary, text$)
EndProcedure

; Report a failed rename or configuration to both plan editor actions.
Procedure.i ApplyEditedPlan(index.i, guid$)
  If RunPowerCfg("/CHANGENAME " + guid$ + " " + QuoteArgument(gPlans(index)\Name) + " " + QuoteArgument(gPlans(index)\Description)) <> 0
    ProcedureReturn #False
  EndIf
  ProcedureReturn ConfigureScheme(@gPlans(index), guid$)
EndProcedure

; Save edited plan settings, creating a missing Windows plan if necessary.
Procedure SavePlanEditor()
  Protected guid$
  Protected baseGuid$
  Protected baseName$
  ReadPlanEditor()
  SaveSettings()
  guid$ = GetSchemeGuidByName(gPlans(gSelectedPlan)\Name)
  If guid$ <> ""
    If ApplyEditedPlan(gSelectedPlan, guid$)
      LogAction(gPlans(gSelectedPlan)\Name + " saved and applied to Windows.")
    Else
      LogAction(gPlans(gSelectedPlan)\Name + " saved locally. Windows could not apply all settings.")
    EndIf
  Else
    baseGuid$ = GetActiveSchemeGuid()
    baseName$ = GetSchemeNameByGuid(baseGuid$, #True)
    If baseGuid$ = "" Or IsManagedPlanName(baseName$)
      baseGuid$ = "SCHEME_BALANCED"
    EndIf
    If EnsurePlanInstalled(gSelectedPlan, baseGuid$)
      RefreshSchemeCache()
      LogAction(gPlans(gSelectedPlan)\Name + " created, saved, and applied to Windows.")
    Else
      LogAction("Failed to create " + gPlans(gSelectedPlan)\Name + ".")
    EndIf
  EndIf
  RefreshPlanList(#True)
EndProcedure

Procedure SetDependentGadgetDisabled(gadget.i, disabled.i)
  If IsGadget(gadget)
    DisableGadget(gadget, Bool(disabled))
  EndIf
EndProcedure

; Restore one fixed plan to the current defaults and apply it if installed.
Procedure ResetSelectedPlan()
  Protected name$ = gPlans(gSelectedPlan)\Name
  Protected guid$
  LoadDefaultPlan(gSelectedPlan)
  SaveSettings()
  RefreshPlanEditor()
  guid$ = GetSchemeGuidByName(name$)
  If guid$ <> ""
    If ApplyEditedPlan(gSelectedPlan, guid$)
      LogAction(name$ + " reset to defaults and applied to Windows.")
    Else
      LogAction(name$ + " reset locally. Windows could not apply all defaults.")
    EndIf
  Else
    LogAction(name$ + " reset to defaults.")
  EndIf
  RefreshPlanList(#True)
EndProcedure

Procedure UpdateDependentSettingControls()
  Protected usePowerPilotPlans.i = gSettings\UsePowerPilotPlans
  Protected energySaverMode.i = gSettings\EnergySaverMode
  Protected energySaverBrightnessEnabled.i = gSettings\EnergySaverBrightnessEnabled
  Protected batteryFollowWindowsLevels.i = gSettings\BatteryFollowWindowsLevels
  Protected batteryLogEnabled.i = gSettings\BatteryLogEnabled
  Protected batteryLimiterEnabled.i = gSettings\BatteryLimiterEnabled
  Protected planSettingsDisabled.i
  Protected energySaverDisabled.i
  Protected energyThresholdDisabled.i
  Protected energyBrightnessCheckDisabled.i
  Protected energyBrightnessDisabled.i
  Protected lowBatteryGuardDisabled.i
  Protected batteryLevelsDisabled.i
  Protected batteryLogIntervalDisabled.i
  Protected batteryLimiterTargetDisabled.i
  Protected batteryCompareActive.i

  If IsGadget(#GadgetUsePowerPilotPlans)
    usePowerPilotPlans = GetGadgetState(#GadgetUsePowerPilotPlans)
  EndIf
  If IsGadget(#GadgetEnergySaverMode)
    energySaverMode = GetGadgetState(#GadgetEnergySaverMode)
  EndIf
  If IsGadget(#GadgetEnergySaverBrightnessEnabled)
    energySaverBrightnessEnabled = GetGadgetState(#GadgetEnergySaverBrightnessEnabled)
  EndIf
  If IsGadget(#GadgetBatteryFollowWindowsLevels)
    batteryFollowWindowsLevels = GetGadgetState(#GadgetBatteryFollowWindowsLevels)
  EndIf
  If IsGadget(#GadgetBatteryLogEnabled)
    batteryLogEnabled = GetGadgetState(#GadgetBatteryLogEnabled)
  EndIf
  If IsGadget(#GadgetBatteryLimiterEnabled)
    batteryLimiterEnabled = GetGadgetState(#GadgetBatteryLimiterEnabled)
  EndIf

  planSettingsDisabled = Bool(usePowerPilotPlans = #False Or gPlanFollowBusy)
  energySaverDisabled = planSettingsDisabled
  energyThresholdDisabled = Bool(energySaverDisabled Or energySaverMode <> #EnergySaverAutomaticThreshold)
  energyBrightnessCheckDisabled = Bool(energySaverDisabled Or energySaverMode = #EnergySaverFollowWindows)
  energyBrightnessDisabled = Bool(energyBrightnessCheckDisabled Or energySaverBrightnessEnabled = #False)
  lowBatteryGuardDisabled = planSettingsDisabled
  batteryLevelsDisabled = Bool(lowBatteryGuardDisabled Or batteryFollowWindowsLevels)
  batteryLogIntervalDisabled = Bool(batteryLogEnabled = #False)
  batteryLimiterTargetDisabled = Bool(batteryLimiterEnabled = #False)
  batteryCompareActive = Bool(gBatteryTestWorkflow$ = "Plan comparison" And gBatteryCompareStage <> #BatteryCompareInactive And gBatteryCompareStage <> #BatteryCompareComplete)

  If IsGadget(#GadgetUsePowerPilotPlans)
    DisableGadget(#GadgetUsePowerPilotPlans, Bool(gPlanFollowBusy Or batteryCompareActive))
  EndIf

  SetDependentGadgetDisabled(gFrameManagedPlans, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanListHeaderPlan, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanListHeaderInstalled, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanListHeaderPurpose, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanList, planSettingsDisabled)
  SetDependentGadgetDisabled(gFramePlanSettings, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanLabelNote, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanSummary, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanHeaderAc, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanHeaderDc, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanLabelEnergy, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanAcEpp, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanDcEpp, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanLabelBoost, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanAcBoost, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanDcBoost, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanLabelMaxCpu, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanAcState, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanDcState, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanLabelFreq, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanAcFreq, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanDcFreq, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanLabelCooling, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanHeaderCoolingAc, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanHeaderCoolingDc, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanAcCooling, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanDcCooling, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanSave, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetPlanReset, planSettingsDisabled)

  SetDependentGadgetDisabled(gFrameEnergySaver, energySaverDisabled)
  SetDependentGadgetDisabled(#GadgetEnergySaverSectionLabel, energySaverDisabled)
  SetDependentGadgetDisabled(#GadgetEnergySaverModeLabel, energySaverDisabled)
  SetDependentGadgetDisabled(#GadgetEnergySaverMode, energySaverDisabled)
  SetDependentGadgetDisabled(#GadgetEnergySaverThresholdLabel, energyThresholdDisabled)
  SetDependentGadgetDisabled(#GadgetEnergySaverThreshold, energyThresholdDisabled)
  SetDependentGadgetDisabled(#GadgetEnergySaverThresholdPercent, energyThresholdDisabled)
  SetDependentGadgetDisabled(#GadgetEnergySaverBrightnessEnabled, energyBrightnessCheckDisabled)
  SetDependentGadgetDisabled(#GadgetEnergySaverBrightness, energyBrightnessDisabled)
  SetDependentGadgetDisabled(#GadgetEnergySaverBrightnessPercent, energyBrightnessDisabled)

  SetDependentGadgetDisabled(gFrameLowBatteryGuard, lowBatteryGuardDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryGuardSectionLabel, lowBatteryGuardDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryFollowWindowsLevels, lowBatteryGuardDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryLowWarningLabel, batteryLevelsDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryLowWarningPercent, batteryLevelsDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryLowWarningPercentLabel, batteryLevelsDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryCriticalLabel, batteryLevelsDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryCriticalPercent, batteryLevelsDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryCriticalPercentLabel, batteryLevelsDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryReserveLabel, batteryLevelsDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryReservePercent, batteryLevelsDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryReservePercentLabel, batteryLevelsDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryLowActionLabel, lowBatteryGuardDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryLowAction, lowBatteryGuardDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryCriticalActionLabel, lowBatteryGuardDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryCriticalAction, lowBatteryGuardDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryReserveActionNote, lowBatteryGuardDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryReserveHelper, lowBatteryGuardDisabled)
  SetDependentGadgetDisabled(#GadgetBatterySaverSummary, lowBatteryGuardDisabled)

  SetDependentGadgetDisabled(#GadgetRestoreNormalPlanOnExit, planSettingsDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryLogEveryLabel, batteryLogIntervalDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryLogMinutes, batteryLogIntervalDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryLogEveryUnit, batteryLogIntervalDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryLimiterMaxPercent, batteryLimiterTargetDisabled)
  SetDependentGadgetDisabled(#GadgetBatteryLimiterPercentLabel, batteryLimiterTargetDisabled)

  DrawThemeFrames()
EndProcedure

Procedure LayoutCheckboxSpinner(checkboxGadget.i, spinnerGadget.i)
  Protected checkboxX.i
  Protected checkboxY.i
  Protected checkboxH.i
  Protected spinnerDiameter.i
  Protected minDiameter.i
  Protected spinnerX.i
  Protected spinnerY.i
  If IsGadget(checkboxGadget) = #False Or IsGadget(spinnerGadget) = #False
    ProcedureReturn
  EndIf
  checkboxX = GadgetX(checkboxGadget)
  checkboxY = GadgetY(checkboxGadget)
  checkboxH = GadgetHeight(checkboxGadget)
  If checkboxH <= 0
    checkboxH = UiScaledCoord(22, gUiScale)
  EndIf
  spinnerDiameter = UiScaledCoord(11, gUiScale)
  minDiameter = UiScaledCoord(7, gUiScale)
  If minDiameter < 6
    minDiameter = 6
  EndIf
  If spinnerDiameter < minDiameter
    spinnerDiameter = minDiameter
  EndIf
  If spinnerDiameter > checkboxH
    spinnerDiameter = checkboxH
  EndIf
  ; Center the half-size spinner on the native checkbox glyph. The previous
  ; full-height slot math placed the spinner's left edge on that visual center.
  spinnerX = checkboxX + ((checkboxH - spinnerDiameter) / 2) - (spinnerDiameter / 2)
  If spinnerX < checkboxX
    spinnerX = checkboxX
  EndIf
  spinnerY = checkboxY + ((checkboxH - spinnerDiameter) / 2)
  ResizeGadget(spinnerGadget, spinnerX, spinnerY, spinnerDiameter, spinnerDiameter)
EndProcedure

Procedure DrawSpinnerCanvas(spinnerGadget.i, spinnerIndex.i, backgroundColor.i = -1)
  Protected width.i
  Protected height.i
  Protected centerX.i
  Protected centerY.i
  Protected minDim.i
  Protected radius.i
  Protected dotRadius.i
  Protected i.i
  Protected phase.i
  Protected x.i
  Protected y.i
  Protected inset.i
  Protected bg.i
  Protected accent.i = gThemeAccentColor
  Protected factor.d
  Protected angle.d
  Protected color.i
  If IsGadget(spinnerGadget) = #False
    ProcedureReturn
  EndIf
  If backgroundColor >= 0
    bg = backgroundColor
  Else
    bg = gThemeBackColor
  EndIf
  If StartDrawing(CanvasOutput(spinnerGadget))
    width = OutputWidth()
    height = OutputHeight()
    minDim = width
    If height < minDim : minDim = height : EndIf
    centerX = width / 2
    centerY = height / 2
    inset = UiScaledCoord(5, gUiScale)
    If inset < 4 : inset = 4 : EndIf
    If inset > (minDim / 3) : inset = minDim / 3 : EndIf
    radius = (minDim / 2) - inset
    If radius < 2 : radius = 2 : EndIf
    dotRadius = minDim / 12
    If dotRadius < 1 : dotRadius = 1 : EndIf
    Box(0, 0, width, height, bg)
    DrawingMode(#PB_2DDrawing_Default)
    For i = 0 To 7
      phase = (i - (spinnerIndex % 8) + 8) % 8
      factor = 1.0 - (phase * 0.09)
      If factor < 0.28 : factor = 0.28 : EndIf
      color = RGB(Red(bg) + ((Red(accent) - Red(bg)) * factor), Green(bg) + ((Green(accent) - Green(bg)) * factor), Blue(bg) + ((Blue(accent) - Blue(bg)) * factor))
      angle = (i * 2.0 * #PI / 8.0) - (#PI / 2.0)
      x = centerX + (Cos(angle) * radius)
      y = centerY + (Sin(angle) * radius)
      Circle(x, y, dotRadius, color)
    Next
    StopDrawing()
  EndIf
EndProcedure

Procedure LayoutProcessHandlingSpinner()
  Protected spinnerDiameter.i
  Protected spinnerX.i
  Protected spinnerY.i
  If IsGadget(#GadgetProcessHandlingSpinner) = #False Or IsGadget(#GadgetProcessHandlingList) = #False
    ProcedureReturn
  EndIf
  spinnerDiameter = UiScaleInt(28)
  If spinnerDiameter < 20
    spinnerDiameter = 20
  EndIf
  spinnerX = GadgetX(#GadgetProcessHandlingList) + ((GadgetWidth(#GadgetProcessHandlingList) - spinnerDiameter) / 2)
  spinnerY = GadgetY(#GadgetProcessHandlingList) + ((GadgetHeight(#GadgetProcessHandlingList) - spinnerDiameter) / 2)
  ResizeGadget(#GadgetProcessHandlingSpinner, spinnerX, spinnerY, spinnerDiameter, spinnerDiameter)
EndProcedure

Procedure ProcessHandlingSpinnerPulse()
  If gProcessHandlingScanning = #False Or IsGadget(#GadgetProcessHandlingSpinner) = #False
    ProcedureReturn
  EndIf
  gProcessHandlingSpinnerIndex + 1
  LayoutProcessHandlingSpinner()
  DrawSpinnerCanvas(#GadgetProcessHandlingSpinner, gProcessHandlingSpinnerIndex, gThemeFieldBackColor)
  RedrawWindow_(GadgetID(#GadgetProcessHandlingSpinner), 0, 0, #RDW_INVALIDATE | #RDW_UPDATENOW)
EndProcedure

Procedure SetProcessHandlingSpinner(active.i)
  If IsGadget(#GadgetProcessHandlingSpinner) = #False
    ProcedureReturn
  EndIf
  If active
    gProcessHandlingSpinnerIndex = -1
    LayoutProcessHandlingSpinner()
    HideGadget(#GadgetProcessHandlingSpinner, #False)
    ProcessHandlingSpinnerPulse()
    If IsWindow(#WindowProcessHandling)
      RemoveWindowTimer(#WindowProcessHandling, #TimerProcessScanSpinner)
      AddWindowTimer(#WindowProcessHandling, #TimerProcessScanSpinner, #ProcessHandlingSpinnerMs)
    EndIf
  Else
    If IsWindow(#WindowProcessHandling)
      RemoveWindowTimer(#WindowProcessHandling, #TimerProcessScanSpinner)
    EndIf
    HideGadget(#GadgetProcessHandlingSpinner, #True)
  EndIf
EndProcedure

Procedure LayoutPlanFollowSpinner()
  LayoutCheckboxSpinner(#GadgetUsePowerPilotPlans, #GadgetPlanFollowBusy)
EndProcedure

Procedure DrawPlanFollowSpinner()
  LayoutPlanFollowSpinner()
  DrawSpinnerCanvas(#GadgetPlanFollowBusy, gPlanFollowSpinnerIndex)
EndProcedure

Procedure PlanFollowBusyPulse(text$ = "")
  If gPlanFollowBusy = #False Or IsGadget(#GadgetPlanFollowBusy) = #False
    ProcedureReturn
  EndIf
  gPlanFollowSpinnerIndex + 1
  DrawPlanFollowSpinner()
  RedrawWindow_(GadgetID(#GadgetPlanFollowBusy), 0, 0, #RDW_INVALIDATE | #RDW_UPDATENOW)
EndProcedure

Procedure SetPlanFollowBusy(active.i, text$ = "Working")
  gPlanFollowBusy = Bool(active)
  If IsGadget(#GadgetUsePowerPilotPlans)
    DisableGadget(#GadgetUsePowerPilotPlans, Bool(gPlanFollowBusy Or (gBatteryTestWorkflow$ = "Plan comparison" And gBatteryCompareStage <> #BatteryCompareInactive And gBatteryCompareStage <> #BatteryCompareComplete)))
  EndIf
  If gPlanFollowBusy
    gPlanFollowSpinnerIndex = -1
    LayoutPlanFollowSpinner()
    HideGadget(#GadgetPlanFollowBusy, #False)
    PlanFollowBusyPulse(text$)
    If IsWindow(#WindowMain)
      RemoveWindowTimer(#WindowMain, #TimerPlanFollowPoll)
      AddWindowTimer(#WindowMain, #TimerPlanFollowPoll, #PlanFollowPollMs)
    EndIf
  ElseIf IsGadget(#GadgetPlanFollowBusy)
    If IsWindow(#WindowMain)
      RemoveWindowTimer(#WindowMain, #TimerPlanFollowPoll)
    EndIf
    HideGadget(#GadgetPlanFollowBusy, #True)
    If IsGadget(#GadgetUsePowerPilotPlans)
      RedrawWindow_(GadgetID(#GadgetUsePowerPilotPlans), 0, 0, #RDW_INVALIDATE | #RDW_UPDATENOW)
    EndIf
  EndIf
EndProcedure

Procedure DrainPlanFollowWorkerOutput()
  If gPlanFollowWorker
    While AvailableProgramOutput(gPlanFollowWorker)
      ReadProgramString(gPlanFollowWorker)
    Wend
  EndIf
EndProcedure

Procedure FinishPlanFollowWorker(exitCode.i)
  If gPlanFollowWorker
    CloseProgram(gPlanFollowWorker)
    gPlanFollowWorker = 0
  EndIf
  SetPlanFollowBusy(#False)
  If exitCode = 0
    If gPlanFollowWorkerRequestedUse
      LogAction("PowerPilot plan follow enabled.")
    Else
      LogAction("Following standard Windows plans.")
    EndIf
  ElseIf exitCode = -2
    LogAction("Plan follow update timed out.")
  Else
    LogAction("Plan follow update failed.")
  EndIf
  If gBatteryCompareRestoreBrightnessAfterPlanWorker
    RestoreBatteryCompareHeldBrightness()
    gBatteryCompareRestoreBrightnessAfterPlanWorker = #False
    gBatteryCompareHeldBrightness = -1
  EndIf
  UpdateDependentSettingControls()
  RefreshPlanList(#True)
  RefreshDisplay(#True)
EndProcedure

Procedure.i StartPlanFollowWorker(requestedUsePowerPilotPlans.i)
  If gPlanFollowWorker
    ProcedureReturn #False
  EndIf
  gPlanFollowWorker = RunProgram(ProgramFilename(), "/apply-plan-follow", GetPathPart(ProgramFilename()), #PB_Program_Open | #PB_Program_Read | #PB_Program_Hide)
  If gPlanFollowWorker = 0
    ProcedureReturn #False
  EndIf
  gPlanFollowWorkerRequestedUse = Bool(requestedUsePowerPilotPlans)
  gPlanFollowWorkerStartTick = ElapsedMilliseconds()
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerPlanFollowPoll)
    AddWindowTimer(#WindowMain, #TimerPlanFollowPoll, #PlanFollowPollMs)
  EndIf
  ProcedureReturn #True
EndProcedure

Procedure PollPlanFollowWorker()
  Protected exitCode.i
  If gPlanFollowBusy
    PlanFollowBusyPulse()
  EndIf
  If gPlanFollowWorker = 0
    ProcedureReturn
  EndIf
  DrainPlanFollowWorkerOutput()
  If ProgramRunning(gPlanFollowWorker) = #False
    exitCode = ProgramExitCode(gPlanFollowWorker)
    FinishPlanFollowWorker(exitCode)
  ElseIf gPlanFollowWorkerStartTick > 0 And ElapsedMilliseconds() - gPlanFollowWorkerStartTick >= #PlanFollowWorkerTimeoutMs
    KillProgram(gPlanFollowWorker)
    FinishPlanFollowWorker(-2)
  EndIf
EndProcedure

; Push loaded settings into the tab controls. Most gadgets are created before
; this runs, but several checks stay defensive because installer command-line
; modes reuse settings code without ever opening the window.
Procedure ApplySettingsToGui()
  SetGadgetState(#GadgetAutoStart, Bool(gSettings\AutoStartWithApp))
  If IsGadget(#GadgetUsePowerPilotPlans) : SetGadgetState(#GadgetUsePowerPilotPlans, Bool(gSettings\UsePowerPilotPlans)) : EndIf
  SetGadgetState(#GadgetKeepSettings, Bool(gSettings\KeepSettingsOnReinstall))
  RefreshBlankScreenControls()
  SetGadgetState(#GadgetThrottleMaintenance, Bool(gSettings\ThrottleMaintenance))
  SetGadgetState(#GadgetDeepIdleSaver, Bool(gSettings\DeepIdleSaver))
  If IsGadget(#GadgetEnergySaverMode) : SetGadgetState(#GadgetEnergySaverMode, ClampInt(gSettings\EnergySaverMode, #EnergySaverFollowWindows, #EnergySaverPowerPilotControlled)) : EndIf
  If IsGadget(#GadgetEnergySaverThreshold) : SetGadgetState(#GadgetEnergySaverThreshold, ClampInt(gSettings\EnergySaverThreshold, 0, 100)) : EndIf
  If IsGadget(#GadgetEnergySaverBrightnessEnabled) : SetGadgetState(#GadgetEnergySaverBrightnessEnabled, Bool(gSettings\EnergySaverBrightnessEnabled)) : EndIf
  If IsGadget(#GadgetEnergySaverBrightness) : SetGadgetState(#GadgetEnergySaverBrightness, ClampInt(gSettings\EnergySaverBrightness, 0, 100)) : EndIf
  If IsGadget(#GadgetBatteryFollowWindowsLevels) : SetGadgetState(#GadgetBatteryFollowWindowsLevels, Bool(gSettings\BatteryFollowWindowsLevels)) : EndIf
  If IsGadget(#GadgetBatteryLowWarningPercent) : SetGadgetState(#GadgetBatteryLowWarningPercent, ClampInt(gSettings\BatteryLowWarningPercent, gSettings\BatteryCriticalPercent + 1, 100)) : EndIf
  If IsGadget(#GadgetBatteryReservePercent) : SetGadgetState(#GadgetBatteryReservePercent, ClampInt(gSettings\BatteryReservePercent, gSettings\BatteryCriticalPercent, 100)) : EndIf
  If IsGadget(#GadgetBatteryLowAction) : SetGadgetState(#GadgetBatteryLowAction, BatteryActionComboState(gSettings\BatteryLowAction)) : EndIf
  If IsGadget(#GadgetBatteryCriticalPercent) : SetGadgetState(#GadgetBatteryCriticalPercent, ClampInt(gSettings\BatteryCriticalPercent, 1, 99)) : EndIf
  If IsGadget(#GadgetBatteryCriticalAction) : SetGadgetState(#GadgetBatteryCriticalAction, BatteryActionComboState(gSettings\BatteryCriticalAction)) : EndIf
  If IsGadget(#GadgetRestoreNormalPlanOnExit) : SetGadgetState(#GadgetRestoreNormalPlanOnExit, Bool(gSettings\RestoreNormalPlanOnExit)) : EndIf
  SetGadgetState(#GadgetShowToolTips, Bool(gSettings\ShowToolTips))
  If IsGadget(#GadgetBatteryLogEnabled) : SetGadgetState(#GadgetBatteryLogEnabled, Bool(gSettings\BatteryLogEnabled)) : EndIf
  If IsGadget(#GadgetBatteryLogMinutes) : SetGadgetState(#GadgetBatteryLogMinutes, ClampInt(gSettings\BatteryLogIntervalMinutes, 1, 1440)) : EndIf
  If IsGadget(#GadgetBatteryRefreshSeconds) : SetGadgetState(#GadgetBatteryRefreshSeconds, ClampInt(gSettings\BatteryRefreshSeconds, 5, 3600)) : EndIf
  If IsGadget(#GadgetBatteryMinPercent) : SetGadgetState(#GadgetBatteryMinPercent, ClampInt(gSettings\BatteryMinPercent, 0, 99)) : EndIf
  If IsGadget(#GadgetBatteryMaxPercent) : SetGadgetState(#GadgetBatteryMaxPercent, ClampInt(gSettings\BatteryMaxPercent, gSettings\BatteryMinPercent + 1, 100)) : EndIf
  If IsGadget(#GadgetBatteryLimiterEnabled) : SetGadgetState(#GadgetBatteryLimiterEnabled, Bool(gSettings\BatteryLimiterEnabled)) : EndIf
  If IsGadget(#GadgetBatteryLimiterMaxPercent) : SetGadgetState(#GadgetBatteryLimiterMaxPercent, ClampInt(gSettings\BatteryLimiterMaxPercent, gSettings\BatteryMinPercent + 1, 100)) : EndIf
  If IsGadget(#GadgetBatterySmoothingMinutes) : SetGadgetState(#GadgetBatterySmoothingMinutes, ClampInt(gSettings\BatterySmoothingMinutes, 5, 240)) : EndIf
  If IsGadget(#GadgetBatteryStartupDrain) : SetGadgetState(#GadgetBatteryStartupDrain, ClampInt(gSettings\BatteryStartupDrainPctPerHour, 1, 100)) : EndIf
  If IsGadget(#GadgetPowerPilotAverageMinutes) : SetGadgetState(#GadgetPowerPilotAverageMinutes, ClampInt(gSettings\PowerPilotUseAverageMinutes, #PowerPilotUseAverageMinMinutes, #PowerPilotUseAverageMaxMinutes)) : EndIf
  If IsGadget(#GadgetBatteryLoadMinutes) : SetGadgetState(#GadgetBatteryLoadMinutes, ClampInt(gSettings\BatteryCalibrationDrainMinutes, 15, 720)) : EndIf
  If IsGadget(#GadgetBatteryCompareIdleMinutes) : SetGadgetState(#GadgetBatteryCompareIdleMinutes, ClampInt(gSettings\BatteryCompareIdleMinutes, #BatteryCompareMinIdleMinutes, #BatteryCompareMaxIdleMinutes)) : EndIf
  If IsGadget(#GadgetBatteryCompareMeasureMinutes) : SetGadgetState(#GadgetBatteryCompareMeasureMinutes, ClampInt(gSettings\BatteryCompareMeasureMinutes, #BatteryCompareMinMeasureMinutes, #BatteryCompareMaxMeasureMinutes)) : EndIf
  If IsGadget(#GadgetBatteryGraphHours) : SetGadgetState(#GadgetBatteryGraphHours, BatteryGraphHoursIndex(gSettings\BatteryGraphHours)) : EndIf
  If IsGadget(#GadgetBatteryGraphShowMarkers) : SetGadgetState(#GadgetBatteryGraphShowMarkers, Bool(gSettings\BatteryGraphShowMarkers)) : EndIf
  If IsGadget(gFrameBatteryGraph) : SetThemeFrameTitle(gFrameBatteryGraph, BatteryGraphWindowTitle()) : EndIf
  If IsGadget(#GadgetLogShowAverage) : SetGadgetState(#GadgetLogShowAverage, Bool(gSettings\BatteryLogShowAverage)) : EndIf
  If IsGadget(#GadgetLogShowInstant) : SetGadgetState(#GadgetLogShowInstant, Bool(gSettings\BatteryLogShowInstant)) : EndIf
  If IsGadget(#GadgetLogShowWindows) : SetGadgetState(#GadgetLogShowWindows, Bool(gSettings\BatteryLogShowWindows)) : EndIf
  If IsGadget(#GadgetLogShowConnected) : SetGadgetState(#GadgetLogShowConnected, Bool(gSettings\BatteryLogShowConnected)) : EndIf
  If IsGadget(#GadgetLogShowPower) : SetGadgetState(#GadgetLogShowPower, Bool(gSettings\BatteryLogShowPower)) : EndIf
  If IsGadget(#GadgetLogShowScreen) : SetGadgetState(#GadgetLogShowScreen, Bool(gSettings\BatteryLogShowScreen)) : EndIf
  If IsGadget(#GadgetLogShowBrightness) : SetGadgetState(#GadgetLogShowBrightness, Bool(gSettings\BatteryLogShowBrightness)) : EndIf
  If IsGadget(#GadgetLogShowEvents) : SetGadgetState(#GadgetLogShowEvents, Bool(gSettings\BatteryLogShowEvents)) : EndIf
  ApplyBatteryLogColumnWidths()
  If IsGadget(#GadgetThemeMode) : SetGadgetState(#GadgetThemeMode, ClampInt(gSettings\ThemeMode, #ThemeModeWindows, #ThemeModeDark)) : EndIf
  UpdateDependentSettingControls()
  RefreshBatterySaverSummary()
  If Not gThemeInitialized Or gThemeDarkActive <> ThemeUsesDarkMode()
    ApplyAppTheme(#False)
  EndIf
  ApplyToolTips()
EndProcedure

Procedure.i PowerPilotUseAverageMinutesFromGui(updateGui.i = #True)
  Protected minutes.i = ClampInt(gSettings\PowerPilotUseAverageMinutes, #PowerPilotUseAverageMinMinutes, #PowerPilotUseAverageMaxMinutes)
  Protected text$
  If IsGadget(#GadgetPowerPilotAverageMinutes)
    text$ = Trim(GetGadgetText(#GadgetPowerPilotAverageMinutes))
    If text$ <> ""
      minutes = Val(text$)
    Else
      minutes = GetGadgetState(#GadgetPowerPilotAverageMinutes)
    EndIf
  EndIf
  minutes = ClampInt(minutes, #PowerPilotUseAverageMinMinutes, #PowerPilotUseAverageMaxMinutes)
  gSettings\PowerPilotUseAverageMinutes = minutes
  If updateGui And IsGadget(#GadgetPowerPilotAverageMinutes)
    SetGadgetState(#GadgetPowerPilotAverageMinutes, minutes)
  EndIf
  ProcedureReturn minutes
EndProcedure

Procedure.i BatteryCalibrationTargetMinutesFromGui(updateGui.i = #True)
  Protected minutes.i = ClampInt(gSettings\BatteryCalibrationDrainMinutes, 15, 720)
  Protected text$
  If IsGadget(#GadgetBatteryLoadMinutes)
    text$ = Trim(GetGadgetText(#GadgetBatteryLoadMinutes))
    If text$ <> ""
      minutes = Val(text$)
    Else
      minutes = GetGadgetState(#GadgetBatteryLoadMinutes)
    EndIf
  EndIf
  minutes = ClampInt(minutes, 15, 720)
  gSettings\BatteryCalibrationDrainMinutes = minutes
  If updateGui And IsGadget(#GadgetBatteryLoadMinutes)
    SetGadgetState(#GadgetBatteryLoadMinutes, minutes)
  EndIf
  ProcedureReturn minutes
EndProcedure

Procedure.i BatteryCompareIdleMinutesFromGui(updateGui.i = #True)
  Protected minutes.i = ClampInt(gSettings\BatteryCompareIdleMinutes, #BatteryCompareMinIdleMinutes, #BatteryCompareMaxIdleMinutes)
  Protected text$
  If IsGadget(#GadgetBatteryCompareIdleMinutes)
    text$ = Trim(GetGadgetText(#GadgetBatteryCompareIdleMinutes))
    If text$ <> ""
      minutes = Val(text$)
    Else
      minutes = GetGadgetState(#GadgetBatteryCompareIdleMinutes)
    EndIf
  EndIf
  minutes = ClampInt(minutes, #BatteryCompareMinIdleMinutes, #BatteryCompareMaxIdleMinutes)
  gSettings\BatteryCompareIdleMinutes = minutes
  If updateGui And IsGadget(#GadgetBatteryCompareIdleMinutes)
    SetGadgetState(#GadgetBatteryCompareIdleMinutes, minutes)
  EndIf
  ProcedureReturn minutes
EndProcedure

Procedure.i BatteryCompareMeasureMinutesFromGui(updateGui.i = #True)
  Protected minutes.i = ClampInt(gSettings\BatteryCompareMeasureMinutes, #BatteryCompareMinMeasureMinutes, #BatteryCompareMaxMeasureMinutes)
  Protected text$
  If IsGadget(#GadgetBatteryCompareMeasureMinutes)
    text$ = Trim(GetGadgetText(#GadgetBatteryCompareMeasureMinutes))
    If text$ <> ""
      minutes = Val(text$)
    Else
      minutes = GetGadgetState(#GadgetBatteryCompareMeasureMinutes)
    EndIf
  EndIf
  minutes = ClampInt(minutes, #BatteryCompareMinMeasureMinutes, #BatteryCompareMaxMeasureMinutes)
  gSettings\BatteryCompareMeasureMinutes = minutes
  If updateGui And IsGadget(#GadgetBatteryCompareMeasureMinutes)
    SetGadgetState(#GadgetBatteryCompareMeasureMinutes, minutes)
  EndIf
  ProcedureReturn minutes
EndProcedure

Procedure.i BatteryCompareIdleSeconds()
  ProcedureReturn BatteryCompareIdleMinutesFromGui(#False) * 60
EndProcedure

Procedure.i BatteryCompareMeasureSeconds()
  ProcedureReturn BatteryCompareMeasureMinutesFromGui(#False) * 60
EndProcedure

Procedure.i BatteryCompareTotalMinutes()
  ProcedureReturn (BatteryCompareIdleMinutesFromGui(#False) + BatteryCompareMeasureMinutesFromGui(#False)) * 2
EndProcedure

Procedure SaveBatteryCompareTimingFromGui()
  If gBatteryTestActive
    ApplySettingsToGui()
    ProcedureReturn
  EndIf
  BatteryCompareIdleMinutesFromGui(#True)
  BatteryCompareMeasureMinutesFromGui(#True)
  SaveSettings()
  ApplyToolTips()
  RefreshBatteryTestDisplay()
EndProcedure

Procedure ApplyBatteryCalibrationTargetMinutes(updateActive.i = #True)
  Protected minutes.i = BatteryCalibrationTargetMinutesFromGui(#True)
  SaveSettings()
  If updateActive And gBatteryAutoDrainActive
    gBatteryAutoDrainMinutes = minutes
    gBatteryAutoDrainEndTime = Date() + (minutes * 60)
    gBatteryAutoDrainLastAdjust = 0
    gBatteryAutoDrainIntegral = 0.0
    gBatteryAutoDrainFilteredW = 0.0
    gBatteryAutoDrainReason$ = "Target updated"
    WriteBatteryTestRow("auto drain target updated " + Str(minutes) + " min, end " + FormatDate("%hh:%ii", gBatteryAutoDrainEndTime), #True)
    UpdateAutoDrainTarget(#True)
  Else
    RefreshBatteryCpuLoadDisplay()
  EndIf
EndProcedure

; Column and marker checkboxes only affect the log display. The log tab
; checks the marker filter on entry, so no new battery sample is necessary.
Procedure SaveLogDisplaySettingsFromGui()
  If IsGadget(#GadgetLogShowAverage) : gSettings\BatteryLogShowAverage = GetGadgetState(#GadgetLogShowAverage) : EndIf
  If IsGadget(#GadgetLogShowInstant) : gSettings\BatteryLogShowInstant = GetGadgetState(#GadgetLogShowInstant) : EndIf
  If IsGadget(#GadgetLogShowWindows) : gSettings\BatteryLogShowWindows = GetGadgetState(#GadgetLogShowWindows) : EndIf
  If IsGadget(#GadgetLogShowConnected) : gSettings\BatteryLogShowConnected = GetGadgetState(#GadgetLogShowConnected) : EndIf
  If IsGadget(#GadgetLogShowPower) : gSettings\BatteryLogShowPower = GetGadgetState(#GadgetLogShowPower) : EndIf
  If IsGadget(#GadgetLogShowScreen) : gSettings\BatteryLogShowScreen = GetGadgetState(#GadgetLogShowScreen) : EndIf
  If IsGadget(#GadgetLogShowBrightness) : gSettings\BatteryLogShowBrightness = GetGadgetState(#GadgetLogShowBrightness) : EndIf
  If IsGadget(#GadgetLogShowEvents) : gSettings\BatteryLogShowEvents = GetGadgetState(#GadgetLogShowEvents) : EndIf
  SaveSettings()
  ApplyBatteryLogColumnWidths()
EndProcedure

; Read and persist battery settings. Windows plan writes are delayed until all
; values are clamped so related fields stay ordered (critical < low, etc.).
Procedure SaveBatterySettingsFromGui()
  Protected oldEnergySaverMode.i = gSettings\EnergySaverMode
  Protected oldEnergySaverThreshold.i = gSettings\EnergySaverThreshold
  Protected oldEnergySaverBrightnessEnabled.i = gSettings\EnergySaverBrightnessEnabled
  Protected oldEnergySaverBrightness.i = gSettings\EnergySaverBrightness
  Protected oldBatteryFollowWindowsLevels.i = gSettings\BatteryFollowWindowsLevels
  Protected oldBatteryLowWarningPercent.i = gSettings\BatteryLowWarningPercent
  Protected oldBatteryReservePercent.i = gSettings\BatteryReservePercent
  Protected oldBatteryLowAction.i = gSettings\BatteryLowAction
  Protected oldBatteryCriticalPercent.i = gSettings\BatteryCriticalPercent
  Protected oldBatteryCriticalAction.i = gSettings\BatteryCriticalAction
  If gBatterySettingsApplyPending And IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerBatterySettingsApply)
  EndIf
  gBatterySettingsApplyPending = #False
  CaptureBatteryLogColumnWidths(#False)
  If IsGadget(#GadgetEnergySaverMode) : gSettings\EnergySaverMode = GetGadgetState(#GadgetEnergySaverMode) : EndIf
  If IsGadget(#GadgetEnergySaverThreshold) : gSettings\EnergySaverThreshold = GetGadgetState(#GadgetEnergySaverThreshold) : EndIf
  If IsGadget(#GadgetEnergySaverBrightnessEnabled) : gSettings\EnergySaverBrightnessEnabled = GetGadgetState(#GadgetEnergySaverBrightnessEnabled) : EndIf
  If IsGadget(#GadgetEnergySaverBrightness) : gSettings\EnergySaverBrightness = GetGadgetState(#GadgetEnergySaverBrightness) : EndIf
  If IsGadget(#GadgetBatteryFollowWindowsLevels) : gSettings\BatteryFollowWindowsLevels = GetGadgetState(#GadgetBatteryFollowWindowsLevels) : EndIf
  If IsGadget(#GadgetBatteryLowWarningPercent) : gSettings\BatteryLowWarningPercent = GetGadgetState(#GadgetBatteryLowWarningPercent) : EndIf
  If IsGadget(#GadgetBatteryReservePercent) : gSettings\BatteryReservePercent = GetGadgetState(#GadgetBatteryReservePercent) : EndIf
  If IsGadget(#GadgetBatteryLowAction) : gSettings\BatteryLowAction = BatteryActionFromComboState(GetGadgetState(#GadgetBatteryLowAction)) : EndIf
  If IsGadget(#GadgetBatteryCriticalPercent) : gSettings\BatteryCriticalPercent = GetGadgetState(#GadgetBatteryCriticalPercent) : EndIf
  If IsGadget(#GadgetBatteryCriticalAction) : gSettings\BatteryCriticalAction = BatteryActionFromComboState(GetGadgetState(#GadgetBatteryCriticalAction)) : EndIf
  If IsGadget(#GadgetRestoreNormalPlanOnExit) : gSettings\RestoreNormalPlanOnExit = GetGadgetState(#GadgetRestoreNormalPlanOnExit) : EndIf
  If IsGadget(#GadgetBatteryLogEnabled) : gSettings\BatteryLogEnabled = GetGadgetState(#GadgetBatteryLogEnabled) : EndIf
  If IsGadget(#GadgetBatteryLogMinutes) : gSettings\BatteryLogIntervalMinutes = GetGadgetState(#GadgetBatteryLogMinutes) : EndIf
  If IsGadget(#GadgetBatteryRefreshSeconds) : gSettings\BatteryRefreshSeconds = GetGadgetState(#GadgetBatteryRefreshSeconds) : EndIf
  If IsGadget(#GadgetBatteryMinPercent) : gSettings\BatteryMinPercent = GetGadgetState(#GadgetBatteryMinPercent) : EndIf
  If IsGadget(#GadgetBatteryMaxPercent) : gSettings\BatteryMaxPercent = GetGadgetState(#GadgetBatteryMaxPercent) : EndIf
  If IsGadget(#GadgetBatteryLimiterEnabled) : gSettings\BatteryLimiterEnabled = GetGadgetState(#GadgetBatteryLimiterEnabled) : EndIf
  If IsGadget(#GadgetBatteryLimiterMaxPercent) : gSettings\BatteryLimiterMaxPercent = GetGadgetState(#GadgetBatteryLimiterMaxPercent) : EndIf
  If IsGadget(#GadgetBatterySmoothingMinutes) : gSettings\BatterySmoothingMinutes = GetGadgetState(#GadgetBatterySmoothingMinutes) : EndIf
  If IsGadget(#GadgetBatteryStartupDrain) : gSettings\BatteryStartupDrainPctPerHour = GetGadgetState(#GadgetBatteryStartupDrain) : EndIf
  If IsGadget(#GadgetPowerPilotAverageMinutes) : gSettings\PowerPilotUseAverageMinutes = PowerPilotUseAverageMinutesFromGui(#True) : EndIf
  If IsGadget(#GadgetBatteryLoadMinutes) : gSettings\BatteryCalibrationDrainMinutes = BatteryCalibrationTargetMinutesFromGui(#True) : EndIf
  If IsGadget(#GadgetBatteryGraphHours) : gSettings\BatteryGraphHours = BatteryGraphHoursFromIndex(GetGadgetState(#GadgetBatteryGraphHours)) : EndIf
  If IsGadget(#GadgetBatteryGraphShowMarkers) : gSettings\BatteryGraphShowMarkers = GetGadgetState(#GadgetBatteryGraphShowMarkers) : EndIf
  gSettings\EnergySaverMode = ClampInt(gSettings\EnergySaverMode, #EnergySaverFollowWindows, #EnergySaverPowerPilotControlled)
  gSettings\EnergySaverThreshold = ClampInt(gSettings\EnergySaverThreshold, 0, 100)
  gSettings\EnergySaverBrightnessEnabled = Bool(gSettings\EnergySaverBrightnessEnabled)
  gSettings\EnergySaverBrightness = ClampInt(gSettings\EnergySaverBrightness, 0, 100)
  gSettings\BatteryFollowWindowsLevels = Bool(gSettings\BatteryFollowWindowsLevels)
  gSettings\BatteryCriticalPercent = ClampInt(gSettings\BatteryCriticalPercent, 1, 99)
  gSettings\BatteryLowWarningPercent = ClampInt(gSettings\BatteryLowWarningPercent, gSettings\BatteryCriticalPercent + 1, 100)
  gSettings\BatteryReservePercent = ClampInt(gSettings\BatteryReservePercent, gSettings\BatteryCriticalPercent, 100)
  gSettings\BatteryLowAction = ClampBatteryAction(gSettings\BatteryLowAction)
  gSettings\BatteryCriticalAction = ClampBatteryAction(gSettings\BatteryCriticalAction)
  gSettings\RestoreNormalPlanOnExit = Bool(gSettings\RestoreNormalPlanOnExit)
  gSettings\BatteryLogIntervalMinutes = ClampInt(gSettings\BatteryLogIntervalMinutes, 1, 1440)
  gSettings\BatteryRefreshSeconds = ClampInt(gSettings\BatteryRefreshSeconds, 5, 3600)
  gSettings\BatteryMinPercent = ClampInt(gSettings\BatteryMinPercent, 0, 99)
  gSettings\BatteryMaxPercent = ClampInt(gSettings\BatteryMaxPercent, gSettings\BatteryMinPercent + 1, 100)
  gSettings\BatteryLimiterMaxPercent = ClampInt(gSettings\BatteryLimiterMaxPercent, gSettings\BatteryMinPercent + 1, 100)
  gSettings\BatterySmoothingMinutes = ClampInt(gSettings\BatterySmoothingMinutes, 5, 240)
  gSettings\PowerPilotUseAverageMinutes = ClampInt(gSettings\PowerPilotUseAverageMinutes, #PowerPilotUseAverageMinMinutes, #PowerPilotUseAverageMaxMinutes)
  gSettings\BatteryCalibrationDrainMinutes = ClampInt(gSettings\BatteryCalibrationDrainMinutes, 15, 720)
  gSettings\BatteryGraphHours = NormalizeBatteryGraphHours(gSettings\BatteryGraphHours)
  gSettings\BatteryGraphShowMarkers = Bool(gSettings\BatteryGraphShowMarkers)
  If gSettings\BatteryStartupDrainPctPerHour <= 0.0
    gSettings\BatteryStartupDrainPctPerHour = 12.0
  EndIf
  SaveSettings()
  If gSettings\UsePowerPilotPlans
    If oldBatteryFollowWindowsLevels <> gSettings\BatteryFollowWindowsLevels Or oldBatteryLowWarningPercent <> gSettings\BatteryLowWarningPercent Or oldBatteryReservePercent <> gSettings\BatteryReservePercent Or oldBatteryLowAction <> gSettings\BatteryLowAction Or oldBatteryCriticalPercent <> gSettings\BatteryCriticalPercent Or oldBatteryCriticalAction <> gSettings\BatteryCriticalAction
      ApplyBatterySleepFloorToManagedPlans()
    EndIf
    If oldEnergySaverMode <> gSettings\EnergySaverMode Or oldEnergySaverThreshold <> gSettings\EnergySaverThreshold Or oldEnergySaverBrightnessEnabled <> gSettings\EnergySaverBrightnessEnabled Or oldEnergySaverBrightness <> gSettings\EnergySaverBrightness
      ApplyEnergySaverPolicyToManagedPlans()
    EndIf
  EndIf
  ApplySettingsToGui()
  RefreshBattery(#True)
  RefreshBatteryLogPreview()
EndProcedure

; Graph display controls are visual only, so keep their click path immediate.
Procedure SaveBatteryGraphDisplaySettingsFromGui()
  If IsGadget(#GadgetBatteryGraphHours) : gSettings\BatteryGraphHours = BatteryGraphHoursFromIndex(GetGadgetState(#GadgetBatteryGraphHours)) : EndIf
  If IsGadget(#GadgetBatteryGraphShowMarkers) : gSettings\BatteryGraphShowMarkers = GetGadgetState(#GadgetBatteryGraphShowMarkers) : EndIf
  gSettings\BatteryGraphHours = NormalizeBatteryGraphHours(gSettings\BatteryGraphHours)
  gSettings\BatteryGraphShowMarkers = Bool(gSettings\BatteryGraphShowMarkers)
  If IsGadget(gFrameBatteryGraph) : SetThemeFrameTitle(gFrameBatteryGraph, BatteryGraphWindowTitle()) : EndIf
  SaveSettings()
EndProcedure

; Spinner/checkbox changes can fire repeatedly while the user is still editing.
; Debounce them so Windows powercfg battery writes happen once after the edit.
Procedure ScheduleBatterySettingsApply()
  If IsWindow(#WindowMain) = #False
    ProcedureReturn
  EndIf
  If gBatterySettingsApplyPending
    RemoveWindowTimer(#WindowMain, #TimerBatterySettingsApply)
  EndIf
  AddWindowTimer(#WindowMain, #TimerBatterySettingsApply, #BatterySettingsApplyDelayMs)
  gBatterySettingsApplyPending = #True
EndProcedure

Procedure ApplyPendingBatterySettings()
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerBatterySettingsApply)
  EndIf
  If gBatterySettingsApplyPending
    SaveBatterySettingsFromGui()
  EndIf
  gBatterySettingsApplyPending = #False
EndProcedure

; Read current user-resized PowerPilot Log column widths from the live ListIcon.
; Hidden optional columns report width zero; keep their previous saved width so
; showing the column later restores the user's last useful size.
Procedure.i CaptureBatteryLogColumnWidths(saveIfChanged.i = #False)
  Protected column.i
  Protected width.i
  Protected changed.i
  If IsGadget(#GadgetBatteryLogPreview) = #False
    ProcedureReturn #False
  EndIf
  For column = 0 To #BatteryLogVisibleColumns - 1
    width = GetGadgetItemAttribute(#GadgetBatteryLogPreview, #PB_Ignore, #PB_ListIcon_ColumnWidth, column)
    If width > 0 And width <> BatteryLogColumnWidth(column)
      SetBatteryLogColumnWidthSetting(column, width)
      changed = #True
    EndIf
  Next
  If changed And saveIfChanged
    SaveSettings()
  EndIf
  ProcedureReturn changed
EndProcedure

; Apply saved log column widths. The checkbox settings still control whether
; optional columns are shown, but their nonzero widths are retained separately.
Procedure ApplyBatteryLogColumnWidths()
  If IsGadget(#GadgetBatteryLogPreview) = #False
    ProcedureReturn
  EndIf
  SetGadgetItemAttribute(#GadgetBatteryLogPreview, #PB_Ignore, #PB_ListIcon_ColumnWidth, BatteryLogColumnWidth(0), 0)
  SetGadgetItemAttribute(#GadgetBatteryLogPreview, #PB_Ignore, #PB_ListIcon_ColumnWidth, BatteryLogColumnWidth(1), 1)
  SetGadgetItemAttribute(#GadgetBatteryLogPreview, #PB_Ignore, #PB_ListIcon_ColumnWidth, Bool(gSettings\BatteryLogShowAverage) * BatteryLogColumnWidth(2), 2)
  SetGadgetItemAttribute(#GadgetBatteryLogPreview, #PB_Ignore, #PB_ListIcon_ColumnWidth, Bool(gSettings\BatteryLogShowInstant) * BatteryLogColumnWidth(3), 3)
  SetGadgetItemAttribute(#GadgetBatteryLogPreview, #PB_Ignore, #PB_ListIcon_ColumnWidth, Bool(gSettings\BatteryLogShowWindows) * BatteryLogColumnWidth(4), 4)
  SetGadgetItemAttribute(#GadgetBatteryLogPreview, #PB_Ignore, #PB_ListIcon_ColumnWidth, Bool(gSettings\BatteryLogShowInstant) * BatteryLogColumnWidth(5), 5)
  SetGadgetItemAttribute(#GadgetBatteryLogPreview, #PB_Ignore, #PB_ListIcon_ColumnWidth, Bool(gSettings\BatteryLogShowConnected) * BatteryLogColumnWidth(6), 6)
  SetGadgetItemAttribute(#GadgetBatteryLogPreview, #PB_Ignore, #PB_ListIcon_ColumnWidth, Bool(gSettings\BatteryLogShowPower) * BatteryLogColumnWidth(7), 7)
  SetGadgetItemAttribute(#GadgetBatteryLogPreview, #PB_Ignore, #PB_ListIcon_ColumnWidth, Bool(gSettings\BatteryLogShowScreen) * BatteryLogColumnWidth(8), 8)
  SetGadgetItemAttribute(#GadgetBatteryLogPreview, #PB_Ignore, #PB_ListIcon_ColumnWidth, Bool(gSettings\BatteryLogShowBrightness) * BatteryLogColumnWidth(9), 9)
EndProcedure

; Clear retained history and live estimate state, then immediately sample again
; so the graph/log are not left blank longer than necessary.
Procedure ResetBatteryStats()
  gBatteryLogNextPrune = 0
  gLogPreviewBytes = -1
  If FileSize(BatteryLogPath()) >= 0
    DeleteFile(BatteryLogPath())
  EndIf
  gBatteryGraphCount = 0
  gBatteryAverageBreakCount = 0
  gBatteryAppBreakCount = 0
  gBatteryEventCount = 0
  gLastBatteryLogTime = 0
  gBatteryLastSampleTime = 0
  gBatteryLastSamplePercent = 0.0
  gBatteryOnBatterySince = 0
  gBattery\EstimateMinutes = -1
  gBattery\EstimateValid = #False
  gBattery\InstantEstimateMinutes = -1
  gBattery\InstantEstimateValid = #False
  gBattery\InstantDrainPctPerHour = 0.0
  gBattery\SmoothedDrainPctPerHour = gSettings\BatteryStartupDrainPctPerHour
  gBattery\SmoothedChargePctPerHour = 0.0
  gSettings\BatteryLastDrainPctPerHour = gSettings\BatteryStartupDrainPctPerHour
  gSettings\BatteryLastChargePctPerHour = 0.0
  gSettings\BatteryChargeLearningCount = 0
  SaveSettings()
  If IsGadget(#GadgetBatteryLogPreview)
    gLogPreviewCount = 0
    gLogPageStart = 0
    gLogPageCount = 0
    Dim gLogPreviewLines.s(1023)
    SendMessage_(GadgetID(#GadgetBatteryLogPreview), #LVM_SETITEMCOUNT, 0, 0)
  EndIf
  RefreshBattery(#True)
  RefreshBatteryLogPreview()
  RefreshBatteryStatsSummary()
  LogAction("Battery stats reset.")
EndProcedure

; Format one visible log row for tab-separated clipboard copy.
Procedure.s BatteryLogPreviewRowText(row.i)
  If row >= 0 And row < gLogPageCount
    ProcedureReturn ReplaceString(FormatBatteryLogLine(gLogPreviewLines(gLogPageStart + row)), #LF$, #TAB$)
  EndIf
  ProcedureReturn ""
EndProcedure

; Copy all selected rows. If nothing is selected, copy the newest visible row.
Procedure CopyBatteryLogRow()
  Protected row.i
  Protected copied.i
  Protected text$
  If IsGadget(#GadgetBatteryLogPreview) = #False
    ProcedureReturn
  EndIf
  row = -1
  Repeat
    row = SendMessage_(GadgetID(#GadgetBatteryLogPreview), #LVM_GETNEXTITEM, row, #LVNI_SELECTED)
    If row < 0 : Break : EndIf
    If copied > 0 : text$ + #CRLF$ : EndIf
    text$ + BatteryLogPreviewRowText(row)
    copied + 1
  ForEver
  If copied = 0
    row = CountGadgetItems(#GadgetBatteryLogPreview) - 1
    If row >= 0
      text$ = BatteryLogPreviewRowText(row)
      copied = 1
    EndIf
  EndIf
  If copied = 0
    LogAction("No PowerPilot log row to copy.")
    ProcedureReturn
  EndIf
  SetClipboardText(text$)
  If copied = 1
    LogAction("PowerPilot log row copied.")
  Else
    LogAction(Str(copied) + " PowerPilot log rows copied.")
  EndIf
EndProcedure

; Copy the full retained CSV, not just visible columns.
Procedure CopyBatteryLogAll()
  Protected file.i
  Protected text$
  PruneBatteryLog()
  If FileSize(BatteryLogPath()) < 0
    LogAction("No PowerPilot log to copy.")
    ProcedureReturn
  EndIf
  file = ReadFile(#PB_Any, BatteryLogPath())
  If file
    text$ = ReadString(file, #PB_File_IgnoreEOL)
    CloseFile(file)
  EndIf
  If text$ <> ""
    SetClipboardText(text$)
    LogAction("PowerPilot CSV log copied.")
  Else
    LogAction("No PowerPilot log to copy.")
  EndIf
EndProcedure

; Simple settings backup/restore helpers for the Battery Stats tab.
Procedure ExportSettings()
  Protected target$
  SaveSettings()
  target$ = SaveFileRequester("Export PowerPilot settings", GetHomeDirectory() + "PowerPilot-settings.ini", "INI files (*.ini)|*.ini|All files (*.*)|*.*", 0)
  If target$ = ""
    ProcedureReturn
  EndIf
  If LCase(GetExtensionPart(target$)) = ""
    target$ + ".ini"
  EndIf
  If CopyFile(SettingsPath(), target$)
    LogAction("Settings exported.")
  Else
    LogAction("Settings export failed.")
  EndIf
EndProcedure

Procedure ImportSettings()
  Protected source$
  source$ = OpenFileRequester("Import PowerPilot settings", GetHomeDirectory(), "INI files (*.ini)|*.ini|All files (*.*)|*.*", 0)
  If source$ = ""
    ProcedureReturn
  EndIf
  EnsureSettingsDirectory()
  If CopyFile(source$, SettingsPath())
    LoadSettings()
    gSelectedPlan = PlanIndexByName(gSettings\LastPlan)
    If gSelectedPlan < 0 : gSelectedPlan = 1 : EndIf
    ApplySettingsToGui()
    ApplyMainWindowLayoutScale()
    RefreshPlanList(#True)
    RefreshPlanEditor()
    RefreshBatteryLogPreview()
    RefreshBatteryStatsSummary()
    RefreshActiveTimer()
    LogAction("Settings imported.")
  Else
    LogAction("Settings import failed.")
  EndIf
EndProcedure

Procedure OpenReadmeDocument()
  Protected path$ = GetPathPart(ProgramFilename()) + "README.txt"
  If FileSize(path$) < 0
    path$ = GetCurrentDirectory() + "README.txt"
  EndIf
  If FileSize(path$) < 0
    path$ = GetPathPart(ProgramFilename()) + "README.md"
  EndIf
  If FileSize(path$) < 0
    path$ = GetCurrentDirectory() + "README.md"
  EndIf
  If FileSize(path$) >= 0
    RunProgram("explorer.exe", QuoteArgument(path$), "")
    LogAction("README opened.")
  Else
    LogAction("README was not found beside PowerPilot.")
    MessageRequester(#AppName$, "README was not found beside PowerPilot.", #PB_MessageRequester_Warning)
  EndIf
EndProcedure

Procedure OpenManualDocument()
  Protected path$ = GetPathPart(ProgramFilename()) + "USER_MANUAL.txt"
  If FileSize(path$) < 0
    path$ = GetCurrentDirectory() + "USER_MANUAL.txt"
  EndIf
  If FileSize(path$) >= 0
    RunProgram("explorer.exe", QuoteArgument(path$), "")
    LogAction("User manual opened.")
  Else
    LogAction("User manual was not found beside PowerPilot.")
    MessageRequester(#AppName$, "User manual was not found beside PowerPilot.", #PB_MessageRequester_Warning)
  EndIf
EndProcedure

Procedure OpenLicenseDocument()
  Protected path$ = GetPathPart(ProgramFilename()) + "LICENSE.txt"
  If FileSize(path$) < 0
    path$ = GetCurrentDirectory() + "LICENSE.txt"
  EndIf
  If FileSize(path$) < 0
    path$ = GetPathPart(ProgramFilename()) + "LICENSE"
  EndIf
  If FileSize(path$) < 0
    path$ = GetCurrentDirectory() + "LICENSE"
  EndIf
  If FileSize(path$) >= 0
    RunProgram("explorer.exe", QuoteArgument(path$), "")
    LogAction("LICENSE opened.")
  Else
    LogAction("LICENSE was not found beside PowerPilot.")
    MessageRequester(#AppName$, "LICENSE was not found beside PowerPilot.", #PB_MessageRequester_Warning)
  EndIf
EndProcedure

; Save shared managed-plan Energy Saver settings. Overview checkboxes that can
; take a visible moment have their own spinner paths below.
Procedure SaveSettingsFromGui()
  Protected batteryGuid$
  Protected oldEnergySaverMode.i = gSettings\EnergySaverMode
  If IsGadget(#GadgetUsePowerPilotPlans)
    gSettings\UsePowerPilotPlans = GetGadgetState(#GadgetUsePowerPilotPlans)
  EndIf
  If IsGadget(#GadgetEnergySaverMode)
    gSettings\EnergySaverMode = GetGadgetState(#GadgetEnergySaverMode)
  EndIf
  gSettings\EnergySaverMode = ClampInt(gSettings\EnergySaverMode, #EnergySaverFollowWindows, #EnergySaverPowerPilotControlled)
  SaveSettings()
  batteryGuid$ = GetSchemeGuidByName(#PlanBattery$)
  If batteryGuid$ <> ""
    ConfigureScheme(@gPlans(2), batteryGuid$)
  EndIf
  If oldEnergySaverMode <> gSettings\EnergySaverMode
    ApplyEnergySaverPolicyToManagedPlans()
  EndIf
  LogAction("Settings saved.")
EndProcedure

Procedure SaveAutoStartModeFromGui()
  If IsGadget(#GadgetAutoStart) = #False
    ProcedureReturn
  EndIf
  gAutoStartRequestedEnabled = Bool(GetGadgetState(#GadgetAutoStart))
  gAutoStartApplyPending = #True
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerAutoStartStart)
    AddWindowTimer(#WindowMain, #TimerAutoStartStart, #ToolTipsStartDelayMs)
  Else
    RunQueuedAutoStartModeChange()
  EndIf
EndProcedure

Procedure RunQueuedAutoStartModeChange()
  Protected requestedEnabled.i = Bool(gAutoStartRequestedEnabled)
  Protected ok.i
  If gAutoStartApplyPending = #False
    ProcedureReturn
  EndIf
  gAutoStartApplyPending = #False
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerAutoStartStart)
  EndIf
  If IsGadget(#GadgetAutoStart)
    requestedEnabled = Bool(GetGadgetState(#GadgetAutoStart))
    gAutoStartRequestedEnabled = requestedEnabled
  EndIf
  If requestedEnabled = Bool(gSettings\AutoStartWithApp)
    ProcedureReturn
  EndIf
  gSettings\AutoStartWithApp = requestedEnabled
  SaveSettings()
  ok = SetStartupRegistry(requestedEnabled)
  If ok
    If requestedEnabled
      LogAction("Start with Windows enabled.")
    Else
      LogAction("Start with Windows disabled.")
    EndIf
  Else
    LogAction("Start with Windows update failed.")
  EndIf
  RefreshDisplay(#True)
EndProcedure

Procedure SaveKeepSettingsModeFromGui()
  If IsGadget(#GadgetKeepSettings) = #False
    ProcedureReturn
  EndIf
  gKeepSettingsRequestedEnabled = Bool(GetGadgetState(#GadgetKeepSettings))
  gKeepSettingsApplyPending = #True
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerKeepSettingsStart)
    AddWindowTimer(#WindowMain, #TimerKeepSettingsStart, #ToolTipsStartDelayMs)
  Else
    RunQueuedKeepSettingsModeChange()
  EndIf
EndProcedure

Procedure RunQueuedKeepSettingsModeChange()
  Protected requestedEnabled.i = Bool(gKeepSettingsRequestedEnabled)
  If gKeepSettingsApplyPending = #False
    ProcedureReturn
  EndIf
  gKeepSettingsApplyPending = #False
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerKeepSettingsStart)
  EndIf
  If IsGadget(#GadgetKeepSettings)
    requestedEnabled = Bool(GetGadgetState(#GadgetKeepSettings))
    gKeepSettingsRequestedEnabled = requestedEnabled
  EndIf
  If requestedEnabled = Bool(gSettings\KeepSettingsOnReinstall)
    ProcedureReturn
  EndIf
  gSettings\KeepSettingsOnReinstall = requestedEnabled
  SaveSettings()
  If requestedEnabled
    LogAction("Keep settings enabled.")
  Else
    LogAction("Keep settings disabled.")
  EndIf
EndProcedure

Procedure SaveThrottleModeFromGui()
  If IsGadget(#GadgetThrottleMaintenance) = #False
    ProcedureReturn
  EndIf
  gThrottleRequestedEnabled = Bool(GetGadgetState(#GadgetThrottleMaintenance))
  gThrottleApplyPending = #True
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerThrottleStart)
    AddWindowTimer(#WindowMain, #TimerThrottleStart, #ToolTipsStartDelayMs)
  Else
    RunQueuedThrottleModeChange()
  EndIf
EndProcedure

Procedure RunQueuedThrottleModeChange()
  Protected requestedEnabled.i = Bool(gThrottleRequestedEnabled)
  If gThrottleApplyPending = #False
    ProcedureReturn
  EndIf
  gThrottleApplyPending = #False
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerThrottleStart)
  EndIf
  If IsGadget(#GadgetThrottleMaintenance)
    requestedEnabled = Bool(GetGadgetState(#GadgetThrottleMaintenance))
    gThrottleRequestedEnabled = requestedEnabled
  EndIf
  If requestedEnabled = Bool(gSettings\ThrottleMaintenance)
    ProcedureReturn
  EndIf
  gSettings\ThrottleMaintenance = requestedEnabled
  SaveSettings()
  ApplyMaintenanceThrottling(IsEfficiencyPowerMode(GetWindowsPowerModeGuid()), #True)
  StartHighCpuBatterySaverThrottleScan(#True)
  If requestedEnabled
    LogAction("Background throttling enabled.")
  Else
    LogAction("Background throttling disabled.")
  EndIf
EndProcedure

Procedure SaveDeepIdleModeFromGui()
  If IsGadget(#GadgetDeepIdleSaver) = #False
    ProcedureReturn
  EndIf
  gDeepIdleRequestedEnabled = Bool(GetGadgetState(#GadgetDeepIdleSaver))
  gDeepIdleApplyPending = #True
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerDeepIdleStart)
    AddWindowTimer(#WindowMain, #TimerDeepIdleStart, #ToolTipsStartDelayMs)
  Else
    RunQueuedDeepIdleModeChange()
  EndIf
EndProcedure

Procedure RunQueuedDeepIdleModeChange()
  Protected requestedEnabled.i = Bool(gDeepIdleRequestedEnabled)
  If gDeepIdleApplyPending = #False
    ProcedureReturn
  EndIf
  gDeepIdleApplyPending = #False
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerDeepIdleStart)
  EndIf
  If IsGadget(#GadgetDeepIdleSaver)
    requestedEnabled = Bool(GetGadgetState(#GadgetDeepIdleSaver))
    gDeepIdleRequestedEnabled = requestedEnabled
  EndIf
  If requestedEnabled = Bool(gSettings\DeepIdleSaver)
    ProcedureReturn
  EndIf
  gSettings\DeepIdleSaver = requestedEnabled
  SaveSettings()
  RefreshActiveTimer()
  If requestedEnabled
    LogAction("Deep idle saver enabled.")
  Else
    LogAction("Deep idle saver disabled.")
  EndIf
EndProcedure

Procedure SaveScreenAwakeModeFromGui()
  If IsGadget(#GadgetKeepScreenAwake) = #False
    ProcedureReturn
  EndIf
  gScreenAwakeRequestedEnabled = Bool(GetGadgetState(#GadgetKeepScreenAwake))
  gScreenAwakeApplyPending = #True
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerScreenAwakeStart)
    AddWindowTimer(#WindowMain, #TimerScreenAwakeStart, #ToolTipsStartDelayMs)
  Else
    RunQueuedScreenAwakeModeChange()
  EndIf
EndProcedure

Procedure RunQueuedScreenAwakeModeChange()
  Protected requestedEnabled.i = Bool(gScreenAwakeRequestedEnabled)
  If gScreenAwakeApplyPending = #False
    ProcedureReturn
  EndIf
  gScreenAwakeApplyPending = #False
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerScreenAwakeStart)
  EndIf
  If IsGadget(#GadgetKeepScreenAwake)
    requestedEnabled = Bool(GetGadgetState(#GadgetKeepScreenAwake))
    gScreenAwakeRequestedEnabled = requestedEnabled
  EndIf
  If requestedEnabled = Bool(gSettings\KeepScreenAwake)
    ProcedureReturn
  EndIf
  gSettings\KeepScreenAwake = requestedEnabled
  SaveSettings()
  ApplyScreenAwakeRuntime(#True)
EndProcedure

Procedure SaveToolTipsModeFromGui()
  If IsGadget(#GadgetShowToolTips) = #False
    ProcedureReturn
  EndIf
  gToolTipsRequestedEnabled = Bool(GetGadgetState(#GadgetShowToolTips))
  gToolTipsApplyPending = #True
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerToolTipsStart)
    AddWindowTimer(#WindowMain, #TimerToolTipsStart, #ToolTipsStartDelayMs)
  Else
    RunQueuedToolTipsModeChange()
  EndIf
EndProcedure

Procedure RunQueuedToolTipsModeChange()
  Protected requestedEnabled.i = Bool(gToolTipsRequestedEnabled)
  If gToolTipsApplyPending = #False
    ProcedureReturn
  EndIf
  gToolTipsApplyPending = #False
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerToolTipsStart)
  EndIf
  If IsGadget(#GadgetShowToolTips)
    requestedEnabled = Bool(GetGadgetState(#GadgetShowToolTips))
    gToolTipsRequestedEnabled = requestedEnabled
  EndIf
  If requestedEnabled = Bool(gSettings\ShowToolTips)
    ProcedureReturn
  EndIf
  gSettings\ShowToolTips = requestedEnabled
  SaveSettings()
  ApplyToolTips()
  If requestedEnabled
    LogAction("Tooltips enabled.")
  Else
    LogAction("Tooltips hidden.")
  EndIf
EndProcedure

Procedure SavePlanFollowModeFromGui()
  If IsGadget(#GadgetUsePowerPilotPlans) = #False
    ProcedureReturn
  EndIf
  If gPlanFollowBusy
    SetGadgetState(#GadgetUsePowerPilotPlans, Bool(gSettings\UsePowerPilotPlans))
    ProcedureReturn
  EndIf
  gPlanFollowRequestedUse = Bool(GetGadgetState(#GadgetUsePowerPilotPlans))
  gPlanFollowApplyPending = #True
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerPlanFollowStart)
    AddWindowTimer(#WindowMain, #TimerPlanFollowStart, #PlanFollowStartDelayMs)
  Else
    RunQueuedPlanFollowModeChange()
  EndIf
EndProcedure

Procedure RunQueuedPlanFollowModeChange()
  Protected oldUsePowerPilotPlans.i = gSettings\UsePowerPilotPlans
  Protected requestedUsePowerPilotPlans.i = Bool(gPlanFollowRequestedUse)
  Protected applied.i
  If gPlanFollowApplyPending = #False
    ProcedureReturn
  EndIf
  gPlanFollowApplyPending = #False
  gBatteryCompareRestoreModePending = #False
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerPlanFollowStart)
  EndIf
  If IsGadget(#GadgetUsePowerPilotPlans)
    requestedUsePowerPilotPlans = Bool(GetGadgetState(#GadgetUsePowerPilotPlans))
    gPlanFollowRequestedUse = requestedUsePowerPilotPlans
  EndIf
  If requestedUsePowerPilotPlans = Bool(gSettings\UsePowerPilotPlans)
    If gPlanFollowBusy : SetPlanFollowBusy(#False) : EndIf
    UpdateDependentSettingControls()
    ProcedureReturn
  EndIf
  SetPlanFollowBusy(#True, "Working")
  UpdateDependentSettingControls()
  gSettings\UsePowerPilotPlans = requestedUsePowerPilotPlans
  SaveSettings()
  If oldUsePowerPilotPlans <> gSettings\UsePowerPilotPlans
    If IsWindow(#WindowMain)
      If StartPlanFollowWorker(requestedUsePowerPilotPlans)
        UpdateDependentSettingControls()
        ProcedureReturn
      EndIf
    EndIf
    applied = ApplyPlanFollowSettingOnce()
    If applied
      If gSettings\UsePowerPilotPlans
        LogAction("PowerPilot plan follow enabled.")
      Else
        LogAction("Following standard Windows plans.")
      EndIf
    Else
      LogAction("Plan follow update failed.")
    EndIf
  EndIf
  SetPlanFollowBusy(#False)
  UpdateDependentSettingControls()
  RefreshPlanList(#True)
  RefreshDisplay(#True)
EndProcedure

Procedure SaveThemeModeFromGui()
  If IsGadget(#GadgetThemeMode) = #False
    ProcedureReturn
  EndIf
  If GetGadgetState(#GadgetThemeMode) = ClampInt(gSettings\ThemeMode, #ThemeModeWindows, #ThemeModeDark)
    ProcedureReturn
  EndIf
  gSettings\ThemeMode = ClampInt(GetGadgetState(#GadgetThemeMode), #ThemeModeWindows, #ThemeModeDark)
  SaveSettings()
  If IsWindow(#WindowMain)
    If gThemeApplyPending
      RemoveWindowTimer(#WindowMain, #TimerThemeApply)
    EndIf
    gThemeApplyPending = #False
    ApplyAppThemeVisibleRefresh()
    LogAction("Theme set to " + ThemeModeName(gSettings\ThemeMode) + ".")
  Else
    ApplyAppTheme(#True)
    LogAction("Theme set to " + ThemeModeName(gSettings\ThemeMode) + ".")
  EndIf
EndProcedure

Procedure ApplyPendingThemeMode()
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerThemeApply)
  EndIf
  gThemeApplyPending = #False
  ApplyAppThemeVisibleRefresh()
  LogAction("Theme set to " + ThemeModeName(gSettings\ThemeMode) + ".")
EndProcedure

; The PowerPilot Log tab pages through the full retained CSV.
XIncludeFile "PowerPilot_DisplayAndGraph.pb"

Procedure.s WrapTooltipLine(line$, maxColumn.i)
  Protected result$
  Protected current$
  Protected word$
  Protected wordIndex.i
  Protected wordCount.i
  line$ = Trim(line$)
  If Len(line$) <= maxColumn
    ProcedureReturn line$
  EndIf
  wordCount = CountString(line$, " ") + 1
  For wordIndex = 1 To wordCount
    word$ = StringField(line$, wordIndex, " ")
    If word$ = ""
      Continue
    EndIf
    If current$ = ""
      current$ = word$
    ElseIf Len(current$) + 1 + Len(word$) <= maxColumn
      current$ + " " + word$
    Else
      If result$ <> "" : result$ + #CRLF$ : EndIf
      result$ + current$
      current$ = word$
    EndIf
  Next
  If current$ <> ""
    If result$ <> "" : result$ + #CRLF$ : EndIf
    result$ + current$
  EndIf
  ProcedureReturn result$
EndProcedure

Procedure.s WrapTooltipText(text$)
  Protected normalized$
  Protected result$
  Protected line$
  Protected lineIndex.i
  Protected lineCount.i
  If text$ = ""
    ProcedureReturn ""
  EndIf
  normalized$ = ReplaceString(text$, #CRLF$, #LF$)
  normalized$ = ReplaceString(normalized$, #CR$, #LF$)
  lineCount = CountString(normalized$, #LF$) + 1
  For lineIndex = 1 To lineCount
    line$ = WrapTooltipLine(StringField(normalized$, lineIndex, #LF$), #TooltipWrapColumn)
    If lineIndex > 1 : result$ + #CRLF$ : EndIf
    result$ + line$
  Next
  ProcedureReturn result$
EndProcedure

; Tooltip wrapper guards against gadgets that are not available in all states.
Procedure SetTip(gadget.i, text$)
  If IsGadget(gadget)
    GadgetToolTip(gadget, WrapTooltipText(text$))
  EndIf
EndProcedure

; Tooltips can be turned off by the user without rebuilding the UI.
Procedure ApplyToolTips()
  Protected enabled.i = Bool(gSettings\ShowToolTips)
  Protected text$

  If enabled
    SetTip(#GadgetPanel, "Switch between Overview, Plans, Battery Saver, Log, Graph, Stats, Power Use, Battery Test, and About.")
    SetTip(#GadgetDarkTabBar, "Switch between Overview, Plans, Battery Saver, Log, Graph, Stats, Power Use, Battery Test, and About.")
    SetTip(gIntroOverview, "Use Windows power mode. With Use PowerPilot plans on, it activates Maximum, Balanced, or Battery.")
    SetTip(gFrameProcessor, "Concise CPU, graphics, and display summary.")
    SetTip(#GadgetCpuInfo, "Local CPU identity, core count, and memory.")
    SetTip(#GadgetOverviewDisplay, "Current screen state, laptop brightness when known, and Energy Saver brightness policy.")
    SetTip(gFrameState, "Current plan follow, battery state, Energy Saver state, and latest action.")
    SetTip(#GadgetActivePlan, "The Windows power plan currently active.")
    SetTip(#GadgetPowerSource, "Windows power mode: Best performance, Balanced, or Best power efficiency.")
    SetTip(#GadgetOverviewBatteryState, "Current battery percent and live charge/discharge state.")
    SetTip(#GadgetOverviewSaverState, "Current Windows Energy Saver state and PowerPilot policy.")
    SetTip(#GadgetLastAction, "Most recent automatic or manual action.")
    SetTip(gFrameOverviewBattery, "Battery runtime, draw, and capacity summary.")
    SetTip(#GadgetOverviewRuntime, "Compact live battery estimate summary from Windows and PowerPilot.")
    SetTip(#GadgetGpuInfo, "Detected GPU names. Generic iGPU names may be refined from local CPU data.")
    SetTip(gFrameStartup, "PowerPilot cadence, Energy Saver policy, app use, and startup settings.")
    SetTip(#GadgetOverviewPowerPilot, "Read/log cadence, estimated app use, and Energy Saver policy.")
    SetTip(#GadgetAutoStart, "Start PowerPilot with Windows in the tray.")
    SetTip(#GadgetKeepSettings, "Keep PowerPilot settings and edited plans during reinstall or update.")
    SetTip(#GadgetKeepScreenAwake, "Keep the display awake while checked. PowerPilot asks Windows to prevent dim/off and nudges only near the current display timeout.")
    SetTip(#GadgetBlankScreen, "Use Windows Blank at your screen saver delay (15 minutes if unset). Keep PowerPilot displays powered, even when locked. Sleep still applies. Uncheck to restore.")
    SetTip(#GadgetThemeMode, "Use the Windows app theme, or force PowerPilot light or dark.")
    SetTip(#GadgetThrottleMaintenance, "Ask Windows to slow safe background maintenance. On PowerPilot Battery with Energy Saver on, also auto-throttle background processes using more than 1% CPU.")
    SetTip(#GadgetDeepIdleSaver, "In tray mode, reduce hidden refresh work and tune the Battery plan for deeper idle.")
    SetTip(#GadgetEnergySaverMode, "Follow Windows copies the saved normal plan; Automatic threshold uses PowerPilot's percent; Battery plan always forces the Battery plan.")
    SetTip(#GadgetEnergySaverThreshold, "Battery percent where Windows Energy Saver turns on in Automatic threshold mode.")
    SetTip(#GadgetEnergySaverBrightnessEnabled, "When checked, PowerPilot writes the Windows Energy Saver brightness scale. When unchecked, brightness is untouched.")
    SetTip(#GadgetEnergySaverBrightness, "Brightness scale Windows applies while Energy Saver is active when Brightness is checked.")
    SetTip(#GadgetBatteryFollowWindowsLevels, "Copy low, reserve, and critical battery levels from the saved normal Windows plan.")
    SetTip(#GadgetBatteryLowWarningPercent, "Windows low-battery warning level for PowerPilot plans.")
    SetTip(#GadgetBatteryReservePercent, "Windows reserve-battery warning level for PowerPilot plans. Windows does not expose a separate reserve action.")
    SetTip(#GadgetBatteryLowAction, "Windows action at the low-battery level. Follow Windows copies the saved normal Windows plan action.")
    SetTip(#GadgetBatteryCriticalPercent, "Windows critical-battery level for PowerPilot plans.")
    SetTip(#GadgetBatteryCriticalAction, "Windows action at the critical-battery level. Follow Windows copies the saved normal Windows plan action.")
    SetTip(#GadgetRestoreNormalPlanOnExit, "On exit, restore the last normal Windows plan when a PowerPilot plan is active.")
    SetTip(#GadgetBatterySaverSummary, "Current Battery Saver control summary.")
    SetTip(#GadgetShowToolTips, "Show or hide these hover explanations.")

    SetTip(gIntroPlans, "Choose whether Windows power mode activates PowerPilot plans or leaves standard Windows plans active.")
    SetTip(#GadgetPlanFollowBusy, "Replaces the checkbox while PowerPilot is refreshing or activating plans.")
    SetTip(#GadgetUsePowerPilotPlans, "Checked: Windows power mode activates PowerPilot plans and keeps current display brightness during plan switches. Unchecked: leave standard Windows plans active.")
    SetTip(gFrameManagedPlans, "The plans PowerPilot owns: Maximum, Balanced, and Battery.")
    SetTip(#GadgetPlanListHeaderPlan, "Static plan-list column header.")
    SetTip(#GadgetPlanListHeaderInstalled, "Static plan-list column header.")
    SetTip(#GadgetPlanListHeaderPurpose, "Static plan-list column header.")
    SetTip(#GadgetPlanList, "The active PowerPilot plan is selected when one is actually in use. Select a row to edit that plan.")
    SetTip(gFramePlanSettings, "CPU behavior for the selected plan.")
    SetTip(#GadgetPlanSummary, "Short note for the selected plan.")
    SetTip(#GadgetPlanAcEpp, "Plugged-in energy preference. 0 means fastest response; 100 means strongest efficiency preference.")
    SetTip(#GadgetPlanDcEpp, "Battery energy preference. Higher numbers usually save more power with slower boost response.")
    SetTip(#GadgetPlanAcBoost, "Plugged-in CPU boost mode. Efficient modes reduce burst power; Aggressive responds fastest.")
    SetTip(#GadgetPlanDcBoost, "Battery CPU boost mode. Disabled saves the most power; efficient modes allow restrained bursts.")
    SetTip(#GadgetPlanAcState, "Plugged-in maximum CPU state. 100 allows full CPU speed.")
    SetTip(#GadgetPlanDcState, "Battery maximum CPU state. Lower values can reduce heat and battery drain.")
    SetTip(#GadgetPlanAcFreq, "Plugged-in CPU MHz cap. 0 means no explicit cap.")
    SetTip(#GadgetPlanDcFreq, "Battery CPU MHz cap. 0 means no explicit cap.")
    SetTip(#GadgetPlanAcCooling, "Plugged-in cooling policy. Passive favors less fan and lower clocks; Active favors cooling.")
    SetTip(#GadgetPlanDcCooling, "Battery cooling policy. Passive favors less fan and lower clocks; Active favors cooling.")
    SetTip(#GadgetPlanSave, "Save this selected plan and apply it to Windows.")
    SetTip(#GadgetPlanReset, "Restore this selected plan to PowerPilot's default values.")
    SetTip(gFrameBatteryStatus, "Current battery readings from Windows.")
    SetTip(gFrameBatteryEstimate, "Average, current-rate, and Windows firmware time estimates.")
    SetTip(#GadgetBatteryPercent, "Current battery percent.")
    SetTip(#GadgetBatteryConnection, "Live power state: plugged in or on battery, plus charging, discharging, or idle.")
    SetTip(#GadgetBatteryCharging, "")
    SetTip(#GadgetBatteryCapacity, "Remaining battery capacity in mWh.")
    SetTip(#GadgetBatteryRates, "Live battery draw from Windows battery status, shown as charging, discharging, or idle.")
    SetTip(#GadgetBatteryVoltage, "Live battery voltage in volts when the Windows battery driver exposes it.")
    SetTip(#GadgetPowerPilotDraw, "PowerPilot's estimated battery cost from the last 60 seconds of CPU time.")
    SetTip(#GadgetPowerPilotDrawAverage, "PowerPilot's estimated battery cost averaged over the selected number of minutes.")
    SetTip(#GadgetPowerPilotAverageMinutes, "Minutes used for the App use average. Saved in settings.")
    SetTip(#GadgetBatteryEstimate, "Average time based on recent battery movement: down to Empty at, or up to Full at while charging.")
    SetTip(#GadgetBatteryInstantEstimate, "Now-based time while discharging. Charging uses the average estimate because charge rate tapers near the target.")
    SetTip(#GadgetBatteryRuntime, "Windows' own remaining-time estimate. Windows usually reports it only while discharging.")
    SetTip(#GadgetBatteryFullEstimate, "Learned on-battery runtime from Full at down to Empty at. Paused on AC and hidden when the drain rate is too small to trust.")
    SetTip(#GadgetBatteryWear, "Battery wear calculated from full-charge capacity versus design capacity.")
    SetTip(#GadgetBatteryNominalEstimate, "Same runtime scaled to original design capacity. Paused on AC and hidden when the drain rate is too small to trust.")
    SetTip(#GadgetBatteryMaxCapacity, "Current full-charge capacity and design capacity in mWh when Windows exposes both.")
    SetTip(#GadgetBatteryCycle, "Battery cycle count from root\\wmi:BatteryCycleCount.")
    SetTip(#GadgetBatteryGraphHours, "Choose a fixed history window, or Max for the retained 168-hour window.")
    SetTip(#GadgetBatteryGraphShowMarkers, "Show or hide marker letters and the marker-letter legend on the battery graph.")
    SetTip(#GadgetBatteryGraph, "Battery history. Blue is normal, green Energy Saver, orange offline, red power events.")
    SetTip(gFrameBatterySettings, "Detailed battery reads feed graph, log, watts, mWh, and estimates. Cheap Windows status checks catch plug and charge changes between reads.")
    SetTip(#GadgetBatteryLogEnabled, "Turn retained battery sample logging on or off.")
    SetTip(#GadgetBatteryLogMinutes, "Minutes between saved log rows when Log samples is checked. Hidden deep-idle mode writes on the next 5-minute wake.")
    SetTip(#GadgetBatteryRefreshSeconds, "Seconds between detailed battery reads while the window is open. 60s is the quiet default; tray mode backs off to about 5 minutes.")
    SetTip(#GadgetBatteryMinPercent, "Percent treated as empty for PowerPilot time estimates.")
    SetTip(#GadgetBatteryMaxPercent, "Percent treated as full for graph range, charging target, and full-run runtime estimates.")
    SetTip(#GadgetBatteryLimiterEnabled, "When checked, use the laptop charge limit as the full point.")
    SetTip(#GadgetBatteryLimiterMaxPercent, "Charge-limit target used when Use charge limit is checked.")
    SetTip(#GadgetBatterySmoothingMinutes, "How much recent battery history is averaged. Longer is calmer; shorter reacts faster.")
    SetTip(#GadgetBatteryStartupDrain, "Temporary percent-per-hour estimate used right after startup until fresh samples are available.")
    SetTip(#GadgetBatteryStatsReset, "Clear retained battery log rows, graph history, and current estimate learning.")
    SetTip(#GadgetBatteryLogPreview, "Browse up to 100 rows at a time. Select multiple rows on one page to copy them together.")
    SetTip(#GadgetLogOldest, "Jump to the oldest retained entries.")
    SetTip(#GadgetLogOlder, "Show the previous page of entries.")
    SetTip(#GadgetLogNewer, "Show the next page of entries.")
    SetTip(#GadgetLogLatest, "Jump to the latest entries and follow new samples.")
    SetTip(#GadgetBatteryLogCopyRow, "Copy selected log rows to the clipboard. If none are selected, copy the newest visible row.")
    SetTip(#GadgetBatteryLogCopyAll, "Copy the full retained battery CSV log to the clipboard.")
    SetTip(#GadgetBatterySessionSummary, "Latest PC power event PowerPilot saw, such as sleep, wake, startup, or shutdown.")
    SetTip(#GadgetBatteryDailySummary, "Today only: battery range, active on-battery time, active drain, wear, and cycles.")
    SetTip(#GadgetBatteryOffLossSummary, "Battery percent lost while asleep, hibernated, shut down, or missing samples.")
    SetTip(#GadgetBatteryAnalysisSummary, "Retained-log analysis for capacity, power, charging, and warnings.")
    SetTip(#GadgetBatteryAnalysisRefresh, "Read battery data now and rebuild the analysis.")
    SetTip(#GadgetPowerUseSummary, "Estimated app battery cost from recent CPU time.")
    SetTip(#GadgetPowerUseStatus, "Shows which Windows battery data path is being used.")
    SetTip(#GadgetPowerUseInterpretation, "How to read estimated mW and full-to-empty seconds.")
    SetTip(#GadgetPowerUseIdleChecklist, "Checks for unexpected idle battery use.")
    SetTip(#GadgetProcessHandlingButton, "Open live process handling. Approve the one-time UAC prompt to manage protected processes while the window is open.")
    SetTip(#GadgetProcessHandlingList, "User slow and Keep off are the only clickable checkbox columns. Checkbox changes use the temporary elevated helper when needed.")
    SetTip(#GadgetProcessHandlingSpinner, "Sampling process CPU use.")
    SetTip(#GadgetProcessHandlingRefresh, "Take a fresh short CPU sample.")
    SetTip(#GadgetProcessHandlingClose, "Close process handling.")
    SetTip(#GadgetBatteryTestMode, "What Battery Test is doing now: monitor, manual test, calibration, vendor calibration, charge recovery, or complete.")
    SetTip(#GadgetBatteryTestPhase, "Current live phase from Windows battery state.")
    SetTip(#GadgetBatteryTestElapsed, "Elapsed time since the current test log started.")
    SetTip(#GadgetBatteryTestStart, "Start an unplug-only discharge test. Plugging in stops and resets it.")
    SetTip(#GadgetBatteryCompareTest, "Start the unplugged plan comparison using the settle and record minutes shown here. Current total: " + Str(BatteryCompareTotalMinutes()) + " minutes. The screen stays on at the starting brightness; changing brightness or plugging in stops the run.")
    SetTip(#GadgetBatteryCompareIdleMinutes, "Minutes to let each plan settle before measuring. 5 minutes is a good quick-check default; use longer if the laptop is slow to stabilize.")
    SetTip(#GadgetBatteryCompareMeasureMinutes, "Minutes to record each plan after settling. 10 minutes is a good everyday default; use longer for small watt differences.")
    SetTip(#GadgetBatteryTestLenovo, "Watch a laptop calibration workflow. PowerPilot cannot command firmware; it verifies the phases Windows reports.")
    SetTip(#GadgetBatteryTestEnd, "End the current battery test log and freeze the summary.")
    SetTip(#GadgetBatteryTestCopy, "Copy the current battery test report to the clipboard.")
    SetTip(#GadgetBatteryTestOpenReport, "Open the latest saved battery test report in the default Windows text editor.")
    SetTip(#GadgetBatteryTestPercent, "Current battery percent during the test.")
    SetTip(#GadgetBatteryTestRemaining, "Remaining battery capacity in mWh during the test.")
    SetTip(#GadgetBatteryTestWatts, "Live charging or discharging watts from Windows battery status.")
    SetTip(#GadgetBatteryTestEstimate, "Current estimated time to empty or configured full target.")
    SetTip(#GadgetBatteryTestGuide, "The next action PowerPilot expects for the current workflow.")
    SetTip(#GadgetBatteryTestSummary, "Short on-screen summary. Copy report includes the full detailed report.")
    SetTip(#GadgetBatteryCompareCancel, "Cancel the running plan comparison and restore the previous plan-follow setting.")
    SetTip(#GadgetBatteryLoadStatus, "Current CPU load target used to drain the battery faster during a test.")
    SetTip(#GadgetBatteryLoadStep, "Increase PowerPilot's CPU load target by 25%, up to 100%.")
    SetTip(#GadgetBatteryLoadStop, "Stop the CPU load helper immediately.")
    SetTip(#GadgetBatteryLoadMinutes, "Target minutes from now to Empty at. Typed values are saved when you leave the field or start Auto.")
    SetTip(#GadgetBatteryLoadAuto, "Start or stop automatic CPU load control for the chosen drain time.")
    SetTip(#GadgetBatteryLoadAutoStatus, "Auto drain end time and remaining target time when the optional drain helper is active.")
    SetTip(#GadgetBatteryLoadTestMode, "Log detailed drain-helper control ticks while testing normal unplug discharge.")
    SetTip(#GadgetBatteryLoadNote, "CPU load is local and automatic. Stop when done.")
    SetTip(#GadgetAboutPurpose, "Short description of what PowerPilot is for.")
    SetTip(#GadgetAboutOperation, "Shows the automatic mapping from Windows power mode to PowerPilot plans.")
    SetTip(#GadgetAboutData, "Lists the events and battery fields PowerPilot can log.")
    SetTip(#GadgetAboutVersion, "Summarizes the local data PowerPilot reads and writes.")
    SetTip(#GadgetAboutLicense, "License, bundled documents, and uninstall reference.")
    SetTip(#GadgetAboutOpenManual, "Open the bundled USER_MANUAL.txt.")
    SetTip(#GadgetAboutOpenReadme, "Open the bundled README.txt.")
    SetTip(#GadgetAboutOpenLicense, "Open the bundled MIT license text.")
    SetTip(#GadgetAboutBoundaries, "What PowerPilot cannot measure directly and how to read the Power Use estimate.")
    SetTip(#GadgetLogShowAverage, "Show or hide the average remaining-time column.")
    SetTip(#GadgetLogShowInstant, "Show or hide the current-rate and now-based time columns.")
    SetTip(#GadgetLogShowWindows, "Show or hide the Windows or firmware remaining-time column.")
    SetTip(#GadgetLogShowConnected, "Show or hide whether each row was plugged in.")
    SetTip(#GadgetLogShowPower, "Show or hide the battery watts column.")
    SetTip(#GadgetLogShowScreen, "Show or hide the screen on, dim, or off event column.")
    SetTip(#GadgetLogShowBrightness, "Show or hide the laptop brightness percent column.")
    SetTip(#GadgetLogShowEvents, "Show or hide non-sample marker rows: power events, app status, screen state, Energy Saver, and Battery Test.")
    SetTip(#GadgetSettingsExport, "Save PowerPilot settings to an INI file.")
    SetTip(#GadgetSettingsImport, "Restore PowerPilot settings from an exported INI file.")
    SetTip(#GadgetHideToTray, "Hide PowerPilot to the tray while it continues following Windows power mode.")
    SetTip(#GadgetExit, "Exit PowerPilot and remove the tray icon.")
  Else
    SetTip(#GadgetPanel, "")
    SetTip(#GadgetDarkTabBar, "")
    SetTip(gIntroOverview, "")
    SetTip(gFrameProcessor, "")
    SetTip(#GadgetCpuInfo, "")
    SetTip(#GadgetOverviewDisplay, "")
    SetTip(gFrameState, "")
    SetTip(#GadgetActivePlan, "")
    SetTip(#GadgetPowerSource, "")
    SetTip(#GadgetOverviewBatteryState, "")
    SetTip(#GadgetOverviewSaverState, "")
    SetTip(#GadgetLastAction, "")
    SetTip(gFrameOverviewBattery, "")
    SetTip(#GadgetOverviewRuntime, "")
    SetTip(#GadgetGpuInfo, "")
    SetTip(gFrameStartup, "")
    SetTip(#GadgetOverviewPowerPilot, "")
    SetTip(#GadgetAutoStart, "")
    SetTip(#GadgetKeepSettings, "")
    SetTip(#GadgetKeepScreenAwake, "")
    SetTip(#GadgetBlankScreen, "")
    SetTip(#GadgetThrottleMaintenance, "")
    SetTip(#GadgetDeepIdleSaver, "")
    SetTip(#GadgetEnergySaverMode, "")
    SetTip(#GadgetEnergySaverThreshold, "")
    SetTip(#GadgetEnergySaverBrightnessEnabled, "")
    SetTip(#GadgetEnergySaverBrightness, "")
    SetTip(#GadgetBatteryFollowWindowsLevels, "")
    SetTip(#GadgetBatteryLowWarningPercent, "")
    SetTip(#GadgetBatteryReservePercent, "")
    SetTip(#GadgetBatteryLowAction, "")
    SetTip(#GadgetBatteryCriticalPercent, "")
    SetTip(#GadgetBatteryCriticalAction, "")
    SetTip(#GadgetRestoreNormalPlanOnExit, "")
    SetTip(#GadgetBatterySaverSummary, "")
    SetTip(#GadgetThemeMode, "")
    SetTip(gIntroPlans, "")
    SetTip(#GadgetPlanFollowBusy, "")
    SetTip(#GadgetUsePowerPilotPlans, "")
    SetTip(gFrameManagedPlans, "")
    SetTip(#GadgetPlanListHeaderPlan, "")
    SetTip(#GadgetPlanListHeaderInstalled, "")
    SetTip(#GadgetPlanListHeaderPurpose, "")
    SetTip(#GadgetPlanList, "")
    SetTip(gFramePlanSettings, "")
    SetTip(#GadgetPlanSummary, "")
    SetTip(#GadgetPlanAcEpp, "")
    SetTip(#GadgetPlanDcEpp, "")
    SetTip(#GadgetPlanAcBoost, "")
    SetTip(#GadgetPlanDcBoost, "")
    SetTip(#GadgetPlanAcState, "")
    SetTip(#GadgetPlanDcState, "")
    SetTip(#GadgetPlanAcFreq, "")
    SetTip(#GadgetPlanDcFreq, "")
    SetTip(#GadgetPlanAcCooling, "")
    SetTip(#GadgetPlanDcCooling, "")
    SetTip(#GadgetPlanSave, "")
    SetTip(#GadgetPlanReset, "")
    SetTip(gFrameBatteryStatus, "")
    SetTip(gFrameBatteryEstimate, "")
    SetTip(#GadgetBatteryPercent, "")
    SetTip(#GadgetBatteryConnection, "")
    SetTip(#GadgetBatteryCharging, "")
    SetTip(#GadgetBatteryCapacity, "")
    SetTip(#GadgetBatteryRates, "")
    SetTip(#GadgetBatteryVoltage, "")
    SetTip(#GadgetPowerPilotDraw, "")
    SetTip(#GadgetPowerPilotDrawAverage, "")
    SetTip(#GadgetPowerPilotAverageMinutes, "")
    SetTip(#GadgetBatteryEstimate, "")
    SetTip(#GadgetBatteryInstantEstimate, "")
    SetTip(#GadgetBatteryRuntime, "")
    SetTip(#GadgetBatteryFullEstimate, "")
    SetTip(#GadgetBatteryWear, "")
    SetTip(#GadgetBatteryNominalEstimate, "")
    SetTip(#GadgetBatteryMaxCapacity, "")
    SetTip(#GadgetBatteryCycle, "")
    SetTip(#GadgetBatteryGraphHours, "")
    SetTip(#GadgetBatteryGraphShowMarkers, "")
    SetTip(#GadgetBatteryGraph, "")
    SetTip(gFrameBatterySettings, "")
    SetTip(#GadgetBatteryLogEnabled, "")
    SetTip(#GadgetBatteryLogMinutes, "")
    SetTip(#GadgetBatteryRefreshSeconds, "")
    SetTip(#GadgetBatteryMinPercent, "")
    SetTip(#GadgetBatteryMaxPercent, "")
    SetTip(#GadgetBatteryLimiterEnabled, "")
    SetTip(#GadgetBatteryLimiterMaxPercent, "")
    SetTip(#GadgetBatterySmoothingMinutes, "")
    SetTip(#GadgetBatteryStartupDrain, "")
    SetTip(#GadgetBatteryStatsReset, "")
    SetTip(#GadgetBatteryLogPreview, "")
    SetTip(#GadgetLogOldest, "")
    SetTip(#GadgetLogOlder, "")
    SetTip(#GadgetLogNewer, "")
    SetTip(#GadgetLogLatest, "")
    SetTip(#GadgetBatteryLogCopyRow, "")
    SetTip(#GadgetBatteryLogCopyAll, "")
    SetTip(#GadgetBatterySessionSummary, "")
    SetTip(#GadgetBatteryDailySummary, "")
    SetTip(#GadgetBatteryOffLossSummary, "")
    SetTip(#GadgetBatteryAnalysisSummary, "")
    SetTip(#GadgetBatteryAnalysisRefresh, "")
    SetTip(#GadgetPowerUseSummary, "")
    SetTip(#GadgetPowerUseStatus, "")
    SetTip(#GadgetPowerUseInterpretation, "")
    SetTip(#GadgetPowerUseIdleChecklist, "")
    SetTip(#GadgetProcessHandlingButton, "")
    SetTip(#GadgetProcessHandlingList, "")
    SetTip(#GadgetProcessHandlingSpinner, "")
    SetTip(#GadgetProcessHandlingRefresh, "")
    SetTip(#GadgetProcessHandlingClose, "")
    SetTip(#GadgetBatteryTestMode, "")
    SetTip(#GadgetBatteryTestPhase, "")
    SetTip(#GadgetBatteryTestElapsed, "")
    SetTip(#GadgetBatteryTestStart, "")
    SetTip(#GadgetBatteryCompareTest, "")
    SetTip(#GadgetBatteryCompareIdleMinutes, "")
    SetTip(#GadgetBatteryCompareMeasureMinutes, "")
    SetTip(#GadgetBatteryTestLenovo, "")
    SetTip(#GadgetBatteryTestEnd, "")
    SetTip(#GadgetBatteryTestCopy, "")
    SetTip(#GadgetBatteryTestOpenReport, "")
    SetTip(#GadgetBatteryTestPercent, "")
    SetTip(#GadgetBatteryTestRemaining, "")
    SetTip(#GadgetBatteryTestWatts, "")
    SetTip(#GadgetBatteryTestEstimate, "")
    SetTip(#GadgetBatteryTestGuide, "")
    SetTip(#GadgetBatteryTestSummary, "")
    SetTip(#GadgetBatteryCompareCancel, "")
    SetTip(#GadgetBatteryLoadStatus, "")
    SetTip(#GadgetBatteryLoadStep, "")
    SetTip(#GadgetBatteryLoadStop, "")
    SetTip(#GadgetBatteryLoadMinutes, "")
    SetTip(#GadgetBatteryLoadAuto, "")
    SetTip(#GadgetBatteryLoadAutoStatus, "")
    SetTip(#GadgetBatteryLoadTestMode, "")
    SetTip(#GadgetBatteryLoadNote, "")
    SetTip(#GadgetAboutPurpose, "")
    SetTip(#GadgetAboutOperation, "")
    SetTip(#GadgetAboutData, "")
    SetTip(#GadgetAboutVersion, "")
    SetTip(#GadgetAboutLicense, "")
    SetTip(#GadgetAboutOpenManual, "")
    SetTip(#GadgetAboutOpenReadme, "")
    SetTip(#GadgetAboutOpenLicense, "")
    SetTip(#GadgetAboutBoundaries, "")
    SetTip(#GadgetLogShowAverage, "")
    SetTip(#GadgetLogShowInstant, "")
    SetTip(#GadgetLogShowWindows, "")
    SetTip(#GadgetLogShowConnected, "")
    SetTip(#GadgetLogShowPower, "")
    SetTip(#GadgetLogShowScreen, "")
    SetTip(#GadgetLogShowBrightness, "")
    SetTip(#GadgetLogShowEvents, "")
    SetTip(#GadgetSettingsExport, "")
    SetTip(#GadgetSettingsImport, "")
    SetTip(#GadgetHideToTray, "")
    SetTip(#GadgetExit, "")
    SetTip(#GadgetShowToolTips, "Show or hide hover explanations.")
    ProcedureReturn
  EndIf
EndProcedure

; Refresh Overview text. Hidden/tray mode skips expensive static UI updates
; unless forced by ShowFromTray/startup.
Procedure RefreshDisplay(force.i = #False)
  Protected activeGuid$
  Protected active$
  Protected powerModeGuid$
  Protected powerModeText$
  If force = #False And MainWindowVisible() = #False
    ProcedureReturn
  EndIf

  activeGuid$ = GetActiveSchemeGuid()
  If force Or activeGuid$ <> gCachedActiveGuid$ Or gCachedActiveName$ = ""
    gCachedActiveGuid$ = activeGuid$
    gCachedActiveName$ = GetSchemeNameByGuid(activeGuid$)
  EndIf

  powerModeGuid$ = GetWindowsPowerModeGuid()
  If force Or powerModeGuid$ <> gCachedPowerModeGuid$ Or gCachedPowerModeText$ = ""
    gCachedPowerModeGuid$ = powerModeGuid$
    powerModeText$ = PowerModeTextFromGuid(powerModeGuid$)
    If powerModeText$ = ""
      powerModeText$ = "Classic power plan"
    EndIf
    gCachedPowerModeText$ = powerModeText$
  EndIf

  active$ = gCachedActiveName$
  SetGadgetTextIfChanged(#GadgetCpuInfo, OverviewCpuText())
  SetGadgetTextIfChanged(#GadgetGpuInfo, OverviewGpuText())
  If active$ = "" : active$ = "Unknown" : EndIf
  SetGadgetTextIfChanged(#GadgetActivePlan, active$)
  SetGadgetTextIfChanged(#GadgetPowerSource, gCachedPowerModeText$)
  If gLastAction$ <> ""
    SetGadgetTextIfChanged(#GadgetLastAction, gLastAction$)
  EndIf
  RefreshOverviewPanels()
EndProcedure

; Observe Windows power mode. In PowerPilot-plan mode, external active plans
; become the base for managed plans and the overlay selects the target. In
; standard Windows-plan mode, leave normal plans active.
Procedure.i ApplyWindowsPowerFollow(force.i = #False)
  Protected activeGuid$ = GetActiveSchemeGuid()
  Protected activeName$
  Protected powerModeGuid$ = GetWindowsPowerModeGuid()
  Protected targetPlan$
  Protected externalChange.i
  Protected usedExternalBase.i
  Protected applied.i

  If activeGuid$ = "" : ProcedureReturn #False : EndIf
  activeName$ = GetSchemeNameByGuid(activeGuid$)
  If activeName$ = "" : ProcedureReturn #False : EndIf
  If Not IsManagedPlanName(activeName$)
    RememberNormalPowerPlan(activeGuid$, activeName$)
    externalChange = Bool(Not force And gMonitorInitialized And gLastObservedActiveGuid$ <> "" And activeGuid$ <> gLastObservedActiveGuid$)
  EndIf

  If gSettings\UsePowerPilotPlans = #False
    If IsManagedPlanName(activeName$)
      If Not RestoreNormalPowerPlanForStandardFollow() : ProcedureReturn #False : EndIf
      activeGuid$ = GetActiveSchemeGuid()
      applied = #True
    EndIf
    gMonitorInitialized = #True
    gLastObservedActiveGuid$ = activeGuid$
    gLastObservedPowerModeGuid$ = powerModeGuid$
    ProcedureReturn Bool(applied Or force)
  EndIf

  targetPlan$ = TargetPlanForPowerModeGuid(powerModeGuid$)
  If targetPlan$ = ""
    targetPlan$ = TargetPlanForWindowsPlan(activeName$)
  EndIf
  If targetPlan$ = ""
    targetPlan$ = #PlanBalanced$
  EndIf

  ; Rebase only after observing a new external selection during monitoring.
  ; Startup, comparison and explicit toggles reuse the installed plan GUIDs.
  If LCase(activeName$) <> LCase(targetPlan$)
    If externalChange
      gLastObservedActiveGuid$ = activeGuid$
      If Not CreateManagedPlansFromBase(activeGuid$, #True) : ProcedureReturn #False : EndIf
      usedExternalBase = #True
    EndIf

    If ActivatePlanByName(targetPlan$)
      If usedExternalBase
        LogAction(activeName$ + " followed as " + targetPlan$ + ".")
      Else
        LogAction(targetPlan$ + " activated to follow Windows power mode.")
      EndIf
      applied = #True
    Else
      ProcedureReturn #False
    EndIf
    activeGuid$ = GetActiveSchemeGuid()
  EndIf

  gMonitorInitialized = #True
  gLastObservedActiveGuid$ = activeGuid$
  gLastObservedPowerModeGuid$ = powerModeGuid$
  ; An explicit request is successful if already satisfied. A timer tick
  ; returns true only after a change, avoiding needless UI work.
  ProcedureReturn Bool(applied Or force)
EndProcedure

; Timer task for power-mode following plus optional EcoQoS maintenance throttle.
Procedure MonitorAutomaticPlans()
  Protected powerModeGuid$
  Protected throttleEnabled.i
  If gPlanFollowBusy Or gPlanFollowWorker
    ProcedureReturn
  EndIf
  powerModeGuid$ = GetWindowsPowerModeGuid()
  throttleEnabled = IsEfficiencyPowerMode(powerModeGuid$)
  ; The comparison checks the active GUID itself. Do not switch the plan back
  ; (or rebuild it) before the measurement can detect an outside change.
  If Not BatteryCompareDisplayHoldActive() And ApplyWindowsPowerFollow(#False)
    RefreshPlanList(#True)
    If gSettings\KeepScreenAwake
      ApplyScreenAwakeRuntime(#False)
    EndIf
  EndIf
  ApplyMaintenanceThrottling(throttleEnabled)
  StartHighCpuBatterySaverThrottleScan(#False)
EndProcedure

; Tray menu is intentionally tiny: open or exit.
Procedure CreateTrayMenu()
  If CreatePopupMenu(#PopupTray)
    MenuItem(#MenuOpen, "Open PowerPilot")
    MenuBar()
    MenuItem(#MenuExit, "Exit")
  EndIf
EndProcedure

; Add the tray icon if possible. Failure is tolerated because the window can
; remain visible and continue refreshing.
Procedure SetupTray()
  Protected iconPath$ = GetPathPart(ProgramFilename()) + "powerpilot_tray.ico"
  If gTrayReady
    ProcedureReturn
  EndIf
  If FileSize(iconPath$) <= 0
    iconPath$ = GetCurrentDirectory() + "powerpilot_tray.ico"
  EndIf
  If IsImage(#ImageTray) Or LoadImage(#ImageTray, iconPath$)
    gTrayReady = AddSysTrayIcon(#TrayIconMain, WindowID(#WindowMain), ImageID(#ImageTray))
    If gTrayReady
      SysTrayIconToolTip(#TrayIconMain, #TrayTooltip$)
    EndIf
  EndIf
EndProcedure

; Hidden mode can refresh less often when deep idle saver is enabled.
Procedure.i DesiredRefreshInterval()
  If MainWindowVisible()
    If BatteryTestTabVisible()
      If gBatteryTestWorkflow$ = "Plan comparison" And gBatteryCompareStage <> #BatteryCompareInactive And gBatteryCompareStage <> #BatteryCompareComplete
        ProcedureReturn #RefreshVisibleMs
      EndIf
      ProcedureReturn #RefreshBatteryTestTabMs
    EndIf
    ProcedureReturn #RefreshVisibleMs
  EndIf
  If gSettings\DeepIdleSaver
    ProcedureReturn #RefreshHiddenDeepIdleMs
  EndIf
  ProcedureReturn #RefreshHiddenMs
EndProcedure

; Replace the existing timer when the visible/hidden cadence changes. The main
; event loop stays blocking so the tab window paints normally.
Procedure StartRefreshTimer(intervalMs.i = 0)
  If intervalMs <= 0
    intervalMs = DesiredRefreshInterval()
  EndIf
  ApplySelfDeepIdleThrottle()
  If gRefreshTimerActive
    RemoveWindowTimer(#WindowMain, #TimerRefresh)
  EndIf
  AddWindowTimer(#WindowMain, #TimerRefresh, intervalMs)
  gRefreshTimerActive = #True
EndProcedure

Procedure RefreshActiveTimer()
  If gRefreshTimerActive
    StartRefreshTimer(DesiredRefreshInterval())
  EndIf
EndProcedure

Procedure SetSessionDisplayStatusGuid(*guid.GuidValue)
  *guid\Data1 = $2B84C20E
  *guid\Data2 = $AD23
  *guid\Data3 = $4DDF
  *guid\Data4[0] = $93
  *guid\Data4[1] = $DB
  *guid\Data4[2] = $05
  *guid\Data4[3] = $FF
  *guid\Data4[4] = $BD
  *guid\Data4[5] = $7E
  *guid\Data4[6] = $FC
  *guid\Data4[7] = $A5
EndProcedure

Procedure SetPowerSavingStatusGuid(*guid.GuidValue)
  *guid\Data1 = $E00958C0
  *guid\Data2 = $C213
  *guid\Data3 = $4ACE
  *guid\Data4[0] = $AC
  *guid\Data4[1] = $77
  *guid\Data4[2] = $FE
  *guid\Data4[3] = $CC
  *guid\Data4[4] = $ED
  *guid\Data4[5] = $2E
  *guid\Data4[6] = $EE
  *guid\Data4[7] = $A5
EndProcedure

Procedure.i EnsureDisplayPowerApi()
  If gDisplayNotifyTried
    ProcedureReturn Bool(gRegisterPowerSettingNotification And gUnregisterPowerSettingNotification)
  EndIf
  gDisplayNotifyTried = #True
  gUser32PowerLibrary = OpenLibrary(#PB_Any, "user32.dll")
  If gUser32PowerLibrary
    gRegisterPowerSettingNotification = GetFunction(gUser32PowerLibrary, "RegisterPowerSettingNotification")
    If gRegisterPowerSettingNotification = 0
      gRegisterPowerSettingNotification = GetFunction(gUser32PowerLibrary, "RegisterPowerSettingNotificationW")
    EndIf
    gUnregisterPowerSettingNotification = GetFunction(gUser32PowerLibrary, "UnregisterPowerSettingNotification")
  EndIf
  ProcedureReturn Bool(gRegisterPowerSettingNotification And gUnregisterPowerSettingNotification)
EndProcedure

Procedure RegisterDisplayPowerNotification(hwnd.i)
  Protected guid.GuidValue
  If EnsureDisplayPowerApi() = #False
    ProcedureReturn
  EndIf
  If gDisplayPowerNotifyHandle = 0
    SetSessionDisplayStatusGuid(@guid)
    gDisplayPowerNotifyHandle = gRegisterPowerSettingNotification(hwnd, @guid, #DEVICE_NOTIFY_WINDOW_HANDLE)
  EndIf
  If gEnergySaverNotifyHandle = 0
    SetPowerSavingStatusGuid(@guid)
    gEnergySaverNotifyHandle = gRegisterPowerSettingNotification(hwnd, @guid, #DEVICE_NOTIFY_WINDOW_HANDLE)
  EndIf
EndProcedure

Procedure UnregisterDisplayPowerNotification()
  If gDisplayPowerNotifyHandle And gUnregisterPowerSettingNotification
    gUnregisterPowerSettingNotification(gDisplayPowerNotifyHandle)
    gDisplayPowerNotifyHandle = 0
  EndIf
  If gEnergySaverNotifyHandle And gUnregisterPowerSettingNotification
    gUnregisterPowerSettingNotification(gEnergySaverNotifyHandle)
    gEnergySaverNotifyHandle = 0
  EndIf
EndProcedure

Procedure.s ScreenEventFromPowerSetting(lParam.i)
  Protected guid.GuidValue
  Protected dataLength.i
  Protected state.i
  If lParam = 0
    ProcedureReturn ""
  EndIf
  SetSessionDisplayStatusGuid(@guid)
  If CompareMemory(lParam, @guid, SizeOf(GuidValue)) = #False
    ProcedureReturn ""
  EndIf
  dataLength = PeekL(lParam + SizeOf(GuidValue))
  If dataLength < 4
    ProcedureReturn ""
  EndIf
  state = PeekL(lParam + SizeOf(GuidValue) + 4)
  Select state
    Case #DisplayStateOff
      ProcedureReturn "Screen off"
    Case #DisplayStateOn
      ProcedureReturn "Screen on"
    Case #DisplayStateDimmed
      ProcedureReturn "Screen dim"
  EndSelect
  ProcedureReturn ""
EndProcedure

Procedure.i EnergySaverStateFromPowerSetting(lParam.i)
  Protected guid.GuidValue
  Protected dataLength.i
  If lParam = 0
    ProcedureReturn -1
  EndIf
  SetPowerSavingStatusGuid(@guid)
  If CompareMemory(lParam, @guid, SizeOf(GuidValue)) = #False
    ProcedureReturn -1
  EndIf
  dataLength = PeekL(lParam + SizeOf(GuidValue))
  If dataLength < 4
    ProcedureReturn -1
  EndIf
  ProcedureReturn Bool(PeekL(lParam + SizeOf(GuidValue) + 4) <> 0)
EndProcedure

; Hide to tray when the tray icon exists. Hidden startup stays invisible while
; retrying tray registration because Explorer may still be coming up at sign-in.
Procedure HideToTray()
  ApplyPendingBatterySettings()
  CaptureBatteryLogColumnWidths(#True)
  If gDeferredShowRefreshActive And IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerDeferredShowRefresh)
    gDeferredShowRefreshActive = #False
  EndIf
  If gTrayReady = #False
    SetupTray()
  EndIf
  If gTrayReady Or gStartedInTrayMode
    HideWindow(#WindowMain, #True)
    If gTrayReady = #False
      StartRefreshTimer(#RefreshStartupTrayRetryMs)
    Else
      StartRefreshTimer()
    EndIf
  Else
    HideWindow(#WindowMain, #False)
    StartRefreshTimer(#RefreshVisibleMs)
    LogAction("Tray icon unavailable. Window stays visible.")
  EndIf
EndProcedure

Procedure PrepareWindowForDisplay()
  Protected hwnd.i
  Protected previousPreparing.i
  If IsWindow(#WindowMain) = #False
    ProcedureReturn
  EndIf
  hwnd = WindowID(#WindowMain)
  previousPreparing = gWindowPreparingForDisplay
  gWindowPreparingForDisplay = #True
  SendMessage_(hwnd, #WM_SETREDRAW, #False, 0)
  RefreshPlanList(#True)
  RefreshPlanEditor()
  RefreshBattery(#True)
  RefreshBatteryLogPreview()
  RefreshBatterySaverSummary()
  RefreshPowerUseDetails()
  RefreshDisplay(#True)
  RefreshPowerPilotDrawDisplay()
  SendMessage_(hwnd, #WM_SETREDRAW, #True, 0)
  InvalidateRect_(hwnd, 0, #True)
  UpdateWindow_(hwnd)
  gWindowPreparingForDisplay = previousPreparing
  gLastWindowDisplayPrepareTick = ElapsedMilliseconds()
EndProcedure

Procedure ScheduleDeferredShowRefresh()
  Protected now.q = ElapsedMilliseconds()
  If IsWindow(#WindowMain) = #False
    ProcedureReturn
  EndIf
  If gLastWindowDisplayPrepareTick > 0 And now - gLastWindowDisplayPrepareTick < #ShowFromTrayFreshDisplayMs
    ProcedureReturn
  EndIf
  If gDeferredShowRefreshActive
    RemoveWindowTimer(#WindowMain, #TimerDeferredShowRefresh)
  EndIf
  AddWindowTimer(#WindowMain, #TimerDeferredShowRefresh, #ShowFromTrayRefreshDelayMs)
  gDeferredShowRefreshActive = #True
EndProcedure

Procedure RunDeferredShowRefresh()
  If IsWindow(#WindowMain)
    RemoveWindowTimer(#WindowMain, #TimerDeferredShowRefresh)
  EndIf
  gDeferredShowRefreshActive = #False
  If MainWindowVisible()
    PrepareWindowForDisplay()
    RefreshActiveTimer()
  EndIf
EndProcedure

Procedure RevealMainWindow()
  Protected hwnd.i
  If IsWindow(#WindowMain) = #False
    ProcedureReturn
  EndIf
  hwnd = WindowID(#WindowMain)
  HideWindow(#WindowMain, #False)
  If IsIconic_(hwnd)
    ShowWindow_(hwnd, #SW_RESTORE)
  EndIf
  SetForegroundWindow_(hwnd)
  UpdateWindow_(hwnd)
EndProcedure

; The hidden window is prepared during startup. Tray activation should reveal it
; immediately, then refresh stale data after the first paint if needed.
Procedure ShowFromTray()
  If IsWindow(#WindowMain) = #False
    ProcedureReturn
  EndIf
  RevealMainWindow()
  StartRefreshTimer(#RefreshVisibleMs)
  ScheduleDeferredShowRefresh()
EndProcedure

; A comparison can be in either temporary mode, or waiting for its GUI
; restore timer. That timer cannot complete after the event loop exits.
Procedure SaveSettingsAndRestoreExitPlan()
  Protected comparing.i = Bool(BatteryCompareDisplayHoldActive() Or gBatteryCompareRestoreModePending)
  If comparing
    gSettings\UsePowerPilotPlans = gBatteryCompareOriginalUsePlans
    gBatteryCompareRestoreModePending = #False
  EndIf
  SaveSettings()
  If gSettings\RestoreNormalPlanOnExit
    RestoreNormalPowerPlanForExit()
  ElseIf comparing
    If Not ApplyPlanFollowSettingOnce()
      LogAction("Could not restore the pre-comparison plan mode before exit.")
    EndIf
  EndIf
EndProcedure

; Normal explicit app exit writes an app row, not a PC shutdown event.
Procedure ShutdownApp()
  ApplyPendingBatterySettings()
  ReleaseAutoThrottles(#AutoMaintenance | #AutoHighCpu)
  CaptureBatteryLogColumnWidths(#False)
  StopBatteryCpuLoad(#False)
  StopProcessEcoWorker()
  gScreenAwakeActive = #False
  SetPowerPilotExecutionState(#ES_CONTINUOUS)
  SaveSettingsAndRestoreExitPlan()
  WriteBatteryAppEvent("PowerPilot exit")
  If gTrayReady
    RemoveSysTrayIcon(#TrayIconMain)
  EndIf
  UnregisterDisplayPowerNotification()
  If gSingleInstanceMutex
    CloseHandle_(gSingleInstanceMutex)
  EndIf
  End
EndProcedure

; Installer-driven replacement exits use a separate app row so the log and
; graph do not look like the user pressed Exit or the PC shut down.
Procedure ShutdownForUpdate()
  ApplyPendingBatterySettings()
  ReleaseAutoThrottles(#AutoMaintenance | #AutoHighCpu)
  CaptureBatteryLogColumnWidths(#False)
  StopBatteryCpuLoad(#False)
  StopProcessEcoWorker()
  gScreenAwakeActive = #False
  SetPowerPilotExecutionState(#ES_CONTINUOUS)
  SaveSettingsAndRestoreExitPlan()
  WriteBatteryAppEvent("PowerPilot update close")
  If gTrayReady
    RemoveSysTrayIcon(#TrayIconMain)
  EndIf
  UnregisterDisplayPowerNotification()
  If gSingleInstanceMutex
    CloseHandle_(gSingleInstanceMutex)
  EndIf
  End
EndProcedure

; Both native and custom tabs must refresh the same on-demand views.
Procedure RefreshSelectedTab()
  ApplyMainWindowLayoutScale()
  DrawDarkTabBar()
  RefreshActiveTimer()
  Select GetGadgetState(#GadgetPanel)
    Case #TabPowerPilotLog
      RefreshBatteryLogPreview()
    Case #TabBatteryStats
      RefreshBatteryStatsSummary()
    Case #TabBatteryTest
      RefreshBattery(#True)
    Case #TabBatteryGraph
      DrawBatteryGraph()
  EndSelect
EndProcedure

; Central gadget event dispatcher.
Procedure HandleAction(gadget.i)
  Protected row.i
  Protected tabIndex.i
  Select gadget
    Case #GadgetPanel
      RefreshSelectedTab()

    Case #GadgetDarkTabBar
      If EventType() = #PB_EventType_LeftButtonDown
        tabIndex = DarkTabIndexAt(GetGadgetAttribute(#GadgetDarkTabBar, #PB_Canvas_MouseX))
        If tabIndex >= 0
          SetGadgetState(#GadgetPanel, tabIndex)
          RefreshSelectedTab()
        EndIf
      EndIf

    Case #GadgetPlanList
      row = GetGadgetState(#GadgetPlanList)
      If row >= 0 And row <= 2
        gSelectedPlan = row
        RefreshPlanEditor()
      EndIf

    Case #GadgetPlanSave
      SavePlanEditor()

    Case #GadgetPlanReset
      ResetSelectedPlan()

    Case #GadgetUsePowerPilotPlans
      SavePlanFollowModeFromGui()

    Case #GadgetThemeMode
      If GetGadgetState(#GadgetThemeMode) <> ClampInt(gSettings\ThemeMode, #ThemeModeWindows, #ThemeModeDark)
        SaveThemeModeFromGui()
      EndIf

    Case #GadgetAutoStart
      SaveAutoStartModeFromGui()

    Case #GadgetKeepSettings
      SaveKeepSettingsModeFromGui()

    Case #GadgetKeepScreenAwake
      SaveScreenAwakeModeFromGui()

    Case #GadgetBlankScreen
      RunQueuedScreenAwakeModeChange()
      If SetBlankScreen(Bool(GetGadgetState(#GadgetBlankScreen)))
        If gBlankScreen
          LogAction("Blank screen enabled. Display power stays on until sleep.")
        Else
          LogAction("Previous screen saver and display timers restored.")
        EndIf
      Else
        MessageRequester(#AppName$, "Windows could not apply all screen settings. Check your screen saver and power plans. If still checked, uncheck to retry restoration.", #PB_MessageRequester_Warning)
      EndIf
      RefreshBlankScreenControls()
      ApplyScreenAwakeRuntime()

    Case #GadgetThrottleMaintenance
      SaveThrottleModeFromGui()

    Case #GadgetDeepIdleSaver
      SaveDeepIdleModeFromGui()

    Case #GadgetShowToolTips
      SaveToolTipsModeFromGui()

    Case #GadgetEnergySaverMode, #GadgetEnergySaverBrightnessEnabled, #GadgetBatteryFollowWindowsLevels
      UpdateDependentSettingControls()
      ScheduleBatterySettingsApply()

    Case #GadgetEnergySaverThreshold, #GadgetEnergySaverBrightness, #GadgetBatteryLowWarningPercent, #GadgetBatteryReservePercent, #GadgetBatteryLowAction, #GadgetBatteryCriticalPercent, #GadgetBatteryCriticalAction, #GadgetRestoreNormalPlanOnExit
      ScheduleBatterySettingsApply()

    Case #GadgetBatteryLogEnabled, #GadgetBatteryLimiterEnabled
      UpdateDependentSettingControls()
      ScheduleBatterySettingsApply()

    Case #GadgetBatteryLogMinutes, #GadgetBatteryRefreshSeconds, #GadgetBatteryMinPercent, #GadgetBatteryMaxPercent, #GadgetBatteryLimiterMaxPercent, #GadgetBatterySmoothingMinutes, #GadgetBatteryStartupDrain
      ScheduleBatterySettingsApply()

    Case #GadgetBatteryGraphHours, #GadgetBatteryGraphShowMarkers
      SaveBatteryGraphDisplaySettingsFromGui()
      DrawBatteryGraph()

    Case #GadgetPowerPilotAverageMinutes
      PowerPilotUseAverageMinutesFromGui(#True)
      SaveSettings()
      RefreshPowerPilotDrawDisplay()

    Case #GadgetProcessHandlingButton
      ShowProcessHandlingWindow()

    Case #GadgetBatteryCompareIdleMinutes, #GadgetBatteryCompareMeasureMinutes
      SaveBatteryCompareTimingFromGui()

    Case #GadgetBatteryStatsReset
      ResetBatteryStats()

    Case #GadgetLogOldest
      ShowLogPage(0, #False)
    Case #GadgetLogOlder
      ShowLogPage(gLogPageStart - #BatteryLogPageSize, #False)
    Case #GadgetLogNewer
      ShowLogPage(gLogPageStart + gLogPageCount, #False)
    Case #GadgetLogLatest
      ShowLogPage(0, #True)

    Case #GadgetBatteryAnalysisRefresh
      RefreshBatteryAnalysisNow()

    Case #GadgetLogShowAverage, #GadgetLogShowInstant, #GadgetLogShowWindows, #GadgetLogShowConnected, #GadgetLogShowPower, #GadgetLogShowScreen, #GadgetLogShowBrightness, #GadgetLogShowEvents
      SaveLogDisplaySettingsFromGui()

    Case #GadgetSettingsExport
      ExportSettings()

    Case #GadgetSettingsImport
      ImportSettings()

    Case #GadgetAboutOpenManual
      OpenManualDocument()

    Case #GadgetAboutOpenReadme
      OpenReadmeDocument()

    Case #GadgetAboutOpenLicense
      OpenLicenseDocument()

    Case #GadgetBatteryLogCopyRow
      CopyBatteryLogRow()

    Case #GadgetBatteryLogCopyAll
      CopyBatteryLogAll()

    Case #GadgetBatteryTestStart
      StartBatteryTestLog()

    Case #GadgetBatteryCompareTest
      StartBatteryCompareTest()

    Case #GadgetBatteryTestLenovo
      StartLenovoCalibrationReset()

    Case #GadgetBatteryTestEnd
      EndBatteryTestLog()

    Case #GadgetBatteryTestCopy
      CopyBatteryTestReport()

    Case #GadgetBatteryTestOpenReport
      OpenLatestBatteryTestReport()

    Case #GadgetBatteryLoadMinutes
      If EventType() = #PB_EventType_LostFocus
        ApplyBatteryCalibrationTargetMinutes(#True)
      EndIf

    Case #GadgetBatteryLoadStep
      StepBatteryCpuLoad()

    Case #GadgetBatteryLoadAuto
      ToggleAutoDrainTarget()

    Case #GadgetBatteryLoadTestMode
      SetBatteryDrainHelperTestMode(GetGadgetState(#GadgetBatteryLoadTestMode))

    Case #GadgetBatteryCompareCancel
      CancelBatteryCompareTest()

    Case #GadgetThemedNoticeOk
      If IsWindow(#WindowThemedNotice)
        CloseWindow(#WindowThemedNotice)
      EndIf

    Case #GadgetBatteryLoadStop
      StopBatteryCpuLoad()

    Case #GadgetHideToTray
      HideToTray()

    Case #GadgetExit
      ShutdownApp()
  EndSelect
EndProcedure

; Tray menu dispatcher.
Procedure HandleMenu(menu.i)
  Select menu
    Case #MenuOpen
      ShowFromTray()
      ProcedureReturn
    Case #MenuExit
      ShutdownApp()
    Case #MenuCommitBatteryLoadTarget
      If GetActiveGadget() = #GadgetBatteryLoadMinutes
        ApplyBatteryCalibrationTargetMinutes(#True)
      EndIf
      ProcedureReturn
  EndSelect
  RefreshPlanList()
  RefreshDisplay()
EndProcedure

; Native window callback catches power/session messages that PureBasic's normal
; event loop does not expose with enough detail for shutdown/sleep logging.
Procedure.i MainWindowCallback(hwnd.i, message.i, wParam.i, lParam.i)
  Protected resumeEvent$
  Protected screenEvent$
  Protected energySaverState.i
  Protected closeForAppRestart.i
  Protected *draw.DrawItemStruct
  Select message
    Case #WM_ENTERSIZEMOVE
      gSizingMainWindow = #True
    Case #WM_EXITSIZEMOVE
      ; A drag can queue many resize events. Lay out the final client area once.
      gSizingMainWindow = #False
      PostEvent(#PB_Event_SizeWindow, #WindowMain, 0)

    Case #WM_DRAWITEM
      *draw = lParam
      If *draw And IsGadget(#GadgetPanel) And *draw\hwndItem = GadgetID(#GadgetPanel)
        If DrawThemePanelTab(*draw)
          ProcedureReturn #True
        EndIf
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

    Case #WM_POWERPILOT_UPDATE_CLOSE
      ShutdownForUpdate()
      ProcedureReturn #True

    Case #WM_POWERPILOT_SHOW
      ShowFromTray()
      ProcedureReturn #True

    Case #WM_SETTINGCHANGE
      If gSettings\ThemeMode = #ThemeModeWindows And gThemeDarkActive <> WindowsAppsUseDarkTheme()
        ApplyAppThemeVisibleRefresh()
      EndIf

    Case #WM_POWERBROADCAST
      Select wParam
        Case #PBT_APMSUSPEND
          gLastSuspendTime = Date()
          WriteBatteryEvent("Sleep/Hibernate")

        Case #PBT_APMRESUMEAUTOMATIC, #PBT_APMRESUMESUSPEND, #PBT_APMRESUMECRITICAL
          resumeEvent$ = RecentResumeEventName()
          If resumeEvent$ <> ""
            WriteBatteryEvent(resumeEvent$)
          ElseIf gLastSuspendTime > 0 And Date() - gLastSuspendTime >= 7200
            WriteBatteryEvent("Return from hibernation")
          Else
            WriteBatteryEvent("Wake")
          EndIf
          gLastSuspendTime = 0
          RefreshBattery(#True)

        Case #PBT_APMPOWERSTATUSCHANGE
          If BatteryPowerStateChangedFromSystem()
            RefreshBattery(#True, #False, #True)
          EndIf

        Case #PBT_POWERSETTINGCHANGE
          screenEvent$ = ScreenEventFromPowerSetting(lParam)
          If screenEvent$ <> ""
            WriteBatteryScreenEvent(screenEvent$)
          EndIf
          energySaverState = EnergySaverStateFromPowerSetting(lParam)
          If energySaverState >= 0
            gBattery\EnergySaverOn = Bool(energySaverState Or WindowsEnergySaverPolicyActive() Or PowerPilotControlledEnergySaverActive())
            UpdateEnergySaverLogState(gBattery\EnergySaverOn)
            If gBattery\Valid
              AddBatteryGraphPoint(Date(), gBattery\Percent, gBattery\Connected, gBattery\Charging, gBattery\EnergySaverOn, gBattery\DisconnectedBattery, gBattery\RemainingMWh, gBattery\FullMWh, gBattery\DischargeRateMW, gBattery\ChargeRateMW, BatteryCurrentScreenOnKnown(), BatteryCurrentScreenOn(), gLastScreenBrightnessPercent)
              If BatteryGraphTabVisible()
                DrawBatteryGraph()
              EndIf
            EndIf
          EndIf
      EndSelect
      ProcedureReturn #True

    Case #WM_QUERYENDSESSION
      ; Restart Manager sends ENDSESSION_CLOSEAPP when setup/restart flows close
      ; the app. Those are app lifecycle rows, not PC shutdown rows.
      closeForAppRestart = Bool(lParam & #ENDSESSION_CLOSEAPP)
      If closeForAppRestart = #False
        WriteBatteryEvent("Shutdown requested")
      EndIf

    Case #WM_ENDSESSION
      closeForAppRestart = Bool(lParam & #ENDSESSION_CLOSEAPP)
      If wParam <> 0 And gShutdownLogged = #False
        If closeForAppRestart
          WriteBatteryAppEvent("PowerPilot update close")
        Else
          WriteBatteryEvent("Shutdown")
        EndIf
        gShutdownLogged = #True
      EndIf
  EndSelect
  ProcedureReturn #PB_ProcessPureBasicEvents
EndProcedure

; Shared periodic refresh body. The WindowTimer is the only periodic trigger;
; the cadence changes when the window is shown, hidden, or Battery Test is the
; selected tab. Keep slow work out of this routine unless it is gated, because
; this path runs for the lifetime of the tray app.
Procedure RunPeriodicRefresh()
  If gTrayReady = #False
    SetupTray()
    If gTrayReady
      RefreshActiveTimer()
    EndIf
  EndIf
  CaptureBatteryLogColumnWidths(#True)
  MonitorAutomaticPlans()
  RefreshBattery()
  RefreshPowerPilotDrawDisplay()
  RefreshDisplay()
EndProcedure

; Build all tabs in one place. The base size is dense on purpose; maximize
; scales the same tab layout for easier graph reading.
Procedure CreateMainWindow(showWindow.i, applyHiddenStartupSettings.i = #False)
  Protected flags.i = #PB_Window_SystemMenu | #PB_Window_MinimizeGadget | #PB_Window_MaximizeGadget | #PB_Window_SizeGadget | #PB_Window_ScreenCentered | #PB_Window_Invisible
  Protected activeLabel.i
  Protected modeLabel.i
  Protected lastActionLabel.i
  Protected displayHeader.i
  Protected acHeader.i
  Protected dcHeader.i
  Protected acCoolingHeader.i
  Protected dcCoolingHeader.i
  Protected batteryLabel.i
  Protected batterySettingsLabel.i
  Protected powerUseText$
  Protected idleText$
  Protected sectionHeader.i
  Protected aboutPurpose$
  Protected aboutOperation$
  Protected aboutData$
  Protected aboutVersion$
  Protected aboutBoundaries$
  Protected aboutTitle.i
  Protected aboutSubtitle.i
  ClearList(gUiBoldHwnds())
  gUiScale = 1.0
  OpenWindow(#WindowMain, 0, 0, #MainWindowBaseWidth, #MainWindowBaseHeight, #AppFullName$, flags)
  WindowBounds(#WindowMain, #MainWindowMinWidth, #MainWindowMinHeight, #PB_Ignore, #PB_Ignore)
  AddKeyboardShortcut(#WindowMain, #PB_Shortcut_Return, #MenuCommitBatteryLoadTarget)
  SetWindowCallback(@MainWindowCallback(), #WindowMain)
  RegisterDisplayPowerNotification(WindowID(#WindowMain))
  EnsureUiFonts()
  CreateTrayMenu()
  SetupTray()

  PanelGadget(#GadgetPanel, 12, 12, 736, 486)
  ApplyPanelTabSpacing()

  ; Overview tab: compact dashboard for the current plan, battery, hardware,
  ; PowerPilot cadence, and the latest full action message. Short action
  ; messages also go to the PowerPilot Log.
  AddGadgetItem(#GadgetPanel, -1, "Overview")
  BeginThemeTab()
  gIntroOverview = TextGadget(#PB_Any, 18, 14, 700, 22, "PowerPilot observes Windows power mode, keeps battery policy aligned, and logs what changes.")
  UseBoldFont(gIntroOverview)
  gFrameState = ThemedFrameGadget(18, 42, 700, 112, "Live State")
  activeLabel = TextGadget(#PB_Any, 34, 66, 92, 20, "Active plan:")
  TextGadget(#GadgetActivePlan, 132, 66, 210, 20, "")
  modeLabel = TextGadget(#PB_Any, 370, 66, 108, 20, "Windows mode:")
  TextGadget(#GadgetPowerSource, 486, 66, 216, 20, "")
  TextGadget(#PB_Any, 34, 94, 92, 20, "Battery:")
  TextGadget(#GadgetOverviewBatteryState, 132, 94, 210, 20, "Waiting...")
  TextGadget(#PB_Any, 370, 94, 108, 20, "Energy Saver:")
  TextGadget(#GadgetOverviewSaverState, 486, 94, 216, 20, "Waiting...")
  lastActionLabel = TextGadget(#PB_Any, 34, 122, 92, 20, "Latest action:")
  TextGadget(#GadgetLastAction, 132, 122, 570, 20, "")
  UseBoldFont(activeLabel)
  UseBoldFont(#GadgetActivePlan)
  UseBoldFont(modeLabel)
  UseBoldFont(#GadgetPowerSource)
  UseBoldFont(#GadgetOverviewBatteryState)
  UseBoldFont(#GadgetOverviewSaverState)
  UseBoldFont(lastActionLabel)
  gFrameProcessor = ThemedFrameGadget(18, 166, 700, 120, "Hardware")
  TextGadget(#GadgetCpuInfo, 34, 188, 430, 54, "Reading CPU...")
  TextGadget(#GadgetGpuInfo, 34, 246, 430, 34, "Reading GPU...")
  displayHeader = TextGadget(#PB_Any, 492, 188, 210, 20, "Display")
  TextGadget(#GadgetOverviewDisplay, 492, 214, 210, 58, "Waiting for display data.")
  UseBoldFont(displayHeader)
  gFrameOverviewBattery = ThemedFrameGadget(18, 298, 342, 154, "Battery Runtime")
  TextGadget(#GadgetOverviewRuntime, 34, 322, 310, 112, "Waiting for battery data.")
  gFrameStartup = ThemedFrameGadget(376, 298, 342, 154, "PowerPilot")
  TextGadget(#GadgetOverviewPowerPilot, 394, 322, 308, 42, "Waiting for app data.")
  CheckBoxGadget(#GadgetAutoStart, 394, 372, 150, 20, "Start with Windows")
  CheckBoxGadget(#GadgetKeepSettings, 552, 372, 140, 20, "Keep settings")
  CheckBoxGadget(#GadgetShowToolTips, 394, 400, 130, 20, "Show tips")
  CheckBoxGadget(#GadgetKeepScreenAwake, 552, 400, 144, 20, "Keep screen on")
  TextGadget(#PB_Any, 394, 430, 48, 20, "Theme:")
  ComboBoxGadget(#GadgetThemeMode, 446, 426, 96, 24)
  CheckBoxGadget(#GadgetBlankScreen, 552, 428, 156, 20, "Blank && stay on")

  ; Plans tab: fixed three-plan editor. Manual plan activation is intentionally
  ; not exposed; Windows power mode decides which plan is active.
  CloseGadgetList()
  AddGadgetItem(#GadgetPanel, -1, "Plans")
  BeginThemeTab()
  gIntroPlans = TextGadget(#PB_Any, 18, 14, 500, 22, "Choose PowerPilot plans or standard Windows plans.")
  UseBoldFont(gIntroPlans)
  CheckBoxGadget(#GadgetUsePowerPilotPlans, 540, 14, 178, 22, "Use PowerPilot plans")
  CanvasGadget(#GadgetPlanFollowBusy, 540, 14, 22, 22)
  HideGadget(#GadgetPlanFollowBusy, #True)
  gFrameManagedPlans = ThemedFrameGadget(18, 40, 700, 134, "PowerPilot Plans")
  TextGadget(#GadgetPlanListHeaderPlan, 38, 62, 172, 18, "Plan")
  TextGadget(#GadgetPlanListHeaderInstalled, 210, 62, 78, 18, "Installed")
  TextGadget(#GadgetPlanListHeaderPurpose, 288, 62, 414, 18, "Purpose")
  UseBoldFont(#GadgetPlanListHeaderPlan)
  UseBoldFont(#GadgetPlanListHeaderInstalled)
  UseBoldFont(#GadgetPlanListHeaderPurpose)
  ListIconGadget(#GadgetPlanList, 34, 82, 668, 78, "Plan", 176, #PB_ListIcon_FullRowSelect | #PB_ListIcon_AlwaysShowSelection)
  AddGadgetColumn(#GadgetPlanList, 1, "Installed", 70)
  AddGadgetColumn(#GadgetPlanList, 2, "Purpose", 395)
  HidePlanListNativeHeader()

  gFramePlanSettings = ThemedFrameGadget(18, 190, 700, 216, "Plan Tuning")
  TextGadget(#GadgetPlanLabelNote, 34, 212, 64, 20, "Note:")
  StringGadget(#GadgetPlanSummary, 104, 208, 598, 22, "")
  TextGadget(#GadgetPlanHeaderAc, 154, 238, 110, 20, "Plugged in")
  TextGadget(#GadgetPlanHeaderDc, 318, 238, 110, 20, "Battery")
  UseBoldFont(#GadgetPlanHeaderAc)
  UseBoldFont(#GadgetPlanHeaderDc)
  TextGadget(#GadgetPlanLabelEnergy, 34, 262, 86, 20, "Energy:")
  SpinGadget(#GadgetPlanAcEpp, 154, 258, 72, 22, 0, 100, #PB_Spin_Numeric)
  SpinGadget(#GadgetPlanDcEpp, 318, 258, 72, 22, 0, 100, #PB_Spin_Numeric)
  TextGadget(#GadgetPlanLabelBoost, 34, 286, 86, 20, "CPU boost:")
  ComboBoxGadget(#GadgetPlanAcBoost, 154, 282, 132, 22)
  ComboBoxGadget(#GadgetPlanDcBoost, 318, 282, 132, 22)
  TextGadget(#GadgetPlanLabelMaxCpu, 34, 310, 86, 20, "Max CPU:")
  SpinGadget(#GadgetPlanAcState, 154, 306, 72, 22, 1, 100, #PB_Spin_Numeric)
  SpinGadget(#GadgetPlanDcState, 318, 306, 72, 22, 1, 100, #PB_Spin_Numeric)
  TextGadget(#GadgetPlanLabelFreq, 34, 334, 86, 20, "CPU MHz cap:")
  SpinGadget(#GadgetPlanAcFreq, 154, 330, 72, 22, 0, 6000, #PB_Spin_Numeric)
  SpinGadget(#GadgetPlanDcFreq, 318, 330, 72, 22, 0, 6000, #PB_Spin_Numeric)
  TextGadget(#GadgetPlanLabelCooling, 458, 262, 64, 20, "Cooling:")
  TextGadget(#GadgetPlanHeaderCoolingAc, 528, 238, 80, 20, "Plugged in")
  TextGadget(#GadgetPlanHeaderCoolingDc, 618, 238, 80, 20, "Battery")
  UseBoldFont(#GadgetPlanHeaderCoolingAc)
  UseBoldFont(#GadgetPlanHeaderCoolingDc)
  ComboBoxGadget(#GadgetPlanAcCooling, 528, 258, 80, 22)
  ComboBoxGadget(#GadgetPlanDcCooling, 618, 258, 80, 22)
  ButtonGadget(#GadgetPlanSave, 528, 358, 80, 26, "Save plan")
  ButtonGadget(#GadgetPlanReset, 618, 358, 80, 26, "Defaults")

  ; Battery Saver tab: Windows battery/energy-saver policy plus PowerPilot's
  ; runtime saver behavior. Values are written to PowerPilot-owned plans.
  CloseGadgetList()
  AddGadgetItem(#GadgetPanel, -1, "Battery Saver")
  BeginThemeTab()
  gFrameEnergySaver = ThemedFrameGadget(18, 18, 340, 142, "Energy Saver")
  TextGadget(#GadgetEnergySaverSectionLabel, 34, 42, 308, 20, "Windows policy")
  UseBoldFont(#GadgetEnergySaverSectionLabel)
  TextGadget(#GadgetEnergySaverModeLabel, 34, 70, 108, 20, "Mode:")
  ComboBoxGadget(#GadgetEnergySaverMode, 154, 66, 174, 22)
  TextGadget(#GadgetEnergySaverThresholdLabel, 34, 102, 108, 20, "Turn on at:")
  SpinGadget(#GadgetEnergySaverThreshold, 154, 98, 70, 22, 0, 100, #PB_Spin_Numeric)
  TextGadget(#GadgetEnergySaverThresholdPercent, 230, 102, 24, 20, "%")
  CheckBoxGadget(#GadgetEnergySaverBrightnessEnabled, 34, 134, 108, 20, "Brightness:")
  SpinGadget(#GadgetEnergySaverBrightness, 154, 130, 70, 22, 0, 100, #PB_Spin_Numeric)
  TextGadget(#GadgetEnergySaverBrightnessPercent, 230, 134, 24, 20, "%")

  ThemedFrameGadget(378, 18, 340, 142, "Runtime Saver")
  sectionHeader = TextGadget(#PB_Any, 394, 42, 308, 20, "While running")
  UseBoldFont(sectionHeader)
  CheckBoxGadget(#GadgetThrottleMaintenance, 394, 70, 150, 20, "Throttle background")
  CheckBoxGadget(#GadgetDeepIdleSaver, 552, 70, 140, 20, "Deep idle saver")
  CheckBoxGadget(#GadgetRestoreNormalPlanOnExit, 394, 102, 260, 20, "Restore normal plan on exit")

  gFrameLowBatteryGuard = ThemedFrameGadget(18, 180, 700, 158, "Low Battery Guard")
  TextGadget(#GadgetBatteryGuardSectionLabel, 34, 204, 420, 20, "Windows thresholds")
  UseBoldFont(#GadgetBatteryGuardSectionLabel)
  CheckBoxGadget(#GadgetBatteryFollowWindowsLevels, 494, 204, 190, 20, "Follow Windows levels")
  TextGadget(#GadgetBatteryLowWarningLabel, 34, 236, 92, 20, "Low warning:")
  SpinGadget(#GadgetBatteryLowWarningPercent, 132, 232, 64, 22, 1, 100, #PB_Spin_Numeric)
  TextGadget(#GadgetBatteryLowWarningPercentLabel, 202, 236, 24, 20, "%")
  TextGadget(#GadgetBatteryCriticalLabel, 264, 236, 86, 20, "Critical:")
  SpinGadget(#GadgetBatteryCriticalPercent, 352, 232, 64, 22, 1, 99, #PB_Spin_Numeric)
  TextGadget(#GadgetBatteryCriticalPercentLabel, 422, 236, 24, 20, "%")
  TextGadget(#GadgetBatteryReserveLabel, 494, 236, 70, 20, "Reserve:")
  SpinGadget(#GadgetBatteryReservePercent, 574, 232, 64, 22, 0, 100, #PB_Spin_Numeric)
  TextGadget(#GadgetBatteryReservePercentLabel, 644, 236, 24, 20, "%")
  TextGadget(#GadgetBatteryLowActionLabel, 34, 270, 190, 20, "Low action:")
  ComboBoxGadget(#GadgetBatteryLowAction, 34, 292, 190, 22)
  TextGadget(#GadgetBatteryCriticalActionLabel, 264, 270, 190, 20, "Critical action:")
  ComboBoxGadget(#GadgetBatteryCriticalAction, 264, 292, 190, 22)
  TextGadget(#GadgetBatteryReserveActionNote, 494, 292, 190, 22, "Warning only")
  TextGadget(#GadgetBatteryReserveHelper, 34, 314, 668, 20, "Reserve has no separate action; Low and Critical handle Windows actions.")

  ThemedFrameGadget(18, 356, 700, 92, "Summary")
  TextGadget(#GadgetBatterySaverSummary, 34, 380, 668, 54, "Battery Saver summary appears here.")

  ; PowerPilot Log tab with paged history and multi-row copy.
  CloseGadgetList()
  AddGadgetItem(#GadgetPanel, -1, "PowerPilot Log")
  BeginThemeTab()
  gFrameBatterySettings = ThemedFrameGadget(18, 18, 700, 130, "Sampling and Estimates")
  CheckBoxGadget(#GadgetBatteryLogEnabled, 34, 44, 128, 20, "Log samples")
  TextGadget(#GadgetBatteryLogEveryLabel, 272, 46, 116, 20, "Log every:", #PB_Text_Right)
  SpinGadget(#GadgetBatteryLogMinutes, 394, 42, 70, 22, 1, 1440, #PB_Spin_Numeric)
  TextGadget(#GadgetBatteryLogEveryUnit, 470, 46, 48, 20, "min")
  TextGadget(#PB_Any, 492, 46, 122, 20, "Read every:", #PB_Text_Right)
  SpinGadget(#GadgetBatteryRefreshSeconds, 620, 42, 70, 22, 5, 3600, #PB_Spin_Numeric)
  TextGadget(#PB_Any, 694, 46, 24, 20, "sec")

  TextGadget(#PB_Any, 34, 80, 112, 20, "Empty at:", #PB_Text_Right)
  SpinGadget(#GadgetBatteryMinPercent, 154, 76, 70, 22, 0, 99, #PB_Spin_Numeric)
  TextGadget(#PB_Any, 230, 80, 24, 20, "%")
  TextGadget(#PB_Any, 272, 80, 116, 20, "Full at:", #PB_Text_Right)
  SpinGadget(#GadgetBatteryMaxPercent, 394, 76, 70, 22, 2, 100, #PB_Spin_Numeric)
  TextGadget(#PB_Any, 470, 80, 24, 20, "%")
  CheckBoxGadget(#GadgetBatteryLimiterEnabled, 492, 78, 122, 20, "Use charge limit")
  SpinGadget(#GadgetBatteryLimiterMaxPercent, 620, 76, 70, 22, 2, 100, #PB_Spin_Numeric)
  TextGadget(#GadgetBatteryLimiterPercentLabel, 694, 80, 24, 20, "%")

  TextGadget(#PB_Any, 34, 116, 112, 20, "Average window:", #PB_Text_Right)
  SpinGadget(#GadgetBatterySmoothingMinutes, 154, 112, 70, 22, 5, 240, #PB_Spin_Numeric)
  TextGadget(#PB_Any, 230, 116, 42, 20, "min")
  TextGadget(#PB_Any, 272, 116, 116, 20, "Startup drain:", #PB_Text_Right)
  SpinGadget(#GadgetBatteryStartupDrain, 394, 112, 70, 22, 1, 100, #PB_Spin_Numeric)
  TextGadget(#PB_Any, 470, 116, 48, 20, "%/h")
  ButtonGadget(#GadgetBatteryStatsReset, 584, 110, 104, 26, "Reset log")

  ThemedFrameGadget(18, 160, 700, 292, "Retained Log")
  ListIconGadget(#GadgetBatteryLogPreview, 34, 184, 668, 226, "Timestamp", BatteryLogColumnWidth(0), #PB_ListIcon_FullRowSelect | #PB_ListIcon_MultiSelect | #LVS_OWNERDATA)
  AddGadgetColumn(#GadgetBatteryLogPreview, 1, "Battery %", BatteryLogColumnWidth(1))
  AddGadgetColumn(#GadgetBatteryLogPreview, 2, "Avg time", BatteryLogColumnWidth(2))
  AddGadgetColumn(#GadgetBatteryLogPreview, 3, "Instant time", BatteryLogColumnWidth(3))
  AddGadgetColumn(#GadgetBatteryLogPreview, 4, "Win time", BatteryLogColumnWidth(4))
  AddGadgetColumn(#GadgetBatteryLogPreview, 5, "Now rate", BatteryLogColumnWidth(5))
  AddGadgetColumn(#GadgetBatteryLogPreview, 6, "Plugged in", BatteryLogColumnWidth(6))
  AddGadgetColumn(#GadgetBatteryLogPreview, 7, "Batt W", BatteryLogColumnWidth(7))
  AddGadgetColumn(#GadgetBatteryLogPreview, 8, "Screen", BatteryLogColumnWidth(8))
  AddGadgetColumn(#GadgetBatteryLogPreview, 9, "Laptop %", BatteryLogColumnWidth(9))
  ButtonGadget(#GadgetLogOldest, 34, 420, 66, 24, "Oldest")
  ButtonGadget(#GadgetLogOlder, 106, 420, 66, 24, "Older")
  ButtonGadget(#GadgetLogNewer, 178, 420, 66, 24, "Newer")
  ButtonGadget(#GadgetLogLatest, 250, 420, 66, 24, "Latest")
  TextGadget(#GadgetLogRange, 324, 424, 186, 20, "No rows")
  ButtonGadget(#GadgetBatteryLogCopyRow, 514, 420, 86, 24, "Copy rows")
  ButtonGadget(#GadgetBatteryLogCopyAll, 608, 420, 94, 24, "Copy CSV")

  ; Battery Graph tab: live telemetry and the large gliding percent graph.
  CloseGadgetList()
  AddGadgetItem(#GadgetPanel, -1, "Battery Graph")
  BeginThemeTab()
  gFrameBatteryStatus = ThemedFrameGadget(18, 18, 328, 180, "Live Status")
  batteryLabel = TextGadget(#PB_Any, 34, 40, 140, 17, "Battery:")
  TextGadget(#GadgetBatteryPercent, 178, 40, 138, 17, "Reading...")
  TextGadget(#PB_Any, 34, 59, 140, 17, "State:")
  TextGadget(#GadgetBatteryConnection, 178, 59, 154, 17, "")
  TextGadget(#GadgetBatteryCharging, 0, 0, 1, 1, "")
  HideGadget(#GadgetBatteryCharging, #True)
  TextGadget(#PB_Any, 34, 78, 140, 17, "Remaining:")
  TextGadget(#GadgetBatteryCapacity, 178, 78, 154, 17, "")
  TextGadget(#PB_Any, 34, 97, 140, 17, "Battery draw:")
  TextGadget(#GadgetBatteryRates, 178, 97, 154, 17, "")
  TextGadget(#PB_Any, 34, 116, 140, 17, "Voltage:")
  TextGadget(#GadgetBatteryVoltage, 178, 116, 154, 17, "")
  TextGadget(#PB_Any, 34, 143, 140, 17, "App use:")
  TextGadget(#GadgetPowerPilotDraw, 178, 143, 154, 17, "Sampling 60s")
  TextGadget(#PB_Any, 34, 162, 66, 17, "Avg use:")
  SpinGadget(#GadgetPowerPilotAverageMinutes, 104, 160, 42, 22, #PowerPilotUseAverageMinMinutes, #PowerPilotUseAverageMaxMinutes, #PB_Spin_Numeric)
  TextGadget(#PB_Any, 150, 162, 24, 17, "min")
  TextGadget(#GadgetPowerPilotDrawAverage, 178, 162, 154, 17, "Sampling")
  UseBoldFont(batteryLabel)
  UseBoldFont(#GadgetBatteryPercent)

  gFrameBatteryEstimate = ThemedFrameGadget(368, 18, 350, 180, "Time Estimates")
  TextGadget(#PB_Any, 384, 40, 112, 17, "Average:")
  TextGadget(#GadgetBatteryEstimate, 502, 40, 186, 17, "")
  TextGadget(#PB_Any, 384, 59, 112, 17, "Now:")
  TextGadget(#GadgetBatteryInstantEstimate, 502, 59, 186, 17, "")
  TextGadget(#PB_Any, 384, 78, 112, 17, "Windows:")
  TextGadget(#GadgetBatteryRuntime, 502, 78, 186, 17, "")
  TextGadget(#PB_Any, 384, 97, 112, 17, "Full run:")
  TextGadget(#GadgetBatteryFullEstimate, 502, 97, 186, 17, "")
  TextGadget(#PB_Any, 384, 116, 112, 17, "Wear:")
  TextGadget(#GadgetBatteryWear, 502, 116, 186, 17, "")
  TextGadget(#PB_Any, 384, 135, 112, 17, "As-new run:")
  TextGadget(#GadgetBatteryNominalEstimate, 502, 135, 186, 17, "")
  TextGadget(#PB_Any, 384, 154, 112, 17, "Capacity:")
  TextGadget(#GadgetBatteryMaxCapacity, 502, 154, 186, 17, "")
  TextGadget(#PB_Any, 384, 173, 112, 17, "Cycle count:")
  TextGadget(#GadgetBatteryCycle, 502, 173, 186, 17, "")

  gFrameBatteryGraph = ThemedFrameGadget(18, 204, 700, 250, BatteryGraphWindowTitle())
  CheckBoxGadget(#GadgetBatteryGraphShowMarkers, 34, 428, 150, 20, "Markers")
  TextGadget(#PB_Any, 478, 428, 112, 20, "History:", #PB_Text_Right)
  ComboBoxGadget(#GadgetBatteryGraphHours, 598, 426, 88, 24)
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
  CanvasGadget(#GadgetBatteryGraph, 34, 226, 668, 196)

  ; Battery Stats tab: derived summaries and display/export controls.
  CloseGadgetList()
  AddGadgetItem(#GadgetPanel, -1, "Battery Stats")
  BeginThemeTab()
  ThemedFrameGadget(18, 18, 340, 92, "Latest Event")
  TextGadget(#GadgetBatterySessionSummary, 34, 42, 308, 54, "No sleep, wake, shutdown, or startup event yet.")
  ThemedFrameGadget(378, 18, 340, 92, "Sleep/Off Loss")
  TextGadget(#GadgetBatteryOffLossSummary, 394, 42, 308, 54, "No sleep, hibernate, shutdown, or missing-sample battery loss yet.")
  ThemedFrameGadget(18, 124, 700, 112, "Today")
  TextGadget(#GadgetBatteryDailySummary, 34, 148, 668, 74, "Waiting for battery samples.")
  ThemedFrameGadget(18, 254, 340, 194, "Visible Log Columns")
  CheckBoxGadget(#GadgetLogShowAverage, 40, 286, 84, 20, "Avg time")
  CheckBoxGadget(#GadgetLogShowInstant, 154, 286, 96, 20, "Now/rate")
  CheckBoxGadget(#GadgetLogShowWindows, 268, 286, 84, 20, "Win time")
  CheckBoxGadget(#GadgetLogShowConnected, 40, 314, 100, 20, "Plugged in")
  CheckBoxGadget(#GadgetLogShowPower, 154, 314, 84, 20, "Batt W")
  CheckBoxGadget(#GadgetLogShowBrightness, 268, 314, 84, 20, "Laptop %")
  CheckBoxGadget(#GadgetLogShowScreen, 40, 342, 84, 20, "Screen")
  CheckBoxGadget(#GadgetLogShowEvents, 154, 342, 84, 20, "Markers")
  sectionHeader = TextGadget(#PB_Any, 34, 372, 308, 18, "Display only")
  UseBoldFont(sectionHeader)
  TextGadget(#PB_Any, 34, 396, 308, 16, "Copy CSV includes all columns.")
  ButtonGadget(#GadgetSettingsExport, 40, 418, 126, 24, "Export settings")
  ButtonGadget(#GadgetSettingsImport, 190, 418, 126, 24, "Import settings")
  ThemedFrameGadget(378, 254, 340, 194, "Battery Analysis")
  TextGadget(#GadgetBatteryAnalysisSummary, 394, 278, 308, 132, "Waiting for retained battery rows.")
  ButtonGadget(#GadgetBatteryAnalysisRefresh, 476, 418, 144, 24, "Refresh analysis")

  ; Power Use tab: show the compact PP Power Use row without crowding the live
  ; battery panel. Method details live in README/FUNCTION_MAP.
  CloseGadgetList()
  AddGadgetItem(#GadgetPanel, -1, "Power Use")
  BeginThemeTab()
  ThemedFrameGadget(18, 18, 340, 174, "App Battery Cost")
  sectionHeader = TextGadget(#PB_Any, 34, 42, 308, 20, "Last 60s + Average")
  UseBoldFont(sectionHeader)
  TextGadget(#GadgetPowerUseSummary, 34, 68, 308, 96, "Waiting for 60 seconds of app CPU samples.")
  ThemedFrameGadget(378, 18, 340, 174, "Battery Source")
  sectionHeader = TextGadget(#PB_Any, 394, 42, 308, 20, "Current read path")
  UseBoldFont(sectionHeader)
  TextGadget(#GadgetPowerUseStatus, 394, 68, 308, 96, "Battery source appears after the first read.")
  powerUseText$ = "- App power draw estimates this app's battery use." + #CRLF$
  powerUseText$ + "- Full-to-empty cost converts that draw into runtime seconds." + #CRLF$
  powerUseText$ + "- 0.00 mW is normal when plugged in, idle, or missing watts." + #CRLF$
  powerUseText$ + "- This is not a hardware power meter."
  idleText$ = "- Compare against your best log rows at the same brightness." + #CRLF$
  idleText$ + "- If both plans are 1 W+ high, suspect platform/display idle drift." + #CRLF$
  idleText$ + "- Reboot, wait idle, then run Battery Test > Compare." + #CRLF$
  idleText$ + "- Check screen, Energy Saver, update, and app rows."
  ThemedFrameGadget(18, 210, 340, 238, "Reading the Estimate")
  sectionHeader = TextGadget(#PB_Any, 34, 234, 308, 20, "Meaning")
  UseBoldFont(sectionHeader)
  TextGadget(#GadgetPowerUseInterpretation, 34, 262, 308, 154, powerUseText$)
  ThemedFrameGadget(378, 210, 340, 238, "Idle Checks")
  sectionHeader = TextGadget(#PB_Any, 394, 234, 308, 20, "What to compare")
  UseBoldFont(sectionHeader)
  TextGadget(#GadgetPowerUseIdleChecklist, 394, 262, 308, 126, idleText$)
  ButtonGadget(#GadgetProcessHandlingButton, 576, 418, 126, 24, "Processes")

  ; Battery Test tab: live calibration/test observer. It records what Windows
  ; reports, including plugged-in discharging states used by vendor calibration.
  CloseGadgetList()
  AddGadgetItem(#GadgetPanel, -1, "Battery Test")
  BeginThemeTab()
  ThemedFrameGadget(18, 18, 340, 224, "Workflow")
  sectionHeader = TextGadget(#PB_Any, 34, 42, 308, 18, "Choose what to record")
  UseBoldFont(sectionHeader)
  TextGadget(#PB_Any, 34, 64, 308, 34, "Monitor watches. Manual is unplug-only. Compare tests Windows vs PowerPilot plans.")
  TextGadget(#PB_Any, 34, 104, 58, 18, "Mode:")
  TextGadget(#GadgetBatteryTestMode, 98, 104, 230, 18, "Monitor")
  TextGadget(#PB_Any, 34, 128, 58, 18, "Phase:")
  TextGadget(#GadgetBatteryTestPhase, 98, 128, 104, 18, "Idle")
  TextGadget(#PB_Any, 214, 128, 64, 18, "Elapsed:")
  TextGadget(#GadgetBatteryTestElapsed, 282, 128, 60, 18, "0h 00m")
  TextGadget(#GadgetBatteryCompareIdleLabel, 34, 154, 56, 18, "Settle:")
  SpinGadget(#GadgetBatteryCompareIdleMinutes, 94, 150, 58, 22, #BatteryCompareMinIdleMinutes, #BatteryCompareMaxIdleMinutes, #PB_Spin_Numeric)
  TextGadget(#GadgetBatteryCompareIdleUnit, 158, 154, 22, 18, "min")
  TextGadget(#GadgetBatteryCompareMeasureLabel, 184, 154, 58, 18, "Record:")
  SpinGadget(#GadgetBatteryCompareMeasureMinutes, 246, 150, 58, 22, #BatteryCompareMinMeasureMinutes, #BatteryCompareMaxMeasureMinutes, #PB_Spin_Numeric)
  TextGadget(#GadgetBatteryCompareMeasureUnit, 310, 154, 22, 18, "min")
  ButtonGadget(#GadgetBatteryTestStart, 34, 184, 92, 24, "Manual")
  ButtonGadget(#GadgetBatteryCompareTest, 136, 184, 92, 24, "Compare")
  ButtonGadget(#GadgetBatteryTestLenovo, 34, 212, 92, 24, "Calibration")
  ButtonGadget(#GadgetBatteryTestEnd, 136, 212, 92, 24, "End")

  ThemedFrameGadget(378, 18, 340, 174, "Live Windows Readings")
  sectionHeader = TextGadget(#PB_Any, 394, 42, 308, 18, "Updates every second on this tab")
  UseBoldFont(sectionHeader)
  TextGadget(#PB_Any, 394, 66, 128, 18, "Battery:")
  TextGadget(#GadgetBatteryTestPercent, 528, 66, 174, 18, "Unknown")
  TextGadget(#PB_Any, 394, 90, 128, 18, "Remaining:")
  TextGadget(#GadgetBatteryTestRemaining, 528, 90, 174, 18, "Unknown")
  TextGadget(#PB_Any, 394, 114, 128, 18, "Watts:")
  TextGadget(#GadgetBatteryTestWatts, 528, 114, 174, 18, "Unknown")
  TextGadget(#PB_Any, 394, 138, 128, 18, "Estimate:")
  TextGadget(#GadgetBatteryTestEstimate, 528, 138, 174, 18, "Unknown")
  TextGadget(#GadgetBatteryTestGuide, 394, 162, 308, 20, "Next: click Manual test, Calibration, or just monitor.")

  ThemedFrameGadget(18, 252, 340, 196, "Report and Log")
  sectionHeader = TextGadget(#PB_Any, 34, 276, 308, 18, "What gets saved")
  UseBoldFont(sectionHeader)
  TextGadget(#PB_Any, 34, 298, 308, 30, "PowerPilot writes BATTERY TEST rows. End freezes a report; Open report uses the latest saved file.")
  ButtonGadget(#GadgetBatteryTestOpenReport, 102, 334, 104, 24, "Open report")
  ButtonGadget(#GadgetBatteryTestCopy, 224, 334, 104, 24, "Copy report")
  TextGadget(#GadgetBatteryTestSummary, 34, 368, 308, 70, "Monitor mode: no test is running.")

  ThemedFrameGadget(378, 210, 340, 238, "Calibration Drain Helper")
  sectionHeader = TextGadget(#PB_Any, 394, 234, 308, 18, "Auto uses CPU load during calibration")
  UseBoldFont(sectionHeader)
  TextGadget(#PB_Any, 394, 256, 308, 34, "Auto adjusts local CPU load to aim for the target time, then stops when charging starts.")
  TextGadget(#PB_Any, 394, 306, 86, 18, "Target min:")
  SpinGadget(#GadgetBatteryLoadMinutes, 492, 302, 82, 22, 15, 720, #PB_Spin_Numeric)
  SetGadgetState(#GadgetBatteryLoadMinutes, ClampInt(gSettings\BatteryCalibrationDrainMinutes, 15, 720))
  ButtonGadget(#GadgetBatteryLoadAuto, 602, 300, 100, 26, "Auto")
  TextGadget(#GadgetBatteryLoadAutoStatus, 394, 336, 308, 18, "Auto off")
  TextGadget(#PB_Any, 394, 362, 78, 18, "Load:")
  TextGadget(#GadgetBatteryLoadStatus, 482, 362, 220, 18, "Off")
  CheckBoxGadget(#GadgetBatteryLoadTestMode, 394, 390, 140, 22, "Test mode")
  TextGadget(#GadgetBatteryLoadNote, 394, 418, 308, 24, "Test mode writes extra controller rows for tuning.")

  ; About tab: concise in-app identity, license, privacy, and operating model.
  CloseGadgetList()
  AddGadgetItem(#GadgetPanel, -1, "About")
  BeginThemeTab()
  aboutPurpose$ = "Local tray app for power plans, battery history, screen events, and CSV export."
  ThemedFrameGadget(18, 18, 700, 84, "PowerPilot")
  aboutTitle = TextGadget(#PB_Any, 34, 42, 668, 20, #AppFullName$, #PB_Text_Center)
  aboutSubtitle = TextGadget(#GadgetAboutPurpose, 34, 66, 668, 28, aboutPurpose$, #PB_Text_Center)
  UseBoldFont(aboutTitle)

  aboutOperation$ = "Windows power mode chooses the plan:" + #CRLF$
  aboutOperation$ + "- Best performance -> PowerPilot Maximum" + #CRLF$
  aboutOperation$ + "- Balanced -> PowerPilot Balanced" + #CRLF$
  aboutOperation$ + "- Best power efficiency -> PowerPilot Battery" + #CRLF$
  aboutOperation$ + "- Edit values on Plans; choose mode in Windows."
  ThemedFrameGadget(18, 118, 340, 120, "Plan Follow")
  TextGadget(#GadgetAboutOperation, 34, 142, 308, 78, aboutOperation$)

  aboutData$ = "- Battery percent, time, watts, and plug state." + #CRLF$
  aboutData$ + "- Screen state, brightness, Energy Saver, power events, and app rows."
  ThemedFrameGadget(378, 118, 340, 120, "Logged Data")
  TextGadget(#GadgetAboutData, 394, 142, 308, 78, aboutData$)

  aboutVersion$ = "- Reads local Windows power, battery, display, CPU, and brightness data." + #CRLF$
  aboutVersion$ + "- Writes local settings, retained log rows, and owned plan values." + #CRLF$
  aboutVersion$ + "- Sends nothing by itself."
  ThemedFrameGadget(18, 252, 340, 120, "Local Data")
  TextGadget(#GadgetAboutVersion, 34, 276, 308, 78, aboutVersion$)

  aboutBoundaries$ = "- Store developer: Dofta." + #CRLF$
  aboutBoundaries$ + "- Copyright: Dofta. MIT License." + #CRLF$
  aboutBoundaries$ + "- Manual, README, and LICENSE bundled."
  ThemedFrameGadget(378, 252, 340, 120, "Files")
  TextGadget(#GadgetAboutLicense, 394, 276, 308, 50, aboutBoundaries$)
  ButtonGadget(#GadgetAboutOpenManual, 394, 334, 98, 26, "USER MANUAL")
  ButtonGadget(#GadgetAboutOpenReadme, 502, 334, 92, 26, "README")
  ButtonGadget(#GadgetAboutOpenLicense, 604, 334, 98, 26, "LICENSE")

  aboutBoundaries$ = "PowerPilot does not measure CPU package watts, display watts, fan power, temperature, Wi-Fi, storage, GPU load, or other apps." + #CRLF$
  aboutBoundaries$ + "Power Use estimates only this app's battery cost; it is not a hardware meter."
  ThemedFrameGadget(18, 380, 700, 72, "Important Boundaries")
  TextGadget(#GadgetAboutBoundaries, 34, 406, 668, 40, aboutBoundaries$, #PB_Text_Center)
  CloseGadgetList()
  CloseGadgetList()

  CanvasGadget(#GadgetDarkTabBar, 12, 12, 736, 28)
  CanvasGadget(#GadgetDarkPanelTopBorder, 12, 39, 736, 1)
  CanvasGadget(#GadgetDarkPanelLeftBorder, 12, 39, 1, 459)
  CanvasGadget(#GadgetDarkPanelRightBorder, 747, 39, 1, 459)
  CanvasGadget(#GadgetDarkPanelBottomBorder, 12, 497, 736, 1)
  ButtonGadget(#GadgetHideToTray, 14, 512, 96, 28, "Hide")
  ButtonGadget(#GadgetExit, 650, 512, 96, 28, "Exit")
  StoreUiBaseLayout()
  ApplyMainWindowLayoutScale()

  AddGadgetItem(#GadgetPlanAcBoost, -1, "Disabled")
  AddGadgetItem(#GadgetPlanAcBoost, -1, "Enabled")
  AddGadgetItem(#GadgetPlanAcBoost, -1, "Aggressive")
  AddGadgetItem(#GadgetPlanAcBoost, -1, "Efficient")
  AddGadgetItem(#GadgetPlanAcBoost, -1, "Eff. Aggressive")
  AddGadgetItem(#GadgetPlanAcBoost, -1, "Aggressive @ base")
  AddGadgetItem(#GadgetPlanAcBoost, -1, "Eff. Agg. @ base")
  AddGadgetItem(#GadgetPlanDcBoost, -1, "Disabled")
  AddGadgetItem(#GadgetPlanDcBoost, -1, "Enabled")
  AddGadgetItem(#GadgetPlanDcBoost, -1, "Aggressive")
  AddGadgetItem(#GadgetPlanDcBoost, -1, "Efficient")
  AddGadgetItem(#GadgetPlanDcBoost, -1, "Eff. Aggressive")
  AddGadgetItem(#GadgetPlanDcBoost, -1, "Aggressive @ base")
  AddGadgetItem(#GadgetPlanDcBoost, -1, "Eff. Agg. @ base")
  AddGadgetItem(#GadgetPlanAcCooling, -1, "Passive")
  AddGadgetItem(#GadgetPlanAcCooling, -1, "Active")
  AddGadgetItem(#GadgetPlanDcCooling, -1, "Passive")
  AddGadgetItem(#GadgetPlanDcCooling, -1, "Active")
  AddGadgetItem(#GadgetEnergySaverMode, -1, "Follow Windows")
  AddGadgetItem(#GadgetEnergySaverMode, -1, "Automatic threshold")
  AddGadgetItem(#GadgetEnergySaverMode, -1, "Battery plan always")
  AddGadgetItem(#GadgetThemeMode, -1, "Windows")
  AddGadgetItem(#GadgetThemeMode, -1, "Light")
  AddGadgetItem(#GadgetThemeMode, -1, "Dark")
  AddGadgetItem(#GadgetBatteryLowAction, -1, "Follow Windows")
  AddGadgetItem(#GadgetBatteryLowAction, -1, "Do nothing")
  AddGadgetItem(#GadgetBatteryLowAction, -1, "Sleep")
  AddGadgetItem(#GadgetBatteryLowAction, -1, "Hibernate")
  AddGadgetItem(#GadgetBatteryLowAction, -1, "Shut down")
  AddGadgetItem(#GadgetBatteryCriticalAction, -1, "Follow Windows")
  AddGadgetItem(#GadgetBatteryCriticalAction, -1, "Do nothing")
  AddGadgetItem(#GadgetBatteryCriticalAction, -1, "Sleep")
  AddGadgetItem(#GadgetBatteryCriticalAction, -1, "Hibernate")
  AddGadgetItem(#GadgetBatteryCriticalAction, -1, "Shut down")

  ; Startup order matters: settings first, then power-event cleanup/logging,
  ; learned drain, retained graph reload, live battery refresh, and plan follow.
  ApplySettingsToGui()
  ApplyMainWindowLayoutScale()
  LogStartupPowerEvents()
  AutoSetInitialBatteryDrainFromLog()
  SetGadgetState(#GadgetBatteryStartupDrain, ClampInt(gSettings\BatteryStartupDrainPctPerHour, 1, 100))
  ApplyScreenAwakeRuntime(#False)
  WriteBatteryAppEvent("PowerPilot start")
  CleanupOldPowerPilotVersions(#False, #True)
  LoadBatteryGraphFromLog()
  If applyHiddenStartupSettings
    If ApplyHiddenStartupSettings()
      LogAction("Hidden startup settings applied.")
    Else
      LogAction("Hidden startup settings refresh failed.")
    EndIf
  EndIf
  MonitorAutomaticPlans()

  If showWindow
    PrepareWindowForDisplay()
    RevealMainWindow()
    StartRefreshTimer()
  Else
    PrepareWindowForDisplay()
    HideToTray()
  EndIf
EndProcedure

; Main GUI event loop. Closing/minimizing hides to tray; explicit Exit ends.
Procedure RunGui(showWindow.i, applyHiddenStartupSettings.i = #False)
  Protected event.i
  gStartedInTrayMode = Bool(showWindow = #False)
  CreateMainWindow(showWindow, applyHiddenStartupSettings)
  Repeat
    event = WaitWindowEvent()
    Select event
      Case #PB_Event_CloseWindow
        If EventWindow() = #WindowBatteryCompare
          If gBatteryCompareStage <> #BatteryCompareInactive And gBatteryCompareStage <> #BatteryCompareComplete
            CancelBatteryCompareTest()
          Else
            CloseWindow(#WindowBatteryCompare)
          EndIf
        ElseIf EventWindow() = #WindowThemedNotice
          CloseWindow(#WindowThemedNotice)
        ElseIf EventWindow() = #WindowProcessHandling
          gProcessHandlingScanning = #False
          SetProcessHandlingSpinner(#False)
          RemoveWindowTimer(#WindowProcessHandling, #TimerProcessScanFinish)
          RemoveWindowTimer(#WindowProcessHandling, #TimerProcessScanSpinner)
          StopProcessEcoWorker()
          CloseWindow(#WindowProcessHandling)
        Else
          HideToTray()
        EndIf
      Case #PB_Event_Gadget
        If EventWindow() = #WindowBatteryCompare And EventGadget() = #GadgetBatteryCompareCancel
          CancelBatteryCompareTest()
        ElseIf EventWindow() = #WindowProcessHandling
          Select EventGadget()
            Case #GadgetProcessHandlingClose
              gProcessHandlingScanning = #False
              SetProcessHandlingSpinner(#False)
              RemoveWindowTimer(#WindowProcessHandling, #TimerProcessScanFinish)
              RemoveWindowTimer(#WindowProcessHandling, #TimerProcessScanSpinner)
              StopProcessEcoWorker()
              CloseWindow(#WindowProcessHandling)
            Case #GadgetProcessHandlingRefresh
              StartProcessHandlingScan()
            Case #GadgetProcessHandlingList
              Select EventType()
                Case #PB_EventType_LeftClick
                  HandleProcessHandlingListChange()
                Case #PB_EventType_MouseWheel
                  ProcessHandlingCanvasWheel(GetGadgetAttribute(#GadgetProcessHandlingList, #PB_Canvas_WheelDelta))
              EndSelect
          EndSelect
        Else
          HandleAction(EventGadget())
        EndIf
      Case #PB_Event_Menu
        HandleMenu(EventMenu())
      Case #PB_Event_SysTray
        If EventType() = #PB_EventType_LeftClick Or EventType() = #PB_EventType_LeftDoubleClick
          ShowFromTray()
        ElseIf EventType() = #PB_EventType_RightClick
          DisplayPopupMenu(#PopupTray, WindowID(#WindowMain))
        EndIf
      Case #PB_Event_Timer
        Select EventTimer()
          Case #TimerRefresh
            RunPeriodicRefresh()

          Case #TimerBatterySettingsApply
            ApplyPendingBatterySettings()

          Case #TimerDeferredShowRefresh
            RunDeferredShowRefresh()

          Case #TimerThemeApply
            ApplyPendingThemeMode()

          Case #TimerPlanFollowStart
            RunQueuedPlanFollowModeChange()

          Case #TimerPlanFollowPoll
            PollPlanFollowWorker()

          Case #TimerToolTipsStart
            RunQueuedToolTipsModeChange()

          Case #TimerAutoStartStart
            RunQueuedAutoStartModeChange()

          Case #TimerKeepSettingsStart
            RunQueuedKeepSettingsModeChange()

          Case #TimerThrottleStart
            RunQueuedThrottleModeChange()

          Case #TimerDeepIdleStart
            RunQueuedDeepIdleModeChange()

          Case #TimerScreenAwakeStart
            RunQueuedScreenAwakeModeChange()

          Case #TimerBatteryCompare
            UpdateBatteryCompareTest()

          Case #TimerProcessScanFinish
            FinishProcessHandlingScan()

          Case #TimerProcessScanSpinner
            ProcessHandlingSpinnerPulse()

          Case #TimerHighCpuThrottleFinish
            FinishHighCpuBatterySaverThrottleScan()

          Case #TimerScreenAwakeNudge
            NudgeScreenAwakeDisplayIdle()
        EndSelect
      Case #PB_Event_SizeWindow
        If EventWindow() = #WindowMain And Not gSizingMainWindow
          ApplyMainWindowLayoutScale()
        EndIf
      Case #PB_Event_MinimizeWindow
        HideToTray()
    EndSelect
  ForEver
EndProcedure

; Program entry point. Maintenance commands are used by the installer and should
; exit with conventional success/failure codes. No command opens the GUI.
OnErrorCall(@RuntimeErrorHandler())
If CountProgramParameters() > 0 And LCase(ProgramParameter(0)) = "/process-eco-worker"
  If RunProcessEcoWorker() : End 0 : Else : End 1 : EndIf
EndIf
LoadSettings()
gBlankScreen = BlankScreenEnabled()
gSelectedPlan = PlanIndexByName(gSettings\LastPlan)
If gSelectedPlan < 0 : gSelectedPlan = 1 : EndIf

If CountProgramParameters() > 0
  Select LCase(ProgramParameter(0))
    Case "/create-plans"
      If CreateManagedPlans() : End 0 : Else : End 1 : EndIf
    Case "/cleanup-plans"
      If CleanupManagedPlans() : End 0 : Else : End 1 : EndIf
    Case "/install-refresh"
      If InstallRefresh() : End 0 : Else : End 1 : EndIf
    Case "/apply-plan-follow"
      If ApplyPlanFollowSettingOnce() : End 0 : Else : End 1 : EndIf
    Case "/cleanup-old-versions"
      If CleanupOldPowerPilotVersions(#True, #False) : End 0 : Else : End 1 : EndIf
    Case "/log-update-close-if-running"
      If LogUpdateCloseIfSameExeRunning() : End 0 : Else : End 1 : EndIf
    Case "/log-update-close-if-powerpilot-running"
      If LogUpdateCloseIfAnyPowerPilotRunning() : End 0 : Else : End 1 : EndIf
    Case "/startup-on"
      gSettings\AutoStartWithApp = #True
      SaveSettings()
      If SetStartupRegistry(#True) : End 0 : Else : End 1 : EndIf
    Case "/startup-off"
      gSettings\AutoStartWithApp = #False
      SaveSettings()
      If SetStartupRegistry(#False) : End 0 : Else : End 1 : EndIf
    Case "/cleanup-settings"
      If CleanupSettingsData() : End 0 : Else : End 1 : EndIf
    Case "/query-keep-settings"
      If gSettings\KeepSettingsOnReinstall : End 1 : Else : End 0 : EndIf
    Case "/follow-once"
      If ApplyWindowsPowerFollow(#True) : End 0 : Else : End 1 : EndIf
    Case "/tray", "/startup"
      If EnsureSingleInstance() = #False : End 0 : EndIf
      RunGui(#False, #True)
    Case "/show"
      If EnsureSingleInstance() = #False
        SignalRunningInstanceToShow()
        End 0
      EndIf
      RunGui(#True)
  EndSelect
EndIf

If EnsureSingleInstance() = #False
  SignalRunningInstanceToShow()
  End 0
EndIf
RunGui(#True)

; IDE Options = PureBasic 6.40 (Windows - x64)
; CursorPosition = 31
; EnableThread
; DPIAware
