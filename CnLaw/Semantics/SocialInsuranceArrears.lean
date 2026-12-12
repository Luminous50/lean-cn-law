import CnLaw.Generated.SocialInsuranceLaw

/-!
《中华人民共和国社会保险法》（2018 年修正）第 63 条第 2 款后句、第 3 款。
限定在第 1 款责令期限已过的用人单位。按同一时点、同一笔费款核算，
应缴总额已扣除依法减免和尚未到期的缓缴款，已缴含已实际划拨入账部分。
两项独立核验仅说明条文所列条件，不判断具体程序是否完备。
-/
namespace CnLaw.Semantics.SocialInsuranceArrears

def sources : List Loc :=
  [⟨Generated.SocialInsuranceLaw.sec_63, "2", some 1⟩,
   ⟨Generated.SocialInsuranceLaw.sec_63, "3", some 2⟩]

theorem sources_valid : sources.all Loc.valid = true := by decide

/-- 经核实的应缴总额与已缴额，单位为分。 -/
structure Payment where
  due : Nat
  paid : Nat

/-- 要求担保、签订延期缴费协议的余额条件。余额未知且仍欠费时无法判断。 -/
def securityTest (p : Payment) (balance : Option Nat) : Option Bool :=
  if p.due ≤ p.paid then some false
  else balance.map fun b => decide (b < p.due - p.paid)

/-- 申请法院执行的第 3 款条件。担保是否已有效提供须外部核实。 -/
def courtTest (p : Payment) (secured : Option Bool) : Option Bool :=
  if p.due ≤ p.paid then some false else secured.map Bool.not

theorem security_iff (p : Payment) (b : Nat) :
    securityTest p (some b) = some true ↔ p.paid + b < p.due := by
  simp [securityTest]
  split <;> simp <;> omega

theorem court_iff (p : Payment) (s : Option Bool) :
    courtTest p s = some true ↔ p.paid < p.due ∧ s = some false := by
  cases s with
  | none => simp [courtTest]
  | some v => cases v <;> simp [courtTest, Nat.not_le]

theorem unknown_balance_iff (p : Payment) :
    securityTest p none = none ↔ p.paid < p.due := by
  simp [securityTest, Nat.not_le]

theorem unknown_security_iff (p : Payment) (s : Option Bool) :
    courtTest p s = none ↔ p.paid < p.due ∧ s = none := by
  cases s <;> by_cases h : p.due ≤ p.paid <;> simp [courtTest, h] <;> omega

theorem paid_in_full (p : Payment) (h : p.due ≤ p.paid) (b : Option Nat) (s : Option Bool) :
    securityTest p b = some false ∧ courtTest p s = some false := by
  simp [securityTest, courtTest, h]

theorem secured_blocks_court (p : Payment) :
    courtTest p (some true) = some false := by
  simp [courtTest]

/-- 差一分时两条件可同时成立。余额达到或超过欠费额不等于已缴。 -/
theorem balance_boundary (p : Payment) (h : p.paid < p.due) (extra : Nat) :
    securityTest p (some (p.due - p.paid - 1)) = some true ∧
    securityTest p (some (p.due - p.paid + extra)) = some false ∧
    courtTest p (some false) = some true := by
  rw [security_iff, court_iff]
  simp [securityTest, Nat.not_le.mpr h]
  omega

example :
    securityTest ⟨1000000, 0⟩ (some 999900) = some true ∧
    courtTest ⟨1000000, 0⟩ (some false) = some true ∧
    courtTest ⟨1000000, 0⟩ (some true) = some false := by decide

end CnLaw.Semantics.SocialInsuranceArrears
