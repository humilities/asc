@echo off
setlocal
if exist "%~dp0server.local.txt" set /p "ASC_SSH="<"%~dp0server.local.txt"
if not defined ASC_SSH exit /b 2
cd /d "%~dp0"
title ASC - HPL Monitor
echo Wait for SSH password. This only reads the existing experiment log.
ssh -T -o StrictHostKeyChecking=yes -o ServerAliveInterval=10 -o ServerAliveCountMax=12 %ASC_SSH% "set -eu; cd /data/fyc/asc/cpu.rqF4ka/results/cmp70.7Bz77s; pwd; while ! test -f ../../status; do tail -1 progress >&2; sleep 30; done & p=$!; tail -n +1 -f --pid=$p progress; cat ../../status" > monitor70.log
>monitor70.status echo %errorlevel%
type monitor70.log
pause
