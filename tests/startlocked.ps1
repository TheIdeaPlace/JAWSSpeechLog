# IN the VM, elevated, -STA, after lock.ps1 (it makes the relog task). Starts JAWS while Windows is locked.
# With -Paused, the log was paused before: that has to hold. Without it, what is said has to be saved.
param([switch]$Paused)
$dir="$env:LOCALAPPDATA\JAWS Speech Log"; $log="$dir\{0:yyyy-MM-dd}.txt" -f (Get-Date); $jfw='C:\Program Files\Freedom Scientific\JAWS\2027\jfw.exe'
function Raw { if(Test-Path $log){$fs=[IO.File]::Open($log,'Open','Read','ReadWrite,Delete');$r=New-Object IO.StreamReader $fs;$r.ReadToEnd();$r.Dispose()}else{''} }
Get-Process jfw -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 3
if($Paused){ $null=New-Item "$dir\paused" -ItemType File -Force } else { Remove-Item "$dir\paused" -ErrorAction SilentlyContinue }
$n=(Raw).Length; $id=Get-Date -Format HHmmss
rundll32.exe user32.dll,LockWorkStation; Start-Sleep 2
Start-Process $jfw; Start-Sleep 35
$j=New-Object -ComObject FreedomSci.JawsApi
$r=@(); foreach($i in 1..40){ $ok=[bool]$j.SayString("start $id locked $i",$false); $r+=$ok; if(@($r|?{$_}).Count -ge 3){break}; Start-Sleep 1 }
if(-not ($r -contains $true)){ 'NOT RUN: speech while locked. JAWS accepted none before Windows was unlocked.' }
"JAWS started while locked: $([bool](Get-Process jfw -ErrorAction SilentlyContinue)), LogonUI running: $([bool](Get-Process LogonUI -ErrorAction SilentlyContinue)), JAWS took the lines: $($r -join ' ')"
Start-ScheduledTask relog; Start-Sleep 9
1..3|%{ $null=$j.SayString("start $id after $_",$false); Start-Sleep -Milliseconds 300 }; Start-Sleep 3
$x=(Raw).Substring($n); $took=@($r|?{$_}).Count; $want=if($Paused){0}else{3}; $wantLocked=if($Paused){0}else{$took}
"start while locked, paused $Paused`: locked lines $([regex]::Matches($x,"start $id locked").Count) (want $wantLocked), after lines $([regex]::Matches($x,"start $id after").Count) (want $want), warnings $([regex]::Matches($x,"speech log can't be saved").Count) (want 0)"
$x
if($Paused){ $null=$j.RunScript('ToggleSpeechLog'); Start-Sleep 3; $null=$j.SayString("start $id resumed",$false); Start-Sleep 2; "resumed and logging (want 1): $([regex]::Matches((Raw),"start $id resumed").Count), paused file left (want False): $(Test-Path "$dir\paused")" }
Remove-Item "$dir\paused" -ErrorAction SilentlyContinue
