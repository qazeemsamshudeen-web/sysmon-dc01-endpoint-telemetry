@echo off
title Push to GitHub - Sysmon DC01 Endpoint Telemetry
color 0A
echo ========================================================
echo   ENDPOINT VISIBILITY & TELEMETRY ENGINEERING - GIT SYNC
echo   Author: Qazeem Samsudeen Temitope (BlaqqSec)
echo   Target: sysmon-dc01-endpoint-telemetry
echo ========================================================
echo.

cd /d "%~dp0"

set "GIT_EXE=%LOCALAPPDATA%\Programs\Git\cmd\git.exe"
if not exist "%GIT_EXE%" set "GIT_EXE=C:\Program Files\Git\cmd\git.exe"
if not exist "%GIT_EXE%" set "GIT_EXE=git"

if not exist ".git" (
    echo [*] Initializing Git repository...
    "%GIT_EXE%" init
)

:: Ensure Git author identity is configured for commits
"%GIT_EXE%" config user.name >nul 2>&1
if errorlevel 1 "%GIT_EXE%" config user.name "Qazeem Samsudeen Temitope"
"%GIT_EXE%" config user.email >nul 2>&1
if errorlevel 1 "%GIT_EXE%" config user.email "qazeemsamshudeen@gmail.com"

set "DEFAULT_REPO_URL=https://github.com/qazeemsamshudeen-web/sysmon-dc01-endpoint-telemetry.git"

"%GIT_EXE%" remote get-url origin >nul 2>&1
if errorlevel 1 (
    echo [*] Setting remote origin to: %DEFAULT_REPO_URL%
    "%GIT_EXE%" remote add origin %DEFAULT_REPO_URL%
) else (
    echo [*] Current remote origin:
    "%GIT_EXE%" remote get-url origin
)

echo.
echo [1/3] Staging documentation, PowerShell scripts, and screenshots...
"%GIT_EXE%" add -A

echo.
echo [2/3] Committing changes...
"%GIT_EXE%" commit -m "Initial release: Sysmon v15.3 deployment and Event ID 1 telemetry validation on DC01"
"%GIT_EXE%" branch -M main >nul 2>&1

echo.
echo [3/3] Pushing to GitHub (main)...
echo --------------------------------------------------------
echo NOTE: Ensure you created the empty repository on GitHub:
echo https://github.com/new  (Name: sysmon-dc01-endpoint-telemetry)
echo --------------------------------------------------------
echo.

"%GIT_EXE%" push -u origin main

if errorlevel 1 (
    echo.
    echo [!] Push failed. Ensure the GitHub repo exists and you are authenticated.
) else (
    echo.
    echo [+] Repository successfully pushed to GitHub!
)
pause
