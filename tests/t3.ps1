param([switch]$Setup)
$d="$env:APPDATA\Freedom Scientific\JAWS\2027\Settings\enu"
if($Setup){ Copy-Item C:\vmtest\files\SpeechLog-timed.jss C:\vmtest\apps\speechlog2\SpeechLog.jss -Force; & C:\vmtest\apps\speechlog2\Install.ps1; Remove-Item C:\vmtest\files\timing.txt,"$env:LOCALAPPDATA\JAWS Speech Log\*" -ErrorAction SilentlyContinue; exit }
if (-not (Get-Process jfw -ErrorAction SilentlyContinue)) { 'JAWS is not running'; exit 1 }
$j=New-Object -ComObject FreedomSci.JawsApi; $log="$env:LOCALAPPDATA\JAWS Speech Log\{0:yyyy-MM-dd}.txt" -f (Get-Date); $T='C:\vmtest\files\timing.txt'
function Say($s){ $null=$j.SayString($s,$false) }
function Times($name){ Start-Sleep 3; $r=@(Get-Content $T); $ms=@($r|%{[int]($_ -split ' ')[0]}|sort); "$name`: $($ms.Count) polls, median $($ms[[int]($ms.Count/2)]) ms, longest $($ms[-1]) ms, history up to $((@($r|%{[int]($_ -split ' ')[-1]})|measure -Maximum).Maximum) characters"; Remove-Item $T }
foreach($len in 40,400,2000){ $x='x'*$len; 1..520|%{Say "$_ $x"}; Times "fill, $len a line"
 1..200|%{ Say "n$_ $x"; Start-Sleep -Milliseconds 30 }; Times "steady, $len a line"
 1..3|%{ $r=$_; 1..700|%{ Say "f$r $_ $x" }; Start-Sleep -Milliseconds 400 }; Times "floods of 700, $len a line" }
$sig=Add-Type -PassThru -Name W -Namespace N -MemberDefinition '[DllImport("user32.dll")]public static extern IntPtr GetForegroundWindow();[DllImport("user32.dll",CharSet=CharSet.Unicode)]public static extern int GetWindowText(IntPtr h,System.Text.StringBuilder s,int n);'
$sh=New-Object -ComObject Shell.Application
foreach($a in 'C:\Windows','ms-settings:about','notepad.exe','calc.exe','desktop'){ $sh.MinimizeAll(); Start-Sleep 2; if($a -ne 'desktop'){Start-Process $a}; Start-Sleep 6; $b=New-Object Text.StringBuilder 200; $null=$sig::GetWindowText($sig::GetForegroundWindow(),$b,200); Say "app $a"; Start-Sleep 1
  $h=@([IO.File]::ReadAllText($log) -split "`r?`n"); $k=[array]::IndexOf($h,"app $a"); while($k -ge 0 -and $h[$k] -notlike '=== *'){$k--}; "$a : front window '$b' logged as '$($h[$k])'" }
