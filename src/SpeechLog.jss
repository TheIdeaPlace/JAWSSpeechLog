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
	SpeechLog_Unicode = -1,
	SpeechLog_ControlTitle = "JAWS Speech Log Control",
	SpeechLog_QuestionTitle = "Delete Logs"

globals
	int SpeechLog_Timer,
	int SpeechLog_Loaded,
	int SpeechLog_PauseChecked,
	int SpeechLog_Paused,
	int SpeechLog_Failures,
	string SpeechLog_Previous,
	string SpeechLog_Pending,
	string SpeechLog_LastStamp,
	string SpeechLog_LastApp,
	string SpeechLog_PageDays,
	string SpeechLog_PageMarks,
	int SpeechLog_PageCount,
	int SpeechLog_PageNumber,
	int SpeechLog_PageNextPart,
	int SpeechLog_PageStale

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
; Only when the page is in front, because building it brings it to the front, over what the user is doing.
if SpeechLog_PageStale && !IsSecureDesktop()
&& GetWindowName(GetForegroundWindow()) == SpeechLog_ControlTitle && !SpeechLogControlIsAsking() then
	SpeechLogControlShow("", true)
endIf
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

; Both of these can be asked for by a page that is out of date. Pausing again must not save what was said while
; paused, and starting again must not skip anything.
void function SpeechLogStart()
var object fso
if !SpeechLog_Paused then
	SayMessage(ot_status, "Speech log on")
	return
endIf
fso = SpeechLogGetFileSystem()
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
endFunction

void function SpeechLogPause()
var object fso, object file
if SpeechLog_Paused then
	SayMessage(ot_status, "Speech log paused")
	return
endIf
SpeechLogCollect()
SpeechLog_Paused = true
SpeechLogFlush()
fso = SpeechLogGetFileSystem()
file = fso.CreateTextFile(SpeechLogGetPausedFile(), true)
file.Close()
if fso.FileExists(SpeechLogGetPausedFile()) then
	SayMessage(ot_status, "Speech log paused")
else
	SayMessage(ot_status, "Speech log paused until JAWS restarts")
endIf
endFunction

script ToggleSpeechLog()
if SpeechLogKeysBlocked() then
	return
endIf
SpeechLogCheckPause()
if SpeechLog_Paused then
	SpeechLogStart()
else
	SpeechLogPause()
endIf
; An open page has to say the same. SpeechLogPoll sees to it.
SpeechLog_PageStale = true
endScript

; Started directly: through File Explorer it does not come to the front.
void function SpeechLogOpenFile(string path)
Run("notepad.exe \"" + path + "\"")
endFunction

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
	SpeechLogOpenFile(SpeechLogGetFile())
else
	SayMessage(ot_status, "No speech log for today")
endIf
endScript

; JAWS Speech Log Control: a page in JAWS's Results Viewer, the window Speech History uses. The viewer shows
; HTML, so the page has a real button, check boxes and links. They call the SpeechLogControl functions here
; through the kind of link JAWS makes for text added with a function.

; A log's day, such as 2026-12-25, or nothing when the file isn't a log.
string function SpeechLogDayFromName(string name)
if !StringLength(StringRegexMatch(name, "^[0-9]{4}-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])[.]txt$")) then
	return ""
endIf
return StringLeft(name, 10)
endFunction

string function SpeechLogDayFile(string day)
if !StringLength(SpeechLogDayFromName(day + ".txt")) then
	return ""
endIf
return SpeechLogGetFolder() + "\\" + day + ".txt"
endFunction

string function SpeechLogDayLabel(string day)
var string label
label = SysGetDate("MMMM d, yyyy", StringToInt(SubString(day, 6, 2)), StringToInt(SubString(day, 9, 2)), StringToInt(StringLeft(day, 4)))
if !StringLength(label) then
	return day
endIf
return label
endFunction

string function SpeechLogSizeLabel(int size)
var int tenths
if size < 1048576 then
	return IntToString((size + 1023) / 1024) + " KB"
endIf
tenths = size / 104858
return IntToString(tenths / 10) + "." + IntToString(tenths % 10) + " MB"
endFunction

; One row for each log. Its check box holds its place in SpeechLog_PageDays.
string function SpeechLogControlRows()
var object fso, object files, object file, string day, string label, string rows
SpeechLog_PageDays = ""
SpeechLog_PageCount = 0
fso = SpeechLogGetFileSystem()
files = fso.GetFolder(SpeechLogGetFolder()).Files
forEach file in files
	day = SpeechLogDayFromName(file.Name)
	if StringLength(day) then
		label = SpeechLogDayLabel(day)
		SpeechLog_PageDays = SpeechLog_PageDays + day + ","
		SpeechLog_PageCount = SpeechLog_PageCount + 1
		rows = rows + "<li id='" + day + "'><a>" + label + ", " + SpeechLogSizeLabel(file.Size) + "</a> "
			+ "<input type='checkbox' id='c" + day + "' value='" + IntToString(SpeechLog_PageCount) + "'><label for='c" + day + "'>Select " + label + "</label></li>"
	endIf
endForEach
return rows
endFunction

; Builds the page. The link comes first because the viewer drops HTML that comes before any other text. The page
; takes the start of its own links from it and removes it. JAWS reads from the top again each time the page changes,
; so the Pause and Start button changes its own text instead. Without a title, JAWS can read out the viewer's own
; address for the page, which holds the whole page as code. The reload and back keys are turned off: they bring back
; an older page, or a Windows prompt about an app for the page's address.
; result is what the last delete did. It's on the page too, in case reading the page cuts the message off.
; keep is true when the logs that were checked should stay checked. The page keeps them in window.name.
void function SpeechLogControlShow(string result, int keep)
var string status
SpeechLog_PageStale = false
if !SpeechLogGetFileSystem() then
	SayMessage(ot_error, "The speech log can't be opened right now")
	return
endIf
SpeechLog_PageNumber = SpeechLog_PageNumber + 1
SpeechLog_PageNextPart = -1
status = "Logging is on."
if !SpeechLogHistoryIsOn() then
	status = "Logging needs Speech History, which is off in JAWS settings."
elif SpeechLog_Failures >= SpeechLog_FailuresBeforeWarning then
	status = "Logging is on, but nothing can be saved right now."
endIf
UserBufferClearResultsViewer()
UpdateResultsViewerTitle(SpeechLog_ControlTitle)
UserBufferAddTextResultsViewer("Open", "SpeechLogControlOpen(\"\")", "Open")
UserBufferAddTextResultsViewer("<h1 id='slTitle'>" + SpeechLog_ControlTitle + "</h1><p id='slResult'>" + result + "</p><p id='slStatus'></p>"
	+ "<button type='button' id='slSwitch'></button><h2>Logs</h2><p id='slNone' hidden>No logs.</p>"
	+ "<ul id='slLogs'>" + SpeechLogControlRows() + "</ul><button type='button' id='slDelete'>Delete selected logs</button>"
	+ "<script>(function(){document.title='" + SpeechLog_ControlTitle + "';"
	+ "var get=function(id){return document.getElementById(id)},title=get('slTitle'),list=get('slLogs'),paused=" + IntToString(SpeechLog_Paused) + ",ready=0;"
	+ "var busy=function(ms){var now=Date.now();if(now<ready)return true;ready=now+ms;return false};if(!get('slResult').textContent)get('slResult').remove();"
	+ "var start=document.querySelector('a[href*=SpeechLogControlOpen]').getAttribute('href').split('SpeechLogControlOpen')[0];"
	+ "while(title.previousSibling)title.previousSibling.remove();"
	+ "var link=function(name,text){return start+name+'(\"'+text+'\")'};"
	+ "var state=function(){get('slStatus').textContent=paused?'Logging is paused.':'" + status + "';get('slSwitch').textContent=paused?'Start logging':'Pause logging'};"
	+ "[].slice.call(list.children).sort(function(a,b){return a.id<b.id?1:-1}).forEach(function(row){list.appendChild(row);row.querySelector('a').href=link('SpeechLogControlOpen',row.id)});"
	+ "if(!list.children.length){list.hidden=get('slDelete').hidden=true;get('slNone').hidden=false}"
	+ "get('slSwitch').onclick=function(){if(busy(700))return;location.href=link('SpeechLogControlSwitch',paused?'start':'pause');setTimeout(function(){paused=!paused;state()},300)};"
	+ "get('slDelete').onclick=function(){if(busy(700+list.children.length*2))return;var marks=[].slice.call(list.querySelectorAll('input')).map(function(){return 'n'});"
	+ "[].slice.call(list.querySelectorAll('input:checked')).forEach(function(box){marks[box.value-1]='y'});"
	+ "var parts=marks.join('').match(/.{1,180}/g),picked=list.querySelectorAll('input:checked').length;"
	+ "parts.forEach(function(part,place){setTimeout(function(){location.href=start+'SpeechLogControlDelete(\"'+part+'\",'+place+','+parts.length+','+picked+'," + IntToString(SpeechLog_PageNumber) + ")'},place*300)})};"
	+ "document.addEventListener('keydown',function(e){if(e.key=='F5'||e.key.indexOf('Browser')==0||(e.ctrlKey&&e.key.toLowerCase()=='r')||(e.altKey&&(e.key=='ArrowLeft'||e.key=='ArrowRight')))e.preventDefault()});"
	+ "var saved=" + IntToString(keep) + "&&window.name.indexOf('SpeechLog:')==0?window.name.substring(10).split(','):[];"
	+ "var save=function(){window.name='SpeechLog:'+[].slice.call(list.querySelectorAll('input:checked')).map(function(box){return box.id.substring(1)}).join(',')};"
	+ "saved.forEach(function(day){var box=get('c'+day);if(box)box.checked=true});save();list.addEventListener('change',save);"
	+ "state()})()</script>")
endFunction

int function SpeechLogControlIsAsking()
return FindTopLevelWindow("", SpeechLog_QuestionTitle) != 0
endFunction

script SpeechLogControl()
if SpeechLogKeysBlocked() then
	return
endIf
; Showing the page now would cover the question.
if SpeechLogControlIsAsking() then
	SayMessage(ot_error, "Answer the question about deleting logs first")
	return
endIf
SpeechLogCheckPause()
; The page is about to be built, so SpeechLogPoll needn't.
SpeechLog_PageStale = false
SpeechLogPoll()
SpeechLogControlShow("", false)
endScript

void function SpeechLogControlSwitch(string want)
if SpeechLogKeysBlocked() then
	return
endIf
SpeechLogCheckPause()
if want == "start" then
	SpeechLogStart()
else
	SpeechLogPause()
endIf
endFunction

void function SpeechLogControlOpen(string day)
var object fso, string path
if SpeechLogControlIsAsking() || SpeechLogKeysBlocked() then
	return
endIf
SpeechLogPoll()
fso = SpeechLogGetFileSystem()
if !fso || !fso.FolderExists(SpeechLogGetFolder()) then
	SayMessage(ot_error, "The speech log can't be opened right now")
	return
endIf
path = SpeechLogDayFile(day)
if StringLength(path) && fso.FileExists(path) then
	SpeechLogOpenFile(path)
else
	; Built again without that log, which also keeps the page in front.
	SpeechLogControlShow("That log is no longer there.", true)
	SayMessage(ot_error, "That log is no longer there")
endIf
endFunction

string function SpeechLogCountLabel(int count)
if count == 1 then
	return "1 log"
endIf
return IntToString(count) + " logs"
endFunction

; The day at a place in the page's list, or nothing when it isn't selected.
string function SpeechLogSelectedDay(string marks, int place)
var string day
if SubString(marks, place, 1) != "y" then
	return ""
endIf
day = StringSegment(SpeechLog_PageDays, ",", place)
if !StringLength(SpeechLogDayFile(day)) then
	return ""
endIf
return day
endFunction

; Up to five days by name, so the question says exactly what will go.
string function SpeechLogDayNames(string days, int count)
var string names, int i
if count > 5 then
	return ""
endIf
for i = 1 to count
	if i > 1 then
		names = names + "; "
	endIf
	names = names + SpeechLogDayLabel(StringSegment(days, ",", i))
endFor
return names
endFunction

; The page sends one letter for each log, y when it's selected, because JAWS turns a text of digits into a number.
; They come in parts, because JAWS ignores a call from a page that is longer than about 250 characters. A place in
; the letters stands for a log, so nothing is deleted unless every part came, in order, from the newest page, and
; as many logs are selected as the page counted.
; Deletes for good. A log can hold a password that JAWS spoke, so it doesn't go to the Recycle Bin.
void function SpeechLogControlDelete(string part, int place, int parts, int selected, int page)
var object fso, string marks, string day, string days, string kept, string question, string result, int count, int i, int deleted, int keptCount, int whole
if SpeechLogControlIsAsking() || SpeechLogKeysBlocked() then
	return
endIf
if page != SpeechLog_PageNumber then
	if place + 1 == parts then
		SayMessage(ot_error, "That page was out of date, so nothing was deleted")
		SpeechLogControlShow("That page was out of date, so nothing was deleted.", false)
	endIf
	return
endIf
if place == 0 then
	SpeechLog_PageMarks = ""
	SpeechLog_PageNextPart = 0
endIf
if place == SpeechLog_PageNextPart then
	SpeechLog_PageMarks = SpeechLog_PageMarks + part
	SpeechLog_PageNextPart = place + 1
else
	SpeechLog_PageNextPart = -1
endIf
if place + 1 < parts then
	return
endIf
marks = SpeechLog_PageMarks
whole = SpeechLog_PageNextPart == parts && StringLength(marks) == SpeechLog_PageCount
SpeechLog_PageMarks = ""
SpeechLog_PageNextPart = -1
for i = 1 to StringLength(marks)
	day = SpeechLogSelectedDay(marks, i)
	if StringLength(day) then
		count = count + 1
		days = days + day + ","
	endIf
endFor
if !whole || count != selected then
	SayMessage(ot_error, "JAWS didn't get the whole selection, so nothing was deleted. Try again.")
	return
endIf
if !selected then
	SayMessage(ot_error, "No logs selected")
	return
endIf
if count == 1 then
	question = "Delete the log for " + SpeechLogDayNames(days, 1) + "? It can't be recovered."
elif count <= 5 then
	question = "Delete " + SpeechLogCountLabel(count) + "? They can't be recovered.\n" + SpeechLogDayNames(days, count)
else
	question = "Delete " + SpeechLogCountLabel(count) + "? They can't be recovered."
endIf
if ExMessageBox(question, SpeechLog_QuestionTitle, MB_OKCANCEL|MB_ICONWARNING|MB_DEFBUTTON2) != IDOK then
	return
endIf
; Windows can have been locked meanwhile. Without files to look at, every log would seem to be gone.
; When Windows was locked while the question was open, JAWS empties its history as soon as this function ends, so
; whatever is said from here on is read from the history first.
if SpeechLogKeysBlocked() then
	SpeechLogPoll()
	return
endIf
; The page is built again below, so SpeechLogPoll needn't.
SpeechLog_PageStale = false
SpeechLogPoll()
fso = SpeechLogGetFileSystem()
if !fso || !fso.FolderExists(SpeechLogGetFolder()) then
	SayMessage(ot_error, "The logs can't be deleted right now")
	SpeechLogPoll()
	return
endIf
for i = 1 to count
	day = StringSegment(days, ",", i)
	if fso.FileExists(SpeechLogDayFile(day)) then
		fso.DeleteFile(SpeechLogDayFile(day))
		if fso.FileExists(SpeechLogDayFile(day)) then
			keptCount = keptCount + 1
			kept = kept + day + ","
		else
			deleted = deleted + 1
			if SpeechLogDayFile(day) == SpeechLogGetFile() then
				; Speech that couldn't be saved yet goes too. The next log starts with the time and program.
				SpeechLog_Pending = ""
				SpeechLog_LastStamp = ""
			endIf
		endIf
	endIf
endFor
result = SpeechLogCountLabel(deleted) + " deleted"
if keptCount then
	result = result + ". " + SpeechLogCountLabel(keptCount) + " couldn't be deleted"
	question = SpeechLogDayNames(kept, keptCount)
	if StringLength(question) then
		result = result + ": " + question
	endIf
	; A message box, so it can't be missed: the user has to know that a log is still there.
	ExMessageBox(result + ".", SpeechLog_QuestionTitle, MB_OK|MB_ICONWARNING)
	SpeechLogControlShow(result + ".", false)
	return
endIf
SpeechLogControlShow(result + ".", false)
SayMessage(ot_status, result)
SpeechLogPoll()
endFunction
