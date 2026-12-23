# IN the VM, -STA: hardware-style keys into the form (password included), JAWS's layered keys, stress,
# and an exact comparison of the log with JAWS's own history.
Add-Type -AssemblyName System.Windows.Forms, UIAutomationClient, UIAutomationTypes
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class K { [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte sc, uint f, UIntPtr x);
 [DllImport("user32.dll")] public static extern uint MapVirtualKey(uint c, uint t); [DllImport("user32.dll")] public static extern short VkKeyScan(char c); }
'@
function Down($vk,$ext=0){ [K]::keybd_event($vk,[byte][K]::MapVirtualKey($vk,0),$ext,[UIntPtr]::Zero) }
function Up($vk,$ext=0){ [K]::keybd_event($vk,[byte][K]::MapVirtualKey($vk,0),(2 -bor $ext),[UIntPtr]::Zero) }
function Tap($vk){ Down $vk; Start-Sleep -Milliseconds 40; Up $vk; Start-Sleep -Milliseconds 250 }
function Text($t){ foreach($c in $t.ToCharArray()){ Tap ([byte]([K]::VkKeyScan($c) -band 255)) } }
function Layer([byte[]]$mods,$vk){ Down 0x2D 1; Start-Sleep -Milliseconds 60; Tap 0x20; Up 0x2D 1; Start-Sleep -Milliseconds 500
  foreach($m in $mods){Down $m}; Tap $vk; foreach($m in $mods){Up $m}; Start-Sleep 2 }
$A=[Windows.Automation.AutomationElement]; $log="$env:LOCALAPPDATA\JAWS Speech Log\{0:yyyy-MM-dd}.txt" -f (Get-Date)
function Focus-Now { $f=$A::FocusedElement.Current; "focus: '$($f.Name)' $($f.ClassName)" }
function Lines { @(if (Test-Path $log) { Get-Content $log }) }
if (-not (Get-Process jfw -ErrorAction SilentlyContinue)) { 'JAWS is not running'; exit 1 }
$j=New-Object -ComObject FreedomSci.JawsApi
"front: $((New-Object -ComObject WScript.Shell).AppActivate('Speech log sign in'))"; Start-Sleep 2; Focus-Now
$n=(Lines).Count
Text 'tester'; Tap 9; Start-Sleep 1; Focus-Now; Text 'zebra9'; Tap 9; Start-Sleep 1; Focus-Now
'--- logged for the form'; Lines | Select-Object -Skip $n
$w=$A::RootElement.FindFirst('Children',(New-Object Windows.Automation.PropertyCondition($A::NameProperty,'Speech log sign in')))
$n=(Lines).Count
'--- Insert+Space, Alt+H'; Layer @(0x12) 0x48; $null=$j.SayString('SECRET one',$false); Start-Sleep 1; Layer @(0x12) 0x48; $null=$j.SayString('resumed',$false); Start-Sleep 1
Lines | Select-Object -Skip $n
foreach($p in @('steady',600,20),@('burst',2000,0)){ $sent=@(); $n=(Lines).Count
  1..$p[1] | ForEach-Object { $s= if($_ % 7 -le 1){"Repeat $($p[0])"}else{"$($p[0]) line $_"}; $null=$j.SayString($s,$false); $sent+=$s; if($p[2]){Start-Sleep -Milliseconds $p[2]} }
  Start-Sleep 2; $got=@(Lines | Select-Object -Skip $n | Where-Object {$_ -and $_ -notlike '=== *'})
  "$($p[0]): sent $($sent.Count) logged $($got.Count) identical $(($got -join '|') -ceq ($sent -join '|'))" }
'--- Insert+Space, Shift+Alt+H opens the log'; Layer @(0x12,0x10) 0x48; Start-Sleep 3
"front window: " + ($A::RootElement.FindAll('Children',[Windows.Automation.Condition]::TrueCondition) | ForEach-Object { $_.Current.Name } | Where-Object { $_ -match '\d{4}-\d\d-\d\d' })
$null=$j.RunScript('CopySpeechHistoryToClipboard'); Start-Sleep 2
$h=@(([Windows.Forms.Clipboard]::GetText() -split "`r?`n")|%{$_.TrimEnd()}|?{$_}); $l=@(Lines|?{$_ -notlike '=== *'}|%{$_.TrimEnd()}|?{$_})
"history $($h.Count) lines, one unbroken run in the log: $(("`n"+($l -join "`n")+"`n").Contains("`n"+($h -join "`n")+"`n"))"
"header lines glued to speech: $(@(Lines|?{$_ -match '.=== \d\d:\d\d'}).Count)"
"password in log: $(@($l|?{$_ -match 'zebra9'}).Count)"
'--- built-in Insert+Space, H still works'; Layer @() 0x48; Start-Sleep 2
$A::RootElement.FindAll('Children',[Windows.Automation.Condition]::TrueCondition) | ForEach-Object { $_.Current.Name } | Where-Object { $_ -match 'Speech History' }
