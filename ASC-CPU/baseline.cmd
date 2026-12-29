@echo off
setlocal
if exist "%~dp0server.local.txt" set /p "ASC_SSH="<"%~dp0server.local.txt"
if not defined ASC_SSH exit /b 2
cd /d "%~dp0"
title ASC - HPL OpenBLAS
echo Wait for the SSH password prompt. Results will appear after all tests.
ssh -T -o ConnectTimeout=15 -o StrictHostKeyChecking=yes -o ServerAliveInterval=15 %ASC_SSH% "bash -s" < baseline.sh > baseline.log
>baseline.status echo %errorlevel%
type baseline.log
pause
