@echo off
setlocal
if exist "%~dp0server.local.txt" set /p "ASC_SSH="<"%~dp0server.local.txt"
if not defined ASC_SSH exit /b 2
cd /d "%~dp0"
title ASC - HPL 70000
echo Wait for SSH password. Please leave this window open during the experiment.
ssh -T -o ConnectTimeout=15 -o StrictHostKeyChecking=yes -o ServerAliveInterval=20 %ASC_SSH% "set -eu; umask 077; cd /data/fyc/asc/cpu.rqF4ka/results; D=$(mktemp -d cmp70.XXXXXX); cd $D; pwd; cat > run.sh; touch progress; nohup bash ./run.sh </dev/null >progress 2>&1 & p=$!; tail -n +1 --pid=$p -f progress; wait $p" < compare70.sh > compare70.log
>compare70.status echo %errorlevel%
type compare70.log
pause
