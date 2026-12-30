# BloodDOS

**A tiny, independent DOS SDK for the Blood programming language.** Compile restricted Blood applications into real-mode, 386+ DOS `.COM` executables. No DOS extender, VM, C runtime or Windows DLLs in the guest.

This started as an experiment with [Blood](https://github.com/anomalyco/blood), an agent-oriented systems language. Instead of waiting for an official DOS target, BloodDOS retargets compiler-generated LLVM IR and links a small DOS/BIOS/VGA bridge. Business/game logic is written in Blood; assembly handles only the hardware and OS boundary.

> Experimental v0.1.0. Not an official Blood target, a full Blood runtime, or an 8086/286 compiler. The initial supported/tested host is Windows x64, guest DOSBox Staging configured as a 386 with 1 MiB memory. Actual hardware and other host platforms are untested.

## Quick start (Windows)

Requirements: Python 3.12+, PowerShell, 7-Zip if using the automatic setup. The toolchain is pinned to Blood **0.0.26 (#2be6ca2d)**, LLVM/Clang **20.1.8** and DOSBox Staging **0.83.1**. The bootstrap downloads official archives, verifies SHA-256 and extracts local tools without running the LLVM installer or changing system PATH. LLVM's download is roughly 368 MiB. The project includes no third-party binaries.

```powershell
git clone https://github.com/MidgetBrony/BloodDOS.git
cd BloodDOS
.\Setup-Windows.ps1
. .\Env-Windows.ps1
python blood-dos.py examples/hello.blood -o build/HELLO.COM
python tests/smoke.py
```

If you already have the tools, skip setup:

```powershell
$env:BLOOD = 'C:\path\to\blood.exe'
$env:LLVM_BIN = 'C:\path\to\LLVM\bin'
$env:DOSBOX = 'C:\path\to\dosbox.exe'
python blood-dos.py examples/breakout.blood -o build/BREAKOUT.COM
& $env:DOSBOX --noprimaryconf --nolocalconf "$(Resolve-Path build/BREAKOUT.COM)"
```

In Breakout: arrows/A/D move, Space serves, M mutes, R restarts, Escape exits. Default DOSBox audio is enabled; the automated smoke suite uses muted audio output, but verifies the actual guest speaker gate. Only mount a dedicated guest directory, never a sensitive host folder. `/T` and `/K` are test modes that write diagnostic captures.

For other hosts, obtain the appropriate tools from upstream. The Python driver uses subprocesses and filesystem paths rather than PowerShell; Linux/macOS have **not** yet been verified. Use `--blood` and `--llvm` to override the paths; `--keep-ir` retains the retargeted IR beside the output. See [ABI](docs/ABI.md) for the supported subset and [agent instructions](AGENTS.md) for coding agents.

## Example

```blood
namespace hello

pub fn main() -> u8 {
    provide { Dos } {
        Dos.write(b"Hello from Blood on DOS!\r\n")
        0
    }
}
```

The driver injects the typed SDK service, creates an isolated Blood package, runs declared VM tests, check and lint, then builds. It does not modify your source file.

```text
Blood source -> Blood compiler (wasm32 LLVM IR)
             -> checked IR adapter -> clang -m16 (i386 ELF object)
             -> ld.lld (.COM origin 0100h, DOS SDK bridge)
             -> native .COM
```

Linker section garbage collection removes unused bridge APIs. The SDK provides console IO, BIOS keyboard input/timer, DOS command tail and safe exclusive file creation/open/read/write/close, VGA 320×200 drawing/color/text, game key state, retrace timing and PC-speaker tones. See the [exact API/ABI contracts](docs/ABI.md).

Use `--fixed16` for the pure Blood [Q16.16 fixed-point module](docs/FIXED16.md), useful for graphics, animation, and systems without hardware floating point.

## Tested examples

| Example | What it exercises |
|---|---|
| hello | Console output / native return |
| fibonacci | Integer logic, input/output, unit tests, invalid input |
| fileio | File create/read/write, no-overwrite, EOF/errors, raw arguments |
| breakout | Original playable VGA Breakout game: bricks/score/lives, keyboard, music, sound effects |
| vga | VGA boundary checks, DAC palette, timer, speaker, automatic cleanup |
| guard | Compiler assertion trap and DOS exit status |
| fixed16 | Optional integer-only Q16.16 arithmetic, rounding and error handling |

The goal is to grow a small DOS-native library, not to pretend the full modern Blood runtime works on DOS. Missing runtime primitives are rejected by the builder. See [test results](docs/TEST-RESULTS.md).

## Roadmap

- General keyboard/mouse, text mode widgets and file enumeration.
- AdLib/Sound Blaster library and sprites/tiles.
- DOS packet driver networking and MQTT (separate from hosted MQTT).
- Memory management, relocatable MZ support, alternative host builds and physical 386/486 testing.
- Investigate a first-class Blood DOS codegen target upstream.

Contributions welcome. Start with [AGENTS.md](AGENTS.md) (also linked from [AGENT.MD](AGENT.MD)). MIT license applies to this original SDK code and examples; Blood, LLVM and DOSBox Staging remain external dependencies under their own licenses.
