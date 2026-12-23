# PowerPilot logic review

Local test build **1.3.2612.32377** passed **63 of 63** logic checks. The first 22 checks reproduced 12 failures before the fixes. Some failures exercised the same defect through different paths.

## What changed

| Area | Behavior in the test build |
| --- | --- |
| Switching plans | Ordinary startup and toggles reuse existing plans and create missing ones. An explicit request for the already active plan succeeds. An unchanged timer tick skips the display refresh. |
| Plan selection | The Windows mode takes priority. Without a mode, an active PowerPilot Battery plan remains Battery. “Balanced (Recommended)” selects Balanced and “Recording - High Performance” selects Maximum. Both previously matched “eco”. |
| Plan cleanup | Activation checks the actual Windows plan identifier. Deletion requires a readable list and a known active standard plan. Cleanup uses exact current and legacy names. Names with parentheses are preserved. Windows errors during rename and configuration are surfaced by the plan editor. |
| Comparison | Both switches must succeed. A change in active plan, connection to AC, or unavailable capacity at a measurement boundary stops the test. The monitor leaves the test plan alone. Power uses the elapsed time in each half. The saved plan preference survives temporary modes and exit. |
| Display | A manual brightness change stops the comparison without undoing the change. Ending a comparison releases its temporary display hold when Blank & stay on is active. Reapplying blank mode keeps the original timers for restoration. |
| Process handling | Both automatic policies respect Keep off and User slow. They share ownership of automatic changes, release foreground processes and check process creation time before clearing a throttle. One click triggers one action. |
| Energy Saver | PowerPilot-controlled saver checks the current Windows plan even when the GUI's last displayed plan is stale. Standard mode excludes this PowerPilot-specific signal. |

## Verification

Run from the project folder in PowerShell with the PureBasic x64 compiler available.

| Command | Observed result |
| --- | --- |
| `./tests/logic-regression.ps1` | 63 checks passed using simulated plan, process, battery and display operations and private settings. Two simulated ten-minute measurements returned 3.0 W for 500 mWh and 1.5 W for 250 mWh. |
| `./tests/battery-log-regression.ps1` | Battery history fixture passed. |
| `./tests/gui-refresh-regression.ps1` | All nine tabs resized. Log selection, filtering, paging, column changes and retention passed with 13,406 rows. |
| `./tests/gui-refresh-regression.ps1 -LiveBattery` | Passed with real battery and brightness reads. Window creation took 397 ms and opening the log took 19 ms in this run. |
| `./tests/blank-screen-check.ps1` | Read-only check of the installed configuration found a 900-second Blank screen saver delay and all 12 display-off timers set to Never across three PowerPilot plans, locked and unlocked, on AC and battery. |

## Upgrade verification

The installer upgraded a running **1.3.2612.32341** installation to **1.3.2612.32377**. A single new instance started automatically. The installed executable, help files, shortcut target, startup command, five plan identifiers and screen saver configuration were checked. All 12 display-off timers remained set to Never.

## Limits

- The isolated logic checks simulated plan changes, process throttling, brightness and screen saver writes. Full discharge timing, monitor hardware behavior, clean-machine installation and every firmware-specific tuning option remain unverified.
- A custom plan with exactly the same name as a managed or legacy plan can still be treated as managed. A shared prefix alone is safe. Explicit plan recreation and detection of a newly selected external base during normal monitoring can still rebuild plans by design.
