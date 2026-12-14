@echo off
title OnlineVote - Fraud Detection and Monitoring System
cd /d "%~dp0"
if exist "%~dp0OnlineVote.exe" (
    "%~dp0OnlineVote.exe" %*
) else (
    python "%~dp0src\onlinevote_cli.py" %*
)
pause
