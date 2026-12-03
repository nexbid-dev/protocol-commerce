-- ─── Nexbid Types ─────────────────────────────────────────────────────
-- Mirrors TypeScript types from packages/auction/src/engine.ts
-- Uses rational numbers (Rat) for exact arithmetic in proofs.

namespace Nexbid

/-- A value known to be in the closed interval [0, 1]. -/
structure UnitInterval where
  val : Rat
  ge_zero : 0 ≤ val
  le_one : val ≤ 1

instance : Repr UnitInterval where
  reprPrec u _ := repr u.val

/-- Auction score weights — must be non-negative and sum to 1. -/
structure AuctionWeights where
  bidWeight : Rat
  similarityWeight : Rat
  qualityWeight : Rat
  contextWeight : Rat
  all_nonneg : 0 ≤ bidWeight ∧ 0 ≤ similarityWeight ∧ 0 ≤ qualityWeight ∧ 0 ≤ contextWeight
  sum_eq_one : bidWeight + similarityWeight + qualityWeight + contextWeight = 1

/-- Illustrative weights for the worked examples in `Score.lean`. They are not the weights of
    any production deployment: every theorem in this library is stated for all `AuctionWeights`,
    so it holds whatever weights an operator chooses. -/
def exampleWeights : AuctionWeights where
  bidWeight := 1 / 4
  similarityWeight := 1 / 4
  qualityWeight := 1 / 4
  contextWeight := 1 / 4
  all_nonneg := ⟨by native_decide, by native_decide, by native_decide, by native_decide⟩
  sum_eq_one := by native_decide

end Nexbid
