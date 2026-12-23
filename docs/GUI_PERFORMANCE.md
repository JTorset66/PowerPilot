# PowerPilot GUI performance

## Release verification for 1.3.2612.32377

Both GUI tests passed on the packaged source. With live battery and brightness reads, the window took 482 ms to create, the log opened in 18 ms, and 20 forced layouts took 952 ms. All nine tabs returned to their original widths. The synthetic log contained 13,406 rows. These are individual measurements on one PC.

## Follow-up on version 1.3.2612.32341

On **23 December 2026**, the installed version was running from Program Files. A 35-second observation recorded **0.08 CPU seconds** for PowerPilot, about **0.22% of one CPU core**. This short sample points to intermittent delays. It does not establish long-term battery consumption.

The table compares isolated calls in the source used for 1.3.2612.32341 with follow-up tests through local build **1.3.2612.32355**. The tests used synthetic history and real hardware reads. Timings vary with load.

| Operation | Before | After |
| --- | ---: | ---: |
| 20 successive window sizes on Overview | 5,993 ms | 874–1,169 ms |
| Repeating a layout at an unchanged size | 77–96 ms | Under 1 ms |
| One process snapshot | 351–466 ms | 10–18 ms |
| Reading Windows boot time | 541 ms | 22–36 ms |
| Checking the recent sleep event on wake | 1,168 ms | 161–172 ms |

The resize test explicitly performed a layout at each size. During a normal drag, the controls update at release. The active tab resizes first and the remaining pages catch up when selected. All nine page containers grew and returned to their original widths in the regression test.

The original 64-bit process record was 560 bytes. The [Windows PROCESSENTRY32W structure](https://learn.microsoft.com/en-us/windows/win32/api/tlhelp32/ns-tlhelp32-processentry32w) needs native alignment. Using [PureBasic structure alignment](https://www.purebasic.com/documentation/reference/structures.html) produced a 568-byte record. The first test then found 348 processes directly, including the test program. Both original scans had returned zero native entries and launched PowerShell. This correction also allows existing maintenance and battery-saver scans to see processes. Testing used read-only enumeration and did not change process priorities.

The boot-time lookup now reads [Win32_OperatingSystem](https://learn.microsoft.com/en-us/windows/win32/cimwin32prov/win32-operatingsystem) directly. It returned the same boot time as the previous query. The wake check uses [wevtutil](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil) with the same 12-hour window. No matching sleep event was present during testing. Sample text covered wake and hibernation labels. Both queries retain compatibility fallbacks.

Of 14,106 retained measurements, 13,931 showed full capacity, AC connected and zero charge and discharge. The log included pairs of charging-flag changes a few seconds apart. Expected scheduled samples are included in that count. The new build keeps live updates but uses the chosen CSV interval for unchanged full capacity with no power flow. An isolated test covered scheduled and manual rows, reconnects and charge changes. No existing history was edited.

These measurements cover individual routines. Visual inspection of a real drag, a full sleep and wake cycle, process throttling and a full startup with real plan changes remain outside these tests.

## First round of improvements

### What caused the pauses

On this laptop the retained log held about 13,400 rows. Repeated charge-state changes near full charge generated extra samples between the regular logging intervals. When PowerPilot received power events on the Overview tab, it rebuilt thousands of rows in the hidden log. One isolated rebuild took 12.6 seconds on the main window thread. Even a virtual list with every row exposed received over 33,000 notifications during a stall.

The local preview indexes appended rows when the Log tab is active. Windows receives at most 100 rows at a time. The seven-day history and full CSV remain available. Browsing an earlier page or selecting rows pauses automatic scrolling. **Latest** returns to the newest samples. The graph and statistics refresh on their own tabs.

### Measurements

The same laptop ran both builds with a synthetic 13,400-row CSV, real battery and brightness reads, and the optimized x64 PureBasic compiler. The baseline used commit `2e97052` from version `1.3.2612.31462`. These are elapsed times for specific routines in a test window. They exclude most startup work and do not measure every mouse click or paint.

| Operation | Baseline | Local preview |
| --- | ---: | ---: |
| Forced battery refresh on Overview, median of three | 16,328 ms | 14 ms |
| Range of those three refreshes | 4,532–17,387 ms | 12–23 ms |
| Preparing the window for display | 26,942 ms | 150 ms |
| Loading the Log tab | 41,724 ms | 17 ms |
| Reading panel brightness | 407 ms | 39 ms |
| Creating the window | 1,291 ms | 1,414 ms |
| Drawing the graph | 27 ms | 35 ms |

Except for the three Overview samples, the table shows one run per build. The baseline outlasted the test harness timeout and finished writing its measurements afterwards. Individual timings varied with system load. A separate two-minute stress run of the paged log completed 151 updates with a maximum refresh time of 155 ms.

For machines with one brightness provider, PowerPilot reads the same WMI value directly. On this machine the direct and existing PowerShell paths both returned 70%. The previous path remains available for ambiguous or failed reads.

A separate read-only simulation of the three plans with test settings found 216 of 249 requested settings already matched Windows. The preview skips those writes and keeps the original writer for changes and unknown values. The simulation intercepted all writes. Full startup, switching real plans and installation remain unmeasured.

## Repeat the checks

Run from the PowerPilot folder with the PureBasic x64 compiler on PATH.

```powershell
.\tests\battery-log-regression.ps1
.\tests\gui-refresh-regression.ps1
.\tests\gui-refresh-regression.ps1 -LiveBattery
```

The default GUI test simulates battery readings. Use the final command on a laptop to include real read times. The harness uses a private log and settings under `build\gui-regression`, intercepts clipboard output and fails if a powercfg write is attempted. It checks inactive tabs, native list text, page boundaries, multiple selections, new samples, marker filtering, column widths, full CSV export, older headers, retention and a missing log.

The automated tests do not cover visual spacing of the four log buttons at every display scale, scrolling in both themes, or opening the app from the tray at the instant of a power event.
