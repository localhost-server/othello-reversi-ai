#!/usr/bin/env python3
"""100-game mirror match: Unbeatable v2A vs Unbeatable v2B (+ Standard Start check).

Measures exact Draw rate, Black vs White first-mover balance, and 2A vs 2B split
across 50 balanced 6-ply openings (each played twice with colors swapped = 100 games)
plus the classic Standard Start position.
"""
import ctypes
import json
import os
import random
import time
from concurrent.futures import ProcessPoolExecutor, as_completed

LIB_V2 = "/home/bro/othello_pro/rust_engine/target/release/libothello_engine.so"
LOG_PATH = "/home/bro/othello_pro/mirror_v2_100.log"
JSON_PATH = "/home/bro/othello_pro/mirror_v2_100.json"

_LIB = None


class _OeRes(ctypes.Structure):
    _fields_ = [
        ("best_move", ctypes.c_int32),
        ("score_cp", ctypes.c_int32),
        ("exact_diff", ctypes.c_int32),
        ("is_exact", ctypes.c_int32),
        ("depth_reached", ctypes.c_int32),
        ("nodes_searched", ctypes.c_int64),
    ]


def _get_lib():
    global _LIB
    if _LIB is None:
        lib = ctypes.CDLL(LIB_V2)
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
        lib.oe_clear_tt.argtypes = []
        lib.oe_clear_tt.restype = None
        _LIB = lib
    return _LIB


def _generate_balanced_openings(count: int = 50, seed: int = 2026):
    lib = _get_lib()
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
        ev = lib.oe_evaluate_heuristic(b, w, turn)
        if abs(ev) <= 220:
            seen.add((b, w, turn))
            openings.append((b, w, turn))
    return openings


def _play_game(args):
    idx, a_is_black, ob, ow, ot, time_ms = args
    lib = _get_lib()
    lib.oe_clear_tt()
    b, w, turn = ob, ow, ot
    while True:
        me, opp = (b, w) if turn == 0 else (w, b)
        if lib.oe_legal_moves(me, opp) == 0:
            if lib.oe_legal_moves(opp, me) == 0:
                break
            turn ^= 1
            continue
        # Level 9 = Unbeatable v2
        res = lib.oe_search(b, w, turn, 9, time_ms)
        nme, nopp = ctypes.c_uint64(), ctypes.c_uint64()
        lib.oe_apply_move(me, opp, res.best_move, ctypes.byref(nme), ctypes.byref(nopp))
        b, w = (nme.value, nopp.value) if turn == 0 else (nopp.value, nme.value)
        turn ^= 1
    bc, wc = b.bit_count(), w.bit_count()
    a_discs, b_discs = (bc, wc) if a_is_black else (wc, bc)
    return {
        "idx": idx,
        "a_is_black": a_is_black,
        "black_discs": bc,
        "white_discs": wc,
        "a_discs": a_discs,
        "b_discs": b_discs,
    }


def _log(msg: str):
    line = f"[{time.strftime('%H:%M:%S')}] {msg}"
    print(line, flush=True)
    with open(LOG_PATH, "a", encoding="utf-8") as f:
        f.write(line + "\n")


def main():
    with open(LOG_PATH, "w", encoding="utf-8") as f:
        f.write("")
    workers = os.cpu_count() or 8
    t0 = time.time()
    _log(f"Starting 100-game Unbeatable v2A vs Unbeatable v2B Mirror Match on {workers} cores")

    # 1. Standard Start match (1000ms/move)
    b0, w0 = (1 << 28) | (1 << 35), (1 << 27) | (1 << 36)
    std = _play_game((-1, True, b0, w0, 0, 1000))
    _log(f"Standard Start (1000ms/move): v2A(Black) {std['black_discs']} - {std['white_discs']} v2B(White)")

    # 2. 100-game balanced XOT mirror match (50 openings x 2 color swaps, 400ms/move)
    openings = _generate_balanced_openings(50, seed=2026)
    jobs = []
    for idx, (ob, ow, ot) in enumerate(openings):
        jobs.append((idx, True, ob, ow, ot, 400))
        jobs.append((idx, False, ob, ow, ot, 400))

    a_w = b_w = draws = 0
    blk_w = wht_w = 0
    diff_a_sum = 0
    diff_blk_sum = 0
    done = 0
    abs_margins = []

    with ProcessPoolExecutor(max_workers=workers) as ex:
        futs = [ex.submit(_play_game, j) for j in jobs]
        for fut in as_completed(futs):
            g = fut.result()
            da = g["a_discs"] - g["b_discs"]
            db = g["black_discs"] - g["white_discs"]
            diff_a_sum += da
            diff_blk_sum += db
            abs_margins.append(abs(da))
            if da > 0:
                a_w += 1
            elif da < 0:
                b_w += 1
            else:
                draws += 1
            if db > 0:
                blk_w += 1
            elif db < 0:
                wht_w += 1
            done += 1
            if done % 25 == 0:
                _log(
                    f"  Progress {done}/100: v2A={a_w}W, v2B={b_w}W, Draws={draws} | "
                    f"Black={blk_w}W, White={wht_w}W, Draws={draws}"
                )

    elapsed = time.time() - t0
    close_games = sum(1 for m in abs_margins if m <= 4)
    summary = {
        "elapsed_sec": round(elapsed, 1),
        "standard_start": std,
        "games": 100,
        "v2A_wins": a_w,
        "v2B_wins": b_w,
        "draws": draws,
        "black_wins": blk_w,
        "white_wins": wht_w,
        "avg_margin_v2A": round(diff_a_sum / 100.0, 2),
        "avg_margin_black": round(diff_blk_sum / 100.0, 2),
        "avg_abs_margin": round(sum(abs_margins) / 100.0, 2),
        "close_games_le4": close_games,
    }
    with open(JSON_PATH, "w", encoding="utf-8") as jf:
        json.dump(summary, jf, indent=2)
    _log(
        f"=== MIRROR COMPLETE in {elapsed:.1f}s ===\n"
        f"v2A vs v2B (100 games): v2A={a_w}W, v2B={b_w}W, Draws={draws} (avg diff={diff_a_sum/100.0:+.2f})\n"
        f"Color split: Black={blk_w}W, White={wht_w}W, Draws={draws} | Close games (<=4 discs): {close_games}/100"
    )


if __name__ == "__main__":
    main()
