# v0.1.0 validation

2026-12-30, Windows x64, official Blood 0.0.26 #2be6ca2d, Clang/LLVM 20.1.8, DOSBox Staging 0.83.1 (386 normal core, 1 MiB configured guest RAM). Bootstrap tested using cached official archives: verified SHA-256, extracted project-local tools, ran full smoke suite from the extracted tools. Fresh internet download path not re-exercised.

- Five host IR adapter guard tests passed.
- Seven Blood VM tests passed (1 Fibonacci + 6 Breakout). All six examples passed Blood check and lint, zero lint findings.
- Six COM programs built. DOSBox smoke: hello output, 11 Fibonacci inputs and exit statuses, file round trip/EOF/exclusive creation and invalid paths/handles, command tail, VGA rendering/rectangle edge rejection/DAC palette, timer progression, speaker gating, normal cleanup, dynamic assertion failure exit 127.
- Separate Windows integration script targeted only its own DOSBox SDL window. Actual guest make/break input, left/right, Space, M, Escape and guest mute/gate assertions passed; a WAV capture was created with host audio muted by SDL dummy driver. BIOS generic key_ready/read calls are not separately exercised by the automatic smoke test.

| Program | Disk size |
|---|---:|
| HELLO.COM | 402 bytes |
| FIB.COM | 904 bytes |
| FILEIO.COM | 1,314 bytes |
| BREAKOUT.COM | 6,304 bytes |
| VGA.COM | 1,240 bytes |
| GUARD.COM | 334 bytes |

These are executable sizes, not memory-usage measurements. 1 MiB is the emulator configuration, not an assertion of actual program memory consumption. Tests do not establish physical machine compatibility, general Blood runtime support, or support for 8086/286, Linux/macOS builds, multitasking, networking, allocator or sound cards.

Reproduce with `python tests/test_adapter.py`, `python tests/smoke.py` and (Windows) `python tests/keyboard-win.py`. The latter generates a directory and WAV in ignored build/, and uses a separately launched emulator process. No personal files or credentials are necessary for builds.

## Fixed16 SDK module (2026-12-30)

Optional --fixed16 module: FIXED.COM 932 bytes, 15 Blood functions, no floating-point instructions in retargeted IR and no new unresolved runtime dependencies. Four VM test groups include 1,000 deterministic division pairs checked against reference signed 64-bit quotient, edge rounding, saturation, wrap, and zero denominator. Actual DOSBox runtime operands via PSP argument, multiply/divide/negative rounding/overflow/texture indexing passed. All seven SDK COM examples, 11 Fibonacci guest cases, file I/O, VGA and speaker, assertion exit and host adapter guards passed. Existing six example binary sizes unchanged. No physical hardware claim.
