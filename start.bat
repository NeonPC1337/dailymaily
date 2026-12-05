@echo off
title DailyMaily-Server
cd /d "%~dp0"
where node >nul 2>nul
if errorlevel 1 (
  echo Node.js ist nicht installiert.
  echo Bitte von https://nodejs.org die LTS-Version installieren und start.bat erneut starten.
  start "" https://nodejs.org
  pause
  exit /b 1
)
echo Starte DailyMaily auf http://localhost:3000 ...
echo Zum Beenden dieses Fenster schliessen oder Strg+C druecken.
start "" http://localhost:3000
node server.js
pause
