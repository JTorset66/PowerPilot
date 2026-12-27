# PowerPilot

[Download PowerPilot v1.3.2612.38670 for Windows x64](https://github.com/JTorset66/PowerPilot/releases/tag/v1.3.2612.38670) · [Release notes and checksums](RELEASE_NOTES_v1.3.md)

PowerPilot is a Windows x64 tray app for three things:

- keeping three local Windows power plans named `PowerPilot Maximum`, `PowerPilot Balanced`, and `PowerPilot Battery`
- optionally following the normal Windows power mode slider and switching between those three plans automatically
- recording a local battery, screen, and power-event history that you can view or copy

PowerPilot runs locally. It does not send your hardware, battery, or log data anywhere.

## Quick Start

1. Install PowerPilot.
2. Leave it running in the tray.
3. Use the normal Windows power mode control:
   - Best performance uses `PowerPilot Maximum`
   - Balanced uses `PowerPilot Balanced`
   - Best power efficiency uses `PowerPilot Battery`
4. Open PowerPilot when you want to inspect battery history, tune the three plans, or copy the log.

When `Use PowerPilot plans` is checked on the Plans tab, Windows power mode chooses the active PowerPilot plan while PowerPilot is running. Uncheck it if you want PowerPilot to observe and log while leaving standard Windows plans active.

Windows may still show PowerPilot-owned schemes in the older power-plan list because they are real local Windows plans. The normal Settings power mode choices stay the same: efficiency, balanced, and maximum performance. When `Use PowerPilot plans` is checked, PowerPilot watches that Windows mode and activates the matching PowerPilot plan while it is running.

## What The Tabs Mean

### Overview

The Overview tab answers: "What is PowerPilot doing right now?"

- `Active plan` is the Windows power plan currently active.
- `Windows mode` is the Windows power mode that PowerPilot is following.
- `Battery` and `Energy Saver` show the live battery state and the active saver policy.
- `Latest action` shows the most recent automatic or manual thing PowerPilot did.
- `Hardware` summarizes CPU, memory, graphics, and display state.
- `Battery Runtime` summarizes watts, estimates, learned full-run runtime, capacity, and wear.
- **PowerPilot activity** shows the read and log intervals, app power estimates and Energy Saver policy.

Pages fill the window at every zoom. In narrow windows the tabs wrap, sections stack and scroll bars appear when needed. **Hide to tray** keeps PowerPilot running. **Exit** closes it.

Click the PowerPilot icon at the top left or press **Alt+Space** or **Alt+W** for the window menu. You can center the window, restore its default size or use either half of the screen. Windows 11 also offers Snap layouts when you hover over Maximize.

Use **Settings** at the right end of the tabs for general preferences. **Alt+V** opens zoom choices and **Alt+T** opens theme choices. Plan, battery, log, graph and test options stay on their own tabs.

The main window uses native PureBasic tabs for navigation. The tab page itself
is sized to PureBasic's reported panel item area, while section boxes use
thin custom line borders. This keeps Light mode close to the normal Windows
look, gives Dark mode a consistent frame, and avoids hidden overlay controls
that can block checkboxes or combo boxes.

### Plans

The Plans tab answers: "What should each PowerPilot plan do?"

PowerPilot owns exactly three plans:

- `Maximum` for performance
- `Balanced` for everyday use
- `Battery` for battery life

`Use PowerPilot plans` controls whether PowerPilot maps Windows power mode to these three plans. When unchecked, PowerPilot follows standard Windows plans only and leaves plan activation to Windows. During plan switches, PowerPilot preserves the current display brightness for the active power source instead of letting the target plan jump the screen to 100%.

The plan list selects the PowerPilot plan that Windows is actually using when a managed plan is active. Select a different row only when you want to edit that plan, adjust its values, then click `Save plan`.

When `Use PowerPilot plans` is changed, a small rotating circle replaces the checkbox while PowerPilot activates the matching plan. Normal toggles do not rewrite all PowerPilot plans; full refresh stays with install, hidden startup, and settings-save paths. When unchecked, the PowerPilot plan editor is ghosted because those settings do not affect the active standard Windows plan. The plan columns stay fixed. Both Plans and Log use alternating row colors and highlight the selection in the theme accent. Click a selected row to clear it. In Log, the other selected rows stay marked. In Plans, this disables editing until you select a plan. The active power plan stays the same.

Plan tuning fields:

- `Energy` tells Windows whether the CPU should favor speed or efficiency. `0` favors fastest response. `100` favors strongest efficiency.
- `CPU boost` controls Windows boost mode. Efficient modes reduce burst power; Aggressive responds fastest.
- `Max CPU` limits maximum CPU state as a percent. `100` allows full CPU speed.
- `CPU MHz cap` sets a maximum CPU frequency. `0` means no explicit cap.
- `Cooling` chooses passive or active cooling. Passive favors lower fan use and lower clocks. Active favors cooling.

Each setting has a plugged-in value and a battery value.

### Battery Saver

The Battery Saver tab answers: "Which Windows battery-saving behavior should PowerPilot control while it is running?"

- `Energy Saver` controls Windows Energy Saver on PowerPilot-owned plans. `Follow Windows` copies the saved normal Windows plan policy, `Automatic threshold` uses the configured battery percent, and `Battery plan always` forces Energy Saver for `PowerPilot Battery`.
- `Turn on at` is active only in `Automatic threshold` mode. `Brightness` controls whether PowerPilot writes the Windows Energy Saver brightness scale; in `Follow Windows` mode the brightness policy is copied from the saved normal Windows plan.
- `Throttle background` asks Windows to reduce safe background maintenance work in efficiency mode. While `PowerPilot Battery` is active and Energy Saver is on, it also samples background processes and asks Windows to slow non-foreground processes above about 1% CPU.
- `Deep idle saver` reduces hidden-tray wakeups to about 5 minutes and marks PowerPilot itself as background/EcoQoS while hidden. The Battery plan is separate: it deliberately uses slow battery-side CPU caps to reduce spikes during normal use.
- `Restore normal plan on exit` switches back to the last non-PowerPilot Windows plan PowerPilot saw when the app exits.
- `Follow Windows levels` copies low/reserve/critical battery levels from the saved normal Windows plan. When unchecked, `Low warning`, `Reserve`, and `Critical` write explicit levels to PowerPilot-owned plans. `Follow Windows` for Low/Critical actions copies the saved normal Windows plan action; Reserve is warning-only.
- Controls that are inactive because of `Follow Windows`, disabled logging, disabled charge-limit mode, or standard Windows-plan mode are ghosted together with their labels.

### Battery Graph

The Battery Graph tab answers: "How is the battery behaving?"

`Live Status` shows battery percent, live state, remaining mWh, battery draw, voltage, and app battery use.

`Time Estimates` shows several estimates:

- `Average` uses recent logged battery movement. On battery it estimates down to `Empty at`; while charging it estimates up to `Full at` or the configured charge-limit target. If the laptop is on AC or the drain is too small to trust, PowerPilot says so instead of showing a huge runtime.
- `Now` uses the current discharging rate. While charging, PowerPilot shows `Using average` because charging time is best handled by the learned average estimate.
- `Windows` is Windows or firmware's own on-battery runtime estimate, when available. Windows usually does not report charging time.
- `Full run` estimates from the configured full point down to the configured empty point, only when PowerPilot has believable on-battery drain data.
- `Wear` compares full-charge capacity with design capacity.
- `As-new run` estimates the same full-to-empty runtime as if the battery still had its original design capacity, using the same believable-data rule.
- `Capacity` shows full-charge capacity and design capacity.
- `Cycle count` shows the battery cycle count when Windows exposes it.

The graph shows a selectable battery-percent history window on a fixed 0% to 100% scale, with hour-only labels. Choose 1, 3, 6, 12, 18, 24, 36, 48, 60, or 72 hours, or `Max` for the retained 168-hour log window. Windows up to 24 hours label every hour; longer windows label every fourth hour. Blue line segments mean normal battery samples. Green line segments mean Energy Saver was active at that point, either from Windows or PowerPilot's controlled Battery plan setting. Orange line segments mean offline/discontinued samples. Red vertical lines show sleep, wake, shutdown, startup, hibernate, improper shutdown, and other PC power events. Marker letters are compact labels: `Z` sleep/suspend, `H` hibernate, `W` wake, `S` shutdown, `P` startup, `!` improper shutdown, `0` offline, `1` online, `E` Energy Saver, and `N` normal. Thin vertical lines mark graph color changes, and crowded marker letters stack as white letters with black shadows above their line instead of being hidden. Use `Markers` on the graph tab to show or hide the marker letters and their legend.

### PowerPilot Log

The PowerPilot Log tab answers: "What happened, and can I copy the evidence?"

The log is a retained CSV file stored under your user PowerPilot settings folder. It can contain:

- `battery` sample rows for graph/history math
- `event` rows for sleep, wake, shutdown, startup, hibernate, and improper shutdown markers
- `app` rows for PowerPilot start, exit, update close, and short status messages
- `screen` rows for screen on, dim, and off transitions
- `energy` rows for Energy Saver on/off transitions
- `test` rows for Battery Test, including comparison stages and measurement summaries

Log settings:

- `Log samples` turns battery sample logging on or off.
- `Log every` controls how often a saved battery row is written and is active only when `Log samples` is checked.
- At 100% on AC with no power flowing into or out of the battery, repeated charging-flag changes follow the usual logging interval. Live readings, reconnects, battery tests and manual samples remain available.
- `Read every` controls how often detailed battery data is refreshed while the window is open. The default is 60 seconds. Cheap Windows power-status checks catch plug/charge changes between detailed reads, and tray mode backs off to about 5 minutes to reduce background wakeups.
- `Empty at` is the battery percent treated as empty for PowerPilot estimates. It can be 0%; Windows low and critical battery behavior is on the Battery Saver tab.
- `Full at` is the percent treated as full for graph, charging target, and full-run estimates.
- `Use charge limit` uses the laptop charge limit as the full point.
- `Average window` controls how much recent history is averaged. Longer is calmer. Shorter reacts faster.
- `Startup drain` is a temporary percent-per-hour drain used until fresh samples are available.
- `Reset log` clears retained battery log rows, graph history, and current estimate learning.

PowerPilot also keeps a capped learned charging rate in its user settings, up to 32 recent charging-learning updates. That gives future charging sessions a better first estimate before enough fresh percent movement has accumulated.

Log columns:

- `Timestamp` is shown as `YYYY-MM-DD HH:MM:SS` in the table. `Copy CSV` keeps the stored ISO-style timestamp.
- `Battery %` is battery percent.
- `Avg time` is average time to `Empty at` while discharging, or to the configured full target while charging.
- `Instant time` is time based on the current discharging rate; while charging, the visible app uses the average estimate.
- `Win time` is Windows or firmware's runtime estimate.
- `Now rate` is the current percent-per-hour charging or discharging rate.
- `Plugged in` says whether external power was present.
- `Batt W` is battery charging/discharging power. The app display shows this as live battery draw; CSV values keep separate charging and discharging fields.
- `Screen` shows screen on, screen dim, or screen off events.
- `Laptop %` is built-in laptop screen brightness percent when Windows exposes it. PowerPilot first tries monitor WMI for the internal panel, then a conservative `Dxva2.dll` fallback when the display layout is unambiguous. If neither path is trustworthy, the cell stays blank.

During vendor battery calibration, Windows can report plugged in and discharging at the same time. PowerPilot treats that as active battery use while still showing that external power is present.

The log opens at the newest entries and shows up to 100 rows per page. Use `Older` and `Newer` to page through the seven-day history, or `Oldest` and `Latest` to jump to either end. Use `Latest` to resume following new samples after browsing earlier pages.

- `Copy rows` copies selected rows from the current page. If no row is selected, it copies the newest row on that page.
- `Copy CSV` copies the full retained CSV log.

### Battery Stats

The Battery Stats tab answers: "What happened today?"

- `Latest Event` shows the latest sleep, wake, shutdown, startup, hibernate, or improper-shutdown event PowerPilot saw.
- `Sleep/Off Loss` estimates battery percent lost across sleep, hibernate, shutdown, startup, or large missing-sample gaps.
- `Today` shows battery range, active on-battery time, active drain, wear, and cycle count.
- `Visible Log Columns` hides or shows optional columns in the PowerPilot Log tab: average time, now/rate, Windows time, plugged-in state, battery watts, screen event, laptop brightness, and marker rows including app, screen, Energy Saver, and Battery Test entries.
- `Battery Analysis` shows when analysis last ran, the retained rows/spans pulled, the covered time interval, stable capacity, normal power, runtime, calibration, charging, and a local stats-helper note. `Refresh analysis` forces a fresh battery read/log row before rebuilding it.

`Avg active drain` is the average battery drop per hour while the laptop was awake and on battery. `Total battery used today` adds up each on-battery discharging period. Example: 80% to 60% counts as 20%; after charging back to 90%, 90% to 70% counts as another 20%. Recharging does not subtract from the total, so the value can go over 100% in one day.


### Power Use

The Power Use tab answers: "How much battery might this app be costing?"

PowerPilot estimates app battery cost from process CPU time over a gliding 60-second live window and a configurable average window. The Battery Graph `Avg use` row defaults to 10 minutes and lets you choose 1 to 60 minutes.

`CPU time` is normalized to total logical CPU capacity. It tops out at 60 seconds when PowerPilot uses all logical CPUs for the whole 60-second window.

`CPU load` is shown as a share of total logical CPU capacity, not as a share of one core. This matches the live mW estimate below it; the average mW uses the selected average length.

```text
PowerPilot mW =
  normalized PowerPilot CPU seconds / sample seconds * battery discharging basis mW
```

When the laptop is on battery, the discharging basis is the current battery discharging power reported by Windows. When the laptop is plugged in, PowerPilot keeps the estimate going from the current full-charge capacity and the learned average discharging rate.

The full-to-empty battery cost estimates how many seconds of battery runtime this app may consume across the configured `Full at` to `Empty at` range. For example, `about 5 sec` means the current estimate says PowerPilot would account for about five seconds of that usable battery window if the same app CPU share continued.

This is an estimate, not a hardware power meter. It does not include display, device, memory, or OS background wake costs.

The lower half of the tab explains how to read the estimate and gives an idle-investigation checklist. Use it when comparing visible-window, tray-hidden, screen-off, and screen-on behavior.

`Processes` opens a Process Handling popup. It takes a short live CPU sample with an in-popup spinner, hides PowerPilot itself, shows accessible processes even when CPU use is near zero, and uses a wider custom table instead of a native Windows list. Slowed rows are grouped at the top alphabetically, followed by a divider and the remaining processes sorted by CPU use. Opening the popup asks for one UAC approval for a temporary elevated helper; while the popup stays open, `User slow` and `Keep off` changes are routed through that helper so protected/elevated processes are less likely to deny the request. The helper exits when the popup closes. `User slow` and `Keep off` are the only checkbox columns because they are the only user actions: `User slow` asks Windows to put that running process into Efficiency mode/EcoQoS, and `Keep off` prevents PowerPilot automatic slowing for that process. `Auto`, `Other`, and `State` are observed status columns. A dash in `User slow` means that manual action is not available for that row. The change is per running process and may reset when that process exits or restarts. Some system-protected processes can still refuse the change.

The checklist points you toward:

- your best retained log rows at the same brightness
- plan comparisons where both halves are about 1 W or more above that baseline
- screen, Energy Saver, update, and app rows around the high-draw period
- a clean reboot, idle wait, and fresh Battery Test `Compare` run when platform/display idle drift is suspected
- Windows tools such as Task Manager or Energy report for causes outside PowerPilot

### Battery Test

The Battery Test tab answers: "What is this battery test doing right now?"

It is a monitor and guided workflow, not a vendor firmware controller.

- `Manual` starts an unplug-only discharge report. Plugging in stops and resets the manual test.
- `Compare` runs an on-battery comparison between standard Windows plans and PowerPilot plans. `Settle` controls how many minutes each plan idles before measuring, and `Record` controls how many minutes each plan is measured. The defaults are 5 and 10 minutes, for a 30-minute quick run. A popup explains the workflow and shows the current stage and countdown with seconds. During this comparison, PowerPilot captures the starting brightness, asks Windows to keep the display on, reapplies that brightness after compare plan switches, resets the display idle timer at every stage change, and nudges it shortly before the active plan would dim or turn off the panel. If brightness changes during the run, PowerPilot stops and logs the reason instead of forcing the user's new brightness back to the old value. The report records whether Energy Saver was on and the measured brightness in each half, because a standard Windows baseline can already include Energy Saver and a different brightness level. It also includes a recommendation: if both plans are high compared with same-brightness best log rows, treat the result as likely display/GPU/platform idle drift rather than a plan-only problem. The default quick run is good for everyday checks; use a longer Record time for very small watt differences.
- `Calibration` waits for the charger, starts the saved drain helper target when plugged-in calibration discharge begins, stops load when charging starts, and saves a `.txt` report when charging reaches idle.
- `Vendor calibration detected` appears automatically when Windows reports plugged in and discharging at the same time.
- `Charge recovery` tracks charging back to the configured `Full at` or charge-limit target.
- `Report and Log` shows a short screen summary. `Open report` opens the latest saved Battery Test report. `Copy report` copies start/end percent, mWh used/charged, average discharge and charge watts, comparison results, observed runtime, and capacity notes.
- `Calibration Drain Helper` automatically targets a chosen drain time with filtered PI-style load changes about every 10 seconds, starting gently during plugged-in calibration discharge, and stops when charging starts. `Test mode` adds detailed controller rows for tuning runs.
- While Battery Test is the selected tab, live test stats refresh about once per second. Other tabs keep the normal battery read interval.
- Battery Test uses current discharge watts for its time-to-empty estimate while discharging, so it reacts faster than the normal smoothed Battery Graph estimate.

The PowerPilot Log also gets clear `BATTERY TEST` rows for test start, comparison stage changes, plan activation cycles, measurement start/end battery values, vendor calibration detection, calibration phases, drain-helper actions, results, and test end. Saved reports live in `%APPDATA%\PowerPilot\reports`.

### About

The About tab answers: "What does this app do?"

It includes:

- the current PowerPilot version
- `PowerPilot`: the short purpose of the app
- `Plan Follow`: how Windows power mode maps to PowerPilot Maximum, Balanced, and Battery
- `Logged Data`: battery fields, screen state, brightness, Energy Saver, power events, and app status rows
- `Local Data`: what PowerPilot reads locally, what it writes locally, and that it sends nothing by itself
- `Files`: Store developer identity, copyright, MIT license, included documentation, uninstall reference, plus `USER MANUAL`, `README`, and `LICENSE` buttons
- `Important Boundaries`: what PowerPilot cannot directly measure, including CPU package watts, display watts, fan power, temperature, Wi-Fi, storage, GPU load, and other apps

This tab is intended as an in-app reference so the main behavior is understandable without opening external docs.

### Settings

- **Appearance** follows Windows or uses Light, Dark, Teal, Sky blue, Sage, Lavender, Rose, Peach or Amber. Select **Strong colors** for a deeper tint on the seven color themes.
- **Window and zoom** shows PowerPilot and Windows scaling. **Fit** adjusts text and control sizes as you resize the window. A fixed percentage from 80% to 200% keeps them the same size while sections move and grow.
- **Save size and position** remembers the current window and screen for the next start, including maximized windows. **Reset** returns to opening centered. PowerPilot fits the window inside the available screen area when you finish moving or resizing it and when displays change.
- **Startup and tips** controls starting in the tray at sign-in and showing hover help.
- **Saved settings** keeps preferences and edited plans during updates when **Keep settings on reinstall** is selected. **Export settings** and **Import settings** back up and restore an INI file.
- **Screen saver mode** keeps the display powered on all three PowerPilot plans, including while locked, on AC and battery. Choose any saver, wait time and sign-in behavior in **Screen saver settings**. Choose Blank for a black screen. With None, the desktop stays visible. Sleep, lid actions and monitor firmware still apply.
  Clear the option to restore the display timers. It survives app exit. Local recovery data stays in `blank-screen.ini` for compatibility with older versions. Windows keeps your chosen saver. Old forced-Blank backups restore the previous saver if Blank is still selected.

Changes to startup, settings retention and tips save after a short pause. To change a list, click it or press F4 first. The wheel scrolls the page over a closed list or graph. Use **History** to change the graph's time range.

## Default Plan Behavior

PowerPilot applies visible CPU settings plus selected Windows platform power policy on top of the Windows plan it was created from.

- `PowerPilot Maximum` favors plugged-in performance: low energy preference, aggressive AC boost, 100% max CPU, no frequency cap, active cooling, and CPU idle still enabled.
- `PowerPilot Balanced` stays close to Windows Balanced: moderate energy preference, AC boost enabled, DC boost disabled, 100% max CPU, no frequency cap, active AC cooling, passive DC cooling, and CPU idle enabled.
- `PowerPilot Battery` favors battery life with a deliberate crawl profile: EPP 70 on AC and 95 on DC, boost disabled, passive cooling, 70% AC max CPU with a 2200 MHz cap, 45% DC max CPU with a 1400 MHz cap, Power Saver-style ramp thresholds, conservative core parking, low-power DC GPU preference, maximum PCIe link saving, DC device-idle saving, Windows-managed DC standby networking, shorter DC display/disk/sleep timeouts, DC hibernate after 30 minutes, disabled DC wake timers, and CPU idle enabled. PowerPilot keeps the schemes Balanced-derived so they remain visible on Modern Standby systems.

Windows firmware, chipset drivers, and hidden processor settings can still affect the exact behavior available on a device.

## Brightness And Screen Events

Screen events are logged from Windows session display-state notifications:

- screen on
- screen dim
- screen off

Brightness is sampled only on normal battery sample rows, and skipped while the logged screen state is off. That avoids adding a frequent brightness poll while the app is idle.

Brightness lookup order:

1. Match `root\wmi:WmiMonitorBrightness` to the built-in laptop panel using `root\wmi:WmiMonitorConnectionParams`.
2. If monitor WMI is unavailable, try Windows `Dxva2.dll` monitor brightness APIs only when the layout is unambiguous.
3. Leave the brightness cell blank if PowerPilot cannot tell which display is the laptop panel.

## Installer Behavior

The installer:

- installs into `Program Files\PowerPilot`
- creates a desktop shortcut
- shows final setup status after file copy while it refreshes plans, handles settings, registers startup, and starts the tray app
- registers PowerPilot to start with Windows using `/startup`
- launches PowerPilot hidden into the notification area after installation
- requires administrator approval for setup, then runs post-install commands and the tray app as the current user without UAC elevation
- keeps user settings during reinstall when the app preference is enabled
- installs newer versioned builds side-by-side
- writes a `PowerPilot update close` app-log row when replacing a running copy
- waits for older tray versions to close before launching the new instance
- removes stale versioned app files after install
- creates missing PowerPilot-owned plans and refreshes their current CPU, battery, Energy Saver, and hidden platform policy during normal updates and hidden startup without deleting existing plan GUIDs
- checks after install that setup and cleanup processes have exited
- supports repair and uninstall from Windows Apps/Programs

## Hidden Local Helpers

PowerPilot does not install a Windows service or separate helper executable. Some work is still done by hidden invocations of the same installed `PowerPilot_V*.exe`:

- `/startup` starts the normal tray app hidden after sign-in or install.
- `/install-refresh`, `/apply-plan-follow`, `/startup-on`, `/startup-off`, `/cleanup-old-versions`, and related maintenance commands run hidden for setup, plan refresh, startup registration, and old-version cleanup.
- The Plans tab may start a hidden same-user worker while `Use PowerPilot plans` is switching, so the main UI can keep painting.
- The Process Handling popup can start one temporary elevated same-EXE helper after UAC approval. It exists only while the popup is open, handles `User slow` / `Keep off` process requests, communicates through short-lived files under `%APPDATA%\PowerPilot`, and exits when the popup closes or after an idle timeout.

These helpers are local Windows processes. They do not send telemetry or create a background service.

The uninstaller removes installed files, the Windows startup entry, and plans matching the three PowerPilot names or known legacy PowerPilot and Codex names. A shared prefix alone does not qualify a plan for removal. Avoid giving a personal plan exactly the same name as a managed plan.

See the [logic review](docs/LOGIC_REVIEW.md) for the local checks covering plan switching, battery comparisons, display timers and automatic throttling.

## Command-Line Build

Build the app:

```powershell
.\build-purebasic.ps1
```

Build the installer:

```powershell
.\build-installer.ps1
```

The installer build produces:

- `build\PowerPilot_V1.3.YYMM.minute-of-month.exe`
- `build\PowerPilot_V1.3.YYMM.minute-of-month_Setup.exe`

## Build Requirements

- PureBasic x64
- Windows target
- Thread Safe runtime enabled
- Inno Setup 6 for installer builds

## Privacy

PowerPilot reads local hardware and battery data from Windows APIs and providers. It writes local settings, local logs, local Windows power-plan settings, the local Windows startup entry, and temporary helper command/result files under `%APPDATA%\PowerPilot` while Process Handling is open.

PowerPilot does not transfer information to networked systems unless the user or operator specifically asks for that outside the app.

Full privacy policy: [`PRIVACY_POLICY.md`](PRIVACY_POLICY.md)

## Repository Guide

- `PowerPilot_V1.3.pb` is the PureBasic compile entry point.
- `PowerPilot_BatteryTest.pb`, `PowerPilot_PlanProcessPowerApi.pb`, `PowerPilot_ThemeAndPopups.pb`, `PowerPilot_DisplayAndGraph.pb`, and `PowerPilot_ProcessHandlingCanvas.pb` hold the largest feature regions as include files.
- `build-purebasic.ps1` builds the app executable.
- `build-installer.ps1` builds the installer and records build context.
- `install-powerpilot.ps1` installs the newest setup artifact.
- `FUNCTION_MAP.md` explains the source layout.
- `docs\framework\README.md` is the full build-from-scratch framework documentation set.
- `USER_MANUAL.txt` is the detailed user manual bundled with the installer and opened from About.
- `INSTALLER_README.md` is the source for the quick user guide bundled into the installer as `README.txt`.
- `RELEASE_CHECKLIST.md` summarizes release steps.
- `PRIVACY_POLICY.md` is the public privacy policy for GitHub and Microsoft Store listing use.
- `MICROSOFT_STORE_SUBMISSION.md` records Store-facing publisher, support, privacy, and certification notes.
- `CODE_SIGNING_POLICY.md` documents signing policy.
- `SIGNPATH_APPLICATION.md` tracks SignPath Foundation application material.
- `POWERPILOT_LEARNINGS.md` captures implementation lessons that should survive chat/history cleanup.

## License

This project is licensed under the MIT License. See `LICENSE` in the source tree or installed `LICENSE.txt`.

## Copyright

Copyright: Dofta

Publisher / Microsoft Store developer name: Dofta
