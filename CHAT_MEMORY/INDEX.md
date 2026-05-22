# Chat Memory Index

Use this folder to keep session summaries and pasted chat transcripts close to the codebase.

Important limit:

- Full automatic capture of IDE chat history is not available from this repo alone because the editor chat stream is not exposed to the local project files.
- The helper script here gives a fast local save path so the repo can still keep durable memory between sessions.

## Current pinned files

- CURRENT_CONTEXT.md for the latest working summary
- LATEST_BUILD.md for the latest auto-generated installer-build summary
- ..\STARTUP_CONTEXT.md for build and installer verification

## Retention defaults

- chat-memory entries kept: 30
- snapshot archives are trimmed by build-installer.ps1, default: 8

## Saving new chat memory

Example:

    powershell
    .\CHAT_MEMORY\save-chat-memory.ps1 -FromClipboard -Title "dGPU display recovery"

You can also pass text directly:

    powershell
    .\CHAT_MEMORY\save-chat-memory.ps1 -Title "session note" -Text "Summary goes here"

## Saved entries

- 2026-05-22 15:22:32 +02:00 : [installer build 2026-05-22 15-22-32](logs/2026-05-22_15-22-32-installer-build-2026-05-22-15-22-32.md)
- 2026-05-22 14:44:12 +02:00 : [installer build 2026-05-22 14-44-12](logs/2026-05-22_14-44-12-installer-build-2026-05-22-14-44-12.md)
- 2026-05-22 14:38:28 +02:00 : [installer build 2026-05-22 14-38-27](logs/2026-05-22_14-38-28-installer-build-2026-05-22-14-38-27.md)
- 2026-05-18 02:02:31 +02:00 : [installer build 2026-05-18 02-02-31](logs/2026-05-18_02-02-31-installer-build-2026-05-18-02-02-31.md)
- 2026-05-18 01:57:05 +02:00 : [installer build 2026-05-18 01-57-05](logs/2026-05-18_01-57-05-installer-build-2026-05-18-01-57-05.md)
- 2026-05-18 01:55:17 +02:00 : [installer build 2026-05-18 01-55-17](logs/2026-05-18_01-55-17-installer-build-2026-05-18-01-55-17.md)
- 2026-05-18 01:48:03 +02:00 : [installer build 2026-05-18 01-48-02](logs/2026-05-18_01-48-03-installer-build-2026-05-18-01-48-02.md)
- 2026-05-18 01:41:07 +02:00 : [installer build 2026-05-18 01-41-07](logs/2026-05-18_01-41-07-installer-build-2026-05-18-01-41-07.md)
- 2026-05-18 01:21:04 +02:00 : [installer build 2026-05-18 01-21-04](logs/2026-05-18_01-21-04-installer-build-2026-05-18-01-21-04.md)
- 2026-05-18 01:19:14 +02:00 : [installer build 2026-05-18 01-19-14](logs/2026-05-18_01-19-14-installer-build-2026-05-18-01-19-14.md)
- 2026-05-18 01:14:17 +02:00 : [installer build 2026-05-18 01-14-17](logs/2026-05-18_01-14-17-installer-build-2026-05-18-01-14-17.md)
- 2026-05-18 01:07:04 +02:00 : [installer build 2026-05-18 01-07-04](logs/2026-05-18_01-07-04-installer-build-2026-05-18-01-07-04.md)
- 2026-05-18 01:00:17 +02:00 : [installer build 2026-05-18 01-00-17](logs/2026-05-18_01-00-17-installer-build-2026-05-18-01-00-17.md)
- 2026-05-18 00:53:07 +02:00 : [installer build 2026-05-18 00-53-07](logs/2026-05-18_00-53-07-installer-build-2026-05-18-00-53-07.md)
- 2026-05-18 00:47:22 +02:00 : [installer build 2026-05-18 00-47-22](logs/2026-05-18_00-47-22-installer-build-2026-05-18-00-47-22.md)
- 2026-05-18 00:46:11 +02:00 : [installer build 2026-05-18 00-46-11](logs/2026-05-18_00-46-11-installer-build-2026-05-18-00-46-11.md)
- 2026-05-18 00:10:09 +02:00 : [installer build 2026-05-18 00-10-09](logs/2026-05-18_00-10-09-installer-build-2026-05-18-00-10-09.md)
- 2026-05-18 00:05:07 +02:00 : [installer build 2026-05-18 00-05-07](logs/2026-05-18_00-05-07-installer-build-2026-05-18-00-05-07.md)
- 2026-05-18 00:04:07 +02:00 : [installer build 2026-05-18 00-04-07](logs/2026-05-18_00-04-07-installer-build-2026-05-18-00-04-07.md)
- 2026-05-18 00:01:44 +02:00 : [installer build 2026-05-18 00-01-44](logs/2026-05-18_00-01-44-installer-build-2026-05-18-00-01-44.md)
- 2026-05-17 23:47:42 +02:00 : [installer build 2026-05-17 23-47-42](logs/2026-05-17_23-47-42-installer-build-2026-05-17-23-47-42.md)
- 2026-05-17 23:36:47 +02:00 : [installer build 2026-05-17 23-36-47](logs/2026-05-17_23-36-47-installer-build-2026-05-17-23-36-47.md)
- 2026-05-17 23:25:34 +02:00 : [installer build 2026-05-17 23-25-34](logs/2026-05-17_23-25-34-installer-build-2026-05-17-23-25-34.md)
- 2026-05-17 23:12:14 +02:00 : [installer build 2026-05-17 23-12-14](logs/2026-05-17_23-12-14-installer-build-2026-05-17-23-12-14.md)
- 2026-05-17 22:25:43 +02:00 : [installer build 2026-05-17 22-25-43](logs/2026-05-17_22-25-43-installer-build-2026-05-17-22-25-43.md)
- 2026-05-17 22:17:51 +02:00 : [installer build 2026-05-17 22-17-51](logs/2026-05-17_22-17-51-installer-build-2026-05-17-22-17-51.md)
- 2026-05-17 22:09:52 +02:00 : [installer build 2026-05-17 22-09-51](logs/2026-05-17_22-09-52-installer-build-2026-05-17-22-09-51.md)
- 2026-05-17 22:05:39 +02:00 : [installer build 2026-05-17 22-05-38](logs/2026-05-17_22-05-38-installer-build-2026-05-17-22-05-38.md)
- 2026-05-17 21:46:37 +02:00 : [installer build 2026-05-17 21-46-37](logs/2026-05-17_21-46-37-installer-build-2026-05-17-21-46-37.md)
- 2026-05-17 21:10:53 +02:00 : [installer build 2026-05-17 21-10-53](logs/2026-05-17_21-10-53-installer-build-2026-05-17-21-10-53.md)
