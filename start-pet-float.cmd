@echo off
set "DIR=%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "if (-not (Get-NetTCPConnection -LocalPort 8898 -State Listen -ErrorAction SilentlyContinue)) { Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','%DIR%serve_pet.ps1'; Start-Sleep -Seconds 1 }"
start "" "%DIR%pet-app\node_modules\electron\dist\electron.exe" "%DIR%pet-app"
