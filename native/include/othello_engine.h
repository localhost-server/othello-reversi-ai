#ifndef OTHELLO_ENGINE_H
#define OTHELLO_ENGINE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#if defined(_WIN32)
#define OE_EXPORT __declspec(dllexport)
#else
#define OE_EXPORT __attribute__((visibility("default")))
#endif

typedef struct {
  int32_t best_move;      // 0..63, or -1 if pass / terminal
  int32_t score_cp;       // Centipawn-style eval from side-to-move's perspective
  int32_t exact_diff;     // Exact disc diff (me - opp) when is_exact == 1
  int32_t is_exact;       // 1 if solved to terminal position, 0 otherwise
  int32_t depth_reached;  // Max depth completed
  int64_t nodes_searched; // Nodes visited
} OeSearchResult;

OE_EXPORT uint64_t oe_legal_moves(uint64_t me, uint64_t opp);

OE_EXPORT uint64_t oe_apply_move(uint64_t me,
                                 uint64_t opp,
                                 int32_t move,
                                 uint64_t* out_me,
                                 uint64_t* out_opp);

OE_EXPORT int32_t oe_evaluate_heuristic(uint64_t black,
                                        uint64_t white,
                                        int32_t turn);

OE_EXPORT OeSearchResult oe_search(uint64_t black,
                                   uint64_t white,
                                   int32_t turn,
                                   int32_t level,
                                   int32_t max_time_ms);

// Fills out_scores_64[0..63] with side-to-move score_cp for each legal move
// (INT32_MIN for illegal squares). Returns number of legal moves.
OE_EXPORT int32_t oe_analyze_moves(uint64_t black,
                                   uint64_t white,
                                   int32_t turn,
                                   int32_t depth,
                                   int32_t* out_scores_64);

// Generates a balanced randomized opening (XOT-style) of `plies` moves.
// Returns 1 on success, 0 on failure.
OE_EXPORT int32_t oe_generate_xot(uint64_t seed,
                                  int32_t plies,
                                  uint64_t* out_black,
                                  uint64_t* out_white,
                                  int32_t* out_turn,
                                  int32_t* out_moves,
                                  int32_t* out_len);

OE_EXPORT void oe_clear_tt(void);

#ifdef __cplusplus
}
#endif

#endif // OTHELLO_ENGINE_H
