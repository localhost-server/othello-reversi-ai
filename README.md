# Othello Reversi AI (Rust Neural Bitboard Engine + Flutter)

An original, ad-free **Othello / Reversi** application powered by a **100% pure-Rust** 64-bit bitboard & Edax-pattern neural AI engine (`cdylib` via `dart:ffi`) and a **Flutter** Vulkan Impeller UI, compiled natively on Android into a compact **9.6 MB** ARM64 Release APK.

## Key Features
- **7 Competitive Rust AI Levels (`vs Rust AI`):**
  1. **Club** — Depth 4 + 6-empty exact solve
  2. **Advanced** — Depth 6 + 10-empty exact solve
  3. **Master** — Depth 9 + 14-empty exact solve
  4. **Grandmaster** — Depth 12 + 16-empty exact solve
  5. **Unbeatable v1** — 14-ply PVS + 18-empty exact solver
  6. **Unbeatable v2** — 18-ply MPC+PVS + 20-empty exact / 24-WLD
  7. **Omni (Lv.7 · Default)** — **12-Stage Edax Neural Pattern Engine** (`11` pattern families, `2,007,252` `i16` weights) + **6-Core Lock-Free Lazy SMP** (`1,048,576`-entry XOR-tagged atomic TT) + **Branchless `POW3_LUT`** + **Safe LMR** + **Stability Cutoff & ETC** + **22-empty Exact / 24-empty WLD Endgame Solver**
- **Omni AI Assistant Throughout the App:**
  - Toggleable in-game **Assistant** (`vs Rust AI` and `2P Local`) powered by **Omni** (`level 10`, 6-Core Lazy SMP), highlighting the recommended move in **red** while all other legal moves stay **white**.
  - **Practice Mode** interactive lessons and endgame puzzles also use **Omni** for optimal opponent replies.
- **Practice & Endgame Study (4,900 Verified Puzzles):**
  - **14 Endgame Tiers** (`2` to `12 Empty Squares`, **350 unique strict critical-win puzzles per tier = 4,900 puzzles** verified by the Rust exact solver) + **Today's 3 Daily Puzzles** + **Interactive Strategy Lessons**
  - Persistent solved progress via native Android `SharedPreferences` (`MethodChannel`)
  - **1-second AI reply pacing**, **Undo**, **Next Puzzle** auto-advance, and toggleable **Live Butterfly Score Numbers (💡)**
- **Clean Gameplay UX:**
  - Full-width edge-to-edge board with compact `A–H` / `1–8` labels
  - Portrait orientation lock (`portraitUp`)
  - `0.75s` AI turn pacing in `vs Rust AI`, `1.0s` centered `PASS` banner, live evaluation bar, move-by-move review & accuracy/blunder graph, and `2P Local` / `Othello XOT` / `Othello 1m` / `Othello 5m` modes.

## Rust Engine Benchmark Results (`Omni` vs `Unbeatable v2`)

### 500-Game Championship Benchmark (50 balanced 6-ply XOT openings × 2 color swaps = 100 games/opponent, 1 core/game)
| Opponent | **Unbeatable v2** (Baseline) | **Omni** (`10.13`-MAE 12-Stage) | Gain |
| :--- | :--- | :--- | :--- |
| **Club (Lv.1)** | 97W – 2L – 1D (97.5%, `+33.50`) | **100W – 0L – 0D** (**100.0%**, `+38.48`) | **+2.5%** (0 losses) |
| **Advanced (Lv.2)** | 84W – 12L – 4D (86.0%, `+22.38`) | **100W – 0L – 0D** (**100.0%**, `+28.00`) | **+14.0%** (0 losses) |
| **Master (Lv.3)** | 80W – 20L – 0D (80.0%, `+12.78`) | **97W – 2L – 1D** (**97.5%**, `+17.68`) | **+17.5%** (10× fewer losses) |
| **Grandmaster (Lv.4)** | 75W – 20L – 5D (77.5%, `+10.26`) | **90W – 9L – 1D** (**90.5%**, `+18.68`) | **+13.0%** |
| **Unbeatable v1 / v2** | 72W – 24L – 4D vs v1 (74.0%, `+5.87`) | **88W – 10L – 2D vs v2** (**89.0%**, `+17.06`) | **~+360 Elo over v2** |
| **Total (500 games)** | 408W – 78L – 14D (83.0%, `+16.96`) | **475W – 21L – 4D** (**95.4%**, `+23.98`) | **73% fewer losses** |

### 300-Game 11-Pattern Branchless Fast Suite (`9.70`-MAE, 1 core/game)
- **Club:** `100W – 0L – 0D` (**100.0%**, `+38.82` avg)
- **Advanced:** `99W – 1L – 0D` (**99.0%**, `+28.55` avg, Black `50W–0L`)
- **Master:** `97W – 2L – 1D` (**97.5%**, `+20.54` avg, White **`50W–0L–0D`**)
- **Overall:** **`296W – 3L – 1D / 300` (`98.8%`, `+29.30` avg)** with **44% faster midgame median** (`3,860ms → 2,672ms`) and `0.0ms` median endgame latency.

### 6-Core Lock-Free Lazy SMP + `8.57`-MAE Edax Anti-Symmetric Upgrade
- **Lazy SMP Scaling:** Verified **5.3×–5.6×** node throughput (`424M–473M nodes/game`, `avg_d = 14.20–14.87`, `0` timeouts), flipping all `3/3` single-core losses from the 300-game suite (`Adv #13`, `Master #22`, `Master #24`) to **`3W – 0L`** (`+34, +22, +2`).
- **Shipped Weights:** Re-trained on `3,600` elite Exact-16 games (`179,994` positions) with **4-way mirror + color-inversion anti-symmetric weight tying** and **cross-stage smoothing**, reducing validation MAE monotonically from `16.27` (Gen-1) → `14.40` → `10.28` → `10.13` → `9.70` → **`8.57` discs** (`Val RMSE = 11.18`).

## Repository Structure
- `rust_engine/` — Native Rust bitboard & neural engine (`src/lib.rs`, `src/patterns.rs`, `src/pattern_weights.bin`), pure-Rust neural trainer (`src/bin/train_patterns.rs`), multi-threaded benchmark CLI (`src/bin/bench_match.rs`), and strict puzzle generator (`src/bin/gen_puzzles.rs`)
- `app/` — Flutter mobile/web client (`lib/`, `android/`, `assets/puzzles/`, `test/widget_test.dart`)
- `server/` — Zero-dependency Node.js HTTP/WebSocket local arena server (`server.mjs`)
- `run_tournament.py`, `run_v2_tournament.py`, `run_v2_mirror_100.py`, `render_gm_vs_unbeatable_v2_3s.py` — Benchmark & Full-HD 3s/move match video scripts + JSON benchmark results

## Build & Test Commands
```bash
# 1. Test & build Rust native library (host + Android ARM64)
cd rust_engine
cargo test --release
cargo build --release
cargo build --release --target aarch64-linux-android
cp target/aarch64-linux-android/release/libothello_engine.so \
   ../app/android/app/src/main/jniLibs/arm64-v8a/libothello_engine.so

# 2. Optional: train Omni pattern weights or run native Rust benchmarks
cargo run --release --bin train_patterns
cargo run --release --bin bench_match -- 10 6 100 1800 600 6

# 3. Analyze, test, and build compact Android ARM64 Release APK
cd ../app
flutter analyze
flutter test
flutter build apk --release --target-platform android-arm64 \
  --obfuscate --split-debug-info=build/symbols --tree-shake-icons
```

## About the Developer & Other Projects

Built by **[@localhost-server](https://github.com/localhost-server)**. Other open-source systems tools from the same developer:

- **[BroCode Linux (BroCU)](https://github.com/localhost-server/brocode-linux)** — Self-contained Ubuntu 24.04.5 LTS ARM64 Linux developer environment, zero-root Vulkan GPU compute & hardware bridge on Android.
- **[Termon](https://github.com/localhost-server/Termon)** — Fast, 100% offline, browser-style native desktop terminal with persistent Rust PTY daemon & Live Undo Grace.
- **[TorGrid](https://github.com/localhost-server/TorGrid)** — Self-healing 1,100-IP rotating Tor SOCKS5/HTTP proxy pool & split-tunnel Android VPN.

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
- **Contact:** `dev.kali.ansh@gmail.com`
