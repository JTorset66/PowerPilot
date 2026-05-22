# Application Framework

## Purpose

PowerPilot is a local Windows tray application written in PureBasic. It manages three PowerPilot-owned Windows power plans when plan use is enabled, can leave standard Windows plans active when the user chooses, observes Windows power mode, records battery and power events, displays battery graphs and stats, estimates the app's battery cost, and guides battery tests including Lenovo calibration reset monitoring.

The three managed plans are real Windows schemes and may appear in legacy power-plan lists. The user-facing selector remains Windows power mode: efficiency maps to Battery, balanced maps to Balanced, and maximum performance maps to Maximum while PowerPilot plan use is enabled.

PowerPilot is not a firmware controller. It observes Windows battery telemetry and can create local CPU load for test assistance, but it does not command Lenovo firmware calibration directly.

## Source Layout

Primary source file:

- `PowerPilot_V1.3.pb` is the compile entry point.

PureBasic include files:

- `PowerPilot_BatteryTest.pb` contains Battery Test, calibration, CPU drain helper, and plan comparison workflows.
- `PowerPilot_PlanProcessPowerApi.pb` contains Windows power APIs, `powercfg` plan management, managed-plan install/apply logic, process sampling, and EcoQoS throttling.
- `PowerPilot_ThemeAndPopups.pb` contains UI scaling helpers, custom theme drawing, popup layout/theme code, and view-scale refresh.
- `PowerPilot_DisplayAndGraph.pb` contains PowerPilot Log preview, Overview panels, Power Use details, Battery display refresh, and Battery Graph drawing.
- `PowerPilot_ProcessHandlingCanvas.pb` contains the custom Process Handling checkbox table.

Support files:

- `build-purebasic.ps1` builds the versioned executable.
- `build-installer.ps1` builds the installer, creates a pre-build snapshot, updates Inno Setup version fields, and refreshes build context files.
- `install-powerpilot.ps1` runs the latest setup executable and verifies the installed app.
- `powerpilot.iss` is the Inno Setup script.
- `powerpilot.ico`, `powerpilot_desktop.ico`, and `powerpilot_tray.ico` are runtime and installer icon assets.
- `USER_MANUAL.txt`, `INSTALLER_README.md`, `THIRD_PARTY_NOTICES.md`, and `LICENSE` are bundled into the installer as text files.

## Runtime Data

Per-user data lives below:

```text
%APPDATA%\PowerPilot
```

Important files and folders:

- `settings.ini` - user settings and edited plan values.
- `battery-log.csv` - retained battery, event, app, screen, energy saver, and battery-test rows.
- `reports\*.txt` - saved Battery Test reports, including plan comparison and Lenovo calibration reset reports.
- `process-eco-*.cmd`, `.result`, `.ready`, and `.stop` - short-lived Process Handling helper coordination files used only while the temporary elevated helper is active.

The installer requires administrator approval for installation into Program Files. Every installed EXE invocation after files are copied, including post-install refresh, cleanup, startup registration, and tray launch, is designed to run as the original ordinary user. Settings and reports are intentionally per-user.

## Helper Process Model

PowerPilot does not install a Windows service or a separate helper executable. It uses hidden command-line modes of the same installed `PowerPilot_V*.exe` for bounded local work:

- installer/update modes such as `/install-refresh`, `/cleanup-old-versions`, `/log-update-close-if-powerpilot-running`, `/startup-on`, `/startup-off`, `/cleanup-settings`, and `/query-keep-settings`
- `/startup` and `/tray` for hidden tray launch
- `/apply-plan-follow` as a hidden same-user worker for slower plan-follow switching
- `/process-eco-worker` as a temporary elevated helper launched with `runas` only when the Process Handling popup opens and the main app is not already elevated

The Process Handling helper communicates through per-user `%APPDATA%\PowerPilot\process-eco-*` files, accepts only query/set EcoQoS requests for process IDs, and exits when the popup writes the stop file or after an idle timeout. This avoids a permanent background service and avoids repeated UAC prompts for each checkbox action.

## Main Runtime Model

Startup sequence:

1. Load settings with defaults, then overlay `settings.ini`.
2. If `Use PowerPilot plans` is enabled, load or create the fixed PowerPilot plans, then refresh their current CPU, battery, Energy Saver, and hidden platform policy. If disabled, leave standard Windows plans active.
3. Register power notifications.
4. Create the main tabbed window and tray icon.
5. Refresh Windows power mode, active plan, battery telemetry, battery graph, log preview, and summaries.
6. Hide to tray when started in tray mode.

Main loops:

- A visible window refreshes more often than tray mode.
- Battery Test tab uses a faster one-second battery read cadence only while selected.
- Hidden or tray mode slows refresh to reduce background wakeups.
- Windows power broadcast messages force immediate battery and event refreshes.

## Ownership Boundaries

PowerPilot owns:

- Three managed plans: `PowerPilot Maximum`, `PowerPilot Balanced`, and `PowerPilot Battery`.
- Balanced-derived plan personality for all three managed plans so they remain visible on Modern Standby systems.
- Hidden platform-saving policy written to the managed plans, especially the Battery plan's GPU, PCIe, idle, standby-network, display, disk, sleep, hibernate, and wake-timer settings.
- Its settings file.
- Its retained CSV log.
- Its battery test report folder.
- Its tray icon, desktop shortcut, and bundled docs.

PowerPilot does not own:

- Arbitrary user-created Windows power plans.
- Lenovo firmware calibration state.
- Windows or firmware time-to-full estimates when they are not reported.
- System-wide TDP or vendor-specific power limits.
