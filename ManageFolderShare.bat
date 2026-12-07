@echo off
title Network Folder Share Manager

:: Verify ToggleFolderShare.ps1 exists in the same folder
if not exist "%~dp0ToggleFolderShare.ps1" (
    echo [ERROR] Could not find "ToggleFolderShare.ps1" in:
    echo "%~dp0"
    pause
    exit /b
)

:: If a folder was dropped onto the .bat icon OR launched via Right-Click menu
if not "%~1"=="" (
    set "TARGET=%~1"
    goto :elevate_folder
)

:prompt
cls
echo ====================================================
echo       Network Folder Share Manager (Drag ^& Drop)
echo ====================================================
echo.
echo  - Drag and drop a folder here and press ENTER to share/unshare
echo  - Or press ENTER on a blank line to open the Full Share Manager
echo.
set "TARGET="
set /p "TARGET=Folder: "

if not defined TARGET goto :manager
set "TARGET=%TARGET:"=%"
goto :elevate_folder

:manager
set "PS1=%~dp0ToggleFolderShare.ps1"
PowerShell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process PowerShell -Verb RunAs -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File \"{0}\"' -f $env:PS1)"
if errorlevel 1 goto :manager_failed
exit /b

:manager_failed
echo.
echo [ERROR] Could not launch the Share Manager (was the UAC prompt declined?).
pause
goto :prompt

:elevate_folder
for %%A in ("%TARGET%") do set "TARGET=%%~A"
if "%TARGET:~-1%"=="\" if not "%TARGET:~-2%"==":\" set "TARGET=%TARGET:~0,-1%"
set "TARGET_FOLDER=%TARGET%"

set "PS1=%~dp0ToggleFolderShare.ps1"
PowerShell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process PowerShell -Verb RunAs -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File \"{0}\" -TargetFolder \"{1}\"' -f $env:PS1, $env:TARGET_FOLDER)"

exit /b