# IN the VM, elevated, -STA, JAWS running with build 3: the open key by real key presses, and rights.
if (-not (Get-Process jfw -ErrorAction SilentlyContinue)) { 'JAWS is not running'; exit 1 }
$src=[IO.File]::ReadAllText('C:\vmtest\files\full.ps1'); Invoke-Expression $src.Substring(0,$src.IndexOf('$A=[Windows'))
Add-Type -Namespace N -Name T -MemberDefinition '[DllImport("advapi32.dll",SetLastError=true)]public static extern bool OpenProcessToken(IntPtr p,uint a,out IntPtr t);[DllImport("advapi32.dll",SetLastError=true)]public static extern bool GetTokenInformation(IntPtr t,int c,out int i,int l,out int r);[DllImport("user32.dll")]public static extern IntPtr GetForegroundWindow();[DllImport("user32.dll",CharSet=CharSet.Unicode)]public static extern int GetWindowText(IntPtr h,System.Text.StringBuilder s,int n);[DllImport("user32.dll")]public static extern uint GetWindowThreadProcessId(IntPtr h,out uint p);'
function Elev($p){ $t=[IntPtr]::Zero; $i=0;$r=0; if(-not [N.T]::OpenProcessToken($p.Handle,8,[ref]$t)){return '?'}; $null=[N.T]::GetTokenInformation($t,20,[ref]$i,4,[ref]$r); [bool]$i }
"JAWS elevated: $(Elev (Get-Process jfw|select -First 1))"
function Front { $h=[N.T]::GetForegroundWindow(); $b=New-Object Text.StringBuilder 200; $null=[N.T]::GetWindowText($h,$b,200); $id=[uint32]0; $null=[N.T]::GetWindowThreadProcessId($h,[ref]$id); $p=Get-Process -Id $id; "'$b' $($p.Name) elevated $(Elev $p)" }
Get-Process notepad -ErrorAction SilentlyContinue|Stop-Process -Force; Start-Sleep 2
# Tabs left by earlier force-closed runs come back, so start with none.
Remove-Item "$env:LOCALAPPDATA\Packages\Microsoft.WindowsNotepad_8wekyb3d8bbwe\LocalState\TabState\*" -Force -ErrorAction SilentlyContinue
$null=(New-Object -ComObject FreedomSci.JawsApi).SayString('something to open',$false); Start-Sleep 1
$good=0; foreach($i in 1..10){ Start-Process calc.exe; Start-Sleep 3; $was=Front; Layer @(0x12,0x10) 0x48; $r=@(); foreach($s in 1..4){ Start-Sleep 1; $r+=Front }; if($r[-1] -match "^'\*?\d{4}-\d\d-\d\d\.txt"){$good++}; "open $i from $was`: $($r -join ' | ')"; $p=@(Get-Process notepad -ErrorAction SilentlyContinue); $null=$p|%{$_.CloseMainWindow()}; Start-Sleep 2; "   closed normally: $(-not (Get-Process notepad -ErrorAction SilentlyContinue))" }
"today's log came to the front (want 10): $good"
$log="$env:LOCALAPPDATA\JAWS Speech Log\{0:yyyy-MM-dd}.txt" -f (Get-Date)
"time lines with no name: $(@(Get-Content $log|?{$_ -match '^=== \d\d:\d\d\s*$'}).Count)"
