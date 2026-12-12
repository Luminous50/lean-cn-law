import Std

/-!
北京市社会保险基金监督举报奖励暂行办法（京人社督发〔2022〕50号）
第 2、9–11、14 条。依第 20 条自 2023-01-01 施行。
https://rsj.beijing.gov.cn/xxgk/2024zcwj/202406/t20240617_3717271.html
-/
namespace CnLaw.Semantics.BeijingFundReward

/-- 同一事项，范围事实由经办方核定。第九条第四项指原处理，区别于本案结案。 -/
structure Matter where
  coveredFundAndConduct : Bool
  clearTarget : Bool
  noViolationFound : Bool
  priorAcceptedOrClosed : Bool
  priorProcedureAndConclusionLawfulAndAccurate : Bool
  /-- 已经诉讼、仲裁等法定途径判决裁定或已进入上述程序。 -/
  adjudicatedOrInProceedings : Bool
  /-- 主要事实、证据事先已由人社部门、纪检监察、审计或公安部门掌握。 -/
  principalFactsAndEvidenceAlreadyKnown : Bool
  otherwiseInadmissible : Bool
  verified : Bool
  closed : Bool

def inScope (m : Matter) : Bool :=
  m.coveredFundAndConduct &&
  m.clearTarget && !m.noViolationFound &&
  !(m.priorAcceptedOrClosed && m.priorProcedureAndConclusionLawfulAndAccurate) &&
  !m.adjudicatedOrInProceedings && !m.principalFactsAndEvidenceAlreadyKnown &&
  !m.otherwiseInadmissible

theorem scope_iff (m : Matter) :
    inScope m = true ↔ m.coveredFundAndConduct = true ∧
      m.clearTarget = true ∧ m.noViolationFound = false ∧
      (m.priorAcceptedOrClosed = false ∨
        m.priorProcedureAndConclusionLawfulAndAccurate = false) ∧
      m.adjudicatedOrInProceedings = false ∧
      m.principalFactsAndEvidenceAlreadyKnown = false ∧ m.otherwiseInadmissible = false := by
  simp [inScope, and_assoc]

inductive Identity where
  | named
  /-- 两项均指主动提供。 -/
  | anonymous (seeks identifiable validContact : Bool)

def anonymousWaiver : Identity → Bool
  | .named => false
  | .anonymous seeks info contact => seeks && !(info && contact)

def participates : Identity → Bool
  | .named => true
  | .anonymous seeks info contact => seeks && info && contact

theorem anonymous_waiver_iff (s i c : Bool) :
    anonymousWaiver (.anonymous s i c) = true ↔
      s = true ∧ (i = false ∨ c = false) := by
  simp [anonymousWaiver]

theorem anonymous_iff (i c : Bool) :
    participates (.anonymous true i c) = true ↔
    anonymousWaiver (.anonymous true i c) = false ∧ i = true ∧ c = true := by
  cases i <;> cases c <;> decide

/-- 每位举报人一条记录，编号在该事项内唯一。联名时线索按共同提交内容认定。 -/
structure Report where
  id : Nat
  ownRights : Bool
  alternativeComplaint : Bool
  coveredPerson : Bool
  dutyOnMatter : Bool
  fullCapacity : Bool
  specificLeadOrEffectiveEvidence : Bool
  identity : Identity
  mailed : Nat
  accepted : Nat

def eligible (r : Report) : Bool :=
  !(r.ownRights && r.alternativeComplaint) && r.coveredPerson && !r.dutyOnMatter && r.fullCapacity &&
  r.specificLeadOrEffectiveEvidence && participates r.identity

theorem eligible_iff (r : Report) :
    eligible r = true ↔ (r.ownRights = false ∨ r.alternativeComplaint = false) ∧
      r.coveredPerson = true ∧ r.dutyOnMatter = false ∧ r.fullCapacity = true ∧
      r.specificLeadOrEffectiveEvidence = true ∧ participates r.identity = true := by
  simp [eligible, and_assoc]

/-- 仅对至少两位不同举报人且全部满足要件的同一事项作确定分配。 -/
def ready (m : Matter) (rs : List Report) : Bool :=
  inScope m && m.verified && m.closed && decide (2 ≤ rs.length) &&
  decide (rs.map Report.id).Nodup && rs.all eligible

theorem ready_iff (m : Matter) (rs : List Report) :
    ready m rs = true ↔ inScope m = true ∧ m.verified = true ∧ m.closed = true ∧
      2 ≤ rs.length ∧ (rs.map Report.id).Nodup ∧ ∀ r ∈ rs, eligible r = true := by
  simp [ready, and_assoc]

theorem duty_blocks (m : Matter) (rs : List Report) (r : Report)
    (hr : r ∈ rs) (hd : r.dutyOnMatter = true) : ready m rs = false := by
  apply Bool.eq_false_iff.mpr
  intro h
  have he := (ready_iff m rs).mp h |>.2.2.2.2.2 r hr
  simp [eligible, hd] at he

/-- 分别举报的获奖人列表。受理时间最早者并列时不自行破同分。 -/
def winners (m : Matter) (rs : List Report) : List Report :=
  if ready m rs then
    rs.filter fun r => rs.all fun s => r.id == s.id || decide (r.accepted < s.accepted)
  else []

theorem winner_iff (m : Matter) (rs : List Report) (r : Report) :
    r ∈ winners m rs ↔ ready m rs = true ∧ r ∈ rs ∧
      ∀ s ∈ rs, r.id ≠ s.id → r.accepted < s.accepted := by
  by_cases h : ready m rs = true
  · simp [winners, h]
    grind
  · simp [winners, h]

theorem unique_recipient (m : Matter) (rs : List Report) (a b : Report)
    (ha : a ∈ winners m rs) (hb : b ∈ winners m rs) : a.id = b.id := by
  obtain ⟨_, ma, ea⟩ := (winner_iff ..).mp ha
  obtain ⟨_, mb, eb⟩ := (winner_iff ..).mp hb
  apply Classical.byContradiction
  intro hn
  exact Nat.lt_asymm (ea b mb hn) (eb a ma (Ne.symm hn))

theorem second_accepted_first (m : Matter) (a b : Report)
    (h : ready m [a,b] = true) (ht : b.accepted < a.accepted) :
    winners m [a,b] = [b] := by
  have hn := (ready_iff ..).mp h |>.2.2.2.2.1
  simp at hn
  simp [winners, h, hn, ht, Nat.not_lt_of_ge (Nat.le_of_lt ht)]

theorem tied_pair (m : Matter) (a b : Report) (ht : a.accepted = b.accepted) :
    winners m [a,b] = [] := by
  by_cases h : ready m [a,b] = true
  · have hn := (ready_iff ..).mp h |>.2.2.2.2.1
    simp at hn
    simp [winners, h, hn, Ne.symm hn, ht]
  · simp [winners, h]

/-- 联名只核一个举报人的额度（分）。无法确定时不返回金额。 -/
def jointFen (m : Matter) (rs : List Report) (oneFen : Nat) : Option Nat :=
  if ready m rs && oneFen != 0 then some oneFen else none

theorem joint_iff (m : Matter) (rs : List Report) (one total : Nat) :
    jointFen m rs one = some total ↔ ready m rs = true ∧ 0 < one ∧ one = total := by
  unfold jointFen
  split <;> simp_all [Nat.pos_iff_ne_zero]

theorem joint_none (m : Matter) (rs : List Report) (one : Nat) :
    jointFen m rs one = none ↔ ready m rs = false ∨ one = 0 := by
  cases h : ready m rs <;> simp [jointFen, h]

/-- 第十四条第三、四项。已审核通过的案件，两次行动均从办结计算。 -/
def timelyAgency (review contact : Nat) : Bool :=
  decide (review ≤ 5 ∧ review ≤ contact ∧ contact ≤ 10)

theorem agency_remaining (review gap : Nat) :
    timelyAgency review (review + gap) = true ↔ review ≤ 5 ∧ gap ≤ 10 - review := by
  simp [timelyAgency]
  omega

/-- 收到通知后，以期限内提交情况为准，逾期补交不会改写该记录。 -/
structure Claim where
  workday : Nat
  validIdInTime : Bool
  paymentMethodInTime : Bool
  justified : Bool

def waived (refused : Bool) (receipt : Option Claim) : Bool :=
  refused || match receipt with
  | none => false
  | some c => decide (30 < c.workday) && !(c.validIdInTime && c.paymentMethodInTime) &&
      !c.justified

theorem waiver_iff (refused : Bool) (c : Claim) :
    waived refused (some c) = true ↔ refused = true ∨
      (31 ≤ c.workday ∧ (c.validIdInTime = false ∨ c.paymentMethodInTime = false) ∧
       c.justified = false) := by
  simp [waived, and_assoc, Nat.lt_iff_add_one_le]

theorem no_receipt (r : Bool) : waived r none = r := by simp [waived]

theorem within_window (c : Claim) (h : c.workday ≤ 30) :
    waived false (some c) = false := by simp [waived, Nat.not_lt.mpr h]

theorem justified_delay (c : Claim) (h : c.justified = true) (r : Bool) :
    waived r (some c) = r := by simp [waived, h]

private def sample : Matter :=
  ⟨true,true,false,false,false,false,false,false,true,true⟩

private def named (id sent time : Nat) : Report :=
  ⟨id,false,false,true,false,true,true,.named,sent,time⟩

theorem acceptance_example :
    (winners sample [named 1 1 4, named 2 2 3]).map Report.id = [2] ∧
    jointFen sample [named 1 1 3, named 2 1 3] 50000 = some 50000 := by decide

def demoOutput : IO Unit := do
  IO.println s!"北京社保基金举报奖励：分别举报获奖人编号 {(winners sample [named 1 1 4, named 2 2 3]).map Report.id}"

end CnLaw.Semantics.BeijingFundReward
