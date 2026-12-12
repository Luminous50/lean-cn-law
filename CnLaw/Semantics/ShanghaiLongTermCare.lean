import CnLaw.Kernel.Interpretation

/-!
上海市长期护理保险试点办法（沪府办规〔2025〕19号）第3、6、7、26条。
https://www.shanghai.gov.cn/202602bgtwj/20260122/83a46aaeed2448e4a54666ceb3d663df.html
One Shanghai quarter. The employer base and deduplicated resident insurance
roster are confirmed for that quarter. No individual contribution is computed.
-/
namespace CnLaw.Semantics.ShanghaiLongTermCare

/-- Completed ages of Shanghai resident basic medical insurance participants. -/
def headcount (ages : List Nat) : Nat :=
  (ages.filter (fun age => 60 ≤ age)).length

theorem age_boundary (a : Nat) (xs : List Nat) :
    headcount (a :: xs) = headcount xs + (if 60 ≤ a then 1 else 0) := by
  by_cases h : 60 ≤ a <;> simp [headcount, h]

/-- External evidence for this quarter. Only approved certifies both the
slightly lower per-capita level and municipal government approval of the
standard drawn up by the competent departments. No numeric discount is inferred. -/
inductive Standard where
  | unconfirmed
  | approved (fenPerPerson : Nat)
  deriving DecidableEq, Repr

structure Accounts where
  /-- Employee medical pool transfer in units of 1/200 fen. -/
  employeeUnits : Nat
  /-- Resident medical pool transfer in fen. Missing approval leaves it unresolved. -/
  residentFen : Option Nat
  deriving DecidableEq, Repr

def quarterly (year quarter employerBaseFen : Nat) (ages : List Nat)
    (standard : Standard) : Option Accounts :=
  if 2026 ≤ year ∧ year ≤ 2027 ∧ 1 ≤ quarter ∧ quarter ≤ 4 then
    some ⟨employerBaseFen, match standard with
      | .unconfirmed => none
      | .approved rate => some (headcount ages * rate)⟩
  else none

theorem outside_window_iff (y q b : Nat) (xs : List Nat) (s : Standard) :
    quarterly y q b xs s = none ↔ y < 2026 ∨ 2027 < y ∨ q = 0 ∨ 4 < q := by
  unfold quarterly
  split <;> simp <;> omega

theorem approved_accounts (y q b r : Nat) (xs : List Nat)
    (hy : 2026 ≤ y ∧ y ≤ 2027) (hq : 1 ≤ q ∧ q ≤ 4) :
    quarterly y q b xs (.approved r) = some ⟨b, some (headcount xs * r)⟩ := by
  simp [quarterly, hy, hq]

theorem unconfirmed_accounts (y q b : Nat) (xs : List Nat)
    (hy : 2026 ≤ y ∧ y ≤ 2027) (hq : 1 ≤ q ∧ q ≤ 4) :
    quarterly y q b xs .unconfirmed = some ⟨b, none⟩ := by
  simp [quarterly, hy, hq]

theorem employee_independent (y q b : Nat) (xs zs : List Nat) (s t : Standard) :
    (quarterly y q b xs s).map Accounts.employeeUnits =
    (quarterly y q b zs t).map Accounts.employeeUnits := by
  unfold quarterly
  split <;> rfl

theorem resident_independent (y q b c : Nat) (xs : List Nat) (s : Standard) :
    (quarterly y q b xs s).map Accounts.residentFen =
    (quarterly y q c xs s).map Accounts.residentFen := by
  unfold quarterly
  split <;> rfl

theorem zero_boundaries (y q b r : Nat) (xs : List Nat)
    (hy : 2026 ≤ y ∧ y ≤ 2027) (hq : 1 ≤ q ∧ q ≤ 4) :
    ((quarterly y q b xs (.approved r)).map Accounts.employeeUnits = some 0 ↔ b = 0) ∧
    ((quarterly y q b xs (.approved r)).bind Accounts.residentFen = some 0 ↔
      headcount xs = 0 ∨ r = 0) := by
  simp [approved_accounts y q b r xs hy hq, Nat.mul_eq_zero]

/-- Rerating the sum of the base and a positive resident transfer at 0.5%
understates the two transfers, compared in units of 1/200 fen. -/
theorem pooled_recalculation (y q b r amount : Nat) (xs : List Nat) (a : Accounts)
    (ok : quarterly y q b xs (.approved r) = some a)
    (posted : a.residentFen = some amount) (positive : 0 < amount) :
    b + amount < a.employeeUnits + 200 * amount := by
  unfold quarterly at ok
  split at ok
  · cases Option.some.inj ok
    change b + amount < b + 200 * amount
    omega
  · contradiction

/-- Article 7, evaluated for one subaccount separately from routine funding. -/
def subsidyReady (shortfall needed cityApproval : Bool) : Bool :=
  shortfall && needed && cityApproval

theorem subsidy_iff (a b c : Bool) :
    subsidyReady a b c = true ↔ a = true ∧ b = true ∧ c = true := by
  simp [subsidyReady, and_assoc]

def illustration := quarterly 2026 1 600000000 (List.replicate 100 60) (.approved 8000)

theorem example_accounts :
    illustration = some ⟨3000000 * 200, some 800000⟩ := by decide

end CnLaw.Semantics.ShanghaiLongTermCare
