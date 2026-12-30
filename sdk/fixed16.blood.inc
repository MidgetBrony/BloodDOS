// Optional pure-Blood signed Q16.16 fixed-point arithmetic.
// Raw i32, 65536 represents 1.0. No floating point, heap, FFI or OS effects.
// Explicit wrap or saturating arithmetic, never implicit unbounded overflow.
pub const FX16_ONE: i32 = 65536
pub const FX16_MIN: i32 = -2147483647 - 1
pub const FX16_MAX: i32 = 2147483647

@overflow(wrap)
pub fn fx16_from_int(n: i32) -> i32 {
    if n > 32767 { return FX16_MAX }
    if n < -32768 { return FX16_MIN }
    n << 16
}

pub fn fx16_floor(raw: i32) -> i32 { raw >> 16 }
pub fn fx16_trunc(raw: i32) -> i32 { raw / FX16_ONE }

@overflow(wrap)
pub fn fx16_round(raw: i32) -> i32 {
    let v = raw.to_i64()
    if v < 0 { return -(((-v + 32768) >> 16).to_i32()) }
    ((v + 32768) >> 16).to_i32()
}

pub fn fx16_clamp_i64(raw: i64) -> i32 {
    if raw > FX16_MAX.to_i64() { return FX16_MAX }
    if raw < FX16_MIN.to_i64() { return FX16_MIN }
    raw.to_i32()
}

@overflow(wrap)
pub fn fx16_add_wrap(a: i32, b: i32) -> i32 { a + b }
@overflow(wrap)
pub fn fx16_sub_wrap(a: i32, b: i32) -> i32 { a - b }
@overflow(wrap)
pub fn fx16_scale_int_wrap(raw: i32, n: i32) -> i32 { raw * n }
@overflow(wrap)
pub fn fx16_add_sat(a: i32, b: i32) -> i32 { fx16_clamp_i64(a.to_i64() + b.to_i64()) }
@overflow(wrap)
pub fn fx16_sub_sat(a: i32, b: i32) -> i32 { fx16_clamp_i64(a.to_i64() - b.to_i64()) }

// Multiply with full signed product; arithmetic shift rounds toward -infinity.
@overflow(wrap)
pub fn fx16_mul_wrap(a: i32, b: i32) -> i32 { ((a.to_i64()*b.to_i64()) >> 16).to_i32() }
@overflow(wrap)
pub fn fx16_mul_sat(a: i32, b: i32) -> i32 { fx16_clamp_i64((a.to_i64()*b.to_i64()) >> 16) }

@derive(Copy)
pub struct Fx16Division { pub value: i32, pub ok: bool }

// Exact quotient of (a << 16) / b, truncating toward zero, with saturation.
// Long division uses only 32-bit shifts/subtraction, avoiding __divdi3/C runtime.
@overflow(wrap)
pub fn fx16_div_sat(a: i32, b: i32) -> Fx16Division {
    if b == 0 { return Fx16Division { value:0, ok:false } }
    let negative = (a < 0) != (b < 0)
    let numerator = if a < 0 { 0u32 - a.to_u32() } else { a.to_u32() }
    let divisor = if b < 0 { 0u32 - b.to_u32() } else { b.to_u32() }
    let rem: u32 = 0
    let q: u32 = 0
    let wide = false
    for i in 0..48u32 {
        let bit = if i < 32 { (numerator >> (31-i)) & 1 } else {0}
        rem = (rem << 1) | bit
        if q & 0x80000000u32 != 0 { wide = true }
        q <<= 1
        if rem >= divisor { rem -= divisor; q |= 1 }
    }
    if negative {
        if wide || q >= 0x80000000u32 { return Fx16Division {value:FX16_MIN,ok:true} }
        return Fx16Division {value:(0u32-q).to_i32(),ok:true}
    }
    if wide || q > 0x7fffffffu32 { return Fx16Division {value:FX16_MAX,ok:true} }
    Fx16Division {value:q.to_i32(),ok:true}
}

// Wrap the integer texel of a fixed-point coordinate into a power-of-two texture.
// mask must be size-1 (e.g. 63 for a 64-pixel texture).
pub fn fx16_texel_pow2(raw: i32, mask: u32) -> u32 { fx16_floor(raw).to_u32() & mask }
