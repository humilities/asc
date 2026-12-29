@echo off
setlocal
if exist "%~dp0server.local.txt" set /p "ASC_SSH="<"%~dp0server.local.txt"
if not defined ASC_SSH exit /b 2
cd /d "%~dp0"
title ASC - Disk Usage
echo Wait for the SSH password prompt.
ssh -T -o StrictHostKeyChecking=yes -o ConnectTimeout=12 %ASC_SSH% "hostname; date -Is; df -h / /data; free -h; du -sh /data/fyc/asc/cpu.rqF4ka; du -sh /data/fyc/asc/cpu.rqF4ka/results/base_CbfUhj; du -sh /data/fyc/asc/cpu.rqF4ka/results/base_CbfUhj/HPL_*" > disk-now.log
type disk-now.log
pause
