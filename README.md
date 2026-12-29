# JAWS speech log

Saves what JAWS says as plain text, one file per day, with no 500-line limit. It is a small
set of scripts for JAWS 2027, plus a viewer app for reading the logs. No audio is recorded.

A password can reach the log if JAWS speaks it. Pause before typing one.

## Install

- Run `src\Install.cmd` (or `Install.cmd` from the release folder), then restart JAWS.
  `src\Uninstall.cmd` removes it. For another JAWS version, pass `-Version`, such as
  `Install.cmd -Version 2026`.
- The installer only touches your own JAWS settings. It keeps a backup while it works, and
  puts every file back if any step fails.

## Every day

- Logging runs whenever JAWS runs, unless paused. What JAWS reads on the lock screen, the
  sign-in screen and administrator prompts isn't logged.
- **Pause or resume:** Insert+Space, then Alt+H. A pause lasts through a JAWS restart.
- **Open today's log:** Insert+Space, then Alt+Shift+H.
- **Logs:** `%LOCALAPPDATA%\JAWS Speech Log`, one plain text file per day.
- **JAWS Speech Log Control:** Insert+Space, then Ctrl+Shift+H.

## JAWS Speech Log Control

This is a page in the same window JAWS uses for Speech History. Escape closes it.

- **Pause logging** or **Start logging:** one button, which shows whichever applies.
- **Logs:** a link for each day, newest first, with its size. Enter opens that log in Notepad.
- **Select:** a check box after each link.
- **Delete selected logs:** asks first. Deleted logs don't go to the Recycle Bin, so they can't
  be recovered. If you delete today's log, a new one starts with the next thing JAWS says,
  unless logging is paused.

## Viewer

Open the logs in any text editor, or use the dedicated log viewer. Run
`SpeechLogViewer.exe` from the release folder (or build it with `viewer\Build.cmd`, which
needs the .NET SDK). It runs on any Windows 10 or 11 PC, with nothing extra to install,
and opens today's log on its own. The Apps list holds All speech plus each program that spoke, with entry counts; picking
one shows only its entries, and Enter on one jumps to its speech. The Speech list holds one
row per line: the speech, then the program, then the time. The View menu sorts the Apps list
alphabetically or by message count. Keys: Tab moves between the lists, Ctrl+O opens another
day's file, F5 reloads. Blank lines are left out, since they would only be silent stops.

## Release folder

`Make-Release.cmd` builds the viewer and copies it with the scripts and a ReadMe note into
`release\`. Zip that folder to share it.

## How it works

`HOW-IT-WORKS.md` explains the scripts, the log format, the viewer, and the known limits.

## What is here

| Folder | What |
|---|---|
| `src` | The JAWS scripts and installer |
| `viewer` | The viewer app source (`SpeechLogViewer.slnx`), its tests, and `Build.cmd` |
| `tests` | The script test suite. `round11.ps1` runs the whole suite in a test VM with JAWS 2027. It needs vmtest: set `VMTEST_PS1` to `vmtest.ps1`, and `VMTEST_CWD` to the folder it runs from. `control.ps1` runs inside the VM and tests JAWS Speech Log Control with real keys |
| `builds` | Copies of test builds 1 to 3, with their guides, evidence and acceptance results |
| `history` | Every working file from development, including early versions and one-off checks |
| `release` | What `Make-Release.cmd` assembles: the scripts, the viewer, and the ReadMe note |
