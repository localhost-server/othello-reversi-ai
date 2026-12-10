# Building a Grandmaster-Class Othello Reversi AI App — Entirely on an Android Smartphone

> **How we engineered a 7.9 MB ad-free Flutter + Rust bitboard Android app, a 1,600-game AI tournament pipeline, and 4,900 mathematically verified endgame puzzles—all compiled natively on a OnePlus 13.**

Most mobile apps are built on MacBooks or Linux workstations. We built **Othello Reversi AI** ([github.com/localhost-server/othello-reversi-ai](https://github.com/localhost-server/othello-reversi-ai)) **directly on an Android smartphone**—a OnePlus 13 (Snapdragon 8 Elite `SM8750`, 8 ARM64 cores) running Ubuntu 24.04 ARM64—from the first line of Rust bitboard code all the way to a **7.9 MB** R8-minified, AOT-compiled ARM64 Android Release APK running on Vulkan Impeller.

Here is the complete engineering story: the architecture, the breakthroughs that turned our Rust engine into **Unbeatable v2**, the empirical discoveries from 1,600+ simulated matches, and how we solved ARM64-on-Android release compilation to shrink the APK by **97%**.

---

## 1. The Architecture: Flutter UI + Native Rust Bitboard FFI

Instead of shipping slow interpreted game logic or bloating the app with heavy third-party plugins, we split the system into two clean layers:

```mermaid
flowchart LR
    UI["Flutter UI (Vulkan Impeller)\nEdge-to-Edge Board • Portrait Lock\nRed v2 Assistant • 4,900 Puzzles"]
    FFI["dart:ffi Bridge\nZero-Copy C ABI (7 oe_* exports)"]
    RUST["Rust Bitboard Engine (cdylib)\nlibothello_engine.so (16KB aligned)\nMPC + PVS + 20-Empty Exact / 24-WLD"]
    KOTLIN["Kotlin MainActivity\n25-line MethodChannel\nAndroid SharedPreferences"]

    UI <--> FFI
    FFI <--> RUST
    UI <--> KOTLIN
```

- **Zero ads, zero trackers, zero unnecessary native SDKs:** Even `shared_preferences` pulled in CMake/JNI overhead, so we replaced it with a clean 25-line Kotlin `MethodChannel` in `MainActivity.kt` for instant persistent puzzle progress.
- **16KB Android Page Alignment:** Modern Android ARM64 devices require 16KB ELF `LOAD` alignment for native shared libraries. We configured `.cargo/config.toml` with `-Wl,-z,max-page-size=16384` and verified every build with `readelf -lW`.

---

## 2. Engineering the Rust AI Engine: From `Unbeatable v1` to `Unbeatable v2`

Our first engine (**Unbeatable v1**) already used 64-bit bitboards, Principal Variation Search (PVS), a Zobrist transposition table, and an 18-empty exact endgame solver. In a **1,000-game Round-Robin tournament** across all 5 difficulty tiers on 8 cores, v1 took #1 overall (`278W–109L–13D`, 71.1%)—but it still dropped 12 games to *Club* and 41 games to *Grandmaster*.

We preserved the exact `v1` binary as a baseline (`libothello_engine_v1_baseline.so`) and engineered **Unbeatable v2** from the ground up for strict head-to-head A/B testing:

### Key Breakthroughs in `Unbeatable v2`
1. **Branchless Bitboard Flips (Dumb7Fill):** Replaced directional `while`-loops in `calc_flips` with unrolled 6-shift branchless bitboard operations—verifying 100% bit-exact agreement across 200 simulated games.
2. **Exact 4-Axis Stability & Fixed Potential Mobility:**
   - Fixed a subtle bug where potential mobility masked against an already-occupied bitboard (`& empty == 0`).
   - Upgraded `stable_discs` to compute full rows, columns, main diagonals, and anti-diagonals so edge stability propagates only along the edge's own axis and interior discs require all 4 axes—mathematically guaranteeing zero false stability.
3. **Grandmaster Positional Evaluation (`evaluate_unbeatable`):**
   - **Corner-Ownership-Aware 3×3 & Edge+2X Patterns:** Penalizes X-squares (`-320`) and unprotected C-squares (`-165`) when corners are empty, detects 5-disc unbalanced wing traps (`-130`) and Stoner wedges, and flips C/X-squares into bonuses once you own the corner.
   - **Safe Mobility & Immediate Corner Access:** Distinguishes safe legal moves from poisoned C/X-square moves that hand away corners.
   - **4-Quadrant Local Parity + Global Parity** with smooth 3-phase linear interpolation from Opening (negative disc weight for maximum mobility) to Late-Midgame (dominant stability & parity).
4. **Blazing-Fast Endgame Solver (`20-empty Exact / 24-empty WLD`):**
   - Added specialized unrolled **`solve_1_empty`**, **`solve_2_empty`**, **`solve_3_empty`**, and **`solve_4_empty`** leaves with zero recursion/TT overhead (verified bit-exact against brute-force minimax).
   - Fixed midgame-to-endgame alpha-beta window conversion so `negamax` passes tightened exact disc bounds instead of full `[-65, +65]` windows.
   - Added a **2-Stage WLD → Exact Solver**: first proves Win/Loss/Draw on a `[-1, +1]` zero-window up to **24 empties**, then bisects the exact disc margin up to **20 empties**.
5. **Multi-ProbCut (MPC) + Aspiration Windows + 2-Way Depth-Preferred TT:**
   - Selective shallow cutoffs at `depth >= 6` + root aspiration windows + History Heuristic + a 2-slot bucket TT (depth-preferred + always-replace, salted per eval mode to prevent cross-pollution).

---

## 3. Proving Strength: 500-Game Championship & 100-Game Mirror Benchmarks

Rather than guessing whether v2 was stronger, we ran **500 head-to-head games** across all 8 CPU cores (`50 balanced 6-ply XOT openings × 2 color swaps = 100 games per opponent`):

| Opponent | **Unbeatable v2** (New) | **Unbeatable v1** (Old) | Improvement |
| :--- | :--- | :--- | :--- |
| **Club (Lv.1)** | **97W – 2L – 1D** (**97.5%**, `+33.50` avg) | 87W – 12L – 1D (87.5%) | **+10.0%** (6× fewer losses) |
| **Advanced (Lv.2)** | **84W – 12L – 4D** (**86.0%**, `+22.38` avg) | 68W – 27L – 5D (70.5%) | **+15.5%** |
| **Master (Lv.3)** | **80W – 20L – 0D** (**80.0%**, `+12.78` avg) | 66W – 29L – 5D (68.5%) | **+11.5%** |
| **Grandmaster (Lv.4)** | **75W – 20L – 5D** (**77.5%**, `+10.26` avg) | 57W – 41L – 2D (58.0%) | **+19.5%** (losses cut in half) |
| **Unbeatable v1 (Old Lv.5)** | **72W – 24L – 4D** (**74.0%**, `+5.87` avg) | *(v1 had 2,000ms vs v2's 800ms!)* | **~+182 Elo on 2.5× less time** |
| **Total (500 games)** | **408W – 78L – 14D** (**83.0%**, `+16.96` avg) | — | Clear #1 across every tier |

We kept **both Unbeatable v1 (Lv.5) and Unbeatable v2 (Lv.6)** playable inside the app so players can experience the leap firsthand!

### 100-Game Mirror Match (`Unbeatable v2A vs Unbeatable v2B`)
- **Result:** `v2A: 47W` | `v2B: 46W` | `Draws: 7` (27/100 games decided by ≤4 discs).
- **Standard Start (1,000ms/move):** `v2A (Black) 33 – 31 v2B (White)` — just 2 discs away from Othello's theoretical 32–32 draw.
- **Color Split:** White won `50` games vs Black `43` (`7` draws), reflecting Othello's subtle second-mover endgame parity edge.

### Empirical Myth-Busting: Do Early Corners Guarantee a Win?
Across all 500 championship games, we tracked every single corner capture:
- **First corner captured:** Won **61.3%** (`298/486`) — a real edge, yet **38.7%** of games were still won by the opponent who kept superior mobility!
- **Early corner (≤28 plies):** Happened only **2 times in 500 games (`0.4%`)** because strong engines refuse to sacrifice mobility by playing early C/X-squares.
- **More corners at ply 40:** Won **75.9%** (`66/87`).
- **More final corners:** Won **83.1%** (`281/338`).

**Takeaway:** Winning Othello isn't about rushing for an early corner—it's about **controlling mobility through the midgame so corners and stable edges fall naturally in the endgame**.

---

## 4. Generating 4,900 Mathematically Verified Endgame Puzzles

Many Othello puzzle packs suffer from duplicate boards, trivial positions where *every* move wins, or unsolvable traps. We wrote a Rust generator (`rust_engine/src/bin/gen_puzzles.rs`) enforcing:
- **Global Deduplication:** `HashSet<(u64, u64, i32)>` guarantees zero duplicate positions across all 14 tiers (`2` to `12 Empty Squares`, 350 puzzles each = **4,900 unique puzzles**).
- **Strict Critical-Win Verification:** Every single puzzle must have at least one exact winning move (`exact_diff > 0`) **and** at least one refutable non-winning move (`exact_diff <= 0`) verified by our Rust exact solver—plus automated Flutter tests verifying our Daily & Endgame puzzles on every build.

---

## 5. Cracking the On-Device ARM64 Release APK Pipeline (`258 MB` → `7.9 MB`)

Compiling a Flutter Android Release APK natively on an ARM64 Linux environment on a phone hits three notorious roadblocks—here is how we solved every single one:

1. **x86_64 `aapt2`:** Wrapped via `qemu-x86_64` and pointed Gradle via `android.aapt2FromMavenOverride`.
2. **Android AOT `gen_snapshot`:**
   - Flutter ships `android-arm64-release/linux-x64/gen_snapshot` as an x86_64 binary. Running it under `qemu-x86_64` hit an internal `SIGSEGV (MAPERR)`, while swapping in the Linux ARM64 host `gen_snapshot` produced an incompatible uncompressed-pointers snapshot that froze at launch.
   - **Solution:** Installed **`box64`** and wrapped `gen_snapshot.x64` with `BOX64_NOBANNER=1 exec box64 ...` — producing a byte-exact `product ... android compressed-pointers` ARM64 AOT snapshot!
3. **97% APK Size Reduction (`258 MB` Debug → `7.9 MB` Release):**
   - Symlinked the NDK's x86_64 `llvm-strip` / `llvm-objcopy` to native ARM64 `llvm-strip-18` / `llvm-objcopy-18` (shrinking `libflutter.so` from `169.8 MB` to `11.3 MB` raw / `5.4 MB` compressed!).
   - Enabled R8 (`isMinifyEnabled = true`, `isShrinkResources = true`), `--obfuscate --split-debug-info`, and `--tree-shake-icons` (99.8% font icon reduction!).
   - Final verified Release APK: **`7.9 MB`** — cold-booting straight into Vulkan Impeller + Rust Native FFI with zero errors.

---

## 6. Thoughtful Gameplay UX & Full-HD Match Visualization

Every detail of the app was refined through live testing on the phone itself:
- **Red Unbeatable v2 AI Assistant:** Toggleable **Assistant** button that highlights Unbeatable v2's recommended move in bright **red** on the board while keeping all other legal moves **white**.
- **Edge-to-Edge Full-Width Board & Portrait Lock:** Compact `A–H` / `1–8` labels hugging the edges, zero wasted cell gaps, locked strictly to `portraitUp`.
- **Pacing & Butterfly-Effect Practice:** `0.75s` AI turn pacing in `vs Rust AI` (with live AI clock ticking), `1.0s` centered `PASS` banner, and in Practice Mode: `1.0s` AI reply pacing, **Undo**, **Retry**, **Next Puzzle** auto-advance, and persistent **Live Butterfly Score Numbers (💡)** so players can see how a single move swings an endgame from `+8` to `-18`.
- **Full-HD Annotated Match Videos:** Built a Python + Pillow + FFmpeg renderer generating **1080×1720**, **3-second-per-move** championship videos with compact **white dotted circles** for all legal moves, **gold dotted highlights** for the chosen move, and **cyan rings** on flipped discs.

---

## Try It / Explore the Code
- **GitHub Repository:** [https://github.com/localhost-server/othello-reversi-ai](https://github.com/localhost-server/othello-reversi-ai)
- **Tech Stack:** Rust (`cdylib` bitboard engine) · Flutter 3.50 (Vulkan Impeller) · Kotlin (`MethodChannel`) · Python + Pillow + FFmpeg (benchmarks & video rendering)
