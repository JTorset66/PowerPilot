# PowerPilot Startup Context

Last updated: 2026-12-27

## Verified build state

- Source file compiled successfully: PowerPilot_V1.3.pb
- Main build artifact verified: PowerPilot_V1.3.2612.38670.exe
- Installer assembly verified: PowerPilot_V1.3.2612.38670_Setup.exe

Latest verified artifact details:

- PowerPilot_V1.3.2612.38670.exe
  - Size: 1,473,536 bytes
  - Last write time: 2026-12-27 20:30:14
  - SHA-256: 4A2063B969970CCBADE4E19DDB2AB82EB7E445B812DBE61960979D98E4A7CE7B
- PowerPilot_V1.3.2612.38670_Setup.exe
  - Size: 2,545,890 bytes
  - Last write time: 2026-12-27 20:33:28
  - SHA-256: F80193F2AAD77E8C059F186B261E374B75BA931388DCF506B49A7895498B94A5

## Current feature notes

- Settings holds general preferences, including Fit, fixed zoom, screen saver and saved window placement.
- All ten tabs use the available width. Only the main window is constrained to the monitor work area.
- Control keeps only the Maximum, Balanced, and Battery plans.
- The tray app observes Windows power mode and can map it to PowerPilot plans.
- Plan creation refreshes PowerPilot plans from the current non-PowerPilot Windows plan when one is selected.
- CPU information comes from CPUID inline assembly.
- GPU names come from Windows display adapter enumeration plus CPU-based iGPU resolution, without helpers.

## Installer status

- The unsigned Windows x64 upgrade was installed and verified. All nine installed files matched the build.
- Latest install verification, when available, is tracked in CHAT_MEMORY\LATEST_INSTALL.md.
- This file confirms build and installer assembly status inside the project directory for quick startup reference.

## Retention defaults

- Snapshot archives kept: 8
- Chat-memory entries kept: 30

## Latest snapshot

- Snapshot was skipped for this run.

## Where to look first on a new startup

1. README.md
2. STARTUP_CONTEXT.md
3. CHAT_MEMORY\CURRENT_CONTEXT.md
4. CHAT_MEMORY\LATEST_BUILD.md
5. CHAT_MEMORY\LATEST_INSTALL.md
6. CHAT_MEMORY\INDEX.md

## Working habit reminder

- Take regular snapshots or commits.
- Good times to snapshot:
  - before changing power-plan logic
  - before rebuilding the installer
  - before running elevated install or uninstall steps
  - before larger UI or power-plan refactors
