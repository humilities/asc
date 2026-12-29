import subprocess,os
if not os.path.exists('progress.log'):
    subprocess.run([r'C:\Program Files\Git\bin\bash.exe','-n','run.sh'],check=True)
    subprocess.Popen([os.environ['COMSPEC'],'/d','/c','start.cmd'],creationflags=subprocess.CREATE_NEW_CONSOLE)
