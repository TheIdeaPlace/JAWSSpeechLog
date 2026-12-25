# How the speech log works

Two parts: JAWS scripts that write the logs, and a viewer app that reads them.

## Logging

JAWS keeps a Speech History of the last 500 things it said. The scripts read it five times
a second and append whatever is new to the day's file. They never clear the history.

- `SpeechLogPoll` runs the loop. `SpeechLogCollect` reads `GetSpeechHistory()` and works out
  what is new. `SpeechLogFlush` writes it out.
- The history grows at the end and drops entries from the start, so the new text is what
  follows the longest end of the old copy that starts the new one. If no end matches, the
  whole read is logged with a marker that lines may have been missed.
- Each run of speech is stamped with the time and the program, but only when one of them
  changes since the last stamp.
- The program comes from `GetAppFilePath(true)`, which names the real program where
  `GetAppFileName` often names a Windows component. Store apps share a host program, so those
  are logged under their window title instead.
- The text is cleaned last, just before writing: control-type markers are stripped, line
  endings are normalized, and a stray null character that joining strings can leave is
  removed.
- After a failed write the text stays waiting and is tried again. Past about five seconds of
  failures JAWS speaks a warning, then retries every five seconds.
- While Windows is locked, disconnected or showing an administrator prompt, JAWS doesn't let
  scripts write files (`IsSecureDesktop()` is true, and `CreateObjectEx` returns nothing).
  The text waits in memory and is saved when that ends, with no warning. If JAWS closes first,
  that text is lost.

## The log files

One UTF-16 text file per day in `%LOCALAPPDATA%\JAWS Speech Log`, named `yyyy-MM-dd.txt`.
They stay in local app data because Documents may be copied to OneDrive. They are plain text,
so any text editor reads them. A section looks
like this:

```text
=== 07:04 Code.exe
Visual Studio Code
Release notes 0.1.0.md - Visual Studio Code
=== 07:05 Notepad.exe
2026-12-22.txt - Notepad
```

A line of `=== Speech History was cleared` means the history was emptied, which JAWS does itself
when Windows locks, unlocks, disconnects or reconnects. So what follows may
repeat or skip a line. A line of `=== Speech History was cleared, or lines were missed here`
means the same, or that more than 500 lines arrived within a fifth of a second and some were
lost.

## Install and keys

- The installer copies `SpeechLog.jss` and `SpeechLog.jsd` into the user's JAWS settings and
  compiles them with JAWS's own `scompile.exe`. It checks the exit code, since the compiler
  can leave a `.jsb` behind even when the source has errors.
- It loads the scripts through `myExtensions.jss`, which JAWS provides for add-ons, and puts
  the keys in `Default.JKM`. On uninstall it takes its own lines back out, and removes files
  it created only when nothing else is left in them. If `myExtensions.jss` is gone but its
  compiled `.jsb` still loads the speech log, that file is renamed, because JAWS would show a
  script load error.
- The layered keys are Insert+Space (or JAWSKey+Space), then Alt+H to pause or resume, and
  Alt+Shift+H to open today's log. The log opens in Notepad, started directly: through File
  Explorer the window did not come to the front.
- Pausing writes a file named `paused` in the log folder, so a pause outlasts a JAWS restart.
  What is said while paused is never logged. If JAWS starts while Windows is locked, it can't
  see that file yet, so nothing is written until it has looked. The keys decline while Windows
  is locked or at an administrator prompt, because they couldn't save the pause.

## Viewer

A WPF app in `viewer\`, built with `viewer\Build.cmd` into one `SpeechLogViewer.exe` (it
targets .NET Framework 4.8, so it runs as-is). It parses the day's file into entries stamped with time and
program, skipping blank lines, and shows them as two lists: Apps holds All speech plus each
program that spoke, with entry counts, and picking one shows only its lines; Enter on a
program jumps to its speech. The View menu sorts the Apps list alphabetically or by message
count. `viewer\SpeechLogViewer.Tests` holds the parser tests (`dotnet test`).

## Decisions

- Raw text only, never audio turned into text.
- Logging is on whenever JAWS runs, unless paused.
- Everything is logged, password boxes included, with a warning in the guides.
- Comparison is by character code, because `==` in JAWS scripts treats some white space
  characters as equal.

## Known limits

- Text waiting while Windows is locked past midnight is saved in the new day's file.
- Windows runs a second JAWS, as SYSTEM, for the lock screen, sign-in screen and administrator
  prompts. The speech log isn't installed for that one, so what it reads there is never logged,
  and the speech log keys do nothing there. What the user's own JAWS says meanwhile is logged.
- JAWS empties its Speech History when Windows locks, unlocks, disconnects or reconnects. A line
  spoken in the last fifth of a second before that can be missed.
- If JAWS restarts in a filled-in password box, it can speak the whole password.
- If all 500 history entries are the same line, further repeats of it are not logged.
- If the history is cleared and the next line matches the last one before it, that line can
  be missed.
- Simulated typing in a test VM is not echoed by JAWS, so typed letters need a person to
  check. Not tested: a full disk, other JAWS versions, and the Speech History warning as JAWS
  starts.

## Running the script tests

`tests\round11.ps1` needs vmtest and a VM task named `jawslog` with JAWS 2027 installed. Set
`VMTEST_PS1` to `vmtest.ps1`, and `VMTEST_CWD` to the folder it runs from, before running it.
