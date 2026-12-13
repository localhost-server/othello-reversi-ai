<p align="center">
  <img src="docs/assets/othello-icon-512.png" width="128" alt="Othello Reversi AI Icon" />
</p>

<h1 align="center">Othello Reversi AI</h1>

<p align="center">
  <strong>100% Offline Neural Bitboard Othello / Reversi for Android</strong><br />
  7 Prestige AI Tiers &middot; Omni Apex Engine &middot; 9.7 MB Standalone APK &middot; Zero Ads &middot; Open Source (GNU GPLv3)
</p>

<p align="center">
  <a href="https://github.com/localhost-server/othello-reversi-ai/releases/latest"><img src="https://img.shields.io/github/v/release/localhost-server/othello-reversi-ai?style=flat-square&color=00d2d3" alt="Latest Release" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPLv3-blue?style=flat-square" alt="GNU GPLv3 License" /></a>
  <a href="https://apps.obtainium.imranr.dev/redirect?r=obtainium%3A%2F%2Fadd%2Fhttps%3A%2F%2Fgithub.com%2Flocalhost-server%2Fothello-reversi-ai"><img src="https://img.shields.io/badge/Obtainium-1--Click%20Auto--Update-8b5cf6?style=flat-square" alt="Add to Obtainium" /></a>
  <a href="https://localhost-server.github.io/blogs/posts/othello-reversi-ai/"><img src="https://img.shields.io/badge/Engineering-Blog%20Post-f59e0b?style=flat-square" alt="Engineering Blog Post" /></a>
</p>

An original, ad-free, open-source (**GNU GPLv3**) **Othello / Reversi** application powered by a **100% pure-Rust** 64-bit bitboard & Edax-pattern neural AI engine (`cdylib` via `dart:ffi`) and a **Flutter** Vulkan Impeller UI, compiled natively on Android into a compact **9.7 MB** ARM64 Release APK.

## Key Features
- **7 Prestige AI Difficulty Tiers (`Club` → `Advanced` → `Master` → `Grandmaster` → `Legend` → `Unbeatable` → `Omni`):** Distinct visual rank badges, escalating tactical intelligence, and an apex neural engine at Level 7.
- **2-Stage Full-Strength Omni AI Assistant:** Toggleable in-game Red **Assistant** powered by **Omni** across 6 CPU cores (instant `280ms` preview followed by automatic `1,800ms` / Depth-14+ refinement), plus **Omni** opponent replies in Practice Mode.
- **Theme & FX Studio (`Settings` Tab):**
  - **5 Board Themes:** *Omni Cyber*, *Cyberpunk Neon*, *Obsidian Gold*, *Arctic Hologram*, and *Classic Felt*
  - **5 Disc Themes:** High-res photorealistic *Omni Photoreal* sprites, translucent neon *Cyber Holo-Glass*, glowing *Plasma Orbs*, *Classic Gloss*, and *Minimalist Pro*
  - **121-Opening Symmetry-Aware Book + Live Cyber-Hologram & Milestone Animations:** Complete 121-entry WOF/tournament opening catalog (**Perpendicular**, **Diagonal**, **Parallel**, **Tiger**, **Tiger(Many Blacks)**, **Mako Tiger**, **Banana**, **Tama Plaza**, **Logistello**, **Dragon**, **Fuujin**, **Shrimp**, **Crayfish**, **Cat**, **Cow**, **Buffalo**, **Snake/Peasant**, **Sand Snake**, **Mamushi**, **Tsuchinoko**, **Bat**, **Bat (Kling)**, **Sailboat**, **Aircraft/Feldborg**, **Tank**, **Chicken**, **Rabbit**, **Wild Rabbit**, **No Rabbit**, **Mimura**, **Ralle**, **Crane**, **Owaku**, **Rose**, **Rose-v-Toth**, **Rose-Bill**, **Horse**, **Deer**, **Mouse**, **Rocket**, **Swallow**, **Stephenson**, **Heath**, etc.) with geometric neon lasers & 19 transparent cyber-hologram emblems (unique neon hue per sub-opening), plus staggered 3D `rotationY` flips, **Corner Locked**, **Trap Punished**, **4-Corner Crown**, **Edge Dominated**, **Fortress Locked**, **Board Split**, **Hyper Beam**, **Diagonal Slash**, **Crossfire**, **Comeback Surge**, **Perfect Draw**, and **Victory / Defeat**, chained sequentially (`COMBO 1/N`) while freezing both player clocks until complete.
  - **8 Zero-Latency Native `SoundPool` Sci-Fi Sound Effects:** Tactile obsidian clicks, flip cascades, holographic chimes, laser sweeps, and triumph chords with Settings & in-game mute toggles.
- **Practice & Endgame Study (4,900 Verified Puzzles):**
  - **14 Endgame Tiers** (`2` to `12 Empty Squares`, **350 unique strict critical-win puzzles per tier = 4,900 puzzles** verified by the exact solver) + **Today's 3 Daily Puzzles** + **Interactive Strategy Lessons**
  - Persistent solved progress & theme settings via native Android `SharedPreferences` (`MethodChannel`)
  - **1-second AI reply pacing**, **Undo**, **Next Puzzle** auto-advance, and toggleable **Live Butterfly Score Numbers (💡)**

---

## AI Architecture & How Each Level Works

To keep the in-app interface clean and mysterious, technical search parameters are kept out of the UI and documented here instead. Every AI level runs natively on **64-bit bitboards** with branchless **Dumb7Fill** move/flip generation (`rust_engine/src/lib.rs`, `rust_engine/src/patterns.rs`):

| Level | In-App Name | Engine ID | Midgame Search & Pruning | Evaluation Function | Endgame Solver | Parallelism |
| :-: | :--- | :-: | :--- | :--- | :--- | :--- |
| **1** | **Club** | `4` | Alpha-Beta / PVS to **Depth 4** | Classic positional weights + mobility | **6-empty** exact disc solver | Single-core |
| **2** | **Advanced** | `5` | PVS + Zobrist Transposition Table to **Depth 6** | Positional + mobility + corner control | **10-empty** exact solver | Single-core |
| **3** | **Master** | `6` | Iterative Deepening PVS + TT + Killers to **Depth 9** | Positional + mobility + stability heuristics | **14-empty** exact solver | Single-core |
| **4** | **Grandmaster** | `7` | Iterative Deepening PVS + Aspiration + History to **Depth 12** | Full mobility, corners, parity & stability | **16-empty** exact solver | Single-core |
| **5** | **Legend** *(legacy v1)* | `8` | Iterative Deepening PVS + Zobrist TT to **Depth 14** | Classic bitboard heuristic evaluation (`eval_mode = 0`) | **18-empty** exact solver | Single-core |
| **6** | **Unbeatable** *(legacy v2)* | `9` | **18-ply** PVS + **Multi-ProbCut (MPC)** + Aspiration Windows + 2-Way Depth-Preferred TT | Handcrafted Grandmaster eval (`eval_mode = 1`): 4-axis exact `stable_discs`, corner-ownership 3×3 & Edge+2X wing/Stoner traps, safe mobility, 4-quadrant local + global parity | **24-empty WLD** zero-window proof + **20-empty Exact** bisection + unrolled 1–4 empty leaf solvers | Single-core |
| **7** | **Omni** *(Apex Default)* | `10` | **Iterative Deepening PVS** with **guaranteed Depth 14 floor** (`1,800ms` base / `5.4s` hard cap), widened MPC (`900 + (d-7)*100`), bitboard fast-mobility move ordering (`~5ns`), and safe LMR (`reduce <= 1`) | **100% Pure-Rust 12-Stage Edax Neural Pattern Engine (`eval_mode = 2`):** **11 Edax pattern families** (`Corner 3×3`, `Edge+2X`, `Row 2/3/4`, `Diag 8/7/6`, `Corner 2×5`, `Diag 5`, `Diag 4` = 46 symmetric instances + 6 global scalars) × 12 fine 4-ply stages = **`2,007,252` `i16` weights**, branchless `POW3_LUT[256]`, 4-way mirror + color-inversion anti-symmetry (`Val MAE = 8.57` discs, `Val RMSE = 11.18`) | **24-empty WLD** + **22-empty Exact** with sound **Stability Cutoff**, **Enhanced Transposition Cutoff (ETC)**, pass-priority boost, and unrolled 1–4 empty solvers | **6-Core Lock-Free XOR-Tagged Atomic Lazy SMP** (`1,048,576`-entry `SharedTT`, zero mutexes, parallel midgame + parallel endgame) |

> All legacy engines (**Legend / v1** and **Unbeatable / v2**) are strictly hash-salted (`eval_mode` isolation) and preserved intact so players and benchmarks can compare handcrafted bitboard search directly against **Omni**'s neural pattern engine.

---

## Rust Engine Benchmark Results (`Omni` vs `Unbeatable`)

### 500-Game Championship Benchmark (50 balanced 6-ply XOT openings × 2 color swaps = 100 games/opponent, 1 core/game)
| Opponent | **Unbeatable** (Lv.6 / v2) | **Omni** (`10.13`-MAE 12-Stage) | Gain |
| :--- | :--- | :--- | :--- |
| **Club (Lv.1)** | 97W – 2L – 1D (97.5%, `+33.50`) | **100W – 0L – 0D** (**100.0%**, `+38.48`) | **+2.5%** (0 losses) |
| **Advanced (Lv.2)** | 84W – 12L – 4D (86.0%, `+22.38`) | **100W – 0L – 0D** (**100.0%**, `+28.00`) | **+14.0%** (0 losses) |
| **Master (Lv.3)** | 80W – 20L – 0D (80.0%, `+12.78`) | **97W – 2L – 1D** (**97.5%**, `+17.68`) | **+17.5%** (10× fewer losses) |
| **Grandmaster (Lv.4)** | 75W – 20L – 5D (77.5%, `+10.26`) | **90W – 9L – 1D** (**90.5%**, `+18.68`) | **+13.0%** |
| **Legend / Unbeatable** | 72W – 24L – 4D vs Legend (74.0%, `+5.87`) | **88W – 10L – 2D vs Unbeatable** (**89.0%**, `+17.06`) | **~+360 Elo leap** |
| **Total (500 games)** | 408W – 78L – 14D (83.0%, `+16.96`) | **475W – 21L – 4D** (**95.4%**, `+23.98`) | **73% fewer losses** |

### 300-Game 11-Pattern Branchless Fast Suite (`9.70`-MAE, 1 core/game)
- **Club:** `100W – 0L – 0D` (**100.0%**, `+38.82` avg)
- **Advanced:** `99W – 1L – 0D` (**99.0%**, `+28.55` avg, Black `50W–0L`)
- **Master:** `97W – 2L – 1D` (**97.5%**, `+20.54` avg, White **`50W–0L–0D`**)
- **Overall:** **`296W – 3L – 1D / 300` (`98.8%`, `+29.30` avg)** with **44% faster midgame median** (`3,860ms → 2,672ms`) and `0.0ms` median endgame latency.

### 6-Core Lock-Free Lazy SMP + `8.57`-MAE Edax Anti-Symmetric Upgrade
- **Lazy SMP Scaling:** Verified **5.3×–5.6×** node throughput (`424M–473M nodes/game`, `avg_d = 14.20–14.87`, `0` timeouts), flipping all `3/3` single-core losses from the 300-game suite (`Adv #13`, `Master #22`, `Master #24`) to **`3W – 0L`** (`+34, +22, +2`).
- **Shipped Weights:** Re-trained on `3,600` elite Exact-16 games (`179,994` positions) with **4-way mirror + color-inversion anti-symmetric weight tying** and **cross-stage smoothing**, reducing validation MAE monotonically from `16.27` (Gen-1) → `14.40` → `10.28` → `10.13` → `9.70` → **`8.57` discs** (`Val RMSE = 11.18`).

## Benchmarking, AI-vs-AI Tournaments & Training Stronger Models

Every claim in the benchmark tables above is reproducible directly from this repository using our pure-Rust multi-threaded tournament harness (`rust_engine/src/bin/bench_match.rs`) — **no Python or external tools required**.

### 1. Run a Head-to-Head AI Tournament (`bench_match`)
```bash
cd rust_engine
cargo run --release --bin bench_match -- \
  <p1_id> <p1_ms> <p2_id> <p2_ms> [openings] [workers] [out_json] [smp_threads]
```

| Argument | Description | Default |
| :--- | :--- | :--- |
| `<p1_id>` / `<p2_id>` | Engine IDs: `4` Club, `5` Advanced, `6` Master, `7` Grandmaster, `8` Legend, `9` Unbeatable, `10` Omni | `10` vs `4` |
| `<p1_ms>` / `<p2_ms>` | Per-move time budget in milliseconds for Player 1 and Player 2 | `1600` / `300` |
| `[openings]` | Number of depth-verified balanced 6-ply openings (`openings × 2` total games — every opening is played once as Black and once as White) | `50` (`100` games) |
| `[workers]` | Number of games played concurrently across CPU cores | `8` |
| `[out_json]` | Path to save structured win/loss/draw, disc margin, latency, and loss-index JSON | `bench_match_result.json` |
| `[smp_threads]` | Lazy SMP threads per move for Omni (`1` when running parallel workers; `4–6` when `workers=1` to simulate real on-device play) | `1` (or `4` if `workers=1`) |

#### Ready-to-Run Examples
```bash
cd rust_engine

# Quick 20-game smoke test (10 balanced openings × 2 colors): Omni vs Unbeatable
cargo run --release --bin bench_match -- 10 1800 9 1200 10 8 quick_test.json

# Full 100-game Championship match: Omni vs Master across 8 parallel game workers
cargo run --release --bin bench_match -- 10 1800 6 600 50 8 omni_vs_master_100.json

# Real-device 6-Core Lazy SMP simulation (1 game at a time × 6 SMP cores per move)
cargo run --release --bin bench_match -- 10 1800 9 1200 10 1 omni_6core_smp.json 6

# Print full CLI usage
cargo run --release --bin bench_match -- --help
```

Each run prints live progress every 10 games, final **W–L–D**, **Black vs. White split**, **average disc margin**, **min/avg/median/max latency** (broken down by midgame, endgame, and forced moves), and saves `p2_win_games` in JSON so any loss can be inspected by `opening_idx`.

### 2. Train & Verify Even Stronger Neural Weights
Want to push **Omni** even further and contribute stronger weights to the app?
```bash
cd rust_engine

# 1. Generate high-depth Exact-16 self-play games and train 12-stage Edax weights
cargo run --release --bin train_patterns

# 2. Verify your new pattern_weights.bin beats Unbeatable & Master in a 100-game match
cargo run --release --bin bench_match -- 10 1800 9 1200 50 8 candidate_vs_unbeatable.json

# 3. Rebuild the Android ARM64 shared library so the Flutter app uses your upgraded AI
cargo build --release --target aarch64-linux-android
cp target/aarch64-linux-android/release/libothello_engine.so \
   ../app/android/app/src/main/jniLibs/arm64-v8a/libothello_engine.so
```
Only candidate weights that show a verified **lower validation MAE/RMSE** and **strictly higher 100-game win rate / disc margin** in `bench_match` are promoted into the shipped app.

---

## Repository Structure
- `rust_engine/` — Native Rust bitboard & neural engine (`src/lib.rs`, `src/patterns.rs`, `src/pattern_weights.bin`), pure-Rust neural trainer (`src/bin/train_patterns.rs`), multi-threaded AI tournament runner (`src/bin/bench_match.rs`), and strict endgame puzzle generator (`src/bin/gen_puzzles.rs`)
- `app/` — Flutter Android/web client (`lib/`, `android/`, `assets/puzzles/`, `assets/images/`, `test/widget_test.dart`)
- `docs/assets/` — Repository icon (`othello-icon-512.png`) and GitHub Social Preview banner (`social-preview.png`)
- `server/` — Zero-dependency Node.js HTTP/WebSocket local arena server (`server.mjs`)

## Build & Test Commands
```bash
# 1. Test & build Rust native library (host + Android ARM64)
cd rust_engine
cargo test --release
cargo build --release
cargo build --release --target aarch64-linux-android
cp target/aarch64-linux-android/release/libothello_engine.so \
   ../app/android/app/src/main/jniLibs/arm64-v8a/libothello_engine.so

# 2. Analyze, test, and build compact Android ARM64 Release APK
cd ../app
flutter analyze
flutter test
flutter build apk --release --target-platform android-arm64 \
  --obfuscate --split-debug-info=build/symbols --tree-shake-icons
```

## Support Development

Othello Reversi AI is **100% free, open-source, offline, and ad-free**. If it helps your game or study workflow, you can support ongoing development:

- **Ko-fi:** [https://ko-fi.com/kaliansh](https://ko-fi.com/kaliansh)
- **Bitcoin (`BTC`):**
  ```text
  12ED71no1Xxs7k6DXEpXTexakyisvhtGXf
  ```
- **Ethereum / ERC20 (`ETH` / `USDT` / `USDC`):**
  ```text
  0x9d7fa4d4b1daad6464d64851fa021f49f6e54836
  ```

## License

Othello Reversi AI is free and open-source software licensed under the **[GNU General Public License v3.0 (GPLv3)](LICENSE)**. You are free to use, study, modify, and share it under the terms of GPLv3; any distributed modifications or derivative works must remain open-source under GPLv3.
