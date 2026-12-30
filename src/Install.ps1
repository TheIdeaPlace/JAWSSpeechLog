# Installs or removes the JAWS speech log for the signed-in user. JAWS's own folders are not changed.
# If any step fails, every file is put back as it was.
param([switch]$Uninstall, [string]$Version = '2027')
$ErrorActionPreference = 'Stop'
$jaws = "C:\Program Files\Freedom Scientific\JAWS\$Version"
$shared = "$env:ProgramData\Freedom Scientific\JAWS\$Version\Scripts"
$dst = "$env:APPDATA\Freedom Scientific\JAWS\$Version\Settings\enu"
if (-not (Test-Path "$jaws\scompile.exe") -or -not (Test-Path $dst)) { throw "JAWS $Version isn't set up for this user." }
$useLine = 'use "SpeechLog.jsb" ; JAWS speech log'
$ext = "$dst\myExtensions.jss"; $extBin = "$dst\myExtensions.jsb"; $jkm = "$dst\Default.JKM"
$keys = 'JAWSKey+Space&Alt+H=ToggleSpeechLog', 'Insert+Space&Alt+H=ToggleSpeechLog',
    'JAWSKey+Space&Alt+Shift+H=OpenSpeechLog', 'Insert+Space&Alt+Shift+H=OpenSpeechLog',
    'JAWSKey+Space&Control+Shift+H=SpeechLogControl', 'Insert+Space&Control+Shift+H=SpeechLogControl'

# Reads a file with the encoding it has, so it can be written back the same way.
function Read-Text([string]$Path) {
    $b = [IO.File]::ReadAllBytes($Path)
    if ($b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF) { $e = New-Object Text.UTF8Encoding $true }
    elseif ($b.Length -ge 2 -and $b[0] -eq 0xFF -and $b[1] -eq 0xFE) { $e = [Text.Encoding]::Unicode }
    else {
        $e = New-Object Text.UTF8Encoding $false, $true
        try { $null = $e.GetString($b) } catch { $e = [Text.Encoding]::Default }
    }
    @{ Encoding = $e; Text = $e.GetString($b).TrimStart([char]0xFEFF) }
}
function Write-Text([string]$Path, [string]$Text, $Encoding) { [IO.File]::WriteAllText($Path, $Text, $Encoding) }
function Remove-Lines([string]$Text, [string[]]$Lines) {
    foreach ($l in $Lines) { $Text = [regex]::Replace($Text, '(?m)^' + [regex]::Escape($l) + '\r?(\n|\z)', '') }
    $Text
}
# Takes out the line that loads the speech log, even if it was indented or its comment was changed.
function Remove-Use([string]$Text) { [regex]::Replace($Text, '(?mi)^[ \t]*use[ \t]+"SpeechLog\.jsb"[^\n]*(\n|\z)', '') }
function Test-LoadsLog { (Test-Path $extBin) -and [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($extBin)) -match 'SpeechLog\.jsb' }
function Compile([string]$Name) {
    Remove-Item "$dst\$Name.jsb" -ErrorAction SilentlyContinue
    $p = Start-Process "$jaws\scompile.exe" -ArgumentList "`"$dst\$Name.jss`"" -PassThru -WindowStyle Hidden -WorkingDirectory $dst
    $null = $p.Handle # without this, ExitCode can come back empty
    if (-not $p.WaitForExit(30000)) { $p.Kill(); throw "$Name.jss took too long to compile." }
    if ($p.ExitCode -ne 0 -or -not (Test-Path "$dst\$Name.jsb")) { throw "$Name.jss did not compile." }
}

if (-not $Uninstall -and (Test-Path $extBin) -and -not (Test-Path $ext)) {
    Write-Host 'Nothing was changed. You have a compiled myExtensions.jsb with no myExtensions.jss, and the speech log needs the source to add itself.'
    exit 1
}
$touched = $ext, $extBin, $jkm, "$dst\SpeechLog.jss", "$dst\SpeechLog.jsd", "$dst\SpeechLog.jsb"
# A copy on disk, so the files can be put back even if this window is closed partway.
$backup = "$env:LOCALAPPDATA\JAWS Speech Log backup\$(Get-Date -Format 'yyyy-MM-dd-HHmmss-fff')"
$null = New-Item -ItemType Directory -Force $backup
$had = @($touched | Where-Object { Test-Path $_ })
foreach ($f in $had) { Copy-Item $f $backup }
$aside = $null
try {
    if ($Uninstall) {
        if (Test-Path $ext) {
            $r = Read-Text $ext
            $text = Remove-Use $r.Text
            if ($text -ceq (Read-Text "$shared\myExtensions.jss").Text) { Remove-Item $ext, $extBin -ErrorAction SilentlyContinue }
            elseif ($text -cne $r.Text -or (Test-LoadsLog)) { Write-Text $ext $text $r.Encoding; Compile 'myExtensions' }
        } elseif (Test-LoadsLog) {
            # Its source is gone, and JAWS shows an error if it still asks for the speech log. It's kept, since it
            # could hold other scripts too.
            $aside = "myExtensions.jsb.before-removal-$(Get-Date -Format 'yyyy-MM-dd-HHmmss')"
            Rename-Item $extBin $aside
        }
        if (Test-Path $jkm) {
            $r = Read-Text $jkm
            $text = Remove-Lines $r.Text $keys
            if ($text.Trim() -in '', '[Common Keys]') { Remove-Item $jkm }
            elseif ($text -cne $r.Text) { Write-Text $jkm $text $r.Encoding }
        }
        Remove-Item "$dst\SpeechLog.jss", "$dst\SpeechLog.jsd", "$dst\SpeechLog.jsb" -ErrorAction SilentlyContinue
        Remove-Item "$env:LOCALAPPDATA\JAWS Speech Log\paused" -ErrorAction SilentlyContinue
        if ($aside) { "myExtensions.jsb still loaded the speech log and has no source file, so it was renamed to $aside in $dst." }
        "Speech log removed. Restart JAWS to finish. Your saved logs are still in $env:LOCALAPPDATA\JAWS Speech Log."
    } else {
        Copy-Item "$PSScriptRoot\SpeechLog.jss", "$PSScriptRoot\SpeechLog.jsd" $dst -Force
        Compile 'SpeechLog'
        $r = Read-Text $(if (Test-Path $ext) { $ext } else { "$shared\myExtensions.jss" })
        $text = Remove-Use $r.Text
        $m = [regex]::Matches($text, '(?mi)^[ \t]*include[ \t].*(\n|\z)')
        $at = if ($m.Count) { $m[$m.Count - 1].Index + $m[$m.Count - 1].Length } else { 0 }
        if ($at -gt 0 -and $text[$at - 1] -ne "`n") { $text = $text.Insert($at, "`r`n"); $at += 2 }
        Write-Text $ext $text.Insert($at, "$useLine`r`n") $r.Encoding
        Compile 'myExtensions'
        $r = if (Test-Path $jkm) { Read-Text $jkm } else { @{ Encoding = (New-Object Text.UTF8Encoding $true); Text = "[Common Keys]`r`n" } }
        $text = Remove-Lines $r.Text $keys
        $block = ($keys -join "`r`n") + "`r`n"
        $m = [regex]::Match($text, '(?mi)^[ \t]*\[common keys\][^\n]*\n')
        $text = if ($m.Success) { $text.Insert($m.Index + $m.Length, $block) } else { "[Common Keys]`r`n$block$text" }
        Write-Text $jkm $text $r.Encoding
        'Speech log installed. Restart JAWS to start it.'
    }
    Remove-Item $backup -Recurse
    $parent = Split-Path $backup
    if (-not (Get-ChildItem $parent)) { Remove-Item $parent }
} catch {
    $why = $_.Exception.Message
    $left = @()
    foreach ($f in $touched) {
        try {
            $kept = Join-Path $backup (Split-Path $f -Leaf)
            # A file that was never changed needs nothing, even if another program has it locked.
            if ($had -contains $f -and (Test-Path $f) -and [Convert]::ToBase64String([IO.File]::ReadAllBytes($f)) -ceq [Convert]::ToBase64String([IO.File]::ReadAllBytes($kept))) { continue }
            if ($had -contains $f) { Copy-Item $kept $f -Force -ErrorAction Stop }
            elseif (Test-Path $f) { Remove-Item $f -ErrorAction Stop }
        } catch { $left += $f }
    }
    if ($aside -and $left -notcontains $extBin) { Remove-Item "$dst\$aside" -ErrorAction SilentlyContinue }
    if ($left) { Write-Host "$why These files could not be put back: $($left -join ', '). Your originals are in $backup" }
    else { Write-Host "Nothing was changed. $why" }
    exit 1
}
