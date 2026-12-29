@echo off
setlocal
if exist "%~dp0server.local.txt" set /p "ASC_SSH="<"%~dp0server.local.txt"
if not defined ASC_SSH exit /b 2
cd /d "%~dp0"
title ASC - AMD 5.0
echo Wait for SSH password. Uploading and compiling may take a few minutes.
ssh -T -o StrictHostKeyChecking=yes -o ConnectTimeout=15 -o ServerAliveInterval=15 %ASC_SSH% "set -eu; umask 077; test $(hostname) = lpy-server; mountpoint -q /data; cd /data/fyc/asc/cpu.rqF4ka; test -O .; test $(df -Pm . | tail -1 | tr -s ' ' | cut -d ' ' -f4) -gt 4096; cd $(mktemp -d amd5.XXXXXX); pwd; df -h .; nice -n 10 tar xf -; nice -n 10 bash amd5.sh 2>&1; df -h ." < amd5.tar > amd5.log
>amd5.status echo %errorlevel%
type amd5.log
pause
