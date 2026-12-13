import Std

namespace CnLaw.Semantics.VatOwnAgriculturalProducts

/- VAT Act art. 24(1)(1), first limb only; Implementing Regulation art. 26.
   https://fgk.chinatax.gov.cn/zcfgk/c100009/c5237365/content.html
   https://fgk.chinatax.gov.cn/zcfgk/c100010/c5246349/content.html
   MOF/STA Announcement 2026 No. 10, II(1)1 and II(2)1(4), first sentence:
   https://fgk.chinatax.gov.cn/zcfgk/c102416/c5247434/content.html
   Product classification under 2026 No. 9, Annex 1, agricultural products:
   https://shanghai.chinatax.gov.cn/zcfw/zcfgk/zzs/202602/t479282.html
   Item-level evidence only. No determination of other relief, accounting,
   waiver, tax due, agricultural services or purchasing-side credits. -/

inductive Activity | planting | harvesting | raising | catching
  deriving DecidableEq, Repr

/-- One externally classified provenance. Direct means the seller itself
    performed the activity for this lot, not merely that it is a farmer.
    Purchases are ordinary cases after special attribution has been ruled out.
    Do not classify ordinary purchases of supplies as purchased produce.
    For a cooperative verify legal establishment and registration of the seller,
    producer membership in that same cooperative and production of this lot.
    Leave mixed, disputed and other special arrangements unresolved. -/
inductive Origin
  | direct (activity : Activity) (ownOutput : Option Bool)
  | purchasedForResale
  | producedOrProcessedFromPurchasedProduce
  | cooperative (lawfullyEstablishedAndRegistered producerIsMember producedByMember : Option Bool)
  | unresolved
  deriving DecidableEq, Repr

structure Sale where
  year : Nat
  /-- Applicable versions and one verified domestic sale by an identified
      unit or individual, with evidence linked to the same seller and lot. -/
  verifiedScope : Option Bool
  /-- Sold product itself, not merely an input or a generic 9% rate. -/
  primaryUnderAnnex : Option Bool
  origin : Origin

inductive Finding
  | directOutput (activity : Activity)
  | cooperativeOutput
  | outsidePrimaryProducts
  | resaleExcluded
  | purchasedInputExcluded
  deriving DecidableEq, Repr

def InScope (s : Sale) : Prop :=
  2026 ≤ s.year ∧ s.verifiedScope = some true

instance (s : Sale) : Decidable (InScope s) := by unfold InScope; infer_instance

/-- Non-matches concern this item only; none leaves the case for review.
    The cooperative rule does not inherit the open-ended direct-sale window. -/
def assess (s : Sale) : Option Finding :=
  if InScope s then
    match s.primaryUnderAnnex with
    | none => none
    | some false => some .outsidePrimaryProducts
    | some true =>
      match s.origin with
      | .direct a (some true) => some (.directOutput a)
      | .purchasedForResale => some .resaleExcluded
      | .producedOrProcessedFromPurchasedProduce => some .purchasedInputExcluded
      | .cooperative (some true) (some true) (some true) =>
        if s.year ≤ 2027 then some .cooperativeOutput else none
      | _ => none
  else none

theorem outside (s : Sale) (h : ¬ InScope s) : assess s = none := by
  simp [assess, h]

theorem unknown_product (s : Sale) (h : s.primaryUnderAnnex = none) : assess s = none := by
  simp [assess, h]

theorem nonprimary_iff (s : Sale) :
    assess s = some .outsidePrimaryProducts ↔ InScope s ∧ s.primaryUnderAnnex = some false := by
  unfold assess
  split <;> simp_all
  split <;> simp_all
  split <;> simp_all

theorem direct_iff (s : Sale) (a : Activity) :
    assess s = some (.directOutput a) ↔ InScope s ∧ s.primaryUnderAnnex = some true ∧
      s.origin = .direct a (some true) := by
  unfold assess
  split <;> simp_all
  split <;> simp_all
  split <;> simp_all
  all_goals split <;> simp_all

theorem cooperative_iff (s : Sale) :
    assess s = some .cooperativeOutput ↔ InScope s ∧ s.primaryUnderAnnex = some true ∧
      s.origin = .cooperative (some true) (some true) (some true) ∧ s.year ≤ 2027 := by
  unfold assess
  split <;> simp_all
  split <;> simp_all
  split <;> simp_all

theorem resale_iff (s : Sale) :
    assess s = some .resaleExcluded ↔ InScope s ∧ s.primaryUnderAnnex = some true ∧
      s.origin = .purchasedForResale := by
  unfold assess
  split <;> simp_all
  split <;> simp_all
  split <;> simp_all

theorem purchased_input_iff (s : Sale) :
    assess s = some .purchasedInputExcluded ↔ InScope s ∧ s.primaryUnderAnnex = some true ∧
      s.origin = .producedOrProcessedFromPurchasedProduce := by
  unfold assess
  split <;> simp_all
  split <;> simp_all
  split <;> simp_all

theorem unresolved_origin (s : Sale) (hp : s.primaryUnderAnnex = some true)
    (ho : s.origin = .unresolved) : assess s = none := by
  simp [assess, hp, ho]

theorem incomplete_direct (s : Sale) (a : Activity) (v : Option Bool)
    (hp : s.primaryUnderAnnex = some true) (ho : s.origin = .direct a v)
    (hv : v ≠ some true) : assess s = none := by
  rcases v with _ | (_ | _) <;> simp_all [assess]

theorem cooperative_refusal (s : Sale) (r m p : Option Bool)
    (hp : s.primaryUnderAnnex = some true) (ho : s.origin = .cooperative r m p) :
    assess s = none ↔ ¬ InScope s ∨ 2027 < s.year ∨
      r ≠ some true ∨ m ≠ some true ∨ p ≠ some true := by
  unfold assess
  rw [hp, ho]
  split <;> simp_all
  split <;> simp_all
  grind

private def sale (o : Origin) : Sale := ⟨2026, some true, some true, o⟩
private def coop : Sale := sale (.cooperative (some true) (some true) (some true))
private def crop : Sale := sale (.direct .planting (some true))

example : assess crop = some (.directOutput .planting) := by decide
example : assess {crop with year := 2025} = none := by decide
example : assess {crop with year := 2028} = some (.directOutput .planting) := by decide
example : assess {crop with primaryUnderAnnex := none} = none := by decide
example : assess {crop with primaryUnderAnnex := some false} =
    some .outsidePrimaryProducts := by decide
example : assess {crop with verifiedScope := none} = none := by decide
example : assess (sale (.direct .harvesting none)) = none := by decide
example : assess (sale (.direct .raising (some false))) = none := by decide
example : assess (sale (.direct .catching (some true))) = some (.directOutput .catching) := by decide
example : assess (sale .purchasedForResale) = some .resaleExcluded := by decide
example : assess (sale .producedOrProcessedFromPurchasedProduce) =
    some .purchasedInputExcluded := by decide
example : assess (sale .unresolved) = none := by decide
example : assess coop = some .cooperativeOutput := by decide
example : assess {coop with year := 2027} = some .cooperativeOutput := by decide
example : assess {coop with year := 2028} = none := by decide
example : assess (sale (.cooperative none (some true) (some true))) = none := by decide
example : assess (sale (.cooperative (some true) (some false) (some true))) = none := by decide
example : assess (sale (.cooperative (some true) (some true) none)) = none := by decide

end CnLaw.Semantics.VatOwnAgriculturalProducts
