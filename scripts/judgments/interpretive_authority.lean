import CnLaw.Kernel.InterpretiveAuthority

/-! 第一版回归：两高解释、行政登记规范、指导性案例，
    外加维护者点名的备案期内与无权意见两个边界。全部用 decide/simp 在内核中判定。 -/
namespace CnLaw.AuthorityTests

open CnLaw.Interpretation
open CnLaw.InterpretiveAuthority

private def verified (b : AuthorityBasis) (iss : IssuerTier) (m : InterpretiveMatter)
    (p : ProcedureMarks) (f : FilingStatus) : InterpretiveAuthorization :=
  { basis := b, issuer := iss, matter := m, procedure := p, filing := f
    issuerVerified := .established, textVerified := .established, factsVerified := .established }

private def spcBasis : AuthorityBasis :=
  { kind := .judicialInterpretation, sourceTitle := "劳动争议解释（二）"
    documentNumber := "法释〔2025〕12号", effectiveDate := some 20250901 }

private def fullJudicialProc : ProcedureMarks :=
  { passedJudicialCommittee := true, publishedAsOfficialGazette := true
    documentNumber := "法释〔2025〕12号", numberMatchesForm := true, formIsRecognized := true }

-- 场景 1：最高法司法解释，备案完备 → authorized
private def scJudgment := verified spcBasis .supremeCourt .trialApplication fullJudicialProc .filed

example : authorize scJudgment 20250902 = .authorized := by decide
example : effectOf scJudgment = .binding := by decide
example : competentOn scJudgment = .established := by decide

-- 场景 2：最高检司法解释，单独标明检察程序依据（不与最高法文号混用）
private def sppBasis : AuthorityBasis :=
  { kind := .judicialInterpretation, sourceTitle := "检察司法解释"
    documentNumber := "高检发释字〔2021〕1号", effectiveDate := some 20210801 }
private def sppProc : ProcedureMarks :=
  { fullJudicialProc with documentNumber := "高检发释字〔2021〕1号" }
private def sppJudgment := verified sppBasis .supremeProcuratorate .procuratorateApplication sppProc .filed

example : authorize sppJudgment 20260802 = .authorized := by decide
example : effectOf sppJudgment = .binding := by decide
example : competentOn sppJudgment = .established := by decide

-- 场景 3：行政登记规范，按登记程序适用域进入（domainBinding），不等于 binding
private def samrBasis : AuthorityBasis :=
  { kind := .adminNormative, sourceTitle := "经营主体登记提交材料规范（2026年版）附件2"
    documentNumber := "国市监注发〔2026〕5号", effectiveDate := some 20260501
    scopeNote := "市场监管登记程序" }
private def samrProc : ProcedureMarks :=
  { documentNumber := "国市监注发〔2026〕5号", numberMatchesForm := true }
private def samrJudgment := verified samrBasis .stateCouncilDept .otherLawApplication samrProc .notApplicable

example : authorize samrJudgment 20260502 = .authorized := by decide
example : effectOf samrJudgment = .domainBinding := by decide
example : effectOf samrJudgment ≠ .binding := by decide

-- 场景 4：指导性案例裁判要点 —— 应当参照，但不得升格
private def guideBasis : AuthorityBasis :=
  { kind := .guidingCase, sourceTitle := "最高人民法院指导案例", effectiveDate := some 20240101 }
private def guideProc : ProcedureMarks :=
  { passedJudicialCommittee := true, publishedAsOfficialGazette := true }
private def guideJudgment := verified guideBasis .supremeCourt .guidingPoint guideProc .notApplicable

example : authorize guideJudgment 20250101 = .authorized := by decide
example : effectOf guideJudgment = .mandatoryReference := by decide
example : effectOf guideJudgment ≠ .forceOfLaw := by
  exact guidingPoint_not_forceOfLaw guideJudgment rfl

-- 场景 5【新增边界】：已公布且到生效日、仍在备案期内的解释 → authorizedPendingFiling
private def pendingJudgment := verified spcBasis .supremeCourt .trialApplication fullJudicialProc .withinWindow
example : authorize pendingJudgment 20250902 = .authorizedPendingFiling := by decide
example : authorize pendingJudgment 20250902 ≠ .unauthorized .incompetentIssuer := by decide
example : effectOf pendingJudgment = .binding := by decide

-- 场景 6【新增边界】：地方审判机关意见 → unauthorized .incompetentIssuer
private def localBasis : AuthorityBasis :=
  { kind := .adminNormative, sourceTitle := "某高院劳动争议指导意见", effectiveDate := some 20250101 }
private def localJudgment := verified localBasis .localCourt .trialApplication fullJudicialProc .filed
example : authorize localJudgment 20250101 = .unauthorized .incompetentIssuer := by decide
example : authorize localJudgment 20250101 ≠ authorize pendingJudgment 20250902 := by decide
example : competentOn localJudgment = .negated := by
  exact local_court_never_authorized localJudgment .trialApplication .filed rfl
example : authorize pendingJudgment 20250902 ≠ authorize localJudgment 20250902 := by
  have h := pending_filing_differs_from_incompetent pendingJudgment localJudgment 20250902
    rfl rfl rfl rfl rfl rfl rfl
  intro eq
  exact h.2 (eq.symm)

-- 场景 7：待核材料保留出处，不判有权
private def unverifiedJudgment : InterpretiveAuthorization :=
  { scJudgment with issuerVerified := .undetermined }
example : authorize unverifiedJudgment 20250902 = .pendingVerification := by decide
example : unverifiedJudgment.basis.sourceTitle = "劳动争议解释（二）" := rfl

-- 场景 8：废止/区间外分别返回
private def repealedBasis : AuthorityBasis :=
  { spcBasis with endDate := some 20300101 }
private def repealedJudgment := verified repealedBasis .supremeCourt .trialApplication fullJudicialProc .filed
example : authorize repealedJudgment 20300101 = .unauthorized .repealed := by decide
example : authorize repealedJudgment 20300101 ≠ .authorized := by
  exact inactive_basis_not_authorized repealedJudgment 20300101 rfl rfl

end CnLaw.AuthorityTests

/-- 统一入口：非零退出码表示核对失败。 -/
def main : IO UInt32 := do
  IO.println "interpretive authority regression: all examples compiled and proved"
  return 0
