# Building a Grandmaster-Class Othello Reversi AI App — Entirely on an Android Smartphone

> **How we engineered a 9.6 MB ad-free Flutter + pure-Rust neural bitboard Android app, trained a 2-million-weight 12-stage Edax-pattern engine (`Omni`) with 6-Core Lock-Free Lazy SMP, ran 2,500+ automated tournament games, and generated 4,900 mathematically verified endgame puzzles—all compiled natively on a OnePlus 13.**

Most mobile apps and neural game engines are trained on cloud GPUs and compiled on desktop workstations. We built **Othello Reversi AI** ([github.com/localhost-server/othello-reversi-ai](https://github.com/localhost-server/othello-reversi-ai)) **directly on an Android smartphone**—a OnePlus 13 (Snapdragon 8 Elite `SM8750`, 8 ARM64 cores) running Ubuntu 24.04 ARM64—from the first line of Rust bitboard code all the way to a **9.6 MB** R8-minified, AOT-compiled ARM64 Android Release APK running on Vulkan Impeller.

Here is the complete engineering story: from our first handcrafted `Unbeatable v1` and `Unbeatable v2` engines to building, debugging, benchmarking, and shipping **Omni**—a 100% pure-Rust neural pattern engine that crushes `Unbeatable v2` **88W–10L–2D (89.0%, ~+360 Elo)** and now powers both Level 7 and the Red AI Assistant across the entire app.

---

## 1. The Architecture: Flutter UI + Native Rust Neural Bitboard FFI

Instead of shipping slow interpreted game logic, Python runtimes, or heavy third-party plugins, we split the app into two lean native layers:

```mermaid
flowchart LR
    UI["Flutter UI (Vulkan Impeller)\nEdge-to-Edge Board • Portrait Lock\n7 AI Levels • Red Omni Assistant • 4,900 Puzzles"]
    FFI["dart:ffi Bridge\nZero-Copy C ABI (oe_* exports)"]
    RUST["Rust Bitboard & Neural Engine (cdylib)\nlibothello_engine.so (16KB aligned)\nOmni: 11 Edax Patterns x 12 Stages (2.0M i16)\n6-Core Lock-Free Lazy SMP • 22-Exact / 24-WLD"]
    KOTLIN["Kotlin MainActivity\n25-line MethodChannel\nAndroid SharedPreferences"]

    UI <--> FFI
    FFI <--> RUST
    UI <--> KOTLIN
```

- **Zero ads, zero trackers, zero Python/PyTorch/TF runtime:** Both neural training (`train_patterns.rs`) and mobile inference (`patterns.rs`) run in **100% pure Rust** with zero external ML frameworks.
- **Zero CMake plugin bloat:** Replaced `shared_preferences` with a clean 25-line Kotlin `MethodChannel` in `MainActivity.kt` for instant persistent puzzle progress.
- **16KB Android Page Alignment:** Configured `.cargo/config.toml` with `-Wl,-z,max-page-size=16384` and verified every `LOAD` segment with `readelf -lW`.

---

## 2. Phase 1: Handcrafted Bitboards — `Unbeatable v1` → `Unbeatable v2`

Our first engine (**Unbeatable v1**) already used 64-bit bitboards, Principal Variation Search (PVS), a Zobrist transposition table, and an 18-empty exact endgame solver. In a **1,000-game Round-Robin tournament** across all 5 difficulty tiers on 8 cores, v1 took #1 overall (`278W–109L–13D`, 71.1%)—but still dropped 12 games to *Club* and 41 games to *Grandmaster*.

We preserved v1 intact as a baseline and engineered **Unbeatable v2**:
1. **Branchless Bitboard Flips (Dumb7Fill):** Replaced directional `while`-loops in `calc_flips` with unrolled 6-shift branchless bitboard operations—verified 100% bit-exact across 200 games.
2. **Exact 4-Axis Stability & Fixed Potential Mobility:** Fixed a subtle potential-mobility mask bug and upgraded `stable_discs` to compute full rows, columns, and both diagonals so interior stability strictly requires all 4 axes.
3. **Handcrafted Grandmaster Evaluation:** Corner-ownership-aware 3×3 & Edge+2X heuristics, safe mobility vs poisoned C/X-square access, and 4-quadrant local + global parity with 3-phase interpolation.
4. **2-Stage WLD → Exact Endgame Solver (`24-WLD / 20-Exact`):** Added unrolled `solve_1_empty`..`solve_4_empty` leaves, tightened midgame-to-endgame alpha-beta windows, and 2-stage zero-window WLD proofs.
5. **Multi-ProbCut (MPC) + Aspiration Windows + 2-Way Depth-Preferred TT.**

Across **500 balanced XOT games**, `Unbeatable v2` jumped to **`408W – 78L – 14D` (`83.0%`, `+16.96` avg)**, beating `v1` `72W–24L–4D` (`74.0%`) on 2.5× less time (`800ms` vs `2,000ms`), and drew its 100-game mirror match (`47W–46L–7D`, standard start `33–31`).

---

## 3. Phase 2: Building `Omni` — A 100% Pure-Rust Edax Neural Pattern Engine

Even at `83.0%`, `Unbeatable v2`'s handcrafted evaluation hit a ceiling: it still dropped `12` games to *Advanced*, `20` to *Master*, and `20` to *Grandmaster*. Hand-tuning hundreds of interacting edge, diagonal, and corner traps doesn't scale—world-class Othello engines like Edax and Logistello learn exact disc-difference weights across millions of board configurations.

So we built **Omni** (`level = 10`, Level 7) in **100% pure Rust**, keeping `Unbeatable v1` (`Lv.5`) and `Unbeatable v2` (`Lv.6`) completely untouched so every improvement could be measured head-to-head:

### Neural Architecture (`rust_engine/src/patterns.rs`)
- **11 Edax Pattern Families (46 symmetric board instances + 6 global scalars):**
  - `Corner 3×3` (4 rotations), `Edge+2X` (4 sides), `Row 2`, `Row 3`, `Row 4` (4 orientations each), `Diag 8` (2), `Diag 7` (4), `Diag 6` (4), **`Corner 2×5`** (8 orientations), **`Diag 5`** (4), and **`Diag 4`** (4).
  - Global scalars: legal mobility delta, potential mobility delta, stable-disc delta, corner ownership delta, disc parity, and bias.
- **12 Fine 4-Ply Game Stages:** Separate learned weight tables every 4 plies across the entire game—totaling **`2,007,252` `i16` weights (`4.01 MB` raw, embedded directly into `libothello_engine.so` and compressed to ~`1.1 MB` inside the APK)**.
- **Branchless Speed Engineering:**
  - Replaced branchy ternary bit indexing with branchless arithmetic (`2 - (mb << 1) - ob`).
  - Added an `O(1)` **`POW3_LUT[256]`** lookup table for horizontal row extraction (`Row 2/3/4` and top/bottom `Edge+2X`).
  - Fast-skipped expensive `stable_discs` computation when all 4 corners are empty (`<38` discs in leaf eval).
  - Cut midgame median move latency by **44%** (`3,860ms → 2,672ms`).

### Search & Parallelism Engineering (`rust_engine/src/lib.rs`)
- **6-Core Lock-Free XOR-Tagged Atomic Lazy SMP (`SharedTT`):**
  - `1 << 19` buckets (`1,048,576` slots) using lock-free `AtomicU64` XOR-key verification (`key ^ data`), zero mutexes, and deterministic thread diversity (`depth` / move-ordering offsets) across **6 worker threads** on Snapdragon 8 Elite.
  - Parallelizes **both** midgame iterative deepening and deep endgame WLD/Exact proofs—verified at **5.3×–5.6×** real node throughput (`424M–473M nodes/game`, `avg_d = 14.20–14.87`, `0` timeouts).
- **Sound Stability Cutoff + Enhanced Transposition Cutoff (ETC)** + pass-priority boost inside `solve_exact` (`24-empty WLD / 22-empty Exact`).
- **Bitboard Fast-Mobility Move Ordering (`order_moves_fast_mob`)** (~5ns/move at `depth >= 5`) + **Safe Late Move Reductions (`reduce <= 1`, `i >= 5 && depth >= 6`)**.
- **Thermal-Proof Depth Floor:** `guaranteed_min_d = 14` with a snappy `1,800ms` base time and `5.4s` (`3×`) hard floor deadline for `vs Omni`, and a responsive `650ms` budget for the Red AI Assistant.

---

## 4. How We Evaluated, Debugged, and Iteratively Improved `Omni`

We didn't ship the first neural checkpoint—we ran thousands of native Rust benchmark games, inspected lost games move-by-move, and measured every hypothesis empirically.

### Validation MAE Progression (Pure-Rust Trainer `train_patterns.rs`)
| Iteration | Training Pipeline & Architecture | Validation MAE (discs) |
| :--- | :--- | :---: |
| **Gen-1** | 4 stages, 8 patterns, initial self-play | `16.27` |
| **Gen-2 (noisy)** | 6 stages, multi-AI league (had `1/18` midgame random moves!) | `14.40` |
| **Gen-2 Clean** | Removed all midgame random moves after opening plies + TD-Leaf | `10.28` |
| **12-Stage 8-Pat** | 12 fine 4-ply stages, 6,000 clean games | `10.13` |
| **12-Stage 11-Pat** | Added `Corner 2×5`, `Diag 5`, `Diag 4` (2.0M weights) | `9.70` |
| **Edax Anti-Sym (Shipped)** | **3,600 elite Exact-16 games (`179,994` pos) + 4-way mirror/color anti-symmetry (`w[swap01(f)] = -w[f]`) + cross-stage smoothing (18 epochs, `RMSE 11.18`)** | **`8.57`** |

### Key Bugs Found & Fixed Through Evaluation
1. **Tight MPC Margin (`380 cp`) Dropped 3 Club Games (`97W–3L`):** Early Omni pruned valid tactical sacrifices because `3.8` discs was narrower than neural eval variance. Widening Omni's MPC margin to `900 + (depth - 7) * 100` (`min_depth = 7`) immediately turned Club into **`200W – 0L – 0D` (`100.0%`, `+34.68` avg)**!
2. **Midgame Random Noise Poisoned Neural Labels (`14.40` MAE):** The Gen-2 data generator injected a `1/18` random move *after* recording positions, making strong positions look like losses. Eliminating post-opening random moves cut validation error by **`4.1` discs** overnight (`14.40 → 10.28`).
3. **4-Way Anti-Symmetry + Exact-16 Finishes (`9.70 → 8.57` MAE):** Enforcing `w[swap01(f)] = -w[f]` during Adam updates doubled effective training coverage and removed Black/White sign bias, while Exact-16 game finishes gave ground-truth endgame labels with zero overfitting across all 18 epochs.

### Rejected Experiments (Measured & Reverted)
Not every "clever" optimization worked—benchmarks caught 4 regressions immediately:
- **Odd `min_depth = 13`:** Odd-even horizon parity hurt White (`97.5% → 93.0%` vs Master) → reverted to even `min_depth = 14`.
- **Inner-Node Full Pattern Move Ordering + Oversized Per-Thread TT:** Thrashed mobile L3 cache across 8 parallel games (`97.5% → 93.5%`) → reverted in favor of ~5ns bitboard mobility ordering.
- **Skipping `d=13` + Lowering `wld_thr` (`24 → 21`):** Starved `d=14` TT move ordering and lost proven 22–23 empty WLD wins (`97.5% → 95.0%`) → restored `wld_thr = 24` and full `12→13→14`.
- **18-Second Hard Cap (`10×`) + Shared 2×4 SMP Contention:** Ran 5× slower and scored `92.9%` (`65W–5L` at 70/100) → restored the snappy `5.4s` (`3×`) cap.

---

## 5. How Much Better It Got: Verified Championship Scorecards

### 500-Game Championship (`Unbeatable v2` vs `Omni` `10.13`-MAE 12-Stage, 1 core/game)
| Opponent (100 games each) | **Unbeatable v2** (Baseline) | **Omni** (`10.13`-MAE 12-Stage) | Leap |
| :--- | :--- | :--- | :--- |
| **Club (Lv.1)** | 97W – 2L – 1D (97.5%, `+33.50`) | **100W – 0L – 0D** (**100.0%**, `+38.48`) | **0 losses** |
| **Advanced (Lv.2)** | 84W – 12L – 4D (86.0%, `+22.38`) | **100W – 0L – 0D** (**100.0%**, `+28.00`) | **+14.0%, 0 losses** |
| **Master (Lv.3)** | 80W – 20L – 0D (80.0%, `+12.78`) | **97W – 2L – 1D** (**97.5%**, `+17.68`) | **+17.5% (10× fewer losses)** |
| **Grandmaster (Lv.4)** | 75W – 20L – 5D (77.5%, `+10.26`) | **90W – 9L – 1D** (**90.5%**, `+18.68`) | **+13.0%** |
| **Unbeatable v1 / v2** | 72W – 24L – 4D vs v1 (74.0%, `+5.87`) | **88W – 10L – 2D vs v2** (**89.0%**, `+17.06`) | **~+360 Elo over v2** |
| **Total (500 games)** | 408W – 78L – 14D (83.0%, `+16.96`) | **475W – 21L – 4D** (**95.4%**, `+23.98`) | **73% fewer losses** |

### 300-Game 11-Pattern Branchless Fast Suite (`9.70`-MAE, 1 core/game)
| Opponent (100 games each) | Record | Win Rate | Avg Disc Margin | Highlights |
| :--- | :---: | :---: | :---: | :--- |
| **Club (Lv.1)** | **100W – 0L – 0D** | **100.0%** | **`+38.82`** | Record margin, `0` losses |
| **Advanced (Lv.2)** | **99W – 1L – 0D** | **99.0%** | **`+28.55`** | Black `50W–0L`, record margin |
| **Master (Lv.3)** | **97W – 2L – 1D** | **97.5%** | **`+20.54`** | White **`50W–0L–0D`**, `+2.86` disc jump |
| **Total (300 games)** | **296W – 3L – 1D** | **98.8%** | **`+29.30`** | **44% faster midgame**, `0.0ms` median endgame |

### 6-Core Lock-Free Lazy SMP Verification (Real App Execution Mode)
When running the **6-Core Lock-Free Lazy SMP** configuration used inside the app (instead of 1 core/game during parallel bulk benchmarks):
- Flipped `4/4` single-core Master losses (`#4, #5, #13, #38`) to **`3W – 0L – 1D`** (`+18, +24, 0, +36`) with `424M–473M nodes/game`, `avg_d = 14.20–14.87`, and `0` timeouts.
- Flipped all `3/3` remaining single-core losses from the 300-game 11-pattern suite (`Adv #13`, `Master #22`, `Master #24`) to **`3W – 0L`** (`+34, +22, +2`).

> *Note on Shipped Weights:* The 500-game (`95.4%`) and 300-game (`98.8%`) full suites above were recorded on our `10.13`-MAE and `9.70`-MAE milestones. The shipped `v1.0.0` APK integrates the newly trained **`8.57`-MAE (`11.18`-RMSE)** 4-way anti-symmetric Exact-16 weights along with fast mobility ordering and safe LMR (verified with 6/6 Rust unit tests and 9/9 Flutter integration tests), ready for future tournament tuning!

---

## 6. Generating 4,900 Mathematically Verified Endgame Puzzles

Our Rust puzzle generator (`rust_engine/src/bin/gen_puzzles.rs`) produces **14 tiers × 350 = 4,900 unique puzzles** (`2` to `12 Empty Squares`) enforcing:
- **Global Deduplication:** `HashSet<(u64, u64, i32)>` guarantees zero duplicate boards across all 14 tiers.
- **Strict Critical-Win Verification:** Every puzzle has at least one exact winning move (`exact_diff > 0`) **and** at least one refutable non-winning move (`exact_diff <= 0`) verified by our Rust exact solver.

---

## 7. Cracking the On-Device ARM64 Release APK Pipeline (`258 MB` → `9.6 MB` with 2M Neural Weights & Futuristic AI Theme)

Compiling a Flutter Android Release APK natively on an ARM64 phone required solving three hurdles:
1. **x86_64 `aapt2`:** Wrapped via `qemu-x86_64` and wired via `android.aapt2FromMavenOverride`.
2. **Android AOT `gen_snapshot`:** Wrapped Flutter's `gen_snapshot.x64` with **`box64`** (`BOX64_NOBANNER=1 exec box64 ...`) to produce a byte-exact `product android compressed-pointers` ARM64 AOT snapshot.
3. **96.3% APK Size Reduction (`258 MB` Debug → `9.6 MB` Release):** Symlinked NDK `llvm-strip`/`llvm-objcopy` to native ARM64 `llvm-strip-18`/`llvm-objcopy-18`, enabled R8 minification + resource shrinking, `--obfuscate --split-debug-info`, and `--tree-shake-icons` (99.7% font reduction). Even after embedding **`2,007,252` neural weights (`4.01 MB` raw)** and full high-density adaptive launcher icons, the final `v1.0.0` Release APK is just **`9.6 MB`**!

---

## 8. App Integration & Futuristic Omni AI Visual Identity

- **Level 7 `Omni` + Legacy Engines Preserved:** Players can challenge `Omni` (`Lv.7`, default) or compare it directly against `Unbeatable v2` (`Lv.6`) and `Unbeatable v1` (`Lv.5`).
- **Red Omni AI Assistant Throughout:** Replaced `Unbeatable v2` with **Omni** as the toggleable Red **Assistant** in `vs Rust AI` and `2P Local` (`650ms` 6-core Lazy SMP), and upgraded Practice Mode's Interactive Lessons & Endgame Puzzle AI replies to **Omni**.
- **Futuristic Obsidian AI Theme & Adaptive Icon:** Unified obsidian midnight-emerald board with subtle cyan & gold neural circuit seams, glowing crimson-core obsidian black discs, cyan-rimmed metallic white discs, and a matching full-bleed Android Adaptive Icon.
- **Edge-to-Edge Board & Portrait Lock:** Full-width 8×8 grid with compact `A–H` / `1–8` borders, `portraitUp` lock, `0.75s` AI pacing (`1.0s` in Practice Mode), `1.0s` `PASS` banner, Undo/Retry, and Live Butterfly Score Numbers (`💡`).

---

## Try It / Explore the Code
- **GitHub Repository:** [https://github.com/localhost-server/othello-reversi-ai](https://github.com/localhost-server/othello-reversi-ai)
- **Download Release APK (`v1.0.0`, 9.6 MB ARM64):** [Othello-Reversi-AI-v1.0.0-arm64.apk](https://github.com/localhost-server/othello-reversi-ai/releases/download/v1.0.0/Othello-Reversi-AI-v1.0.0-arm64.apk)
- **Tech Stack:** Pure Rust (`cdylib` bitboard + 2M-weight Edax neural engine + Lock-Free Lazy SMP) · Flutter (Vulkan Impeller) · Kotlin (`MethodChannel`) · Python + Pillow + FFmpeg (video rendering)
