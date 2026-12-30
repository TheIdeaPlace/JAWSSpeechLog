JAWS Speech Log, version 0.1.2.

At times I need more than the 500 lines of JAWS speech history. With
information coming at me from so many places these days, I also figured that
if I have heard it or read it in braille with JAWS, I might as well have a
record of it. I wanted to try Meta's Muse too, so I combined all of that into
what I am calling JAWS Speech Log. Original name, I know.

The short version: it is a modified version of JAWS speech history with no
500-line limit. It writes a new file every 24 hours, and it survives JAWS
restarts. There is also a viewer, if you want to read the log with a bit more
structure. No audio is recorded.

A password can reach the log if JAWS speaks it. Pause before typing one.

TO INSTALL

Unzip the folder anywhere and run Install.cmd, then restart JAWS. To remove
it, run Uninstall.cmd. The installer only touches your own JAWS settings, and
puts every file back if any step fails. It works with JAWS 2027. For another
JAWS version, run Install.cmd with -Version, such as Install.cmd -Version 2026.

EVERY DAY

Logging runs whenever JAWS runs, unless paused. What JAWS reads on the lock
screen, the sign-in screen and administrator prompts isn't logged. The logs are plain text files
in %LOCALAPPDATA%\JAWS Speech Log, one file per day.

Press Insert+Space, then Alt+H to pause or resume. A pause lasts through a
JAWS restart. Press Insert+Space, then Alt+Shift+H to open today's log.

JAWS SPEECH LOG CONTROL

Press Insert+Space, then Ctrl+Shift+H. This opens a page with everything for
the logs in one place. Escape closes it.

- Pause logging, or Start logging: one button, which shows whichever applies.
- A link for each day's log, newest first. Enter opens it in Notepad.
- A check box after each link, to select that log.
- Delete selected logs: asks first. Deleted logs can't be recovered. If you
  delete today's log, a new one starts with the next thing JAWS says, unless
  logging is paused.

TO READ THE LOGS

Open the logs in any text editor, or use the dedicated log viewer included in
the zip file. The viewer runs on any Windows 10 or 11 PC, with nothing extra
to install, and opens today's log on its own.

The Apps list holds All speech plus each program that spoke, with entry
counts. Pick one to see only its lines, and press Enter on one to jump to its
speech. The Speech list holds one row per line: the speech, then the program,
then the time. The View menu sorts the Apps list alphabetically or by message
count. Tab moves between the lists, Ctrl+O opens another day's file, and F5
reloads.

WHAT IS IN THIS FOLDER

Install.cmd and Uninstall.cmd install or remove the scripts. Install.ps1 does
the work. SpeechLog.jss and SpeechLog.jsd are the JAWS scripts. SpeechLogViewer.exe
is the viewer.
