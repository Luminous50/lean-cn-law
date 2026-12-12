import Std

/-!
《上海市长期护理保险试点办法》（沪府办规〔2025〕19号）第3、8、13、26条。
同一核验日的已查明事实。只判一般条件，不推断登记、评估取得过程或费用支付。
-/

namespace CnLaw.Semantics.ShanghaiLongTermCare

/-- 上海基本医保身份。outside 表示已查明不属于这两类医保。 -/
inductive Scheme where
  | employee | resident | outside
  deriving DecidableEq, Repr

/-- 由经办事实确定。extended 含依法继续适用原结论的情形，expired 已排除顺延。 -/
inductive Assessment where
  | missing | expired | superseded
  | current (grade : Nat)
  | extended (grade : Nat)
  deriving DecidableEq, Repr

structure Facts where
  scheme : Scheme
  age : Nat
  enrolled : Bool
  pensionClaimFiled : Bool
  assessment : Assessment

/-- 第3条的应参保范围。实际长护险参保状态另由 enrolled 给出。 -/
def mustParticipate (f : Facts) : Bool :=
  match f.scheme with
  | .employee => true
  | .resident => decide (60 ≤ f.age)
  | .outside => false

/-- 第8条第3款所列应提出评估申请的人员条件。 -/
def shouldApply (f : Facts) : Bool :=
  mustParticipate f && decide (60 ≤ f.age) && (f.scheme != .employee || f.pensionClaimFiled)

/-- 第13条第1款的评估要求。被替代的旧结论不能作为依据。 -/
def qualifies : Assessment → Bool
  | .current n | .extended n => decide (2 ≤ n ∧ n ≤ 6)
  | _ => false

/-- 第13条与第8条共用人员条件，不另要求一次新的申请。 -/
def eligible (f : Facts) : Bool :=
  shouldApply f && f.enrolled && qualifies f.assessment

structure Decision where
  required : Bool
  application : Bool
  benefits : Bool
  deriving DecidableEq, Repr

/-- 第26条覆盖两个完整公历年。版本外不作判断。 -/
def evaluate (year : Nat) (f : Facts) : Option Decision :=
  if 2026 ≤ year ∧ year ≤ 2027 then
    some ⟨mustParticipate f, shouldApply f, eligible f⟩
  else none

theorem outside_version_iff (y : Nat) (f : Facts) :
    evaluate y f = none ↔ y < 2026 ∨ 2027 < y := by
  unfold evaluate
  split <;> simp <;> omega

theorem in_version (y : Nat) (f : Facts) (h : y = 2026 ∨ y = 2027) :
    evaluate y f = some ⟨mustParticipate f, shouldApply f, eligible f⟩ := by
  unfold evaluate
  rw [ite_eq_left (by omega)]

theorem participation_iff (f : Facts) :
    mustParticipate f = true ↔ f.scheme = .employee ∨
      (f.scheme = .resident ∧ 60 ≤ f.age) := by
  cases h : f.scheme <;> simp [mustParticipate, h]

theorem application_iff (f : Facts) :
    shouldApply f = true ↔ 60 ≤ f.age ∧
      ((f.scheme = .employee ∧ f.pensionClaimFiled = true) ∨ f.scheme = .resident) := by
  cases h : f.scheme <;> simp [shouldApply, mustParticipate, h]

theorem assessment_iff (a : Assessment) :
    qualifies a = true ↔ ∃ n, 2 ≤ n ∧ n ≤ 6 ∧ (a = .current n ∨ a = .extended n) := by
  cases a <;> simp [qualifies]

theorem eligibility_iff (f : Facts) :
    eligible f = true ↔ f.enrolled = true ∧ 60 ≤ f.age ∧
      ((f.scheme = .employee ∧ f.pensionClaimFiled = true) ∨ f.scheme = .resident) ∧
      qualifies f.assessment = true := by
  simp only [eligible, Bool.and_eq_true, application_iff]
  simp only [and_assoc, and_left_comm, and_comm]

theorem under_sixty (f : Facts) (h : f.age < 60) :
    (mustParticipate f = true ↔ f.scheme = .employee) ∧
    shouldApply f = false ∧ eligible f = false := by
  simp [participation_iff, eligible, shouldApply, Nat.not_le.mpr h]

theorem not_enrolled (f : Facts) (h : f.enrolled = false) : eligible f = false := by
  simp [eligible, h]

theorem expired (f : Facts) : eligible { f with assessment := .expired } = false := by
  simp [eligible, qualifies]

theorem grade_bounds (f : Facts) (n : Nat) (h : n < 2 ∨ 6 < n) :
    eligible { f with assessment := .current n } = false ∧
    eligible { f with assessment := .extended n } = false := by
  simp [eligible, qualifies, show ¬ (2 ≤ n ∧ n ≤ 6) by omega]

theorem scheme_comparison (age : Nat) (a : Assessment) (p : Bool)
    (ha : 60 ≤ age) (hq : qualifies a = true) :
    mustParticipate ⟨.employee, age, true, p, a⟩ = true ∧
    mustParticipate ⟨.resident, age, true, p, a⟩ = true ∧
    eligible ⟨.employee, age, true, p, a⟩ = p ∧
    eligible ⟨.resident, age, true, p, a⟩ = true := by
  simp [eligible, shouldApply, mustParticipate, ha, hq]

theorem boundary_pair :
    evaluate 2026 ⟨.employee, 60, true, false, .current 2⟩ = some ⟨true, false, false⟩ ∧
    evaluate 2026 ⟨.resident, 60, true, false, .current 2⟩ = some ⟨true, true, true⟩ ∧
    evaluate 2027 ⟨.employee, 60, true, true, .extended 6⟩ = some ⟨true, true, true⟩ := by
  decide

end CnLaw.Semantics.ShanghaiLongTermCare
