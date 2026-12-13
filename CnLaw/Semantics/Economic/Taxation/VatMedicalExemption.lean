import Std

/-!
VAT Law art. 24(1)(2), 24(2) and 38; Regulation art. 27; Ministry of Finance
and State Taxation Administration Announcement 2026 No. 10, II(1)3.
https://fgk.chinatax.gov.cn/zcfgk/c100009/c5237365/content.html
https://fgk.chinatax.gov.cn/zcfgk/c100010/c5246349/content.html
https://shanghai.chinatax.gov.cn/zcfw/zcfgk/zzs/202602/t479283.html

Single verified ordinary supply from 2026-01-01 under these provisions.
The caller establishes the applicable version, period, service type, identity
and evidence linkage. Exclude ambiguous or mixed supplies. This tests only
the item, not final exemption, accounting, waiver, tax due or other relief.
-/
namespace CnLaw.Semantics.VatMedicalExemption

inductive Fact where
  | yes | no | unknown
  deriving DecidableEq, Repr

/-- Institutional qualification, not merely an individual practitioner's.
    Scope covers qualifying military and armed police institutions too.
    Exclusion is specifically for for-profit cosmetic medical institutions,
    not for every for-profit provider or every cosmetic service. -/
structure Provider where
  lawfullyEstablished : Fact
  institutionalPracticeQualification : Fact
  inMedicalCategory : Fact
  outsideForProfitCosmeticExclusion : Fact
  deriving DecidableEq, Repr

/-- For a single comparable item in RMB fen. The external verification covers
    the applicable place, time, item, unit and pricing basis led by a prefecture-
    level or higher healthcare security department, including government-guided
    or duly negotiated prices where applicable. No guessed benchmark. -/
inductive Price where
  | verified (chargedFen referenceFen : Nat)
  | unresolved
  deriving DecidableEq, Repr

def Price.check : Price → Fact
  | .verified charged limit => if charged ≤ limit then .yes else .no
  | .unresolved => .unknown

inductive PublicService where
  | epidemicPrevention | healthQuarantine
  deriving DecidableEq, Repr

inductive Supply where
  /-- Direct service to a care recipient; listing is in the national medical
      service price item specification, not merely a local billing list. -/
  | patient (toCareRecipient nationallyListed : Fact) (price : Price)
  | publicHealth (kind : PublicService) (providedToPublic : Fact)
  /-- No. 10 II(2)21 is separate (2026–2027), not adjudicated here. -/
  | interInstitutionCommission
  | outsideOrUnclassified
  deriving DecidableEq, Repr

inductive Result where
  | matchesItem | outsideItem | unresolved | outOfScope
  deriving DecidableEq, Repr

def Provider.requirements (p : Provider) : List Fact :=
  [p.lawfullyEstablished, p.institutionalPracticeQualification,
   p.inMedicalCategory, p.outsideForProfitCosmeticExclusion]

private def evaluate (xs : List Fact) : Result :=
  if .no ∈ xs then .outsideItem
  else if .unknown ∈ xs then .unresolved else .matchesItem

private def classify (year : Nat) (p : Provider) (s : Supply) : Result :=
  if year < 2026 then .outOfScope else
    match s with
    | .patient recipient listed price =>
      evaluate (p.requirements ++ [recipient, listed, price.check])
    | .publicHealth _ toPublic => evaluate (p.requirements ++ [toPublic])
    | .interInstitutionCommission | .outsideOrUnclassified => .outOfScope

/-- The version includes the applicable legal period. Linkage covers every
    provider, service and price record used for the same single supply. -/
structure Scope where
  applicableVersion : Fact
  sameTransaction : Fact
  sameSupplier : Fact
  deriving DecidableEq, Repr

/-- Short name for the all-verified pattern in theorem statements and examples.
    It supplies no evidence by itself. -/
def confirmed : Scope := ⟨.yes, .yes, .yes⟩

/-- Public entry point. A known scope mismatch is outside this model, not a
    negative ruling. While a required scope fact is missing, no item can pass. -/
def assess (g : Scope) (year : Nat) (p : Provider) (s : Supply) : Result :=
  if .no ∈ [g.applicableVersion, g.sameTransaction, g.sameSupplier] then .outOfScope
  else if g = confirmed then classify year p s else .unresolved

theorem scope_mismatch (g : Scope) (y : Nat) (p : Provider) (s : Supply)
    (h : Fact.no ∈ [g.applicableVersion, g.sameTransaction, g.sameSupplier]) :
    assess g y p s = .outOfScope := by simp [assess, h]

theorem missing_scope (g : Scope) (y : Nat) (p : Provider) (s : Supply)
    (hn : Fact.no ∉ [g.applicableVersion, g.sameTransaction, g.sameSupplier])
    (hu : Fact.unknown ∈ [g.applicableVersion, g.sameTransaction, g.sameSupplier]) :
    assess g y p s = .unresolved := by
  have h : g ≠ confirmed := by rintro rfl; simp [confirmed] at hu
  simp [assess, hn, h]

theorem confirmed_pass (g : Scope) (y : Nat) (p : Provider) (s : Supply) :
    assess g y p s = .matchesItem ↔
      g.applicableVersion = .yes ∧ g.sameTransaction = .yes ∧ g.sameSupplier = .yes ∧
      assess confirmed y p s = .matchesItem := by
  by_cases h : g = confirmed
  · subst g; simp [confirmed]
  · have hi : ¬ (g.applicableVersion = .yes ∧ g.sameTransaction = .yes ∧ g.sameSupplier = .yes) := by
      rintro ⟨a,b,c⟩
      exact h (by cases g; simp_all [confirmed])
    simp only [assess, h, ↓reduceIte]
    grind

theorem before_effective (y : Nat) (h : y < 2026) (p : Provider) (s : Supply) :
    assess confirmed y p s = .outOfScope := by simp [assess, confirmed, classify, h]

theorem commission_out (y : Nat) (p : Provider) :
    assess confirmed y p .interInstitutionCommission = .outOfScope := by simp [assess, confirmed, classify]

theorem unsupported (y : Nat) (p : Provider) :
    assess confirmed y p .outsideOrUnclassified = .outOfScope := by simp [assess, confirmed, classify]

theorem at_limit (n : Nat) : (Price.verified n n).check = .yes := by simp [Price.check]

theorem above_limit (charged limit : Nat) (h : limit < charged) :
    (Price.verified charged limit).check = .no := by simp [Price.check, Nat.not_le.mpr h]

private theorem evaluate_iff (xs : List Fact) :
    evaluate xs = .matchesItem ↔ ∀ x ∈ xs, x = .yes := by
  constructor
  · intro h x hx
    cases x with
    | yes => rfl
    | no => simp [evaluate, hx] at h
    | unknown => simp [evaluate, hx] at h; grind
  · intro h
    have hn : Fact.no ∉ xs := fun hm => by have := h _ hm; contradiction
    have hu : Fact.unknown ∉ xs := fun hm => by have := h _ hm; contradiction
    simp [evaluate, hn, hu]

def Provider.qualified (p : Provider) : Prop :=
  p.lawfullyEstablished = .yes ∧ p.institutionalPracticeQualification = .yes ∧
    p.inMedicalCategory = .yes ∧ p.outsideForProfitCosmeticExclusion = .yes

theorem patient_iff (y : Nat) (h : 2026 ≤ y) (p : Provider) (r l : Fact) (c : Price) :
    assess confirmed y p (.patient r l c) = .matchesItem ↔
      p.qualified ∧ r = .yes ∧ l = .yes ∧
      ∃ a b, c = .verified a b ∧ a ≤ b := by
  cases c <;> simp [assess, confirmed, classify, Nat.not_lt.mpr h, evaluate_iff, Provider.qualified,
    Provider.requirements, Price.check, and_assoc]

theorem public_iff (y : Nat) (h : 2026 ≤ y) (p : Provider) (k : PublicService) (a : Fact) :
    assess confirmed y p (.publicHealth k a) = .matchesItem ↔ p.qualified ∧ a = .yes := by
  simp [assess, confirmed, classify, Nat.not_lt.mpr h, evaluate_iff, Provider.qualified,
    Provider.requirements, and_assoc]

theorem patient_outside (y : Nat) (h : 2026 ≤ y) (p : Provider) (r l : Fact) (c : Price) :
    assess confirmed y p (.patient r l c) = .outsideItem ↔
      Fact.no ∈ p.requirements ++ [r,l,c.check] := by
  simp only [assess, confirmed, classify, Nat.not_lt.mpr h, ↓reduceIte, evaluate]; grind

theorem public_outside (y : Nat) (h : 2026 ≤ y) (p : Provider) (k : PublicService) (a : Fact) :
    assess confirmed y p (.publicHealth k a) = .outsideItem ↔ Fact.no ∈ p.requirements ++ [a] := by
  simp only [assess, confirmed, classify, Nat.not_lt.mpr h, ↓reduceIte, evaluate]; grind

theorem patient_unresolved (y : Nat) (h : 2026 ≤ y) (p : Provider) (r l : Fact) (c : Price) :
    assess confirmed y p (.patient r l c) = .unresolved ↔
      Fact.no ∉ p.requirements ++ [r,l,c.check] ∧
      Fact.unknown ∈ p.requirements ++ [r,l,c.check] := by
  simp only [assess, confirmed, classify, Nat.not_lt.mpr h, ↓reduceIte, evaluate]; grind

theorem public_unresolved (y : Nat) (h : 2026 ≤ y) (p : Provider) (k : PublicService) (a : Fact) :
    assess confirmed y p (.publicHealth k a) = .unresolved ↔
      Fact.no ∉ p.requirements ++ [a] ∧ Fact.unknown ∈ p.requirements ++ [a] := by
  simp only [assess, confirmed, classify, Nat.not_lt.mpr h, ↓reduceIte, evaluate]; grind

private def clinic : Provider := ⟨.yes,.yes,.yes,.yes⟩
private def visit := Supply.patient .yes .yes (.verified 10000 10000)

example : assess confirmed 2025 clinic visit = .outOfScope := by decide
example : assess confirmed 2026 clinic visit = .matchesItem := by decide
example : assess confirmed 2026 clinic (.patient .yes .yes (.verified 10001 10000)) = .outsideItem := by decide
example : assess confirmed 2026 clinic (.patient .yes .yes (.verified 9999 10000)) = .matchesItem := by decide
example : assess confirmed 2026 clinic (.patient .yes .yes .unresolved) = .unresolved := by decide
example : assess confirmed 2026 clinic (.patient .yes .no .unresolved) = .outsideItem := by decide
example : assess confirmed 2026 clinic (.patient .unknown .yes (.verified 1 1)) = .unresolved := by decide
example : assess confirmed 2026 {clinic with institutionalPracticeQualification := .unknown} visit =
    .unresolved := by decide
example : assess confirmed 2026 {clinic with outsideForProfitCosmeticExclusion := .no} visit =
    .outsideItem := by decide
example : assess confirmed 2026 clinic (.publicHealth .epidemicPrevention .yes) = .matchesItem := by decide
example : assess confirmed 2026 clinic (.publicHealth .healthQuarantine .yes) = .matchesItem := by decide
example : assess confirmed 2026 clinic (.publicHealth .healthQuarantine .unknown) = .unresolved := by decide
example : assess confirmed 2026 clinic (.publicHealth .epidemicPrevention .no) = .outsideItem := by decide
example : assess confirmed 2026 clinic .interInstitutionCommission = .outOfScope := by decide

example : assess ⟨.unknown,.yes,.yes⟩ 2026 clinic visit = .unresolved := by decide
example : assess ⟨.yes,.unknown,.yes⟩ 2026 clinic visit = .unresolved := by decide
example : assess ⟨.yes,.yes,.unknown⟩ 2026 clinic visit = .unresolved := by decide
example : assess ⟨.no,.yes,.yes⟩ 2026 clinic visit = .outOfScope := by decide
example : assess ⟨.yes,.no,.yes⟩ 2026 clinic visit = .outOfScope := by decide
example : assess ⟨.yes,.yes,.no⟩ 2026 clinic visit = .outOfScope := by decide

end CnLaw.Semantics.VatMedicalExemption
