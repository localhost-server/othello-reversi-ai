use othello_engine::{calc_flips, legal_moves, oe_search};
use std::collections::HashSet;
use std::fs::{self, File};
use std::io::Write;

fn splitmix64(x: &mut u64) -> u64 {
    *x = x.wrapping_add(0x9E37_79B9_7F4A_7C15);
    let mut z = *x;
    z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
    z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
    z ^ (z >> 31)
}

fn sq_name(sq: i32) -> String {
    let col = (b'A' + (sq % 8) as u8) as char;
    let row = (sq / 8) + 1;
    format!("{col}{row}")
}

fn generate_tier(
    empties: i32,
    count: usize,
    mut seed: u64,
    seen: &mut HashSet<(u64, u64, i32)>,
) -> Vec<String> {
    let target_discs = 64 - empties;
    let mut results = Vec::with_capacity(count);
    let mut attempts = 0usize;

    while results.len() < count && attempts < count * 500 {
        attempts += 1;
        let mut black = (1u64 << 28) | (1u64 << 35);
        let mut white = (1u64 << 27) | (1u64 << 36);
        let mut turn = 0i32;
        let mut transcript = Vec::new();
        let mut stuck = false;

        while (black | white).count_ones() as i32 > 0 && ((black | white).count_ones() as i32) < target_discs {
            let (me, opp) = if turn == 0 { (black, white) } else { (white, black) };
            let moves = legal_moves(me, opp);
            if moves == 0 {
                if legal_moves(opp, me) == 0 {
                    stuck = true;
                    break;
                }
                transcript.push("-".to_string());
                turn ^= 1;
                continue;
            }
            let mut list = [0i32; 36];
            let mut n = 0usize;
            let mut tmp = moves;
            while tmp != 0 {
                list[n] = tmp.trailing_zeros() as i32;
                tmp &= tmp - 1;
                n += 1;
            }
            // Play mostly heuristic / semi-random moves to reach realistic positions
            let sq = if n > 1 && (splitmix64(&mut seed) % 4) == 0 && (black | white).count_ones() < 48 {
                let res = oe_search(black, white, turn, 3, 20);
                if res.best_move >= 0 { res.best_move } else { list[0] }
            } else {
                list[(splitmix64(&mut seed) % (n as u64)) as usize]
            };

            let flips = calc_flips(me, opp, sq);
            let nme = me | (1u64 << sq) | flips;
            let nopp = opp ^ flips;
            if turn == 0 { black = nme; white = nopp; } else { white = nme; black = nopp; }
            transcript.push(sq_name(sq));
            turn ^= 1;
        }

        if stuck || ((black | white).count_ones() as i32) != target_discs {
            continue;
        }
        if seen.contains(&(black, white, turn)) {
            continue;
        }

        let (me, opp) = if turn == 0 { (black, white) } else { (white, black) };
        let moves = legal_moves(me, opp);
        if moves.count_ones() < 2 {
            continue;
        }

        // Verify with our exact endgame solver that side-to-move has a winning move
        // AND at least one non-winning move (-reply.exact_diff <= 0) so no move is trivially safe.
        let res = oe_search(black, white, turn, 9, 400);
        if res.is_exact == 1 && res.exact_diff > 0 {
            let mut has_non_winning = false;
            let mut tmp = moves;
            while tmp != 0 {
                let sq = tmp.trailing_zeros() as i32;
                tmp &= tmp - 1;
                if sq == res.best_move { continue; }
                let fl = calc_flips(me, opp, sq);
                let nme = me | (1u64 << sq) | fl;
                let nopp = opp ^ fl;
                let (nb, nw) = if turn == 0 { (nme, nopp) } else { (nopp, nme) };
                let reply = oe_search(nb, nw, turn ^ 1, 9, 250);
                if reply.is_exact == 1 && -reply.exact_diff <= 0 {
                    has_non_winning = true;
                    break;
                }
            }
            if has_non_winning && seen.insert((black, white, turn)) {
                results.push(format!(";{}", transcript.join(";")));
            }
        }
    }
    results
}

fn main() {
    let out_dir = "../app/assets/puzzles";
    fs::create_dir_all(out_dir).expect("create puzzles dir");

    let tiers: [(&str, i32, usize, u64); 14] = [
        ("endgame_b2.txt", 2, 350, 1002),
        ("endgame_b3.txt", 3, 350, 1003),
        ("endgame_b4a.txt", 4, 350, 1041),
        ("endgame_b4b.txt", 4, 350, 1042),
        ("endgame_b5a.txt", 5, 350, 1051),
        ("endgame_b5b.txt", 5, 350, 1052),
        ("endgame_b6a.txt", 6, 350, 1061),
        ("endgame_b6b.txt", 6, 350, 1062),
        ("endgame_b7.txt", 7, 350, 1007),
        ("endgame_b8.txt", 8, 350, 1008),
        ("endgame_b9.txt", 9, 350, 1009),
        ("endgame_b10.txt", 10, 350, 1010),
        ("endgame_b11.txt", 11, 350, 1011),
        ("endgame_b12.txt", 12, 350, 1012),
    ];

    let mut seen = HashSet::new();
    for (fname, empties, count, seed) in tiers {
        let lines = generate_tier(empties, count, seed, &mut seen);
        let path = format!("{out_dir}/{fname}");
        let mut f = File::create(&path).expect("create file");
        for l in &lines {
            writeln!(f, "{l}").unwrap();
        }
        println!("Generated {path}: {} verified puzzles ({empties} empties)", lines.len());
    }
}
