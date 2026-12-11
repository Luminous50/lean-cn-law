import CnLaw.Kernel.Interpretation

/-! # CnLaw.Kernel.InterpretiveAuthority — 解释授权层

在 `CnLaw.Kernel.Interpretation` 之上补一层可机检的证据判定。三轴分离：

1. **来自什么载体** —— 沿用 `AuthorityBasis.kind`，不新建平行载体枚举；
2. **该机关对这件事有没有权限** —— `competentOn` 依《立法法》48/119 条与 1981 决议；
3. **能否用于这个日期和场景** —— 直接调用 `AuthorityBasis.activeOn`，并另列备案证据状态。

与 #260 / #267 对齐的关键约定：

- 不建第二套授权查询。这里只产出**解释材料自身的授权结论**，与 `Organization.evaluateAuthority` 的组织授权结论按各自职责并存，调用方需要组合时以 #267 的统一入口为准。
- 采用三值认识逻辑：`established` / `negated` / `undetermined`，"尚未收到备案证据"不得塌缩为"发布机关无权"。
- 时间区间沿用 `AuthorityBasis.activeOn` 的半开区间语义，不另造日期谓词。

第一版验收范围：两高司法解释、行政登记规范、指导性案例裁判要点；批量规则入口留待原型验收后另接。
-/

namespace CnLaw.InterpretiveAuthority

open CnLaw.Interpretation

/-- 解释主体层级（与 AuthorityBasis.kind 正交：kind 说载体，IssuerTier 说主体） -/
inductive IssuerTier where
  | npcStanding
  | supremeCourt
  | supremeProcuratorate
  | stateCouncilDept
  | ruleMaker
  | localCourt
  | localProcuratorate
  | academic
  | privateParty
  deriving DecidableEq, Repr, Inhabited

/-- 解释事项：与主体配对决定权限，不重复载体分类 -/
inductive InterpretiveMatter where
  | statuteMeaning
  | trialApplication
  | procuratorateApplication
  | otherLawApplication
  | ruleMeaning
  | guidingPoint
  deriving DecidableEq, Repr, Inhabited

/-- 认识状态。沿用 #260 的三值语义：否定支配未知，未知不塌缩。 -/
inductive Finding where
  | established | negated | undetermined
  deriving DecidableEq, Repr, Inhabited

namespace Finding

def and : Finding → Finding → Finding
  | .negated, _ => .negated
  | _, .negated => .negated
  | .established, .established => .established
  | _, _ => .undetermined

end Finding

/-- 备案证据状态：与"机关有无权限"完全分离（《立法法》119 条、法发〔2021〕20号第 26 条） -/
inductive FilingStatus where
  | filed
  | withinWindow
  | missing
  | notApplicable
  deriving DecidableEq, Repr, Inhabited

/-- 无权的具体理由，便于分别返回 -/
inductive UnauthorizedReason where
  | incompetentIssuer
  | invalidProcedure
  | outsideEffectiveWindow
  | repealed
  deriving DecidableEq, Repr, Inhabited

/-- 授权结论：各轴分别返回，禁止把"备案待核"误作"机关无权" -/
inductive AuthorityFinding where
  | authorized
  | authorizedPendingFiling
  | unauthorized (reason : UnauthorizedReason)
  | pendingVerification
  deriving DecidableEq, Repr, Inhabited

/-- 效果等级：备案待核不改变效力，只改变证据状态 -/
inductive BindingEffect where
  | forceOfLaw
  | binding
  | mandatoryReference
  | domainBinding
  | persuasive
  | none
  deriving DecidableEq, Repr, Inhabited

/-- 程序要件：最高法依据法发〔2021〕20号修正文本第 4/6/25 条；
    最高检依其检察司法解释工作程序，第一版只保留同一组可机检标志，不混用文号。 -/
structure ProcedureMarks where
  passedJudicialCommittee : Bool := false
  publishedAsOfficialGazette : Bool := false
  documentNumber : String := ""
  numberMatchesForm : Bool := false
  formIsRecognized : Bool := false
  deriving DecidableEq, Repr, Inhabited

/-- 解释授权证据：直接挂载现有 AuthorityBasis，不复制 effectiveDate/endDate/scopeNote -/
structure InterpretiveAuthorization where
  basis : AuthorityBasis
  issuer : IssuerTier
  matter : InterpretiveMatter
  procedure : ProcedureMarks
  filing : FilingStatus
  issuerVerified : Finding := .undetermined
  textVerified : Finding := .undetermined
  factsVerified : Finding := .undetermined
  deriving DecidableEq, Repr, Inhabited

/-! ## 权限与程序 -/

/-- 机关—事项权限矩阵（《立法法》48、119 条；1981 决议第 1、3 条） -/
def competentOn (a : InterpretiveAuthorization) : Finding :=
  match a.issuer, a.matter with
  | .npcStanding, .statuteMeaning => .established
  | .supremeCourt, .trialApplication => .established
  | .supremeCourt, .guidingPoint => .established
  | .supremeProcuratorate, .procuratorateApplication => .established
  | .stateCouncilDept, .otherLawApplication => .established
  | .ruleMaker, .ruleMeaning => .established
  | _, _ => .negated

/-- 程序要件是否齐备 -/
def procedureOk (a : InterpretiveAuthorization) : Bool :=
  let p := a.procedure
  match a.matter with
  | .statuteMeaning => p.publishedAsOfficialGazette && p.formIsRecognized
  | .trialApplication | .procuratorateApplication =>
      p.passedJudicialCommittee && p.publishedAsOfficialGazette &&
      p.numberMatchesForm && p.formIsRecognized
  | .guidingPoint => p.passedJudicialCommittee && p.publishedAsOfficialGazette
  | .ruleMeaning | .otherLawApplication => p.numberMatchesForm

/-- 署名、文本、适用事实三轴核验：缺任一项即待核，材料保留 basis 出处 -/
def evidenceComplete (a : InterpretiveAuthorization) : Bool :=
  a.issuerVerified == .established &&
  a.textVerified == .established &&
  a.factsVerified == .established

/-! ## 主判定 -/

def authorize (a : InterpretiveAuthorization) (day : Nat) : AuthorityFinding :=
  if !evidenceComplete a then .pendingVerification
  else
    match competentOn a with
    | .negated => .unauthorized .incompetentIssuer
    | .undetermined => .pendingVerification
    | .established =>
        if !procedureOk a then .unauthorized .invalidProcedure
        else if a.basis.activeOn day = false then
          match a.basis.endDate with
          | some _ => .unauthorized .repealed
          | none => .unauthorized .outsideEffectiveWindow
        else
          match a.filing with
          | .filed | .notApplicable => .authorized
          | .withinWindow => .authorizedPendingFiling
          | .missing => .unauthorized .invalidProcedure

/-- 备案待核不改变效力等级 -/
def effectOf (a : InterpretiveAuthorization) : BindingEffect :=
  match a.matter with
  | .statuteMeaning => .forceOfLaw
  | .trialApplication | .procuratorateApplication | .ruleMeaning => .binding
  | .guidingPoint => .mandatoryReference
  | .otherLawApplication => .domainBinding

/-! ## 关键性质 -/

theorem local_court_never_authorized (a : InterpretiveAuthorization)
    (m : InterpretiveMatter) (f : FilingStatus)
    (_hC : a.issuer = .localCourt) :
    competentOn { a with issuer := .localCourt, matter := m, filing := f } = .negated := by
  cases m <;> rfl

theorem local_procuratorate_never_authorized (a : InterpretiveAuthorization)
    (m : InterpretiveMatter) (f : FilingStatus)
    (_hP : a.issuer = .localProcuratorate) :
    competentOn { a with issuer := .localProcuratorate, matter := m, filing := f } = .negated := by
  cases m <;> rfl

/-- 备案期内有权但待核 ≠ 机关无权 -/
theorem pending_filing_differs_from_incompetent
    (supreme localAuth : InterpretiveAuthorization) (day : Nat)
    (hs : supreme.issuer = .supremeCourt)
    (hm : supreme.matter = .trialApplication)
    (hproc : procedureOk supreme = true)
    (hact : supreme.basis.activeOn day = true)
    (hfil : supreme.filing = .withinWindow)
    (hev : evidenceComplete supreme = true)
    (hl : localAuth.issuer = .localCourt) :
    authorize supreme day = .authorizedPendingFiling ∧
    authorize localAuth day ≠ .authorizedPendingFiling := by
  constructor
  · simp [authorize, hm, hs, hproc, hact, hfil, hev, competentOn]
  · intro h
    have hc : competentOn localAuth = .negated := by
      unfold competentOn
      generalize hi : localAuth.issuer = issuer
      rw [hl] at hi
      subst hi
      cases localAuth.matter <;> rfl
    simp [authorize, hc] at h
    split at h <;> simp at h

theorem guidingPoint_not_forceOfLaw (a : InterpretiveAuthorization)
    (h : a.matter = .guidingPoint) :
    effectOf a ≠ .forceOfLaw := by
  simp [effectOf, h]

theorem inactive_basis_not_authorized (a : InterpretiveAuthorization) (day : Nat)
    (hact : a.basis.activeOn day = false) (hev : evidenceComplete a = true) :
    authorize a day ≠ .authorized := by
  rw [authorize]
  simp [hact, hev]
  cases competentOn a <;> simp
  by_cases hp : procedureOk a <;> simp [hp]
  cases a.basis.endDate <;> simp

end CnLaw.InterpretiveAuthority
