# Algorithms And Logic

## Power Mode To Plan Mapping

When `Use PowerPilot plans` is enabled, PowerPilot maps Windows power mode overlays into the three fixed plans:

- Best performance maps to `PowerPilot Maximum`.
- Balanced maps to `PowerPilot Balanced`.
- Best power efficiency maps to `PowerPilot Battery`.

The app recreates missing managed plans when needed and never deletes arbitrary user plans. The managed plans are real Windows power schemes, so Windows can list them in older plan screens. PowerPilot still treats Windows power mode as the user-facing selector.

When `Use PowerPilot plans` is disabled, the follow loop records the last normal Windows plan but does not create, refresh, or activate PowerPilot-owned plans. If a managed plan is active at the moment the setting is disabled, PowerPilot switches back to the saved normal Windows plan when possible.

Plan activation prefers the native `PowerSetActiveScheme` API when PowerPilot plan use is enabled. `powercfg /SETACTIVE` remains a fallback because some Windows 11 normal-user sessions can activate through the API while the command-line tool returns access denied. Before any app-driven scheme activation, PowerPilot reads the current built-in-panel brightness when Windows exposes it, falls back to the current scheme brightness value if needed, and writes that brightness to the target scheme for the active AC/DC source. After a successful activation it reapplies the captured brightness through Windows monitor brightness WMI where available. This prevents switching into or out of PowerPilot plans from applying a stale 100% display-brightness value.

Process Handling uses Toolhelp snapshots plus `GetProcessTimes` to take a short live CPU sample without WMI. The popup runs a timer-driven spinner during the sample so the dialog stays responsive. Rows include accessible processes even when CPU use is near zero. Currently slowed rows are grouped first and sorted alphabetically, followed by a divider and other rows sorted by CPU seconds in the sample. Checking a row calls the same `SetProcessInformation(ProcessPowerThrottling)` EcoQoS path used by automatic maintenance throttling; clearing a row removes the execution-speed throttling bit when Windows allows it. The Result column distinguishes rows slowed automatically by PowerPilot, rows slowed by the user, rows already slowed externally by Windows/another tool, denied requests, and rows the user explicitly kept off. The change is per running PID, not a persisted startup rule, so processes can reset when they restart. Protected or elevated processes can deny the request.

Automatic high-CPU throttling is deliberately narrower than the manual popup. It runs only when `Throttle background` is enabled, the active plan is `PowerPilot Battery`, and Energy Saver is active. PowerPilot samples in the background on a timer, skips the foreground process and core Windows shell/system processes, and asks Windows to enable EcoQoS for non-foreground processes using at least about 1% CPU during the sample. Auto-applied rows are tracked as `Auto slowed` in the popup. If the user clears a row manually, PowerPilot marks that PID as user-kept-off and does not immediately reapply the automatic throttle to that running process.

Interactive `Use PowerPilot plans` toggles avoid a full three-plan rewrite when the managed plans already exist. The toggle path creates missing plans if needed, then activates or restores the appropriate Windows scheme. Full managed-plan refresh remains in install, hidden startup, and explicit settings-save paths so normal toggles stay responsive without racing Windows' single global active-scheme state.

## Plan Writing

`CreateManagedPlans()` and related helpers use `powercfg` to write plan settings and powrprof APIs to read/activate schemes where available. Values are clamped before writing:

- EPP: 0 to 100.
- Boost mode: valid combo index.
- Max processor state: 1 to 100.
- Max frequency: 0 to 6000 MHz.
- Cooling: valid combo index.

Battery Saver settings write Windows Energy Saver policy/threshold/brightness and low/reserve/critical battery behavior to PowerPilot-owned plans. Where applicable, `Follow Windows` copies values from the saved normal Windows plan into PowerPilot-owned plans. Energy Saver can follow Windows, use a PowerPilot automatic threshold, or force the Battery plan into Energy Saver while PowerPilot is running.

The Battery plan deliberately crawls on battery because modern CPUs usually have plenty of burst performance for ordinary work. Its defaults are EPP 70 on AC and 95 on DC, boost disabled, passive cooling, 70% AC max CPU with a 2200 MHz cap, 45% DC max CPU with a 1400 MHz cap, Power Saver-style ramp thresholds, and conservative core parking. It also writes hidden Windows saving policy that is not exposed in the plan editor: Balanced-derived personality for Modern Standby compatibility, DC device idle, low-power DC GPU preference, PCIe maximum link saving, Windows-managed DC standby networking, normal disconnected standby, shorter display/disk/sleep timeouts, DC hibernate after 30 minutes, and disabled DC wake timers. Installer refresh reapplies the full current PowerPilot plan policy to existing schemes so new hidden settings reach old installations without deleting user plans.

## Battery Telemetry

Battery telemetry combines Windows battery sources and static capacity data:

- Percent.
- Plugged in state.
- Charging state.
- Disconnected battery state.
- Remaining mWh.
- Full-charge capacity.
- Design capacity.
- Wear percent.
- Charge/discharge rates.
- Voltage.
- Cycle count when available.
- Windows runtime/estimate when available.

Windows does not always report time to full while charging. PowerPilot therefore records charging behavior and learns a capped average for future time-to-full estimates.

The visible detailed battery read default is 60 seconds. Between detailed reads, PowerPilot can use the cheap Windows `GetSystemPowerStatus` call to detect plug/charge changes; a detected change forces one detailed logged sample so the CSV keeps accurate transition rows without waking the heavier battery path continuously. Hidden Deep idle saver wakes about every 5 minutes, so hidden log intervals shorter than that are written on the next hidden wake rather than creating their own alarm.

## Battery Estimates

PowerPilot records:

- Average remaining time from smoothed discharge behavior.
- Current-rate time from instant discharge watts.
- Windows or firmware time if available.
- Learned charging rate for time to configured full target.

Battery Test uses current discharge watts for faster time-to-empty while discharging.

The plan comparison workflow is an on-battery-only Battery Test mode. It captures the starting brightness, asks Windows to keep the display and system awake, reapplies the captured brightness after compare plan switches and display-idle resets, checks for manual brightness changes during the run, nudges the display idle timer shortly before the active plan would dim or turn off the panel, disables PowerPilot plan following for the user-selected settle plus record cycle, enables PowerPilot plan following for the same settle/record cycle, then compares average watts. The defaults are 5 minutes to settle and 10 minutes to record each plan:

```text
average W = used mWh / 1000 / (measurement seconds / 3600)
delta W = standard Windows average W - PowerPilot average W
```

Positive delta means the PowerPilot cycle used less battery power. If AC is connected during the comparison, the test stops, restores the previous plan-follow setting, and resets without freezing a success summary.

The comparison timer uses a cheap `GetSystemPowerStatus` check for frequent plug/charge detection. PowerPilot still runs its normal configured refresh and logging cadence in both halves so app recording overhead is represented equally. The watt result uses the start and end mWh values at each measurement window boundary. Display nudge timing is read from the active plan's display-off timeout and hidden dim timeout; if the dim timeout is unavailable, PowerPilot uses half of the display-off timeout as a conservative fallback. The display idle timer is reset immediately at every comparison stage change, then nudged again shortly before the active plan would dim. The captured brightness is reapplied through Windows monitor brightness WMI where available so activating a standard or PowerPilot plan cannot jump the panel to that plan's stale brightness value. During the comparison, brightness is checked every 30 seconds and at stage boundaries/nudges; if it differs from the captured value by more than 2 percentage points, the comparison stops and the log records the change instead of overriding a user-selected brightness. Reports and result rows record the Energy Saver state and brightness for each measured half so standard-plan baselines that already include Energy Saver or a lower brightness are visible.

The plan-comparison recommendation is deliberately conservative. If brightness or Energy Saver differs between halves, it asks for a fixed-state rerun. If the plans are within 0.25 W, it treats them as tied and tells the user to compare both values with same-brightness best log rows; when both are about 1 W or more high, the likely cause is display/GPU/platform idle drift rather than plan settings alone. If PowerPilot wins, it recommends keeping PowerPilot plans enabled. If PowerPilot loses, it recommends rebooting, waiting idle, and rerunning the comparison before changing plan policy.

## Logging

`battery-log.csv` is the retained source of truth for:

- `battery` sample rows for graph/history math, mWh, watts, estimates, capacity, and normal log rows.
- `event` rows for PC power/session markers such as sleep, wake, shutdown, startup, hibernate, and improper shutdown.
- `app` rows for PowerPilot lifecycle/update/status markers. These break averages without becoming PC power events.
- `screen` rows for display state changes.
- `energy` rows for Energy Saver on/off changes.
- `test` rows for Battery Test, calibration, drain-helper, and plan-comparison steps.

Sleep, hibernate, shutdown, startup, wake, app close, and missing-sample gaps are treated as breaks for average-drain calculations.

## Graph Drawing

`DrawBatteryGraph()` draws to an offscreen image first, then blits once to the visible canvas. This reduces flicker and keeps the graph stable during refresh.

The graph uses marker priority and collision checks:

- Power/offline markers are higher priority than Energy Saver/normal transition markers.
- `0` marks offline/discontinued graph spans and `1` marks the return to online samples.
- Event letters close together stack above the same vertical line instead of overlapping each other.
- Marker letters draw as white text with black shadows so they stay readable over graph lines.
- The `Markers` checkbox hides both marker letters and the marker legend while keeping the graph line colors.

## Battery Test Accumulation

Battery Test tracks:

- Start and end percent.
- Start and end remaining mWh.
- mWh used.
- mWh charged.
- Discharge seconds.
- Charge seconds.
- Average discharge watts.
- Average charge watts.

Movement is calculated from changes in remaining mWh. Watt averages prefer measured charge/discharge watts when available.

Manual discharge tests are unplug-only and reset if AC is connected. Calibration workflows still follow the vendor/Windows plugged-in calibration behavior and do not hold the screen on.

## Lenovo Calibration Reset Completion

Lenovo reset completes only when all required observations are true:

1. The user has started Lenovo reset.
2. PowerPilot has observed plugged in and discharging.
3. PowerPilot has observed charging.
4. The final state is plugged in, not discharging, and not charging.

This avoids marking the test complete if the charger was merely plugged in without a Lenovo discharge/charge cycle.

## Drain Helper Regulation

The auto drain helper:

- Starts at 25% CPU load when discharge is already active.
- Uses the saved drain target time.
- Estimates current minutes from usable mWh and filtered discharge watts.
- Uses PI-style correction with hysteresis.
- Limits load changes to avoid large jumps.
- Does not stop just because target load reaches zero.
- Stops on charge recovery.

Test mode writes controller tick rows with load, watts, current minutes, target minutes, error, integral, and usable mWh.

## Safety Boundaries

The CPU load helper is local process load only. It does not change CPU TDP, firmware limits, charger behavior, or Lenovo calibration state. The UI warns the user to watch temperature.
