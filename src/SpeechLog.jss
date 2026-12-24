; SpeechLog: keeps everything JAWS says, as text, in one file per day.
; JAWS's Speech History holds 500 entries. This reads it five times a second and appends whatever is
; new to %LOCALAPPDATA%\JAWS Speech Log\yyyy-MM-dd.txt. It never clears the history.

include "hjConst.jsh"
include "hjGlobal.jsh"
include "common.jsm"

const
	SpeechLog_Interval = 2, ; tenths of a second
	SpeechLog_FailuresBeforeWarning = 25, ; about five seconds
	SpeechLog_ForAppending = 8,
	SpeechLog_Unicode = -1

globals
	int SpeechLog_Timer,
	int SpeechLog_Loaded,
	int SpeechLog_PauseChecked,
	int SpeechLog_Paused,
	int SpeechLog_Failures,
	string SpeechLog_Previous,
	string SpeechLog_Pending,
	string SpeechLog_LastStamp,
	string SpeechLog_LastApp

; Local app data, so the log stays on this computer. Documents may be copied to OneDrive.
string function SpeechLogGetFolder()
return GetEnvironmentVariable("LOCALAPPDATA") + "\\JAWS Speech Log"
endFunction

string function SpeechLogGetFile()
return SpeechLogGetFolder() + "\\" + SysGetDate("yyyy-MM-dd") + ".txt"
endFunction

; This file exists while the log is paused, so a pause outlasts a JAWS restart.
string function SpeechLogGetPausedFile()
return SpeechLogGetFolder() + "\\paused"
endFunction

int function SpeechLogHistoryIsOn()
return GetIntOptionUserSetting(Section_Options, hKey_SpeechHistory)
endFunction

; Compares character codes, because == treats some white space characters as equal.
int function SpeechLogIsBreak(string character)
var int value
if !StringLength(character) then
	return false
endIf
value = GetCharacterValue(character)
return value == 13 || value == 10
endFunction

; The history text ends with a null character at times. It isn't speech.
string function SpeechLogReadHistory()
var string text
text = GetSpeechHistory()
while StringLength(text) && GetCharacterValue(StringRight(text, 1)) == 0
	text = StringChopRight(text, 1)
endWhile
return text
endFunction

; Plain text: no markers around control types (characters 29 and 30), and Windows line endings.
string function SpeechLogPlainText(string text)
text = StringReplaceSubstrings(text, MakeCharacterFromValue(29), "")
text = StringReplaceSubstrings(text, MakeCharacterFromValue(30), "")
text = StringReplaceSubstrings(text, "\r\n", "\n")
return StringReplaceSubstrings(text, "\n", "\r\n")
endFunction

object function SpeechLogGetFileSystem()
var object fso, string folder
fso = CreateObjectEx("Scripting.FileSystemObject", false)
folder = SpeechLogGetFolder()
if fso && !fso.FolderExists(folder) then
	fso.CreateFolder(folder)
endIf
return fso
endFunction

; True only when the file grew by all of the text, at two bytes a character, so a full disk or a locked
; file counts as a failure. A new file also starts with a two-byte mark. One character is allowed for the
; null that a string can end with.
int function SpeechLogWrite(string text)
var object fso, object file, string path, int before
fso = SpeechLogGetFileSystem()
if !fso then
	return false
endIf
path = SpeechLogGetFile()
before = 2
if fso.FileExists(path) then
	before = fso.GetFile(path).Size
endIf
file = fso.OpenTextFile(path, SpeechLog_ForAppending, true, SpeechLog_Unicode)
if !file then
	return false
endIf
file.Write(text)
file.Close()
return fso.GetFile(path).Size >= before + ((StringLength(text) - 1) * 2)
endFunction

; True when now carries on from this end of the old copy. added gets what follows it.
int function SpeechLogCarriesOn(string rest, string now, string byRef added)
var int restLength, int nowLength
restLength = StringLength(rest)
nowLength = StringLength(now)
if restLength > nowLength
|| StringCompare(StringLeft(now, restLength), rest, true) != 0 then
	return false
endIf
added = StringRight(now, nowLength - restLength)
return !StringLength(added)
	|| SpeechLogIsBreak(StringRight(rest, 1))
	|| SpeechLogIsBreak(StringLeft(added, 1))
endFunction

; What was added since the last read. The history grows at the end and drops entries from the start, so
; the new text is what follows the longest end of the old copy that starts the new one. That end has to
; begin with the new copy's first line, so only the places where that line appears are compared.
string function SpeechLogNewText(string old, string now, int byRef gap)
var string rest, string firstLine, string added, int cut
gap = false
if !StringLength(old) then
	return now
endIf
if SpeechLogCarriesOn(old, now, added) then
	return added
endIf
rest = old
cut = StringContains(now, "\n")
if cut then
	firstLine = "\n" + StringLeft(now, cut)
	cut = StringContains(rest, firstLine)
	while cut
		rest = StringChopLeft(rest, cut)
		if SpeechLogCarriesOn(rest, now, added) then
			return added
		endIf
		cut = StringContains(rest, firstLine)
	endWhile
endIf
; The old copy's last line may be the only one left, and it has no line end yet.
rest = StringSegment(old, "\n", -1)
if StringLength(rest) && SpeechLogCarriesOn(rest, now, added) then
	return added
endIf
gap = true
return now
endFunction

string function SpeechLogTrimBreaks(string text)
while SpeechLogIsBreak(StringLeft(text, 1))
	text = StringChopLeft(text, 1)
endWhile
return text
endFunction

; The program itself. GetAppFileName often names a Windows component instead.
string function SpeechLogFindAppName()
var string path
path = GetAppFilePath(true)
if !StringLength(path) then
	return GetAppFileName()
endIf
path = StringSegment(path, "\\", -1)
; Store apps share this host program, so their window title says more.
if StringCompare(path, "ApplicationFrameHost.exe") == 0
&& StringLength(GetWindowName(GetForegroundWindow())) then
	return GetWindowName(GetForegroundWindow())
endIf
return path
endFunction

; While a program closes there can be no name. The last one still fits.
string function SpeechLogAppName()
var string name
name = SpeechLogFindAppName()
if StringLength(name) then
	SpeechLog_LastApp = name
endIf
return SpeechLog_LastApp
endFunction

; Moves new speech from the history to the text waiting to be written.
void function SpeechLogCollect()
var string now, string added, string stamp, int gap
now = SpeechLogReadHistory()
if StringCompare(now, SpeechLog_Previous, true) == 0 then
	return
endIf
if !StringLength(now) then
	SpeechLog_Pending = SpeechLog_Pending + "=== Speech History was cleared\r\n"
	SpeechLog_Previous = now
	return
endIf
added = SpeechLogTrimBreaks(SpeechLogNewText(SpeechLog_Previous, now, gap))
SpeechLog_Previous = now
if !StringLength(added) then
	return
endIf
if gap then
	SpeechLog_Pending = SpeechLog_Pending + "=== Speech History was cleared, or lines were missed here\r\n"
endIf
stamp = "=== " + SysGetTime("HH:mm") + " " + SpeechLogAppName()
if stamp != SpeechLog_LastStamp then
	SpeechLog_Pending = SpeechLog_Pending + stamp + "\r\n"
	SpeechLog_LastStamp = stamp
endIf
SpeechLog_Pending = SpeechLog_Pending + added
if !SpeechLogIsBreak(StringRight(added, 1)) then
	SpeechLog_Pending = SpeechLog_Pending + "\r\n"
endIf
endFunction

; Carries on a pause from before JAWS restarted. Scripts can't see files while Windows is locked, so if
; JAWS starts then, this waits. True once it has looked. Nothing is written before that.
int function SpeechLogCheckPause()
var object fso
if SpeechLog_PauseChecked then
	return true
endIf
if IsSecureDesktop() then
	return false
endIf
fso = SpeechLogGetFileSystem()
if !fso then
	return false
endIf
SpeechLog_PauseChecked = true
SpeechLog_Failures = 0
if fso.FileExists(SpeechLogGetPausedFile()) then
	SpeechLog_Paused = true
	SpeechLog_Pending = ""
	SpeechLog_LastStamp = ""
	SayMessage(ot_status, "Speech log paused")
endIf
return true
endFunction

; Writes what is waiting. After a failure it stays waiting, and is tried again.
void function SpeechLogFlush()
var int ready, int saved
; JAWS doesn't let scripts write files while Windows is locked or at an administrator prompt. That isn't a
; failure: the text waits until it's over.
if IsSecureDesktop() then
	return
endIf
ready = SpeechLogCheckPause()
if ready && !StringLength(SpeechLog_Pending) then
	return
endIf
; After the warning, try only every five seconds or so.
if SpeechLog_Failures > SpeechLog_FailuresBeforeWarning
&& SpeechLog_Failures % SpeechLog_FailuresBeforeWarning != 0 then
	SpeechLog_Failures = SpeechLog_Failures + 1
	return
endIf
; The cleaning comes last: joining strings can leave a null character at the end, and it removes that.
if ready then
	saved = SpeechLogWrite(SpeechLogPlainText(SpeechLog_Pending))
endIf
if saved then
	SpeechLog_Pending = ""
	SpeechLog_Failures = 0
	return
endIf
SpeechLog_Failures = SpeechLog_Failures + 1
if SpeechLog_Failures == SpeechLog_FailuresBeforeWarning then
	SayMessage(ot_error, "The speech log can't be saved")
endIf
endFunction

void function SpeechLogSchedule()
if SpeechLog_Timer then
	UnScheduleFunction(SpeechLog_Timer)
endIf
SpeechLog_Timer = ScheduleFunction("SpeechLogPoll", SpeechLog_Interval)
endFunction

void function SpeechLogPoll()
SpeechLogSchedule()
if !SpeechLog_Paused then
	SpeechLogCollect()
endIf
SpeechLogFlush()
endFunction

; Runs when JAWS starts and whenever its scripts are loaded again, so it always restarts the timer.
void function AutoStartEvent()
if !SpeechLog_Loaded then
	SpeechLog_Loaded = true
	; Whatever is in the history already was logged before, or was said while paused.
	SpeechLog_Previous = SpeechLogReadHistory()
	SpeechLogCheckPause()
	if !SpeechLog_Paused && !SpeechLogHistoryIsOn() then
		SayMessage(ot_error, "The speech log needs Speech History, which is off in JAWS settings")
	endIf
endIf
SpeechLogSchedule()
endFunction

; Files can't be reached while Windows is locked or at an administrator prompt, so the keys can't do what they say.
int function SpeechLogKeysBlocked()
if !IsSecureDesktop() then
	return false
endIf
SayMessage(ot_error, "The speech log keys don't work while Windows is locked or at an administrator prompt")
return true
endFunction

script ToggleSpeechLog()
var object fso, object file
if SpeechLogKeysBlocked() then
	return
endIf
SpeechLogCheckPause()
fso = SpeechLogGetFileSystem()
if SpeechLog_Paused then
	if fso.FileExists(SpeechLogGetPausedFile()) then
		fso.DeleteFile(SpeechLogGetPausedFile())
	endIf
	; Skip what was said while paused.
	SpeechLog_Previous = SpeechLogReadHistory()
	SpeechLog_Paused = false
	if SpeechLogHistoryIsOn() then
		SayMessage(ot_status, "Speech log on")
	else
		SayMessage(ot_error, "The speech log needs Speech History, which is off in JAWS settings")
	endIf
else
	SpeechLogCollect()
	SpeechLog_Paused = true
	SpeechLogFlush()
	file = fso.CreateTextFile(SpeechLogGetPausedFile(), true)
	file.Close()
	if fso.FileExists(SpeechLogGetPausedFile()) then
		SayMessage(ot_status, "Speech log paused")
	else
		SayMessage(ot_status, "Speech log paused until JAWS restarts")
	endIf
endIf
endScript

script OpenSpeechLog()
var object fso
if SpeechLogKeysBlocked() then
	return
endIf
SpeechLogPoll()
fso = SpeechLogGetFileSystem()
if !fso then
	SayMessage(ot_error, "The speech log can't be opened right now")
	return
endIf
if fso.FileExists(SpeechLogGetFile()) then
	; Started directly: through File Explorer it does not come to the front.
	Run("notepad.exe \"" + SpeechLogGetFile() + "\"")
else
	SayMessage(ot_status, "No speech log for today")
endIf
endScript
