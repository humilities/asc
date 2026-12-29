@echo off
setlocal
if exist "%~dp0..\server.local.txt" set /p "ASC_SSH="<"%~dp0..\server.local.txt"
if not defined ASC_SSH exit /b 2
cd /d "%~dp0"
if exist progress.log exit /b 1
title ASC - Zen PFACT RFACT
echo Enter the SSH password when prompted. Keep VPN connected.
ssh -T -o ConnectTimeout=15 -o StrictHostKeyChecking=yes -o ServerAliveInterval=12 %ASC_SSH% "set -eu; umask 077; cd /data/fyc/asc/cpu.rqF4ka/results; cd $(mktemp -d panel70.XXXXXX); pwd; cat >run.sh; touch progress; nohup bash run.sh </dev/null >progress 2>&1 & p=$!; while kill -0 $p 2>/dev/null; do date -Is >&2; tail -2 progress >&2; sleep 30; done & tail -n +1 -f --pid=$p progress; wait $p" <run.sh >progress.log
>exit.txt echo %errorlevel%
type progress.log
pause
