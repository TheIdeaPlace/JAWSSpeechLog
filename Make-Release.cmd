@echo off
setlocal
call "%~dp0viewer\Build.cmd"
if errorlevel 1 exit /b 1
if not exist "%~dp0release" mkdir "%~dp0release"
copy /y "%~dp0viewer\dist\SpeechLogViewer.exe" "%~dp0release\" >nul
if errorlevel 1 exit /b 1
for %%F in (Install.cmd Uninstall.cmd Install.ps1 SpeechLog.jss SpeechLog.jsd) do copy /y "%~dp0src\%%F" "%~dp0release\" >nul
if errorlevel 1 exit /b 1
echo.
echo Release ready in %~dp0release. Zip that folder to share it.
dir /b "%~dp0release"
