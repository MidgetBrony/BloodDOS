# ABI and constraints

Blood v0.0.26 emits LLVM IR for a 32-bit WebAssembly target. The adapter requires the sole application shard and exact entry signature, removes only target-specific datalayout/triple/features, and changes the entry's calling convention from fastcc to C. The implementation of game and application functions remains compiler-generated. Clang's i386 code16 mode emits 386 instructions with operand/address prefixes; LLD links a flat .COM at offset 0100h, no MZ header.

The SDK injects a single typed extern service into the application's namespace. FFI calls use 32-bit cdecl parameter slots, scalars in EAX on return, little-endian pointers with valid offsets <64 KiB. A static byte slice maps to pointer + 32-bit length, **not** C strings. The ABI is pinned; do not upgrade compiler without checking the IR declarations and actual guest behavior. Path functions copy and NUL-terminate a bounded byte slice.

The loader provides CS/SS and initial SP. Startup normalizes ESP, sets DS/ES=CS, clears BSS, requires at least a 4 KiB margin between image/BSS and stack, and enters Blood. This is a minimum margin, not runtime stack-overflow detection. Normal return and assertion failure restore game-owned IRQ1 and speaker; assertion failure exits with 127, stdout write failure 126, insufficient initial stack 125. Arbitrary crashes, Ctrl-Break, emulator termination or invalid pointers cannot be recovered safely. Avoid DOS calls that can trigger Ctrl-Break while IRQ1 is owned. Do not use BIOS key calls while in the game input mode.

There is no platform runtime, no heap allocator, no full Blood standard library. Link rejects unknown imports and unrecognized sections; successful link is not proof of semantic compatibility. LLVM's hosted codegen can introduce runtime calls or assumptions despite free-standing flags. Use shallow recursion or none, bounded buffers, and actual guest tests. Only simple proven language patterns are supported. No 8086/286, protected mode or physical hardware verification.

## Service API

| Method | Contract |
|---|---|
| write([u8]) | DOS stdout, supports redirection; exits 126 on error/short write |
| put(u32) / read() | DOS char output / echoed char input, low byte; read can invoke DOS Ctrl-C handling |
| key_pending() / key_read() | BIOS console keyboard, 0/1 ready; blocking key read returns ASCII low byte + scan code high byte |
| ticks() | BIOS approximately 18.2 Hz ticks since midnight, resets at midnight |
| arg_len() / arg_byte(index) | Raw PSP command tail including leading spaces; byte or 256 for out of range |
| open([u8]) / create_new([u8]) | Read-only open or exclusive creation (DOS 3+); path 1–127 non-NUL bytes; returns handle >=0, never truncates existing file |
| read_byte(i32) | 0–255 byte, -1 EOF, <=-2 error |
| file_write(handle,[u8]) | Number of bytes actually written; empty write no-op; check count |
| close(i32) | 0 success |
| file errors | -1 reserved for EOF, DOS error N encoded as -(N+1); invalid local arguments -65537 |
| start() / finish() | Enter VGA mode 13h and take IRQ1; restore text mode 03h and IRQ1, stop owned speaker; idempotent |
| keys() | Game-specific mask: left/A 1, right/D 2, Space 4, Esc 8, M 16, R 32; make/break; other keys ignored |
| frame() | Wait two VGA retraces (~35 steps/s at 70 Hz), requires VGA; not a general-purpose timer |
| rect(x,y,w,h,color) | VGA mode 13h opaque rectangle, rejects any rectangle not wholly inside 320x200; color low byte |
| text(col,row,color,[u8]) | BIOS 8x8 glyphs in graphics mode, rejects coordinates outside 40x25, clips text at right edge |
| palette(index,r,g,b) | Set VGA DAC index 0–255; channels low 6 bits, 0–63 |
| tone(divisor) / gate() | PIT channel 2 divisor 1–65535; 0 disables, gate() reads low 2 speaker port bits. Frequency ≈1193182/divisor |
| test_mode() / capture() | Example-only: /T=1, /K=2; capture writes SCREEN.RAW and PALETTE.RAW in current DOS directory. May overwrite; use only isolated test directories. |

VGA calls and direct speaker access assume DOSBox or compatible VGA/PIT hardware. IRQ1 implementation is a deliberately small game controller, not a general keyboard driver. DOS file calls are synchronous. Networking, directory enumeration, mouse, AdLib/Sound Blaster, custom allocators, MZ and compiler-target integration are future work.
