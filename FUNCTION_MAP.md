# PowerPilot Function Map

This map describes the current `PowerPilot_V1.3.pb` source layout so stale code and documentation drift are easier to spot during release work.

## Source Includes

`PowerPilot_V1.3.pb` remains the compile entry point. Heavy regions are split into `XIncludeFile` units at their original source positions so procedure order stays behavior-neutral:

- `PowerPilot_BatteryTest.pb` - Battery Test, calibration, CPU drain helper, and plan comparison workflows.
- `PowerPilot_BlankScreen.pb` opens Windows screen saver settings and manages display timers, local recovery data and legacy Blank backups.
- `PowerPilot_TabLayout.pb` lays out all ten tabs. `LayoutWindowCommands` measures the wrapped header beside the tray and exit buttons. `ShowTabPage` switches full-width scroll areas. `LayoutTabViewport` measures the selected page at the current zoom and distributes spare height between rows. `PositionTabFrames` places the borders. `LayoutSettings` and `BuildViewMenu` share preferences. `AddWindowMenuItems` extends the Windows system menu. `WindowPlacementRect` uses native monitor coordinates.
- `MeasureCompactWindow` measures the wrapped tabs and scrollbar. `SaveWindowDefault` records work-area offsets. `RestoreWindowDefault` and `KeepMainWindowOnScreen` use `FitFrameToWorkArea` to keep the entire frame visible. `ReportSelectionCallback` clears a selected row on release while preserving other Log selections.
- `PowerPilot_PlanProcessPowerApi.pb` - Windows power APIs, `powercfg` plan management, managed-plan install/apply logic, process sampling, and EcoQoS throttling.
- `PowerPilot_ThemeAndPopups.pb` draws tabs, section borders and field outlines. `ApplyColorPalette` sets the colors. `PaintReportRow` shares the selection and alternating row colors between Plans and the virtual Log.
- `PowerPilot_DisplayAndGraph.pb` - PowerPilot Log preview, Overview panels, Power Use details, Battery display refresh, and Battery Graph canvas drawing.
- `PowerPilot_ProcessHandlingCanvas.pb` - Custom Process Handling table drawing, hit testing, action checkbox display, observed status display, divider row, and wheel scrolling.

## Startup Flow

1. Load settings with `LoadSettings`.
2. Resolve the selected plan with `PlanIndexByName`.
3. Handle command-line maintenance/helper commands such as `/install-refresh`, `/cleanup-old-versions`, `/log-update-close-if-powerpilot-running`, `/startup-on`, `/cleanup-settings`, `/apply-plan-follow`, and `/process-eco-worker`.
4. Start the GUI with `RunGui`, which creates the window, tray icon, timers, startup log rows, graph history, and first battery refresh.
5. The timer loop calls `MonitorAutomaticPlans`, `RefreshBattery`, and `RefreshDisplay`.

## Core Settings And Utility

- Path and text helpers: `QuoteArgument`, `SettingsDirectory`, `SettingsPath`, `EnsureSettingsDirectory`, `CleanPlanText`, `ClampInt`, `PowerShellLiteral`.
- Settings lifecycle: `LoadSettings`, `SaveSettings`, `UpgradeSettingsIfNeeded`, `CleanupSettingsData`, `ExportSettings`, `ImportSettings`; PowerPilot Log column width helpers persist user-resized columns.
- UI feedback: `LogAction` updates the Overview `Last action` text and writes a shortened `app` row to the PowerPilot Log through `ShortStatusLogText`.
- Process helpers: `ProgramWaitTimedOut`, `RunExitCode`, `RunCapture`, `PowerShellCapture`. Hidden helper work uses command-line modes of the same installed PowerPilot EXE, not a separate service.

## Fixed Plan Model

- Plan defaults and validation: `AddPlan`, `LoadDefaultPlan`, `LoadDefaultPlans`, `ClampPlanValues`, `PlanMatchesValues`.
- Plan lookup and naming: `PlanIndexByName`, `NormalizePlanName`, `IsManagedPlanName`.
- Power-mode mapping: `IsEfficiencyPowerMode`, `PowerModeTextFromGuid`, `TargetPlanForPowerModeGuid`, `TargetPlanForWindowsPlan`.
- Windows plan commands and cache: `RunPowerCfg`, `RunPowerCfgCapture`, `FindGuidInText`, `RefreshSchemeCache`, `InvalidateSchemeCache`, `GetActiveSchemeGuid`, `GetSchemeGuidByName`, `GetSchemeNameByGuid`.
- Power API fallback: `SetGuidFromText`, `EnsurePowerApi`, `ReadPowerGuidValue`, `GetActiveSchemeGuidByApi`, `SetActiveSchemeByGuid`, `GetWindowsPowerModeGuid`, `CurrentPowerSupplyIsBattery`.
- Plan creation and cleanup: `DuplicateBaseScheme`, `EnsurePlanInstalled`, `DeleteManagedPlanCopies`, `CreateManagedPlansFromBase`, `CreateManagedPlans`, `ManagedPlansInstalled`, `InstallRefresh`, `CleanupManagedPlans`.
- Plan application: `SetSchemeValue`, `TrySetSchemeValue`, `SetFrequencyCaps`, `ConfigureBatterySleepFloor`, `ApplyBatterySleepFloorToManagedPlans`, `ConfigureEnergySaverPolicy`, `ConfigurePlatformPowerPolicy`, `ReactivateActiveManagedPlanIfNeeded`, `ApplyFullPlanSettingsToManagedPlans`, `ApplyEnergySaverPolicyToManagedPlans`, `RememberNormalPowerPlan`, `RestoreNormalPowerPlanForExit`, `ConfigureScheme`, `ActivatePlanByName`, `ApplyWindowsPowerFollow`, `MonitorAutomaticPlans`. The plans stay Balanced-derived for Modern Standby visibility, while other policy settings give each plan its Maximum/Balanced/Battery behavior. `PowerPilot Battery` uses deliberate slow battery-side CPU defaults while retaining PowerPilot's DC hibernate floor.

## Battery Telemetry And Estimates

- Battery formatting and parsing: `BatteryLogPath`, `IsoTimestamp`, `DisplayTimestamp`, `BatteryLogTimestampForDisplay`, `BatteryLogHeader`, `CleanBatteryEventName`, `BatteryFieldValue`, `BatteryBool`, `BatteryEffectiveMaxPercent`, `FormatBatteryMinutes`, `FormatDurationSeconds`.
- Live reads: `QueryNativeBatteryData` uses SetupAPI plus battery IOCTLs for live capacity, charging/discharging rate, voltage, runtime, full/design capacity, wear, and cycle count; `QueryBatteryStatic` and `QueryBatteryStatus` fall back to PowerShell/CIM only when native battery APIs are unavailable. `QueryCheapPowerStatus` wraps `GetSystemPowerStatus` for fast plug/charge/percent checks between detailed reads.
- Refresh pipeline: `RefreshBattery`, `UpdateBatteryEstimate`, `WriteBatteryLog`, `RefreshBatteryDisplay`, `RefreshPowerPilotDrawDisplay`, `RefreshPowerUseDetails`, `RefreshBatteryTest`; visible-window detailed battery reads use the user `Read every` setting, defaulting to 60 seconds, while hidden tray mode backs off to a slower floor and skips visible-control redraw/list rebuild work. Cheap Windows power-status checks and broadcasts force an immediate live sample and log row only when plugged-in/charging state actually changes. Normal retained sample rows include built-in laptop panel brightness percent when WMI exposes it, with a conservative `Dxva2.dll` fallback only when the display layout is unambiguous; brightness lookup is skipped while the logged screen state is off.
- Average charge/discharge logic: `BatteryAverageDrainPctPerHour`, `BatteryAverageChargePctPerHour`, `BatteryChargingTaperAdjustedRatePctPerHour`, `RememberLearnedChargingRate`, `ResetBatteryAverageSamples`, `BatteryFullLogDrainPctPerHour`, `AutoSetInitialBatteryDrainFromLog`.
- Break handling: `AddBatteryAverageBreak`, `AddBatteryAppBreak`, `BatteryEventBreaksAverage`, `BatteryIntervalHasAverageBreak`, `BatteryIntervalHasAppBreak`, `BatteryIntervalHasPowerBreak`, `BatteryGraphFlatGapSeconds`.

## PowerPilot Log And Events

- Retention: `PruneBatteryLog` keeps the CSV to the configured 168-hour retention cap.
- Graph load: `LoadBatteryGraphFromLog` rebuilds the in-memory graph from retained CSV rows at startup.
- Power event detection: `CurrentBootTime`, `LastBatteryEventName`, `RecentResumeEventName`, `CleanupAppCloseShutdownEvents`, `LogStartupPowerEvents`; `RegisterDisplayPowerNotification` listens for session display and Energy Saver state changes, with `ScreenEventFromPowerSetting` and `EnergySaverStateFromPowerSetting` mapping them to log rows.
- Log writers: `WriteBatteryLog` writes `battery` sample rows, `WriteBatteryEvent` writes `event` PC power rows, `WriteBatteryAppEvent` writes `app` lifecycle/status rows, `WriteBatteryScreenEvent` writes `screen` display rows without breaking average calculations, `WriteBatteryEnergySaverEvent` writes `energy` rows, and `WriteBatteryTestRow` writes `test` workflow rows.
- `RefreshBatteryLogPreview` indexes new lines when the log tab is active. `ShowLogPage` caches at most 100 formatted rows for the native list. `FormatBatteryLogLine` supplies both the list and `BatteryLogPreviewRowText`. `CopyBatteryLogRow` copies selected rows from this page and `CopyBatteryLogAll` exports the full history. `CaptureBatteryLogColumnWidths` and `ApplyBatteryLogColumnWidths` preserve user sizing.

## Battery Graph And Stats

- In-memory graph: `AddBatteryGraphPoint`, `PruneBatteryGraph`, `BatteryGraphIndexBefore`, `BatteryGraphIndexAfter`.
- Event markers: `AddBatteryEventPoint`, `PruneBatteryEvents`, `BatteryEventShortName`.
- Summaries: `RefreshBatteryStatsSummary` updates session, off-time battery loss, and daily battery summary text. `RefreshPowerUseDetails` updates the Power Use tab values and provider status from the gliding 60-second PowerPilot-use sample plus the selected app-use average window. Plugged-in Power Use estimates use current full-charge capacity plus learned average discharging as the battery discharging basis.
- Drawing: `DrawBatteryGraph` renders the selectable gliding graph window into an offscreen image, then blits it to the canvas once to avoid flicker. It uses a fixed 0% to 100% scale, horizontal hour-only labels, a spaced legend, complete plot border, anti-aliased colored line segments, thin labeled full-height color-change markers, flat orange offline/discontinued spans, and event markers. Marker `0` means offline and `1` means online. Crowded marker letters stack above their vertical line as white letters with black shadows, and the Battery Graph `Markers` checkbox can hide the marker letters and marker legend. The graph window can be 1, 3, 6, 12, 18, 24, 36, 48, 60, 72, or Max for the retained 168-hour log window; windows above 24 hours label every fourth hour. Energy Saver state includes Windows' flag and PowerPilot's controlled Battery plan setting.

## Battery Test

- Guided workflow: `BatteryTestMode`, `BatteryTestPhase`, and `BatteryTestGuide` surface manual discharge, Lenovo calibration reset, vendor calibration detected, charge recovery, monitor, and complete states from Windows battery telemetry.
- Test logging and reports: `StartBatteryTestLog`, `StartBatteryCompareTest`, `StartLenovoCalibrationReset`, `EndBatteryTestLog`, `RefreshBatteryTest`, `BatteryCompareRecommendation`, `BatteryCompareShortRecommendation`, `BatteryCompareShortResult`, `SaveBatteryTestReportFile`, `OpenLatestBatteryTestReport`, and `CopyBatteryTestReport` track start/end percent, mWh used/charged, average discharge/charge watts, plan-comparison watt deltas, brightness/Energy Saver state, platform-idle recommendations, observed runtime, capacity notes, and saved `.txt` reports under `%APPDATA%\PowerPilot\reports`.
- Plan comparison timing: `BatteryCompareIdleMinutesFromGui`, `BatteryCompareMeasureMinutesFromGui`, `BatteryCompareIdleSeconds`, `BatteryCompareMeasureSeconds`, and `BatteryCompareTotalMinutes` keep the saved Settle/Record minute controls aligned with the popup, log rows, and stage timers.
- Drain helper: `StepBatteryCpuLoad`, `StartBatteryCpuLoad`, `StopBatteryCpuLoad`, and `BatteryCpuLoadWorker` run bounded local CPU work for watched battery drain tests. `StartAutoDrainTarget`, `ToggleAutoDrainTarget`, and `UpdateAutoDrainTarget` use target drain time, filtered watts, and PI-style load changes about every 10 seconds. `SetBatteryDrainHelperTestMode` and `WriteBatteryDrainHelperTrace` add detailed controller telemetry for normal unplug tuning runs.
- Fast visible refresh: `BatteryTestTabVisible`, `DesiredRefreshInterval`, and `DesiredBatteryRefreshSeconds` use a 1-second battery read cadence only while Battery Test is the selected visible tab. `BatteryGraphTabVisible` avoids hidden graph-canvas redraws and redraws the graph when the Battery Graph tab is selected.

## Hardware Information

- CPU primitives: `Cpuid`, `XGetBv0`, `HasBit`.
- CPU display text: `CpuVendor`, `CpuBrand`, `CpuFamilyModelText`, `CpuTopologyText`, `CpuFeatureText`, `CpuCacheText`, `BuildCpuInfo`, `CpuInfo`.
- Memory formatting: `FormatBytes`, `SystemMemoryText`, `FormatCacheSize`.
- GPU display text: `BuildCpuMatchText`, `CpuMatchAny`, `IsGenericAmdIntegratedGpuName`, `ResolveAmdGraphicsCuName`, `ResolveAmdIntegratedGpuName`, `IsGenericIntelIntegratedGpuName`, `ResolveIntelIntegratedGpuName`, `CpuInferredIntegratedGpuName`, `NormalizeGpuHardwareName`, `IsLikelyIntegratedGpuName`, `IsLikelyDiscreteGpuName`, `VendorNameFromPciId`, `PciSummary`, `IsUsefulGpuName`, `BuildGpuInfo`, `GpuInfo`.

## Process And Installer Support

- Startup registry: `SetStartupRegistry`.
- Versioned app cleanup: `IsPowerPilotVersionedExeName`, `PowerPilotVersionFromExeName`, `CompareVersionStrings`, `CleanupOldPowerPilotVersions`, `LogUpdateCloseIfSameExeRunning`, `LogUpdateCloseIfAnyPowerPilotRunning`.
- Maintenance/process throttling: `EnsureProcessThrottleApi`, `ForegroundProcessId`, `IsMaintenanceThrottleProcessName`, `IsHighCpuThrottleExcludedProcessName`, `HighCpuBatterySaverThrottleEligible`, `SetProcessEcoThrottle`, `QueryProcessEcoThrottle`, `EnsureProcessEcoWorker`, `RunProcessEcoWorker`, `ProcessHandlingApplyEcoThrottle`, `CaptureProcessHandlingSamples`, `StartProcessHandlingScan`, `FinishProcessHandlingScan`, `HandleProcessHandlingListChange`, `StartHighCpuBatterySaverThrottleScan`, `FinishHighCpuBatterySaverThrottleScan`, `ApplyMaintenanceThrottling`, `ApplySelfDeepIdleThrottle`. Process Handling samples live CPU use without WMI, shows Auto/User/External slowed state in the popup, and can request per-PID Windows Efficiency mode/EcoQoS. Its manual checkbox actions use a temporary elevated helper while the popup is open so protected/elevated processes do not require repeated prompts. `PowerPilot_ProcessHandlingCanvas.pb` owns the custom table drawing, hit testing, user-action checkbox columns, observed Auto/Other/State columns, divider row, and wheel scrolling so the popup is not limited by a native ListIcon control. The automatic high-CPU path runs only on `PowerPilot Battery` with Energy Saver active and `Throttle background` enabled.
- Shutdown lifecycle: `ShutdownApp`, `MainWindowCallback`.

## UI Construction And Event Handling

- Window and tray: `CreateMainWindow`, `CreateTrayMenu`, `SetupTray`, `HideToTray`, `ShowFromTray`, `MainWindowVisible`.
- Timer handling: `DesiredRefreshInterval`, `StartRefreshTimer`, `RefreshActiveTimer`, `RunPeriodicRefresh`; the main GUI loop stays blocking so the tab window paints normally, while `#TimerRefresh` owns periodic battery/log refresh. Deep idle tray mode uses a 5-minute timer and `ApplySelfDeepIdleThrottle` marks PowerPilot as EcoQoS while hidden.
- UI helpers: `SetGadgetTextIfChanged`, `EnsureUiFonts`, `UseBoldFont`, `StoreUiBaseLayout`, `ApplyMainWindowLayoutScale`, `ApplyPlanListColumnWidths`, `SetTip`, `ApplyToolTips`.
- `BeginThemeTab` creates a scrollable page. `TabSection` adds a heading and divider. The inner window forwards virtual list and theme requests through `ThemePageCallback`.
- Plan UI: `ReadPlanEditor`, `RefreshPlanEditor`, `RefreshPlanList`, `SavePlanEditor`, `ResetSelectedPlan`.
- Battery/settings UI: `ApplySettingsToGui`, `RefreshBatterySaverSummary`, `ScheduleBatterySettingsApply`, `ApplyPendingBatterySettings`, `SaveBatterySettingsFromGui`, `ResetBatteryStats`, `SaveSettingsFromGui`.
- Dispatch: `HandleAction`, `HandleMenu`, `RunGui`.

## Current Cleanup Notes

- The old visible bottom status field has been removed. Status feedback is now retained as shortened `app` rows in the PowerPilot Log.
- Unused graph-date helpers, assign-only globals, and definition-only constants from older UI/timer flows were removed during an earlier cleanup pass.
- `PowerPilot_V1.0.pb` and older versioned source snapshots are obsolete for v1.3 and should stay out of release packages.
- The repository `pb_*test*.pb` files are local PureBasic experiments and are not included by the installer.
