# Defaults And Settings

PowerPilot loads defaults first, then overlays `%APPDATA%\PowerPilot\settings.ini`. On first install, the values below are the defaults. After that, user-selected settings are saved and reused.

## General Defaults

| Setting | Default |
| --- | --- |
| Start with Windows | On |
| Use PowerPilot plans | On |
| Keep settings on reinstall | Off |
| Zoom | 100% of Windows display scaling |
| Screen saver mode | Off until selected. Local recovery state in blank-screen.ini |
| Throttle background | On |
| Deep idle saver | On |
| Energy Saver mode | Follow Windows |
| Energy Saver threshold | 20% |
| Energy Saver brightness | 70% |
| Battery levels | Follow Windows |
| Low battery warning | 10% |
| Reserve battery level | 7% |
| Critical battery level | 5% |
| Low battery action | Follow Windows |
| Critical battery action | Follow Windows |
| Restore normal plan on exit | On |
| Show tips | On |
| Last selected plan | `PowerPilot Balanced` |

## Battery And Log Defaults

| Setting | Default |
| --- | --- |
| Log samples | On |
| Log every | 5 min |
| Detailed read | 60 sec |
| Empty at | 0% |
| Full at | 100% |
| Use charge limit | Off |
| Charge limit max | 80% |
| Smooth | 60 min |
| Startup drain | 12%/h |
| Learned discharge estimate | 12%/h |
| Learned charge estimate | 0%/h until learned |
| Charge learning cap | 32 updates |
| Battery graph window | 24 h |
| Graph markers | On |
| Lenovo/drain helper target | 120 min |
| Compare settle | 5 min |
| Compare record | 10 min |

## Log Column Defaults

All log columns are visible on first install.

| Column | Default width |
| --- | ---: |
| Timestamp | 142 |
| Battery % | 55 |
| Avg time | 145 |
| Instant time | 72 |
| Win time | 64 |
| Now rate | 64 |
| Plugged in | 58 |
| Batt W | 76 |
| Screen | 74 |
| Laptop % | 78 |

## Plan Defaults

PowerPilot defines three fixed plans. The values are stored per plan and may be edited by the user later.

### PowerPilot Maximum

| Field | AC | DC |
| --- | ---: | ---: |
| EPP | 0 | 60 |
| Boost mode | 2 | 1 |
| Max processor state | 100 | 100 |
| Max frequency MHz | 0 | 0 |
| Cooling | 1 | 1 |

### PowerPilot Balanced

| Field | AC | DC |
| --- | ---: | ---: |
| EPP | 33 | 50 |
| Boost mode | 1 | 0 |
| Max processor state | 100 | 100 |
| Max frequency MHz | 0 | 0 |
| Cooling | 1 | 0 |

### PowerPilot Battery

| Field | AC | DC |
| --- | ---: | ---: |
| EPP | 70 | 95 |
| Boost mode | 0 | 0 |
| Max processor state | 70 | 45 |
| Max frequency MHz | 2200 | 1400 |
| Cooling | 0 | 0 |

Additional hidden Battery plan policy:

- Power plan personality: Balanced-derived for Modern Standby compatibility. The Maximum and Balanced plans use the same Balanced-derived personality for the same visibility reason; their performance character comes from the other plan settings.
- Active-use CPU policy deliberately crawls on battery to reduce spikes during normal use: EPP 70 on AC and 95 on DC, boost disabled, passive cooling, 70% AC max CPU with a 2200 MHz cap, 45% DC max CPU with a 1400 MHz cap, 10% minimum parked cores for the main processor class, 90% increase threshold, 60% decrease threshold, 3 increase-time checks, and 1 decrease-time check.
- Device idle: Power savings on AC and DC.
- GPU preference: default on AC, Low Power on DC.
- PCI Express link state: Maximum Power Savings on AC and DC.
- Standby networking: enabled on AC, managed by Windows on DC.
- Disconnected Standby: Normal on AC and DC.
- Display off: 5 minutes on AC, 3 minutes on DC.
- Disk idle: 30 seconds on AC and DC.
- Sleep: 5 minutes on AC, 3 minutes on DC.
- Hibernate: never on AC, 30 minutes on DC.
- Wake timers: enabled on AC, disabled on DC.
- Reserve battery level is written with the raw Windows reserve setting GUID because the short alias is not present on every system.

## Settings Persistence Rules

- `LoadSettings()` sets defaults first, then reads saved values.
- `UpgradeSettingsIfNeeded()` only changes old unchanged defaults or fills missing new fields.
- `SaveSettings()` writes app settings and all three plan definitions.
- Battery/log setting edits are debounced through `ScheduleBatterySettingsApply()` and `ApplyPendingBatterySettings()`.
- The Lenovo/drain helper target is saved as `BatteryCalibrationDrainMinutes`.
- User settings are not removed on reinstall when `Keep settings` is enabled.
