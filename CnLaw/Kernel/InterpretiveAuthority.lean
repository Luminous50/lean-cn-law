import CnLaw.Kernel.Interpretation

/-! # CnLaw.Kernel.InterpretiveAuthority — 解释授权层（v3）

三轴分离：载体（`AuthorityBasis.kind`）、机关权限（`competentOn`）、日期与场景（`activeOn` + 备案窗口）。

维护者反例驱动的 v3 修正：
1. 载体、机关、程序文号必须**交叉一致**；换成草案载体或填错机关文号不能再得到同一结果。
2. 「待核 / 超范围 / 无权」材料不因事项标签而获得拘束力：`effectOf` 接受授权结论参数。
3. 发布、施行、备案三轴分离；备案期限自**发布**起算（《司法解释工作规定》第 25、26 条）。
4. 提供 `AuthorizedCandidate.eligibleAt`，把授权核验结果约束现有 `Candidate.eligibleAt`。

与 #260 / #267 对齐：不建第二套授权查询；本模块只产出解释材料的授权证据结论。
-/

namespace CnLaw.InterpretiveAuthority

open CnLaw.Interpretation

/-- 解释主体层级（与 kind 正交） -/
inductive IssuerTier where
  | npcStanding | supremeCourt | supremeProcuratorate
  | stateCouncilDept | ruleMaker
  | localCourt | localProcuratorate | academic | privateParty
  deriving DecidableEq, Repr, Inhabited

/-- 解释事项 -/
inductive InterpretiveMatter where
  | statuteMeaning | trialApplication | procuratorateApplication
  | otherLawApplication | ruleMeaning | guidingPoint
  deriving DecidableEq, Repr, Inhabited

/-- 三值认识状态（沿用 #260 的强 Kleene 语义：否定支配未知） -/
inductive Finding where
  | established | negated | undetermined
  deriving DecidableEq, Repr, Inhabited

inductive UnauthorizedReason where
  | incompetentIssuer
  | carrierMismatch
  | documentNumberMismatch
  | invalidProcedure
  | beforeEffective
  | expiredOrRepealed
  deriving DecidableEq, Repr, Inhabited

/-- 授权结论 -/
inductive AuthorityFinding where
  | authorized
  | authorizedPendingFiling
  | unauthorized (reason : UnauthorizedReason)
  | pendingVerification
  deriving DecidableEq, Repr, Inhabited

/-- 效力等级 -/
inductive BindingEffect where
  | forceOfLaw | binding | mandatoryReference | domainBinding | persuasive | none
  deriving DecidableEq, Repr, Inhabited

/-- 程序要件（最高法：法发〔2021〕20号修正文本第 4/6/25 条；最高检另依其程序） -/
structure ProcedureMarks where
  passedJudicialCommittee : Bool := false
  publishedAsOfficialGazette : Bool := false
  documentNumber : String := ""
  documentNumberIssuer : Option IssuerTier := none
  numberMatchesForm : Bool := false
  formIsRecognized : Bool := false
  deriving DecidableEq, Repr, Inhabited

/-- 备案程序状态（独立于机关权限；窗口自发布起算，deadline 由调用方按日历核定）。
    分离两个问题：查询时是否已取得证据 / 有无足够事实判断是否按期备案。晚取得证据 ≠ 逾期备案。 -/
inductive FilingState where
  | evidenceFiled                 -- 查询日已取得证据，且可知日 ≤ 截止日（按期备案已确认）
  | evidenceAvailableUnknownTiming -- 查询日已取得证据，但可知日 > 截止日（晚获知，不足以判定逾期）
  | withinWindowNoEvidence        -- 查询日尚未取得证据，仍在窗口内
  | overdueNoEvidence             -- 查询日尚未取得证据，且已过窗口
  | notApplicable
  deriving DecidableEq, Repr, Inhabited

/-- 适用域输入：登记程序 / 类案业务范围，必须可核验 -/
structure ScopeInput where
  registrationProcedure : Bool := false
  verifiedClassCase : Bool := false
  businessCovered : Bool := false
  deriving DecidableEq, Repr, Inhabited

/-- 发布/施行/备案三轴记录 -/
structure PublicationRecord where
  publishedOn : Nat
  effectiveOn : Nat
  filingDeadlineOn : Nat
  evidenceKnownOn : Option Nat
  deriving DecidableEq, Repr, Inhabited

/-- 解释授权证据：直接挂载 AuthorityBasis -/
structure InterpretiveAuthorization where
  basis : AuthorityBasis
  issuer : IssuerTier
  matter : InterpretiveMatter
  procedure : ProcedureMarks
  publication : PublicationRecord
  scope : ScopeInput := {}
  issuerVerified : Finding := .undetermined
  textVerified : Finding := .undetermined
  factsVerified : Finding := .undetermined
  deriving DecidableEq, Repr, Inhabited

/-! ## 交叉核验 -/

/-- 载体—机关—事项必须一致（反例：换成草案载体仍得同一结果 → 现在被拦截） -/
def carrierConsistent (a : InterpretiveAuthorization) : Finding :=
  match a.basis.kind, a.matter with
  | .legislativeInterpretation, .statuteMeaning => .established
  | .judicialInterpretation, .trialApplication => .established
  | .judicialInterpretation, .procuratorateApplication => .established
  | .adminNormative, .otherLawApplication => .established
  | .adminRegulation, .ruleMeaning => .established
  | .guidingCase, .guidingPoint => .established
  | _, _ => .negated

/-- 文号归属机关须与实际发布机关一致，且文号与 basis 登记一致（反例：最高法样本填最高检文号 → 被拦截） -/
def documentNumberConsistent (a : InterpretiveAuthorization) : Finding :=
  if a.procedure.documentNumberIssuer != some a.issuer then .negated
  else if a.procedure.documentNumber != a.basis.documentNumber then .negated
  else if !a.procedure.numberMatchesForm then .negated
  else .established

/-- 机关—事项权限 -/
def competentOn (a : InterpretiveAuthorization) : Finding :=
  match a.issuer, a.matter with
  | .npcStanding, .statuteMeaning => .established
  | .supremeCourt, .trialApplication => .established
  | .supremeCourt, .guidingPoint => .established
  | .supremeProcuratorate, .procuratorateApplication => .established
  | .stateCouncilDept, .otherLawApplication => .established
  | .ruleMaker, .ruleMeaning => .established
  | _, _ => .negated

def evidenceComplete (a : InterpretiveAuthorization) : Bool :=
  a.issuerVerified == .established &&
  a.textVerified == .established &&
  a.factsVerified == .established

def procedureOk (a : InterpretiveAuthorization) : Bool :=
  let p := a.procedure
  match a.matter with
  | .statuteMeaning => p.publishedAsOfficialGazette && p.formIsRecognized
  | .trialApplication | .procuratorateApplication =>
      p.passedJudicialCommittee && p.publishedAsOfficialGazette &&
      p.numberMatchesForm && p.formIsRecognized
  | .guidingPoint => p.passedJudicialCommittee && p.publishedAsOfficialGazette
  | .ruleMeaning | .otherLawApplication => p.numberMatchesForm

/-- 备案状态：先判查询日是否已取得证据，再判按期性；晚获知证据不等于逾期备案。 -/
def filingStateAt (a : InterpretiveAuthorization) (day : Nat) : FilingState :=
  match a.matter with
  | .trialApplication | .procuratorateApplication =>
      match a.publication.evidenceKnownOn with
      | some e =>
          if e ≤ day then
            -- 查询日已取得证据：可判定按期性
            if e ≤ a.publication.filingDeadlineOn then .evidenceFiled
            else .evidenceAvailableUnknownTiming
          else
            -- 查询日尚未取得证据：仅按窗口判断
            if day ≤ a.publication.filingDeadlineOn then .withinWindowNoEvidence
            else .overdueNoEvidence
      | none =>
          if day ≤ a.publication.filingDeadlineOn then .withinWindowNoEvidence
          else .overdueNoEvidence
  | _ => .notApplicable

/-- 适用域覆盖：登记规范须登记程序；指导案例须经核实类案与业务范围 -/
def scopeCovered (a : InterpretiveAuthorization) : Finding :=
  match a.matter with
  | .otherLawApplication => if a.scope.registrationProcedure then .established else .undetermined
  | .guidingPoint =>
      if a.scope.verifiedClassCase && a.scope.businessCovered then .established else .undetermined
  | _ => .established

/-! ## 主判定 -/

def authorize (a : InterpretiveAuthorization) (day : Nat) : AuthorityFinding :=
  if !evidenceComplete a then .pendingVerification
  else
    match carrierConsistent a with
    | .negated => .unauthorized .carrierMismatch
    | .undetermined => .pendingVerification
    | .established =>
        match competentOn a with
        | .negated => .unauthorized .incompetentIssuer
        | .undetermined => .pendingVerification
        | .established =>
            if !procedureOk a then .unauthorized .invalidProcedure
            else
              match documentNumberConsistent a with
              | .negated => .unauthorized .documentNumberMismatch
              | .undetermined => .pendingVerification
              | .established =>
                  if day < a.publication.effectiveOn then .unauthorized .beforeEffective
                  else if a.basis.activeOn day = false then .unauthorized .expiredOrRepealed
                  else
                    match scopeCovered a with
                    | .undetermined => .pendingVerification
                    | .negated => .unauthorized .invalidProcedure
                    | .established =>
                    match filingStateAt a day with
                    | .evidenceFiled | .notApplicable => .authorized
                    | .evidenceAvailableUnknownTiming => .authorizedPendingFiling
                    | .withinWindowNoEvidence => .authorizedPendingFiling
                    | .overdueNoEvidence => .authorizedPendingFiling

/-- 效力结合授权结论：无权/待核不因事项标签获得拘束力 -/
def effectOf (a : InterpretiveAuthorization) (result : AuthorityFinding) : BindingEffect :=
  match result with
  | .unauthorized _ | .pendingVerification => .none
  | .authorized | .authorizedPendingFiling =>
      match a.matter with
      | .statuteMeaning => .forceOfLaw
      | .trialApplication | .procuratorateApplication | .ruleMeaning => .binding
      | .guidingPoint => .mandatoryReference
      | .otherLawApplication => .domainBinding

def bindingForConclusion (a : InterpretiveAuthorization) (day : Nat) : Bool :=
  match authorize a day with
  | .authorized | .authorizedPendingFiling =>
      match a.matter with
      | .statuteMeaning | .trialApplication | .procuratorateApplication | .ruleMeaning
      | .otherLawApplication => true
      | .guidingPoint => false
  | .unauthorized _ | .pendingVerification => false

/-! ## 接到现有多解释入口 -/

structure AuthorizedCandidate (C : Type) where
  authorization : InterpretiveAuthorization
  candidate : Candidate C

/-- Bool 形式的授权准入：先校验核准依据绑定到被审查候选，再看授权结论。 -/
def AuthorizedCandidate.authorizedForConclusion (ac : AuthorizedCandidate C) (day : Nat) : Bool :=
  ac.candidate.basis == ac.authorization.basis &&
  bindingForConclusion ac.authorization day

def AuthorizedCandidate.eligibleAt {C : Type} (ac : AuthorizedCandidate C)
    (day : Nat) (facts : C) : Prop :=
  ac.candidate.basis = ac.authorization.basis ∧
  ac.candidate.eligibleAt day facts ∧
  bindingForConclusion ac.authorization day = true

/-- 与 ConclusionAt 同构的入口：只从授权准入的候选中取结论，
    下游不会从无权、无效或仅供参照的材料推出同等拘束力。 -/
def AuthorizedConclusionAt {C : Type} (acs : List (AuthorizedCandidate C))
    (day : Nat) (facts : C) (outcome : Prop) : Prop :=
  (∃ ac ∈ acs, ac.authorizedForConclusion day = true ∧ ac.candidate.eligibleAt day facts) ∧
  (∀ ac ∈ acs, ac.authorizedForConclusion day = true → ac.candidate.eligibleAt day facts →
    (ac.candidate.holds facts ↔ outcome))

/-! ## 关键性质 -/

theorem local_court_never_authorized (a : InterpretiveAuthorization)
    (m : InterpretiveMatter) (_h : a.issuer = .localCourt) :
    competentOn { a with issuer := .localCourt, matter := m } = .negated := by
  cases m <;> rfl

theorem draft_carrier_not_authorized (a : InterpretiveAuthorization) (day : Nat)
    (h : a.basis.kind = .counterfactualOrDraft) (hev : evidenceComplete a = true) :
    authorize a day = .unauthorized .carrierMismatch := by
  simp [authorize, h, carrierConsistent, hev]

theorem wrong_document_number_not_authorized (a : InterpretiveAuthorization) (day : Nat)
    (hc : carrierConsistent a = .established) (hcomp : competentOn a = .established)
    (hproc : procedureOk a = true) (hev : evidenceComplete a = true)
    (hdoc : documentNumberConsistent a = .negated) :
    authorize a day = .unauthorized .documentNumberMismatch := by
  simp [authorize, hev, hc, hcomp, hproc, hdoc]

theorem pending_filing_is_not_incompetent
    (a : InterpretiveAuthorization) (day : Nat)
    (hev : evidenceComplete a = true)
    (hc : carrierConsistent a = .established) (hcomp : competentOn a = .established)
    (hproc : procedureOk a = true) (hdoc : documentNumberConsistent a = .established)
    (heff : a.publication.effectiveOn ≤ day)
    (hact : a.basis.activeOn day = true)
    (hscope : scopeCovered a = .established)
    (hf : filingStateAt a day = .withinWindowNoEvidence) :
    authorize a day = .authorizedPendingFiling ∧
    authorize a day ≠ .unauthorized .incompetentIssuer := by
  constructor
  · simp [authorize, hev, hc, hcomp, hproc, hdoc, heff, hact, hscope, hf]
  · have hnot : ¬ day < a.publication.effectiveOn := by omega
    simp [authorize, hev, hc, hcomp, hproc, hdoc, hnot, hact, hscope, hf]

theorem pending_filing_keeps_binding_effect (a : InterpretiveAuthorization) (day : Nat)
    (h : authorize a day = AuthorityFinding.authorizedPendingFiling)
    (hm : a.matter = InterpretiveMatter.trialApplication) :
    effectOf a (authorize a day) = BindingEffect.binding := by
  rw [h]
  simp [effectOf, hm]

theorem guidingPoint_not_forceOfLaw (a : InterpretiveAuthorization)
    (r : AuthorityFinding) (h : a.matter = InterpretiveMatter.guidingPoint) :
    effectOf a r ≠ BindingEffect.forceOfLaw := by
  cases r <;> simp [effectOf, h]

theorem unauthorized_has_no_binding (a : InterpretiveAuthorization) (reason : UnauthorizedReason) :
    effectOf a (AuthorityFinding.unauthorized reason) = BindingEffect.none := by
  simp [effectOf]

theorem eligible_requires_basis_binding {C : Type} (ac : AuthorizedCandidate C)
    (day : Nat) (_facts : C)
    (h : ac.candidate.basis ≠ ac.authorization.basis) :
    ¬ ac.authorizedForConclusion day = true := by
  intro hc
  unfold AuthorizedCandidate.authorizedForConclusion at hc
  simp [h] at hc

end CnLaw.InterpretiveAuthority
