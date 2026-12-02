@echo off
title Network Folder Share Manager

:: Verify ToggleFolderShare.ps1 exists in the same folder
if not exist "%~dp0ToggleFolderShare.ps1" (
    echo [ERROR] Could not find "ToggleFolderShare.ps1" in:
    echo %~dp0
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

:: If user pressed Enter without dropping a folder, launch full manager
if "%TARGET%"=="" (
    PowerShell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process PowerShell -ArgumentList '-NoProfile -ExecutionPolicy Bypass -File \"%~dp0ToggleFolderShare.ps1\"' -Verb RunAs -Wait"
    goto :prompt
)

:: Strip surrounding quotes added by Windows drag-and-drop
set "TARGET=%TARGET:"=%"

:elevate_folder
PowerShell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process PowerShell -ArgumentList '-NoProfile -ExecutionPolicy Bypass -File \"%~dp0ToggleFolderShare.ps1\" -TargetFolder \"%TARGET%\"' -Verb RunAs -Wait"

:: Loop back if opened via double-click
if "%~1"=="" goto :prompt
