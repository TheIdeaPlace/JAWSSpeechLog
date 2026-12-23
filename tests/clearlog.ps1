Remove-Item "$env:LOCALAPPDATA\JAWS Speech Log\*"; "log folder empty: $(-not (Get-ChildItem "$env:LOCALAPPDATA\JAWS Speech Log"))"
