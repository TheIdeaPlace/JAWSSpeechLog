@echo off
setlocal
where dotnet >nul 2>nul
if errorlevel 1 (
  echo The .NET SDK is needed to build the viewer. Get it from https://dotnet.microsoft.com/download
  exit /b 1
)
dotnet publish "%~dp0SpeechLogViewer\SpeechLogViewer.csproj" -c Release -o "%~dp0dist" /p:PublishSingleFile=true /p:SelfContained=false /p:DebugSymbols=false
if errorlevel 1 exit /b 1
echo.
echo Built: %~dp0dist\SpeechLogViewer.exe
