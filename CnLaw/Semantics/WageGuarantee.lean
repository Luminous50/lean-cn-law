import Lean

/-!
《工程建设领域农民工工资保证金规定》第 12、13 条（人社部发〔2021〕65号）。
限已核定适用本规定的施工总承包单位。两款分别核验，不推断地方浮动办法。
-/

namespace CnLaw.Semantics.WageGuarantee

/-- 仅计总包存储或提交银行保函后，在对应管理地区承建工程连续无欠薪的完整年数。 -/
inductive RecordAfter where
  | neither
  | deposited (years : Nat)
  | bankGuarantee (years : Nat)
  deriving DecidableEq, Repr

def cleanYears : RecordAfter → Nat
  | .neither => 0
  | .deposited n | .bankGuarantee n => n

inductive Relief where
  | noTrigger
  | reduce
  | reduceOrExempt
  deriving DecidableEq, Repr

/-- 第 12 条第 1 款。两项制度均指按要求落实。免存未获采用时仍须降低比例。 -/
def relief (record : RecordAfter) (newProject realName dedicatedAccount : Bool) : Relief :=
  if newProject && decide (2 ≤ cleanYears record) then
    if decide (3 ≤ cleanYears record) && realName && dedicatedAccount then .reduceOrExempt
    else .reduce
  else .noTrigger

inductive Increase where
  | noTrigger
  | half
  | doubleRate
  deriving DecidableEq, Repr

/-- 第 12 条第 2 款。前项限办理前两年内在管理地区承建工程发生工资拖欠；
后项专指因拖欠农民工工资被纳入严重失信主体名单。两项并见时取较强下限。 -/
def increase (localArrearsInPriorTwoYears listedForMigrantWageArrears : Bool) : Increase :=
  if listedForMigrantWageArrears then .doubleRate
  else if localArrearsInPriorTwoYears then .half
  else .noTrigger

/-- 第 13 条的适用基准由外部提供。两比例预先通分，分母为任意正整数。
零存储另走免存判断，不作为普通调整比例通过。 -/
structure Rates where
  denominator : Nat
  positive : 0 < denominator
  base : Nat
  proposed : Nat

inductive Limit where
  | atMostHalf
  | atLeastOneAndHalf
  | atLeastDouble
  deriving DecidableEq, Repr

def Relief.limit : Relief → Option Limit
  | .noTrigger => none
  | .reduce | .reduceOrExempt => some .atMostHalf

def Increase.limit : Increase → Option Limit
  | .noTrigger => none
  | .half => some .atLeastOneAndHalf
  | .doubleRate => some .atLeastDouble

/-- 仅检验触发的相对幅度。通分后交叉相乘，不舍入半个单位。 -/
def meets (l : Limit) (r : Rates) : Bool :=
  decide (0 < r.base ∧ 0 < r.proposed) && match l with
    | .atMostHalf => decide (2 * r.proposed ≤ r.base)
    | .atLeastOneAndHalf => decide (3 * r.base ≤ 2 * r.proposed)
    | .atLeastDouble => decide (2 * r.base ≤ r.proposed)

theorem relief_none_iff (r : RecordAfter) (n i a : Bool) :
    (relief r n i a).limit = none ↔ n = false ∨ cleanYears r < 2 := by
  cases n <;> simp [relief] <;> (repeat' split) <;> simp_all [Relief.limit] <;> omega

theorem relief_limit_iff (r : RecordAfter) (n i a : Bool) :
    (relief r n i a).limit = some .atMostHalf ↔ n = true ∧ 2 ≤ cleanYears r := by
  unfold relief
  split <;> (try split) <;> simp_all [Relief.limit]

theorem exemption_iff (r : RecordAfter) (n i a : Bool) :
    relief r n i a = .reduceOrExempt ↔
      n = true ∧ 3 ≤ cleanYears r ∧ i = true ∧ a = true := by
  cases n <;> simp [relief] <;> (repeat' split) <;> simp_all [and_assoc] <;> omega

theorem neither_no_relief (n i a : Bool) : relief .neither n i a = .noTrigger := by
  simp [relief, cleanYears]

theorem two_years (i a : Bool) :
    relief (.deposited 2) true i a = .reduce ∧
    relief (.bankGuarantee 2) true i a = .reduce := by
  simp [relief, cleanYears]

theorem three_years (k : Nat) :
    relief (.deposited (k+3)) true true true = .reduceOrExempt ∧
    relief (.bankGuarantee (k+3)) true true true = .reduceOrExempt := by
  simp [relief, cleanYears]

theorem increase_none_iff (p s : Bool) :
    (increase p s).limit = none ↔ p = false ∧ s = false := by
  cases p <;> cases s <;> decide

theorem increase_half_iff (p s : Bool) :
    (increase p s).limit = some .atLeastOneAndHalf ↔ p = true ∧ s = false := by
  cases p <;> cases s <;> decide

theorem increase_double_iff (p s : Bool) :
    (increase p s).limit = some .atLeastDouble ↔ s = true := by
  cases p <;> cases s <;> decide

theorem zero_rejected (l : Limit) (r : Rates) (h : r.base = 0 ∨ r.proposed = 0) :
    meets l r = false := by
  rcases h with h | h <;> simp [meets, h]

theorem reduction_iff (r : Rates) (hb : 0 < r.base) (hp : 0 < r.proposed) :
    meets .atMostHalf r = true ↔ r.proposed + r.proposed ≤ r.base := by
  simp [meets, hb, hp, Nat.two_mul]

theorem half_increase_iff (r : Rates) (hb : 0 < r.base) (hp : 0 < r.proposed) :
    meets .atLeastOneAndHalf r = true ↔ 2 * (r.proposed - r.base) ≥ r.base := by
  simp [meets, hb, hp]
  omega

theorem double_iff (r : Rates) (hb : 0 < r.base) (hp : 0 < r.proposed) :
    meets .atLeastDouble r = true ↔ r.proposed - r.base ≥ r.base := by
  simp [meets, hb, hp]
  omega

theorem doubled_implies_half_increase (r : Rates) (h : meets .atLeastDouble r = true) :
    meets .atLeastOneAndHalf r = true := by
  simp [meets] at *
  omega

/-- 任意正基准通分到两倍分母后，三个临界点均可达，向违规方向移动一单位均失败。 -/
theorem sharp_limits (d b : Nat) (hd : 0 < d) (hb : 0 < b) :
    let rates := fun p => Rates.mk (2*d) (by omega) (2*b) p
    meets .atMostHalf (rates b) = true ∧ meets .atMostHalf (rates (b+1)) = false ∧
    meets .atLeastOneAndHalf (rates (3*b)) = true ∧
    meets .atLeastOneAndHalf (rates (3*b-1)) = false ∧
    meets .atLeastDouble (rates (4*b)) = true ∧
    meets .atLeastDouble (rates (4*b-1)) = false := by
  simp [meets]
  omega

end CnLaw.Semantics.WageGuarantee
