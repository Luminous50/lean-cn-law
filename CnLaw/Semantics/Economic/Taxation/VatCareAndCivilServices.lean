import Std

/-!
VAT Law arts. 24 para. 1(7), para. 2, 38; Implementing Regulation art. 29;
MOF/STA Announcement 2026 No. 10, II(1)5–6. From 2026-01-01.
https://fgk.chinatax.gov.cn/zcfgk/c100009/c5237365/content.html
https://fgk.chinatax.gov.cn/zcfgk/c100010/c5246349/content.html
https://fgk.chinatax.gov.cn/zcfgk/c102416/c5247434/content.html

One independently routed service and receipt. External verification links
evidence to supplier, transaction, locality, period and applicable version.
Item scope only: not an award, separate-accounting test, waiver or tax bill.
-/
namespace CnLaw.Semantics.VatCareAndCivilServices

inductive Fact
  | yes | no | unknown
  deriving DecidableEq, Repr

inductive Outcome
  | withinItem | outsideItem | unresolved | outOfScope
  deriving DecidableEq, Repr

inductive Provider
  | nursery | kindergarten
  deriving DecidableEq, Repr

/-- For a private institution use the applicable actual tariff under the
specified government regime, not an inferred ceiling from a public tariff. -/
inductive Tariff
  | publicLocalApproval (verified : Fact)
  | privateGovernmentGuidance (actualStandardVerified : Fact)
  | privateGovernmentReferenceRange (actualStandardVerified : Fact)
  | unknown
  deriving DecidableEq, Repr

def Tariff.evidence : Tariff → Fact
  | .publicLocalApproval v | .privateGovernmentGuidance v
  | .privateGovernmentReferenceRange v => v
  | .unknown => .unknown

inductive ChildFee
  | care | careAndEducation
  | specialClass | admissionLinkedSponsorship | otherConfirmedOutside | unknown
  deriving DecidableEq, Repr

def ChildFee.evidence : ChildFee → Fact
  | .care | .careAndEducation => .yes
  | .specialClass | .admissionLinkedSponsorship | .otherConfirmedOutside => .no
  | .unknown => .unknown

structure ChildCase where
  provider : Provider
  lawfullyEstablished : Fact
  /-- Appropriate childcare or preschool qualification, independently verified. -/
  qualified : Fact
  actualCare : Fact
  fee : ChildFee
  tariff : Tariff
  /-- Entire identified fee at or below applicable standard on like terms.
  Do not split excess or infer a permitted amount. -/
  withinStandard : Fact
  deriving DecidableEq, Repr

/-- Named cases only. Transport includes carrying and disinfection in scope,
and storage includes refrigeration. Do not infer coverage from a cemetery label. -/
inductive FuneralService
  | bodyTransport | bodyCosmetics | embalming | bodyStorage | cremation
  | ashesDeposit | mourningFacilityEquipmentRental | graveRentalAndManagement
  deriving DecidableEq, Repr

inductive Supply
  | child (detail : ChildCase)
  | elder (lawfullyEstablished centralizedLodgingForElderly nursingForElderly actualCare : Fact)
  | disability (lawfullyEstablished specializedForDisabled actualCare : Fact)
  | marriageIntroduction (verifiedIntroduction : Fact)
  | weddingOnly
  /-- Local price authority jointly with relevant departments, or government guidance. -/
  | funeral (kind : FuneralService) (jointlySet governmentGuided : Fact)
  | graveSaleOnly
  | outsideModel
  deriving DecidableEq, Repr

private def either : Fact → Fact → Fact
  | .yes, _ | _, .yes => .yes
  | .no, .no => .no
  | _, _ => .unknown

/-- None means the model does not classify this type of supply. -/
def requirements : Supply → Option (List Fact)
  | .child c => some [c.lawfullyEstablished, c.qualified, c.actualCare,
      c.fee.evidence, c.tariff.evidence, c.withinStandard]
  | .elder a l n c => some [a, l, n, c]
  | .disability a s c => some [a, s, c]
  | .marriageIntroduction m => some [m]
  | .weddingOnly => some [.no]
  | .funeral _ j g => some [either j g]
  | .graveSaleOnly | .outsideModel => none

private def classify (xs : List Fact) : Outcome :=
  if .no ∈ xs then .outsideItem else if .unknown ∈ xs then .unresolved else .withinItem

def assess (year : Nat) (version : Fact) (s : Supply) : Outcome :=
  if year < 2026 ∨ version ≠ .yes then .outOfScope
  else match requirements s with
    | none => .outOfScope
    | some xs => classify xs

theorem scope_iff (y : Nat) (v : Fact) (s : Supply) :
    assess y v s = .outOfScope ↔ y < 2026 ∨ v ≠ .yes ∨ requirements s = none := by
  cases h : requirements s <;> simp [assess, h, classify] <;> grind

theorem within_iff (y : Nat) (v : Fact) (s : Supply) :
    assess y v s = .withinItem ↔ 2026 ≤ y ∧ v = .yes ∧
    ∃ xs, requirements s = some xs ∧ ∀ x ∈ xs, x = .yes := by
  have helper (xs : List Fact) :
      classify xs = .withinItem ↔ ∀ x ∈ xs, x = .yes := by
    constructor
    · intro h x hx
      cases x <;> simp [classify, hx] at * <;> grind
    · intro h
      have hn : Fact.no ∉ xs := fun hm => by have := h _ hm; contradiction
      have hu : Fact.unknown ∉ xs := fun hm => by have := h _ hm; contradiction
      simp [classify, hn, hu]
  cases hr : requirements s <;> simp [assess, hr] <;> grind

theorem outside_iff (y : Nat) (v : Fact) (s : Supply) :
    assess y v s = .outsideItem ↔ 2026 ≤ y ∧ v = .yes ∧
    ∃ xs, requirements s = some xs ∧ .no ∈ xs := by
  cases h : requirements s <;> simp [assess, h, classify] <;> grind

theorem unresolved_iff (y : Nat) (v : Fact) (s : Supply) :
    assess y v s = .unresolved ↔ 2026 ≤ y ∧ v = .yes ∧
    ∃ xs, requirements s = some xs ∧ .no ∉ xs ∧ .unknown ∈ xs := by
  cases h : requirements s <;> simp [assess, h, classify] <;> grind

theorem child_iff (y : Nat) (v : Fact) (c : ChildCase) :
    assess y v (.child c) = .withinItem ↔ 2026 ≤ y ∧ v = .yes ∧
      c.lawfullyEstablished = .yes ∧ c.qualified = .yes ∧ c.actualCare = .yes ∧
      (c.fee = .care ∨ c.fee = .careAndEducation) ∧
      c.tariff.evidence = .yes ∧ c.withinStandard = .yes := by
  cases hf : c.fee <;> simp [within_iff, requirements, hf, ChildFee.evidence] <;> grind

theorem elder_iff (y : Nat) (v a l n c : Fact) :
    assess y v (.elder a l n c) = .withinItem ↔ 2026 ≤ y ∧ v = .yes ∧
      a = .yes ∧ l = .yes ∧ n = .yes ∧ c = .yes := by
  simp [within_iff, requirements]

theorem disability_iff (y : Nat) (v a s c : Fact) :
    assess y v (.disability a s c) = .withinItem ↔ 2026 ≤ y ∧ v = .yes ∧
      a = .yes ∧ s = .yes ∧ c = .yes := by
  simp [within_iff, requirements]

theorem marriage_iff (y : Nat) (v m : Fact) :
    assess y v (.marriageIntroduction m) = .withinItem ↔
      2026 ≤ y ∧ v = .yes ∧ m = .yes := by
  simp [within_iff, requirements]

theorem funeral_iff (y : Nat) (v : Fact) (k : FuneralService) (j g : Fact) :
    assess y v (.funeral k j g) = .withinItem ↔
      2026 ≤ y ∧ v = .yes ∧ (j = .yes ∨ g = .yes) := by
  cases j <;> cases g <;> simp [within_iff, requirements, either]

theorem grave_sale_excluded (y : Nat) (v : Fact) :
    assess y v .graveSaleOnly = .outOfScope := by simp [scope_iff, requirements]

private def nursery : ChildCase :=
  ⟨.nursery, .yes, .yes, .yes, .care, .publicLocalApproval .yes, .yes⟩
private def kinder : ChildCase :=
  ⟨.kindergarten, .yes, .yes, .yes, .careAndEducation, .privateGovernmentGuidance .yes, .yes⟩

example : assess 2026 .yes (.child nursery) = .withinItem := by decide
example : assess 2026 .yes (.child { nursery with qualified := .no }) = .outsideItem := by decide
example : assess 2026 .yes (.child { nursery with actualCare := .unknown }) = .unresolved := by decide
example : assess 2026 .yes (.child kinder) = .withinItem := by decide
example : assess 2026 .yes (.child { kinder with fee := .specialClass }) = .outsideItem := by decide
example : assess 2026 .yes (.child { kinder with tariff := .unknown }) = .unresolved := by decide
example : assess 2026 .yes (.child { kinder with tariff := .privateGovernmentReferenceRange .yes }) =
    .withinItem := by decide
example : assess 2026 .yes (.child { nursery with withinStandard := .no }) = .outsideItem := by decide
example : assess 2026 .yes (.child { kinder with fee := .admissionLinkedSponsorship }) =
    .outsideItem := by decide
example : assess 2026 .yes (.elder .yes .yes .yes .yes) = .withinItem := by decide
example : assess 2026 .yes (.elder .yes .no .yes .yes) = .outsideItem := by decide
example : assess 2026 .yes (.elder .yes .yes .unknown .yes) = .unresolved := by decide
example : assess 2026 .yes (.disability .yes .yes .yes) = .withinItem := by decide
example : assess 2026 .yes (.disability .yes .no .yes) = .outsideItem := by decide
example : assess 2026 .yes (.disability .yes .yes .unknown) = .unresolved := by decide
example : assess 2026 .yes (.marriageIntroduction .yes) = .withinItem := by decide
example : assess 2026 .yes .weddingOnly = .outsideItem := by decide
example : assess 2026 .yes (.marriageIntroduction .unknown) = .unresolved := by decide
example : assess 2026 .yes (.funeral .cremation .yes .unknown) = .withinItem := by decide
example : assess 2026 .yes (.funeral .graveRentalAndManagement .no .yes) = .withinItem := by decide
example : assess 2026 .yes (.funeral .bodyStorage .no .no) = .outsideItem := by decide
example : assess 2026 .yes (.funeral .ashesDeposit .unknown .no) = .unresolved := by decide
example : assess 2026 .yes .graveSaleOnly = .outOfScope := by decide
example : assess 2025 .yes (.child kinder) = .outOfScope := by decide
example : assess 2026 .unknown (.marriageIntroduction .yes) = .outOfScope := by decide
example : assess 2026 .yes .outsideModel = .outOfScope := by decide

end CnLaw.Semantics.VatCareAndCivilServices
