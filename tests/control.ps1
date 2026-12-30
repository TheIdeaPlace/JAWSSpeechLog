# IN the VM, elevated, -STA, JAWS running: JAWS Speech Log Control, with real keys. The keys have to be sent
# elevated, or JAWS doesn't act on them in its own Results Viewer. Clears the VM's log folder, so never run it on a PC in use.
param([ValidateSet('main','delete','edge','safety','many','guard','lock','read','result')][string]$Part='main', [switch]$Busy, [int]$Rounds=4)
Add-Type @'
using System; using System.Text; using System.Runtime.InteropServices;
public static class K {
 [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte sc, uint f, UIntPtr x);
 [DllImport("user32.dll")] public static extern uint MapVirtualKey(uint c, uint t);
 [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
 [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
 public static string Front(){ var b=new StringBuilder(300); var h=GetForegroundWindow(); GetWindowText(h,b,300); if(b.Length>0) return b.ToString();
  uint p; GetWindowThreadProcessId(h,out p); GetClassName(h,b,300); string n="none"; try{n=System.Diagnostics.Process.GetProcessById((int)p).ProcessName;}catch{} return "untitled "+b+" of "+n; }
}
'@
$vk=@{Tab=9;Enter=13;Shift=16;Ctrl=17;Alt=18;Esc=27;Space=32;End=35;Home=36;Left=37;Up=38;Right=39;Down=40;F5=116;R=82;Insert=45;F4=115}
$ext='Down','Up','Home','End','Left','Right','Insert'
function Code($n){ if($vk.ContainsKey($n)){$vk[$n]}else{[int][char]$n.ToUpper()} }
function Key($n,[int]$up){ $c=Code $n; [K]::keybd_event($c,[byte][K]::MapVirtualKey($c,0),[uint32](($up*2) -bor [int]($ext -contains $n)),[UIntPtr]::Zero) }
$dir="$env:LOCALAPPDATA\JAWS Speech Log"; $log="$dir\{0:yyyy-MM-dd}.txt" -f (Get-Date)
function Raw { if(Test-Path $log){$fs=[IO.File]::Open($log,'Open','Read','ReadWrite,Delete');$r=New-Object IO.StreamReader $fs,([Text.Encoding]::Unicode);$r.ReadToEnd();$r.Dispose()}else{''} }
# Presses a key and returns what the log gained.
function Press($combo,[int]$ms=1300){ $n=(Raw).Length; $p=$combo -split '\+'; foreach($k in $p){Key $k 0; Start-Sleep -Milliseconds 40}; [array]::Reverse($p); foreach($k in $p){Key $k 1; Start-Sleep -Milliseconds 20}
 Start-Sleep -Milliseconds $ms; $t=Raw; if($t.Length -lt $n){$n=0}; $script:said=(($t.Substring($n) -split "`r`n" | Where-Object {$_ -and $_ -notlike '=== *'}) -join ' | ') -replace '\s+',' '; if($said -match 'data:text|about:blank|jaws:'){$script:leaks++; $script:said=$said -replace 'data:text\S+','data:text...'}; Write-Output "    $combo -> $said  [$([K]::Front())]" }
$script:leaks=0; $script:bad=0; $script:good=0
function Check($what,$ok){ if($ok){$script:good++; "PASS $what"}else{$script:bad++; "FAIL $what"} }
# Opens the page, and says how long JAWS took to read its top for the last time. Keys pressed before that go back to the top.
function Open { Press 'Insert+Space' 700; $n=(Raw).Length; Press 'Ctrl+Shift+H' 0; $t=Get-Date; $last=0; $len=$n
 while(((Get-Date)-$t).TotalMilliseconds -lt $(if($Busy){45000}else{6000})){ $l=(Raw).Length; if($l -ne $len){$len=$l; $last=[int]((Get-Date)-$t).TotalMilliseconds}; if($last -and ((Get-Date)-$t).TotalMilliseconds -gt $last+$(if($Busy){9000}else{2500})){break}; Start-Sleep -Milliseconds 100 }
 $script:said=(((Raw).Substring([Math]::Min($n,(Raw).Length)) -split "`r`n" | Where-Object {$_ -and $_ -notlike '=== *'}) -join ' | ') -replace '\s+',' '; "    opened, last speech after $last ms: $said" }
function To($letter,$text){ foreach($i in 1..12){ Press $letter 900; if($said -match $text){return} }; "STOPPED: $letter never reached '$text'"; $load | Stop-Process -Force; "$Part`: $good passed, $($bad+1) failed"; exit 1 }
# -Busy keeps every processor working, since the page changes its text by time and JAWS speaks while it loads.
$load=@(); function Busy { if($Busy){ $script:load=@(1..([Environment]::ProcessorCount*2)|ForEach-Object{ Start-Process powershell -ArgumentList '-NoProfile -Command while(1){}' -WindowStyle Hidden -PassThru }) } }
# The spoken result. The page's own copy ends with a period.
$result='(^|\| ?)1 log deleted ?(\||$)'
# The Pause or Start button by position, since nothing can be read from the log while it's paused.
function ToSwitch { Press 'Ctrl+Home' 900; Press 'B' 900 }
function Fake($day,[int]$chars=200){ [IO.File]::WriteAllText("$dir\$day.txt",('x'*$chars),[Text.Encoding]::Unicode) }
$title='JAWS Speech Log Control'; $j=New-Object -ComObject FreedomSci.JawsApi
Get-Process notepad -ErrorAction SilentlyContinue | Stop-Process -Force
# A stopped run can leave logging paused. JAWS has to be told before the file goes, or it stays paused.
if(Test-Path "$dir\paused"){ $null=$j.RunScript('ToggleSpeechLog'); Start-Sleep 2; Remove-Item "$dir\paused" -ErrorAction SilentlyContinue }
Get-ChildItem $dir -ErrorAction SilentlyContinue | Where-Object { $_.FullName -ne $log } | Remove-Item -Force
# JAWS takes a while to start. Until it says its own lines and keeps quiet, keys are lost.
$n=-1; $run=Get-Random -Maximum 999999; foreach($i in 1..40){ $null=$j.SayString("ready $run $i",$false); Start-Sleep 1; if((Raw) -match "ready $run $i\b"){$n=$i;break} }; if($n -lt 0){'JAWS is not logging'; exit 1}
(New-Object -ComObject Shell.Application).MinimizeAll(); Start-Sleep 2
if($Part -eq 'main'){
 Fake '2026-12-24' 45000; Fake '2026-12-25' 900000; Fake '2026-12-26'; Set-Content "$dir\notes.txt" 'mine'; Fake '2026-13-40'
 Open; Check 'the key opens the page' ([K]::Front() -eq $title); Check 'the page announces itself' ($said -match $title)
 Press 'Ctrl+Home'; Press 'Down'; Check 'the heading follows the page title' ($said -match 'heading level 1'); Press 'Down'; Check 'status reads on' ($said -match 'Logging is on')
 Press 'B'; Check 'pause is a button' ($said -match 'Pause logging Button')
 Press 'Enter' 2000; Check 'pause runs' ((Test-Path "$dir\paused"))
 Start-Sleep 1; $n=(Raw).Length; $null=$j.SayString('said while paused',$false); Start-Sleep 1; Check 'nothing is logged while paused' ((Raw).Length -eq $n)
 Press 'Enter' 2000; Check 'the same button starts logging again' (-not (Test-Path "$dir\paused")); Check 'start is spoken' ($said -match 'Speech log on')
 Press 'Up'; Check 'status went back to on' ($said -match 'Logging is on')
 Press 'Down'; Check 'focus stayed by the button' ($said -match 'Pause logging')
 Press 'Tab'; Check 'today is the first link' ($said -match ((Get-Date).ToString('MMMM d, yyyy')))
 Press 'Tab'; Check 'its check box is next' ($said -match 'Select .* check box not checked')
 Press 'Tab'; Check 'newest first, with size' ($said -match 'December 26, 2026, 1 KB Link')
 Press 'Tab'; Press 'Space'; Check 'the check box checks' ($said -match 'checked' -and $said -notmatch 'not checked$')
 Press 'Tab'; Check 'large size in MB' ($said -match 'December 25, 2026, 1\.7 MB Link')
 Press 'Tab'; Press 'Tab'; Check 'smaller size in KB' ($said -match 'December 24, 2026, 88 KB Link')
 Press 'Enter' 4000; Check 'the link opens that log in front' ([K]::Front() -match '^2026-12-24.*Notepad')
 Press 'Alt+F4' 2500; Check 'closing it returns to the page' ([K]::Front() -eq $title)
 Press 'Tab'; Press 'Tab'; Check 'other files are not listed; Delete comes last' ($said -match 'Delete selected logs Button')
 Press 'Esc' 2000; Check 'Escape closes the page' ([K]::Front() -ne $title)
}
if($Part -eq 'delete'){
 Fake '2026-12-24'; Fake '2026-12-25'; Fake '2026-12-26'
 Open; To 'B' 'Delete selected'; Press 'Enter' 1500; Check 'nothing selected is said, with no question' ($said -match 'No logs selected' -and $said -notmatch 'recovered')
 To 'X' 'December 25'; Press 'Space'; To 'B' 'Delete selected'
 Press 'Enter' 2500; Check 'asks about the one log' ($said -match 'Delete the log for December 25, 2026\? It can.t be recovered'); Check 'Cancel is the default' ($said -match 'Cancel Button')
 Press 'Enter' 2000; Check 'Cancel keeps it' (Test-Path "$dir\2026-12-25.txt"); Check 'back on the page' ([K]::Front() -eq $title)
 Check 'the question has its own title' ($said -notmatch 'data:')
 Press 'Enter' 2500; Press 'Esc' 1500; Check 'Escape keeps it and the page' ((Test-Path "$dir\2026-12-25.txt") -and [K]::Front() -eq $title)
 Press 'Enter' 2500; Press 'Tab' 700; Press 'Enter' 3500; Check 'OK deletes it' (-not (Test-Path "$dir\2026-12-25.txt")); Check 'only that one' ((Test-Path "$dir\2026-12-24.txt") -and (Test-Path "$dir\2026-12-26.txt")); Check 'result is said' ($said -match $result)
 Check 'the page is read again from the top' ($said -match '1 log deleted.*JAWS Speech Log Control')
 foreach($i in 1..5){Press 'Tab' 900}; Press 'Tab' 900; Check 'the deleted row is gone' ($said -match 'December 24')
 To 'X' 'December 26'; Press 'Space'; To 'X' 'December 24'; Press 'Space'
 $hold=[IO.File]::Open("$dir\2026-12-24.txt",'Open','Read','None')
 To 'B' 'Delete selected'; Press 'Enter' 2500; Check 'asks about two' ($said -match 'Delete 2 logs\? They can.t be recovered'); Check 'and names them' ($said -match 'December 26, 2026; December 24, 2026|December 24, 2026; December 26, 2026'); Press 'Tab' 700; Press 'Enter' 2500
 Check 'a locked log is named in a message box' ([K]::Front() -eq 'Delete Logs' -and $said -match '1 log deleted\. 1 log couldn.t be deleted: December 24, 2026'); Press 'Enter' 3500; $hold.Dispose(); Press 'Ctrl+Home'; Press 'Down'; Press 'Down'; Check 'and on the page' ($said -match 'couldn.t be deleted: December 24'); Check 'the locked one is kept' (Test-Path "$dir\2026-12-24.txt")
 Press 'Esc' 1500
}
if($Part -eq 'edge'){
 # Today's log, while it's being written.
 $null=$j.SayString('secret words',$false); Start-Sleep 1; Check 'said words are in the log' ((Raw) -match 'secret words')
 Open; To 'X' 'Select'; Press 'Space'; To 'B' 'Delete selected'; Press 'Enter' 2500; Press 'Tab' 700; Press 'Enter' 4000
 Check 'deleted words are gone' ((Raw) -notmatch 'secret words'); Check 'logging goes on in a new file with a stamp' ((Raw).TrimStart([char]0xFEFF) -match '^=== \d\d:\d\d ')
 # Paused with the other key while the page is open, then closed and opened.
 Press 'Insert+Space' 700; Press 'Alt+H' 2000; Check 'other key pauses' (Test-Path "$dir\paused")
 Press 'Insert+Space' 700; Press 'Alt+H' 2000; Check 'other key starts' (-not (Test-Path "$dir\paused"))
 Press 'B'; Check 'the page kept up' ($said -match 'Pause logging')
 Open; Check 'the key works with the page open' ([K]::Front() -eq $title)
 Press 'Esc' 2000
 # A year of logs, all selected.
 1..400 | ForEach-Object { Fake ((Get-Date '2025-11-01').AddDays($_).ToString('yyyy-MM-dd')) 50 }
 $t=Get-Date; $null=$j.RunScript('SpeechLogControl'); while([K]::Front() -ne $title -and ((Get-Date)-$t).TotalSeconds -lt 15){Start-Sleep -Milliseconds 100}; "    400 logs: in front after $([int]((Get-Date)-$t).TotalMilliseconds) ms"; Start-Sleep 4
 Press 'Ctrl+End' 2000; Check 'the end of a long page is the Delete button' ($said -match 'Delete selected logs')
 # Every check box, through UI Automation, then a real delete while paused, so no new log appears.
 Add-Type -AssemblyName UIAutomationClient,UIAutomationTypes; $A=[Windows.Automation.AutomationElement]
 $w=$A::RootElement.FindFirst('Children',(New-Object Windows.Automation.PropertyCondition ($A::NameProperty),$title))
 $boxes=$w.FindAll('Descendants',(New-Object Windows.Automation.PropertyCondition ($A::ControlTypeProperty),([Windows.Automation.ControlType]::CheckBox)))
 foreach($b in $boxes){ $b.GetCurrentPattern([Windows.Automation.TogglePattern]::Pattern).Toggle() }; "    $($boxes.Count) check boxes checked"
 $q=0; $last=-1; foreach($i in 1..60){ $l=(Raw).Length; if($l -eq $last){$q++}else{$q=0}; $last=$l; if($q -ge 4){break}; Start-Sleep 1 }; "    JAWS was quiet after $i s"
 Press 'Ctrl+End' 1500; Press 'Enter' 3000; Check 'asks about all of them' ($said -match "Delete $($boxes.Count) logs\?")
 Press 'Insert+Space' 700; Press 'Alt+H' 1500; Check 'paused with the question open' (Test-Path "$dir\paused")
 Check 'the question stays in front' ([K]::Front() -eq 'Delete Logs'); Press 'Insert+Space' 700; Press 'Ctrl+Shift+H' 1500; Check 'the page key leaves the question alone' ([K]::Front() -eq 'Delete Logs')
 Press 'Tab' 700; Press 'Enter' 9000; $left=@(Get-ChildItem $dir -Filter '20*.txt'); Check "all deleted (left: $($left.Count))" ($left.Count -eq 0)
 $names=@($w.FindAll('Descendants',[Windows.Automation.Condition]::TrueCondition)|ForEach-Object{$_.Current.Name}); Check 'the empty page says so and has no Delete button' ($names -contains 'No logs.' -and $names -notcontains 'Delete selected logs' -and $names -contains 'Start logging')
 Press 'B' 700; Press 'Enter' 1500; Check 'starts again from the empty page' (-not (Test-Path "$dir\paused"))
 Press 'Esc' 2000
}
function Text { Add-Type -AssemblyName UIAutomationClient,UIAutomationTypes; $A=[Windows.Automation.AutomationElement]
 $script:win=$A::RootElement.FindFirst('Children',(New-Object Windows.Automation.PropertyCondition ($A::NameProperty),$title)); if($win){@($win.FindAll('Descendants',[Windows.Automation.Condition]::TrueCondition)|ForEach-Object{$_.Current.Name})} }
function Agrees($what){ $p=Test-Path "$dir\paused"; $x=Text; Check "$what (paused: $p)" ($(if($p){$x -contains 'Start logging' -and $x -contains 'Logging is paused.'}else{$x -contains 'Pause logging' -and $x -contains 'Logging is on.'})) }
if($Part -eq 'safety'){
 Fake '2026-12-24'; Fake '2026-12-25'; Fake '2026-12-26'
 # The pause key with another program in front.
 Open; Press 'Tab'; Press 'Tab'; Press 'Tab'; Press 'Tab'; Press 'Enter' 4000; Check 'Notepad is in front' ([K]::Front() -match 'Notepad')
 Press 'Insert+Space' 700; Press 'Alt+H' 2500; Check 'the pause key leaves Notepad in front' ((Test-Path "$dir\paused") -and [K]::Front() -match 'Notepad')
 Press 'Alt+F4' 4000; Check 'back on the page' ([K]::Front() -eq $title); Agrees 'the page caught up'
 # The page's button, pressed on a page that is out of date: F5 brings back what it said when it was built.
 ToSwitch; Press 'Enter' 2000; Check 'the button starts it' (-not (Test-Path "$dir\paused")); Agrees 'started'; Press 'Enter' 2000; Check 'and pauses it' (Test-Path "$dir\paused"); Agrees 'paused'
 Press 'F5' 4000; "    after F5 the button says: $((Text) -match '^(Pause|Start) logging$')"; $null=$j.SayString('hidden words',$false); Start-Sleep 1; ToSwitch; Press 'Enter' 2500; Check 'nothing said while paused is saved' ((Raw) -notmatch 'hidden words')
 "    after F5 and Enter, paused: $(Test-Path "$dir\paused")"
 if(Test-Path "$dir\paused"){ Press 'Insert+Space' 700; Press 'Alt+H' 3500 }; Check 'still nothing after starting again' ((Raw) -notmatch 'hidden words'); Agrees 'after starting'
 # Reload, after the button changed.
 ToSwitch; Press 'Enter' 2000; Press 'Ctrl+R' 4000; Check 'Ctrl+R leaves the page in front' ([K]::Front() -eq $title); Agrees 'after Ctrl+R'; Press 'Enter' 2000; Agrees 'and started again'
 # Fast presses.
 ToSwitch; foreach($n in 2,3,4,5){ foreach($i in 1..$n){Press 'Enter' 60 | Out-Null}; Start-Sleep -Milliseconds 2000; Agrees "$n fast presses" }
 if(Test-Path "$dir\paused"){ Press 'Enter' 2000 }
 # The pause key with the question open, then Cancel.
 To 'X' 'December 25'; Press 'Space'; To 'B' 'Delete selected'; Press 'Enter' 2500; Press 'Insert+Space' 700; Press 'Alt+H' 2000; Press 'Esc' 4000
 Check 'Cancel deletes nothing' (Test-Path "$dir\2026-12-25.txt"); Agrees 'after Cancel'; Press 'Insert+Space' 700; Press 'Alt+H' 4000; Agrees 'started again'
 # Going back to a page from before a delete.
 To 'X' 'December 25'; Check 'it stayed checked through all that' ($said -match 'check box checked'); To 'B' 'Delete selected'; Press 'Enter' 2500; Press 'Tab' 700; Press 'Enter' 4000; Check 'one is deleted' (-not (Test-Path "$dir\2026-12-25.txt"))
 Press 'Alt+Left' 3000; Check 'Alt+Left does nothing' ([K]::Front() -eq $title); Check 'nor does it bring back the old page' ((Text) -notcontains 'Select December 25, 2026')
 Check 'the others are still there' ((Test-Path "$dir\2026-12-24.txt") -and (Test-Path "$dir\2026-12-26.txt"))
 Press 'Esc' 2000; Press 'Insert+Space' 700; Press 'Alt+H' 2500; Check 'the pause key does not reopen a closed page' ([K]::Front() -ne $title); Press 'Insert+Space' 700; Press 'Alt+H' 2000
}
if($Part -eq 'many'){
 1..400 | ForEach-Object { Fake ((Get-Date '2025-11-01').AddDays($_).ToString('yyyy-MM-dd')) 50 }
 $pick='2025-11-05','2026-05-10','2026-12-04'; Open; $null=Text
 foreach($d in $pick){ $n='Select '+([datetime]$d).ToString('MMMM d, yyyy'); $b=$win.FindFirst('Descendants',(New-Object Windows.Automation.PropertyCondition ([Windows.Automation.AutomationElement]::NameProperty),$n)); $b.GetCurrentPattern([Windows.Automation.TogglePattern]::Pattern).Toggle(); Start-Sleep -Milliseconds 400 }
 $was=@(Get-ChildItem $dir -Filter '20*.txt'|ForEach-Object BaseName); Press 'Ctrl+End' 2000; Press 'Enter' 3500; Check 'the question names the three' ($said -match 'November 5, 2025' -and $said -match 'May 10, 2026' -and $said -match 'December 4, 2026')
 Press 'Tab' 700; Press 'Enter' 5000; $now=@(Get-ChildItem $dir -Filter '20*.txt'|ForEach-Object BaseName); $gone=@($was|Where-Object{$now -notcontains $_}|Sort-Object) -join ','; Check "exactly those three are gone ($gone)" ($gone -eq ($pick -join ','))
 Press 'Esc' 2000
}
if($Part -eq 'guard'){
 # The page's functions, called the way a broken or old page would. Needs GuardPage.jss beside this script.
 $set="$env:APPDATA\Freedom Scientific\JAWS\2027\Settings\enu"; Copy-Item "$PSScriptRoot\GuardPage.jss" $set -Force
 $m="$set\myExtensions.jss"; $x=[IO.File]::ReadAllText($m); if($x -notmatch 'GuardPage'){ [IO.File]::WriteAllText($m,$x.Replace('use "SpeechLog.jsb"',"use `"GuardPage.jsb`"`r`nuse `"SpeechLog.jsb`"")) }
 foreach($f in 'GuardPage','myExtensions'){ $p=Start-Process 'C:\Program Files\Freedom Scientific\JAWS\2027\scompile.exe' -ArgumentList "`"$set\$f.jss`"" -PassThru -Wait -WindowStyle Hidden; if($p.ExitCode){"STOPPED: $f did not compile"; exit 1} }
 $null=$j.RunFunction('ReloadAllConfigs'); Start-Sleep 3
 1..400 | ForEach-Object { Fake ((Get-Date '2025-11-01').AddDays($_).ToString('yyyy-MM-dd')) 50 }
 function Logs { @(Get-ChildItem $dir -Filter '20*.txt').Count }
 function TestPage { $null=$j.RunScript('GuardPage'); Start-Sleep 5 }
 $null=$j.RunScript('SpeechLogControl'); Start-Sleep 5; Press 'Insert+Space' 700; Press 'Alt+H' 4000; Check 'paused' (Test-Path "$dir\paused")
 TestPage; $n=(Raw).Length; $null=$j.SayString('hidden words',$false); Start-Sleep 1; Press 'Ctrl+Home' 700; Press 'B' 700; Press 'Enter' 2500
 Check 'the test page is up' ((Text) -contains 'pause again'); Check 'pausing again saves nothing' ((Raw).Length -eq $n)
 Press 'Insert+Space' 700; Press 'Alt+H' 4000; Check 'nor after starting' ((Raw) -notmatch 'hidden words')
 TestPage; Press 'Ctrl+Home' 700
 foreach($w in 'middle missing','first missing','wrong count'){ To 'B' $w; Press 'Enter' 3500; Check "$w is refused" ($said -match 'get the whole selection'); Check '  no question, nothing deleted' ([K]::Front() -eq $title -and (Logs) -eq 401) }
 To 'B' 'good'; Press 'Enter' 3500; Check 'a whole selection asks' ($said -match 'Delete 2 logs'); Press 'Esc' 1500
 To 'B' 'old page'; Press 'Enter' 5000; Check 'an old page is refused' ($said -match 'out of date'); Check '  nothing deleted' ((Logs) -eq 401)
 # The status while nothing can be saved.
 $hold=[IO.File]::Open($log,'Open','Read','None'); $null=$j.SayString('waiting words',$false); Start-Sleep 8; $null=$j.RunScript('SpeechLogControl'); Start-Sleep 5; $x=Text; $hold.Dispose()
 Check 'the page says nothing can be saved' ($x -contains 'Logging is on, but nothing can be saved right now.'); Start-Sleep 7; Check 'and it is saved once it can be' ((Raw) -match 'waiting words')
 Press 'Esc' 1500
}
if($Part -eq 'lock'){
 # Windows locks while the question is open. JAWS empties its history once the delete is done, so the result has to be
 # read from it before that. Run it several times: -Rounds 8.
 $sid=(Get-Process -Id $PID).SessionId; $act=New-ScheduledTaskAction -Execute cmd.exe -Argument "/c tsdiscon $sid & ping -n 3 127.0.0.1 & tscon $sid /dest:console"
 $null=Register-ScheduledTask relog -Action $act -User SYSTEM -RunLevel Highest -Force
 foreach($round in 1..$Rounds){ "  round $round"
 Fake '2026-12-24'; Fake '2026-12-25'; Open; To 'X' 'December 25'; Press 'Space'; To 'B' 'Delete selected'; Press 'Enter' 2500; Check 'asks' ([K]::Front() -eq 'Delete Logs')
 rundll32.exe user32.dll,LockWorkStation; Start-Sleep 8; Check 'Windows is locked' ([bool](Get-Process LogonUI -ErrorAction SilentlyContinue)); Start-ScheduledTask relog; Start-Sleep 12
 Check 'nothing went while locked' ((Test-Path "$dir\2026-12-25.txt") -and (Test-Path "$dir\2026-12-24.txt")); Check 'the question is still in front' ([K]::Front() -eq 'Delete Logs')
 Press 'Tab' 700; Press 'Enter' 4000; Check 'OK deletes that log' (-not (Test-Path "$dir\2026-12-25.txt")); Check 'and only that log' (Test-Path "$dir\2026-12-24.txt"); Check 'the result is said' ($said -match $result)
 Check 'and it is on the page' ((Text) -contains '1 log deleted.')
 Press 'Esc' 1500 }
}
if($Part -eq 'read'){
 # What JAWS reads on the page after a change. Nothing is logged while paused, so this copies JAWS's Speech History.
 Add-Type -AssemblyName System.Windows.Forms
 # Only what comes after a marker that JAWS says first, so an older line can't pass for a new one.
 $script:mark=0; function Heard([string[]]$Keys){ $script:mark++; $null=$j.SayString("marker $mark",$false); Start-Sleep -Milliseconds 700; foreach($k in $Keys){ Press $k 1000 | Out-Null }
  [Windows.Forms.Clipboard]::Clear(); Press 'Insert+Space' 500 | Out-Null; Press 'Ctrl+H' 900 | Out-Null; $b=[Windows.Forms.Clipboard]::GetText(); $at=$b.LastIndexOf("marker $mark"); if($at -lt 0){return 'NO MARKER'}
  (($b.Substring($at) -split "`n")|ForEach-Object{$_.Trim()}|Where-Object{$_}|Select-Object -Skip 1) -join ' | ' }
 function Reads($what,$on){ $s=if($on){'Logging is on'}else{'Logging is paused'}; $no=if($on){'Logging is paused'}else{'Logging is on'}
  $h=Heard 'Up'; "    status: $h"; Check "$what`: status" (($h -split ' \| ' | Where-Object { $_ -match 'Logging is' } | Select-Object -Last 1) -match $s)
  $h=Heard 'Down'; "    button: $h"; Check "$what`: button" (($h -split ' \| ' | Where-Object { $_ -match '(Pause|Start) logging' } | Select-Object -Last 1) -match $(if($on){'Pause logging'}else{'Start logging'})) }
 Fake '2026-12-24'; Fake '2026-12-25'; Fake '2026-12-26'
 Busy
 Open; Press 'B'; foreach($i in 1..$Rounds){ Press 'Enter' 2000; Reads "round $i, paused" $false; Press 'Enter' 2000; Reads "round $i, started" $true }
 Press 'Esc' 1500; Press 'Insert+Space' 700; Press 'Alt+H' 1500; $null=$j.RunScript('SpeechLogControl'); foreach($i in 1..60){ if((Text) -contains 'Start logging'){break}; Start-Sleep 1 }; Start-Sleep $(if($Busy){20}else{4}); Press 'Ctrl+Home' 700; Press 'B' 700; Press 'Enter' 2000; Reads 'opened while paused, started' $true; $load | Stop-Process -Force
 # Check boxes stay checked through the pause key, and not through opening the page again.
 To 'X' 'December 25'; Press 'Space'; Press 'Insert+Space' 700; Press 'Alt+H' 3500; Press 'Insert+Space' 700; Press 'Alt+H' 4500
 To 'X' 'December 25'; Check 'still checked after the pause key, twice' ($said -match 'December 25, 2026 check box checked'); To 'X' 'December 24'; Check 'and only that one' ($said -match 'not checked')
 # A log that went away behind the page. It's the oldest, so the places of the others change.
 Remove-Item "$dir\2026-12-24.txt"; foreach($i in 1..12){ Press 'Shift+Tab' 700; if($said -match 'December 24, 2026, .* Link'){break} }; Press 'Enter' 4500
 Check 'a missing log is said' ($said -match 'no longer there'); Check 'the page stays in front' ([K]::Front() -eq $title); $x=Text; Check 'the log is off the list' ($x -notcontains 'Select December 24, 2026'); Check 'and the page says why' ($x -contains 'That log is no longer there.')
 To 'X' 'December 25'; Check 'the selection is kept' ($said -match 'December 25, 2026 check box checked')
 To 'B' 'Delete selected'; Press 'Enter' 2500; Check 'the question is about that one' ($said -match 'Delete the log for December 25, 2026'); Press 'Tab' 700; Press 'Enter' 4000
 Check 'only that one is deleted' (-not (Test-Path "$dir\2026-12-25.txt") -and (Test-Path "$dir\2026-12-26.txt") -and (Test-Path $log)); Fake '2026-12-25'
 Press 'Esc' 1500; Open; To 'X' 'December 25'; Check 'opening the page again starts with nothing checked' ($said -match 'not checked'); Press 'Esc' 1500
}
if($Part -eq 'result'){
 # The spoken result comes while the page is being built again, so once isn't proof.
 Busy
 foreach($i in 1..$Rounds){ Fake '2026-12-25'; Open; To 'X' 'December 25'; Press 'Space'; To 'B' 'Delete selected'; Press 'Enter' 3000; Press 'Tab' 1000; Press 'Enter' $(if($Busy){9000}else{5000})
  Check "round $i`: deleted" (-not (Test-Path "$dir\2026-12-25.txt")); Check "round $i`: the result is said" ($said -match $result); Check "round $i`: and on the page" ((Text) -contains '1 log deleted.'); Press 'Esc' 1500 }
}
$load | Stop-Process -Force
Check "the viewer's own address is never spoken ($leaks)" ($leaks -eq 0)
"$Part`: $good passed, $bad failed"
