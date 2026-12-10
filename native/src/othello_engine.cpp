#include "othello_engine.h"

#include <algorithm>
#include <array>
#include <chrono>
#include <climits>
#include <cstdint>
#include <cstring>
#include <vector>

namespace {

constexpr uint64_t kNotAFile = 0xFEFEFEFEFEFEFEFEULL;
constexpr uint64_t kNotHFile = 0x7F7F7F7F7F7F7F7FULL;
constexpr uint64_t kCornersMask = 0x8100000000000081ULL;
constexpr uint64_t kXSquaresMask = 0x0042000000004200ULL;
constexpr uint64_t kCSquaresMask = 0x4281000000008142ULL;

constexpr int32_t kInf = 10000000;
constexpr int32_t kExactWinBase = 500000;

constexpr int32_t kPosWeights[64] = {
    120, -25,  20,   5,   5,  20, -25, 120,
    -25, -45,  -5,  -5,  -5,  -5, -45, -25,
     20,  -5,  15,   3,   3,  15,  -5,  20,
      5,  -5,   3,   3,   3,   3,  -5,   5,
      5,  -5,   3,   3,   3,   3,  -5,   5,
     20,  -5,  15,   3,   3,  15,  -5,  20,
    -25, -45,  -5,  -5,  -5,  -5, -45, -25,
    120, -25,  20,   5,   5,  20, -25, 120,
};

inline int popcnt(uint64_t b) { return __builtin_popcountll(b); }
inline int ctz(uint64_t b) { return __builtin_ctzll(b); }

inline uint64_t shift_e(uint64_t b) { return (b & kNotHFile) << 1; }
inline uint64_t shift_w(uint64_t b) { return (b & kNotAFile) >> 1; }
inline uint64_t shift_s(uint64_t b) { return b << 8; }
inline uint64_t shift_n(uint64_t b) { return b >> 8; }
inline uint64_t shift_se(uint64_t b) { return (b & kNotHFile) << 9; }
inline uint64_t shift_sw(uint64_t b) { return (b & kNotAFile) << 7; }
inline uint64_t shift_ne(uint64_t b) { return (b & kNotHFile) >> 7; }
inline uint64_t shift_nw(uint64_t b) { return (b & kNotAFile) >> 9; }

template <typename ShiftFn>
inline uint64_t dir_moves(uint64_t me, uint64_t opp, uint64_t empty, ShiftFn sh) {
  uint64_t m = sh(me) & opp;
  m |= sh(m) & opp;
  m |= sh(m) & opp;
  m |= sh(m) & opp;
  m |= sh(m) & opp;
  m |= sh(m) & opp;
  return sh(m) & empty;
}

uint64_t compute_legal_moves(uint64_t me, uint64_t opp) {
  uint64_t empty = ~(me | opp);
  return dir_moves(me, opp, empty, shift_e) |
         dir_moves(me, opp, empty, shift_w) |
         dir_moves(me, opp, empty, shift_n) |
         dir_moves(me, opp, empty, shift_s) |
         dir_moves(me, opp, empty, shift_ne) |
         dir_moves(me, opp, empty, shift_nw) |
         dir_moves(me, opp, empty, shift_se) |
         dir_moves(me, opp, empty, shift_sw);
}

template <typename ShiftFn>
inline uint64_t dir_flips(uint64_t sq, uint64_t me, uint64_t opp, ShiftFn sh) {
  uint64_t line = 0;
  uint64_t cur = sh(sq);
  while (cur & opp) {
    line |= cur;
    cur = sh(cur);
  }
  return (cur & me) ? line : 0ULL;
}

uint64_t compute_flips(uint64_t me, uint64_t opp, int sq) {
  if (sq < 0 || sq >= 64) return 0ULL;
  uint64_t bit = 1ULL << sq;
  if ((me | opp) & bit) return 0ULL;
  return dir_flips(bit, me, opp, shift_e) |
         dir_flips(bit, me, opp, shift_w) |
         dir_flips(bit, me, opp, shift_n) |
         dir_flips(bit, me, opp, shift_s) |
         dir_flips(bit, me, opp, shift_ne) |
         dir_flips(bit, me, opp, shift_nw) |
         dir_flips(bit, me, opp, shift_se) |
         dir_flips(bit, me, opp, shift_sw);
}

uint64_t edge_stable_from_corners(uint64_t p) {
  uint64_t stable = 0;
  auto trace = [&](int start, int step) {
    for (int i = 0, sq = start; i < 8; ++i, sq += step) {
      if (p & (1ULL << sq)) {
        stable |= (1ULL << sq);
      } else {
        break;
      }
    }
  };
  if (p & (1ULL << 0)) { trace(0, 1); trace(0, 8); }
  if (p & (1ULL << 7)) { trace(7, -1); trace(7, 8); }
  if (p & (1ULL << 56)) { trace(56, 1); trace(56, -8); }
  if (p & (1ULL << 63)) { trace(63, -1); trace(63, -8); }
  return stable;
}

uint64_t frontier_discs(uint64_t p, uint64_t empty) {
  uint64_t adj_empty = shift_e(empty) | shift_w(empty) | shift_n(empty) | shift_s(empty) |
                       shift_ne(empty) | shift_nw(empty) | shift_se(empty) | shift_sw(empty);
  return p & adj_empty;
}

int32_t evaluate_position(uint64_t me, uint64_t opp) {
  uint64_t occ = me | opp;
  uint64_t empty = ~occ;
  int total_discs = popcnt(occ);
  int empty_cnt = 64 - total_discs;

  uint64_t my_moves = compute_legal_moves(me, opp);
  uint64_t opp_moves = compute_legal_moves(opp, me);
  if (my_moves == 0 && opp_moves == 0) {
    int diff = popcnt(me) - popcnt(opp);
    if (diff > 0) return kExactWinBase + diff * 1000;
    if (diff < 0) return -kExactWinBase + diff * 1000;
    return 0;
  }

  int my_mob = popcnt(my_moves);
  int opp_mob = popcnt(opp_moves);

  // Positional table + dynamic corner-adjacent adjustments
  int32_t pos_score = 0;
  uint64_t tmp = me;
  while (tmp) {
    int sq = ctz(tmp);
    pos_score += kPosWeights[sq];
    tmp &= tmp - 1;
  }
  tmp = opp;
  while (tmp) {
    int sq = ctz(tmp);
    pos_score -= kPosWeights[sq];
    tmp &= tmp - 1;
  }

  // If a corner is occupied, remove static X/C penalties for its owner
  struct CornerAdj { int corner; int adj[3]; };
  static constexpr CornerAdj kAdj[4] = {
      {0, {1, 8, 9}},
      {7, {6, 15, 14}},
      {56, {57, 48, 49}},
      {63, {62, 55, 54}},
  };
  for (const auto& c : kAdj) {
    uint64_t cbit = 1ULL << c.corner;
    if (occ & cbit) {
      for (int sq : c.adj) {
        uint64_t abit = 1ULL << sq;
        if (me & abit) pos_score += 35;
        else if (opp & abit) pos_score -= 35;
      }
    }
  }

  int corner_diff = popcnt(me & kCornersMask) - popcnt(opp & kCornersMask);
  int stable_diff = popcnt(edge_stable_from_corners(me)) - popcnt(edge_stable_from_corners(opp));
  int front_diff = popcnt(frontier_discs(opp, empty)) - popcnt(frontier_discs(me, empty));
  int disc_diff = popcnt(me) - popcnt(opp);

  // Phase weights
  int mob_w = (total_discs < 44) ? 28 : 16;
  int front_w = (total_discs < 44) ? 14 : 6;
  int disc_w = (total_discs < 30) ? -4 : (total_discs < 50 ? 2 : 18);
  int parity = (empty_cnt & 1) ? 18 : -18;

  return corner_diff * 450 +
         stable_diff * 55 +
         (my_mob - opp_mob) * mob_w +
         front_diff * front_w +
         pos_score * 3 +
         disc_diff * disc_w +
         (total_discs >= 40 ? parity : 0);
}

// Zobrist hashing & Transposition Table
struct Zobrist {
  uint64_t me[64]{};
  uint64_t opp[64]{};
  Zobrist() {
    uint64_t s = 0x9E3779B97F4A7C15ULL;
    auto next64 = [&]() {
      s += 0x9E3779B97F4A7C15ULL;
      uint64_t z = s;
      z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ULL;
      z = (z ^ (z >> 27)) * 0x94D049BB133111EBULL;
      return z ^ (z >> 31);
    };
    for (int i = 0; i < 64; ++i) {
      me[i] = next64();
      opp[i] = next64();
    }
  }
  uint64_t hash(uint64_t m, uint64_t o) const {
    uint64_t h = 0;
    while (m) { h ^= me[ctz(m)]; m &= m - 1; }
    while (o) { h ^= opp[ctz(o)]; o &= o - 1; }
    return h;
  }
};

const Zobrist kZobrist;

enum class Bound : uint8_t { kEmpty = 0, kExact = 1, kLower = 2, kUpper = 3 };

struct TTEntry {
  uint64_t key = 0;
  int32_t value = 0;
  int8_t depth = -1;
  int8_t best_move = -1;
  Bound bound = Bound::kEmpty;
};

constexpr size_t kTTSize = 1 << 19; // 524,288 entries (~8 MB)
std::vector<TTEntry> g_tt(kTTSize);

struct SearchCtx {
  std::chrono::steady_clock::time_point deadline;
  bool use_deadline = false;
  bool timed_out = false;
  int64_t nodes = 0;
  int exact_empties = 0;

  void check_time() {
    if (use_deadline && (nodes & 2047) == 0) {
      if (std::chrono::steady_clock::now() >= deadline) {
        timed_out = true;
      }
    }
  }
};

int order_moves(uint64_t moves_mask, uint64_t me, uint64_t opp, int tt_move, int* out_moves) {
  int n = 0;
  int scores[64];
  uint64_t tmp = moves_mask;
  while (tmp) {
    int sq = ctz(tmp);
    tmp &= tmp - 1;
    out_moves[n] = sq;
    if (sq == tt_move) {
      scores[n] = 100000;
    } else if (kCornersMask & (1ULL << sq)) {
      scores[n] = 50000;
    } else {
      scores[n] = kPosWeights[sq] * 10 - popcnt(compute_flips(me, opp, sq));
    }
    ++n;
  }
  for (int i = 1; i < n; ++i) {
    int m = out_moves[i];
    int sc = scores[i];
    int j = i - 1;
    while (j >= 0 && scores[j] < sc) {
      out_moves[j + 1] = out_moves[j];
      scores[j + 1] = scores[j];
      --j;
    }
    out_moves[j + 1] = m;
    scores[j + 1] = sc;
  }
  return n;
}

// Exact endgame solver returning disc difference (me - opp)
int32_t solve_exact(uint64_t me, uint64_t opp, int32_t alpha, int32_t beta, SearchCtx& ctx) {
  ++ctx.nodes;
  ctx.check_time();
  if (ctx.timed_out) return 0;

  uint64_t moves = compute_legal_moves(me, opp);
  if (moves == 0) {
    uint64_t opp_moves = compute_legal_moves(opp, me);
    if (opp_moves == 0) {
      return popcnt(me) - popcnt(opp);
    }
    return -solve_exact(opp, me, -beta, -alpha, ctx);
  }

  int ordered[36];
  int n = order_moves(moves, me, opp, -1, ordered);
  int32_t best = -65;
  for (int i = 0; i < n; ++i) {
    int sq = ordered[i];
    uint64_t flips = compute_flips(me, opp, sq);
    uint64_t nme = me | (1ULL << sq) | flips;
    uint64_t nopp = opp ^ flips;
    int32_t val = -solve_exact(nopp, nme, -beta, -alpha, ctx);
    if (ctx.timed_out) return 0;
    if (val > best) best = val;
    if (val > alpha) alpha = val;
    if (alpha >= beta) break;
  }
  return best;
}

int32_t negamax(uint64_t me, uint64_t opp, int depth, int32_t alpha, int32_t beta, SearchCtx& ctx) {
  ++ctx.nodes;
  ctx.check_time();
  if (ctx.timed_out) return 0;

  int empties = 64 - popcnt(me | opp);
  if (empties <= ctx.exact_empties) {
    int32_t diff = solve_exact(me, opp, -65, 65, ctx);
    if (ctx.timed_out) return 0;
    if (diff > 0) return kExactWinBase + diff * 1000;
    if (diff < 0) return -kExactWinBase + diff * 1000;
    return 0;
  }

  if (depth <= 0) {
    return evaluate_position(me, opp);
  }

  uint64_t key = kZobrist.hash(me, opp);
  TTEntry& entry = g_tt[key & (kTTSize - 1)];
  int tt_move = -1;
  int32_t orig_alpha = alpha;
  if (entry.key == key && entry.bound != Bound::kEmpty) {
    tt_move = entry.best_move;
    if (entry.depth >= depth) {
      if (entry.bound == Bound::kExact) return entry.value;
      if (entry.bound == Bound::kLower) alpha = std::max(alpha, entry.value);
      else if (entry.bound == Bound::kUpper) beta = std::min(beta, entry.value);
      if (alpha >= beta) return entry.value;
    }
  }

  uint64_t moves = compute_legal_moves(me, opp);
  if (moves == 0) {
    uint64_t opp_moves = compute_legal_moves(opp, me);
    if (opp_moves == 0) {
      int diff = popcnt(me) - popcnt(opp);
      if (diff > 0) return kExactWinBase + diff * 1000;
      if (diff < 0) return -kExactWinBase + diff * 1000;
      return 0;
    }
    return -negamax(opp, me, depth, -beta, -alpha, ctx);
  }

  int ordered[36];
  int n = order_moves(moves, me, opp, tt_move, ordered);
  int32_t best = -kInf;
  int best_sq = ordered[0];

  for (int i = 0; i < n; ++i) {
    int sq = ordered[i];
    uint64_t flips = compute_flips(me, opp, sq);
    uint64_t nme = me | (1ULL << sq) | flips;
    uint64_t nopp = opp ^ flips;
    int32_t val = -negamax(nopp, nme, depth - 1, -beta, -alpha, ctx);
    if (ctx.timed_out) return 0;
    if (val > best) {
      best = val;
      best_sq = sq;
    }
    if (val > alpha) alpha = val;
    if (alpha >= beta) break;
  }

  entry.key = key;
  entry.value = best;
  entry.depth = static_cast<int8_t>(std::min(depth, 127));
  entry.best_move = static_cast<int8_t>(best_sq);
  if (best <= orig_alpha) entry.bound = Bound::kUpper;
  else if (best >= beta) entry.bound = Bound::kLower;
  else entry.bound = Bound::kExact;

  return best;
}

uint64_t splitmix64(uint64_t& x) {
  x += 0x9E3779B97F4A7C15ULL;
  uint64_t z = x;
  z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ULL;
  z = (z ^ (z >> 27)) * 0x94D049BB133111EBULL;
  return z ^ (z >> 31);
}

} // namespace

extern "C" {

OE_EXPORT uint64_t oe_legal_moves(uint64_t me, uint64_t opp) {
  return compute_legal_moves(me, opp);
}

OE_EXPORT uint64_t oe_apply_move(uint64_t me,
                                 uint64_t opp,
                                 int32_t move,
                                 uint64_t* out_me,
                                 uint64_t* out_opp) {
  uint64_t flips = compute_flips(me, opp, move);
  if (flips == 0) return 0ULL;
  if (out_me) *out_me = me | (1ULL << move) | flips;
  if (out_opp) *out_opp = opp ^ flips;
  return flips;
}

OE_EXPORT int32_t oe_evaluate_heuristic(uint64_t black, uint64_t white, int32_t turn) {
  return turn == 0 ? evaluate_position(black, white) : evaluate_position(white, black);
}

OE_EXPORT OeSearchResult oe_search(uint64_t black,
                                   uint64_t white,
                                   int32_t turn,
                                   int32_t level,
                                   int32_t max_time_ms) {
  OeSearchResult res{};
  res.best_move = -1;

  uint64_t me = (turn == 0) ? black : white;
  uint64_t opp = (turn == 0) ? white : black;
  uint64_t moves = compute_legal_moves(me, opp);
  if (moves == 0) {
    res.score_cp = evaluate_position(me, opp);
    return res;
  }

  int ordered[36];
  int n = order_moves(moves, me, opp, -1, ordered);

  // Level 1: Random legal move
  if (level <= 1) {
    uint64_t rng = black ^ (white * 0x9E3779B97F4A7C15ULL) ^ static_cast<uint64_t>(max_time_ms + 17);
    int idx = static_cast<int>(splitmix64(rng) % static_cast<uint64_t>(n));
    res.best_move = ordered[idx];
    res.score_cp = evaluate_position(me, opp);
    res.depth_reached = 1;
    res.nodes_searched = 1;
    return res;
  }

  // Level 2: Greedy disc-flipper
  if (level == 2) {
    int best_sq = ordered[0];
    int best_flips = -1;
    uint64_t tmp = moves;
    while (tmp) {
      int sq = ctz(tmp);
      tmp &= tmp - 1;
      int fl = popcnt(compute_flips(me, opp, sq));
      if (fl > best_flips) {
        best_flips = fl;
        best_sq = sq;
      }
    }
    res.best_move = best_sq;
    res.score_cp = best_flips * 20;
    res.depth_reached = 1;
    res.nodes_searched = n;
    return res;
  }

  int max_depth = 1;
  int exact_thr = 0;
  switch (level) {
    case 3: max_depth = 1; exact_thr = 0; break;
    case 4: max_depth = 2; exact_thr = 0; break;
    case 5: max_depth = 4; exact_thr = 6; break;
    case 6: max_depth = 6; exact_thr = 8; break;
    case 7: max_depth = 8; exact_thr = 12; break;
    default: max_depth = 10; exact_thr = 14; break;
  }

  SearchCtx ctx;
  ctx.exact_empties = exact_thr;
  if (max_time_ms > 0) {
    ctx.use_deadline = true;
    ctx.deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(max_time_ms);
  }

  int empties = 64 - popcnt(me | opp);
  if (empties <= exact_thr) {
    int best_sq = ordered[0];
    int32_t best_diff = -65;
    int32_t alpha = -65;
    for (int i = 0; i < n; ++i) {
      int sq = ordered[i];
      uint64_t flips = compute_flips(me, opp, sq);
      int32_t diff = -solve_exact(opp ^ flips, me | (1ULL << sq) | flips, -65, -alpha, ctx);
      if (ctx.timed_out) break;
      if (diff > best_diff) {
        best_diff = diff;
        best_sq = sq;
      }
      if (diff > alpha) alpha = diff;
    }
    if (!ctx.timed_out) {
      res.best_move = best_sq;
      res.exact_diff = best_diff;
      res.is_exact = 1;
      res.score_cp = (best_diff > 0 ? kExactWinBase : (best_diff < 0 ? -kExactWinBase : 0)) + best_diff * 1000;
      res.depth_reached = empties;
      res.nodes_searched = ctx.nodes;
      return res;
    }
  }

  int final_best_sq = ordered[0];
  int32_t final_best_score = 0;
  int completed_depth = 0;

  for (int d = 1; d <= max_depth; ++d) {
    int cur_best_sq = ordered[0];
    int32_t cur_best = -kInf;
    int32_t alpha = -kInf;
    int32_t beta = kInf;

    uint64_t key = kZobrist.hash(me, opp);
    int tt_move = g_tt[key & (kTTSize - 1)].key == key ? g_tt[key & (kTTSize - 1)].best_move : -1;
    order_moves(moves, me, opp, tt_move, ordered);

    for (int i = 0; i < n; ++i) {
      int sq = ordered[i];
      uint64_t flips = compute_flips(me, opp, sq);
      int32_t val = -negamax(opp ^ flips, me | (1ULL << sq) | flips, d - 1, -beta, -alpha, ctx);
      if (ctx.timed_out) break;
      if (val > cur_best) {
        cur_best = val;
        cur_best_sq = sq;
      }
      if (val > alpha) alpha = val;
    }
    if (ctx.timed_out) break;
    final_best_sq = cur_best_sq;
    final_best_score = cur_best;
    completed_depth = d;
    if (std::abs(final_best_score) >= kExactWinBase - 100000) break;
  }

  res.best_move = final_best_sq;
  res.score_cp = final_best_score;
  res.depth_reached = std::max(1, completed_depth);
  res.nodes_searched = ctx.nodes;
  if (std::abs(final_best_score) >= kExactWinBase) {
    res.is_exact = 1;
    if (final_best_score > 0) res.exact_diff = (final_best_score - kExactWinBase) / 1000;
    else if (final_best_score < 0) res.exact_diff = (final_best_score + kExactWinBase) / 1000;
  }
  return res;
}

OE_EXPORT int32_t oe_analyze_moves(uint64_t black,
                                   uint64_t white,
                                   int32_t turn,
                                   int32_t depth,
                                   int32_t* out_scores_64) {
  if (!out_scores_64) return 0;
  for (int i = 0; i < 64; ++i) out_scores_64[i] = INT32_MIN;

  uint64_t me = (turn == 0) ? black : white;
  uint64_t opp = (turn == 0) ? white : black;
  uint64_t moves = compute_legal_moves(me, opp);
  if (moves == 0) return 0;

  SearchCtx ctx;
  ctx.exact_empties = 10;
  int d = std::max(1, std::min(depth, 8));
  int count = 0;

  uint64_t tmp = moves;
  while (tmp) {
    int sq = ctz(tmp);
    tmp &= tmp - 1;
    uint64_t flips = compute_flips(me, opp, sq);
    out_scores_64[sq] = -negamax(opp ^ flips, me | (1ULL << sq) | flips, d - 1, -kInf, kInf, ctx);
    ++count;
  }
  return count;
}

OE_EXPORT int32_t oe_generate_xot(uint64_t seed,
                                  int32_t plies,
                                  uint64_t* out_black,
                                  uint64_t* out_white,
                                  int32_t* out_turn,
                                  int32_t* out_moves,
                                  int32_t* out_len) {
  int target_plies = std::clamp(plies, 4, 12);
  uint64_t rng = seed ? seed : 0x123456789ABCDEF0ULL;

  for (int attempt = 0; attempt < 40; ++attempt) {
    uint64_t black = (1ULL << 28) | (1ULL << 35);
    uint64_t white = (1ULL << 27) | (1ULL << 36);
    int turn = 0;
    int recorded[16]{};
    int len = 0;
    bool ok = true;

    for (int p = 0; p < target_plies; ++p) {
      uint64_t me = (turn == 0) ? black : white;
      uint64_t opp = (turn == 0) ? white : black;
      uint64_t moves = compute_legal_moves(me, opp);
      if (moves == 0) {
        ok = false;
        break;
      }
      int list[36];
      int n = 0;
      uint64_t tmp = moves;
      while (tmp) {
        int sq = ctz(tmp);
        tmp &= tmp - 1;
        // Avoid instant corner giveaways in first plies if possible
        if (!(kXSquaresMask & (1ULL << sq))) list[n++] = sq;
      }
      if (n == 0) {
        tmp = moves;
        while (tmp) { list[n++] = ctz(tmp); tmp &= tmp - 1; }
      }
      int sq = list[splitmix64(rng) % static_cast<uint64_t>(n)];
      uint64_t flips = compute_flips(me, opp, sq);
      me |= (1ULL << sq) | flips;
      opp ^= flips;
      if (turn == 0) { black = me; white = opp; }
      else { white = me; black = opp; }
      recorded[len++] = sq;
      turn ^= 1;
    }

    if (!ok) continue;
    int32_t eval = oe_evaluate_heuristic(black, white, turn);
    if (std::abs(eval) <= 450 || attempt == 39) {
      if (out_black) *out_black = black;
      if (out_white) *out_white = white;
      if (out_turn) *out_turn = turn;
      if (out_len) *out_len = len;
      if (out_moves) {
        for (int i = 0; i < len; ++i) out_moves[i] = recorded[i];
      }
      return 1;
    }
  }
  return 0;
}

OE_EXPORT void oe_clear_tt(void) {
  std::fill(g_tt.begin(), g_tt.end(), TTEntry{});
}

} // extern "C"
