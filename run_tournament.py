#!/usr/bin/env python3
"""1,000-game Round-Robin tournament across all 5 Othello Reversi Rust AI models.

10 unique unordered pairs x 100 games/pair (50 balanced 6-ply openings, colors swapped).
Runs in parallel across all 8 CPU cores with live progress logging.
"""
import ctypes
import json
import os
import random
import sys
import time
from concurrent.futures import ProcessPoolExecutor, as_completed

LIB_PATH = "/home/bro/othello_pro/rust_engine/target/release/libothello_engine.so"
LOG_PATH = "/home/bro/othello_pro/tournament_1000.log"
JSON_PATH = "/home/bro/othello_pro/tournament_1000.json"

MODELS = [
    (4, "Club"),
    (5, "Advanced"),
    (6, "Master"),
    (7, "Grandmaster"),
    (8, "Unbeatable"),
]
NAME_BY_LVL = dict(MODELS)

# Ordered fastest -> slowest so live progress appears immediately
PAIRS = [
    (4, 5),  # Club vs Advanced
    (4, 6),  # Club vs Master
    (5, 6),  # Advanced vs Master
    (4, 7),  # Club vs Grandmaster
    (5, 7),  # Advanced vs Grandmaster
    (6, 7),  # Master vs Grandmaster
    (4, 8),  # Club vs Unbeatable
    (5, 8),  # Advanced vs Unbeatable
    (6, 8),  # Master vs Unbeatable
    (7, 8),  # Grandmaster vs Unbeatable
]

_WORKER_LIB = None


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
    global _WORKER_LIB
    if _WORKER_LIB is None:
        lib = ctypes.CDLL(LIB_PATH)
        lib.oe_search.argtypes = [ctypes.c_uint64, ctypes.c_uint64, ctypes.c_int32, ctypes.c_int32, ctypes.c_int32]
        lib.oe_search.restype = _OeRes
        lib.oe_legal_moves.argtypes = [ctypes.c_uint64, ctypes.c_uint64]
        lib.oe_legal_moves.restype = ctypes.c_uint64
        lib.oe_apply_move.argtypes = [
            ctypes.c_uint64, ctypes.c_uint64, ctypes.c_int32,
            ctypes.POINTER(ctypes.c_uint64), ctypes.POINTER(ctypes.c_uint64),
        ]
        lib.oe_apply_move.restype = ctypes.c_uint64
        _WORKER_LIB = lib
    return _WORKER_LIB


def _generate_openings(count: int = 50, seed: int = 2026):
    lib = _get_lib()
    rng = random.Random(seed)
    b0, w0 = (1 << 28) | (1 << 35), (1 << 27) | (1 << 36)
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
            choices = [i for i in range(64) if (m >> i) & 1]
            sq = rng.choice(choices)
            nme, nopp = ctypes.c_uint64(), ctypes.c_uint64()
            lib.oe_apply_move(me, opp, sq, ctypes.byref(nme), ctypes.byref(nopp))
            b, w = (nme.value, nopp.value) if turn == 0 else (nopp.value, nme.value)
            turn ^= 1
        if ok and (b, w, turn) not in seen:
            seen.add((b, w, turn))
            openings.append((b, w, turn))
    return openings


def _play_single_game(args):
    lvl_a, lvl_b, opening_idx, a_is_black, ob, ow, ot = args
    lib = _get_lib()
    blk_lvl = lvl_a if a_is_black else lvl_b
    wht_lvl = lvl_b if a_is_black else lvl_a
    b, w, turn = ob, ow, ot
    while True:
        me, opp = (b, w) if turn == 0 else (w, b)
        if lib.oe_legal_moves(me, opp) == 0:
            if lib.oe_legal_moves(opp, me) == 0:
                break
            turn ^= 1
            continue
        lvl = blk_lvl if turn == 0 else wht_lvl
        res = lib.oe_search(b, w, turn, lvl, 400)
        nme, nopp = ctypes.c_uint64(), ctypes.c_uint64()
        lib.oe_apply_move(me, opp, res.best_move, ctypes.byref(nme), ctypes.byref(nopp))
        b, w = (nme.value, nopp.value) if turn == 0 else (nopp.value, nme.value)
        turn ^= 1
    bc, wc = b.bit_count(), w.bit_count()
    a_discs, b_discs = (bc, wc) if a_is_black else (wc, bc)
    return (lvl_a, lvl_b, opening_idx, a_is_black, a_discs, b_discs)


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

    _log(f"Starting 1,000-game Othello Reversi Round-Robin on {workers} CPU cores (PID={os.getpid()})")
    openings = _generate_openings(50, seed=2026)
    _log(f"Generated {len(openings)} unique 6-ply balanced openings (x2 color swaps = 100 games/pair)")

    standings = {
        lvl: {"name": name, "played": 0, "wins": 0, "losses": 0, "draws": 0, "disc_diff_sum": 0}
        for lvl, name in MODELS
    }
    pair_results = {}
    t_start = time.time()
    total_done = 0

    with ProcessPoolExecutor(max_workers=workers) as ex:
        for lvl_a, lvl_b in PAIRS:
            name_a, name_b = NAME_BY_LVL[lvl_a], NAME_BY_LVL[lvl_b]
            t_pair = time.time()
            jobs = []
            for idx, (ob, ow, ot) in enumerate(openings):
                jobs.append((lvl_a, lvl_b, idx, True, ob, ow, ot))
                jobs.append((lvl_a, lvl_b, idx, False, ob, ow, ot))

            a_w = b_w = dr = 0
            diff_sum = 0
            done_pair = 0

            futures = [ex.submit(_play_single_game, j) for j in jobs]
            for fut in as_completed(futures):
                _, _, _, _, a_discs, b_discs = fut.result()
                diff = a_discs - b_discs
                diff_sum += diff
                if diff > 0:
                    a_w += 1
                elif diff < 0:
                    b_w += 1
                else:
                    dr += 1
                done_pair += 1
                total_done += 1
                if done_pair % 20 == 0 and done_pair < 100:
                    _log(f"  {name_a} vs {name_b}: {done_pair}/100 ({a_w}W-{b_w}L-{dr}D, avg_diff={diff_sum/done_pair:+.2f}) | total={total_done}/1000")

            elapsed_p = time.time() - t_pair
            key = f"{name_a}_vs_{name_b}"
            pair_results[key] = {
                "a": name_a, "b": name_b,
                "a_wins": a_w, "b_wins": b_w, "draws": dr,
                "avg_diff_a": round(diff_sum / 100.0, 2),
                "seconds": round(elapsed_p, 1),
            }
            standings[lvl_a]["played"] += 100
            standings[lvl_a]["wins"] += a_w
            standings[lvl_a]["losses"] += b_w
            standings[lvl_a]["draws"] += dr
            standings[lvl_a]["disc_diff_sum"] += diff_sum

            standings[lvl_b]["played"] += 100
            standings[lvl_b]["wins"] += b_w
            standings[lvl_b]["losses"] += a_w
            standings[lvl_b]["draws"] += dr
            standings[lvl_b]["disc_diff_sum"] -= diff_sum

            _log(
                f"DONE {name_a} vs {name_b} (100 games in {elapsed_p:.1f}s): "
                f"{name_a} {a_w}W - {b_w}L - {dr}D {name_b} (avg_diff={diff_sum/100.0:+.2f}) | total={total_done}/1000"
            )
            with open(JSON_PATH, "w", encoding="utf-8") as jf:
                json.dump(
                    {
                        "total_done": total_done,
                        "elapsed_sec": round(time.time() - t_start, 1),
                        "pairs": pair_results,
                        "standings": standings,
                    },
                    jf,
                    indent=2,
                )

    total_sec = time.time() - t_start
    _log(f"=== TOURNAMENT COMPLETE: 1,000 games in {total_sec:.1f}s ===")
    ranked = sorted(
        standings.values(),
        key=lambda s: (s["wins"] + 0.5 * s["draws"], s["disc_diff_sum"]),
        reverse=True,
    )
    for rank, s in enumerate(ranked, 1):
        wr = 100.0 * (s["wins"] + 0.5 * s["draws"]) / max(1, s["played"])
        avg_m = s["disc_diff_sum"] / max(1, s["played"])
        _log(f"  #{rank} {s['name']:12s}: {s['wins']}W-{s['losses']}L-{s['draws']}D / {s['played']} ({wr:.1f}% score, avg margin {avg_m:+.2f} discs)")


if __name__ == "__main__":
    main()
