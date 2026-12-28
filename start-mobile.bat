@echo off
chcp 65001 >nul
title 茄芷袋尖塔 — 手機網頁版伺服器
echo 正在啟動《茄芷袋尖塔》手機網頁版（PWA）區域網路伺服器...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0start-mobile-server.ps1" %*
pause
