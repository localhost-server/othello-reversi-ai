//! 12-Stage N-Tuple Pattern Neural Network (Logistello/Edax-style sparse linear NNUE)
//! for the **Omni** Othello engine.
//!
//! 8 classic pattern families (30 symmetric board instances) + global mobility/parity/stability
//! linear features across 12 fine 4-ply game-stage buckets, quantized to i16 (scale = 64 per disc).

use std::sync::OnceLock;

pub const NUM_STAGES: usize = 12;
pub const WEIGHT_SCALE: f32 = 64.0;

pub const SIZE_C3X3: usize = 19_683;   // 3^9
pub const SIZE_EDGE2X: usize = 59_049; // 3^10
pub const SIZE_ROW2: usize = 6_561;    // 3^8
pub const SIZE_ROW3: usize = 6_561;    // 3^8
pub const SIZE_ROW4: usize = 6_561;    // 3^8
pub const SIZE_DIAG8: usize = 6_561;   // 3^8
pub const SIZE_DIAG7: usize = 2_187;   // 3^7
pub const SIZE_DIAG6: usize = 729;     // 3^6
pub const SIZE_C2X5: usize = 59_049;   // 3^10 (Edax Corner 2x5 block, 8 dihedral orientations)
pub const SIZE_DIAG5: usize = 243;     // 3^5
pub const SIZE_DIAG4: usize = 81;      // 3^4
pub const SIZE_SCALARS: usize = 6;     // bias, my_mob, opp_mob, pot_diff, parity, stable_diff
pub const NUM_FEATURES: usize = 46;    // 30 base + 8 Corner2x5 + 4 Diag5 + 4 Diag4

pub const OFF_C3X3: usize = 0;
pub const OFF_EDGE2X: usize = OFF_C3X3 + SIZE_C3X3;
pub const OFF_ROW2: usize = OFF_EDGE2X + SIZE_EDGE2X;
pub const OFF_ROW3: usize = OFF_ROW2 + SIZE_ROW2;
pub const OFF_ROW4: usize = OFF_ROW3 + SIZE_ROW3;
pub const OFF_DIAG8: usize = OFF_ROW4 + SIZE_ROW4;
pub const OFF_DIAG7: usize = OFF_DIAG8 + SIZE_DIAG8;
pub const OFF_DIAG6: usize = OFF_DIAG7 + SIZE_DIAG7;
pub const OFF_C2X5: usize = OFF_DIAG6 + SIZE_DIAG6;
pub const OFF_DIAG5: usize = OFF_C2X5 + SIZE_C2X5;
pub const OFF_DIAG4: usize = OFF_DIAG5 + SIZE_DIAG5;
pub const OFF_SCALARS: usize = OFF_DIAG4 + SIZE_DIAG4;
pub const STAGE_STRIDE: usize = OFF_SCALARS + SIZE_SCALARS; // 167,271
pub const TOTAL_WEIGHTS: usize = NUM_STAGES * STAGE_STRIDE; // 2,007,252

pub const CORNER_3X3: [[u8; 9]; 4] = [
    [0, 1, 2, 8, 9, 10, 16, 17, 18],
    [7, 6, 5, 15, 14, 13, 23, 22, 21],
    [56, 57, 58, 48, 49, 50, 40, 41, 42],
    [63, 62, 61, 55, 54, 53, 47, 46, 45],
];

pub const EDGE_2X: [[u8; 10]; 4] = [
    [0, 1, 2, 3, 4, 5, 6, 7, 9, 14],
    [56, 57, 58, 59, 60, 61, 62, 63, 49, 54],
    [0, 8, 16, 24, 32, 40, 48, 56, 9, 49],
    [7, 15, 23, 31, 39, 47, 55, 63, 14, 54],
];

pub const ROW2: [[u8; 8]; 4] = [
    [8, 9, 10, 11, 12, 13, 14, 15],
    [48, 49, 50, 51, 52, 53, 54, 55],
    [1, 9, 17, 25, 33, 41, 49, 57],
    [6, 14, 22, 30, 38, 46, 54, 62],
];

pub const ROW3: [[u8; 8]; 4] = [
    [16, 17, 18, 19, 20, 21, 22, 23],
    [40, 41, 42, 43, 44, 45, 46, 47],
    [2, 10, 18, 26, 34, 42, 50, 58],
    [5, 13, 21, 29, 37, 45, 53, 61],
];

pub const ROW4: [[u8; 8]; 4] = [
    [24, 25, 26, 27, 28, 29, 30, 31],
    [32, 33, 34, 35, 36, 37, 38, 39],
    [3, 11, 19, 27, 35, 43, 51, 59],
    [4, 12, 20, 28, 36, 44, 52, 60],
];

pub const DIAG8: [[u8; 8]; 2] = [
    [0, 9, 18, 27, 36, 45, 54, 63],
    [7, 14, 21, 28, 35, 42, 49, 56],
];

pub const DIAG7: [[u8; 7]; 4] = [
    [1, 10, 19, 28, 37, 46, 55],
    [8, 17, 26, 35, 44, 53, 62],
    [6, 13, 20, 27, 34, 41, 48],
    [15, 22, 29, 36, 43, 50, 57],
];

pub const DIAG6: [[u8; 6]; 4] = [
    [2, 11, 20, 29, 38, 47],
    [16, 25, 34, 43, 52, 61],
    [5, 12, 19, 26, 33, 40],
    [23, 30, 37, 44, 51, 58],
];

/// Edax Corner 2x5 block (8 chiral orientations covering corner, C/A/B edges, X-square & inner row 2).
pub const CORNER_2X5: [[u8; 10]; 8] = [
    [0, 1, 2, 3, 4, 8, 9, 10, 11, 12],
    [0, 8, 16, 24, 32, 1, 9, 17, 25, 33],
    [7, 6, 5, 4, 3, 15, 14, 13, 12, 11],
    [7, 15, 23, 31, 39, 6, 14, 22, 30, 38],
    [56, 57, 58, 59, 60, 48, 49, 50, 51, 52],
    [56, 48, 40, 32, 24, 57, 49, 41, 33, 25],
    [63, 62, 61, 60, 59, 55, 54, 53, 52, 51],
    [63, 55, 47, 39, 31, 62, 54, 46, 38, 30],
];

pub const DIAG5: [[u8; 5]; 4] = [
    [3, 12, 21, 30, 39],
    [24, 33, 42, 51, 60],
    [4, 11, 18, 25, 32],
    [31, 38, 45, 52, 59],
];

pub const DIAG4: [[u8; 4]; 4] = [
    [3, 10, 17, 24],
    [4, 13, 22, 31],
    [32, 41, 50, 59],
    [39, 46, 53, 60],
];

#[inline(always)]
pub fn stage_for_discs(total_discs: i32) -> usize {
    match total_discs {
        0..=11 => 0,
        12..=15 => 1,
        16..=19 => 2,
        20..=23 => 3,
        24..=27 => 4,
        28..=31 => 5,
        32..=35 => 6,
        36..=39 => 7,
        40..=43 => 8,
        44..=47 => 9,
        48..=51 => 10,
        _ => 11,
    }
}

/// Precomputed base-3 LUT for 8-bit row masks: bit k (0..8) maps to 3^(7-k).
const POW3_LUT: [u16; 256] = {
    let mut lut = [0u16; 256];
    let p3: [u16; 8] = [2187, 729, 243, 81, 27, 9, 3, 1];
    let mut m = 0usize;
    while m < 256 {
        let mut s = 0u16;
        let mut k = 0usize;
        while k < 8 {
            if ((m >> k) & 1) != 0 {
                s += p3[k];
            }
            k += 1;
        }
        lut[m] = s;
        m += 1;
    }
    lut
};

/// O(1) horizontal 8-square row index (bit-for-bit identical to `pat_idx` on `[shift..shift+8]`).
#[inline(always)]
fn row8_idx(me: u64, opp: u64, shift: u32) -> usize {
    let m = ((me >> shift) & 0xFF) as usize;
    let o = ((opp >> shift) & 0xFF) as usize;
    6560usize - 2 * (POW3_LUT[m] as usize) - (POW3_LUT[o] as usize)
}

/// Branchless base-3 index for a pattern: me = 0, opp = 1, empty = 2.
#[inline(always)]
pub fn pat_idx<const N: usize>(me: u64, opp: u64, sqs: &[u8; N]) -> usize {
    let mut idx = 0usize;
    let mut i = 0usize;
    while i < N {
        let s = sqs[i];
        let mb = (me >> s) & 1;
        let ob = (opp >> s) & 1;
        let v = (2 - (mb << 1) - ob) as usize;
        idx = idx * 3 + v;
        i += 1;
    }
    idx
}

/// Extract all 46 pattern indices into a fixed stack array (zero heap allocation).
#[inline(always)]
pub fn extract_features(me: u64, opp: u64, out: &mut [usize; NUM_FEATURES]) {
    let mut k = 0;
    for p in &CORNER_3X3 {
        out[k] = OFF_C3X3 + pat_idx(me, opp, p);
        k += 1;
    }
    for p in &EDGE_2X {
        out[k] = OFF_EDGE2X + pat_idx(me, opp, p);
        k += 1;
    }
    // Horizontal rows use O(1) POW3_LUT; vertical rows use branchless pat_idx
    out[k] = OFF_ROW2 + row8_idx(me, opp, 8); k += 1;
    out[k] = OFF_ROW2 + row8_idx(me, opp, 48); k += 1;
    out[k] = OFF_ROW2 + pat_idx(me, opp, &ROW2[2]); k += 1;
    out[k] = OFF_ROW2 + pat_idx(me, opp, &ROW2[3]); k += 1;

    out[k] = OFF_ROW3 + row8_idx(me, opp, 16); k += 1;
    out[k] = OFF_ROW3 + row8_idx(me, opp, 40); k += 1;
    out[k] = OFF_ROW3 + pat_idx(me, opp, &ROW3[2]); k += 1;
    out[k] = OFF_ROW3 + pat_idx(me, opp, &ROW3[3]); k += 1;

    out[k] = OFF_ROW4 + row8_idx(me, opp, 24); k += 1;
    out[k] = OFF_ROW4 + row8_idx(me, opp, 32); k += 1;
    out[k] = OFF_ROW4 + pat_idx(me, opp, &ROW4[2]); k += 1;
    out[k] = OFF_ROW4 + pat_idx(me, opp, &ROW4[3]); k += 1;

    for p in &DIAG8 {
        out[k] = OFF_DIAG8 + pat_idx(me, opp, p);
        k += 1;
    }
    for p in &DIAG7 {
        out[k] = OFF_DIAG7 + pat_idx(me, opp, p);
        k += 1;
    }
    for p in &DIAG6 {
        out[k] = OFF_DIAG6 + pat_idx(me, opp, p);
        k += 1;
    }
    for p in &CORNER_2X5 {
        out[k] = OFF_C2X5 + pat_idx(me, opp, p);
        k += 1;
    }
    for p in &DIAG5 {
        out[k] = OFF_DIAG5 + pat_idx(me, opp, p);
        k += 1;
    }
    for p in &DIAG4 {
        out[k] = OFF_DIAG4 + pat_idx(me, opp, p);
        k += 1;
    }
}

/// Symmetric twin index inside a single pattern family (used for weight-tying during training).
pub fn mirror_feature(feat_offset: usize) -> usize {
    if feat_offset < OFF_EDGE2X {
        // 3x3 transpose: (0,1,2, 3,4,5, 6,7,8) -> (0,3,6, 1,4,7, 2,5,8)
        let mut x = feat_offset - OFF_C3X3;
        let mut d = [0usize; 9];
        for i in (0..9).rev() { d[i] = x % 3; x /= 3; }
        let m = [d[0], d[3], d[6], d[1], d[4], d[7], d[2], d[5], d[8]];
        let mut y = 0usize;
        for &v in &m { y = y * 3 + v; }
        OFF_C3X3 + y
    } else if feat_offset < OFF_ROW2 {
        // Edge+2X horizontal reverse: (0..7, 8, 9) -> (7..0, 9, 8)
        let mut x = feat_offset - OFF_EDGE2X;
        let mut d = [0usize; 10];
        for i in (0..10).rev() { d[i] = x % 3; x /= 3; }
        let m = [d[7], d[6], d[5], d[4], d[3], d[2], d[1], d[0], d[9], d[8]];
        let mut y = 0usize;
        for &v in &m { y = y * 3 + v; }
        OFF_EDGE2X + y
    } else if feat_offset < OFF_DIAG7 {
        // 8-square line reverse (ROW2, ROW3, ROW4, DIAG8)
        let base = if feat_offset < OFF_ROW3 {
            OFF_ROW2
        } else if feat_offset < OFF_ROW4 {
            OFF_ROW3
        } else if feat_offset < OFF_DIAG8 {
            OFF_ROW4
        } else {
            OFF_DIAG8
        };
        let mut x = feat_offset - base;
        let mut d = [0usize; 8];
        for i in (0..8).rev() { d[i] = x % 3; x /= 3; }
        let mut y = 0usize;
        for i in (0..8).rev() { y = y * 3 + d[i]; }
        base + y
    } else if feat_offset < OFF_DIAG6 {
        let mut x = feat_offset - OFF_DIAG7;
        let mut d = [0usize; 7];
        for i in (0..7).rev() { d[i] = x % 3; x /= 3; }
        let mut y = 0usize;
        for i in (0..7).rev() { y = y * 3 + d[i]; }
        OFF_DIAG7 + y
    } else if feat_offset < OFF_C2X5 {
        let mut x = feat_offset - OFF_DIAG6;
        let mut d = [0usize; 6];
        for i in (0..6).rev() { d[i] = x % 3; x /= 3; }
        let mut y = 0usize;
        for i in (0..6).rev() { y = y * 3 + d[i]; }
        OFF_DIAG6 + y
    } else if feat_offset < OFF_DIAG5 {
        // CORNER_2X5 is chiral (all 8 reflected/rotated views are already extracted)
        feat_offset
    } else if feat_offset < OFF_DIAG4 {
        let mut x = feat_offset - OFF_DIAG5;
        let mut d = [0usize; 5];
        for i in (0..5).rev() { d[i] = x % 3; x /= 3; }
        let mut y = 0usize;
        for i in (0..5).rev() { y = y * 3 + d[i]; }
        OFF_DIAG5 + y
    } else if feat_offset < OFF_SCALARS {
        let mut x = feat_offset - OFF_DIAG4;
        let mut d = [0usize; 4];
        for i in (0..4).rev() { d[i] = x % 3; x /= 3; }
        let mut y = 0usize;
        for i in (0..4).rev() { y = y * 3 + d[i]; }
        OFF_DIAG4 + y
    } else {
        feat_offset
    }
}

/// Color-inversion twin inside a single pattern family (swaps `me=0` <-> `opp=1`, keeping `empty=2`).
/// Used for exact Edax/Logistello anti-symmetric weight tying: `w[swap01(f)] = -w[f]`.
pub fn swap01_feature(feat_offset: usize) -> usize {
    let (base, len) = if feat_offset < OFF_EDGE2X {
        (OFF_C3X3, 9)
    } else if feat_offset < OFF_ROW2 {
        (OFF_EDGE2X, 10)
    } else if feat_offset < OFF_ROW3 {
        (OFF_ROW2, 8)
    } else if feat_offset < OFF_ROW4 {
        (OFF_ROW3, 8)
    } else if feat_offset < OFF_DIAG8 {
        (OFF_ROW4, 8)
    } else if feat_offset < OFF_DIAG7 {
        (OFF_DIAG8, 8)
    } else if feat_offset < OFF_DIAG6 {
        (OFF_DIAG7, 7)
    } else if feat_offset < OFF_C2X5 {
        (OFF_DIAG6, 6)
    } else if feat_offset < OFF_DIAG5 {
        (OFF_C2X5, 10)
    } else if feat_offset < OFF_DIAG4 {
        (OFF_DIAG5, 5)
    } else if feat_offset < OFF_SCALARS {
        (OFF_DIAG4, 4)
    } else {
        return feat_offset;
    };
    let mut x = feat_offset - base;
    let mut d = [0usize; 10];
    for i in (0..len).rev() {
        let v = x % 3;
        d[i] = match v {
            0 => 1,
            1 => 0,
            _ => 2,
        };
        x /= 3;
    }
    let mut y = 0usize;
    for i in 0..len {
        y = y * 3 + d[i];
    }
    base + y
}

static EMBEDDED_RAW: &[u8] = include_bytes!("pattern_weights.bin");
static WEIGHTS: OnceLock<Vec<i16>> = OnceLock::new();

#[inline]
pub fn get_weights() -> Option<&'static [i16]> {
    let w = WEIGHTS.get_or_init(|| {
        if EMBEDDED_RAW.len() != TOTAL_WEIGHTS * 2 {
            return Vec::new();
        }
        let mut out = Vec::with_capacity(TOTAL_WEIGHTS);
        for chunk in EMBEDDED_RAW.chunks_exact(2) {
            out.push(i16::from_le_bytes([chunk[0], chunk[1]]));
        }
        out
    });
    if w.len() == TOTAL_WEIGHTS {
        Some(w.as_slice())
    } else {
        None
    }
}

/// Evaluate a position with the trained 6-stage N-Tuple Neural Network.
/// Returns score in centidisc-like units (1 disc = 100 cp, matching Omni's search scale).
#[inline]
pub fn evaluate_nnue(
    me: u64,
    opp: u64,
    total_discs: i32,
    my_mob: i32,
    opp_mob: i32,
    pot_diff: i32,
    parity_sign: i32,
    stable_diff: i32,
) -> Option<i32> {
    let w = get_weights()?;
    let stage = stage_for_discs(total_discs);
    let base = stage * STAGE_STRIDE;
    let sw = &w[base..base + STAGE_STRIDE];

    let mut feats = [0usize; NUM_FEATURES];
    extract_features(me, opp, &mut feats);

    let mut sum = 0i32;
    let mut i = 0;
    while i < NUM_FEATURES {
        sum += sw[feats[i]] as i32;
        i += 1;
    }

    let sb = OFF_SCALARS;
    sum += sw[sb] as i32;
    sum += (sw[sb + 1] as i32) * my_mob;
    sum += (sw[sb + 2] as i32) * opp_mob;
    sum += (sw[sb + 3] as i32) * pot_diff;
    sum += (sw[sb + 4] as i32) * parity_sign;
    sum += (sw[sb + 5] as i32) * stable_diff;

    // Convert from scale=64/disc to centidiscs (100/disc), clamped cleanly below EXACT_WIN_BASE
    Some(((sum as i64 * 100) / 64).clamp(-6400, 6400) as i32)
}
