import Init.Omega

/-!
# 企业年金权益归属、换岗账户处理与理事会席位

人力资源社会保障部、财政部令第36号（2018年2月1日起施行）第19—22条及第26条第1款。
输入是已核定的企业年金方案、本企业工龄、归属事由和账户事实。
本模型计算归属及法定账户去向，不裁定解除原因，不执行转账或待遇领取。
-/

namespace CnLaw.Semantics.EnterpriseAnnuity

/-- Article 19 plan schedule, indexed by assessed completed months with this enterprise.
    One positive denominator covers all rates. The proof fields exclude out-of-range,
    decreasing or late schedules. This models schedules whose steps fall on month boundaries. -/
structure VestingPlan where
  den : Nat
  den_pos : 0 < den
  rateNum : Nat → Nat
  rate_le : ∀ months, rateNum months ≤ den
  rate_mono : ∀ {earlier later}, earlier ≤ later → rateNum earlier ≤ rateNum later
  full_at_96 : rateNum 96 = den

/-- An agreement for employer contributions and returns to vest from the outset. -/
def VestingPlan.fromOutset : VestingPlan :=
  ⟨1, by decide, fun _ => 1, fun _ => Nat.le_refl _, fun _ => Nat.le_refl _, rfl⟩

/-- An illustrative agreement, not a statutory rate: one eighth per completed year. -/
def VestingPlan.exampleEightYears : VestingPlan where
  den := 8
  den_pos := by decide
  rateNum months := min 8 (months / 12)
  rate_le _ := Nat.min_le_left _ _
  rate_mono := by intro earlier later h; omega
  full_at_96 := by decide

/-- Each constructor denotes an established ground under Article 20. The grounds can overlap. -/
inductive FullVestingGround where
  | statutoryRetirementAge | totalLossOfWorkCapacity | death           -- item 1
  | planTerminationUnderArt12                                         -- item 2
  | employerTerminationWithoutWorkerFault | workerTerminationForEmployerIllegality -- item 3
  | expiryNotRenewedForEmployerReasons                                 -- item 4
  | otherGroundAgreedInPlan                                            -- item 5
  deriving DecidableEq, Repr

/-- Empty means that no Article 20 ground applies, not that the facts are unknown.
    Ordinary voluntary resignation, by itself, is not a ground. -/
def employerRateNum (plan : VestingPlan) (months : Nat) (grounds : List FullVestingGround) : Nat :=
  match grounds with
  | [] => plan.rateNum months
  | _ :: _ => plan.den

theorem agreed_rate_without_ground (plan : VestingPlan) (months : Nat) :
    employerRateNum plan months [] = plan.rateNum months := rfl

theorem agreed_rate_nondecreasing (plan : VestingPlan) {earlier later : Nat} (h : earlier ≤ later) :
    employerRateNum plan earlier [] ≤ employerRateNum plan later [] :=
  plan.rate_mono h

theorem from_outset_full (months : Nat) (grounds : List FullVestingGround) :
    employerRateNum VestingPlan.fromOutset months grounds = VestingPlan.fromOutset.den := by
  cases grounds <;> rfl

theorem ground_overrides_schedule (plan : VestingPlan) (months : Nat)
    (ground : FullVestingGround) (others : List FullVestingGround) :
    employerRateNum plan months (ground :: others) = plan.den := rfl

theorem full_at_or_after_eight_years (plan : VestingPlan) (months : Nat)
    (grounds : List FullVestingGround) (h : 96 ≤ months) :
    employerRateNum plan months grounds = plan.den := by
  cases grounds with
  | nil =>
    have lower := plan.rate_mono h
    rw [plan.full_at_96] at lower
    exact Nat.le_antisymm (plan.rate_le months) lower
  | cons _ _ => rfl

private theorem employer_rate_le (plan : VestingPlan) (months : Nat)
    (grounds : List FullVestingGround) : employerRateNum plan months grounds ≤ plan.den := by
  cases grounds with
  | nil => exact plan.rate_le months
  | cons _ _ => exact Nat.le_refl _

/-- Nonnegative assessed balances, in fen, net of investment results for each source.
    Only the first two buckets are in this worker's original personal account. -/
structure Balances where
  personalFen : Nat
  allocatedEmployerFen : Nat
  unallocatedEmployerFen : Nat
  deriving Repr

/-- The worker's exact personal-account equity. Both numerators are in fen over den. -/
structure WorkerEquity where
  den : Nat
  den_pos : 0 < den
  personalNum : Nat
  employerNum : Nat
  deriving DecidableEq, Repr

structure Settlement where
  worker : WorkerEquity
  /-- Amount booked to the annuity enterprise account, in fen over worker.den. -/
  enterpriseNum : Nat
  deriving DecidableEq, Repr

/-- Articles 19–21. Whole personal balance, vested fraction of allocated employer balance,
    and the sum of unvested and not-yet-allocated employer balances. No payment rounding. -/
def settle (plan : VestingPlan) (months : Nat) (grounds : List FullVestingGround)
    (balances : Balances) : Settlement :=
  let rate := employerRateNum plan months grounds
  { worker := ⟨plan.den, plan.den_pos,
      balances.personalFen * plan.den, balances.allocatedEmployerFen * rate⟩
    enterpriseNum := balances.unallocatedEmployerFen * plan.den +
      balances.allocatedEmployerFen * (plan.den - rate) }

theorem personal_always_vested (plan : VestingPlan) (months : Nat)
    (grounds : List FullVestingGround) (b : Balances) :
    (settle plan months grounds b).worker.personalNum = b.personalFen * plan.den := rfl

theorem settlement_conserves (plan : VestingPlan) (months : Nat)
    (grounds : List FullVestingGround) (b : Balances) :
    let s := settle plan months grounds b
    s.worker.personalNum + s.worker.employerNum + s.enterpriseNum =
      (b.personalFen + b.allocatedEmployerFen + b.unallocatedEmployerFen) * plan.den := by
  have bound := employer_rate_le plan months grounds
  have split := Nat.add_sub_of_le bound
  simp only [settle, Nat.add_mul]
  have employerSplit : b.allocatedEmployerFen * employerRateNum plan months grounds +
      b.allocatedEmployerFen * (plan.den - employerRateNum plan months grounds) =
      b.allocatedEmployerFen * plan.den := by rw [← Nat.mul_add, split]
  omega

theorem full_rate_vests_only_allocated (plan : VestingPlan) (months : Nat)
    (grounds : List FullVestingGround) (b : Balances)
    (h : employerRateNum plan months grounds = plan.den) :
    let s := settle plan months grounds b
    s.worker.employerNum = b.allocatedEmployerFen * plan.den ∧
      s.enterpriseNum = b.unallocatedEmployerFen * plan.den := by
  simp [settle, h]

theorem zero_rate_keeps_employer_in_enterprise (plan : VestingPlan) (months : Nat)
    (grounds : List FullVestingGround) (b : Balances)
    (h : employerRateNum plan months grounds = 0) :
    let s := settle plan months grounds b
    s.worker.employerNum = 0 ∧
      s.enterpriseNum = (b.unallocatedEmployerFen + b.allocatedEmployerFen) * plan.den := by
  simp [settle, h, Nat.add_mul]

theorem zero_balances (plan : VestingPlan) (months : Nat) (grounds : List FullVestingGround) :
    settle plan months grounds ⟨0, 0, 0⟩ = ⟨⟨plan.den, plan.den_pos, 0, 0⟩, 0⟩ := by
  simp [settle]

theorem one_fen_split_exactly (plan : VestingPlan) (months : Nat)
    (grounds : List FullVestingGround) :
    settle plan months grounds ⟨1, 1, 0⟩ = ⟨⟨plan.den, plan.den_pos, plan.den,
      employerRateNum plan months grounds⟩, plan.den - employerRateNum plan months grounds⟩ := by
  simp [settle]

/-- Article 21 paragraph 2. Check a batch of personal-account credits already calculated
    by the plan's proportion and method. All amounts use the settlement denominator.
    A successful result is the remaining enterprise-account numerator. -/
def enterpriseAfterCredits (s : Settlement) (planCreditsNum : List Nat) : Option Nat :=
  if planCreditsNum.sum ≤ s.enterpriseNum then some (s.enterpriseNum - planCreditsNum.sum) else none

theorem credits_rejected_iff (s : Settlement) (credits : List Nat) :
    enterpriseAfterCredits s credits = none ↔ s.enterpriseNum < credits.sum := by
  simp [enterpriseAfterCredits, Nat.not_le]

theorem credits_conserve (s : Settlement) (credits : List Nat) (remaining : Nat)
    (h : enterpriseAfterCredits s credits = some remaining) :
    credits.sum + remaining = s.enterpriseNum := by
  simp only [enterpriseAfterCredits] at h
  split at h
  next bound =>
    cases h
    exact Nat.add_sub_of_le bound
  next => contradiction

theorem credits_exhaust_balance (s : Settlement) (credits : List Nat)
    (h : credits.sum = s.enterpriseNum) :
    enterpriseAfterCredits s credits = some 0 := by
  simp [enterpriseAfterCredits, h]

inductive ReceivingPlan where
  | enterprise | occupational
  deriving DecidableEq, Repr

/-- Established Article 22 facts, not a determination that a worker is eligible for a plan. -/
inductive EmploymentSituation where
  | newEmployerWithPlan (plan : ReceivingPlan)
  | newEmployerWithoutPlan | studying | inMilitaryService | unemployed
  deriving DecidableEq, Repr

inductive OriginalTrustee where
  | corporate | annuityCouncil
  deriving DecidableEq, Repr

inductive AccountTreatment where
  | mustTransfer (plan : ReceivingPlan)
  | mayRetainWithOriginalManagerOrCollectivePlan
  | mustAgreeOnCorporateTrustee
  deriving DecidableEq, Repr

/-- Article 22 only. Does not determine account treatment on termination of the original
    plan (Article 23). In the retention branch, the enterprise and the worker agree on
    a corporate trustee if the original trustee was an annuity council. -/
def accountTreatment (situation : EmploymentSituation) (trustee : OriginalTrustee) :
    AccountTreatment :=
  match situation with
  | .newEmployerWithPlan plan => .mustTransfer plan
  | .newEmployerWithoutPlan | .studying | .inMilitaryService | .unemployed =>
    match trustee with
    | .corporate => .mayRetainWithOriginalManagerOrCollectivePlan
    | .annuityCouncil => .mustAgreeOnCorporateTrustee

theorem must_transfer_iff (situation : EmploymentSituation) (trustee : OriginalTrustee)
    (plan : ReceivingPlan) :
    accountTreatment situation trustee = .mustTransfer plan ↔ situation = .newEmployerWithPlan plan := by
  cases situation <;> cases trustee <;> simp [accountTreatment]

theorem corporate_retention_without_receiving_plan (situation : EmploymentSituation)
    (h : ∀ plan, situation ≠ .newEmployerWithPlan plan) :
    accountTreatment situation .corporate = .mayRetainWithOriginalManagerOrCollectivePlan := by
  cases situation with
  | newEmployerWithPlan plan => exact (h plan rfl).elim
  | _ => rfl

theorem council_retention_requires_agreement (situation : EmploymentSituation)
    (h : ∀ plan, situation ≠ .newEmployerWithPlan plan) :
    accountTreatment situation .annuityCouncil = .mustAgreeOnCorporateTrustee := by
  cases situation with
  | newEmployerWithPlan plan => exact (h plan rfl).elim
  | _ => rfl

/-- For a case within Article 22, only the worker's equity accompanies transfer or retention. -/
def handleAccount (s : Settlement) (situation : EmploymentSituation) (trustee : OriginalTrustee) :
    AccountTreatment × WorkerEquity := (accountTreatment situation trustee, s.worker)

theorem account_handling_preserves_worker_equity (s : Settlement) (situation : EmploymentSituation)
    (trustee : OriginalTrustee) : (handleAccount s situation trustee).2 = s.worker := rfl

/-- Same personal contributions of 1,000 yuan plus 200 yuan of returns,
    and allocated employer contributions of 3,200 yuan plus 800 yuan of returns. -/
def exampleBalances : Balances := ⟨100000 + 20000, 320000 + 80000, 0⟩

/-- Amounts are numerators in fen with denominator eight. Only the ground changes. -/
theorem six_year_resignation_vs_employer_termination :
    settle VestingPlan.exampleEightYears 72 [] exampleBalances =
      ⟨⟨8, by decide, 120000 * 8, 300000 * 8⟩, 100000 * 8⟩ ∧
    settle VestingPlan.exampleEightYears 72 [.employerTerminationWithoutWorkerFault] exampleBalances =
      ⟨⟨8, by decide, 120000 * 8, 400000 * 8⟩, 0⟩ := by decide

theorem illustrative_vesting_deadline_boundary :
    employerRateNum VestingPlan.exampleEightYears 95 [] = 7 ∧
    employerRateNum VestingPlan.exampleEightYears 96 [] = 8 := by decide

/-! ## 第 26 条第 1 款：企业成立理事会担任受托人时的席位核验 -/

namespace Council

/-- All members counted once by verified role. Outside professionals must hold seats. -/
structure Seats where
  employer : Nat
  workers : Nat
  outside : Nat

def total (s : Seats) : Nat := s.employer + s.workers + s.outside

/-- Arithmetic threshold for a fixed council size, independent of the two required roles. -/
def minimumWorkers (size : Nat) : Nat := (size + 2) / 3

def meetsComposition (s : Seats) : Bool :=
  decide (0 < s.employer ∧ 0 < s.workers ∧ minimumWorkers (total s) ≤ s.workers)

theorem minimum_iff (size workers : Nat) :
    minimumWorkers size ≤ workers ↔ size ≤ 3 * workers := by
  unfold minimumWorkers
  omega

theorem minimum_tight (size : Nat) (h : 0 < size) :
    3 * (minimumWorkers size - 1) < size ∧ size ≤ 3 * minimumWorkers size := by
  unfold minimumWorkers
  omega

theorem meets_iff (s : Seats) :
    meetsComposition s = true ↔
      0 < s.employer ∧ 0 < s.workers ∧ total s ≤ 3 * s.workers := by
  simp [meetsComposition, minimum_iff]

theorem fails_iff (s : Seats) :
    meetsComposition s = false ↔
      s.employer = 0 ∨ s.workers = 0 ∨ 3 * s.workers < total s := by
  rw [← Bool.not_eq_true, meets_iff]
  omega

/-- At every feasible size the minimum can actually be attained without outside members. -/
theorem minimum_attainable (size : Nat) (h : 2 ≤ size) :
    let s : Seats := ⟨size - minimumWorkers size, minimumWorkers size, 0⟩
    total s = size ∧ meetsComposition s = true := by
  simp only [meets_iff, total, minimumWorkers]
  omega

theorem extra_outside_breaks_iff (s : Seats) (h : meetsComposition s = true) :
    meetsComposition { s with outside := s.outside + 1 } = false ↔
      total s = 3 * s.workers := by
  rw [meets_iff] at h
  simp only [fails_iff, total] at *
  omega

theorem nine_to_ten :
    minimumWorkers 9 = 3 ∧ meetsComposition ⟨4, 3, 2⟩ = true ∧
    minimumWorkers 10 = 4 ∧ meetsComposition ⟨4, 3, 3⟩ = false ∧
    meetsComposition ⟨4, 4, 2⟩ = true := by decide

end Council

end CnLaw.Semantics.EnterpriseAnnuity
