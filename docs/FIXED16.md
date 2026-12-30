# Fixed-point arithmetic (Q16.16)

Enable the optional SDK module with:

```powershell
python blood-dos.py examples/fixed16.blood --fixed16 -o build/FIXED.COM
```

In DOSBox, run `FIXED.COM 3`; the example validates runtime operands and exits 0.
The compiler also executes the declared Blood VM tests. The module is injected
into the same namespace as your program, like the DOS effect declaration.
It is independent of DOS I/O and can be included in another Blood package
by copying/importing the pure functions from `sdk/fixed16.blood.inc`
(with the appropriate namespace). Unused code is not linked.

## Representation and contracts

A fixed-point value is a signed i32 with 16 fractional bits. Divide the raw
value by 65536 to interpret it: 0x00018000 = 1.5, -32768 = -0.5. Range:
-32768 through 32767.9999847412109375, resolution 1/65536. The implementation
uses integer arithmetic only; no floating point, heap, FFI or C runtime.

| API | Behavior |
|---|---|
| FX16_ONE, FX16_MIN, FX16_MAX | Raw constants 65536, -2147483648, 2147483647 |
| fx16_from_int(n) | Encode integer, saturate outside representable range |
| fx16_floor(raw) | Round down to integer, including negative fractions |
| fx16_trunc(raw) | Truncate toward zero |
| fx16_round(raw) | Nearest integer, ties away from zero |
| fx16_add_wrap(a,b), fx16_sub_wrap(a,b) | Fast signed wrapping addition/subtraction |
| fx16_scale_int_wrap(raw,n) | Multiply raw value by ordinary integer, wraps |
| fx16_add_sat(a,b), fx16_sub_sat(a,b) | Signed saturating arithmetic |
| fx16_mul_wrap(a,b), fx16_mul_sat(a,b) | Full signed product shifted by 16; rounds down, then wraps/saturates |
| fx16_div_sat(a,b) -> Fx16Division | Exact integer quotient of a*65536/b, truncates toward zero, saturates on overflow; ok=false,value=0 only on divide by zero |
| fx16_texel_pow2(raw,mask) | Floor and mask, e.g. mask=63 for 64-wide repeating textures |
| fx16_clamp_i64(raw) | Saturate a signed i64 intermediate to raw i32 |

Division uses a small integer long-division loop, not 64-bit runtime division.
Its cost is higher than addition/multiplication; compute reciprocals or steps
outside pixel loops. Q16.16 is not a replacement for floats when range,
precision, and interpolation errors matter. Guard bounds and benchmark the
specific target. For negative texel coordinates, floor rather than truncate.

## Example

```blood
let x = fx16_add_wrap(fx16_from_int(12), FX16_ONE / 2)
let step = FX16_ONE / 4
let next = fx16_add_wrap(x, step)
let texel = fx16_texel_pow2(next, 63)
assert texel == 12
```

Use saturating arithmetic at external/data-validation boundaries. Wrapping
operations are useful for bounded raster coordinates, phase accumulators and
power-of-two texture addressing. For example, a wall column can advance a
single raw phase by a precomputed fixed-point step per pixel, avoiding float
division and rounding in the hot loop.

Verified in the pinned Blood VM and real-mode 386 DOSBox COM build, including
negative values, min/max, divide-by-zero, and 1000 deterministic division
cases checked against an independent signed 64-bit quotient in VM tests.
No physical hardware or cycle-count claims.
