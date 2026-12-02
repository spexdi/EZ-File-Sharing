@echo off
title EZ Network Sharing Setup

if not exist "%~dp0Install.ps1" (
    echo [ERROR] Could not find "Install.ps1" in:
    echo %~dp0
    pause
    exit /b
)

PowerShell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process PowerShell -ArgumentList '-NoProfile -ExecutionPolicy Bypass -File \"%~dp0Install.ps1\"' -Verb RunAs"
