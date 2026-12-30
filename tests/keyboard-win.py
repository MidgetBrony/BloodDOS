"""Actual Windows DOSBox keyboard/capture integration; posts only to our own SDL window."""
from pathlib import Path
import ctypes as C, ctypes.wintypes as W, subprocess, time, os, shutil
root=Path(__file__).resolve().parents[1]
exe=os.environ["DOSBOX"]
g=root/"build"/("guest-keyboard-"+str(time.time_ns()))
g.mkdir()
shutil.copy2(root/"build/BREAKOUT.COM",g/"BREAKOUT.COM")
(g/"KEYTEST.BAT").write_bytes(b"@echo off\r\nBREAKOUT.COM /K > RESULT.TXT\r\nif errorlevel 1 goto fail\r\necho PASS > STATUS.TXT\r\ngoto done\r\n:fail\r\necho FAIL > STATUS.TXT\r\n:done\r\n")
conf=(root/"tests/dosbox.conf").read_text().replace("nosound=true","nosound=false")
conf += "\n[capture]\ncapture_dir="+str(g/"capture")+"\n"
(g/"test.conf").write_text(conf)
env=os.environ.copy()
env["SDL_AUDIODRIVER"]="dummy"
user=C.WinDLL("user32",use_last_error=True)
user.GetWindowThreadProcessId.argtypes=[W.HWND,C.POINTER(W.DWORD)]
user.GetWindowTextLengthW.argtypes=[W.HWND]
user.GetWindowTextW.argtypes=[W.HWND,W.LPWSTR,C.c_int]
user.PostMessageW.argtypes=[W.HWND,W.UINT,W.WPARAM,W.LPARAM]
user.PostMessageW.restype=W.BOOL
EnumProc=C.WINFUNCTYPE(W.BOOL,W.HWND,W.LPARAM)
user.EnumWindows.argtypes=[EnumProc,W.LPARAM]
def window(pid):
    matches=[]
    @EnumProc
    def collect(hwnd,lparam):
        n=W.DWORD();user.GetWindowThreadProcessId(hwnd,C.byref(n))
        if n.value==pid:
            buf=C.create_unicode_buffer(user.GetWindowTextLengthW(hwnd)+1)
            user.GetWindowTextW(hwnd,buf,len(buf))
            cls=C.create_unicode_buffer(128)
            user.GetClassNameW(hwnd,cls,len(cls))
            if "sdl" in cls.value.lower() or "dosbox" in buf.value.lower():matches.append((hwnd,buf.value+" "+cls.value))
        return True
    user.EnumWindows(collect,0)
    return matches[0] if matches else None
def post(hwnd,vk,scan,down=True,extended=False):
    l=1|(scan<<16)|(int(extended)<<24)
    if not down:l|=0xc0000000
    if not user.PostMessageW(hwnd,0x100 if down else 0x101,vk,l):raise C.WinError(C.get_last_error())
def tap(hwnd,vk,scan,hold=.22,extended=False):
    post(hwnd,vk,scan,True,extended);time.sleep(hold);post(hwnd,vk,scan,False,extended)
def record(hwnd):
    post(hwnd,0x11,0x1d,True);time.sleep(.08);tap(hwnd,0x75,0x40,.1);post(hwnd,0x11,0x1d,False)
with (g/"DOSBOX.LOG").open("wb") as log,(g/"DOSBOX.ERR").open("wb") as err:
    p=subprocess.Popen([str(exe),"--noprimaryconf","--nolocalconf","--conf",str(g/"test.conf"),"--noconsole",str(g/"KEYTEST.BAT")],cwd=str(root),env=env,stdout=log,stderr=err,startupinfo=subprocess.STARTUPINFO(dwFlags=subprocess.STARTF_USESHOWWINDOW,wShowWindow=7))
    try:
        for _ in range(150):
            if p.poll() is not None:raise RuntimeError(f"DOSBox exited {p.returncode}")
            if "graphics mode 13h" in (g/"DOSBOX.ERR").read_text(errors="ignore") and window(p.pid):break
            time.sleep(.1)
        else:raise RuntimeError("VGA mode did not start")
        hwnd,title=window(p.pid)
        print("Targeted emulator window:",title,flush=True)
        record(hwnd)
        time.sleep(1)
        tap(hwnd,0x25,0x4b,.4,True)
        tap(hwnd,0x27,0x4d,.4,True)
        tap(hwnd,0x20,0x39)
        time.sleep(1.1)
        tap(hwnd,0x4d,0x32)
        time.sleep(.6)
        tap(hwnd,0x4d,0x32)
        time.sleep(2)
        record(hwnd)
        post(hwnd,0x1b,1,True)
        p.wait(timeout=7)
        status=(g/"STATUS.TXT").read_text().strip()
        print(status,(g/"RESULT.TXT").read_text().strip())
        print("Audio files",list((g/"capture").glob("*.wav")))
        assert status=="PASS"
        assert p.returncode==0
        print("PASS real guest keyboard & mute; audio capture listed above")
    finally:
        if p.poll() is None:p.kill();p.wait()
