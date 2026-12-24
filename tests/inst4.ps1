# IN the VM: installer cases. Each says what was in the folder before, and whether it came back the same.
$d="$env:APPDATA\Freedom Scientific\JAWS\2027\Settings\enu"; $sh="$env:ProgramData\Freedom Scientific\JAWS\2027\Scripts"; $I='C:\vmtest\apps\speechlog4\Install.ps1'
function Snap { $o=@{}; Get-ChildItem $d -File|?{$_.Name -match 'myExt|SpeechLog|Default\.JKM'}|%{$o[$_.Name]=[Convert]::ToBase64String([IO.File]::ReadAllBytes($_.FullName))}; $o }
function Same($a,$b,$skip=''){ $ka=@($a.Keys|?{$_ -ne $skip}|sort); $kb=@($b.Keys|?{$_ -ne $skip}|sort); if(($ka -join ',') -ne ($kb -join ',')){return "NO files: $($ka -join ',') / $($kb -join ',')"}; foreach($k in $ka){if($a[$k] -ne $b[$k]){return "NO $k"}}; 'yes' }
function Clean { Remove-Item "$d\myExtensions.*","$d\SpeechLog.*","$d\Default.JKM","$d\*.before-speech-log" -ErrorAction SilentlyContinue }
function Go([switch]$U){ if($U){powershell -NoProfile -ExecutionPolicy Bypass -File $I -Uninstall}else{powershell -NoProfile -ExecutionPolicy Bypass -File $I} }
$stock=[IO.File]::ReadAllText("$sh\myExtensions.jss"); $ansi=[Text.Encoding]::GetEncoding(1252); $e=[char]0xE9; $ja=[char]0x65E5
Clean; $a=Snap; Go; Go; Go -U; "1 clean folder restored: $(Same $a (Snap))"
Clean; [IO.File]::WriteAllText("$d\myExtensions.jss",$stock+"`r`n; caf$e`r`n",$ansi); & 'C:\Program Files\Freedom Scientific\JAWS\2027\scompile.exe' "$d\myExtensions.jss"|Out-Null; Start-Sleep 2
[IO.File]::WriteAllText("$d\Default.JKM","; caf$e`r`n[Laptop Keys]`r`nAlt+F9=SayWord`r`n[common keys]`r`nControl+Shift+F9=SayLine",$ansi)
$a=Snap; Go; Go; "   keys: $(([IO.File]::ReadAllText("$d\Default.JKM",$ansi)) -replace "`r`n",' | ')"; Go -U; "2 ANSI files with accents restored: $(Same $a (Snap) 'myExtensions.jsb')"
Clean; [IO.File]::WriteAllText("$d\myExtensions.jss",$stock+"`r`n; $ja`r`n",(New-Object Text.UTF8Encoding $true)); $a=Snap; Go; Go -U; "3 UTF-8 source restored: $(Same $a (Snap) 'myExtensions.jsb')"
Clean; [IO.File]::WriteAllBytes("$d\myExtensions.jsb",[byte[]](1,2,3)); $a=Snap; Go; "4 compiled only, refused and untouched: $(Same $a (Snap))"
Clean; [IO.File]::WriteAllText("$d\myExtensions.jss",$stock+"`r`nuse `"NotThere.jsb`"`r`nvoid function (`r`n"); [IO.File]::WriteAllBytes("$d\myExtensions.jsb",[byte[]](1,2,3)); $a=Snap; Go; "5 compile failure rolled back: $(Same $a (Snap))"
Clean; Go; "6 installed for the next test: $(Test-Path "$d\SpeechLog.jsb")"
Clean; [IO.File]::WriteAllText("$d\myExtensions.jss",'include "hjConst.jsh"'); $a=Snap; Go; "7 include with no line end: installed $(Test-Path "$d\SpeechLog.jsb")"; Go -U
Clean; Go; Remove-Item "$d\myExtensions.jss"; Go -U; "8 uninstall with the source gone: scripts left $(Test-Path "$d\SpeechLog.jsb"), keys left $(Test-Path "$d\Default.JKM"), compiled file left $(Test-Path "$d\myExtensions.jsb") (want False), set aside $(@(Get-ChildItem "$d\myExtensions.jsb.before-removal-*").Count) (want 1)"; Remove-Item "$d\myExtensions.jsb.before-removal-*"
Clean; [IO.File]::WriteAllBytes("$d\myExtensions.jsb",[byte[]](1,2,3)); $a=Snap; Go -U; "8b uninstall leaves an unrelated compiled file: $(Same $a (Snap))"
Clean; [IO.File]::WriteAllText("$d\myExtensions.jss",$stock+"`r`nvoid function (`r`n"); [IO.File]::WriteAllText("$d\Default.JKM",'x'); $l=[IO.File]::Open("$d\Default.JKM",'Open','Read','Read'); $a=Snap; Go; $l.Dispose(); "9 locked key map: $(Same $a (Snap)); backups left: $(@(Get-ChildItem "$env:LOCALAPPDATA\JAWS Speech Log backup" -ErrorAction SilentlyContinue).Count)"
Remove-Item "$env:LOCALAPPDATA\JAWS Speech Log backup" -Recurse -ErrorAction SilentlyContinue; Clean; Go; "backup folder left after success: $(Test-Path "$env:LOCALAPPDATA\JAWS Speech Log backup")"
