# PowerPilot v1.3

PowerPilot v1.3 is the next release line after v1.1. It keeps the same fixed-plan model while tightening hidden startup, tray behavior, dependent settings, layout, and view scaling.

Current release build **v1.3.2612.32377**.

## Faster windows and more reliable power plans

PowerPilot v1.3.2612.32377 improves responsiveness when opening the tray window, resizing tabs, browsing a long battery log and viewing running processes.

- Ordinary plan switches reuse installed plans. PowerPilot checks which plan Windows actually activated and reports a failed switch.
- On systems without a Windows power mode reading, “Balanced (Recommended)” now selects Balanced. The letters “eco” inside another word no longer select Battery.
- Plan comparisons stop if the active plan changes or a switch fails. A manual brightness change is preserved, and temporary comparison settings leave the saved plan preference intact.
- **Keep off** applies to both automatic process controls. Bringing an automatically slowed process to the foreground releases PowerPilot’s automatic control.
- Cleanup checks for an active standard plan and matches only known current and legacy plan names. Avoid giving a personal plan exactly the same name as a managed plan.

## Windows x64 downloads

Run `PowerPilot_V1.3.2612.32377_Setup.exe` to install or upgrade. The standalone executable and SHA-256 checksum files are included. Both executables are unsigned.

| File | SHA-256 |
| --- | --- |
| `PowerPilot_V1.3.2612.32377_Setup.exe` | `baf77bc463e9c71d64a2b2e414dfde4d0611ce979ed9c9aa49f6fa4b55b79898` |
| `PowerPilot_V1.3.2612.32377.exe` | `667ff1e4b4a26dac7330d3cd5a37558e076ca69c95d10ca41103b71f06de0263` |

## Blank & stay on

Choose **Overview → Blank & stay on** to use the Windows Blank screen saver while keeping the monitor powered. The option keeps your existing delay and sign-in requirement. It uses 15 minutes if no delay is set.

- Prevents idle and lock display shutoff on all three PowerPilot plans, on AC and battery.
- Pauses pointer nudges from **Keep screen on** so the screen saver can run.
- Restores the previous screen saver and display timers when cleared.
- Setup now waits for the previous tray app to close before starting the new version.

Sleep and lid settings still apply. A powered display uses more battery than a switched-off display.

## Highlights

- Hidden startup uses `/startup` so PowerPilot starts in the tray after install and sign-in, reapplies saved settings, observes Windows power mode, and stays hidden until opened.
- Tray activation shows the already-created window quickly, then refreshes stale visible data after the first paint.
- Battery Saver brightness now has a checkbox; unchecked means PowerPilot leaves the Windows Energy Saver brightness setting untouched.
- Dependent controls now gray out when inactive:
  - `Turn on at` when Energy Saver mode is `Battery plan always`
  - `Brightness` when brightness writing is unchecked
  - `Log every` when sample logging is unchecked
  - charge-limit percent when `Use charge limit` is unchecked
- PowerPilot Log sampling controls were realigned into a cleaner grid with consistent units and spacing.
- Battery Graph now includes 1-hour, 3-hour, and Max history windows for close-up checks or the full retained 168-hour log window.
- Battery Graph live status now shows a configurable app-use average, defaulting to 10 minutes.
- Theme switching now keeps the window visible while locking repaint until the dark/light update is complete.
- The desktop UI was polished with a Fluent-like light/dark surface, stronger frame titles, and clipping fixes for About, Low Battery Guard, and Battery Graph frame spacing.
- Overview hardware details are aligned in one left column, with a saved `Zoom factor` selector on the right.
- View zoom supports 50%, 75%, 100%, 125%, and 150% content scaling without shrinking the window shell.
- Build and release artifacts now use the `PowerPilot_V1.3...` filename line.
- Public publisher / Microsoft Store developer name is Dofta, with a GitHub-hosted privacy policy and support contact to avoid exposing a personal email address.
- Battery Test adds an on-battery `Compare` workflow that measures standard Windows plans against PowerPilot plans with user-selectable Settle/Record minutes, stage/countdown popup guidance, screen-on protection at current brightness, display-idle reset at every stage change, Energy Saver and brightness state in the result, log rows for activation cycles, a saved watt-difference report, and a recommendation when both plans appear limited by display/GPU/platform idle drift.
- Compare now captures the starting brightness and reapplies it after compare plan switches/display resets, so switching into standard Windows plans should not bump a 30% screen to a stale 40% plan brightness.
- Compare now stops and logs the reason if brightness is changed during the run, rather than silently forcing a deliberate user change back to the starting value.
- `PowerPilot Battery` now uses a deliberate crawl profile: EPP 70 on AC and 95 on DC, boost disabled, passive cooling, 70% AC max CPU with a 2200 MHz cap, 45% DC max CPU with a 1400 MHz cap, Power Saver-style ramp thresholds, conservative core parking, low-power DC GPU preference, maximum PCIe link saving, shorter display/disk/sleep timeouts, and PowerPilot's DC hibernate floor.
- Fast behavior checkboxes now use a final-state debounce without a spinner, so rapid on/off clicks settle to the last visible state. `Use PowerPilot plans` keeps the spinner, but the slow apply starts after the debounce so quick toggles collapse before plan work begins.
- App-driven plan switches now preserve the current display brightness for the active AC/DC source, avoiding stale target-plan brightness values that could jump the screen to 100%.
- Shared plan activation now reapplies the captured brightness after successful Windows scheme activation, not only before the switch.
- Interactive plan-follow toggles are faster because existing managed plans are activated/restored without rewriting all three plan definitions; full refresh still runs during install, hidden startup, and settings saves.
- The Plans tab now selects the actually active PowerPilot plan and uses static plan-list column labels so the header text does not flash light blue on hover.
- Detailed visible battery reads now default to 60 seconds, with cheap Windows power-status checks forcing a detailed log row on plug/charge transitions.
- PowerPilot Log row types are explicit: `battery`, `event`, `app`, `screen`, `energy`, and `test`.
- Power Use now has a Process Handling popup that samples live process CPU use with an in-popup spinner, lists accessible processes including near-zero CPU rows, groups slowed rows first, lets the user request Windows Efficiency mode per running process, and labels rows as Auto slowed, User slowed, External slowed, denied, or user-kept-off.
- Process Handling now starts a temporary elevated helper through one UAC approval while the popup is open, so `User slow` and `Keep off` checkbox changes can apply to protected/elevated processes without repeated prompts.
- Documentation now calls out the hidden local helper model: setup/startup/plan workers are command-line modes of the same EXE, and the only elevated runtime helper is the temporary Process Handling worker.
- Process Handling now keeps process rows visible even when native CPU-time access is denied and reports native/fallback scan counts in the popup status.
- The Process Handling spinner is smaller, padded to prevent clipped dots, and paints over the list background so it does not appear as a square block.
- Process Handling now uses a wider custom canvas table instead of a native ListIcon, with checkboxes only for user actions (`User slow` and `Keep off`) plus plain observed `Auto`, `Other`, and `State` columns; PowerPilot's own process is hidden from this list, and actionable boxes use stronger contrast than the row background.
- Overview now has a `Keep screen on` checkbox in the PowerPilot section. It asks Windows to keep the display awake and nudges shortly before the current dim/off timeout without changing the user's selected brightness.
- Heavy PureBasic source regions are now split into include files for Battery Test/Compare, plan/process/power APIs, theme/popups, display/graph refresh, and the custom process table while keeping `PowerPilot_V1.3.pb` as the compile entry point.
- `Throttle background` can automatically request Efficiency mode for non-foreground processes above about 1% CPU, but only while `PowerPilot Battery` is active and Energy Saver is on.
- Secondary popups now center over the current PowerPilot window after View scaling is applied and stay clamped to the active monitor work area.

## Source And Build

- Main source: `PowerPilot_V1.3.pb`
- Default build stamping: `1.3.YYMM.minute-of-month`
- Executable pattern: `PowerPilot_V1.3.YYMM.minute-of-month.exe`
- Installer pattern: `PowerPilot_V1.3.YYMM.minute-of-month_Setup.exe`

## Previous build artifacts (May 2026)

- `PowerPilot_V1.3.2605.31162.exe`
  - SHA-256: `5689222B4FC839CC7AC3C53DAE4E0292359BCDFCD6D0CE270F512F3F259C5B43`
- `PowerPilot_V1.3.2605.31162_Setup.exe`
  - SHA-256: `75227F2A54F1104EB787924E58DF1D59DCBFBCEF14D9BBC18AF2237D7BA62DA6`

## Verification

Before publishing a v1.3 release:

- Run `.\build-purebasic.ps1`
- Run `.\tests\battery-log-regression.ps1`
- Run `.\build-installer.ps1`
- Install the generated setup and confirm PowerPilot starts hidden in the tray
- Confirm `Zoom factor` scales tab contents without shrinking the main window shell
- Confirm About shows Store developer/copyright as Dofta
