# Verification Checklist

Use this checklist before releasing or installing a new PowerPilot build.

## Logic Checks

- Settings load defaults first, then overlay saved values.
- New settings are added to `AppSettings`, `LoadSettings()`, `SaveSettings()`, clamp logic, `ApplySettingsToGui()`, and event handling.
- New gadgets are added to the gadget enumeration before use.
- Tooltips are added and cleared for every new visible control.
- Battery Saver settings stay separate from estimate-only `Empty at` / `Full at`.
- PowerPilot-owned plans stay Balanced-derived so they remain visible on Modern Standby systems.
- With `Use PowerPilot plans` enabled, PowerPilot activates managed plans as a normal user through `PowerSetActiveScheme`, with `powercfg /SETACTIVE` only as fallback.
- Toggling `Use PowerPilot plans` preserves the current display brightness for the active AC/DC source; it must not jump to 100% unless brightness was already 100%.
- On the Plans tab, the selected managed-plan row follows the active PowerPilot plan, and the static Plan/Installed/Purpose labels do not show a native hover highlight.
- Battery plan hidden policy covers GPU preference, PCIe link state, device idle, DC standby networking, disconnected standby, display/disk/sleep/hibernate timeouts, and wake timers.
- Battery Test modes do not overlap: manual, plan comparison, vendor detected, Lenovo reset, charge recovery, complete, and monitor.
- Lenovo reset does not complete until plugged-in discharge, charging, and final idle have all been observed.
- Auto drain stops on charging and does not stop only because load falls to zero.
- CPU load threads are stopped on manual end, app exit, update close, and charge recovery.
- Report files are created only in `%APPDATA%\PowerPilot\reports`.
- `Open report` handles missing reports gracefully.

## GUI Checks

- Text fits at normal Windows scaling.
- Button labels are short enough for their fixed widths.
- Dynamic values do not resize layout.
- Battery Saver summary fits without wrapping over controls.
- Plans tab Purpose text is fully readable at the tested window scale.
- Battery Test status and report areas do not overlap.
- The graph does not flicker when refreshed.
- Hidden tabs do not redraw heavy canvases unnecessarily.

## Build Checks

Run:

```powershell
.\build-purebasic.ps1
```

Expected result:

- Exit code 0.
- Versioned EXE exists in `build\`.

Run:

```powershell
.\build-installer.ps1
```

Expected result:

- Exit code 0.
- Versioned setup EXE exists in `build\`.
- `powerpilot.iss` version fields match `#AppVersion$`.
- Pre-build snapshot exists.

## Install Checks

Run:

```powershell
.\install-powerpilot.ps1
```

Expected result:

- Installer exit code 0.
- PowerPilot is running after install.
- No installer or cleanup process remains.
- Installed app folder contains EXE, icons, USER MANUAL, README, LICENSE, and notices.

## Battery Test Checks

Manual test:

- `Manual` starts a test.
- Test starts only when unplugged.
- Plugging in stops and resets the test.
- `End` freezes summary while still on battery.
- `Copy report` copies text.

Plan comparison:

- `Compare` starts only when unplugged.
- Settle and Record minute spinners save and reload; defaults are 5 and 10 minutes.
- Popup explains the selected settle / record sequence for both standard Windows and PowerPilot plans.
- Popup stage and countdown update once per second.
- Standard Windows and PowerPilot cycles are both logged as `BATTERY TEST` rows.
- The screen stays on at the starting brightness during comparison, including immediately after switching to standard Windows plans and back to PowerPilot plans.
- Changing brightness during comparison stops the run and records the brightness change in the Battery Test log.
- Plugging in stops and resets the test, and restores the previous plan-follow setting.
- Completed comparison saves a report and logs the watt difference.

Lenovo reset:

- `Lenovo reset` starts mode.
- If unplugged, guide waits for charger.
- Plugged-in discharging starts auto drain.
- Charging stops auto drain.
- Plugged-in idle after charging completes the test.
- A `.txt` report is saved under `%APPDATA%\PowerPilot\reports`.
- `Open report` opens the latest report.

Drain helper test mode:

- `Test mode` writes controller tick rows during auto drain.
- Rows include load, watts, current minutes, target minutes, error, integral, and usable mWh.

## Release Checks

- Update release notes and GitHub release changelog.
- Keep framework docs aligned with changed behavior.
- Do not include unrelated local logs or user-specific report data in release commits.
