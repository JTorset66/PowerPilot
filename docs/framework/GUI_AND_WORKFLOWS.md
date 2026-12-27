# GUI And Workflows

PowerPilot uses one resizable tabbed PureBasic window. `CreateMainWindow()` builds the window and `PowerPilot_TabLayout.pb` arranges controls on each page. `HandleAction()` dispatches user actions.

## Tab Order

1. Overview
2. Plans
3. Battery Saver
4. PowerPilot Log
5. Battery Graph
6. Battery Stats
7. Power Use
8. Battery Test
9. About
10. Settings

Native tabs wrap onto extra rows as needed. When the window is restored or
resized, each group uses the available width after accounting for zoom,
margins and scrollbars. Sections stack when adjacent controls would overlap.

All dropdowns share `TabComboCallback` in `PowerPilot_TabLayout.pb`. Closed
dropdowns pass wheel messages to their scroll area and require the list to
open before selection. Open lists use native Windows input handling.

The native tab control handles wrapping, focus, and clicks. `PaintPanelTabs`
uses its item rectangles to paint the captions and active tab. Each scroll
area fits the actual client area of its pane after Windows display scaling.
`LayoutTabViewport` measures the page, allows for scrollbars, and fills the
available width. Only the main window follows the monitor work area.
Scroll areas keep their own origin and full page size at high zoom.
Label and field positions remain relative to the group.

`PositionTabFrames` records the page and section bounds in device pixels.
`PaintTabSurface` paints the rounded borders, shading, and heading rules
on the scroll area's inner window. Keep the section titles and fields as
native controls so they retain focus, tooltips, and wheel behavior.

Secondary windows use Windows display scaling and stay within the current
monitor work area. The saved tab zoom applies to all ten main pages.

## Overview

Overview shows power, battery, hardware, activity and display status.

## Settings

Settings groups startup, appearance, window placement and screen saver preferences. Fit adapts to the window. Fixed zoom ranges from 80% to 200% relative to Windows display scaling. Screen saver mode sets the idle and lock display timers to Never for the three managed plans. Screen saver settings opens the Windows chooser. Sleep and lid actions still apply.

Fast behavior checkboxes read the final state after a short delay. `Hide to tray` and `Exit` sit beside the tabs. The title bar icon opens the window menu.

## Plans

The user can enable `Use PowerPilot plans` to let Windows power mode activate the three managed plans, or disable it to leave standard Windows plans active while PowerPilot observes and logs. A small rotating circle replaces the checkbox while plan activation is running. Normal toggles activate existing plans without rewriting all managed plans; full refresh is reserved for install, hidden startup, and settings-save paths. Plan switches preserve the current display brightness for the active AC/DC source before activating the target scheme, so an old plan brightness value does not force the screen to 100%. When a PowerPilot plan is actually active, the plan list selects that active plan and the editor follows it. When disabled, the managed-plan list, plan tuning controls, and managed-plan Battery Saver/Low Battery Guard controls are ghosted because they do not apply to the active standard Windows plan. The user selects one of the three managed plans and edits AC/DC processor behavior while plan use is enabled. `Save plan` writes the plan to Windows, and `Defaults` restores the selected plan's default values. Plan columns stay fixed. Clicking a selected plan clears the selection and disables editing until another selection, leaving the active plan unchanged.

## Battery Saver

Centralizes Windows Energy Saver, low/reserve/critical battery thresholds, low/critical battery actions, background throttling, deep idle saver, and normal-plan restore-on-exit. `Throttle background` and `Deep idle saver` use the same fast final-state debounce as the Settings checkboxes. When `Throttle background` is enabled, PowerPilot can also auto-request Efficiency mode for non-foreground background processes above about 1% CPU, but only while `PowerPilot Battery` is active and Energy Saver is on. Energy Saver and low-battery guard values can follow the saved normal Windows plan where that has a clear Windows counterpart. Reserve is a Windows warning level only; actions happen at Low and Critical. These settings are written to PowerPilot-owned plans while plan use is enabled; inactive dependent controls and labels are ghosted together. On app exit PowerPilot can switch back to the last normal Windows plan it saw.

## Battery Graph

Shows a retained battery history graph with selectable 1-, 3-, 6-, 12-, 18-, 24-, 36-, 48-, 60-, and 72-hour time windows, plus Max for the retained 168-hour log window. Drawing uses an offscreen image buffer and blits once to the canvas to avoid flicker.

Graph markers use compact letters: `Z` sleep/suspend, `H` hibernate, `W` wake, `S` shutdown, `P` startup, `!` improper shutdown, `0` offline, `1` online, `E` Energy Saver, and `N` normal. Power/offline markers have priority over Energy Saver/normal markers. Crowded marker letters stack above their vertical line as white letters with black shadows.

## PowerPilot Log

Shows retained CSV rows with configurable visible columns. The log keeps separate row types because each one feeds different behavior: `battery` rows feed graph/math, `event` rows feed power markers and session breaks, `app` rows mark app lifecycle without becoming PC power events, `screen` rows track display state, `energy` rows track Energy Saver changes, and `test` rows record Battery Test/comparison steps. The visible `Markers` checkbox hides or shows non-sample marker rows. Copy buttons export visible rows or full CSV data. Column widths are saved. Clicking a selected row clears only that row. Log and Plans alternate row colors and highlight selections with the theme accent.

## Battery Stats

Shows latest event, today's battery summary, sleep/off loss summary, visible column controls, retained-log Battery Analysis with last-run/source/interval details and a local stats-helper note, a Refresh analysis button, and export/import settings controls.

## Power Use

Estimates app battery cost from process CPU time normalized to total logical CPU capacity over a 60-second live window plus a user-selected average window. It is an estimate, not a hardware power meter. The Idle Checks text points users toward same-brightness log baselines, screen/Energy Saver/update/app rows, and a reboot-plus-idle retest when both standard Windows and PowerPilot plans sit about 1 W or more above a known good baseline. The `Processes` button opens a themed Process Handling popup that samples live process CPU use with an in-popup spinner, hides PowerPilot itself, lists accessible processes even when CPU use is near zero, and uses a wider custom canvas table instead of a native list. Opening the popup starts a temporary elevated helper through one UAC approval; checkbox actions use that helper while the popup is open, and closing the popup tells the helper to exit. Slowed rows appear first alphabetically, followed by a divider and other processes sorted by CPU use. `User slow` and `Keep off` are the only checkbox columns because they are the only user actions. `User slow` requests Windows Efficiency mode/EcoQoS for that running process; `Keep off` prevents PowerPilot automatic slowing for that process. `Auto`, `Other`, and `State` are observed status columns, and a dash in `User slow` means that manual action is not available for that row. The footer counts visible auto/user/external slowed rows. The popup follows the main window View scale.

## Battery Test

Battery Test has four areas:

- Workflow: explains the manual, compare, and calibration choices, shows mode/phase/elapsed time, and holds the workflow buttons.
- Live Windows Readings: battery percent, remaining mWh, watts, estimate, and the next expected user action.
- Report and Log: explains that BATTERY TEST log rows are written, exposes report buttons, and shows a short on-screen summary.
- Calibration Drain Helper: explains that Auto uses local CPU load during calibration/test workflows, shows the target time, auto control, telemetry mode, and live load state.

### Manual Discharge Test

1. User clicks `Manual`.
2. PowerPilot requires the laptop to be on battery.
3. PowerPilot records discharge until the user ends the test or plugs in.
4. Plugging in stops and resets the manual test.

### Plan Comparison Test

1. User clicks `Compare`.
2. PowerPilot requires the laptop to be on battery and opens a popup with instructions, stage text, and a countdown with seconds.
3. `Settle` and `Record` are saved minute settings. Defaults are 5 minutes to settle and 10 minutes to record each plan, for a 30-minute quick comparison.
4. PowerPilot disables PowerPilot plans, lets standard Windows plans settle, then measures standard Windows-plan draw.
5. PowerPilot enables PowerPilot plans, lets PowerPilot plans settle, then measures PowerPilot-plan draw.
6. The popup and Battery Test summary show the watt difference. Positive delta means PowerPilot used less.
7. PowerPilot logs each stage, plan activation cycle, selected timing, result, and recommendation as `BATTERY TEST` rows.
8. The comparison captures the starting brightness, uses `SetThreadExecutionState` display/system required flags, reapplies the captured brightness after compare plan switches/display resets, checks for manual brightness changes, and uses an adaptive display-idle nudge. PowerPilot resets the display idle timer at each stage change, then nudges shortly before the active plan would dim or turn off the panel, so the screen stays on at the starting brightness without frequent artificial input. If brightness changes during the run, the comparison stops and logs the reason.
9. Result text and saved reports include whether Energy Saver was on and what brightness was measured for each half. The saved report adds a recommendation: brightness or Energy Saver mismatches ask for a rerun; tied or high results point users toward platform/display idle drift instead of plan settings alone.
10. Plugging in stops, resets, and restores the previous plan-follow setting.

### Vendor Calibration Detected

When Windows reports plugged in and discharging, PowerPilot identifies vendor calibration-like behavior. It starts monitoring automatically if no other test is active.

### Battery Calibration

The `Calibration` button starts a guided workflow for laptop battery calibration runs where firmware exposes plugged-in discharge through Windows.

Rules:

1. If the PC is unplugged, PowerPilot waits for the charger.
2. The drain target uses the saved `Target min` setting.
3. When Windows reports plugged in and discharging, PowerPilot starts auto drain helper.
4. When charging starts, PowerPilot stops auto drain and CPU load.
5. When the PC is plugged in, not discharging, and not charging after charge recovery, the test completes.
6. PowerPilot writes a complete report to `%APPDATA%\PowerPilot\reports`.
7. `Open report` opens the latest saved `.txt` report through Windows' default file handler.

### Calibration Drain Helper

`Target min` is saved as `BatteryCalibrationDrainMinutes`. Typed values are read from the spin text before Auto starts. If Auto is already active and the target changes, the helper resets its end time and controller state to the new target. `Auto` starts PI-style load control for the selected target time. `Test mode` writes detailed controller telemetry rows to the log for tuning runs.

### Report Buttons

- `Open report` opens the newest saved Battery Test report.
- `Copy report` copies the full report text to the clipboard. The visible report panel shows a shorter screen summary to avoid clipped report text.

## About

About explains local data, privacy boundary, bundled manual/readme/license docs, and what PowerPilot cannot measure directly.
