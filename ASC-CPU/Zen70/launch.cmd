@echo off
setlocal
if exist "%~dp0..\server.local.txt" set /p "ASC_SSH="<"%~dp0..\server.local.txt"
if not defined ASC_SSH exit /b 2
cd /d "%~dp0"
title ASC - AMD Zen HPL
echo Wait for SSH password. Leave this window open during the tests.
ssh -T -o StrictHostKeyChecking=yes -o ConnectTimeout=15 -o ServerAliveInterval=12 %ASC_SSH% "set -eu; umask 077; cd /data/fyc/asc/cpu.rqF4ka/results; cd $(mktemp -d zen70.XXXXXX); pwd; tar xf -; touch progress; nohup bash run.sh </dev/null >progress 2>&1 & p=$!; tail -n +1 -f --pid=$p progress; wait $p" < ..\..\tmp\amd-check\zen70.tar > zen.log
>zen.status echo %errorlevel%
type zen.log
pause
