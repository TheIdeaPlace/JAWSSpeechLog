# Runs IN the test VM, with JAWS already started. Speaks numbered marker lines through JAWS's own API,
# then reports every recently written file that contains them, and whether it can be read while JAWS runs.
param([int]$Count = 20, [int]$RecentMinutes = 15, [string]$Tag = 'speechprobe')
$ErrorActionPreference = 'Continue'
$p = Get-CimInstance Win32_Process -Filter "Name='jfw.exe'"
if (-not $p) { 'JAWS is not running'; exit 1 }
$p | ForEach-Object { "JAWS pid $($_.ProcessId): $($_.CommandLine)" }

$j = New-Object -ComObject FreedomSci.JawsApi
$said = 0
1..$Count | ForEach-Object { if ($j.SayString("$Tag number $_", $false)) { $said++ }; Start-Sleep -Milliseconds 150 }
"SayString accepted: $said of $Count"
Start-Sleep -Seconds 5

function Read-Shared([string]$Path) {
    $fs = [IO.File]::Open($Path, 'Open', 'Read', 'ReadWrite,Delete')
    try { $b = New-Object byte[] $fs.Length; $null = $fs.Read($b, 0, $b.Length); , $b } finally { $fs.Dispose() }
}
$since = (Get-Date).AddMinutes(-$RecentMinutes)
$roots = $env:APPDATA, $env:LOCALAPPDATA, $env:ProgramData, 'C:\Program Files\Freedom Scientific',
    "$env:USERPROFILE\Documents", "$env:USERPROFILE\Desktop", 'C:\Windows\Temp', 'C:\vmtest'
$files = @(Get-ChildItem $roots -Recurse -File -Force -ErrorAction SilentlyContinue) +
    @(Get-ChildItem 'C:\', $env:USERPROFILE -File -Force -ErrorAction SilentlyContinue)
$recent = $files | Where-Object { $_.LastWriteTime -gt $since -and $_.Length -lt 50MB } | Sort-Object FullName -Unique
"Recently written files checked: $($recent.Count)"
foreach ($f in $recent) {
    try { $b = Read-Shared $f.FullName } catch {
        if ($f.FullName -match 'Freedom|jaws|jfw|speech|\.log$') { "LOCKED $($f.FullName) $($f.Length)" }
        continue
    }
    foreach ($enc in 'UTF8', 'Unicode') {
        $t = [Text.Encoding]::$enc.GetString($b)
        $n = [regex]::Matches($t, "$Tag number \d+").Count
        if ($n) {
            "FOUND $($f.FullName) encoding=$enc bytes=$($b.Length) markers=$n"
            '--- last 1500 characters'
            $t.Substring([Math]::Max(0, $t.Length - 1500))
            '---'
        }
    }
}
'Files named like a speech log:'
$recent | Where-Object { $_.FullName -match 'Freedom|jaws|jfw|speech' } | ForEach-Object { "  $($_.FullName) $($_.Length) $($_.LastWriteTime)" }
