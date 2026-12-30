# Agent instructions: BloodDOS

BloodDOS is an independent experimental SDK targeting real-mode **386+ DOS .COM**, not an official Blood backend. Keep the project small, fully reproducible and public-safe.

For fixed-point math use `sdk/fixed16.blood.inc` (`--fixed16`) and its documented wrapping/saturation rules. Do not add hosted runtime imports or float instructions to this integer-only module. Test edge cases and real DOS runtime operands.

## Before changing code
- Read the official [Blood agent skill](https://github.com/anomalyco/blood/blob/v0.0.26/skills/blood/SKILL.md) at the exact compiler snapshot (v0.0.26, #2be6ca2d). Locate it in the release/repo; do not invent syntax.
- Inspect with `blood pkg search <keyword>`, `blood map --sig '<pattern>'`, `blood show --sig <symbol>`, and `blood guide`. Existing hosted services may not work under DOS.
- Read README.md and docs/ABI.md. Verify whether the requested feature needs new assembly, new Blood logic, or a hosted runtime dependency.

## Workflow
1. Write logic in Blood, keep assembly for DOS/BIOS/port I/O only. Use the injected typed `Dos` effect.
2. For compiler API changes, confirm actual emitted IR and x86 assembly; never silently widen the symbol allowlist or strip checks to get a build.
3. Run `python blood-dos.py examples/hello.blood -o build/HELLO.COM` and `python tests/smoke.py`. The driver runs VM unit tests when declared, check and lint before link. Test new APIs in DOSBox, including errors and cleanup.
4. Add a regression case and update docs and test results; state what hardware or platform remains untested.
5. Keep host tooling, downloads, local paths, credentials and personal data out of git. Do not publish upstream compiler binaries or other third-party artifacts. Do not claim 8086/286, general Blood runtime, or guaranteed real hardware support.

## Boundaries
- Scalar integers, booleans, plain Copy structs, static byte slices, loops; no allocator, OS stdlib, exceptions, threads, network, TLS or DPMI runtime.
- Maintain cdecl 32-bit argument slots, 16-bit real-mode addresses (DS=CS); no segment-crossing buffers. Preserve callee-saved registers and DS/ES.
- Preserve assertion/IO error exits, minimum stack margin and IRQ/speaker cleanup.
- Do not override another machine's DOSBox configuration or mount personal folders in tests.
