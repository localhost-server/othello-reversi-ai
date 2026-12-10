# Othello Reversi AI (Rust Bitboard Engine + Flutter)

An original, ad-free **Othello / Reversi** application powered by a native **Rust** 64-bit bitboard AI engine (`cdylib` via `dart:ffi`) and a **Flutter** UI, optimized into a compact **7.9 MB** ARM64 Android Release APK.

## Key Features
- **6 Competitive Rust AI Levels (`vs Rust AI`):**
  1. **Club** — Depth 4 + 6-empty exact solve
  2. **Advanced** — Depth 6 + 10-empty exact solve
  3. **Master** — Depth 9 + 14-empty exact solve
  4. **Grandmaster** — Depth 12 + 16-empty exact solve
  5. **Unbeatable v1** — 14-ply PVS + 18-empty exact solver
  6. **Unbeatable v2** — 18-ply Multi-ProbCut + PVS + Aspiration Windows + 2-Way Depth-Preferred TT + 20-empty Exact / 24-empty WLD Endgame Solver
- **Unbeatable v2 AI Assistant:** Toggleable in-game **Assistant** highlighting Unbeatable v2's recommended move in **red** while all other legal moves remain **white**.
- **Practice & Endgame Study (4,900 Verified Puzzles):**
  - **14 Endgame Tiers** (`2` to `12 Empty Squares`, **350 unique strict critical-win puzzles per tier = 4,900 puzzles** verified by the Rust exact solver) + **Today's 3 Daily Puzzles** + **Interactive Strategy Lessons**
  - Persistent solved progress via native Android `SharedPreferences` (`MethodChannel`)
  - **1-second AI reply pacing**, **Undo**, **Next Puzzle** auto-advance, and toggleable **Live Butterfly Score Numbers (💡)**
- **Clean Gameplay UX:**
  - Full-width edge-to-edge board with compact `A–H` / `1–8` labels
  - Portrait orientation lock (`portraitUp`)
  - `0.75s` AI turn pacing in `vs Rust AI`, `1.0s` centered `PASS` banner, live evaluation bar, move-by-move review & accuracy/blunder graph, and `2P Local` / `Othello XOT` / `Othello 1m` / `Othello 5m` modes.

## Rust Engine Benchmark Results (`Unbeatable v2`)
- **500-Game Championship Benchmark** (`run_v2_tournament.py`, 50 balanced 6-ply XOT openings × 2 color swaps = 100 games/opponent):
  - vs **Club**: **97W – 2L – 1D** (**97.5%**, avg `+33.50` discs)
  - vs **Advanced**: **84W – 12L – 4D** (**86.0%**, avg `+22.38` discs)
  - vs **Master**: **80W – 20L – 0D** (**80.0%**, avg `+12.78` discs)
  - vs **Grandmaster**: **75W – 20L – 5D** (**77.5%**, avg `+10.26` discs)
  - vs **Unbeatable v1**: **72W – 24L – 4D** (**74.0%**, avg `+5.87` discs, using 800ms/move vs v1's 2,000ms/move)
  - **Overall:** **408W – 78L – 14D / 500** (**83.0%**, avg `+16.96` discs)
- **100-Game Mirror Match (`Unbeatable v2A vs Unbeatable v2B`):**
  - **v2A:** `47W` | **v2B:** `46W` | **Draws:** `7` (Standard Start: `33–31`)

## Repository Structure
- `rust_engine/` — Native Rust bitboard engine (`src/lib.rs`) + strict puzzle generator (`src/bin/gen_puzzles.rs`)
- `app/` — Flutter mobile/web client (`lib/`, `android/`, `assets/puzzles/`, `test/widget_test.dart`)
- `server/` — Zero-dependency Node.js HTTP/WebSocket local arena server (`server.mjs`)
- `run_tournament.py`, `run_v2_tournament.py`, `run_v2_mirror_100.py`, `render_gm_vs_unbeatable_v2_3s.py` — Multi-core benchmark & Full-HD 3s/move match video scripts + JSON benchmark results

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
