#!/usr/bin/env python3
"""Render a Full-HD (1080x1720) 3-second-per-move annotated MP4 of Grandmaster vs Unbeatable v2.

Visual upgrades:
  - High-resolution 1080x1720 crisp rendering (CRF 18 H.264)
  - Unbeatable v2 positioned at the BOTTOM (user perspective)
  - Small WHITE DOTTED CIRCLES for legal candidate moves (clean, unmistakable legal-spot cues)
  - Glowing small GOLD DOTTED CIRCLE + center dot for the AI's chosen move
  - Exact 3.0 seconds per move (1.5s legal options + chosen -> 1.5s executed move + cyan flips)
"""
import ctypes
import math
import os
import shutil
import subprocess
import tempfile
from PIL import Image, ImageDraw, ImageFont

LIB_PATH = "/home/bro/othello_pro/rust_engine/target/release/libothello_engine.so"
OUT_VIDEO = "/home/bro/Videos/Othello_UnbeatableV2_vs_Grandmaster_3s.mp4"
CORNERS_MASK = 0x8100_0000_0000_0081

W, H = 1080, 1720
BOARD_PAD = 76
BOARD_SIZE = W - 2 * BOARD_PAD
CELL = BOARD_SIZE // 8
BOARD_X = (W - CELL * 8) // 2
BOARD_Y = 326


class _OeRes(ctypes.Structure):
    _fields_ = [
        ("best_move", ctypes.c_int32),
        ("score_cp", ctypes.c_int32),
        ("exact_diff", ctypes.c_int32),
        ("is_exact", ctypes.c_int32),
        ("depth_reached", ctypes.c_int32),
        ("nodes_searched", ctypes.c_int64),
    ]


def _load(path: str):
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
    return lib


def sq_name(sq: int) -> str:
    if sq < 0 or sq >= 64:
        return "PASS"
    return f"{chr(ord('A') + (sq % 8))}{(sq // 8) + 1}"


def _font(size: int, bold: bool = False):
    candidates = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
    ]
    for p in candidates:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


FONT_TITLE = _font(40, True)
FONT_SUB = _font(24, False)
FONT_NAME = _font(32, True)
FONT_SCORE = _font(54, True)
FONT_COORD = _font(22, True)
FONT_CELL_SM = _font(19, True)
FONT_BADGE = _font(27, True)
FONT_INFO = _font(25, False)
FONT_SMALL = _font(22, False)
FONT_PASS = _font(64, True)


def draw_dotted_circle(
    d: ImageDraw.ImageDraw,
    cx: int,
    cy: int,
    radius: int,
    color: tuple,
    dots: int = 12,
    dot_r: int = 3,
):
    for i in range(dots):
        ang = (2.0 * math.pi * i) / dots
        px = cx + math.cos(ang) * radius
        py = cy + math.sin(ang) * radius
        d.ellipse([px - dot_r, py - dot_r, px + dot_r, py + dot_r], fill=color)


def draw_frame(
    b: int,
    w: int,
    turn: int,
    move_num: int,
    phase: str,  # "preview" | "after" | "pass" | "final"
    legal_list: list,
    chosen_sq: int,
    flipped_mask: int,
    mover_label: str,
    mover_color: int,
    eval_white_cp: int,
    depth: int,
    is_exact: bool,
    exact_diff: int,
) -> Image.Image:
    img = Image.new("RGB", (W, H), (10, 17, 26))
    d = ImageDraw.Draw(img)

    # Top title bar
    d.rectangle([0, 0, W, 114], fill=(15, 25, 38))
    d.line([0, 114, W, 114], fill=(38, 62, 88), width=2)
    d.text((42, 22), "Othello Reversi  •  AI Championship", fill=(238, 246, 252), font=FONT_TITLE)
    d.text((42, 72), "Grandmaster (Black)  vs  Unbeatable v2 (White)   •   Full HD • 3s / move", fill=(148, 184, 212), font=FONT_SUB)

    bc, wc = b.bit_count(), w.bit_count()
    b_corners = (b & CORNERS_MASK).bit_count()
    w_corners = (w & CORNERS_MASK).bit_count()

    # Top scorecard: Grandmaster (Black)
    top_active = (turn == 0 and phase != "final")
    d.rounded_rectangle(
        [42, 136, W - 42, 258],
        radius=22,
        fill=(22, 34, 49) if not top_active else (24, 48, 64),
        outline=(245, 198, 68) if top_active else (44, 68, 92),
        width=4 if top_active else 2,
    )
    d.ellipse([72, 160, 144, 232], fill=(18, 22, 28), outline=(124, 144, 170), width=3)
    d.text((168, 156), "Grandmaster (Lv.4)", fill=(238, 245, 252), font=FONT_NAME)
    d.text((168, 200), f"Black  •  Corners: {b_corners}  •  Depth 12 + 16-empty exact", fill=(152, 180, 204), font=FONT_SMALL)
    d.text((W - 164, 166), f"{bc:2d}", fill=(248, 250, 252), font=FONT_SCORE)

    # Eval bar
    bar_x0, bar_y0, bar_x1, bar_y1 = 42, 274, W - 42, 296
    win_prob_w = 1.0 / (1.0 + math.exp(-max(-12.0, min(12.0, eval_white_cp / 650.0))))
    if is_exact:
        win_prob_w = 0.97 if eval_white_cp > 0 else (0.03 if eval_white_cp < 0 else 0.5)
    split_x = int(bar_x0 + (bar_x1 - bar_x0) * (1.0 - win_prob_w))
    d.rounded_rectangle([bar_x0, bar_y0, bar_x1, bar_y1], radius=10, fill=(232, 240, 248))
    if split_x > bar_x0 + 8:
        d.rounded_rectangle([bar_x0, bar_y0, split_x, bar_y1], radius=10, fill=(32, 42, 58))
    d.rectangle([bar_x0 + (bar_x1 - bar_x0) // 2 - 2, bar_y0, bar_x0 + (bar_x1 - bar_x0) // 2 + 2, bar_y1], fill=(245, 198, 68))

    # Board frame
    frame_pad = 34
    d.rounded_rectangle(
        [BOARD_X - frame_pad, BOARD_Y - frame_pad, BOARD_X + CELL * 8 + frame_pad, BOARD_Y + CELL * 8 + frame_pad],
        radius=26,
        fill=(13, 52, 38),
        outline=(48, 126, 92),
        width=4,
    )

    # Coordinates
    for i in range(8):
        col_ch = chr(ord("A") + i)
        cx = BOARD_X + i * CELL + CELL // 2 - 8
        d.text((cx, BOARD_Y - 29), col_ch, fill=(172, 218, 194), font=FONT_COORD)
        cy = BOARD_Y + i * CELL + CELL // 2 - 12
        d.text((BOARD_X - 27, cy), str(i + 1), fill=(172, 218, 194), font=FONT_COORD)

    legal_set = set(legal_list)

    # Draw 8x8 board
    for r in range(8):
        for c in range(8):
            sq = r * 8 + c
            x0 = BOARD_X + c * CELL
            y0 = BOARD_Y + r * CELL
            x1 = x0 + CELL
            y1 = y0 + CELL
            cx, cy = (x0 + x1) // 2, (y0 + y1) // 2

            cell_fill = (20, 110, 72) if (r + c) % 2 == 0 else (17, 98, 64)
            if phase == "preview" and sq == chosen_sq:
                cell_fill = (32, 124, 74)
            elif phase == "after" and sq == chosen_sq:
                cell_fill = (30, 126, 78)

            d.rectangle([x0, y0, x1, y1], fill=cell_fill, outline=(11, 66, 44), width=2)

            if r in (2, 6) and c in (2, 6):
                d.ellipse([x0 - 5, y0 - 5, x0 + 5, y0 + 5], fill=(10, 52, 34))

            bit = 1 << sq
            if (b & bit) or (w & bit):
                is_black = bool(b & bit)
                pad = 12
                d.ellipse([x0 + pad + 4, y0 + pad + 5, x1 - pad + 4, y1 - pad + 5], fill=(7, 40, 26))
                if is_black:
                    d.ellipse([x0 + pad, y0 + pad, x1 - pad, y1 - pad], fill=(18, 22, 28), outline=(78, 90, 106), width=2)
                    d.arc([x0 + pad + 10, y0 + pad + 10, x1 - pad - 10, y1 - pad - 10], 200, 310, fill=(98, 112, 132), width=3)
                else:
                    d.ellipse([x0 + pad, y0 + pad, x1 - pad, y1 - pad], fill=(244, 247, 250), outline=(176, 188, 200), width=2)
                    d.arc([x0 + pad + 10, y0 + pad + 10, x1 - pad - 10, y1 - pad - 10], 20, 140, fill=(204, 214, 226), width=3)

                if phase == "after" and sq == chosen_sq:
                    d.ellipse([x0 + 7, y0 + 7, x1 - 7, y1 - 7], outline=(255, 214, 64), width=4)
                    d.ellipse([cx - 7, cy - 7, cx + 7, cy + 7], fill=(255, 204, 48))
                elif phase == "after" and ((flipped_mask >> sq) & 1):
                    d.ellipse([x0 + 9, y0 + 9, x1 - 9, y1 - 9], outline=(82, 228, 255), width=3)

            elif phase == "preview" and sq in legal_set:
                label = sq_name(sq)
                if sq == chosen_sq:
                    # Small glowing GOLD dotted circle + inner gold dot for the CHOSEN move
                    draw_dotted_circle(d, cx, cy - 4, 24, (255, 216, 68), dots=14, dot_r=3)
                    d.ellipse([cx - 9, cy - 13, cx + 9, cy + 5], fill=(255, 214, 64))
                    d.text((cx - 14, y1 - 28), label, fill=(255, 232, 128), font=FONT_CELL_SM)
                else:
                    # Compact small WHITE DOTTED CIRCLE for legal move options!
                    draw_dotted_circle(d, cx, cy - 4, 21, (242, 248, 252), dots=12, dot_r=2)
                    d.ellipse([cx - 4, cy - 8, cx + 4, cy], fill=(228, 242, 248))
                    d.text((cx - 14, y1 - 28), label, fill=(214, 238, 232), font=FONT_CELL_SM)

    # Centered PASS banner
    if phase == "pass":
        bx0, by0, bx1, by1 = BOARD_X + 195, BOARD_Y + CELL * 3 + 18, BOARD_X + CELL * 8 - 195, BOARD_Y + CELL * 5 - 18
        d.rounded_rectangle([bx0, by0, bx1, by1], radius=26, fill=(14, 22, 34), outline=(255, 208, 68), width=5)
        d.text((bx0 + 135, by0 + 44), "PASS", fill=(255, 218, 76), font=FONT_PASS)

    # Bottom scorecard: Unbeatable v2 (White — bottom perspective!)
    bot_y = BOARD_Y + CELL * 8 + 56
    bot_active = (turn == 1 and phase != "final")
    d.rounded_rectangle(
        [42, bot_y, W - 42, bot_y + 122],
        radius=22,
        fill=(22, 34, 49) if not bot_active else (24, 48, 64),
        outline=(245, 198, 68) if bot_active else (44, 68, 92),
        width=4 if bot_active else 2,
    )
    d.ellipse([72, bot_y + 24, 144, bot_y + 96], fill=(244, 247, 250), outline=(146, 166, 186), width=3)
    d.text((168, bot_y + 20), "Unbeatable v2 (Lv.6)", fill=(238, 245, 252), font=FONT_NAME)
    d.text((168, bot_y + 64), f"White (Your Side)  •  Corners: {w_corners}  •  18-ply MPC + 24-WLD", fill=(116, 234, 188), font=FONT_SMALL)
    d.text((W - 164, bot_y + 30), f"{wc:2d}", fill=(248, 250, 252), font=FONT_SCORE)

    # Bottom Analysis Box
    panel_y = bot_y + 144
    d.rounded_rectangle([42, panel_y, W - 42, H - 34], radius=22, fill=(17, 27, 40), outline=(44, 70, 96), width=2)

    if phase == "final":
        winner = "Unbeatable v2 (White) WINS!" if wc > bc else ("Grandmaster (Black) WINS!" if bc > wc else "DRAW!")
        d.text((68, panel_y + 30), f"FINAL RESULT  •  {winner}", fill=(255, 216, 72), font=FONT_NAME)
        d.text((68, panel_y + 86), f"Final Score: Grandmaster {bc}  —  {wc} Unbeatable v2   (Margin: {wc - bc:+d})", fill=(226, 238, 250), font=FONT_BADGE)
        d.text((68, panel_y + 142), f"Final Corners: Grandmaster {b_corners}  •  Unbeatable v2 {w_corners}   |   Moves: {move_num}", fill=(150, 186, 214), font=FONT_INFO)
    elif phase == "pass":
        d.text((68, panel_y + 36), f"Move #{move_num}  •  {mover_label} has NO legal moves — PASS!", fill=(255, 210, 72), font=FONT_NAME)
        d.text((68, panel_y + 100), "Turn passes immediately to opponent.", fill=(182, 208, 228), font=FONT_INFO)
    else:
        status_tag = "OPTIONS -> CHOOSING" if phase == "preview" else "MOVE PLAYED"
        tag_col = (255, 216, 72) if phase == "preview" else (96, 236, 194)
        d.text((68, panel_y + 22), f"Move #{move_num:02d} • {mover_label} • {status_tag}", fill=tag_col, font=FONT_BADGE)

        cand_names = [sq_name(s) for s in legal_list]
        cand_str = ", ".join(cand_names)
        if len(cand_str) > 56:
            line1 = ", ".join(cand_names[:10]) + ","
            line2 = ", ".join(cand_names[10:])
        else:
            line1 = cand_str
            line2 = ""
        d.text((68, panel_y + 68), f"Legal Options ({len(cand_names)}): {line1}", fill=(180, 220, 242), font=FONT_INFO)
        if line2:
            d.text((280, panel_y + 102), line2, fill=(180, 220, 242), font=FONT_INFO)

        chosen_y = panel_y + (142 if line2 else 116)
        ex_str = f"EXACT {exact_diff:+d}" if is_exact else f"Depth {depth}"
        flips_cnt = flipped_mask.bit_count()
        d.text(
            (68, chosen_y),
            f"Chosen: {sq_name(chosen_sq)}   (Flips: {flips_cnt} discs • {ex_str})",
            fill=(255, 232, 130),
            font=FONT_BADGE,
        )
        d.text(
            (68, chosen_y + 44),
            "White Dotted = Legal Options   •   Gold Dotted = Chosen   •   Cyan = Flipped",
            fill=(140, 172, 198),
            font=FONT_SMALL,
        )

    return img


def main():
    lib = _load(LIB_PATH)
    b = (1 << 28) | (1 << 35)
    w = (1 << 27) | (1 << 36)
    turn = 0  # 0=Black (Grandmaster Lv.7), 1=White (Unbeatable v2 Lv.9)

    tmp_dir = tempfile.mkdtemp(prefix="othello_hd_3s_")
    frame_idx = 0
    move_num = 0
    last_eval_white_cp = 0

    def save_frame(img: Image.Image, repeat: int):
        nonlocal frame_idx
        for _ in range(repeat):
            img.save(os.path.join(tmp_dir, f"f_{frame_idx:05d}.png"))
            frame_idx += 1

    # Opening splash (2.0s)
    init_legal = [sq for sq in range(64) if (lib.oe_legal_moves(b, w) >> sq) & 1]
    save_frame(
        draw_frame(b, w, 0, 0, "preview", init_legal, -1, 0, "Grandmaster (Black)", 0, 0, 0, False, 0),
        4,
    )

    while True:
        me, opp = (b, w) if turn == 0 else (w, b)
        legal_mask = lib.oe_legal_moves(me, opp)
        if legal_mask == 0:
            if lib.oe_legal_moves(opp, me) == 0:
                break
            mover_label = "Grandmaster (Black)" if turn == 0 else "Unbeatable v2 (White)"
            save_frame(
                draw_frame(b, w, turn, move_num, "pass", [], -1, 0, mover_label, turn, last_eval_white_cp, 0, False, 0),
                4,
            )
            turn ^= 1
            continue

        legal_list = [sq for sq in range(64) if (legal_mask >> sq) & 1]
        mover_label = "Grandmaster (Black)" if turn == 0 else "Unbeatable v2 (White)"
        if turn == 0:
            res = lib.oe_search(b, w, 0, 7, 1000)
        else:
            res = lib.oe_search(b, w, 1, 9, 1200)

        sq = res.best_move
        nme, nopp = ctypes.c_uint64(), ctypes.c_uint64()
        flips = lib.oe_apply_move(me, opp, sq, ctypes.byref(nme), ctypes.byref(nopp))
        move_num += 1
        eval_w = res.score_cp if turn == 1 else -res.score_cp
        last_eval_white_cp = eval_w

        # Phase 1: 1.5s showing ALL legal options (white dotted circles) + GOLD dotted chosen move
        save_frame(
            draw_frame(
                b, w, turn, move_num, "preview",
                legal_list, sq, flips, mover_label, turn,
                eval_w, res.depth_reached, res.is_exact == 1, res.exact_diff,
            ),
            3,
        )

        b, w = (nme.value, nopp.value) if turn == 0 else (nopp.value, nme.value)

        # Phase 2: 1.5s showing executed move + cyan flipped discs
        save_frame(
            draw_frame(
                b, w, turn, move_num, "after",
                legal_list, sq, flips, mover_label, turn,
                eval_w, res.depth_reached, res.is_exact == 1, res.exact_diff,
            ),
            3,
        )

        turn ^= 1

    # Final hold (4.0s)
    save_frame(
        draw_frame(b, w, turn, move_num, "final", [], -1, 0, "", 0, last_eval_white_cp, 0, True, w.bit_count() - b.bit_count()),
        8,
    )

    os.makedirs(os.path.dirname(OUT_VIDEO), exist_ok=True)
    cmd = [
        "ffmpeg", "-y", "-framerate", "2",
        "-i", os.path.join(tmp_dir, "f_%05d.png"),
        "-c:v", "libx264", "-r", "30", "-pix_fmt", "yuv420p",
        "-movflags", "+faststart", "-crf", "18",
        OUT_VIDEO,
    ]
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    shutil.rmtree(tmp_dir, ignore_errors=True)
    print(f"RENDERED HD {OUT_VIDEO}: GM(Black) {b.bit_count()} - {w.bit_count()} Unbeatable_v2(White) | {move_num} moves | {frame_idx/2.0:.1f}s")


if __name__ == "__main__":
    main()
