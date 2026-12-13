import Std

/-! 《中华人民共和国增值税法》第二十四条第一款第九项、第三十八条；
《中华人民共和国增值税法实施条例》第三十一条；财政部 税务总局公告
2026年第25号第五、十一条。仅核验单笔首道大门门票收入的项目条件。
https://fgk.chinatax.gov.cn/zcfgk/c100009/c5237365/content.html
https://fgk.chinatax.gov.cn/zcfgk/c100010/c5246349/content.html
https://fgk.chinatax.gov.cn/zcfgk/c102416/c5252024/content.html
-/
namespace CnLaw.Semantics.VatFirstGateAdmission

/-- 纪念馆、博物馆、文化馆、文物保护单位管理机构、美术馆、展览馆、书画院、图书馆。 -/
inductive Institution
  | memorialHall | museum | culturalCenter | protectedRelicSiteAdministration
  | artMuseum | exhibitionHall | calligraphyAndPaintingAcademy | library
  deriving DecidableEq

/-- Actual organizer, not merely a ticket agent, site owner or venue lessor. -/
inductive Organizer
  | listed (institution : Institution)
  | religiousVenue
  | otherOrUnknown
  deriving DecidableEq

inductive Activity | cultural | religious | otherOrUnknown deriving DecidableEq

/-- Entry through the first gate, not the first ticket sold or first paid
activity. An unresolved bundle is not an isolated admission receipt. -/
inductive Charge
  | firstGate | internalSpecialExhibition | internalPerformance | internalTemporaryEvent
  | ancillary | mixedOrUnknown
  deriving DecidableEq

/-- Verified common namespace. Event ID identifies the dated event.
Venue ID identifies the admitted site, not the point of sale. -/
structure Key where
  organizer : Nat
  venue : Nat
  event : Nat
  deriving DecidableEq

structure Case where
  year : Nat
  month : Nat
  unprocessedAtTransition : Option Bool
  currentRulesConfirmed : Option Bool
  host : Organizer
  activity : Activity
  /-- Only events at the organizer's verified venue are modeled.
      This conservative scope is not a statutory ban on off-site events. -/
  atOrganizersVenue : Option Bool
  eventKey : Key
  receiptKey : Key
  /-- Confirmed attributable to this organizer and this isolated receipt. -/
  receiptAttributionConfirmed : Option Bool
  charge : Charge

inductive Ground | institutionCulture | venueCulture | venueReligion deriving DecidableEq

def classify : Organizer → Activity → Option Ground
  | .listed _, .cultural => some .institutionCulture
  | .religiousVenue, .cultural => some .venueCulture
  | .religiousVenue, .religious => some .venueReligion
  | _, _ => none

/-- Item XI: already handled early matters are not reclassified here. -/
def Covered (c : Case) : Prop :=
  2026 ≤ c.year ∧ 1 ≤ c.month ∧ c.month ≤ 12 ∧ c.currentRulesConfirmed = some true ∧
  (2026 < c.year ∨ 9 ≤ c.month ∨ c.unprocessedAtTransition = some true)

instance (c : Case) : Decidable (Covered c) := by unfold Covered; infer_instance

def Matched (c : Case) : Prop :=
  0 < c.eventKey.organizer ∧ 0 < c.eventKey.venue ∧ 0 < c.eventKey.event ∧
  c.eventKey = c.receiptKey ∧ c.atOrganizersVenue = some true ∧
  c.receiptAttributionConfirmed = some true ∧ c.charge = .firstGate

instance (c : Case) : Decidable (Matched c) := by unfold Matched; infer_instance

/-- A ground under this item alone. None is no conclusion. No determination
of separate accounting, waiver, final exemption, rate or tax due. -/
def ground? (c : Case) : Option Ground :=
  if Covered c ∧ Matched c then classify c.host c.activity else none

theorem ground_iff (c : Case) (g : Ground) :
    ground? c = some g ↔ Covered c ∧ Matched c ∧ classify c.host c.activity = some g := by
  by_cases h : Covered c <;> by_cases m : Matched c <;> simp [ground?, h, m]

theorem none_iff (c : Case) :
    ground? c = none ↔ ¬ Covered c ∨ ¬ Matched c ∨ classify c.host c.activity = none := by
  by_cases h : Covered c <;> by_cases m : Matched c <;> simp [ground?, h, m]

theorem institution_iff (c : Case) :
    ground? c = some .institutionCulture ↔ Covered c ∧ Matched c ∧
      (∃ i, c.host = .listed i) ∧ c.activity = .cultural := by
  rw [ground_iff]
  cases c.host <;> cases c.activity <;> simp [classify]

theorem venue_culture_iff (c : Case) :
    ground? c = some .venueCulture ↔ Covered c ∧ Matched c ∧
      c.host = .religiousVenue ∧ c.activity = .cultural := by
  rw [ground_iff]
  cases c.host <;> cases c.activity <;> simp [classify]

theorem venue_religion_iff (c : Case) :
    ground? c = some .venueReligion ↔ Covered c ∧ Matched c ∧
      c.host = .religiousVenue ∧ c.activity = .religious := by
  rw [ground_iff]
  cases c.host <;> cases c.activity <;> simp [classify]

theorem first_gate_required (c : Case) (h : c.charge ≠ .firstGate) : ground? c = none := by
  simp [ground?, Matched, h]

theorem mismatch (c : Case) (h : c.eventKey ≠ c.receiptKey) : ground? c = none := by
  simp [ground?, Matched, h]

theorem site_required (c : Case) (h : c.atOrganizersVenue ≠ some true) : ground? c = none := by
  simp [ground?, Matched, h]

theorem early_transition (c : Case) (hy : c.year = 2026) (hm : 1 ≤ c.month)
    (ha : c.month ≤ 8) (hv : c.currentRulesConfirmed = some true) :
    Covered c ↔ c.unprocessedAtTransition = some true := by
  simp [Covered, hy, hm, hv, show c.month ≤ 12 by omega, show ¬ 9 ≤ c.month by omega]

private def x : Case := ⟨2026, 9, none, some true, .listed .museum, .cultural,
  some true, ⟨1, 2, 3⟩, ⟨1, 2, 3⟩, some true, .firstGate⟩

example : ground? x = some .institutionCulture := by decide
example : ground? {x with host := .religiousVenue} = some .venueCulture := by decide
example : ground? {x with host := .religiousVenue, activity := .religious} =
    some .venueReligion := by decide
example : ground? {x with activity := .religious} = none := by decide
example : ground? {x with host := .otherOrUnknown} = none := by decide
example : ground? {x with month := 8} = none := by decide
example : ground? {x with month := 8, unprocessedAtTransition := some true} =
    some .institutionCulture := by decide
example : ground? {x with charge := .internalSpecialExhibition} = none := by decide
example : ground? {x with charge := .internalPerformance} = none := by decide
example : ground? {x with charge := .internalTemporaryEvent} = none := by decide
example : ground? {x with charge := .ancillary} = none := by decide
example : ground? {x with charge := .mixedOrUnknown} = none := by decide
example : ground? {x with receiptKey.venue := 7} = none := by decide
example : ground? {x with atOrganizersVenue := some false} = none := by decide
example : ground? {x with receiptAttributionConfirmed := none} = none := by decide

end CnLaw.Semantics.VatFirstGateAdmission
