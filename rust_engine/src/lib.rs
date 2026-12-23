pub mod patterns;

use std::cell::RefCell;
use std::sync::atomic::{AtomicBool, AtomicI32, AtomicU64, AtomicUsize, Ordering};
use std::sync::OnceLock;
use std::time::{Duration, Instant};

const NOT_A_FILE: u64 = 0xFEFE_FEFE_FEFE_FEFE;
const NOT_H_FILE: u64 = 0x7F7F_7F7F_7F7F_7F7F;
const CORNERS_MASK: u64 = 0x8100_0000_0000_0081;
const EDGE_TB: u64 = 0xFF00_0000_0000_00FF;
const EDGE_LR: u64 = 0x8181_8181_8181_8181;
const EDGE_ALL: u64 = EDGE_TB | EDGE_LR;
const SWEET16_MASK: u64 = 0x0000_3C3C_3C3C_0000;
const INNER4_MASK: u64 = 0x0000_0018_1800_0000;

const QUAD_MASKS: [u64; 4] = [
    0x0000_0000_0F0F_0F0F, // NW (A1..D4)
    0x0000_0000_F0F0_F0F0, // NE (E1..H4)
    0x0F0F_0F0F_0000_0000, // SW (A5..D8)
    0xF0F0_F0F0_0000_0000, // SE (E5..H8)
];

const INF: i32 = 10_000_000;
const EXACT_WIN_BASE: i32 = 500_000;

const EVAL_V2_SALT: u64 = 0x55AA_33CC_9966_F00F;
const EVAL_OMNI_SALT: u64 = 0x9933_CC66_AA55_11EE;
const EXACT_SALT: u64 = 0xA5A5_5A5A_1234_5678;

const POS_WEIGHTS: [i32; 64] = [
    140, -30,  22,   6,   6,  22, -30, 140,
    -30, -55,  -6,  -5,  -5,  -6, -55, -30,
     22,  -6,  16,   3,   3,  16,  -6,  22,
      6,  -5,   3,   3,   3,   3,  -5,   6,
      6,  -5,   3,   3,   3,   3,  -5,   6,
     22,  -6,  16,   3,   3,  16,  -6,  22,
    -30, -55,  -6,  -5,  -5,  -6, -55, -30,
    140, -30,  22,   6,   6,  22, -30, 140,
];

/// Precomputed NW-SE diagonal masks (r - c = k - 7, k in 0..15)
const DIAG1_MASKS: [u64; 15] = {
    let mut masks = [0u64; 15];
    let mut r = 0usize;
    while r < 8 {
        let mut c = 0usize;
        while c < 8 {
            let idx = r + 7 - c;
            masks[idx] |= 1u64 << (r * 8 + c);
            c += 1;
        }
        r += 1;
    }
    masks
};

/// Precomputed NE-SW anti-diagonal masks (r + c = k, k in 0..15)
const DIAG2_MASKS: [u64; 15] = {
    let mut masks = [0u64; 15];
    let mut r = 0usize;
    while r < 8 {
        let mut c = 0usize;
        while c < 8 {
            let idx = r + c;
            masks[idx] |= 1u64 << (r * 8 + c);
            c += 1;
        }
        r += 1;
    }
    masks
};

/// Quadrant index (0..3) for each square 0..63
const SQ_QUAD: [usize; 64] = {
    let mut q = [0usize; 64];
    let mut sq = 0usize;
    while sq < 64 {
        let r = sq / 8;
        let c = sq % 8;
        q[sq] = (if r >= 4 { 2 } else { 0 }) | (if c >= 4 { 1 } else { 0 });
        sq += 1;
    }
    q
};

#[repr(C)]
#[derive(Debug, Default, Clone, Copy)]
pub struct OeSearchResult {
    pub best_move: i32,
    pub score_cp: i32,
    pub exact_diff: i32,
    pub is_exact: i32,
    pub depth_reached: i32,
    pub nodes_searched: i64,
}

#[inline(always)]
fn shift_e(b: u64) -> u64 { (b & NOT_H_FILE) << 1 }
#[inline(always)]
fn shift_w(b: u64) -> u64 { (b & NOT_A_FILE) >> 1 }
#[inline(always)]
fn shift_s(b: u64) -> u64 { b << 8 }
#[inline(always)]
fn shift_n(b: u64) -> u64 { b >> 8 }
#[inline(always)]
fn shift_se(b: u64) -> u64 { (b & NOT_H_FILE) << 9 }
#[inline(always)]
fn shift_sw(b: u64) -> u64 { (b & NOT_A_FILE) << 7 }
#[inline(always)]
fn shift_ne(b: u64) -> u64 { (b & NOT_H_FILE) >> 7 }
#[inline(always)]
fn shift_nw(b: u64) -> u64 { (b & NOT_A_FILE) >> 9 }

#[inline(always)]
fn adj8(b: u64) -> u64 {
    let lr = shift_e(b) | shift_w(b);
    let b_lr = b | lr;
    lr | shift_n(b_lr) | shift_s(b_lr)
}

#[inline(always)]
fn dir_moves(me: u64, opp: u64, empty: u64, sh: fn(u64) -> u64) -> u64 {
    let mut m = sh(me) & opp;
    m |= sh(m) & opp;
    m |= sh(m) & opp;
    m |= sh(m) & opp;
    m |= sh(m) & opp;
    m |= sh(m) & opp;
    sh(m) & empty
}

#[inline]
pub fn legal_moves(me: u64, opp: u64) -> u64 {
    let empty = !(me | opp);
    dir_moves(me, opp, empty, shift_e)
        | dir_moves(me, opp, empty, shift_w)
        | dir_moves(me, opp, empty, shift_n)
        | dir_moves(me, opp, empty, shift_s)
        | dir_moves(me, opp, empty, shift_ne)
        | dir_moves(me, opp, empty, shift_nw)
        | dir_moves(me, opp, empty, shift_se)
        | dir_moves(me, opp, empty, shift_sw)
}

/// Branchless Dumb7Fill directional flip generator (6 shifts, zero loop branches).
#[inline(always)]
fn dir_flips_fast(sq_bit: u64, me: u64, opp: u64, sh: fn(u64) -> u64) -> u64 {
    let mut f = sh(sq_bit) & opp;
    f |= sh(f) & opp;
    f |= sh(f) & opp;
    f |= sh(f) & opp;
    f |= sh(f) & opp;
    f |= sh(f) & opp;
    if (sh(f) & me) != 0 { f } else { 0 }
}

/// Fast flip computation given a single empty square bit.
#[inline(always)]
fn calc_flips_bit(me: u64, opp: u64, bit: u64) -> u64 {
    dir_flips_fast(bit, me, opp, shift_e)
        | dir_flips_fast(bit, me, opp, shift_w)
        | dir_flips_fast(bit, me, opp, shift_n)
        | dir_flips_fast(bit, me, opp, shift_s)
        | dir_flips_fast(bit, me, opp, shift_ne)
        | dir_flips_fast(bit, me, opp, shift_nw)
        | dir_flips_fast(bit, me, opp, shift_se)
        | dir_flips_fast(bit, me, opp, shift_sw)
}

#[inline]
pub fn calc_flips(me: u64, opp: u64, sq: i32) -> u64 {
    if !(0..64).contains(&sq) {
        return 0;
    }
    let bit = 1u64 << sq;
    if ((me | opp) & bit) != 0 {
        return 0;
    }
    calc_flips_bit(me, opp, bit)
}

/// Exact 4-axis unflippable disc propagation (corners + full rows/cols/diagonals).
fn stable_discs(p: u64, occ: u64) -> u64 {
    // Fast skip: a player with zero corners cannot have a stable disc until >= 22 discs fill 4 intersecting axes
    if (p & CORNERS_MASK) == 0 && occ.count_ones() < 22 {
        return 0;
    }
    let mut full_h = 0u64;
    for r in 0..8 {
        let mask = 0xFFu64 << (r * 8);
        if (occ & mask) == mask {
            full_h |= mask;
        }
    }
    let mut full_v = 0u64;
    for c in 0..8 {
        let mask = 0x0101_0101_0101_0101u64 << c;
        if (occ & mask) == mask {
            full_v |= mask;
        }
    }
    let mut full_d1 = 0u64;
    for &mask in &DIAG1_MASKS {
        if (occ & mask) == mask {
            full_d1 |= mask;
        }
    }
    let mut full_d2 = 0u64;
    for &mask in &DIAG2_MASKS {
        if (occ & mask) == mask {
            full_d2 |= mask;
        }
    }

    let mut stable = p & (CORNERS_MASK | (full_h & full_v & full_d1 & full_d2));
    if stable == 0 {
        return 0;
    }

    for _ in 0..7 {
        let h_ok = full_h | EDGE_LR | shift_e(stable) | shift_w(stable);
        let v_ok = full_v | EDGE_TB | shift_n(stable) | shift_s(stable);
        let d1_ok = full_d1 | EDGE_ALL | shift_nw(stable) | shift_se(stable);
        let d2_ok = full_d2 | EDGE_ALL | shift_ne(stable) | shift_sw(stable);
        let next = stable | (p & h_ok & v_ok & d1_ok & d2_ok);
        if next == stable {
            break;
        }
        stable = next;
    }
    stable
}

#[inline]
pub fn potential_mobility_diff(me: u64, opp: u64) -> i32 {
    let empty = !(me | opp);
    (adj8(opp) & empty).count_ones() as i32 - (adj8(me) & empty).count_ones() as i32
}

#[inline]
pub fn stable_disc_diff(me: u64, opp: u64) -> i32 {
    let occ = me | opp;
    stable_discs(me, occ).count_ones() as i32 - stable_discs(opp, occ).count_ones() as i32
}

/// Neural N-Tuple Pattern Evaluator for **Omni** (647,388 self-play trained weights).
pub fn evaluate_omni(me: u64, opp: u64) -> i32 {
    let occ = me | opp;
    let total_discs = occ.count_ones() as i32;
    let empty_cnt = 64 - total_discs;

    let my_moves = legal_moves(me, opp);
    let opp_moves = legal_moves(opp, me);
    if my_moves == 0 && opp_moves == 0 {
        return exact_to_score(me.count_ones() as i32 - opp.count_ones() as i32);
    }

    let my_mob = my_moves.count_ones() as i32;
    let opp_mob = opp_moves.count_ones() as i32;
    let empty = !occ;
    let pot_diff = (adj8(opp) & empty).count_ones() as i32 - (adj8(me) & empty).count_ones() as i32;
    let parity = if (empty_cnt & 1) != 0 { 1 } else { -1 };
    // Fast skip: avoid expensive 4-axis stability propagation in opening/midgame when no corners are occupied
    let st_diff = if (occ & CORNERS_MASK) != 0 || total_discs >= 38 {
        stable_discs(me, occ).count_ones() as i32 - stable_discs(opp, occ).count_ones() as i32
    } else {
        0
    };

    if let Some(nnue_cp) = patterns::evaluate_nnue(
        me,
        opp,
        total_discs,
        my_mob,
        opp_mob,
        pot_diff,
        parity,
        st_diff,
    ) {
        let pass_bonus = if opp_mob == 0 { 220 } else { 0 } - if my_mob == 0 { 220 } else { 0 };
        let my_c = (my_moves & CORNERS_MASK).count_ones() as i32;
        let opp_c = (opp_moves & CORNERS_MASK).count_ones() as i32;
        let corner_tactic = my_c * 90 - opp_c * 85;
        return nnue_cp + pass_bonus + corner_tactic;
    }

    evaluate_unbeatable(me, opp)
}

fn eval_single_edge_v1(me_e: u8, opp_e: u8) -> i32 {
    let occ_e = me_e | opp_e;
    let c0_empty = (occ_e & 0x01) == 0;
    let c7_empty = (occ_e & 0x80) == 0;
    let mut score = 0i32;

    if c0_empty {
        if (me_e & 0x02) != 0 && (me_e & 0x04) == 0 { score -= 85; }
        if (opp_e & 0x02) != 0 && (opp_e & 0x04) == 0 { score += 85; }
    }
    if c7_empty {
        if (me_e & 0x40) != 0 && (me_e & 0x20) == 0 { score -= 85; }
        if (opp_e & 0x40) != 0 && (opp_e & 0x20) == 0 { score += 85; }
    }
    if c0_empty && c7_empty {
        if (me_e & 0x7E) == 0x3E || (me_e & 0x7E) == 0x7C { score -= 70; }
        if (opp_e & 0x7E) == 0x3E || (opp_e & 0x7E) == 0x7C { score += 70; }
        if (me_e & 0x7E) == 0x7E { score += 45; }
        if (opp_e & 0x7E) == 0x7E { score -= 45; }
    }
    score
}

#[inline(always)]
fn extract_edges(me: u64, opp: u64) -> [(u8, u8); 4] {
    let top_m = (me & 0xFF) as u8;
    let top_o = (opp & 0xFF) as u8;
    let bot_m = (me >> 56) as u8;
    let bot_o = (opp >> 56) as u8;

    // Extract A-file and H-file bits cleanly
    let mut left_m = 0u8;
    let mut left_o = 0u8;
    let mut right_m = 0u8;
    let mut right_o = 0u8;
    for r in 0..8 {
        let s = r * 8;
        left_m |= (((me >> s) & 1) as u8) << r;
        left_o |= (((opp >> s) & 1) as u8) << r;
        right_m |= (((me >> (s + 7)) & 1) as u8) << r;
        right_o |= (((opp >> (s + 7)) & 1) as u8) << r;
    }
    [(top_m, top_o), (bot_m, bot_o), (left_m, left_o), (right_m, right_o)]
}

#[inline(always)]
fn exact_to_score(diff: i32) -> i32 {
    if diff > 0 {
        EXACT_WIN_BASE + diff * 1000
    } else if diff < 0 {
        -EXACT_WIN_BASE + diff * 1000
    } else {
        0
    }
}

/// Baseline evaluation for Club..Grandmaster levels (calibrated progression).
pub fn evaluate_position(me: u64, opp: u64) -> i32 {
    let occ = me | opp;
    let empty = !occ;
    let total_discs = occ.count_ones() as i32;
    let empty_cnt = 64 - total_discs;

    let my_moves = legal_moves(me, opp);
    let opp_moves = legal_moves(opp, me);
    if my_moves == 0 && opp_moves == 0 {
        return exact_to_score(me.count_ones() as i32 - opp.count_ones() as i32);
    }

    let my_mob = my_moves.count_ones() as i32;
    let opp_mob = opp_moves.count_ones() as i32;
    let mob_bonus = if opp_mob == 0 { 220 } else { 0 } - if my_mob == 0 { 220 } else { 0 };

    let my_pot_mob = (adj8(opp) & empty).count_ones() as i32;
    let opp_pot_mob = (adj8(me) & empty).count_ones() as i32;

    let mut pos_score = 0i32;
    let mut tmp = me;
    while tmp != 0 {
        pos_score += POS_WEIGHTS[tmp.trailing_zeros() as usize];
        tmp &= tmp - 1;
    }
    tmp = opp;
    while tmp != 0 {
        pos_score -= POS_WEIGHTS[tmp.trailing_zeros() as usize];
        tmp &= tmp - 1;
    }

    const CORNER_ADJ: [(usize, usize, [usize; 2]); 4] = [
        (0, 9, [1, 8]),
        (7, 14, [6, 15]),
        (56, 49, [57, 48]),
        (63, 54, [62, 55]),
    ];
    for (corner, x_sq, c_sqs) in CORNER_ADJ {
        let cbit = 1u64 << corner;
        if (occ & cbit) != 0 {
            let xb = 1u64 << x_sq;
            if (me & xb) != 0 { pos_score += 55; }
            else if (opp & xb) != 0 { pos_score -= 55; }
            for sq in c_sqs {
                let b = 1u64 << sq;
                if (me & b) != 0 { pos_score += 32; }
                else if (opp & b) != 0 { pos_score -= 32; }
            }
        }
    }

    let corner_diff = (me & CORNERS_MASK).count_ones() as i32 - (opp & CORNERS_MASK).count_ones() as i32;
    let stable_diff = stable_discs(me, occ).count_ones() as i32
        - stable_discs(opp, occ).count_ones() as i32;
    let adj_empty = adj8(empty);
    let front_diff = (opp & adj_empty).count_ones() as i32
        - (me & adj_empty).count_ones() as i32;
    let disc_diff = me.count_ones() as i32 - opp.count_ones() as i32;

    let mob_w = if total_discs < 42 { 34 } else { 18 };
    let front_w = if total_discs < 42 { 16 } else { 6 };
    let disc_w = if total_discs < 28 { -6 } else if total_discs < 48 { 2 } else { 20 };
    let parity = if (empty_cnt & 1) != 0 { 28 } else { -28 };

    let edges = extract_edges(me, opp);
    let edge_score = eval_single_edge_v1(edges[0].0, edges[0].1)
        + eval_single_edge_v1(edges[1].0, edges[1].1)
        + eval_single_edge_v1(edges[2].0, edges[2].1)
        + eval_single_edge_v1(edges[3].0, edges[3].1);

    corner_diff * 520
        + stable_diff * 75
        + edge_score
        + (my_mob - opp_mob) * mob_w
        + (my_pot_mob - opp_pot_mob) * 6
        + mob_bonus
        + front_diff * front_w
        + pos_score * 3
        + disc_diff * disc_w
        + if total_discs >= 38 { parity } else { 0 }
}

fn eval_single_edge_v2(me_e: u8, opp_e: u8) -> i32 {
    let occ_e = me_e | opp_e;
    let c0_empty = (occ_e & 0x01) == 0;
    let c7_empty = (occ_e & 0x80) == 0;
    let mut score = 0i32;

    if c0_empty && c7_empty {
        let inner_m = me_e & 0x7E;
        let inner_o = opp_e & 0x7E;
        // Classic 5-disc unbalanced wing trap (B..F or C..G)
        if inner_m == 0x3E || inner_m == 0x7C { score -= 130; }
        if inner_o == 0x3E || inner_o == 0x7C { score += 130; }
        // Solid 6-disc balanced inner edge (B..G)
        if inner_m == 0x7E { score += 60; }
        if inner_o == 0x7E { score -= 60; }
        // Solid 4-disc center edge (C..F) without exposing C-squares
        if inner_m == 0x3C && inner_o == 0 { score += 55; }
        if inner_o == 0x3C && inner_m == 0 { score -= 55; }
        // Dangerous single-side C+A wing (B+C or F+G) when opposite side open
        if (me_e & 0x06) == 0x06 && (occ_e & 0x08) == 0 { score -= 45; }
        if (opp_e & 0x06) == 0x06 && (occ_e & 0x08) == 0 { score += 45; }
        if (me_e & 0x60) == 0x60 && (occ_e & 0x10) == 0 { score -= 45; }
        if (opp_e & 0x60) == 0x60 && (occ_e & 0x10) == 0 { score += 45; }
    }

    // Wedge / Stoner penetration bonus (a single disc wedged between opponent's edge discs)
    for bit in 2..6 {
        let m_here = (me_e >> bit) & 1;
        let o_here = (opp_e >> bit) & 1;
        let o_l = (opp_e >> (bit - 1)) & 1;
        let o_r = (opp_e >> (bit + 1)) & 1;
        let m_l = (me_e >> (bit - 1)) & 1;
        let m_r = (me_e >> (bit + 1)) & 1;
        if m_here != 0 && o_l != 0 && o_r != 0 {
            score += 42;
        }
        if o_here != 0 && m_l != 0 && m_r != 0 {
            score -= 42;
        }
    }

    // Contiguous corner-anchored edge runs (beyond stable_discs when midgame)
    if (me_e & 0x01) != 0 {
        let mut k = 1;
        while k < 7 && ((me_e >> k) & 1) != 0 {
            score += 24;
            k += 1;
        }
    } else if (opp_e & 0x01) != 0 {
        let mut k = 1;
        while k < 7 && ((opp_e >> k) & 1) != 0 {
            score -= 24;
            k += 1;
        }
    }
    if (me_e & 0x80) != 0 {
        let mut k = 6i32;
        while k >= 1 && ((me_e >> k) & 1) != 0 {
            score += 24;
            k -= 1;
        }
    } else if (opp_e & 0x80) != 0 {
        let mut k = 6i32;
        while k >= 1 && ((opp_e >> k) & 1) != 0 {
            score -= 24;
            k -= 1;
        }
    }

    score
}

/// Championship evaluation for Unbeatable v2:
/// Corner-ownership-aware 3x3 & Edge+2X patterns, safe mobility, true potential mobility,
/// exact 4-axis stable discs, Sweet-16 center control, 4-quadrant local + global parity,
/// and smooth 3-phase game-stage interpolation.
pub fn evaluate_unbeatable(me: u64, opp: u64) -> i32 {
    let occ = me | opp;
    let empty = !occ;
    let total_discs = occ.count_ones() as i32;
    let empty_cnt = 64 - total_discs;

    let my_moves = legal_moves(me, opp);
    let opp_moves = legal_moves(opp, me);
    if my_moves == 0 && opp_moves == 0 {
        return exact_to_score(me.count_ones() as i32 - opp.count_ones() as i32);
    }

    let my_mob = my_moves.count_ones() as i32;
    let opp_mob = opp_moves.count_ones() as i32;
    let pass_bonus = if opp_mob == 0 { 340 } else { 0 } - if my_mob == 0 { 340 } else { 0 };

    // Immediate corner access (side-to-move advantage!)
    let my_c_moves = (my_moves & CORNERS_MASK).count_ones() as i32;
    let opp_c_moves = (opp_moves & CORNERS_MASK).count_ones() as i32;
    let corner_access = my_c_moves * 290 - opp_c_moves * 250;

    // Corner-ownership-aware 3x3 corner patterns + poisoned move mask
    const CORNER_CFG: [(usize, usize, usize, usize, usize, usize); 4] = [
        // (corner, x_sq, c1, c2, a1, a2)
        (0, 9, 1, 8, 2, 16),
        (7, 14, 6, 15, 5, 23),
        (56, 49, 57, 48, 58, 40),
        (63, 54, 62, 55, 61, 47),
    ];

    let mut corner_pattern_score = 0i32;
    let mut poison_mask = 0u64;

    for (corner, x_sq, c1, c2, a1, a2) in CORNER_CFG {
        let cb = 1u64 << corner;
        let xb = 1u64 << x_sq;
        let c1b = 1u64 << c1;
        let c2b = 1u64 << c2;
        let a1b = 1u64 << a1;
        let a2b = 1u64 << a2;

        if (me & cb) != 0 {
            corner_pattern_score += 640;
            if (me & c1b) != 0 { corner_pattern_score += 75; }
            else if (opp & c1b) != 0 { corner_pattern_score -= 35; }
            if (me & c2b) != 0 { corner_pattern_score += 75; }
            else if (opp & c2b) != 0 { corner_pattern_score -= 35; }
            if (me & xb) != 0 { corner_pattern_score += 55; }
        } else if (opp & cb) != 0 {
            corner_pattern_score -= 640;
            if (opp & c1b) != 0 { corner_pattern_score -= 75; }
            else if (me & c1b) != 0 { corner_pattern_score += 35; }
            if (opp & c2b) != 0 { corner_pattern_score -= 75; }
            else if (me & c2b) != 0 { corner_pattern_score += 35; }
            if (opp & xb) != 0 { corner_pattern_score -= 55; }
        } else {
            // Corner is empty: C and X squares are poisoned!
            poison_mask |= xb | c1b | c2b;

            let me_x = (me & xb) != 0;
            let opp_x = (opp & xb) != 0;
            if me_x { corner_pattern_score -= 320; }
            else if opp_x { corner_pattern_score += 320; }

            let me_c1 = (me & c1b) != 0;
            let opp_c1 = (opp & c1b) != 0;
            if me_c1 {
                corner_pattern_score -= if (me & a1b) != 0 { 95 } else { 165 };
                if me_x { corner_pattern_score -= 70; }
            } else if opp_c1 {
                corner_pattern_score += if (opp & a1b) != 0 { 95 } else { 165 };
                if opp_x { corner_pattern_score += 70; }
            }

            let me_c2 = (me & c2b) != 0;
            let opp_c2 = (opp & c2b) != 0;
            if me_c2 {
                corner_pattern_score -= if (me & a2b) != 0 { 95 } else { 165 };
                if me_x { corner_pattern_score -= 70; }
            } else if opp_c2 {
                corner_pattern_score += if (opp & a2b) != 0 { 95 } else { 165 };
                if opp_x { corner_pattern_score += 70; }
            }

            // A-squares (C1, A3, etc.) are strong positional anchors when corner is empty
            if (me & a1b) != 0 { corner_pattern_score += 42; }
            else if (opp & a1b) != 0 { corner_pattern_score -= 42; }
            if (me & a2b) != 0 { corner_pattern_score += 42; }
            else if (opp & a2b) != 0 { corner_pattern_score -= 42; }
        }
    }

    // Safe mobility (legal moves that do not give away empty corners)
    let my_safe_mob = (my_moves & !poison_mask).count_ones() as i32;
    let opp_safe_mob = (opp_moves & !poison_mask).count_ones() as i32;

    // True potential mobility & frontier discs
    let my_pot_mob = (adj8(opp) & empty).count_ones() as i32;
    let opp_pot_mob = (adj8(me) & empty).count_ones() as i32;
    let adj_empty = adj8(empty);
    let front_diff = (opp & adj_empty).count_ones() as i32
        - (me & adj_empty).count_ones() as i32;

    // Exact 4-axis stable discs
    let stable_diff = stable_discs(me, occ).count_ones() as i32
        - stable_discs(opp, occ).count_ones() as i32;

    // Edge structures (wings, wedges, balanced edges)
    let edges = extract_edges(me, opp);
    let edge_score = eval_single_edge_v2(edges[0].0, edges[0].1)
        + eval_single_edge_v2(edges[1].0, edges[1].1)
        + eval_single_edge_v2(edges[2].0, edges[2].1)
        + eval_single_edge_v2(edges[3].0, edges[3].1);

    // Center control (Sweet-16 & Inner-4)
    let sweet16_diff = (me & SWEET16_MASK).count_ones() as i32
        - (opp & SWEET16_MASK).count_ones() as i32;
    let inner4_diff = (me & INNER4_MASK).count_ones() as i32
        - (opp & INNER4_MASK).count_ones() as i32;

    let disc_diff = me.count_ones() as i32 - opp.count_ones() as i32;

    // Smooth 3-phase game-stage interpolation (phase: 0 at 10 discs -> 44 at 54 discs)
    let phase = (total_discs - 10).clamp(0, 44);
    let mob_w = 50 - (phase * 22) / 44;         // 50 -> 28
    let safe_mob_w = 34 - (phase * 14) / 44;    // 34 -> 20
    let pot_mob_w = 18 - (phase * 12) / 44;     // 18 -> 6
    let front_w = 24 - (phase * 16) / 44;       // 24 -> 8
    let stable_w = 95 + (phase * 80) / 44;      // 95 -> 175
    let center_w = 22 - (phase * 18) / 44;      // 22 -> 4
    let disc_w = -12 + (phase * 34) / 44;       // -12 -> +22

    // Global + 4-quadrant local parity (high impact in last 30 moves)
    let mut parity_score = 0i32;
    if total_discs >= 30 {
        let parity_w = 28 + ((total_discs - 30) * 68) / 28;
        let global_odd = (empty_cnt & 1) != 0;
        parity_score += if global_odd { parity_w } else { -parity_w };

        let mut small_odd_quads = 0i32;
        for &qm in &QUAD_MASKS {
            let qe = (empty & qm).count_ones();
            if (qe & 1) == 1 && qe <= 5 {
                small_odd_quads += 1;
            }
        }
        if global_odd {
            parity_score += small_odd_quads * 24;
        } else {
            parity_score -= small_odd_quads * 16;
        }
    }

    corner_pattern_score
        + corner_access
        + stable_diff * stable_w
        + edge_score
        + (my_mob - opp_mob) * mob_w
        + (my_safe_mob - opp_safe_mob) * safe_mob_w
        + (my_pot_mob - opp_pot_mob) * pot_mob_w
        + pass_bonus
        + front_diff * front_w
        + sweet16_diff * center_w
        + inner4_diff * (center_w / 2)
        + disc_diff * disc_w
        + parity_score
}

const TT_BUCKETS: usize = 1 << 18; // 262,144 buckets x 2 slots = 524,288 entries per thread (fits L3 cache)

#[derive(Clone, Copy, PartialEq, Eq)]
enum Bound {
    Empty = 0,
    Exact = 1,
    Lower = 2,
    Upper = 3,
}

#[derive(Clone, Copy)]
struct TTEntry {
    key: u64,
    value: i32,
    depth: i8,
    best_move: i8,
    bound: Bound,
    pure: bool,
}

impl Default for TTEntry {
    fn default() -> Self {
        Self { key: 0, value: 0, depth: -1, best_move: -1, bound: Bound::Empty, pure: false }
    }
}

#[derive(Clone, Copy, Default)]
struct TTBucket {
    deep: TTEntry,
    recent: TTEntry,
}

impl TTBucket {
    #[inline(always)]
    fn probe(&self, key: u64) -> Option<TTEntry> {
        if self.deep.bound != Bound::Empty && self.deep.key == key {
            Some(self.deep)
        } else if self.recent.bound != Bound::Empty && self.recent.key == key {
            Some(self.recent)
        } else {
            None
        }
    }

    #[inline(always)]
    fn probe_for_depth(&self, key: u64, target_depth: i32, exact_depth_only: bool) -> Option<TTEntry> {
        let d_hit = (self.deep.bound != Bound::Empty && self.deep.key == key).then_some(self.deep);
        let r_hit = (self.recent.bound != Bound::Empty && self.recent.key == key).then_some(self.recent);
        select_best_tt_entry(d_hit, r_hit, target_depth, exact_depth_only)
    }

    #[inline(always)]
    fn store(&mut self, entry: TTEntry) {
        if self.deep.bound == Bound::Empty {
            self.deep = entry;
        } else if self.deep.key == entry.key {
            if entry.depth > self.deep.depth
                || (entry.depth == self.deep.depth
                    && ((entry.pure && !self.deep.pure)
                        || (entry.pure == self.deep.pure
                            && (entry.bound == Bound::Exact || self.deep.bound != Bound::Exact))))
            {
                self.deep = entry;
            } else if self.recent.bound == Bound::Empty
                || self.recent.key != entry.key
                || entry.depth > self.recent.depth
                || (entry.depth == self.recent.depth
                    && ((entry.pure && !self.recent.pure)
                        || (entry.pure == self.recent.pure
                            && (entry.bound == Bound::Exact || self.recent.bound != Bound::Exact))))
            {
                self.recent = entry;
            }
        } else if entry.depth >= self.deep.depth {
            self.recent = self.deep;
            self.deep = entry;
        } else {
            self.recent = entry;
        }
    }
}

#[inline(always)]
fn select_best_tt_entry(
    deep: Option<TTEntry>,
    recent: Option<TTEntry>,
    target_depth: i32,
    exact_depth_only: bool,
) -> Option<TTEntry> {
    if exact_depth_only {
        // Exact endgame entries are valid at any depth >= target_depth.
        if let Some(e) = deep {
            if e.value.abs() >= EXACT_WIN_BASE && (e.depth as i32) >= target_depth {
                return Some(e);
            }
        }
        if let Some(e) = recent {
            if e.value.abs() >= EXACT_WIN_BASE && (e.depth as i32) >= target_depth {
                return Some(e);
            }
        }
        if let Some(e) = deep {
            if e.pure && (e.depth as i32) == target_depth {
                return Some(e);
            }
        }
        if let Some(e) = recent {
            if e.pure && (e.depth as i32) == target_depth {
                return Some(e);
            }
        }
        return deep.or(recent);
    }

    // Standard search: prefer an entry that satisfies depth >= target_depth AND matching parity (or exact endgame).
    let usable = |e: TTEntry| -> bool {
        let ed = e.depth as i32;
        if ed < target_depth {
            return false;
        }
        e.value.abs() >= EXACT_WIN_BASE || ((ed - target_depth) & 1) == 0
    };
    if let Some(e) = deep {
        if usable(e) {
            return Some(e);
        }
    }
    if let Some(e) = recent {
        if usable(e) {
            return Some(e);
        }
    }
    deep.or(recent)
}

struct Zobrist {
    me: [u64; 64],
    opp: [u64; 64],
}

const fn splitmix64_const(mut x: u64) -> (u64, u64) {
    x = x.wrapping_add(0x9E37_79B9_7F4A_7C15);
    let mut z = x;
    z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
    z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
    (z ^ (z >> 31), x)
}

const ZOBRIST: Zobrist = {
    let mut s = 0x9E37_79B9_7F4A_7C15u64;
    let mut me = [0u64; 64];
    let mut opp = [0u64; 64];
    let mut i = 0;
    while i < 64 {
        let (a, s1) = splitmix64_const(s);
        let (b, s2) = splitmix64_const(s1);
        me[i] = a;
        opp[i] = b;
        s = s2;
        i += 1;
    }
    Zobrist { me, opp }
};

#[inline]
fn zobrist_hash(mut m: u64, mut o: u64) -> u64 {
    let mut h = 0u64;
    while m != 0 {
        h ^= ZOBRIST.me[m.trailing_zeros() as usize];
        m &= m - 1;
    }
    while o != 0 {
        h ^= ZOBRIST.opp[o.trailing_zeros() as usize];
        o &= o - 1;
    }
    h
}

trait TtStore {
    fn probe_key(&self, key: u64) -> Option<TTEntry>;
    fn probe_for_depth(&self, key: u64, target_depth: i32, exact_depth_only: bool) -> Option<TTEntry>;
    fn store_entry(&mut self, entry: TTEntry);
}

impl TtStore for [TTBucket] {
    #[inline(always)]
    fn probe_key(&self, key: u64) -> Option<TTEntry> {
        let idx = (key as usize) & (TT_BUCKETS - 1);
        self[idx].probe(key)
    }

    #[inline(always)]
    fn probe_for_depth(&self, key: u64, target_depth: i32, exact_depth_only: bool) -> Option<TTEntry> {
        let idx = (key as usize) & (TT_BUCKETS - 1);
        self[idx].probe_for_depth(key, target_depth, exact_depth_only)
    }

    #[inline(always)]
    fn store_entry(&mut self, entry: TTEntry) {
        let idx = (entry.key as usize) & (TT_BUCKETS - 1);
        self[idx].store(entry);
    }
}

/// Lock-free XOR-tagged Atomic Transposition Table (Stockfish/Edax style) for Lazy SMP.
/// Uses 4,194,304 buckets x 2 slots = 8,388,608 entries (128 MiB shared across all SMP threads).
const SMP_TT_BUCKETS: usize = 1 << 22;

struct AtomicTTSlot {
    key_xor: AtomicU64,
    data: AtomicU64,
}

impl AtomicTTSlot {
    #[inline(always)]
    fn new() -> Self {
        Self {
            key_xor: AtomicU64::new(0),
            data: AtomicU64::new(0),
        }
    }

    #[inline(always)]
    fn pack(e: TTEntry) -> u64 {
        (e.value as u32 as u64)
            | (((e.depth as u8) as u64) << 32)
            | (((e.best_move as u8) as u64) << 40)
            | ((e.bound as u64) << 48)
            | ((e.pure as u64) << 50)
    }

    #[inline(always)]
    fn unpack(key: u64, d: u64) -> Option<TTEntry> {
        let bound = match ((d >> 48) & 0x3) as u8 {
            1 => Bound::Exact,
            2 => Bound::Lower,
            3 => Bound::Upper,
            _ => return None,
        };
        Some(TTEntry {
            key,
            value: (d as u32) as i32,
            depth: ((d >> 32) as u8) as i8,
            best_move: ((d >> 40) as u8) as i8,
            bound,
            pure: ((d >> 50) & 0x1) != 0,
        })
    }

    #[inline(always)]
    fn load(&self, key: u64) -> Option<TTEntry> {
        let d = self.data.load(Ordering::Relaxed);
        let kx = self.key_xor.load(Ordering::Relaxed);
        if (kx ^ d) == key {
            Self::unpack(key, d)
        } else {
            None
        }
    }

    #[inline(always)]
    fn save(&self, key: u64, d: u64) {
        self.key_xor.store(key ^ d, Ordering::Relaxed);
        self.data.store(d, Ordering::Relaxed);
    }

    #[inline(always)]
    fn clear(&self) {
        self.data.store(0, Ordering::Relaxed);
        self.key_xor.store(0, Ordering::Relaxed);
    }
}

struct AtomicTTBucket {
    deep: AtomicTTSlot,
    recent: AtomicTTSlot,
}

struct SharedTT {
    buckets: Vec<AtomicTTBucket>,
}

impl SharedTT {
    fn new() -> Self {
        let mut buckets = Vec::with_capacity(SMP_TT_BUCKETS);
        for _ in 0..SMP_TT_BUCKETS {
            buckets.push(AtomicTTBucket {
                deep: AtomicTTSlot::new(),
                recent: AtomicTTSlot::new(),
            });
        }
        Self { buckets }
    }

    #[inline(always)]
    fn probe(&self, key: u64) -> Option<TTEntry> {
        let b = &self.buckets[(key as usize) & (SMP_TT_BUCKETS - 1)];
        b.deep.load(key).or_else(|| b.recent.load(key))
    }

    #[inline(always)]
    fn probe_for_depth(&self, key: u64, target_depth: i32, exact_depth_only: bool) -> Option<TTEntry> {
        let b = &self.buckets[(key as usize) & (SMP_TT_BUCKETS - 1)];
        let d_hit = b.deep.load(key);
        let r_hit = b.recent.load(key);
        select_best_tt_entry(d_hit, r_hit, target_depth, exact_depth_only)
    }

    #[inline(always)]
    fn store(&self, entry: TTEntry) {
        let b = &self.buckets[(entry.key as usize) & (SMP_TT_BUCKETS - 1)];
        let new_d = AtomicTTSlot::pack(entry);
        let old_d = b.deep.data.load(Ordering::Relaxed);
        let old_bound = (old_d >> 48) & 0x3;
        let old_kx = b.deep.key_xor.load(Ordering::Relaxed);
        let old_key = old_kx ^ old_d;
        let old_depth = ((old_d >> 32) as u8) as i8;
        if old_bound == 0 {
            b.deep.save(entry.key, new_d);
        } else if old_key == entry.key {
            let old_is_exact = old_bound == (Bound::Exact as u64);
            let old_pure = ((old_d >> 50) & 0x1) != 0;
            let new_is_exact = entry.bound == Bound::Exact;
            let upgrades_deep = entry.depth > old_depth
                || (entry.depth == old_depth
                    && ((entry.pure && !old_pure)
                        || (entry.pure == old_pure && (new_is_exact || !old_is_exact))));
            if upgrades_deep {
                b.deep.save(entry.key, new_d);
            } else {
                // Never overwrite a deeper (or pure same-depth) entry in b.deep;
                // cache shallower/pure entries in b.recent without downgrading b.recent.
                let rec_d = b.recent.data.load(Ordering::Relaxed);
                let rec_bound = (rec_d >> 48) & 0x3;
                let rec_key = b.recent.key_xor.load(Ordering::Relaxed) ^ rec_d;
                let rec_depth = ((rec_d >> 32) as u8) as i8;
                let rec_is_exact = rec_bound == (Bound::Exact as u64);
                let rec_pure = ((rec_d >> 50) & 0x1) != 0;
                if rec_bound == 0
                    || rec_key != entry.key
                    || entry.depth > rec_depth
                    || (entry.depth == rec_depth
                        && ((entry.pure && !rec_pure)
                            || (entry.pure == rec_pure && (new_is_exact || !rec_is_exact))))
                {
                    b.recent.save(entry.key, new_d);
                }
            }
        } else if entry.depth >= old_depth {
            b.recent.save(old_key, old_d);
            b.deep.save(entry.key, new_d);
        } else {
            b.recent.save(entry.key, new_d);
        }
    }

    fn clear(&self) {
        for b in &self.buckets {
            b.deep.clear();
            b.recent.clear();
        }
    }
}

impl TtStore for &SharedTT {
    #[inline(always)]
    fn probe_key(&self, key: u64) -> Option<TTEntry> {
        SharedTT::probe(self, key)
    }

    #[inline(always)]
    fn probe_for_depth(&self, key: u64, target_depth: i32, exact_depth_only: bool) -> Option<TTEntry> {
        SharedTT::probe_for_depth(self, key, target_depth, exact_depth_only)
    }

    #[inline(always)]
    fn store_entry(&mut self, entry: TTEntry) {
        SharedTT::store(self, entry);
    }
}

static SHARED_TT: OnceLock<SharedTT> = OnceLock::new();
/// 0 = auto-detect all available CPU cores at runtime (scales from 2-core phones to 8..16-core flagships).
static SMP_THREADS: AtomicI32 = AtomicI32::new(0);
/// Global monotonic generation token: incrementing aborts any in-flight search in <0.2ms
/// so human Assist/Heatmap searches never collide with the AI's reply turn.
static SEARCH_GEN: AtomicU64 = AtomicU64::new(0);

#[no_mangle]
pub extern "C" fn oe_cancel_searches() {
    SEARCH_GEN.fetch_add(1, Ordering::Relaxed);
}

#[no_mangle]
pub extern "C" fn oe_search_gen() -> u64 {
    SEARCH_GEN.load(Ordering::Relaxed)
}

fn get_shared_tt() -> &'static SharedTT {
    SHARED_TT.get_or_init(SharedTT::new)
}

fn effective_smp_threads() -> usize {
    let configured = SMP_THREADS.load(Ordering::Relaxed);
    if configured > 0 {
        return configured.clamp(1, 16) as usize;
    }
    std::thread::available_parallelism()
        .map(|n| n.get())
        .unwrap_or(4)
        .clamp(1, 16)
}

#[no_mangle]
pub extern "C" fn oe_set_smp_threads(threads: i32) {
    let v = if threads <= 0 { 0 } else { threads.clamp(1, 16) };
    SMP_THREADS.store(v, Ordering::Relaxed);
}

#[no_mangle]
pub extern "C" fn oe_get_smp_threads() -> i32 {
    effective_smp_threads() as i32
}

thread_local! {
    static TT: RefCell<Vec<TTBucket>> = const { RefCell::new(Vec::new()) };
}

fn with_tt<F, R>(f: F) -> R
where
    F: FnOnce(&mut [TTBucket]) -> R,
{
    TT.with(|cell| {
        let mut guard = cell.borrow_mut();
        if guard.len() != TT_BUCKETS {
            *guard = vec![TTBucket::default(); TT_BUCKETS];
        }
        f(&mut guard)
    })
}

struct SearchCtx<'a> {
    deadline: Option<Instant>,
    stop: Option<&'a AtomicBool>,
    search_gen: u64,
    timed_out: bool,
    nodes: i64,
    exact_empties: i32,
    eval_mode: u8, // 0 = v1, 1 = Unbeatable v2, 2 = Omni (N-Tuple NNUE)
    use_mpc: bool,
    exact_depth_tt: bool,
    killers: [[i8; 2]; 64],
    history: [i32; 64],
}

impl<'a> SearchCtx<'a> {
    #[inline(always)]
    fn check_time(&mut self) {
        if (self.nodes & 2047) == 0 {
            if SEARCH_GEN.load(Ordering::Relaxed) != self.search_gen {
                self.timed_out = true;
                return;
            }
            if let Some(flag) = self.stop {
                if flag.load(Ordering::Relaxed) {
                    self.timed_out = true;
                    return;
                }
            }
            if let Some(d) = self.deadline {
                if Instant::now() >= d {
                    self.timed_out = true;
                }
            }
        }
    }

    #[inline(always)]
    fn eval(&self, me: u64, opp: u64) -> i32 {
        match self.eval_mode {
            2 => evaluate_omni(me, opp),
            1 => evaluate_unbeatable(me, opp),
            _ => evaluate_position(me, opp),
        }
    }

    #[inline(always)]
    fn tt_salt(&self) -> u64 {
        match self.eval_mode {
            2 => EVAL_OMNI_SALT,
            1 => EVAL_V2_SALT,
            _ => 0,
        }
    }
}

fn order_moves(
    moves_mask: u64,
    me: u64,
    opp: u64,
    tt_move: i32,
    k1: i32,
    k2: i32,
    history: &[i32; 64],
    eval_v2: bool,
    out: &mut [i32; 64],
) -> usize {
    let mut n = 0usize;
    let mut scores = [0i32; 64];
    let occ = me | opp;
    let mut tmp = moves_mask;
    while tmp != 0 {
        let sq = tmp.trailing_zeros() as i32;
        tmp &= tmp - 1;
        out[n] = sq;
        let bit = 1u64 << sq;
        scores[n] = if sq == tt_move {
            500_000
        } else if (CORNERS_MASK & bit) != 0 {
            250_000
        } else if sq == k1 {
            160_000
        } else if sq == k2 {
            140_000
        } else {
            let mut sc = POS_WEIGHTS[sq as usize] * 12 + (history[sq as usize].min(80_000));
            if eval_v2 {
                // Penalize X/C squares when adjacent corner is still empty
                let adj_c = match sq {
                    1 | 8 | 9 => 0,
                    6 | 14 | 15 => 7,
                    48 | 49 | 57 => 56,
                    54 | 55 | 62 => 63,
                    _ => -1,
                };
                if adj_c >= 0 && (occ & (1u64 << adj_c)) != 0 {
                    sc += 900;
                }
            }
            sc - (calc_flips_bit(me, opp, bit).count_ones() as i32) * 3
        };
        n += 1;
    }
    for i in 1..n {
        let m = out[i];
        let sc = scores[i];
        let mut j = i;
        while j > 0 && scores[j - 1] < sc {
            out[j] = out[j - 1];
            scores[j] = scores[j - 1];
            j -= 1;
        }
        out[j] = m;
        scores[j] = sc;
    }
    n
}

/// Edax-style neural move ordering for Omni at depth >= 4:
/// probes child TT entries first and falls back to 1-ply neural evaluation `-evaluate_omni`,
/// slashing the branching factor and adding +2..3 plies of search depth in the same time budget.
fn order_moves_omni<T: TtStore + ?Sized>(
    moves_mask: u64,
    me: u64,
    opp: u64,
    tt_move: i32,
    k1: i32,
    k2: i32,
    history: &[i32; 64],
    tt: &T,
    out: &mut [i32; 64],
) -> usize {
    let mut n = 0usize;
    let mut scores = [0i32; 64];
    let mut tmp = moves_mask;
    while tmp != 0 {
        let sq = tmp.trailing_zeros() as i32;
        tmp &= tmp - 1;
        out[n] = sq;
        if sq == tt_move {
            scores[n] = 2_000_000;
        } else {
            let bit = 1u64 << sq;
            let flips = calc_flips_bit(me, opp, bit);
            let nme = me | bit | flips;
            let nopp = opp ^ flips;
            let ckey = zobrist_hash(nopp, nme) ^ EVAL_OMNI_SALT;
            let mut sc = if let Some(ce) = tt.probe_key(ckey) {
                let v = (-ce.value).clamp(-100_000, 100_000);
                300_000 + v * 2 + (ce.depth as i32) * 400
            } else {
                -evaluate_omni(nopp, nme) * 16
            };
            if (CORNERS_MASK & bit) != 0 {
                sc += 18_000;
            }
            if sq == k1 {
                sc += 12_000;
            } else if sq == k2 {
                sc += 7_000;
            }
            sc += (history[sq as usize] / 4).min(8_000);
            scores[n] = sc;
        }
        n += 1;
    }
    for i in 1..n {
        let m = out[i];
        let sc = scores[i];
        let mut j = i;
        while j > 0 && scores[j - 1] < sc {
            out[j] = out[j - 1];
            scores[j] = scores[j - 1];
            j -= 1;
        }
        out[j] = m;
        scores[j] = sc;
    }
    n
}

/// Ultra-fast bitboard mobility & corner-risk move ordering for Omni at depth >= 5.
/// Costs only ~5ns/move (no NNUE lookup) while pushing corner-blunder moves to the back
/// and placing low-opponent-mobility tactical moves in slots 0..3 so LMR never reduces them.
fn order_moves_fast_mob(
    moves_mask: u64,
    me: u64,
    opp: u64,
    tt_move: i32,
    k1: i32,
    k2: i32,
    history: &[i32; 64],
    out: &mut [i32; 64],
) -> usize {
    let mut n = 0usize;
    let mut scores = [0i32; 64];
    let mut tmp = moves_mask;
    while tmp != 0 {
        let sq = tmp.trailing_zeros() as i32;
        tmp &= tmp - 1;
        out[n] = sq;
        let bit = 1u64 << sq;
        scores[n] = if sq == tt_move {
            600_000
        } else if (CORNERS_MASK & bit) != 0 {
            320_000
        } else {
            let flips = calc_flips_bit(me, opp, bit);
            let nme = me | bit | flips;
            let nopp = opp ^ flips;
            let opp_m = legal_moves(nopp, nme);
            let opp_mob = opp_m.count_ones() as i32;
            let gives_corner = (opp_m & CORNERS_MASK).count_ones() as i32;
            let mut sc = -opp_mob * 1_600 - gives_corner * 45_000 + POS_WEIGHTS[sq as usize] * 18;
            if opp_mob == 0 {
                sc += 90_000;
            }
            if sq == k1 {
                sc += 40_000;
            } else if sq == k2 {
                sc += 25_000;
            }
            sc += (history[sq as usize] / 2).min(30_000);
            sc
        };
        n += 1;
    }
    for i in 1..n {
        let m = out[i];
        let sc = scores[i];
        let mut j = i;
        while j > 0 && scores[j - 1] < sc {
            out[j] = out[j - 1];
            scores[j] = scores[j - 1];
            j -= 1;
        }
        out[j] = m;
        scores[j] = sc;
    }
    n
}

fn order_endgame_moves(
    moves_mask: u64,
    me: u64,
    opp: u64,
    empty: u64,
    tt_move: i32,
    out: &mut [i32; 64],
) -> usize {
    let mut n = 0usize;
    let mut scores = [0i32; 64];
    let mut tmp = moves_mask;
    while tmp != 0 {
        let sq = tmp.trailing_zeros() as i32;
        tmp &= tmp - 1;
        out[n] = sq;
        let bit = 1u64 << sq;
        if sq == tt_move {
            scores[n] = 200_000;
        } else if (CORNERS_MASK & bit) != 0 {
            scores[n] = 90_000;
        } else {
            let flips = calc_flips_bit(me, opp, bit);
            let nme = me | bit | flips;
            let nopp = opp ^ flips;
            let opp_mob = legal_moves(nopp, nme).count_ones() as i32;
            // Fastest-first (fewest opponent replies; forced pass gets top priority) + odd-quadrant parity
            let q_odd = (((empty & QUAD_MASKS[SQ_QUAD[sq as usize]]).count_ones()) & 1) as i32;
            let pass_boost = if opp_mob == 0 { 60_000 } else { 0 };
            scores[n] = pass_boost - opp_mob * 140 + q_odd * 180 + POS_WEIGHTS[sq as usize];
        }
        n += 1;
    }
    for i in 1..n {
        let m = out[i];
        let sc = scores[i];
        let mut j = i;
        while j > 0 && scores[j - 1] < sc {
            out[j] = out[j - 1];
            scores[j] = scores[j - 1];
            j -= 1;
        }
        out[j] = m;
        scores[j] = sc;
    }
    n
}

/// Ultra-fast branchless 1-empty exact leaf solver (zero recursion, zero TT).
#[inline(always)]
fn solve_1_empty(me: u64, opp: u64, sq: i32) -> i32 {
    let bit = 1u64 << sq;
    let base = me.count_ones() as i32 - opp.count_ones() as i32;
    let fl = calc_flips_bit(me, opp, bit);
    if fl != 0 {
        return base + 1 + 2 * (fl.count_ones() as i32);
    }
    let ofl = calc_flips_bit(opp, me, bit);
    if ofl != 0 {
        return base - 1 - 2 * (ofl.count_ones() as i32);
    }
    base
}

/// Ultra-fast unrolled 2-empty exact leaf solver.
#[inline(always)]
fn solve_2_empty(me: u64, opp: u64, sq1: i32, sq2: i32, mut alpha: i32, beta: i32) -> i32 {
    let b1 = 1u64 << sq1;
    let b2 = 1u64 << sq2;
    let mut best = -65;
    let mut moved = false;

    let fl1 = calc_flips_bit(me, opp, b1);
    if fl1 != 0 {
        moved = true;
        let v = -solve_1_empty(opp ^ fl1, me | b1 | fl1, sq2);
        if v >= beta { return v; }
        best = v;
        if v > alpha { alpha = v; }
    }
    let fl2 = calc_flips_bit(me, opp, b2);
    if fl2 != 0 {
        moved = true;
        let v = -solve_1_empty(opp ^ fl2, me | b2 | fl2, sq1);
        if v > best { best = v; }
    }
    if moved {
        return best;
    }

    // Pass: opponent moves on sq1/sq2
    let ofl1 = calc_flips_bit(opp, me, b1);
    let ofl2 = calc_flips_bit(opp, me, b2);
    if ofl1 == 0 && ofl2 == 0 {
        return me.count_ones() as i32 - opp.count_ones() as i32;
    }
    let mut opp_best = -65;
    let o_beta = -alpha;
    if ofl1 != 0 {
        let v = -solve_1_empty(me ^ ofl1, opp | b1 | ofl1, sq2);
        if v >= o_beta { return -v; }
        opp_best = v;
    }
    if ofl2 != 0 {
        let v = -solve_1_empty(me ^ ofl2, opp | b2 | ofl2, sq1);
        if v > opp_best { opp_best = v; }
    }
    -opp_best
}

/// Fast unrolled 3-empty exact solver (no move-list sort, no TT overhead).
#[inline(always)]
fn solve_3_empty(
    me: u64,
    opp: u64,
    sq0: i32,
    sq1: i32,
    sq2: i32,
    mut alpha: i32,
    beta: i32,
    passed: bool,
    ctx: &mut SearchCtx<'_>,
) -> i32 {
    ctx.nodes += 1;
    let mut best = -65;
    let mut moved = false;

    let b0 = 1u64 << sq0;
    let fl0 = calc_flips_bit(me, opp, b0);
    if fl0 != 0 {
        moved = true;
        let v = -solve_2_empty(opp ^ fl0, me | b0 | fl0, sq1, sq2, -beta, -alpha);
        if v >= beta { return v; }
        best = v;
        if v > alpha { alpha = v; }
    }

    let b1 = 1u64 << sq1;
    let fl1 = calc_flips_bit(me, opp, b1);
    if fl1 != 0 {
        moved = true;
        let v = -solve_2_empty(opp ^ fl1, me | b1 | fl1, sq0, sq2, -beta, -alpha);
        if v >= beta { return v; }
        if v > best { best = v; }
        if v > alpha { alpha = v; }
    }

    let b2 = 1u64 << sq2;
    let fl2 = calc_flips_bit(me, opp, b2);
    if fl2 != 0 {
        moved = true;
        let v = -solve_2_empty(opp ^ fl2, me | b2 | fl2, sq0, sq1, -beta, -alpha);
        if v > best { best = v; }
    }

    if moved {
        best
    } else if passed {
        me.count_ones() as i32 - opp.count_ones() as i32
    } else {
        -solve_3_empty(opp, me, sq0, sq1, sq2, -beta, -alpha, true, ctx)
    }
}

/// Fast unrolled 4-empty exact solver (no TT overhead).
fn solve_4_empty(
    me: u64,
    opp: u64,
    sqs: [i32; 4],
    mut alpha: i32,
    beta: i32,
    passed: bool,
    ctx: &mut SearchCtx<'_>,
) -> i32 {
    ctx.nodes += 1;
    let mut best = -65;
    let mut moved = false;

    for i in 0..4 {
        let sq = sqs[i];
        let bit = 1u64 << sq;
        let fl = calc_flips_bit(me, opp, bit);
        if fl != 0 {
            moved = true;
            let (a, b, c) = match i {
                0 => (sqs[1], sqs[2], sqs[3]),
                1 => (sqs[0], sqs[2], sqs[3]),
                2 => (sqs[0], sqs[1], sqs[3]),
                _ => (sqs[0], sqs[1], sqs[2]),
            };
            let v = -solve_3_empty(opp ^ fl, me | bit | fl, a, b, c, -beta, -alpha, false, ctx);
            if v >= beta { return v; }
            if v > best { best = v; }
            if v > alpha { alpha = v; }
        }
    }

    if moved {
        best
    } else if passed {
        me.count_ones() as i32 - opp.count_ones() as i32
    } else {
        -solve_4_empty(opp, me, sqs, -beta, -alpha, true, ctx)
    }
}

fn solve_exact<T: TtStore + ?Sized>(
    me: u64,
    opp: u64,
    empties: i32,
    mut alpha: i32,
    mut beta: i32,
    ctx: &mut SearchCtx<'_>,
    tt: &mut T,
) -> i32 {
    ctx.nodes += 1;
    ctx.check_time();
    if ctx.timed_out { return 0; }

    if empties <= 0 {
        return me.count_ones() as i32 - opp.count_ones() as i32;
    }

    let empty = !(me | opp);
    if empties == 1 {
        return solve_1_empty(me, opp, empty.trailing_zeros() as i32);
    }
    if empties == 2 {
        let sq1 = empty.trailing_zeros() as i32;
        let sq2 = (empty & (empty - 1)).trailing_zeros() as i32;
        return solve_2_empty(me, opp, sq1, sq2, alpha, beta);
    }
    if empties == 3 {
        let mut e = empty;
        let s0 = e.trailing_zeros() as i32; e &= e - 1;
        let s1 = e.trailing_zeros() as i32; e &= e - 1;
        let s2 = e.trailing_zeros() as i32;
        return solve_3_empty(me, opp, s0, s1, s2, alpha, beta, false, ctx);
    }
    if empties == 4 {
        let mut e = empty;
        let s0 = e.trailing_zeros() as i32; e &= e - 1;
        let s1 = e.trailing_zeros() as i32; e &= e - 1;
        let s2 = e.trailing_zeros() as i32; e &= e - 1;
        let s3 = e.trailing_zeros() as i32;
        return solve_4_empty(me, opp, [s0, s1, s2, s3], alpha, beta, false, ctx);
    }

    let key = zobrist_hash(me, opp) ^ EXACT_SALT;
    let mut tt_move = -1;
    let orig_alpha = alpha;

    if empties >= 6 {
        if let Some(entry) = tt.probe_key(key) {
            if (entry.depth as i32) >= empties {
                tt_move = entry.best_move as i32;
                match entry.bound {
                    Bound::Exact => return entry.value,
                    Bound::Lower => alpha = alpha.max(entry.value),
                    Bound::Upper => beta = beta.min(entry.value),
                    Bound::Empty => {}
                }
                if alpha >= beta {
                    return entry.value;
                }
            }
        }
        // Sound Stability Cutoff: permanent unflippable discs strictly bound the final score.
        let occ = me | opp;
        if empties >= 7 && (occ & CORNERS_MASK) != 0 {
            let opp_st = stable_discs(opp, occ).count_ones() as i32;
            let max_possible = 64 - 2 * opp_st;
            if max_possible <= alpha {
                return max_possible;
            }
            if max_possible < beta {
                beta = max_possible;
            }
            let my_st = stable_discs(me, occ).count_ones() as i32;
            let min_possible = 2 * my_st - 64;
            if min_possible >= beta {
                return min_possible;
            }
            if min_possible > alpha {
                alpha = min_possible;
            }
            if alpha >= beta {
                return alpha;
            }
        }
    }

    let moves = legal_moves(me, opp);
    if moves == 0 {
        if legal_moves(opp, me) == 0 {
            return me.count_ones() as i32 - opp.count_ones() as i32;
        }
        return -solve_exact(opp, me, empties, -beta, -alpha, ctx, tt);
    }

    let mut ordered = [0i32; 64];
    let n = if empties >= 6 {
        order_endgame_moves(moves, me, opp, empty, tt_move, &mut ordered)
    } else {
        order_moves(moves, me, opp, tt_move, -1, -1, &ctx.history, false, &mut ordered)
    };

    // Enhanced Transposition Cutoff (ETC) at deeper exact nodes: instant cutoff if any child TT proves >= beta.
    if empties >= 8 {
        for i in 0..n {
            let sq = ordered[i];
            let bit = 1u64 << sq;
            let flips = calc_flips_bit(me, opp, bit);
            let nme = me | bit | flips;
            let nopp = opp ^ flips;
            let ckey = zobrist_hash(nopp, nme) ^ EXACT_SALT;
            if let Some(ce) = tt.probe_key(ckey) {
                if (ce.depth as i32) >= empties - 1 {
                    let val = -ce.value;
                    if (ce.bound == Bound::Exact || ce.bound == Bound::Upper) && val >= beta {
                        tt.store_entry(TTEntry {
                            key,
                            value: val,
                            depth: empties.min(127) as i8,
                            best_move: sq as i8,
                            bound: Bound::Lower,
                            pure: true,
                        });
                        return val;
                    }
                }
            }
        }
    }

    let mut best = -65;
    let mut best_sq = ordered[0];
    for i in 0..n {
        let sq = ordered[i];
        let bit = 1u64 << sq;
        let flips = calc_flips_bit(me, opp, bit);
        let nme = me | bit | flips;
        let nopp = opp ^ flips;
        let val = if i == 0 {
            -solve_exact(nopp, nme, empties - 1, -beta, -alpha, ctx, tt)
        } else {
            let probe = -solve_exact(nopp, nme, empties - 1, -alpha - 1, -alpha, ctx, tt);
            if !ctx.timed_out && probe > alpha && probe < beta {
                -solve_exact(nopp, nme, empties - 1, -beta, -alpha, ctx, tt)
            } else {
                probe
            }
        };
        if ctx.timed_out { return 0; }
        if val > best {
            best = val;
            best_sq = sq;
        }
        if val > alpha { alpha = val; }
        if alpha >= beta { break; }
    }

    if empties >= 6 {
        let bound = if best <= orig_alpha {
            Bound::Upper
        } else if best >= beta {
            Bound::Lower
        } else {
            Bound::Exact
        };
        tt.store_entry(TTEntry {
            key,
            value: best,
            depth: empties.min(127) as i8,
            best_move: best_sq as i8,
            bound,
            pure: true,
        });
    }
    best
}

/// Convert midgame alpha/beta bounds into tight exact-disc bounds for solve_exact.
#[inline(always)]
fn score_to_exact_alpha(alpha: i32) -> i32 {
    if alpha >= EXACT_WIN_BASE {
        ((alpha - EXACT_WIN_BASE) / 1000).clamp(0, 64)
    } else if alpha > 0 {
        0
    } else if alpha == 0 {
        0
    } else if alpha > -EXACT_WIN_BASE {
        -1
    } else {
        (((alpha + EXACT_WIN_BASE) / 1000) - 1).clamp(-65, 0)
    }
}

#[inline(always)]
fn score_to_exact_beta(beta: i32) -> i32 {
    if beta <= -EXACT_WIN_BASE {
        ((beta + EXACT_WIN_BASE) / 1000).clamp(-64, 0)
    } else if beta < 0 {
        0
    } else if beta == 0 {
        0
    } else if beta < EXACT_WIN_BASE {
        1
    } else {
        (((beta - EXACT_WIN_BASE) / 1000) + 1).clamp(0, 65)
    }
}

fn negamax<T: TtStore + ?Sized>(
    me: u64,
    opp: u64,
    depth: i32,
    ply: usize,
    mut alpha: i32,
    mut beta: i32,
    ctx: &mut SearchCtx<'_>,
    tt: &mut T,
) -> i32 {
    ctx.nodes += 1;
    ctx.check_time();
    if ctx.timed_out { return 0; }

    let empties = 64 - (me | opp).count_ones() as i32;
    if empties <= ctx.exact_empties {
        let ex_a = score_to_exact_alpha(alpha);
        let ex_b = score_to_exact_beta(beta);
        let diff = if ex_a < ex_b {
            solve_exact(me, opp, empties, ex_a, ex_b, ctx, tt)
        } else {
            solve_exact(me, opp, empties, -65, 65, ctx, tt)
        };
        if ctx.timed_out { return 0; }
        return exact_to_score(diff);
    }

    if depth <= 0 {
        return ctx.eval(me, opp);
    }

    let key = zobrist_hash(me, opp) ^ ctx.tt_salt();
    let mut tt_move = -1;
    let orig_alpha = alpha;

    if let Some(entry) = tt.probe_for_depth(key, depth, ctx.exact_depth_tt) {
        tt_move = entry.best_move as i32;
        let ed = entry.depth as i32;
        let is_exact_endgame = entry.value.abs() >= EXACT_WIN_BASE;
        let depth_ok = if is_exact_endgame {
            ed >= depth
        } else if ctx.exact_depth_tt {
            entry.pure && ed == depth
        } else {
            ed >= depth && ((ed - depth) & 1) == 0
        };
        if depth_ok {
            match entry.bound {
                Bound::Exact => return entry.value,
                Bound::Lower => alpha = alpha.max(entry.value),
                Bound::Upper => beta = beta.min(entry.value),
                Bound::Empty => {}
            }
            if alpha >= beta {
                return entry.value;
            }
        }
    }

    let moves = legal_moves(me, opp);
    if moves == 0 {
        if legal_moves(opp, me) == 0 {
            return exact_to_score(me.count_ones() as i32 - opp.count_ones() as i32);
        }
        return -negamax(opp, me, depth, ply + 1, -beta, -alpha, ctx, tt);
    }

    // Multi-ProbCut (MPC) for Unbeatable v2 & Omni at deeper midgame nodes
    let mpc_min_depth = if ctx.eval_mode == 2 { 7 } else { 6 };
    if ctx.use_mpc
        && depth >= mpc_min_depth
        && empties > ctx.exact_empties + 3
        && alpha.abs() < EXACT_WIN_BASE - 100_000
        && beta.abs() < EXACT_WIN_BASE - 100_000
    {
        let shallow_d = depth - 4;
        let margin = if ctx.eval_mode == 2 {
            // Omni NNUE scale: 100 cp = 1.0 exact disc.
            // Safe ~9.0..13.0 disc margin prevents false tactical/corner pruning.
            900 + (depth - 7) * 100
        } else {
            360 + (depth - 6) * 45
        };
        let prev_mpc = ctx.use_mpc;
        ctx.use_mpc = false;

        // Upper ProbCut (beta cutoff test)
        let hi_bound = beta + margin;
        if hi_bound < EXACT_WIN_BASE - 100_000 {
            let v_hi = negamax(me, opp, shallow_d, ply, hi_bound - 1, hi_bound, ctx, tt);
            if ctx.timed_out {
                ctx.use_mpc = prev_mpc;
                return 0;
            }
            if v_hi >= hi_bound {
                ctx.use_mpc = prev_mpc;
                return beta;
            }
        }

        // Lower ProbCut (alpha cutoff test)
        let lo_bound = alpha - margin;
        if lo_bound > -(EXACT_WIN_BASE - 100_000) {
            let v_lo = negamax(me, opp, shallow_d, ply, lo_bound, lo_bound + 1, ctx, tt);
            if ctx.timed_out {
                ctx.use_mpc = prev_mpc;
                return 0;
            }
            if v_lo <= lo_bound {
                ctx.use_mpc = prev_mpc;
                return alpha;
            }
        }
        ctx.use_mpc = prev_mpc;
    }

    let p = ply.min(63);
    let k1 = ctx.killers[p][0] as i32;
    let k2 = ctx.killers[p][1] as i32;
    let mut ordered = [0i32; 64];
    let n = if ctx.eval_mode == 2 && depth >= 5 {
        order_moves_fast_mob(moves, me, opp, tt_move, k1, k2, &ctx.history, &mut ordered)
    } else {
        order_moves(moves, me, opp, tt_move, k1, k2, &ctx.history, ctx.eval_mode > 0, &mut ordered)
    };

    let mut best = -INF;
    let mut best_sq = ordered[0];

    for i in 0..n {
        let sq = ordered[i];
        let bit = 1u64 << sq;
        let flips = calc_flips_bit(me, opp, bit);
        let nme = me | bit | flips;
        let nopp = opp ^ flips;

        let val = if i == 0 {
            -negamax(nopp, nme, depth - 1, ply + 1, -beta, -alpha, ctx, tt)
        } else {
            // Strictly safe LMR (max 1-ply reduction on moves i >= 5 at depth >= 6) with full re-search on fail-high.
            // Disabled during exact-depth heatmap analysis so every legal move gets deterministic pure alpha-beta scores.
            let is_corner = (CORNERS_MASK & bit) != 0;
            let reduce = if ctx.eval_mode == 2
                && !ctx.exact_depth_tt
                && depth >= 6
                && i >= 5
                && !is_corner
                && sq != k1
                && sq != k2
                && alpha.abs() < EXACT_WIN_BASE - 100_000
            {
                1
            } else {
                0
            };
            let mut probe = -negamax(nopp, nme, depth - 1 - reduce, ply + 1, -alpha - 1, -alpha, ctx, tt);
            if reduce > 0 && !ctx.timed_out && probe > alpha {
                probe = -negamax(nopp, nme, depth - 1, ply + 1, -alpha - 1, -alpha, ctx, tt);
            }
            if !ctx.timed_out && probe > alpha && probe < beta {
                -negamax(nopp, nme, depth - 1, ply + 1, -beta, -alpha, ctx, tt)
            } else {
                probe
            }
        };
        if ctx.timed_out { return 0; }
        if val > best {
            best = val;
            best_sq = sq;
        }
        if val > alpha { alpha = val; }
        if alpha >= beta {
            if sq != k1 {
                ctx.killers[p][1] = ctx.killers[p][0];
                ctx.killers[p][0] = sq as i8;
            }
            ctx.history[sq as usize] = (ctx.history[sq as usize] + depth * depth * 4).min(80_000);
            break;
        }
    }

    let bound = if best <= orig_alpha {
        Bound::Upper
    } else if best >= beta {
        Bound::Lower
    } else {
        Bound::Exact
    };
    tt.store_entry(TTEntry {
        key,
        value: best,
        depth: depth.min(127) as i8,
        best_move: best_sq as i8,
        bound,
        pure: ctx.exact_depth_tt,
    });
    best
}

fn splitmix64_next(x: &mut u64) -> u64 {
    let (res, nx) = splitmix64_const(*x);
    *x = nx;
    res
}

#[no_mangle]
pub extern "C" fn oe_legal_moves(me: u64, opp: u64) -> u64 {
    legal_moves(me, opp)
}

#[no_mangle]
pub unsafe extern "C" fn oe_apply_move(
    me: u64,
    opp: u64,
    move_sq: i32,
    out_me: *mut u64,
    out_opp: *mut u64,
) -> u64 {
    let flips = calc_flips(me, opp, move_sq);
    if flips == 0 {
        return 0;
    }
    if !out_me.is_null() {
        *out_me = me | (1u64 << move_sq) | flips;
    }
    if !out_opp.is_null() {
        *out_opp = opp ^ flips;
    }
    flips
}

#[no_mangle]
pub extern "C" fn oe_evaluate_heuristic(black: u64, white: u64, turn: i32) -> i32 {
    if turn == 0 {
        evaluate_omni(black, white)
    } else {
        evaluate_omni(white, black)
    }
}

/// Root exact solver helper returning (best_move, best_diff) within [init_alpha, init_beta].
fn root_solve_exact<T: TtStore + ?Sized>(
    me: u64,
    opp: u64,
    empties: i32,
    ordered: &[i32; 64],
    n: usize,
    init_alpha: i32,
    beta: i32,
    ctx: &mut SearchCtx<'_>,
    tt: &mut T,
) -> (i32, i32) {
    let mut best_sq = ordered[0];
    let mut best_diff = -65i32;
    let mut alpha = init_alpha;
    for i in 0..n {
        let sq = ordered[i];
        let bit = 1u64 << sq;
        let flips = calc_flips_bit(me, opp, bit);
        let nme = me | bit | flips;
        let nopp = opp ^ flips;
        let diff = if i == 0 {
            -solve_exact(nopp, nme, empties - 1, -beta, -alpha, ctx, tt)
        } else {
            let probe = -solve_exact(nopp, nme, empties - 1, -alpha - 1, -alpha, ctx, tt);
            if !ctx.timed_out && probe > alpha && probe < beta {
                -solve_exact(nopp, nme, empties - 1, -beta, -alpha, ctx, tt)
            } else {
                probe
            }
        };
        if ctx.timed_out { break; }
        if diff > best_diff {
            best_diff = diff;
            best_sq = sq;
        }
        if diff > alpha { alpha = diff; }
        if alpha >= beta { break; }
    }
    (best_sq, best_diff)
}

/// Lock-Free Lazy SMP Multi-Core Search for **Omni** (`level >= 10`).
/// Spawns `smp_threads` scoped workers sharing `SHARED_TT` (1M lock-free XOR-tagged entries)
/// for both midgame iterative deepening and deep endgame WLD/Exact solving.
fn oe_search_omni_smp(
    me: u64,
    opp: u64,
    moves: u64,
    empty: u64,
    empties: i32,
    n: usize,
    max_depth: i32,
    exact_thr: i32,
    wld_thr: i32,
    effective_ms: i32,
    smp_threads: usize,
) -> OeSearchResult {
    let mut res = OeSearchResult { best_move: -1, ..Default::default() };
    let my_gen = SEARCH_GEN.load(Ordering::Relaxed);
    let shared_tt = get_shared_tt();
    let start_time = Instant::now();
    let total_deadline = start_time + Duration::from_millis(effective_ms as u64);
    let in_deep_endgame = empties <= wld_thr && empties > 14;
    let warm_ms = ((effective_ms as i64) * 35 / 100).clamp(80, 500) as u64;
    let warm_deadline = start_time + Duration::from_millis(warm_ms);
    let depth_cap = if in_deep_endgame { max_depth.min(12) } else { max_depth };
    let guaranteed_min_d = if !in_deep_endgame && effective_ms >= 800 {
        14.min(depth_cap)
    } else {
        2.min(depth_cap)
    };
    let hard_floor_deadline = start_time + Duration::from_millis((effective_ms as u64) * 3);
    let key_root = zobrist_hash(me, opp) ^ EVAL_OMNI_SALT;

    let stop_mid = AtomicBool::new(false);
    let mid_results: Vec<(i32, i32, i32, i64)> = std::thread::scope(|s| {
        let mut handles = Vec::with_capacity(smp_threads);
        for tid in 0..smp_threads {
            let stop_ref = &stop_mid;
            handles.push(s.spawn(move || {
                let mut tt_handle: &SharedTT = shared_tt;
                let mut ctx = SearchCtx {
                    deadline: Some(if in_deep_endgame { warm_deadline } else { total_deadline }),
                    stop: Some(stop_ref),
                    search_gen: my_gen,
                    timed_out: false,
                    nodes: 0,
                    exact_empties: exact_thr.min(11),
                    eval_mode: 2,
                    use_mpc: true,
                    exact_depth_tt: false,
                    killers: [[-1; 2]; 64],
                    history: [0; 64],
                };
                let mut ordered = [0i32; 64];
                order_moves_omni(moves, me, opp, -1, -1, -1, &ctx.history, &tt_handle, &mut ordered);
                let mut best_sq = ordered[0];
                let mut best_score = 0i32;
                let mut comp_d = 0i32;

                // Edax-style even-ply iterative deepening (2, 4, 6, 8, 10, 12, 14, 16, 18, 20):
                // eliminates odd/even tempo oscillation (~7 discs), keeps aspiration windows tight,
                // and guarantees 100% same-parity TT reuse across iterations.
                let mut d = 2;
                while d <= depth_cap {
                    // Lazy SMP helper diversity: helpers leapfrog selected even depths to fill TT ahead of main
                    if tid > 0 && d >= 4 && d < depth_cap && (((d / 2) + tid as i32) % 3 == 0) {
                        d += 2;
                        continue;
                    }
                    if !in_deep_endgame {
                        ctx.deadline = Some(if d <= guaranteed_min_d {
                            hard_floor_deadline
                        } else {
                            total_deadline
                        });
                        if d > guaranteed_min_d && Instant::now() >= total_deadline {
                            break;
                        }
                    }
                    if stop_ref.load(Ordering::Relaxed) || SEARCH_GEN.load(Ordering::Relaxed) != my_gen {
                        break;
                    }

                    let (mut asp_alpha, mut asp_beta) = if d >= 4
                        && best_score.abs() < EXACT_WIN_BASE - 100_000
                    {
                        let delta = 250 + ((tid as i32) % 4) * 60;
                        (best_score - delta, best_score + delta)
                    } else {
                        (-INF, INF)
                    };

                    let mut cur_best_sq = best_sq;
                    let mut cur_best;
                    let mut window_step = 0;

                    loop {
                        cur_best = -INF;
                        let mut alpha = asp_alpha;
                        let beta = asp_beta;

                        let tt_move = tt_handle
                            .probe_key(key_root)
                            .map(|e| e.best_move as i32)
                            .unwrap_or(best_sq);
                        order_moves_omni(moves, me, opp, tt_move, -1, -1, &ctx.history, &tt_handle, &mut ordered);
                        // Rotate secondary root moves slightly across helpers to explore diverse branches
                        if tid > 0 && n > 2 {
                            let rot = tid % (n - 1);
                            if rot > 0 {
                                ordered[1..n].rotate_left(rot);
                            }
                        }

                        for i in 0..n {
                            let sq = ordered[i];
                            let bit = 1u64 << sq;
                            let flips = calc_flips_bit(me, opp, bit);
                            let nme = me | bit | flips;
                            let nopp = opp ^ flips;
                            let val = if i == 0 {
                                -negamax(nopp, nme, d - 1, 1, -beta, -alpha, &mut ctx, &mut tt_handle)
                            } else {
                                let probe = -negamax(nopp, nme, d - 1, 1, -alpha - 1, -alpha, &mut ctx, &mut tt_handle);
                                if !ctx.timed_out && probe > alpha && probe < beta {
                                    -negamax(nopp, nme, d - 1, 1, -beta, -alpha, &mut ctx, &mut tt_handle)
                                } else {
                                    probe
                                }
                            };
                            if ctx.timed_out { break; }
                            if val > cur_best {
                                cur_best = val;
                                cur_best_sq = sq;
                            }
                            if val > alpha { alpha = val; }
                            if alpha >= beta { break; }
                        }

                        if ctx.timed_out { break; }
                        if cur_best <= asp_alpha && asp_alpha > -INF {
                            window_step += 1;
                            asp_alpha = if window_step == 1 { best_score - 600 } else { -INF };
                            continue;
                        }
                        if cur_best >= asp_beta && asp_beta < INF {
                            window_step += 1;
                            asp_beta = if window_step == 1 { best_score + 600 } else { INF };
                            continue;
                        }
                        break;
                    }

                    if ctx.timed_out { break; }
                    best_sq = cur_best_sq;
                    best_score = cur_best;
                    comp_d = d;

                    tt_handle.store_entry(TTEntry {
                        key: key_root,
                        value: best_score,
                        depth: d.min(127) as i8,
                        best_move: best_sq as i8,
                        bound: Bound::Exact,
                        pure: false,
                    });

                    // If ANY thread completes guaranteed_min_d after soft deadline, stop the whole team!
                    if !in_deep_endgame && comp_d >= guaranteed_min_d && Instant::now() >= total_deadline {
                        stop_ref.store(true, Ordering::Relaxed);
                        break;
                    }
                    if best_score.abs() >= EXACT_WIN_BASE - 100_000 {
                        stop_ref.store(true, Ordering::Relaxed);
                        break;
                    }
                    d += 2;
                }

                if tid == 0 {
                    stop_ref.store(true, Ordering::Relaxed);
                }
                (best_sq, best_score, comp_d, ctx.nodes)
            }));
        }
        handles.into_iter().map(|h| h.join().unwrap()).collect()
    });

    // Pick deepest completed result across all SMP workers (preferring main thread on ties)
    let mut final_best_sq = mid_results[0].0;
    let mut final_best_score = mid_results[0].1;
    let mut completed_depth = mid_results[0].2;
    let mut total_nodes: i64 = 0;
    for &(sq, sc, d, nd) in &mid_results {
        total_nodes += nd;
        if d > completed_depth {
            final_best_sq = sq;
            final_best_score = sc;
            completed_depth = d;
        }
    }

    // Parallel Stage 2 (WLD) & Stage 3 (Exact) Deep Endgame on shared lock-free TT
    if in_deep_endgame && Instant::now() < total_deadline && SEARCH_GEN.load(Ordering::Relaxed) == my_gen {
        let stop_wld = AtomicBool::new(false);
        let wld_results: Vec<(bool, i32, i32, i64)> = std::thread::scope(|s| {
            let mut handles = Vec::with_capacity(smp_threads);
            for tid in 0..smp_threads {
                let stop_ref = &stop_wld;
                handles.push(s.spawn(move || {
                    let mut tt_handle: &SharedTT = shared_tt;
                    let mut ctx = SearchCtx {
                        deadline: Some(total_deadline),
                        stop: Some(stop_ref),
                        search_gen: my_gen,
                        timed_out: false,
                        nodes: 0,
                        exact_empties: exact_thr.min(12),
                        eval_mode: 2,
                        use_mpc: true,
                        exact_depth_tt: false,
                        killers: [[-1; 2]; 64],
                        history: [0; 64],
                    };
                    let mut ordered = [0i32; 64];
                    order_endgame_moves(moves, me, opp, empty, final_best_sq, &mut ordered);
                    if tid > 0 && n > 2 {
                        let rot = tid % (n - 1);
                        if rot > 0 {
                            ordered[1..n].rotate_left(rot);
                        }
                    }
                    let wld_res = root_solve_exact(me, opp, empties, &ordered, n, -1, 1, &mut ctx, &mut tt_handle);
                    let ok = !ctx.timed_out;
                    if ok {
                        stop_ref.store(true, Ordering::Relaxed);
                    }
                    (ok, wld_res.0, wld_res.1, ctx.nodes)
                }));
            }
            handles.into_iter().map(|h| h.join().unwrap()).collect()
        });

        let mut wld_solved: Option<(i32, i32)> = None;
        for &(ok, sq, val, nd) in &wld_results {
            total_nodes += nd;
            if ok && wld_solved.is_none() {
                wld_solved = Some((sq, val));
            }
        }

        if let Some((w_sq, w_val)) = wld_solved {
            final_best_sq = w_sq;
            final_best_score = if w_val == 0 { 0 } else { exact_to_score(w_val) };
            completed_depth = empties;

            if empties <= exact_thr && Instant::now() < total_deadline && SEARCH_GEN.load(Ordering::Relaxed) == my_gen {
                let (ex_lo, ex_hi) = if w_val > 0 {
                    (0, 65)
                } else if w_val < 0 {
                    (-65, 0)
                } else {
                    (-65, 65)
                };
                let stop_ex = AtomicBool::new(false);
                let ex_results: Vec<(bool, i32, i32, i64)> = std::thread::scope(|s| {
                    let mut handles = Vec::with_capacity(smp_threads);
                    for tid in 0..smp_threads {
                        let stop_ref = &stop_ex;
                        handles.push(s.spawn(move || {
                            let mut tt_handle: &SharedTT = shared_tt;
                            let mut ctx = SearchCtx {
                                deadline: Some(total_deadline),
                                stop: Some(stop_ref),
                                search_gen: my_gen,
                                timed_out: false,
                                nodes: 0,
                                exact_empties: exact_thr.min(12),
                                eval_mode: 2,
                                use_mpc: true,
                                exact_depth_tt: false,
                                killers: [[-1; 2]; 64],
                                history: [0; 64],
                            };
                            let mut ordered = [0i32; 64];
                            order_endgame_moves(moves, me, opp, empty, final_best_sq, &mut ordered);
                            if tid > 0 && n > 2 {
                                let rot = tid % (n - 1);
                                if rot > 0 {
                                    ordered[1..n].rotate_left(rot);
                                }
                            }
                            let ex_res = root_solve_exact(me, opp, empties, &ordered, n, ex_lo, ex_hi, &mut ctx, &mut tt_handle);
                            let ok = !ctx.timed_out;
                            if ok {
                                stop_ref.store(true, Ordering::Relaxed);
                            }
                            (ok, ex_res.0, ex_res.1, ctx.nodes)
                        }));
                    }
                    handles.into_iter().map(|h| h.join().unwrap()).collect()
                });

                for &(ok, sq, diff, nd) in &ex_results {
                    total_nodes += nd;
                    if ok && res.is_exact == 0 {
                        final_best_sq = sq;
                        res.exact_diff = diff;
                        res.is_exact = 1;
                        final_best_score = exact_to_score(diff);
                    }
                }
            }
        }
    }

    res.best_move = final_best_sq;
    res.score_cp = final_best_score;
    res.depth_reached = completed_depth.max(1);
    res.nodes_searched = total_nodes;
    if res.is_exact == 0 && final_best_score.abs() >= EXACT_WIN_BASE {
        res.is_exact = 1;
        res.exact_diff = if final_best_score > 0 {
            (final_best_score - EXACT_WIN_BASE) / 1000
        } else {
            (final_best_score + EXACT_WIN_BASE) / 1000
        };
    }
    res
}

#[no_mangle]
pub extern "C" fn oe_search(
    black: u64,
    white: u64,
    turn: i32,
    level: i32,
    max_time_ms: i32,
) -> OeSearchResult {
    let mut res = OeSearchResult { best_move: -1, ..Default::default() };
    let (me, opp) = if turn == 0 { (black, white) } else { (white, black) };
    let moves = legal_moves(me, opp);
    if moves == 0 {
        res.score_cp = if level >= 10 {
            evaluate_omni(me, opp)
        } else if level >= 9 {
            evaluate_unbeatable(me, opp)
        } else {
            evaluate_position(me, opp)
        };
        return res;
    }

    // Immediate single-move shortcut (no need to burn clock when forced!)
    if moves.count_ones() == 1 {
        let only_sq = moves.trailing_zeros() as i32;
        let empties = 64 - (me | opp).count_ones() as i32;
        if empties > 14 {
            let bit = 1u64 << only_sq;
            let flips = calc_flips_bit(me, opp, bit);
            res.best_move = only_sq;
            res.score_cp = if level >= 10 {
                -evaluate_omni(opp ^ flips, me | bit | flips)
            } else if level >= 9 {
                -evaluate_unbeatable(opp ^ flips, me | bit | flips)
            } else {
                -evaluate_position(opp ^ flips, me | bit | flips)
            };
            res.depth_reached = 1;
            res.nodes_searched = 1;
            return res;
        }
    }

    let empty = !(me | opp);
    let empties = empty.count_ones() as i32;

    let zero_hist = [0i32; 64];
    let mut ordered = [0i32; 64];
    let n = order_moves(moves, me, opp, -1, -1, -1, &zero_hist, level >= 9, &mut ordered);

    if level <= 1 {
        let mut best_sq = ordered[0];
        let mut best_flips = -1i32;
        let mut tmp = moves;
        while tmp != 0 {
            let sq = tmp.trailing_zeros() as i32;
            tmp &= tmp - 1;
            let fl = calc_flips_bit(me, opp, 1u64 << sq).count_ones() as i32;
            if fl > best_flips {
                best_flips = fl;
                best_sq = sq;
            }
        }
        res.best_move = best_sq;
        res.score_cp = best_flips * 20;
        res.depth_reached = 1;
        res.nodes_searched = n as i64;
        return res;
    }

    // (max_depth, exact_thr, wld_thr, default_ms, eval_mode, use_mpc)
    let (max_depth, exact_thr, wld_thr, default_ms, eval_mode, use_mpc) = match level {
        2 => (1, 0, 0, 200, 0u8, false),
        3 => (2, 0, 0, 200, 0u8, false),
        4 => (4, 6, 6, 300, 0u8, false),
        5 => (6, 10, 10, 400, 0u8, false),
        6 => (9, 14, 14, 600, 0u8, false),
        7 => (12, 16, 16, 1000, 0u8, false),
        8 => (14, 18, 18, 1400, 0u8, false),  // Unbeatable v1
        9 => (18, 20, 24, 1500, 1u8, true),   // Unbeatable v2
        _ => (20, 22, 24, 1800, 2u8, true),   // Omni (12-stage 11-Pat Neural + LMR + Stability/ETC)
    };

    let effective_ms = if max_time_ms > 0 { max_time_ms } else { default_ms };

    // Use Lock-Free Lazy SMP Multi-Core Search for Omni (level >= 10) across all available cores!
    let smp_n = effective_smp_threads();
    if eval_mode == 2 && smp_n > 1 && effective_ms >= 200 && empties > 14 {
        return oe_search_omni_smp(
            me, opp, moves, empty, empties, n, max_depth, exact_thr, wld_thr, effective_ms, smp_n,
        );
    }

    let my_gen = SEARCH_GEN.load(Ordering::Relaxed);
    let start_time = Instant::now();
    let total_deadline = start_time + Duration::from_millis(effective_ms as u64);

    let mut ctx = SearchCtx {
        deadline: Some(total_deadline),
        stop: None,
        search_gen: my_gen,
        timed_out: false,
        nodes: 0,
        exact_empties: exact_thr.min(12),
        eval_mode,
        use_mpc,
        exact_depth_tt: false,
        killers: [[-1; 2]; 64],
        history: [0; 64],
    };

    // Fast direct exact solve for <= 14 empties (with unrolled 1..4 leaves this takes < 15ms!)
    if empties <= exact_thr.min(14) {
        order_endgame_moves(moves, me, opp, empty, -1, &mut ordered);
        let exact_res = with_tt(|tt| {
            root_solve_exact(me, opp, empties, &ordered, n, -65, 65, &mut ctx, tt)
        });
        if !ctx.timed_out {
            res.best_move = exact_res.0;
            res.exact_diff = exact_res.1;
            res.is_exact = 1;
            res.score_cp = exact_to_score(exact_res.1);
            res.depth_reached = empties;
            res.nodes_searched = ctx.nodes;
            return res;
        }
        ctx.timed_out = false;
        ctx.exact_empties = 10;
        ctx.deadline = Some(Instant::now() + Duration::from_millis((effective_ms / 2).max(150) as u64));
    }

    // For deep endgame (15..=wld_thr empties), reserve majority of time for WLD + Exact solve
    let in_deep_endgame = empties <= wld_thr && empties > 14;
    if in_deep_endgame {
        let warm_ms = if eval_mode == 2 {
            ((effective_ms as i64) * 35 / 100).clamp(80, 500) as u64
        } else {
            ((effective_ms as i64) * 25 / 100).clamp(60, 350) as u64
        };
        ctx.deadline = Some(start_time + Duration::from_millis(warm_ms));
        ctx.exact_empties = 11;
    } else {
        ctx.exact_empties = exact_thr.min(11);
    }

    let (mut final_best_sq, mut final_best_score, mut completed_depth) = with_tt(|tt| {
        let mut final_best_sq = ordered[0];
        let mut final_best_score = 0i32;
        let mut completed_depth = 0i32;
        let key_root = zobrist_hash(me, opp) ^ ctx.tt_salt();
        let idx_root = (key_root as usize) & (TT_BUCKETS - 1);

        let depth_cap = if in_deep_endgame {
            max_depth.min(if ctx.eval_mode == 2 { 13 } else { 10 })
        } else {
            max_depth
        };
        let guaranteed_min_d = if ctx.eval_mode == 2 && !in_deep_endgame && effective_ms >= 800 {
            14.min(depth_cap)
        } else {
            1
        };
        let hard_floor_deadline = start_time + Duration::from_millis((effective_ms as u64) * 3);

        for d in 1..=depth_cap {
            if !in_deep_endgame {
                ctx.deadline = Some(if d <= guaranteed_min_d {
                    hard_floor_deadline
                } else {
                    total_deadline
                });
                if d > guaranteed_min_d && Instant::now() >= total_deadline {
                    break;
                }
            }
            // Aspiration window for Unbeatable v2 & Omni at depth >= 4
            let (mut asp_alpha, mut asp_beta) = if ctx.eval_mode > 0
                && d >= 4
                && final_best_score.abs() < EXACT_WIN_BASE - 100_000
            {
                let delta = if ctx.eval_mode == 2 { 250 } else { 150 };
                (final_best_score - delta, final_best_score + delta)
            } else {
                (-INF, INF)
            };

            let mut cur_best_sq = final_best_sq;
            let mut cur_best;
            let mut window_step = 0;

            loop {
                cur_best = -INF;
                let mut alpha = asp_alpha;
                let beta = asp_beta;

                let tt_move = tt[idx_root]
                    .probe(key_root)
                    .map(|e| e.best_move as i32)
                    .unwrap_or(final_best_sq);
                if ctx.eval_mode == 2 {
                    order_moves_omni(moves, me, opp, tt_move, -1, -1, &ctx.history, tt, &mut ordered);
                } else {
                    order_moves(moves, me, opp, tt_move, -1, -1, &ctx.history, ctx.eval_mode > 0, &mut ordered);
                }

                for i in 0..n {
                    let sq = ordered[i];
                    let bit = 1u64 << sq;
                    let flips = calc_flips_bit(me, opp, bit);
                    let nme = me | bit | flips;
                    let nopp = opp ^ flips;
                    let val = if i == 0 {
                        -negamax(nopp, nme, d - 1, 1, -beta, -alpha, &mut ctx, tt)
                    } else {
                        let probe = -negamax(nopp, nme, d - 1, 1, -alpha - 1, -alpha, &mut ctx, tt);
                        if !ctx.timed_out && probe > alpha && probe < beta {
                            -negamax(nopp, nme, d - 1, 1, -beta, -alpha, &mut ctx, tt)
                        } else {
                            probe
                        }
                    };
                    if ctx.timed_out { break; }
                    if val > cur_best {
                        cur_best = val;
                        cur_best_sq = sq;
                    }
                    if val > alpha { alpha = val; }
                    if alpha >= beta { break; }
                }

                if ctx.timed_out { break; }

                // Re-search if aspiration window failed low or high
                if cur_best <= asp_alpha && asp_alpha > -INF {
                    window_step += 1;
                    asp_alpha = if window_step == 1 { final_best_score - 600 } else { -INF };
                    continue;
                }
                if cur_best >= asp_beta && asp_beta < INF {
                    window_step += 1;
                    asp_beta = if window_step == 1 { final_best_score + 600 } else { INF };
                    continue;
                }
                break;
            }

            if ctx.timed_out { break; }
            final_best_sq = cur_best_sq;
            final_best_score = cur_best;
            completed_depth = d;

            tt[idx_root].store(TTEntry {
                key: key_root,
                value: final_best_score,
                depth: d.min(127) as i8,
                best_move: final_best_sq as i8,
                bound: Bound::Exact,
                pure: false,
            });

            if final_best_score.abs() >= EXACT_WIN_BASE - 100_000 {
                break;
            }
        }
        (final_best_sq, final_best_score, completed_depth)
    });

    // Stage 2 & 3 for deep endgame (15..=wld_thr): WLD zero-window proof -> Exact disc count!
    if in_deep_endgame && Instant::now() < total_deadline {
        ctx.timed_out = false;
        ctx.deadline = Some(total_deadline);
        order_endgame_moves(moves, me, opp, empty, final_best_sq, &mut ordered);

        // Stage 2: Fast WLD proof [-1, +1] (proves Win >= +1, Draw == 0, or Loss <= -1)
        let wld_res = with_tt(|tt| {
            root_solve_exact(me, opp, empties, &ordered, n, -1, 1, &mut ctx, tt)
        });

        if !ctx.timed_out {
            final_best_sq = wld_res.0;
            let wld_val = wld_res.1;
            if wld_val > 0 {
                final_best_score = exact_to_score(wld_val);
            } else if wld_val == 0 {
                final_best_score = 0;
            } else {
                final_best_score = exact_to_score(wld_val);
            }
            completed_depth = empties;

            // Stage 3: If within exact_thr and time remains, compute exact disc count
            // using tightened window [0, 65] for proven wins or [-65, 0] for proven losses!
            if empties <= exact_thr && Instant::now() < total_deadline {
                order_endgame_moves(moves, me, opp, empty, final_best_sq, &mut ordered);
                let (ex_lo, ex_hi) = if wld_val > 0 {
                    (0, 65)
                } else if wld_val < 0 {
                    (-65, 0)
                } else {
                    (-65, 65)
                };
                let exact_res = with_tt(|tt| {
                    root_solve_exact(me, opp, empties, &ordered, n, ex_lo, ex_hi, &mut ctx, tt)
                });
                if !ctx.timed_out {
                    final_best_sq = exact_res.0;
                    res.exact_diff = exact_res.1;
                    res.is_exact = 1;
                    final_best_score = exact_to_score(exact_res.1);
                }
            }
        }
    }

    res.best_move = final_best_sq;
    res.score_cp = final_best_score;
    res.depth_reached = completed_depth.max(1);
    res.nodes_searched = ctx.nodes;
    if res.is_exact == 0 && final_best_score.abs() >= EXACT_WIN_BASE {
        res.is_exact = 1;
        res.exact_diff = if final_best_score > 0 {
            (final_best_score - EXACT_WIN_BASE) / 1000
        } else {
            (final_best_score + EXACT_WIN_BASE) / 1000
        };
    }
    res
}

#[no_mangle]
pub unsafe extern "C" fn oe_analyze_moves(
    black: u64,
    white: u64,
    turn: i32,
    depth: i32,
    out_scores_64: *mut i32,
) -> i32 {
    if out_scores_64.is_null() {
        return 0;
    }
    let slice = std::slice::from_raw_parts_mut(out_scores_64, 64);
    slice.fill(i32::MIN);

    let (me, opp) = if turn == 0 { (black, white) } else { (white, black) };
    let moves = legal_moves(me, opp);
    if moves == 0 {
        return 0;
    }

    let target_d = depth.clamp(1, 12);
    let empties = (!(me | opp)).count_ones() as i32;
    let my_gen = SEARCH_GEN.load(Ordering::Relaxed);

    // Lightweight shallow accuracy check (d <= 3): run in thread-local TT so it NEVER touches
    // the 128 MiB SharedTT used by Omni AI & Heatmap.
    if target_d <= 3 {
        let deadline = Instant::now() + Duration::from_millis(250);
        let mut ctx = SearchCtx {
            deadline: Some(deadline),
            stop: None,
            search_gen: my_gen,
            timed_out: false,
            nodes: 0,
            exact_empties: 10,
            eval_mode: 2,
            use_mpc: false,
            exact_depth_tt: true,
            killers: [[-1; 2]; 64],
            history: [0; 64],
        };
        let n = with_tt(|tt| {
            let empty_hist = [0i32; 64];
            let mut ordered = [0i32; 64];
            let cnt = order_moves_omni(moves, me, opp, -1, -1, -1, &empty_hist, tt, &mut ordered);
            for i in 0..cnt {
                let sq = ordered[i];
                let bit = 1u64 << sq;
                let flips = calc_flips_bit(me, opp, bit);
                let sc = -negamax(
                    opp ^ flips,
                    me | bit | flips,
                    target_d - 1,
                    1,
                    -INF,
                    INF,
                    &mut ctx,
                    tt,
                );
                slice[sq as usize] = sc;
            }
            cnt
        });
        return n as i32;
    }

    let budget_ms: u64 = if target_d >= 12 {
        4500
    } else if target_d >= 10 {
        2800
    } else if target_d >= 6 {
        1400
    } else {
        350
    };
    let deadline = Instant::now() + Duration::from_millis(budget_ms);

    let shared_tt = get_shared_tt();
    let mut tt_ref: &SharedTT = shared_tt;
    let empty_hist = [0i32; 64];
    let mut ordered = [0i32; 64];
    let n = order_moves_omni(moves, me, opp, -1, -1, -1, &empty_hist, &tt_ref, &mut ordered);
    let workers = if target_d >= 5 { effective_smp_threads().min(n) } else { 1 };

    // Exact endgame fast-path: score every legal move with exact final disc difference
    // across all available CPU cores (<= 16 empties).
    if empties <= 16 && target_d >= 6 {
        let exact_scores: [AtomicI32; 64] = std::array::from_fn(|_| AtomicI32::new(i32::MIN));
        let next_idx = AtomicUsize::new(0);
        let timed_out_any = AtomicBool::new(false);

        if workers > 1 {
            let ordered_ref = &ordered[..n];
            let scores_ref = &exact_scores;
            let next_ref = &next_idx;
            let to_ref = &timed_out_any;
            std::thread::scope(|s| {
                for _ in 0..workers {
                    s.spawn(move || {
                        let mut tt_w: &SharedTT = shared_tt;
                        let mut ctx = SearchCtx {
                            deadline: Some(deadline),
                            stop: Some(to_ref),
                            search_gen: my_gen,
                            timed_out: false,
                            nodes: 0,
                            exact_empties: 16,
                            eval_mode: 2,
                            use_mpc: false,
                            exact_depth_tt: true,
                            killers: [[-1; 2]; 64],
                            history: [0; 64],
                        };
                        loop {
                            if to_ref.load(Ordering::Relaxed) {
                                break;
                            }
                            let i = next_ref.fetch_add(1, Ordering::Relaxed);
                            if i >= n {
                                break;
                            }
                            let sq = ordered_ref[i];
                            let bit = 1u64 << sq;
                            let flips = calc_flips_bit(me, opp, bit);
                            let diff = -solve_exact(
                                opp ^ flips,
                                me | bit | flips,
                                empties - 1,
                                -64,
                                64,
                                &mut ctx,
                                &mut tt_w,
                            );
                            if ctx.timed_out {
                                to_ref.store(true, Ordering::Relaxed);
                                break;
                            }
                            scores_ref[sq as usize].store(exact_to_score(diff), Ordering::Relaxed);
                        }
                    });
                }
            });
        } else {
            let mut ctx = SearchCtx {
                deadline: Some(deadline),
                stop: None,
                search_gen: my_gen,
                timed_out: false,
                nodes: 0,
                exact_empties: 16,
                eval_mode: 2,
                use_mpc: false,
                exact_depth_tt: true,
                killers: [[-1; 2]; 64],
                history: [0; 64],
            };
            for i in 0..n {
                let sq = ordered[i];
                let bit = 1u64 << sq;
                let flips = calc_flips_bit(me, opp, bit);
                let diff = -solve_exact(
                    opp ^ flips,
                    me | bit | flips,
                    empties - 1,
                    -64,
                    64,
                    &mut ctx,
                    &mut tt_ref,
                );
                if ctx.timed_out {
                    timed_out_any.store(true, Ordering::Relaxed);
                    break;
                }
                exact_scores[sq as usize].store(exact_to_score(diff), Ordering::Relaxed);
            }
        }

        if !timed_out_any.load(Ordering::Relaxed) {
            for i in 0..n {
                let sq = ordered[i] as usize;
                slice[sq] = exact_scores[sq].load(Ordering::Relaxed);
            }
            return n as i32;
        }
    }

    // Midgame Omni NNUE fixed-parity iterative deepening (2, 4, 6, 8, 10, 12 for even target_d;
    // pure exact alpha-beta with exact-depth TT cutoffs & full SharedTT move ordering —
    // 100% deterministic and consistent across repeated tests on the same position).
    let mid_deadline = if Instant::now() >= deadline {
        Instant::now() + Duration::from_millis(600)
    } else {
        deadline
    };
    let mut d = if (target_d & 1) == 0 { 2 } else { 3 };
    let mut has_completed = false;
    let mut seq_ctx = SearchCtx {
        deadline: Some(mid_deadline),
        stop: None,
        search_gen: my_gen,
        timed_out: false,
        nodes: 0,
        exact_empties: 14,
        eval_mode: 2,
        use_mpc: false,
        exact_depth_tt: true,
        killers: [[-1; 2]; 64],
        history: [0; 64],
    };

    while d <= target_d {
        let mut iter_scores = [i32::MIN; 64];
        let mut completed = true;

        if workers > 1 && d >= 6 {
            let par_scores: [AtomicI32; 64] = std::array::from_fn(|_| AtomicI32::new(i32::MIN));
            let next_idx = AtomicUsize::new(0);
            let timed_out_any = AtomicBool::new(false);
            let ordered_ref = &ordered[..n];
            let scores_ref = &par_scores;
            let next_ref = &next_idx;
            let to_ref = &timed_out_any;
            let allow_abort = has_completed;

            std::thread::scope(|s| {
                for _ in 0..workers {
                    s.spawn(move || {
                        let mut tt_w: &SharedTT = shared_tt;
                        let mut ctx = SearchCtx {
                            deadline: Some(mid_deadline),
                            stop: Some(to_ref),
                            search_gen: my_gen,
                            timed_out: false,
                            nodes: 0,
                            exact_empties: 14,
                            eval_mode: 2,
                            use_mpc: false,
                            exact_depth_tt: true,
                            killers: [[-1; 2]; 64],
                            history: [0; 64],
                        };
                        loop {
                            if allow_abort && to_ref.load(Ordering::Relaxed) {
                                break;
                            }
                            let i = next_ref.fetch_add(1, Ordering::Relaxed);
                            if i >= n {
                                break;
                            }
                            let sq = ordered_ref[i];
                            let bit = 1u64 << sq;
                            let flips = calc_flips_bit(me, opp, bit);
                            let sc = -negamax(
                                opp ^ flips,
                                me | bit | flips,
                                d - 1,
                                1,
                                -INF,
                                INF,
                                &mut ctx,
                                &mut tt_w,
                            );
                            if ctx.timed_out && allow_abort {
                                to_ref.store(true, Ordering::Relaxed);
                                break;
                            }
                            scores_ref[sq as usize].store(sc, Ordering::Relaxed);
                        }
                    });
                }
            });

            if timed_out_any.load(Ordering::Relaxed) && has_completed {
                completed = false;
            } else {
                for i in 0..n {
                    let sq = ordered[i] as usize;
                    iter_scores[sq] = par_scores[sq].load(Ordering::Relaxed);
                }
            }
        } else {
            seq_ctx.timed_out = false;
            for i in 0..n {
                let sq = ordered[i];
                let bit = 1u64 << sq;
                let flips = calc_flips_bit(me, opp, bit);
                let sc = -negamax(
                    opp ^ flips,
                    me | bit | flips,
                    d - 1,
                    1,
                    -INF,
                    INF,
                    &mut seq_ctx,
                    &mut tt_ref,
                );
                if seq_ctx.timed_out && has_completed {
                    completed = false;
                    break;
                }
                iter_scores[sq as usize] = sc;
            }
        }

        if !completed {
            break;
        }
        for i in 0..n {
            let sq = ordered[i] as usize;
            slice[sq] = iter_scores[sq];
        }
        has_completed = true;
        // Sort ordered moves by descending score for optimal TT move ordering on next even ply.
        for i in 1..n {
            let sq = ordered[i];
            let sc = iter_scores[sq as usize];
            let mut j = i;
            while j > 0 && iter_scores[ordered[j - 1] as usize] < sc {
                ordered[j] = ordered[j - 1];
                j -= 1;
            }
            ordered[j] = sq;
        }
        if Instant::now() >= mid_deadline || SEARCH_GEN.load(Ordering::Relaxed) != my_gen {
            break;
        }
        d += 2;
    }

    n as i32
}

#[no_mangle]
pub unsafe extern "C" fn oe_generate_xot(
    seed: u64,
    plies: i32,
    out_black: *mut u64,
    out_white: *mut u64,
    out_turn: *mut i32,
    out_moves: *mut i32,
    out_len: *mut i32,
) -> i32 {
    let target_plies = plies.clamp(4, 12);
    let mut rng = if seed != 0 { seed } else { 0x1234_5678_9ABC_DEF0 };

    for attempt in 0..40 {
        let mut black = (1u64 << 28) | (1u64 << 35);
        let mut white = (1u64 << 27) | (1u64 << 36);
        let mut turn = 0i32;
        let mut recorded = [0i32; 16];
        let mut len = 0usize;
        let mut ok = true;

        for _ in 0..target_plies {
            let (mut me, mut opp) = if turn == 0 { (black, white) } else { (white, black) };
            let moves = legal_moves(me, opp);
            if moves == 0 {
                ok = false;
                break;
            }
            let mut list = [0i32; 36];
            let mut n = 0usize;
            let mut tmp = moves;
            while tmp != 0 {
                let sq = tmp.trailing_zeros() as i32;
                tmp &= tmp - 1;
                if (0x0042_0000_0000_4200u64 & (1u64 << sq)) == 0 {
                    list[n] = sq;
                    n += 1;
                }
            }
            if n == 0 {
                tmp = moves;
                while tmp != 0 {
                    list[n] = tmp.trailing_zeros() as i32;
                    tmp &= tmp - 1;
                    n += 1;
                }
            }
            let sq = list[(splitmix64_next(&mut rng) % (n as u64)) as usize];
            let flips = calc_flips(me, opp, sq);
            me |= (1u64 << sq) | flips;
            opp ^= flips;
            if turn == 0 { black = me; white = opp; } else { white = me; black = opp; }
            recorded[len] = sq;
            len += 1;
            turn ^= 1;
        }

        if !ok { continue; }
        let eval = oe_evaluate_heuristic(black, white, turn);
        if eval.abs() <= 450 || attempt == 39 {
            if !out_black.is_null() { *out_black = black; }
            if !out_white.is_null() { *out_white = white; }
            if !out_turn.is_null() { *out_turn = turn; }
            if !out_len.is_null() { *out_len = len as i32; }
            if !out_moves.is_null() {
                let out_slice = std::slice::from_raw_parts_mut(out_moves, len);
                out_slice.copy_from_slice(&recorded[..len]);
            }
            return 1;
        }
    }
    0
}

#[no_mangle]
pub extern "C" fn oe_clear_tt() {
    with_tt(|tt| tt.fill(TTBucket::default()));
    if let Some(st) = SHARED_TT.get() {
        st.clear();
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn bit(r: usize, c: usize) -> u64 { 1u64 << (r * 8 + c) }

    fn ref_flips(me: u64, opp: u64, sq: i32) -> u64 {
        let r0 = sq / 8;
        let c0 = sq % 8;
        let dirs = [(-1, -1), (-1, 0), (-1, 1), (0, -1), (0, 1), (1, -1), (1, 0), (1, 1)];
        let mut total = 0u64;
        for (dr, dc) in dirs {
            let mut r = r0 + dr;
            let mut c = c0 + dc;
            let mut line = 0u64;
            while (0..8).contains(&r) && (0..8).contains(&c) {
                let b = 1u64 << (r * 8 + c);
                if (opp & b) != 0 {
                    line |= b;
                } else if (me & b) != 0 {
                    total |= line;
                    break;
                } else {
                    break;
                }
                r += dr;
                c += dc;
            }
        }
        total
    }

    fn ref_exact_minimax(me: u64, opp: u64, passed: bool) -> i32 {
        let moves = legal_moves(me, opp);
        if moves == 0 {
            if passed {
                return me.count_ones() as i32 - opp.count_ones() as i32;
            }
            return -ref_exact_minimax(opp, me, true);
        }
        let mut best = -65;
        let mut tmp = moves;
        while tmp != 0 {
            let sq = tmp.trailing_zeros() as i32;
            tmp &= tmp - 1;
            let fl = ref_flips(me, opp, sq);
            let v = -ref_exact_minimax(opp ^ fl, me | (1u64 << sq) | fl, false);
            if v > best { best = v; }
        }
        best
    }

    #[test]
    fn legal_moves_and_flips_initial() {
        let black = bit(3, 4) | bit(4, 3);
        let white = bit(3, 3) | bit(4, 4);
        let expected = bit(2, 3) | bit(3, 2) | bit(4, 5) | bit(5, 4);
        assert_eq!(legal_moves(black, white), expected);

        let mut nme = 0u64;
        let mut nopp = 0u64;
        let flips = unsafe { oe_apply_move(black, white, 19, &mut nme, &mut nopp) };
        assert_eq!(flips, bit(3, 3));
        assert_eq!(nme.count_ones(), 4);
        assert_eq!(nopp.count_ones(), 1);
    }

    #[test]
    fn branchless_flips_match_reference() {
        let mut rng = 0xCAFE_BABE_1234_5678u64;
        for _ in 0..200 {
            let mut b = bit(3, 4) | bit(4, 3);
            let mut w = bit(3, 3) | bit(4, 4);
            let mut turn = 0;
            for _ in 0..35 {
                let (me, opp) = if turn == 0 { (b, w) } else { (w, b) };
                let moves = legal_moves(me, opp);
                if moves == 0 {
                    turn ^= 1;
                    continue;
                }
                let mut m = moves;
                let mut chosen = -1;
                let mut k = 0u64;
                while m != 0 {
                    let sq = m.trailing_zeros() as i32;
                    m &= m - 1;
                    assert_eq!(calc_flips(me, opp, sq), ref_flips(me, opp, sq));
                    k += 1;
                    if splitmix64_next(&mut rng) % k == 0 {
                        chosen = sq;
                    }
                }
                let fl = calc_flips(me, opp, chosen);
                if turn == 0 { b |= (1u64 << chosen) | fl; w ^= fl; }
                else { w |= (1u64 << chosen) | fl; b ^= fl; }
                turn ^= 1;
            }
        }
    }

    #[test]
    fn exact_unrolled_leaves_match_minimax() {
        let mut rng = 0xDEAD_BEEF_9988_7766u64;
        let mut tested = 0;
        for _ in 0..400 {
            let mut b = bit(3, 4) | bit(4, 3);
            let mut w = bit(3, 3) | bit(4, 4);
            let mut turn = 0;
            loop {
                let empties = 64 - (b | w).count_ones() as i32;
                if empties <= 6 {
                    let (me, opp) = if turn == 0 { (b, w) } else { (w, b) };
                    let expected = ref_exact_minimax(me, opp, false);
                    let mut ctx = SearchCtx {
                        deadline: None,
                        stop: None,
                        search_gen: SEARCH_GEN.load(Ordering::Relaxed),
                        timed_out: false,
                        nodes: 0,
                        exact_empties: 10,
                        eval_mode: 1,
                        use_mpc: false,
                        exact_depth_tt: false,
                        killers: [[-1; 2]; 64],
                        history: [0; 64],
                    };
                    let got = with_tt(|tt| solve_exact(me, opp, empties, -65, 65, &mut ctx, tt));
                    assert_eq!(got, expected, "Mismatch at empties={empties}");
                    tested += 1;
                    break;
                }
                let (me, opp) = if turn == 0 { (b, w) } else { (w, b) };
                let moves = legal_moves(me, opp);
                if moves == 0 {
                    if legal_moves(opp, me) == 0 { break; }
                    turn ^= 1;
                    continue;
                }
                let mut list = [0i32; 36];
                let mut n = 0;
                let mut tmp = moves;
                while tmp != 0 {
                    list[n] = tmp.trailing_zeros() as i32;
                    tmp &= tmp - 1;
                    n += 1;
                }
                let sq = list[(splitmix64_next(&mut rng) % n as u64) as usize];
                let fl = calc_flips(me, opp, sq);
                if turn == 0 { b |= (1u64 << sq) | fl; w ^= fl; }
                else { w |= (1u64 << sq) | fl; b ^= fl; }
                turn ^= 1;
            }
            if tested >= 40 { break; }
        }
        assert!(tested >= 30);
    }

    #[test]
    fn stable_discs_exact_axes() {
        // Corner A1 + B1 + A2 are stable, but B2 is NOT stable until C1 or A3 is also stable
        let p = bit(0, 0) | bit(0, 1) | bit(1, 0) | bit(1, 1);
        let st = stable_discs(p, p);
        assert_eq!(st, bit(0, 0) | bit(0, 1) | bit(1, 0));

        // Adding C1 makes B2 stable along NE-SW too!
        let p2 = p | bit(0, 2);
        let st2 = stable_discs(p2, p2);
        assert_eq!(st2, p2);
    }

    #[test]
    fn unbeatable_mode_searches_deep_and_solves_exact_endgame() {
        let black = bit(3, 4) | bit(4, 3);
        let white = bit(3, 3) | bit(4, 4);
        let r = oe_search(black, white, 0, 8, 400);
        assert!(r.best_move >= 0);
        assert!(r.depth_reached >= 7);
        assert!(r.nodes_searched > 100);

        let mut scores = [0i32; 64];
        let cnt = unsafe { oe_analyze_moves(black, white, 0, 4, scores.as_mut_ptr()) };
        assert_eq!(cnt, 4);
        assert_ne!(scores[19], i32::MIN);
        assert_eq!(scores[0], i32::MIN);

        let b_end = (!0u64) ^ bit(7, 7) ^ bit(7, 6);
        let w_end = bit(7, 6);
        let ex = oe_search(b_end, w_end, 0, 8, 500);
        assert_eq!(ex.best_move, 63);
        assert_eq!(ex.is_exact, 1);
        assert_eq!(ex.exact_diff, 64);
    }

    #[test]
    fn xot_opening_generator() {
        let (mut xb, mut xw, mut xturn, mut xlen) = (0u64, 0u64, 0i32, 0i32);
        let mut xmoves = [0i32; 16];
        let ok = unsafe { oe_generate_xot(42, 8, &mut xb, &mut xw, &mut xturn, xmoves.as_mut_ptr(), &mut xlen) };
        assert_eq!(ok, 1);
        assert_eq!(xlen, 8);
        assert_eq!((xb | xw).count_ones(), 12);
    }

    #[test]
    fn shared_tt_preserves_deep_entries_and_heatmap_is_consistent() {
        let tt = SharedTT::new();
        let key = 0x1234_5678_9ABC_DEF0u64;
        tt.store(TTEntry {
            key,
            value: 1234,
            depth: 14,
            best_move: 19,
            bound: Bound::Exact,
            pure: true,
        });
        // Shallower write for the same key must NEVER overwrite depth 14 in deep slot.
        tt.store(TTEntry {
            key,
            value: -999,
            depth: 6,
            best_move: 26,
            bound: Bound::Lower,
            pure: true,
        });
        let got_deep = tt.probe(key).expect("deep entry preserved");
        assert_eq!(got_deep.depth, 14);
        assert_eq!(got_deep.value, 1234);
        let got_exact6 = tt.probe_for_depth(key, 6, true).expect("recent depth 6 cached");
        assert_eq!(got_exact6.depth, 6);
        assert_eq!(got_exact6.value, -999);

        // Midgame heatmap must remain bit-for-bit identical before/after oe_search and depth-3 checks.
        let black = bit(0, 4) | bit(1, 2) | bit(1, 3) | bit(2, 2) | bit(2, 3)
            | bit(3, 3) | bit(3, 4) | bit(4, 1) | bit(4, 2) | bit(4, 3) | bit(4, 4) | bit(4, 5)
            | bit(5, 4) | bit(5, 5) | bit(6, 3) | bit(6, 5) | bit(7, 3);
        let white = bit(2, 1) | bit(3, 0) | bit(3, 1) | bit(3, 2) | bit(4, 0)
            | bit(5, 0) | bit(5, 1) | bit(5, 2) | bit(5, 3) | bit(6, 0) | bit(6, 2) | bit(6, 4)
            | bit(7, 5);
        oe_clear_tt();
        let mut s1 = [0i32; 64];
        let mut s2 = [0i32; 64];
        let mut s3 = [0i32; 64];
        unsafe { oe_analyze_moves(black, white, 0, 10, s1.as_mut_ptr()) };
        let _ = oe_search(black, white, 0, 10, 600);
        unsafe { oe_analyze_moves(black, white, 0, 3, s3.as_mut_ptr()) };
        unsafe { oe_analyze_moves(black, white, 0, 10, s2.as_mut_ptr()) };
        assert_eq!(s1, s2, "Heatmap scores must remain identical after deep search and shallow checks");
    }
}
