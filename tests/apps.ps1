# IN the VM: bring each app's window to the front for certain, speak a marker, read the name logged for it.
$j=New-Object -ComObject FreedomSci.JawsApi; $log="$env:LOCALAPPDATA\JAWS Speech Log\{0:yyyy-MM-dd}.txt" -f (Get-Date)
$u=Add-Type -PassThru -Name W -Namespace N -MemberDefinition '[DllImport("user32.dll")]public static extern IntPtr GetForegroundWindow();[DllImport("user32.dll",CharSet=CharSet.Unicode)]public static extern int GetWindowText(IntPtr h,System.Text.StringBuilder s,int n);[DllImport("user32.dll",CharSet=CharSet.Unicode)]public static extern IntPtr FindWindow(string c,string t);[DllImport("user32.dll")]public static extern bool SetForegroundWindow(IntPtr h);[DllImport("user32.dll")]public static extern void keybd_event(byte v,byte s,uint f,UIntPtr x);'
function Front { $b=New-Object Text.StringBuilder 200; $null=$u::GetWindowText($u::GetForegroundWindow(),$b,200); "$b" }
Start-Process 'C:\Windows'; Start-Process 'ms-settings:about'; Start-Process notepad.exe; Start-Process calc.exe; Start-Sleep 8
$n=0
foreach($a in @('CabinetWClass',$null),@('ApplicationFrameWindow','Settings'),@('Notepad',$null),@('ApplicationFrameWindow','Calculator'),@('Progman',$null)){
  $h=$u::FindWindow($a[0],$(if($a[1]){$a[1]}else{[NullString]::Value})); $u::keybd_event(0x87,0,0,[UIntPtr]::Zero); $u::keybd_event(0x87,0,2,[UIntPtr]::Zero); $ok=$u::SetForegroundWindow($h); Start-Sleep 3
  $n++; $null=$j.SayString("marker $n",$false); Start-Sleep 1
  $l=@([IO.File]::ReadAllText($log) -split "`r?`n"); $k=[array]::LastIndexOf($l,"marker $n"); while($k -ge 0 -and $l[$k] -notlike '=== *'){$k--}
  "$($a -join ' '): set $ok, front '$(Front)', logged '$($l[$k])'" }
