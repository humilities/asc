@echo off
setlocal
if exist "%~dp0..\server.local.txt" set /p "ASC_SSH="<"%~dp0..\server.local.txt"
if not defined ASC_SSH exit /b 2
cd /d "%~dp0"
title ASC - Zen HPL Results
echo Enter the SSH password when prompted. Reading logs only.
ssh -T -o StrictHostKeyChecking=yes -o ConnectTimeout=15 -o ServerAliveInterval=15 %ASC_SSH% "set -eu; cd /data/fyc/asc/cpu.rqF4ka/results/zen70.qpwX0t; pwd; for i in $(seq 1 40); do if test -f status; then break; fi; tail -1 progress >&2; sleep 10; done; cat progress; cat status; for d in zen1 zen2 zen3 fixed; do if test -f $d/output.log; then echo ---$d; sha256sum $d/HPL.dat; cat $d/output.log; fi; done" > verified.log
>verified.status echo %errorlevel%
findstr /B WRC06 verified.log
pause
