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
  Alt+Shift+H to open today's log, and Ctrl+Shift+H for JAWS Speech Log Control. JAWS uses
  Ctrl+H there itself, to copy its Speech History. A log opens in Notepad, started directly: through File
  Explorer the window did not come to the front.
- Pausing writes a file named `paused` in the log folder, so a pause outlasts a JAWS restart.
  What is said while paused is never logged. If JAWS starts while Windows is locked, it can't
  see that file yet, so nothing is written until it has looked. The keys decline while Windows
  is locked or at an administrator prompt, because they couldn't save the pause.

## JAWS Speech Log Control

Insert+Space, then Ctrl+Shift+H opens a page in JAWS's Results Viewer, the window Speech
History uses. The page is HTML, so it has a real button, check boxes and links.

- JAWS turns text added with a function into a link that starts with `jaws:` and an internal
  code. The page takes that start from its first link, removes the link, and uses the start for
  its own links and buttons. The code isn't written into the scripts, since it belongs to JAWS.
- That first link has to be added before the HTML. The viewer drops HTML that comes before any
  other text.
- JAWS reads from the top each time the page is built. So the Pause and Start button changes its
  own text. The page is built again after a delete, when its key is pressed again, and when the
  pause key was used while it was open. In that last case it waits until the page is in front,
  because building it brings it to the front.
- The button changes its text 300 ms after it calls JAWS. When the text changed at the same moment,
  JAWS kept reading the old text, "Logging is on", after a pause.
- The page keeps the checked days in `window.name`, so they stay checked when it's built again
  after the pause key or a missing log. Opening the page with its key starts with none checked.
- The page has a title. Without one, JAWS can read out the viewer's address for the page, which
  holds the whole page as code.
- JAWS ignores a call from a page that is longer than about 250 characters. So the selection goes
  over as one letter for each log, in parts of 180. Nothing is deleted unless every part came,
  in order, from the newest page, and as many logs are selected as the page counted.
- Only files named like `2026-12-25.txt` are listed, and only those can be deleted. The days are
  settled before the question is asked, and the page isn't built again while it's open. The
  question names the days when there are five or fewer.
- The page asks for paused or started, never for the other one, and asking for what's already so
  changes nothing. So a page that is out of date can't save what was said during a pause.
- Deleting is permanent, because a log can hold a password that JAWS spoke.
- JAWS reads the top of the page twice when it opens. It does the same with Speech History.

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

## Testing JAWS Speech Log Control

`tests\control.ps1` runs in a test VM with JAWS running, elevated, once each with `-Part main`,
`delete`, `edge`, `safety`, `many`, `guard`, `lock`, `read` and `result`. `-Rounds` repeats the last three, and `-Busy` runs `read` and `result` with every processor loaded. `guard` needs `GuardPage.jss` beside it. It clears the log folder, so never run it on a PC in use. Keys sent from a
program that isn't elevated don't reach JAWS in the Results Viewer.

## Running the script tests

`tests\round11.ps1` needs vmtest and a VM task named `jawslog` with JAWS 2027 installed. Set
`VMTEST_PS1` to `vmtest.ps1`, and `VMTEST_CWD` to the folder it runs from, before running it.
