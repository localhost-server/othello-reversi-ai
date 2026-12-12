//! Pure-Rust multi-threaded 100-game head-to-head benchmark with exact per-move timing telemetry.
//!
//! Usage:
//!   bench_match <p1_level> <p1_ms> <p2_level> <p2_ms> [num_openings=50] [threads=8] [out_json]
//!
//! Plays `num_openings * 2` games (depth-verified balanced 6-ply openings, swapped Black/White).

use othello_engine::{oe_apply_move, oe_clear_tt, oe_legal_moves, oe_search, oe_set_smp_threads};
use std::env;
use std::fs;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::Instant;

struct Rng64(u64);
impl Rng64 {
    fn next(&mut self) -> u64 {
        let mut x = self.0;
        x ^= x << 13;
        x ^= x >> 7;
        x ^= x << 17;
        self.0 = x;
        x
    }
}

fn generate_balanced_openings(count: usize, seed: u64) -> Vec<(u64, u64, i32)> {
    let mut rng = Rng64(seed);
    let b0 = (1u64 << 28) | (1u64 << 35);
    let w0 = (1u64 << 27) | (1u64 << 36);
    let x_sq = (1u64 << 9) | (1u64 << 14) | (1u64 << 49) | (1u64 << 54);
    let mut ops = Vec::with_capacity(count);
    while ops.len() < count {
        let (mut b, mut w, mut turn) = (b0, w0, 0i32);
        let mut ok = true;
        for _ in 0..6 {
            let (me, opp) = if turn == 0 { (b, w) } else { (w, b) };
            let m = oe_legal_moves(me, opp);
            if m == 0 {
                ok = false;
                break;
            }
            let non_x = m & !x_sq;
            let pool = if non_x != 0 { non_x } else { m };
            let cnt = pool.count_ones() as usize;
            let pick = (rng.next() as usize) % cnt;
            let mut tmp = pool;
            let mut sq = 0i32;
            for k in 0..=pick {
                sq = tmp.trailing_zeros() as i32;
                tmp &= tmp - 1;
                if k == pick {
                    break;
                }
            }
            let (mut nme, mut nopp) = (0u64, 0u64);
            unsafe { oe_apply_move(me, opp, sq, &mut nme, &mut nopp) };
            if turn == 0 {
                b = nme;
                w = nopp;
            } else {
                w = nme;
                b = nopp;
            }
            turn ^= 1;
        }
        if !ok || ops.contains(&(b, w, turn)) {
            continue;
        }
        let ev = oe_search(b, w, turn, 9, 40).score_cp;
        if ev.abs() <= 180 {
            ops.push((b, w, turn));
        }
    }
    ops
}

struct GameRecord {
    opening_idx: usize,
    p1_black: bool,
    p1_discs: i32,
    p2_discs: i32,
    p1_move_ms: Vec<f64>,
    p1_mid_ms: Vec<f64>,
    p1_end_ms: Vec<f64>,
    p1_forced_ms: Vec<f64>,
}

fn play_game(
    opening_idx: usize,
    p1_black: bool,
    ob: u64,
    ow: u64,
    ot: i32,
    p1_lvl: i32,
    p1_ms: i32,
    p2_lvl: i32,
    p2_ms: i32,
    clear_tt: bool,
) -> GameRecord {
    if clear_tt {
        oe_clear_tt();
    }
    let (mut b, mut w, mut turn) = (ob, ow, ot);
    let mut p1_move_ms = Vec::with_capacity(32);
    let mut p1_mid_ms = Vec::with_capacity(22);
    let mut p1_end_ms = Vec::with_capacity(12);
    let mut p1_forced_ms = Vec::with_capacity(4);

    loop {
        let (me, opp) = if turn == 0 { (b, w) } else { (w, b) };
        let lm = oe_legal_moves(me, opp);
        if lm == 0 {
            if oe_legal_moves(opp, me) == 0 {
                break;
            }
            turn ^= 1;
            continue;
        }
        let is_p1 = (turn == 0 && p1_black) || (turn == 1 && !p1_black);
        let empties = 64 - (b | w).count_ones() as i32;
        let t0 = Instant::now();
        let res = oe_search(
            b,
            w,
            turn,
            if is_p1 { p1_lvl } else { p2_lvl },
            if is_p1 { p1_ms } else { p2_ms },
        );
        let dt_ms = t0.elapsed().as_secs_f64() * 1000.0;
        if is_p1 {
            p1_move_ms.push(dt_ms);
            if lm.count_ones() == 1 {
                p1_forced_ms.push(dt_ms);
            } else if empties <= 18 {
                p1_end_ms.push(dt_ms);
            } else {
                p1_mid_ms.push(dt_ms);
            }
        }
        let (mut nme, mut nopp) = (0u64, 0u64);
        unsafe { oe_apply_move(me, opp, res.best_move, &mut nme, &mut nopp) };
        if turn == 0 {
            b = nme;
            w = nopp;
        } else {
            w = nme;
            b = nopp;
        }
        turn ^= 1;
    }

    let bc = b.count_ones() as i32;
    let wc = w.count_ones() as i32;
    let (p1_discs, p2_discs) = if p1_black { (bc, wc) } else { (wc, bc) };
    GameRecord {
        opening_idx,
        p1_black,
        p1_discs,
        p2_discs,
        p1_move_ms,
        p1_mid_ms,
        p1_end_ms,
        p1_forced_ms,
    }
}

fn stats(vals: &mut [f64]) -> (f64, f64, f64, f64) {
    if vals.is_empty() {
        return (0.0, 0.0, 0.0, 0.0);
    }
    vals.sort_by(|a, b| a.partial_cmp(b).unwrap());
    let min = vals[0];
    let max = vals[vals.len() - 1];
    let avg = vals.iter().sum::<f64>() / vals.len() as f64;
    let med = vals[vals.len() / 2];
    (min, avg, med, max)
}

fn main() {
    let args: Vec<String> = env::args().collect();
    if args.iter().any(|a| a == "-h" || a == "--help") {
        println!(
            "Othello Reversi AI — Pure-Rust Multi-Threaded AI-vs-AI Tournament Runner\n\n\
             Usage:\n\
               bench_match <p1_id> <p1_ms> <p2_id> <p2_ms> [openings=50] [workers=8] [out_json=bench_match_result.json] [smp_threads]\n\n\
             Engine IDs:\n\
               4 = Club        5 = Advanced     6 = Master       7 = Grandmaster\n\
               8 = Legend      9 = Unbeatable  10 = Omni (Apex Neural + Lazy SMP)\n\n\
             Examples:\n\
               # 100-game balanced match (50 openings x2 colors): Omni vs Master on 8 workers\n\
               cargo run --release --bin bench_match -- 10 1800 6 600 50 8 omni_vs_master.json\n\n\
               # Real phone 6-core Lazy SMP simulation (1 game at a time x 6 SMP threads)\n\
               cargo run --release --bin bench_match -- 10 1800 9 1200 10 1 omni_smp_vs_unbeatable.json 6"
        );
        return;
    }
    let p1_lvl: i32 = args.get(1).and_then(|s| s.parse().ok()).unwrap_or(10);
    let p1_ms: i32 = args.get(2).and_then(|s| s.parse().ok()).unwrap_or(1600);
    let p2_lvl: i32 = args.get(3).and_then(|s| s.parse().ok()).unwrap_or(4);
    let p2_ms: i32 = args.get(4).and_then(|s| s.parse().ok()).unwrap_or(300);
    let num_openings: usize = args.get(5).and_then(|s| s.parse().ok()).unwrap_or(50);
    let threads: usize = args.get(6).and_then(|s| s.parse().ok()).unwrap_or(8);
    let out_json = args
        .get(7)
        .cloned()
        .unwrap_or_else(|| "bench_match_result.json".to_string());
    let smp_threads: i32 = args
        .get(8)
        .and_then(|s| s.parse().ok())
        .unwrap_or(if threads <= 1 { 4 } else { 1 });
    oe_set_smp_threads(smp_threads);

    let t0 = Instant::now();
    println!(
        "Pure-Rust Benchmark: Lv{} ({}ms) vs Lv{} ({}ms) | {} games ({} openings x2) on {} workers x {} SMP threads",
        p1_lvl,
        p1_ms,
        p2_lvl,
        p2_ms,
        num_openings * 2,
        num_openings,
        threads,
        smp_threads
    );
    let ops = generate_balanced_openings(num_openings, 0x2026_1210_CAFE_BABE);
    println!(
        "Generated {} balanced 6-ply openings in {:.2}s",
        ops.len(),
        t0.elapsed().as_secs_f64()
    );

    let mut jobs = Vec::with_capacity(ops.len() * 2);
    for (idx, &(ob, ow, ot)) in ops.iter().enumerate() {
        jobs.push((idx, true, ob, ow, ot));
        jobs.push((idx, false, ob, ow, ot));
    }

    let total_games = jobs.len();
    let jobs = Arc::new(jobs);
    let next_idx = Arc::new(AtomicUsize::new(0));
    let done_cnt = Arc::new(AtomicUsize::new(0));
    let results = Arc::new(Mutex::new(Vec::<GameRecord>::with_capacity(total_games)));

    let mut handles = Vec::new();
    for _ in 0..threads {
        let jobs = Arc::clone(&jobs);
        let next_idx = Arc::clone(&next_idx);
        let done_cnt = Arc::clone(&done_cnt);
        let results = Arc::clone(&results);
        handles.push(thread::spawn(move || {
            loop {
                let i = next_idx.fetch_add(1, Ordering::Relaxed);
                if i >= jobs.len() {
                    break;
                }
                let (oidx, p1_blk, ob, ow, ot) = jobs[i];
                let clear_tt = threads <= 1 || smp_threads <= 1;
                let rec = play_game(oidx, p1_blk, ob, ow, ot, p1_lvl, p1_ms, p2_lvl, p2_ms, clear_tt);
                let mut guard = results.lock().unwrap();
                guard.push(rec);
                let d = done_cnt.fetch_add(1, Ordering::Relaxed) + 1;
                if d % 10 == 0 || d == total_games {
                    let mut w = 0;
                    let mut l = 0;
                    let mut dr = 0;
                    let mut sum_diff = 0i32;
                    for r in guard.iter() {
                        let df = r.p1_discs - r.p2_discs;
                        sum_diff += df;
                        if df > 0 {
                            w += 1;
                        } else if df < 0 {
                            l += 1;
                        } else {
                            dr += 1;
                        }
                    }
                    println!(
                        "  Progress {}/{} ({:.1}s): P1 {}W - P2 {}W - {}D (avg {:+.2} discs)",
                        d,
                        total_games,
                        t0.elapsed().as_secs_f64(),
                        w,
                        l,
                        dr,
                        sum_diff as f64 / d as f64
                    );
                }
            }
        }));
    }
    for h in handles {
        h.join().unwrap();
    }

    let recs = results.lock().unwrap();
    let (mut p1_w, mut p2_w, mut draws, mut sum_diff) = (0, 0, 0, 0i32);
    let (mut bw, mut bl, mut bd, mut ww, mut wl, mut wd) = (0, 0, 0, 0, 0, 0);
    let mut all_ms = Vec::new();
    let mut mid_ms = Vec::new();
    let mut end_ms = Vec::new();
    let mut forced_ms = Vec::new();
    let mut losses_json = Vec::new();

    for r in recs.iter() {
        let df = r.p1_discs - r.p2_discs;
        sum_diff += df;
        if df > 0 {
            p1_w += 1;
            if r.p1_black { bw += 1; } else { ww += 1; }
        } else if df < 0 {
            p2_w += 1;
            if r.p1_black { bl += 1; } else { wl += 1; }
            losses_json.push(format!(
                "{{\"opening_idx\":{},\"p1_color\":\"{}\",\"p1_discs\":{},\"p2_discs\":{},\"margin\":{}}}",
                r.opening_idx,
                if r.p1_black { "Black" } else { "White" },
                r.p1_discs,
                r.p2_discs,
                df
            ));
        } else {
            draws += 1;
            if r.p1_black { bd += 1; } else { wd += 1; }
        }
        all_ms.extend_from_slice(&r.p1_move_ms);
        mid_ms.extend_from_slice(&r.p1_mid_ms);
        end_ms.extend_from_slice(&r.p1_end_ms);
        forced_ms.extend_from_slice(&r.p1_forced_ms);
    }

    let (amin, aavg, amed, amax) = stats(&mut all_ms);
    let (mmin, mavg, mmed, mmax) = stats(&mut mid_ms);
    let (emin, eavg, emed, emax) = stats(&mut end_ms);
    let (fmin, favg, fmed, fmax) = stats(&mut forced_ms);
    let elapsed = t0.elapsed().as_secs_f64();
    let score_pct = 100.0 * (p1_w as f64 + 0.5 * draws as f64) / total_games as f64;
    let avg_margin = sum_diff as f64 / total_games as f64;

    println!("\n=== COMPLETE in {:.1}s ===", elapsed);
    println!(
        "Result: P1 {}W - P2 {}W - {}D ({:.1}%, avg margin {:+.2} discs)",
        p1_w, p2_w, draws, score_pct, avg_margin
    );
    println!("  As Black: {}W-{}L-{}D | As White: {}W-{}L-{}D", bw, bl, bd, ww, wl, wd);
    println!(
        "P1 Timing ({} moves): min={:.3}ms | avg={:.1}ms | median={:.1}ms | max={:.1}ms",
        all_ms.len(), amin, aavg, amed, amax
    );
    println!(
        "  Midgame (>18 emp, {} moves): min={:.1}ms | avg={:.1}ms | median={:.1}ms | max={:.1}ms",
        mid_ms.len(), mmin, mavg, mmed, mmax
    );
    println!(
        "  Endgame (<=18 emp, {} moves): min={:.3}ms | avg={:.1}ms | median={:.1}ms | max={:.1}ms",
        end_ms.len(), emin, eavg, emed, emax
    );
    println!(
        "  Forced 1-move ({} moves): min={:.3}ms | avg={:.3}ms | median={:.3}ms | max={:.3}ms",
        forced_ms.len(), fmin, favg, fmed, fmax
    );

    let json = format!(
        "{{\n  \"p1_level\": {},\n  \"p1_ms\": {},\n  \"p2_level\": {},\n  \"p2_ms\": {},\n  \"total_games\": {},\n  \"elapsed_sec\": {:.1},\n  \"p1_wins\": {},\n  \"p2_wins\": {},\n  \"draws\": {},\n  \"p1_score_pct\": {:.1},\n  \"avg_margin\": {:.2},\n  \"p1_as_black\": {{\"wins\": {}, \"losses\": {}, \"draws\": {}}},\n  \"p1_as_white\": {{\"wins\": {}, \"losses\": {}, \"draws\": {}}},\n  \"timing_ms\": {{\n    \"total_moves\": {},\n    \"all\": {{\"min\": {:.3}, \"avg\": {:.1}, \"median\": {:.1}, \"max\": {:.1}}},\n    \"midgame\": {{\"moves\": {}, \"min\": {:.1}, \"avg\": {:.1}, \"median\": {:.1}, \"max\": {:.1}}},\n    \"endgame\": {{\"moves\": {}, \"min\": {:.3}, \"avg\": {:.1}, \"median\": {:.1}, \"max\": {:.1}}},\n    \"forced\": {{\"moves\": {}, \"min\": {:.3}, \"avg\": {:.3}, \"median\": {:.3}, \"max\": {:.3}}}\n  }},\n  \"p2_win_games\": [{}]\n}}\n",
        p1_lvl, p1_ms, p2_lvl, p2_ms, total_games, elapsed,
        p1_w, p2_w, draws, score_pct, avg_margin,
        bw, bl, bd, ww, wl, wd,
        all_ms.len(), amin, aavg, amed, amax,
        mid_ms.len(), mmin, mavg, mmed, mmax,
        end_ms.len(), emin, eavg, emed, emax,
        forced_ms.len(), fmin, favg, fmed, fmax,
        losses_json.join(", ")
    );
    let _ = fs::write(&out_json, json);
}
