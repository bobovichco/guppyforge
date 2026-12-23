@echo off
title GuppyForge
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0app\server.ps1"
if errorlevel 1 pause
