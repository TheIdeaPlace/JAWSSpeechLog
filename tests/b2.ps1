# IN the VM, -STA, JAWS running with build 2. -Part 1: logging, reloads, locked file, long lines, ends paused.
# Restart JAWS, then -Part 2: still paused, then resumes.
param([int]$Part = 1)
if (-not (Get-Process jfw -ErrorAction SilentlyContinue)) { 'JAWS is not running'; exit 1 }
Add-Type -AssemblyName System.Windows.Forms
$dir="$env:LOCALAPPDATA\JAWS Speech Log"; $log="$dir\{0:yyyy-MM-dd}.txt" -f (Get-Date); $j=New-Object -ComObject FreedomSci.JawsApi
function Raw { if(Test-Path $log){$fs=[IO.File]::Open($log,'Open','Read','ReadWrite,Delete');$r=New-Object IO.StreamReader $fs;$r.ReadToEnd();$r.Dispose()}else{''} }
function Speech { @(((Raw) -split "`r?`n")|?{$_ -and $_ -notlike '=== *'}|%{$_.TrimEnd()}) }
function Say($s){ $null=$j.SayString($s,$false) }
function Count($s){ @(Speech|?{$_ -ceq $s}).Count }
function Script($s,$w=2){ $null=$j.RunScript($s); Start-Sleep $w }
if($Part -eq 2){
  Say 'SECRET after restart'; Start-Sleep 2; "still paused after a JAWS restart (want 0): $(Count 'SECRET after restart')"
  Script 'ToggleSpeechLog'; Say 'resumed after restart'; Start-Sleep 2; "resumed (want 1): $(Count 'resumed after restart'); secrets in log (want False): $((Raw).Contains('SECRET'))"
  $t=Raw; "stray $([regex]::Matches($t,'[\x00-\x08\x0b\x0c\x0e-\x1f]').Count) bare line feeds $([regex]::Matches($t,'(?<!\r)\n').Count) glued headers $([regex]::Matches($t,'[^\r\n]=== \d\d:\d\d').Count)"; exit }
"paused file at start: $(Test-Path "$dir\paused")"
$n=(Speech).Count; $sent=@(1..700|%{ $s=if($_ % 7 -le 1){'Repeat steady'}else{"steady $_"}; Say $s; $s; Start-Sleep -Milliseconds 15 }); Start-Sleep 2
$got=@(Speech|Select-Object -Skip $n); "steady: sent $($sent.Count) logged $($got.Count) identical $(($got -join '|') -ceq ($sent -join '|'))"
Say 'before reload'; Start-Sleep 1; Script 'RefreshScripts' 6; Say 'after reload'; Start-Sleep 2
"reload while logging: before $(Count 'before reload') after $(Count 'after reload') (want 1 and 1), steady 699 repeated $(Count 'steady 699') (want 1)"
Script 'ToggleSpeechLog'; Say 'SECRET reload'; Script 'RefreshScripts' 6; Say 'SECRET reload two'; Start-Sleep 2; "reload while paused, secrets in log (want False): $((Raw).Contains('SECRET'))"
Script 'ToggleSpeechLog'
$fs=[IO.File]::Open($log,'Open','ReadWrite','None'); Say 'said while locked'; Start-Sleep 8; $fs.Dispose(); Start-Sleep 9
"locked file: line saved later (want 1): $(Count 'said while locked'); warning spoken: $(Count "The speech log can't be saved")"
foreach($len in 400,2000){ $n=(Speech).Count; $sent=@(1..520|%{ $s="long $len $_ "+('x'*$len); Say $s; $s; Start-Sleep -Milliseconds 15 }); Start-Sleep 3
    $got=@(Speech|Select-Object -Skip $n); "lines of $len`: sent 520 logged $($got.Count) identical $(($got -join '|') -ceq ($sent -join '|'))"
  1..600|%{ Say "flood $len $_ $('y'*$len)" }; Start-Sleep 3 }
& C:\vmtest\files\apps.ps1
$e=[char]::ConvertFromUtf32(0x1F600); 1..5|%{Say "emoji $e $_"}; Start-Sleep 3; "emoji lines (want 5): $(@(Speech|?{$_ -like 'emoji *'}).Count)"
Script 'ClearSpeechHistory'; Say 'after clear'; Start-Sleep 2; "after clearing the history (want 1): $(Count 'after clear')"
Script 'ToggleSpeechLog'; "paused for the restart: $(Test-Path "$dir\paused")"
