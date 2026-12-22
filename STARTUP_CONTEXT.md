# PowerPilot Startup Context

Last updated: 2026-12-22

## Verified build state

- Source file compiled successfully: PowerPilot_V1.3.pb
- Main build artifact verified: .\build\PowerPilot_V1.3.2612.31462.exe
- Installer assembly verified: .\build\PowerPilot_V1.3.2612.31462_Setup.exe

Latest verified artifact details:

- .\build\PowerPilot_V1.3.2612.31462.exe
  - Size: 1,327,616 bytes
  - Last write time: 2026-12-22 20:22:35
  - SHA-256: 3E103B9AC28577A016814C8FA7FCD15A12940A09205912955D680F82A1CFB051
- .\build\PowerPilot_V1.3.2612.31462_Setup.exe
  - Size: 2,495,854 bytes
  - Last write time: 2026-12-22 20:22:37
  - SHA-256: 293636DF0680D2F9A74DCE05D23556076E92BB1F2698471E392943D2951A0B43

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
