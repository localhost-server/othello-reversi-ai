#include "othello_engine.h"

#include <cassert>
#include <climits>
#include <cstdio>

static inline uint64_t bit(int r, int c) { return 1ULL << (r * 8 + c); }

int main() {
  // Initial Othello board: D4(27)=W, E4(28)=B, D5(35)=B, E5(36)=W
  uint64_t black = bit(3, 4) | bit(4, 3);
  uint64_t white = bit(3, 3) | bit(4, 4);

  uint64_t legal = oe_legal_moves(black, white);
  // Black opening moves: D3(19), C4(26), F5(37), E6(44)
  uint64_t expected = bit(2, 3) | bit(3, 2) | bit(4, 5) | bit(5, 4);
  assert(legal == expected);

  uint64_t nme = 0, nopp = 0;
  uint64_t flips = oe_apply_move(black, white, 19, &nme, &nopp); // D3
  assert(flips == bit(3, 3));
  assert(__builtin_popcountll(nme) == 4);
  assert(__builtin_popcountll(nopp) == 1);

  // Level 8 search from start position
  OeSearchResult r = oe_search(black, white, 0, 8, 200);
  assert(r.best_move >= 0 && ((expected >> r.best_move) & 1ULL));
  assert(r.nodes_searched > 0);

  // Analyze moves returns 4 legal scores
  int32_t scores[64];
  int cnt = oe_analyze_moves(black, white, 0, 4, scores);
  assert(cnt == 4);
  assert(scores[19] != INT32_MIN);
  assert(scores[0] == INT32_MIN);

  // Exact endgame solve test: 1 empty square left at H8 (63), Black flips row 7
  uint64_t b_end = (~0ULL) ^ bit(7, 7) ^ bit(7, 6);
  uint64_t w_end = bit(7, 6);
  OeSearchResult ex = oe_search(b_end, w_end, 0, 8, 200);
  assert(ex.best_move == 63);
  assert(ex.is_exact == 1);
  assert(ex.exact_diff == 64);

  // XOT opening generator
  uint64_t xb = 0, xw = 0;
  int32_t xturn = 0, xmoves[16]{}, xlen = 0;
  int ok = oe_generate_xot(42, 8, &xb, &xw, &xturn, xmoves, &xlen);
  assert(ok == 1 && xlen == 8);
  assert(__builtin_popcountll(xb | xw) == 12);

  std::printf("All othello_engine tests passed (nodes=%lld, depth=%d)\n",
              static_cast<long long>(r.nodes_searched), r.depth_reached);
  return 0;
}
