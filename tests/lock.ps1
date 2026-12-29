# IN the VM, elevated, JAWS running. Locks (or disconnects) the session, speaks during it, comes back.
param([ValidateSet('lock','disconnect')][string]$How='lock',[int]$Seconds=14,[switch]$FileLocked)
if (-not (Get-Process jfw -ErrorAction SilentlyContinue)) { 'JAWS is not running'; exit 1 }
$sid=(Get-Process -Id $PID).SessionId
$a=New-ScheduledTaskAction -Execute cmd.exe -Argument "/c tsdiscon $sid & ping -n 3 127.0.0.1 & tscon $sid /dest:console"
$null=Register-ScheduledTask relog -Action $a -User SYSTEM -RunLevel Highest -Force
$a=New-ScheduledTaskAction -Execute cmd.exe -Argument "/c tsdiscon $sid"
$null=Register-ScheduledTask discon -Action $a -User SYSTEM -RunLevel Highest -Force
$j=New-Object -ComObject FreedomSci.JawsApi; $dir="$env:LOCALAPPDATA\JAWS Speech Log"; $log="$dir\{0:yyyy-MM-dd}.txt" -f (Get-Date)
function Raw { if(Test-Path $log){$fs=[IO.File]::Open($log,'Open','Read','ReadWrite,Delete');$r=New-Object IO.StreamReader $fs;$r.ReadToEnd();$r.Dispose()}else{''} }
$id=Get-Date -Format HHmmss; $n=(Raw).Length
1..3|%{ $null=$j.SayString("$How $id before $_",$false); Start-Sleep -Milliseconds 200 }; Start-Sleep 1
if($How -eq 'lock'){ rundll32.exe user32.dll,LockWorkStation } else { Start-ScheduledTask discon }
if($FileLocked){ Start-Sleep 1; $hold=[IO.File]::Open($log,'Open','ReadWrite','None') }
if($How -eq 'lock'){ Start-Sleep 1; $null=$j.RunScript('ToggleSpeechLog'); $null=$j.RunScript('SpeechLogControl'); Start-Sleep 1; "control page opened while locked (want False): $([bool](Get-Process ResultsViewer -ErrorAction SilentlyContinue))"; "paused by the key while locked (want False): $(Test-Path "$dir\paused")" }
$t=Get-Date; $k=0; while(((Get-Date)-$t).TotalSeconds -lt $Seconds){ $k++; $null=$j.SayString("$How $id during $k",$false); Start-Sleep 1 }
"spoken during: $k; LogonUI running: $([bool](Get-Process LogonUI -ErrorAction SilentlyContinue)); log length grew during: $(if(-not $FileLocked){(Raw).Length-$n})"
Start-ScheduledTask relog; Start-Sleep 9
if($FileLocked){ $null=$j.SayString("$How $id file still locked",$false); Start-Sleep 7; $hold.Dispose(); Start-Sleep 7 }
1..3|%{ $null=$j.SayString("$How $id after $_",$false); Start-Sleep -Milliseconds 200 }; Start-Sleep 7
$x=(Raw).Substring($n); $x
"SUMMARY before $([regex]::Matches($x,"$How $id before").Count)/3 during $([regex]::Matches($x,"$How $id during").Count)/$k after $([regex]::Matches($x,"$How $id after").Count)/3 warnings $([regex]::Matches($x,"speech log can't be saved").Count) (want $([int][bool]$FileLocked)), key refusals $([regex]::Matches($x,"keys don't work while").Count)"
