# PowerPilot Startup Context

Last updated: 2026-12-23

## Verified build state

- Source file compiled successfully: PowerPilot_V1.3.pb
- Main build artifact verified: .\build\v1.3.2612.32460\PowerPilot_V1.3.2612.32460.exe
- Installer assembly verified: .\build\v1.3.2612.32460\PowerPilot_V1.3.2612.32460_Setup.exe

Latest verified artifact details:

- .\build\v1.3.2612.32460\PowerPilot_V1.3.2612.32460.exe
  - Size: 1,339,392 bytes
  - Last write time: 2026-12-23 13:00:33
  - SHA-256: 111D3BEE59F168A594BFA9AD6E36E42E20F7A3F6E15040CDCBB359148469F48A
- .\build\v1.3.2612.32460\PowerPilot_V1.3.2612.32460_Setup.exe
  - Size: 2,503,095 bytes
  - Last write time: 2026-12-23 13:00:34
  - SHA-256: 631E6AEA9FCE6BB6291084A5EF4F43B4F51A4540D4C3296B3B734EEF83C9F934

## Current feature notes

- Control keeps only the Maximum, Balanced, and Battery plans.
- The tray app observes Windows power mode and can map it to PowerPilot plans.
- Plan creation refreshes PowerPilot plans from the current non-PowerPilot Windows plan when one is selected.
- CPU information comes from CPUID inline assembly.
- GPU names come from Windows display adapter enumeration plus CPU-based iGPU resolution, without helpers.

## Installer status

- Installer assembly was rebuilt successfully with build-installer.ps1.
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
