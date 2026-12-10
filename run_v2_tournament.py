#!/usr/bin/env python3
"""500-game benchmark tournament: Unbeatable v2 vs Unbeatable v1 (baseline) & all 4 bots.

5 matchups x 100 games (50 balanced 6-ply XOT openings x 2 color swaps = 100 games/matchup).
Also records exact corner-capture statistics across every game to verify corner theory.
"""
import ctypes
import json
import os
import random
import time
from concurrent.futures import ProcessPoolExecutor, as_completed

LIB_V2 = "/home/bro/othello_pro/rust_engine/target/release/libothello_engine.so"
LIB_V1 = "/home/bro/othello_pro/rust_engine/libothello_engine_v1_baseline.so"
LOG_PATH = "/home/bro/othello_pro/tournament_v2_500.log"
JSON_PATH = "/home/bro/othello_pro/tournament_v2_500.json"

CORNERS_MASK = 0x8100_0000_0000_0081

# (opp_name, opp_lib_tag, opp_level, v2_time_ms, opp_time_ms)
MATCHUPS = [
    ("Club",          "v1", 4, 300, 300),
    ("Advanced",      "v1", 5, 300, 300),
    ("Master",        "v1", 6, 400, 400),
    ("Grandmaster",   "v1", 7, 600, 600),
    ("Unbeatable_v1", "v1", 8, 800, 800),
]

_LIBS = {}


class _OeRes(ctypes.Structure):
    _fields_ = [
        ("best_move", ctypes.c_int32),
        ("score_cp", ctypes.c_int32),
        ("exact_diff", ctypes.c_int32),
        ("is_exact", ctypes.c_int32),
        ("depth_reached", ctypes.c_int32),
        ("nodes_searched", ctypes.c_int64),
    ]


def _load_lib(tag: str):
    if tag not in _LIBS:
        path = LIB_V2 if tag == "v2" else LIB_V1
        lib = ctypes.CDLL(path)
        lib.oe_search.argtypes = [ctypes.c_uint64, ctypes.c_uint64, ctypes.c_int32, ctypes.c_int32, ctypes.c_int32]
        lib.oe_search.restype = _OeRes
        lib.oe_legal_moves.argtypes = [ctypes.c_uint64, ctypes.c_uint64]
        lib.oe_legal_moves.restype = ctypes.c_uint64
        lib.oe_apply_move.argtypes = [
            ctypes.c_uint64, ctypes.c_uint64, ctypes.c_int32,
            ctypes.POINTER(ctypes.c_uint64), ctypes.POINTER(ctypes.c_uint64),
        ]
        lib.oe_apply_move.restype = ctypes.c_uint64
        lib.oe_evaluate_heuristic.argtypes = [ctypes.c_uint64, ctypes.c_uint64, ctypes.c_int32]
        lib.oe_evaluate_heuristic.restype = ctypes.c_int32
        _LIBS[tag] = lib
    return _LIBS[tag]


def _generate_balanced_openings(count: int = 50, seed: int = 2026):
    lib = _load_lib("v2")
    rng = random.Random(seed)
    b0, w0 = (1 << 28) | (1 << 35), (1 << 27) | (1 << 36)
    x_squares = (1 << 9) | (1 << 14) | (1 << 49) | (1 << 54)
    seen = set()
    openings = []
    while len(openings) < count:
        b, w, turn = b0, w0, 0
        ok = True
        for _ in range(6):
            me, opp = (b, w) if turn == 0 else (w, b)
            m = lib.oe_legal_moves(me, opp)
            if m == 0:
                ok = False
                break
            non_x = [i for i in range(64) if ((m >> i) & 1) and not ((x_squares >> i) & 1)]
            choices = non_x if non_x else [i for i in range(64) if (m >> i) & 1]
            sq = rng.choice(choices)
            nme, nopp = ctypes.c_uint64(), ctypes.c_uint64()
            lib.oe_apply_move(me, opp, sq, ctypes.byref(nme), ctypes.byref(nopp))
            b, w = (nme.value, nopp.value) if turn == 0 else (nopp.value, nme.value)
            turn ^= 1
        if not ok or (b, w, turn) in seen:
            continue
        # Ensure balanced opening so neither color starts pre-lost
        ev = lib.oe_evaluate_heuristic(b, w, turn)
        if abs(ev) <= 280:
            seen.add((b, w, turn))
            openings.append((b, w, turn))
    return openings


def _play_single_game(args):
    opp_name, opp_tag, opp_lvl, v2_ms, opp_ms, opening_idx, v2_is_black, ob, ow, ot = args
    lib_v2 = _load_lib("v2")
    lib_opp = _load_lib(opp_tag)

    b, w, turn = ob, ow, ot
    ply = 6
    first_corner_color = -1   # 0=black, 1=white
    first_corner_ply = -1
    corners_at_ply40 = (0, 0)

    while True:
        me, opp = (b, w) if turn == 0 else (w, b)
        if lib_v2.oe_legal_moves(me, opp) == 0:
            if lib_v2.oe_legal_moves(opp, me) == 0:
                break
            turn ^= 1
            continue

        is_v2_turn = (turn == 0 and v2_is_black) or (turn == 1 and not v2_is_black)
        if is_v2_turn:
            res = lib_v2.oe_search(b, w, turn, 8, v2_ms)
        else:
            res = lib_opp.oe_search(b, w, turn, opp_lvl, opp_ms)

        sq = res.best_move
        nme, nopp = ctypes.c_uint64(), ctypes.c_uint64()
        lib_v2.oe_apply_move(me, opp, sq, ctypes.byref(nme), ctypes.byref(nopp))
        b, w = (nme.value, nopp.value) if turn == 0 else (nopp.value, nme.value)

        if first_corner_color == -1 and ((CORNERS_MASK >> sq) & 1):
            first_corner_color = turn
            first_corner_ply = ply

        ply += 1
        if ply == 40:
            corners_at_ply40 = ((b & CORNERS_MASK).bit_count(), (w & CORNERS_MASK).bit_count())

        turn ^= 1

    bc, wc = b.bit_count(), w.bit_count()
    v2_discs, opp_discs = (bc, wc) if v2_is_black else (wc, bc)
    winner_color = 0 if bc > wc else (1 if wc > bc else -1)
    final_corners = ((b & CORNERS_MASK).bit_count(), (w & CORNERS_MASK).bit_count())

    return {
        "opp_name": opp_name,
        "opening_idx": opening_idx,
        "v2_is_black": v2_is_black,
        "v2_discs": v2_discs,
        "opp_discs": opp_discs,
        "winner_color": winner_color,
        "first_corner_color": first_corner_color,
        "first_corner_ply": first_corner_ply,
        "corners_at_ply40": corners_at_ply40,
        "final_corners": final_corners,
    }


def _log(line: str):
    ts = time.strftime("%H:%M:%S")
    msg = f"[{ts}] {line}"
    print(msg, flush=True)
    with open(LOG_PATH, "a", encoding="utf-8") as f:
        f.write(msg + "\n")


def main():
    workers = os.cpu_count() or 8
    with open(LOG_PATH, "w", encoding="utf-8") as f:
        f.write("")

    _log(f"Starting 500-game Unbeatable v2 Championship Benchmark on {workers} cores (PID={os.getpid()})")
    openings = _generate_balanced_openings(50, seed=2026)
    _log(f"Generated {len(openings)} balanced 6-ply XOT openings (x2 color swaps = 100 games/opponent)")

    results_by_opp = {}
    corner_stats = {
        "decisive_games": 0,
        "games_with_corner": 0,
        "first_corner_won": 0,
        "first_corner_lost": 0,
        "early_corner_le28_total": 0,
        "early_corner_le28_won": 0,
        "more_corners_ply40_total": 0,
        "more_corners_ply40_won": 0,
        "more_final_corners_total": 0,
        "more_final_corners_won": 0,
    }

    total_done = 0
    total_v2_w = total_v2_l = total_v2_d = 0
    total_diff_sum = 0
    t_start = time.time()

    with ProcessPoolExecutor(max_workers=workers) as ex:
        for opp_name, opp_tag, opp_lvl, v2_ms, opp_ms in MATCHUPS:
            t_m = time.time()
            jobs = []
            for idx, (ob, ow, ot) in enumerate(openings):
                jobs.append((opp_name, opp_tag, opp_lvl, v2_ms, opp_ms, idx, True, ob, ow, ot))
                jobs.append((opp_name, opp_tag, opp_lvl, v2_ms, opp_ms, idx, False, ob, ow, ot))

            w_cnt = l_cnt = d_cnt = 0
            diff_sum = 0
            done_m = 0

            futures = [ex.submit(_play_single_game, j) for j in jobs]
            for fut in as_completed(futures):
                g = fut.result()
                diff = g["v2_discs"] - g["opp_discs"]
                diff_sum += diff
                if diff > 0:
                    w_cnt += 1
                elif diff < 0:
                    l_cnt += 1
                else:
                    d_cnt += 1

                # Corner correlation statistics
                wc = g["winner_color"]
                fc = g["first_corner_color"]
                if wc != -1:
                    corner_stats["decisive_games"] += 1
                    if fc != -1:
                        corner_stats["games_with_corner"] += 1
                        if fc == wc:
                            corner_stats["first_corner_won"] += 1
                        else:
                            corner_stats["first_corner_lost"] += 1
                        if g["first_corner_ply"] <= 28:
                            corner_stats["early_corner_le28_total"] += 1
                            if fc == wc:
                                corner_stats["early_corner_le28_won"] += 1
                    c40b, c40w = g["corners_at_ply40"]
                    if c40b != c40w:
                        corner_stats["more_corners_ply40_total"] += 1
                        if (c40b > c40w and wc == 0) or (c40w > c40b and wc == 1):
                            corner_stats["more_corners_ply40_won"] += 1
                    cfb, cfw = g["final_corners"]
                    if cfb != cfw:
                        corner_stats["more_final_corners_total"] += 1
                        if (cfb > cfw and wc == 0) or (cfw > cfb and wc == 1):
                            corner_stats["more_final_corners_won"] += 1

                done_m += 1
                total_done += 1
                if done_m % 25 == 0 and done_m < 100:
                    _log(
                        f"  Unbeatable_v2 vs {opp_name}: {done_m}/100 "
                        f"({w_cnt}W-{l_cnt}L-{d_cnt}D, avg={diff_sum/done_m:+.2f}) | total={total_done}/500"
                    )

            elapsed_m = time.time() - t_m
            score_pct = 100.0 * (w_cnt + 0.5 * d_cnt) / 100.0
            results_by_opp[opp_name] = {
                "v2_wins": w_cnt,
                "opp_wins": l_cnt,
                "draws": d_cnt,
                "score_pct": round(score_pct, 1),
                "avg_margin": round(diff_sum / 100.0, 2),
                "v2_ms": v2_ms,
                "opp_ms": opp_ms,
                "seconds": round(elapsed_m, 1),
            }
            total_v2_w += w_cnt
            total_v2_l += l_cnt
            total_v2_d += d_cnt
            total_diff_sum += diff_sum

            _log(
                f"DONE Unbeatable_v2 vs {opp_name} (100 games in {elapsed_m:.1f}s): "
                f"{w_cnt}W - {l_cnt}L - {d_cnt}D ({score_pct:.1f}% score, avg {diff_sum/100.0:+.2f} discs)"
            )

            with open(JSON_PATH, "w", encoding="utf-8") as jf:
                json.dump(
                    {
                        "total_done": total_done,
                        "elapsed_sec": round(time.time() - t_start, 1),
                        "overall_v2": {
                            "wins": total_v2_w,
                            "losses": total_v2_l,
                            "draws": total_v2_d,
                            "score_pct": round(100.0 * (total_v2_w + 0.5 * total_v2_d) / max(1, total_done), 1),
                            "avg_margin": round(total_diff_sum / max(1, total_done), 2),
                        },
                        "matchups": results_by_opp,
                        "corner_stats": corner_stats,
                    },
                    jf,
                    indent=2,
                )

    total_sec = time.time() - t_start
    overall_pct = 100.0 * (total_v2_w + 0.5 * total_v2_d) / 500.0
    _log(
        f"=== 500-GAME BENCHMARK COMPLETE in {total_sec:.1f}s ===\n"
        f"Overall Unbeatable_v2: {total_v2_w}W-{total_v2_l}L-{total_v2_d}D / 500 "
        f"({overall_pct:.1f}% score, avg margin {total_diff_sum/500.0:+.2f} discs)"
    )
    fc_tot = max(1, corner_stats["games_with_corner"])
    ec_tot = max(1, corner_stats["early_corner_le28_total"])
    c40_tot = max(1, corner_stats["more_corners_ply40_total"])
    cf_tot = max(1, corner_stats["more_final_corners_total"])
    _log(
        f"CORNER STATS: 1st-corner win rate = {corner_stats['first_corner_won']}/{fc_tot} "
        f"({100.0*corner_stats['first_corner_won']/fc_tot:.1f}%), "
        f"early-corner (<=28 ply) win rate = {corner_stats['early_corner_le28_won']}/{ec_tot} "
        f"({100.0*corner_stats['early_corner_le28_won']/ec_tot:.1f}%), "
        f"more-corners-at-ply40 win rate = {corner_stats['more_corners_ply40_won']}/{c40_tot} "
        f"({100.0*corner_stats['more_corners_ply40_won']/c40_tot:.1f}%), "
        f"more-final-corners win rate = {corner_stats['more_final_corners_won']}/{cf_tot} "
        f"({100.0*corner_stats['more_final_corners_won']/cf_tot:.1f}%)"
    )


if __name__ == "__main__":
    main()
