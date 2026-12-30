# Host: build 2. Installer cases, then JAWS with part 1, a JAWS restart, and part 2.
# Needs vmtest: set VMTEST_PS1 to vmtest.ps1, and VMTEST_CWD to the folder it runs from.
# -Part core or lock runs half of it, about 15 minutes each.
param([ValidateSet('all','core','lock')][string]$Part='all', [string]$Task='jawslog')
$env:PSModulePath=[Environment]::GetEnvironmentVariable('PSModulePath','Machine')
if (-not $env:VMTEST_PS1) { throw 'Set VMTEST_PS1 to the full path of vmtest.ps1.' }
if ($env:VMTEST_CWD) { Set-Location $env:VMTEST_CWD }
$S=$PSScriptRoot
function VT { & powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $env:VMTEST_PS1 @args -Task $Task 2>&1 | ForEach-Object { "$_" } }
VT begin
VT run 'taskkill /f /im jfw.exe' -Elevated
VT deploy "$S\..\src" -Name speechlog4
VT run -ScriptFile "$S\inst4.ps1" -Timeout 200
VT push "$S\b2.ps1"
VT push "$S\apps.ps1"
VT push "$S\clearlog.ps1"
VT push "$S\lock.ps1"
VT push "$S\startlocked.ps1"
VT run 'shutdown /r /t 3' -Elevated
Start-Sleep 25
for ($i=0;$i -lt 15;$i++) { $null = VT windows; if ($LASTEXITCODE -eq 0) { break }; Start-Sleep 5 }
VT run 'powershell -NoProfile -ExecutionPolicy Bypass -File C:\vmtest\files\clearlog.ps1'
VT launch 'C:\Program Files\Freedom Scientific\JAWS\2027\jfw.exe'
Start-Sleep 40
if ($Part -ne 'lock') {
VT push "$S\full.ps1"
VT push "$S\b4.ps1"
VT run 'powershell -STA -NoProfile -ExecutionPolicy Bypass -File C:\vmtest\files\b4.ps1' -Elevated -Timeout 300
VT run 'powershell -STA -NoProfile -ExecutionPolicy Bypass -File C:\vmtest\files\b2.ps1 -Part 1' -Timeout 300
VT run 'taskkill /f /im jfw.exe' -Elevated
VT launch 'C:\Program Files\Freedom Scientific\JAWS\2027\jfw.exe'
Start-Sleep 45
VT run 'powershell -STA -NoProfile -ExecutionPolicy Bypass -File C:\vmtest\files\b2.ps1 -Part 2' -Timeout 60
VT run -ScriptFile "$S\apps.ps1" -Timeout 80
}
if ($Part -ne 'core') {
# Windows locked and disconnected: no warning, and what is said is saved, except a line right at the switch.
VT run 'powershell -STA -NoProfile -ExecutionPolicy Bypass -File C:\vmtest\files\lock.ps1 -How lock' -Elevated -Timeout 90
VT run 'powershell -STA -NoProfile -ExecutionPolicy Bypass -File C:\vmtest\files\lock.ps1 -How disconnect' -Elevated -Timeout 90
VT run 'powershell -STA -NoProfile -ExecutionPolicy Bypass -File C:\vmtest\files\lock.ps1 -How disconnect -FileLocked' -Elevated -Timeout 120
VT run 'powershell -STA -NoProfile -ExecutionPolicy Bypass -File C:\vmtest\files\startlocked.ps1 -Paused' -Elevated -Timeout 150
VT run 'powershell -STA -NoProfile -ExecutionPolicy Bypass -File C:\vmtest\files\startlocked.ps1' -Elevated -Timeout 150
}
VT run -ScriptFile "$S\toggle.ps1" -Elevated -Timeout 40
VT run -ScriptFile "$S\b5.ps1" -Timeout 60
