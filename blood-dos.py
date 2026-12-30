#!/usr/bin/env python3
"""Build restricted Blood 0.0.26 programs into real-mode DOS COM files."""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent
VERSION = "blood 0.0.26 (#2be6ca2d,"
SYMBOLS = set(re.findall(r'= "(dos_\w+)"', (ROOT / "sdk/dos.blood.inc").read_text()))
SYMBOLS.add("__blood_trap_assertion_failed_id")
SYMBOLS.add("__blood_buf_empty")
TARGET = ["-target", "i386-unknown-none-elf", "-m16", "-march=i386"]
FLAGS = ["-O2", "-ffreestanding", "-fno-pic", "-fno-pie", "-fno-stack-protector", "-mno-sse", "-mno-mmx"]

def run(cmd, cwd=None, capture=False):
    cmd = [str(x) for x in cmd]
    p = subprocess.run(cmd, cwd=cwd, text=True, stdout=subprocess.PIPE if capture else None,
                       stderr=None, check=True, timeout=180)
    return p.stdout or ""

def tool(name, directory=None):
    suffix = ".exe" if os.name == "nt" else ""
    path = str(Path(directory) / (name + suffix)) if directory else shutil.which(name)
    if not path or not Path(path).is_file():
        raise ValueError(f"Missing {name}; set --llvm to LLVM's bin directory")
    return Path(path).resolve()

def retarget(ir_dir, name):
    prefix = "blood$" + name + "_" + name + "."
    matches = []
    for path in ir_dir.glob("*.ll"):
        src = path.read_text(encoding="utf-8")
        defs = re.findall(r"^define .*?@([^ (]+)\(", src, re.M)
        if any(d.startswith(prefix + "main$") for d in defs):
            matches.append((path, src, defs))
    if len(matches) != 1:
        raise ValueError("Expected a single IR application shard for the entry point")
    _, src, defs = matches[0]
    if not all(d.startswith(prefix) for d in defs):
        raise ValueError(f"Unexpected hosted or foreign function definitions: {defs}")
    if not re.search(r'^target triple = "wasm32-unknown-unknown"', src, re.M):
        raise ValueError("Expected 32-bit wasm target layout from pinned compiler")
    # Reject non-scalar runtime dependencies and target-only instructions before compiling.
    if re.search(r"\b(?:llvm\.wasm\.|addrspace\(|thread_local|atomicrmw|cmpxchg|invoke |landingpad |callbr |asm sideeffect)", src):
        raise ValueError("Unsupported platform-specific IR")
    src = re.sub(r"^target (?:datalayout|triple) = .*\n", "", src, flags=re.M)
    src = re.sub(r' "target-(?:cpu|features)"="[^"]*"', "", src)
    src, count = re.subn(r"^define hidden fastcc noundef i8 @" + re.escape(prefix) + r"main\$[0-9a-f]+\(\)",
                        "define dso_local noundef i8 @blood_main()", src, flags=re.M)
    if count != 1:
        raise ValueError("Entry ABI changed: require pub fn main() -> u8")
    return src, len(defs)

def build(args):
    source = Path(args.source).resolve()
    out = Path(args.output).resolve()
    if out.suffix.lower() != ".com": raise ValueError("Output must have .COM extension")
    text = source.read_text(encoding="utf-8-sig")
    ns = re.match(r"\s*namespace ([a-z][a-z0-9_]*)\s*\n", text)
    if not ns: raise ValueError("Source must begin with a simple lowercase namespace declaration")
    name = ns.group(1)
    if re.search(r"\bextern\s+service\s+", text): raise ValueError("SDK supplies the only supported FFI service")
    blood = Path(args.blood).resolve() if Path(args.blood).is_file() else shutil.which(args.blood)
    if not blood: raise ValueError("Blood not found; set --blood or BLOOD")
    if not run([blood, "--version"], capture=True).startswith(VERSION):
        raise ValueError("This experimental adapter is pinned to Blood 0.0.26 #2be6ca2d")
    clang, nm, ld = (tool(x, args.llvm) for x in ("clang", "llvm-nm", "ld.lld"))
    if "clang version 20.1.8" not in run([clang, "--version"], capture=True):
        raise ValueError("Use verified LLVM/Clang 20.1.8")
    out.parent.mkdir(parents=True, exist_ok=True)
    # Use a fresh isolated compiler package every build; no changes to the user's source.
    with tempfile.TemporaryDirectory(prefix="blood-dos-") as tmp:
        p = Path(tmp)
        (p / "main.blood").write_text(text[:ns.end()] + "\n" +
            (ROOT / "sdk/dos.blood.inc").read_text() + "\n" + ((ROOT / "sdk/fixed16.blood.inc").read_text() + "\n" if args.fixed16 else "") + text[ns.end():], encoding="utf-8")
        (p / "package.blood").write_text(
            f'Package {{ name: "{name}", version: "0.1.0", entry: "{name}.main", ffi: Ffi {{ symbols: ["dos_*"] }} }}\n',
            encoding="utf-8")
        if re.search(r'(?m)^\s*test\s+"', text):
            run([blood, "test", "--engine", "vm"], p)
        run([blood, "check"], p)
        run([blood, "lint", name], p)
        run([blood, "build", f"{name}.main", "--emit", "ir", "--target", "wasm32-unknown-unknown", "-o", p/"ir"], p)
        src, count = retarget(p/"ir", name)
        ll = p/"core.ll"
        ll.write_text(src, encoding="utf-8")
        run([clang, *TARGET, *FLAGS, "-c", ll, "-o", p/"core.o"], p)
        undefined = run([nm, "-u", p/"core.o"], p, capture=True)
        unexpected = {line.split()[-1] for line in undefined.splitlines() if line.strip()} - SYMBOLS
        if unexpected:
            raise ValueError(f"No DOS runtime available for: {sorted(unexpected)}")
        objs=[]
        for s in ("bridge", "extra"):
            obj = p/(s+".o")
            run([clang, *TARGET, "-c", ROOT/"sdk"/(s+".S"), "-o", obj], p)
            objs.append(obj)
        result=p/"result.com"
        run([ld, "-m", "elf_i386", "-T", ROOT/"sdk/com.ld", "--orphan-handling=error", "--gc-sections", "--oformat=binary",
             *objs, p/"core.o", "-o", result], p)
        size=result.stat().st_size
        if not 0 < size < 0xef00: raise ValueError("Invalid or oversized COM image")
        shutil.copyfile(result, out)
        if args.keep_ir:
            out.with_suffix(".ll").write_text(src, encoding="utf-8")
        print(f"{out.name}: {size:,} bytes; {count} Blood functions")

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", help="Single .blood source containing pub fn main() -> u8")
    parser.add_argument("-o", "--output", required=True)
    parser.add_argument("--blood", default=os.environ.get("BLOOD","blood"))
    parser.add_argument("--llvm", default=os.environ.get("LLVM_BIN"))
    parser.add_argument("--keep-ir", action="store_true")
    parser.add_argument("--fixed16", action="store_true", help="Include pure integer Q16.16 math helpers")
    try:
        build(parser.parse_args())
    except (ValueError, OSError, subprocess.SubprocessError) as e:
        print(f"blood-dos: {e}", file=sys.stderr)
        return 1
    return 0

if __name__ == "__main__":
    sys.exit(main())
