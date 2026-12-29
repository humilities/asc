@echo off
setlocal
if exist "%~dp0server.local.txt" set /p "ASC_SSH="<"%~dp0server.local.txt"
if not defined ASC_SSH exit /b 2
cd /d "%~dp0"
title ASC - SSH %ASC_SSH%
echo ASC CPU setup - wait for SSH password prompt for %ASC_SSH%
ssh -T -o ConnectTimeout=15 -o StrictHostKeyChecking=yes -o ServerAliveInterval=20 %ASC_SSH% "set -eu; umask 077; test $(hostname) = lpy-server; mountpoint -q /data; cd /data; if test ! -e fyc; then mkdir -m 700 fyc; fi; test -O fyc && test ! -L fyc || exit 2; cd fyc; mkdir -p asc; test -O asc && test ! -L asc || exit 2; cd asc; D=$(mktemp -d cpu.XXXXXX); cd $D; pwd; tar xzf -; df -h / /data; bash setup.sh 2>&1; du -sh .; df -h / /data" < asc-cpu.tgz > install.log
>result.txt echo %errorlevel%
type install.log
findstr /x 0 result.txt >nul && echo SUCCESS || echo Check SSH connection and install.log
pause
