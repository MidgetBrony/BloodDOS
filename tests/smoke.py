"""Build all examples and verify them in an isolated DOSBox Staging guest."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
ROOT=Path(__file__).resolve().parents[1]
def check(ok,msg):
    if not ok: raise RuntimeError(msg)
def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--dosbox",default=os.environ.get("DOSBOX","dosbox"))
    ap.add_argument("--skip-build",action="store_true")
    a=ap.parse_args()
    dosbox=shutil.which(a.dosbox) or str(Path(a.dosbox).resolve())
    names={"hello":"HELLO","fibonacci":"FIB","fileio":"FILEIO","breakout":"BREAKOUT","vga":"VGA","guard":"GUARD","fixed16":"FIXED"}
    if not a.skip_build:
        for src, exe in names.items():
            subprocess.run([sys.executable,str(ROOT/"blood-dos.py"),str(ROOT/"examples"/(src+".blood")),
                            "-o",str(ROOT/"build"/(exe+".COM"))]+(["--fixed16"] if src=="fixed16" else []),check=True)
    with tempfile.TemporaryDirectory(prefix="blooddos-guest-") as tmp:
        p=Path(tmp)
        for exe in names.values(): shutil.copyfile(ROOT/"build"/(exe+".COM"),p/(exe+".COM"))
        bat=["@echo off","HELLO.COM > HELLO.TXT","if errorlevel 1 goto fail"]
        for c in "0123456789X":
            (p/("IN"+c+".TXT")).write_bytes((c+"\r\n").encode("ascii"))
            bat += [f"FIB.COM < IN{c}.TXT > OUT{c}.TXT"]
            bat += ["if errorlevel 2 goto fail","if not errorlevel 1 goto fail"] if c=="X" else ["if errorlevel 1 goto fail"]
        bat += ["FILEIO.COM OK > FILEIO.TXT","if errorlevel 1 goto fail",
                "BREAKOUT.COM /T > GAME.TXT","if errorlevel 1 goto fail",
                "REN SCREEN.RAW GAME.RAW","REN PALETTE.RAW GAME.PAL",
                "VGA.COM","if errorlevel 1 goto fail",
                "GUARD.COM","if errorlevel 1 goto fail",
                "FIXED.COM 3 > FIXED.TXT","if errorlevel 1 goto fail",
                "GUARD.COM X","if errorlevel 128 goto fail","if not errorlevel 127 goto fail",
                "HELLO.COM > AFTER.TXT","if errorlevel 1 goto fail",
                "echo PASS > STATUS.TXT","goto done",":fail","echo FAIL > STATUS.TXT",":done"]
        (p/"TEST.BAT").write_bytes(("\r\n".join(bat)+"\r\n").encode("ascii"))
        env=os.environ.copy()
        env["SDL_AUDIODRIVER"]="dummy"
        # No host config or real filesystem mappings outside the fresh guest directory.
        proc=subprocess.run([dosbox,"--noprimaryconf","--nolocalconf","--conf",str(ROOT/"tests/dosbox.conf"),
                             "--noconsole",str(p/"TEST.BAT")],cwd=p,env=env,
                            stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=60,
                            creationflags=subprocess.CREATE_NO_WINDOW if os.name=="nt" else 0)
        print(proc.stdout.decode(errors="replace")[-4000:])
        for f in p.glob("*.TXT"):
            if f.name in ("HELLO.TXT","FILEIO.TXT","GAME.TXT","STATUS.TXT"): print(f.name,f.read_text(errors="replace").strip())
        check(proc.returncode==0 and (p/"STATUS.TXT").read_text().strip()=="PASS","Guest exit/status failed")
        check("Hello from Blood on DOS!" in (p/"HELLO.TXT").read_text(),"Hello output failed")
        for i,result in enumerate([0,1,1,2,3,5,8,13,21,34]):
            check(f"Fibonacci result: {result}\n" in (p/f"OUT{i}.TXT").read_text(),f"Fibonacci {i} failed")
        check("Invalid digit." in (p/"OUTX.TXT").read_text(),"Invalid input failed")
        check((p/"ROUND.TXT").read_bytes()==b"ABC","File contents changed")
        check("PASS: files, errors, command tail and timer" in (p/"FILEIO.TXT").read_text(),"File API failed")
        check("PASS: rendered VGA; brick collision and PC speaker gate verified." in (p/"GAME.TXT").read_text(),"Game failed")
        frame=(p/"GAME.RAW").read_bytes()
        check(len(frame)==64000 and len(set(frame))>=5,"Invalid VGA framebuffer")
        check((p/"GAME.PAL").stat().st_size==768,"Invalid VGA palette")
        vga=(p/"SCREEN.RAW").read_bytes()
        pal=(p/"PALETTE.RAW").read_bytes()
        check(len(vga)==64000 and vga[-1]==42 and vga[-320]==1,"VGA edge/bounds check")
        check(pal[42*3:42*3+3]==bytes([31,0,63]),"DAC palette check")
        check("Hello from Blood on DOS!" in (p/"AFTER.TXT").read_text(),"Console restoration failed")
        check("PASS: Q16.16 integer-only DOS arithmetic" in (p/"FIXED.TXT").read_text(),"Fixed-point API failed")
        print("PASS: fixed16, hello, 11 Fibonacci cases, file I/O + errors + arguments, VGA + speaker + palette + bounds + timer, guard exit 127")
if __name__=="__main__": main()
