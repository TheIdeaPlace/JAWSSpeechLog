# Runs on the host. Restarts the test VM (unlicensed JAWS runs 40 minutes per Windows start), starts JAWS
# with the given arguments, waits for it to settle, and lists the open windows.
param([string]$JawsArgs = '/z', [int]$Settle = 150, [switch]$NoReboot)
# Needs vmtest: set VMTEST_PS1 to vmtest.ps1, and VMTEST_CWD to the folder it runs from.
$env:PSModulePath = [Environment]::GetEnvironmentVariable('PSModulePath', 'Machine')
if (-not $env:VMTEST_PS1) { throw 'Set VMTEST_PS1 to the full path of vmtest.ps1.' }
if ($env:VMTEST_CWD) { Set-Location $env:VMTEST_CWD }
function VT { & powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $env:VMTEST_PS1 @args -Task jawslog 2>&1 | ForEach-Object { "$_" } }
if (-not $NoReboot) {
    VT run 'shutdown /r /t 3' -Elevated
    Start-Sleep 60
    for ($i = 0; $i -lt 15; $i++) {
        $w = VT windows | Out-String
        if ($LASTEXITCODE -eq 0) { break }
        Start-Sleep 10
    }
    "VM back after restart, try $i"
}
VT push "$PSScriptRoot\probe.ps1"
VT launch 'C:\Program Files\Freedom Scientific\JAWS\2027\jfw.exe' -Arguments $JawsArgs
Start-Sleep $Settle
VT windows -Elevated
