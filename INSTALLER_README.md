# PowerPilot User Guide

PowerPilot is a small Windows tray app that manages three local Windows power plans and records local battery history.

The three plans are:

- `PowerPilot Maximum`
- `PowerPilot Balanced`
- `PowerPilot Battery`

PowerPilot can follow the normal Windows power mode control. You use Windows to choose Best performance, Balanced, or Best power efficiency. When `Use PowerPilot plans` is enabled, PowerPilot switches to the matching PowerPilot plan. When it is disabled, PowerPilot leaves standard Windows plans active.

Older Windows power-plan screens may also list the three PowerPilot-owned plans because they are real local Windows schemes. That is expected. The normal Settings power mode choices remain efficiency, balanced, and maximum performance. When `Use PowerPilot plans` is enabled, PowerPilot maps those modes to the matching plan while it is running.

## First Use

1. Install PowerPilot.
2. Let setup finish creating or refreshing the PowerPilot plans.
3. Look for PowerPilot in the Windows notification area.
4. Open it from the tray icon or desktop shortcut when you want to inspect or tune it.
5. Leave it running in the tray if you want automatic power-mode following or local battery logging.

PowerPilot does not require a helper service. Setup needs administrator approval to install into Program Files, but the post-install commands, startup entry, and tray app run as the normal user. Some setup and runtime work uses hidden command-line invocations of the same installed PowerPilot executable; these are local helper processes, not a separate service.

## What Each Tab Does

### Overview

Use Overview to see the current state.

- `Active plan` shows the Windows power plan that is active right now.
- `Windows mode` shows the Windows power mode PowerPilot is following.
- `Battery` and `Energy Saver` show live battery/saver state.
- `Latest action` shows the latest thing PowerPilot did.
- `Hardware` summarizes CPU, memory, graphics, and display state.
- `Battery Runtime` summarizes watts, runtime estimates, capacity, and wear.
- **PowerPilot activity** shows the read and log intervals, app power estimates and Energy Saver policy.

The last tab, **Settings**, holds general preferences. All pages fill the available space at every zoom. In narrow windows sections stack, and scroll bars appear when needed.

### Plans

Use Plans to choose whether PowerPilot should actively use its plans and to tune the three PowerPilot plans.

`Use PowerPilot plans` controls whether Windows power mode activates `PowerPilot Maximum`, `PowerPilot Balanced`, or `PowerPilot Battery`. Uncheck it to follow standard Windows plans only while PowerPilot keeps observing and logging.

Select `Maximum`, `Balanced`, or `Battery`, change the values, then click `Save plan`.

Plain meanings:

- `Energy`: lower is faster, higher is more efficient.
- `CPU boost`: Windows boost mode. Efficient modes reduce burst power; Aggressive responds fastest.
- `Max CPU`: highest allowed CPU state as a percent.
- `CPU MHz cap`: maximum CPU frequency. `0` means uncapped.
- `Cooling`: Passive favors lower fan use and lower clocks. Active favors cooling.

There is a plugged-in column and a battery column because Windows can use different behavior on AC power and on battery.

### Battery Saver

Use Battery Saver to control Windows battery-saving behavior from PowerPilot while the app is running.

- `Energy Saver`: `Follow Windows` copies the saved normal Windows plan policy. `Automatic threshold` uses the configured battery percent. `Battery plan always` forces Energy Saver for the PowerPilot Battery plan.
- `Turn on at`: Energy Saver battery threshold. Active only in `Automatic threshold` mode.
- `Brightness`: controls whether PowerPilot writes the Windows Energy Saver brightness scale; in `Follow Windows` mode the brightness policy is copied from the saved normal Windows plan.
- `Throttle background`: asks Windows to slow safe background maintenance work in efficiency mode.
- `Deep idle saver`: reduces hidden-tray wakeups to about 5 minutes and marks PowerPilot itself as background/EcoQoS while hidden. The Battery plan is separate and uses deliberate slow battery-side CPU caps.
- `Restore normal plan on exit`: switches back to the last non-PowerPilot Windows plan PowerPilot saw when the app exits.
- `Follow Windows levels`: copies low/reserve/critical battery levels from the saved normal Windows plan. When unchecked, `Low warning`, `Reserve`, and `Critical` write explicit levels to PowerPilot-owned plans. `Follow Windows` for Low/Critical actions copies the saved normal Windows plan action; Reserve is warning-only.

### Battery Graph

Use Battery Graph to see live battery information and a selectable percent graph.

The graph marks battery samples, Energy Saver state, and power events on a fixed 0% to 100% scale, with hour-only labels. Choose 1, 3, 6, 12, 18, 24, 36, 48, 60, or 72 hours, or `Max` for the retained 168-hour log window. Windows up to 24 hours label every hour; longer windows label every fourth hour. Blue line segments mean normal battery samples. Green line segments mean Energy Saver was active at that point, either from Windows or PowerPilot's controlled Battery plan setting. Orange line segments mean offline/discontinued samples. Red vertical lines show PC power events. Marker letters are shown in the graph: `Z` sleep/suspend, `H` hibernate, `W` wake, `S` shutdown, `P` startup, `!` improper shutdown, `0` offline, `1` online, `E` Energy Saver, and `N` normal. Thin vertical lines mark graph color changes. Crowded marker letters stack as white letters with black shadows. Use `Markers` on the graph tab to show or hide marker letters and their legend. It helps answer questions like:

- Did the battery drop while asleep?
- Did the laptop wake?
- Is active battery drain higher than expected?
- Is Windows reporting a useful runtime estimate?

Remaining-time fields:

- `Average`: based on recent logged battery drop. If the laptop is on AC or the drain is too small to trust, PowerPilot says so instead of showing a huge runtime.
- `Now`: based on current discharging rate. While charging, PowerPilot uses the average estimate.
- `Windows`: Windows or firmware estimate.
- `Full run`: average estimate from the configured full point down to the configured empty point, only with believable on-battery drain data.
- `As-new run`: the same full-to-empty estimate scaled to the battery's original design capacity, using the same believable-data rule.

### PowerPilot Log

The Log and Plans lists use alternating row colors. The theme accent marks the selected rows. Click a selected row again to clear just that row. Clearing the plan selection pauses editing and leaves the active plan unchanged.

Use PowerPilot Log when you want details or a copyable CSV.

The log can include:

- `battery` sample rows for graph/history math
- `event` rows for sleep, wake, shutdown, startup, hibernate, and improper shutdown markers
- `app` rows for PowerPilot start, exit, update close, and short status messages
- `screen` rows for screen on, dim, and off transitions
- `energy` rows for Energy Saver on/off transitions
- `test` rows for Battery Test, including comparison stages and measurement summaries

Main settings:

- `Log samples`: turn retained battery sample logging on or off.
- `Log every` sets the interval for saving battery rows when `Log samples` is checked. A full battery at zero charge and discharge follows this interval even if its charging flag switches repeatedly on AC.
- `Read every`: how often detailed battery data is read while the window is open. The default is 60 seconds; cheap Windows status checks catch plug/charge changes between detailed reads, and tray mode backs off to about 5 minutes.
- `Empty at`: the percent used as the empty point for PowerPilot estimates. It can be 0%; Windows low and critical battery behavior is on the Battery Saver tab.
- `Full at`: the percent used as the full point for discharging estimates and the target for charging estimates.
- `Use charge limit`: use the laptop charge limit instead of 100%.
- `Average window`: how much recent battery history is averaged.
- `Startup drain`: temporary drain estimate used right after app start.
- `Reset log`: clears retained log rows, graph history, and current estimate learning.

PowerPilot keeps a capped learned charging rate in user settings, up to 32 recent charging-learning updates, so future time-to-full estimates can start closer before fresh charging history builds.

The log shows up to 100 rows per page. Use `Older` and `Newer` to change pages, or `Oldest` and `Latest` to jump to either end of the history.

- `Copy rows` copies selected rows, or the newest row on this page if nothing is selected.
- `Copy CSV` copies the full retained CSV.

### Battery Stats

Use Battery Stats for summaries.

- `Latest Event`: last sleep, wake, shutdown, startup, hibernate, or improper shutdown event.
- `Sleep/Off Loss`: battery lost across sleep, hibernate, shutdown, startup, or large missing-sample gaps.
- `Today`: today's range, active battery time, active drain, wear, and cycles.
- `Visible Log Columns`: hides or shows optional log columns, including average time, now/rate, Windows time, plugged-in state, battery watts, screen event, laptop brightness, and marker rows including app, screen, Energy Saver, and Battery Test entries.
- `Battery Analysis`: when analysis last ran, retained rows/spans pulled, covered time interval, stable capacity, normal power, runtime, calibration, charging, and a local stats-helper note. `Refresh analysis` forces a fresh battery read/log row before rebuilding it.

During vendor battery calibration, Windows can report plugged in and discharging at the same time. PowerPilot treats that as active battery use while still showing that external power is present.

`Avg active drain` is the average battery drop per hour while awake and on battery. `Total battery used today` adds up each on-battery discharging period. Example: 80% to 60% counts as 20%; after charging back to 90%, 90% to 70% counts as another 20%. Recharging does not subtract from the total, so the value can go over 100% in one day.


### Power Use

Use Power Use to see the app's estimated battery cost.

PowerPilot watches its own process CPU time over a 60-second live window and a configurable average window. The Battery Graph `Avg use` row defaults to 10 minutes and lets you choose 1 to 60 minutes. This is useful for checking whether the app itself is unusually active.

When plugged in, PowerPilot keeps the estimate active by using the current full-charge capacity and learned average discharging rate as the battery discharging basis.

`CPU time` is normalized to total logical CPU capacity. It tops out at 60 seconds when PowerPilot uses all logical CPUs for the whole 60-second window.

`CPU load` is shown as a share of total logical CPU capacity, not as a share of one core. This matches the live mW estimate below it; the average mW uses the selected average length.

`Full-to-empty cost` estimates how many seconds of battery runtime this app may consume across the configured `Full at` to `Empty at` range. `About 5 sec` is very small; it means PowerPilot is estimated to cost about five seconds across that usable battery window if the same app CPU share continued.

It is an estimate, not a hardware meter.

The lower half explains how to read the numbers and gives a short idle-investigation checklist. It points you toward best same-brightness log rows, screen/Energy Saver/update/app rows, and a reboot-plus-idle retest when both standard Windows and PowerPilot plans sit about 1 W or more above a known good baseline.

### Battery Test

Use Battery Test to monitor a battery run or vendor calibration workflow.

- `Manual`: starts an unplug-only discharge report. Plugging in stops and resets the manual test.
- `Compare`: runs an on-battery standard-Windows-vs-PowerPilot comparison with user-selectable Settle and Record minutes. The defaults are 5 minutes to settle and 10 minutes to record each plan, for a 30-minute quick run. The popup stage/countdown window includes seconds. During this comparison, PowerPilot keeps the screen on at the current brightness and nudges the display idle timer shortly before the active plan would dim or turn off the panel. The result records Energy Saver state and measured brightness for both halves, then adds a recommendation. If both halves are high compared with same-brightness best log rows, suspect display/GPU/platform idle drift instead of plan settings alone.
- `Calibration`: waits for the charger, starts the saved drain helper target during plugged-in calibration discharge, stops load when charging starts, and saves a `.txt` report when charging reaches idle.
- `Vendor calibration detected`: appears automatically when Windows reports plugged in and discharging.
- `Charge recovery`: tracks charging back to the configured full target.
- `Report and Log`: shows a short screen summary. `Open report` opens the latest saved Battery Test report. `Copy report` copies start/end percent, mWh moved, average watts, comparison results, observed runtime, and capacity notes.
- `Calibration Drain Helper`: automatically targets a chosen drain time with filtered PI-style load changes about every 10 seconds, starting gently during plugged-in calibration discharge, and stops when charging starts. `Test mode` adds detailed controller rows for tuning runs.
- Battery Test live stats refresh about once per second while that tab is selected. Other tabs keep the normal read interval.
- While discharging, Battery Test estimates time to empty from current discharge watts so it reacts faster than the normal smoothed graph estimate.

Battery Test writes clear `BATTERY TEST` rows into the retained PowerPilot Log, including comparison stage changes, plan activation cycles, measurement start/end values, results, and the comparison recommendation. Saved reports live in `%APPDATA%\PowerPilot\reports`.

### About

Use About for an in-app summary of what PowerPilot does.

It shows:

- the installed PowerPilot version
- the short purpose of PowerPilot
- the automatic plan mapping from Windows power mode
- the battery fields, screen states, laptop brightness, and event rows PowerPilot can log
- what local Windows data PowerPilot reads
- what local settings, retained rows, and Windows plan values PowerPilot writes
- privacy notes, including that PowerPilot does not send data anywhere by itself
- Store developer identity and copyright information
- MIT license information and where to find the full installed `LICENSE.txt` file
- `USER MANUAL`, `README`, and `LICENSE` buttons for opening the bundled manual, guide, and license text
- update, settings, documentation, and uninstall notes
- boundaries for the Power Use estimate, including that it is not a hardware power meter

### Settings

- **Appearance** follows Windows or uses Light, Dark or one of seven color themes. **Strong colors** increases the tint on color themes.
- **Window and zoom** shows the app and Windows scales. Use **Fit** for automatic sizing or **80% to 200%** for a fixed size. Both let sections adapt to the window.
- **Save size and position** remembers where to open PowerPilot next time, including a maximized window. **Reset** restores the centered default. If the screen changes, the window fits the available work area.
- **Startup and tips** controls whether PowerPilot starts in the tray at sign-in and shows hover help.
- **Saved settings** includes **Keep settings on reinstall** for preferences and edited plans. Use **Export settings** to create an INI backup and **Import settings** to restore one.
- **Screen saver mode** keeps the display powered on PowerPilot plans, even when locked. Open **Screen saver settings** to select any Windows saver, wait time and sign-in options. Choose Blank for a black screen. Clearing the box restores the prior display timers. Sleep still applies.

Use Alt+V for zoom and Alt+T for themes. Click the top-left PowerPilot icon or press Alt+Space or Alt+W for window sizing and placement.

The tabs wrap when space is tight. **Hide to tray** keeps PowerPilot running. **Exit** closes it.

## Screen Brightness Logging

PowerPilot tries to log built-in laptop screen brightness percent on normal battery sample rows.

It uses this order:

1. Windows monitor WMI, matched to the internal laptop panel.
2. A conservative `Dxva2.dll` monitor-brightness fallback only when the display layout is unambiguous.
3. Blank value if Windows does not expose a trustworthy laptop-panel brightness value.

This avoids accidentally logging an external monitor as the laptop screen.

## Installer Behavior

The installer:

- installs PowerPilot into `Program Files\PowerPilot`
- creates a desktop shortcut
- uses one combined two-column front page with setup summary and read buttons for USER MANUAL, README, LICENSE, and THIRD-PARTY NOTICES
- shows final setup status after file copy while it refreshes plans, handles settings, registers startup, and starts the tray app
- enables tray startup for the current user
- launches PowerPilot hidden in the tray after install
- runs post-install commands and the tray app as the current user without UAC elevation
- keeps existing user settings when that preference is enabled
- installs newer versioned app builds side-by-side
- writes `PowerPilot update close` when replacing a running copy
- waits for older PowerPilot versions to close before starting the new tray app
- removes stale old versioned app files
- creates missing PowerPilot plans and refreshes their CPU, battery, Energy Saver, and hidden platform policy during normal updates and hidden startup; the Battery plan uses a deliberate crawl profile while keeping PowerPilot's DC hibernate floor
- checks that installer and cleanup helper processes have exited
- supports repair and uninstall from Windows Apps/Programs

The uninstaller removes installed files, the startup entry, and plans matching the three PowerPilot names or known legacy PowerPilot and Codex names. Cleanup verifies that a standard Windows plan is active before removing managed plans. A custom plan with an identical managed name cannot be distinguished by name.

## Hidden Local Helpers

PowerPilot does not install a Windows service or a separate helper executable. Hidden helper work uses the same installed `PowerPilot_V*.exe`:

- setup and update commands refresh plans, persist settings, register startup for the current user, log update close, and clean older versioned EXEs
- `/startup` launches the normal tray app hidden after install or sign-in
- the Plans tab can use a hidden same-user worker while plan follow is switching
- the Process Handling popup can start one temporary elevated same-EXE helper after UAC approval; it handles `User slow` / `Keep off` actions while the popup is open, uses short-lived files under `%APPDATA%\PowerPilot`, and exits when the popup closes or after an idle timeout

These helper invocations stay local and do not send telemetry.

## Privacy

PowerPilot reads local Windows hardware, battery, display, and power-plan information. It writes local settings and a local retained CSV log.

PowerPilot does not send data to networked systems unless you or the operator separately choose to share copied logs or files.

## Notes

- PowerPilot no longer uses separate helper executables or a helper service; hidden helper work is done by command-line modes of the same installed app.
- PowerPilot does not read live CPU temperature, fan speed, package watts, or live GPU telemetry.
- Laptop brightness is sampled on normal battery rows, but skipped while the logged screen state is off.
- PowerPilot manages only plans it owns.
- Windows power behavior can still vary by device firmware, drivers, and hidden Windows settings.
