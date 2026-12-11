import CnLaw.Kernel.InterpretiveAuthority

/-! v3 回归：出处字段约束、发布/施行/备案分离、Candidate 组合入口。 -/
namespace CnLaw.AuthorityTests

open CnLaw.Interpretation
open CnLaw.InterpretiveAuthority

private def verified (b : AuthorityBasis) (iss : IssuerTier) (m : InterpretiveMatter)
    (p : ProcedureMarks) (pub : PublicationRecord) (sc : ScopeInput) : InterpretiveAuthorization :=
  { basis := b, issuer := iss, matter := m, procedure := p, publication := pub, scope := sc
    issuerVerified := .established, textVerified := .established, factsVerified := .established }

-- 法释〔2025〕12号：2025-08-01 发布，2025-09-01 施行；备案自发布起 30 日，deadline=20250831
private def spcBasis : AuthorityBasis :=
  { kind := .judicialInterpretation, sourceTitle := "劳动争议解释（二）"
    documentNumber := "法释〔2025〕12号", effectiveDate := some 20250901 }
private def spcProc : ProcedureMarks :=
  { passedJudicialCommittee := true, publishedAsOfficialGazette := true
    documentNumber := "法释〔2025〕12号", documentNumberIssuer := some .supremeCourt,
    numberMatchesForm := true, formIsRecognized := true }
private def spcPubWith (e : Option Nat) : PublicationRecord :=
  { publishedOn := 20250801, effectiveOn := 20250901, filingDeadlineOn := 20250831, evidenceKnownOn := e }

-- 场景 1：三轴分离 —— 9/2 已过发布后 30 日窗口，不能仍按期内
private def scJudgment := verified spcBasis .supremeCourt .trialApplication spcProc (spcPubWith (some 20250820)) {}
example : authorize scJudgment 20250902 = .authorized := by decide
example : filingStateAt scJudgment 20250902 = .evidenceFiled := by decide
example : authorize scJudgment 20250815 = .unauthorized .beforeEffective := by decide

-- 场景 1a【维护者反例】：证据 8/20 可知，查询 8/10 → 尚未取得证据，不得返回 evidenceFiled
example : filingStateAt scJudgment 20250810 = .withinWindowNoEvidence := by decide

-- 场景 1b【维护者反例】：证据 9/3 可知，查询 9/4 → 已取得证据但晚获知，不得返回 overdueNoEvidence
private def scLateEvidence := verified spcBasis .supremeCourt .trialApplication spcProc
  { publishedOn := 20250801, effectiveOn := 20250901, filingDeadlineOn := 20250831, evidenceKnownOn := some 20250903 } {}
example : filingStateAt scLateEvidence 20250904 = .evidenceAvailableUnknownTiming := by decide
example : authorize scLateEvidence 20250904 = .authorizedPendingFiling := by decide

private def scOverdue := verified spcBasis .supremeCourt .trialApplication spcProc (spcPubWith none) {}
example : filingStateAt scOverdue 20250902 = .overdueNoEvidence := by decide
example : authorize scOverdue 20250902 = .authorizedPendingFiling := by decide
example : effectOf scOverdue (authorize scOverdue 20250902) = .binding := by decide

private def scWithin := verified spcBasis .supremeCourt .trialApplication spcProc
  { publishedOn := 20250901, effectiveOn := 20250901, filingDeadlineOn := 20250930, evidenceKnownOn := none } {}
example : authorize scWithin 20250902 = .authorizedPendingFiling := by decide

-- 场景 2【反例 A】：载体换成草案 → 不得同一结果
private def draftCarrier : InterpretiveAuthorization :=
  { scJudgment with basis := { spcBasis with kind := .counterfactualOrDraft } }
example : authorize draftCarrier 20250902 = .unauthorized .carrierMismatch := by decide
example : effectOf draftCarrier (authorize draftCarrier 20250902) = .none := by decide

-- 场景 3【反例 B】：最高法样本填最高检文号 → 不得同一结果
private def wrongDoc : InterpretiveAuthorization :=
  { scJudgment with procedure := { spcProc with documentNumber := "高检发释字〔2021〕1号" } }
example : authorize wrongDoc 20250902 = .unauthorized .documentNumberMismatch := by decide

-- 场景 4：最高检解释（文号与机关匹配）
private def sppBasis : AuthorityBasis :=
  { kind := .judicialInterpretation, sourceTitle := "检察司法解释"
    documentNumber := "高检发释字〔2021〕1号", effectiveDate := some 20210801 }
private def sppProc : ProcedureMarks :=
  { passedJudicialCommittee := true, publishedAsOfficialGazette := true
    documentNumber := "高检发释字〔2021〕1号", documentNumberIssuer := some .supremeProcuratorate,
    numberMatchesForm := true, formIsRecognized := true }
private def sppJudgment := verified sppBasis .supremeProcuratorate .procuratorateApplication sppProc
  { publishedOn := 20210626, effectiveOn := 20210801, filingDeadlineOn := 20210726, evidenceKnownOn := none } {}
example : authorize sppJudgment 20260802 = .authorizedPendingFiling := by decide

-- 场景 5：登记规范须登记程序适用域输入
private def samrBasis : AuthorityBasis :=
  { kind := .adminNormative, sourceTitle := "经营主体登记提交材料规范（2026年版）附件2"
    documentNumber := "国市监注发〔2026〕5号", effectiveDate := some 20260501
    scopeNote := "市场监管登记程序" }
private def samrProc : ProcedureMarks :=
  { documentNumber := "国市监注发〔2026〕5号", documentNumberIssuer := some .stateCouncilDept,
    numberMatchesForm := true }
private def samrPub : PublicationRecord :=
  { publishedOn := 20260106, effectiveOn := 20260501, filingDeadlineOn := 20260205, evidenceKnownOn := none }
private def samrOK := verified samrBasis .stateCouncilDept .otherLawApplication samrProc samrPub
  { registrationProcedure := true }
private def samrNoScope := verified samrBasis .stateCouncilDept .otherLawApplication samrProc samrPub {}
example : authorize samrOK 20260502 = .authorized := by decide
example : authorize samrNoScope 20260502 = .pendingVerification := by decide
example : effectOf samrNoScope (authorize samrNoScope 20260502) = .none := by decide

-- 场景 6：指导性案例须类案事实 + 业务范围
private def guideBasis : AuthorityBasis :=
  { kind := .guidingCase, sourceTitle := "指导案例24号", documentNumber := "指导案例24号", effectiveDate := some 20140101 }
private def guideProc : ProcedureMarks :=
  { passedJudicialCommittee := true, publishedAsOfficialGazette := true
    documentNumber := "指导案例24号", documentNumberIssuer := some .supremeCourt
    numberMatchesForm := true }
private def guidePub : PublicationRecord :=
  { publishedOn := 20140101, effectiveOn := 20140101, filingDeadlineOn := 20140131, evidenceKnownOn := none }
private def guideOK := verified guideBasis .supremeCourt .guidingPoint guideProc guidePub
  { verifiedClassCase := true, businessCovered := true }
private def guideNoScope := verified guideBasis .supremeCourt .guidingPoint guideProc guidePub
  { verifiedClassCase := true, businessCovered := false }
example : authorize guideOK 20150101 = .authorized := by decide
example : effectOf guideOK (authorize guideOK 20150101) = .mandatoryReference := by decide
example : authorize guideNoScope 20150101 = .pendingVerification := by decide
example : bindingForConclusion guideOK 20150101 = false := by decide

-- 场景 7【#239 组合入口】：劳动续签 Candidate 受授权结论约束
private def laborCandidate : Candidate Bool :=
  { id := "art14-renew", provisionId := "劳动合同法第14条第2款第3项"
    methods := [.systematic], basis := spcBasis, status := .activeAuthoritative
    applies := fun _ => True, holds := fun x => x }
private def authorizedLabor : AuthorizedCandidate Bool :=
  { authorization := scJudgment, candidate := laborCandidate }
private def draftLabor : AuthorizedCandidate Bool :=
  { authorization := draftCarrier, candidate := laborCandidate }
example : effectOf scJudgment (authorize scJudgment 20250902) = .binding := by decide
example : bindingForConclusion scJudgment 20250902 = true := by decide
example : authorizedLabor.authorizedForConclusion 20250902 = true := by decide
example : draftLabor.authorizedForConclusion 20250902 = false := by decide
private theorem candidateEligible : laborCandidate.eligibleAt 20250902 true := by
  simp [Candidate.eligibleAt, Candidate.isCurrent, CandidateStatus.inCurrentRuleSet,
        AuthorityBasis.activeOn, laborCandidate, spcBasis]

example : authorizedLabor.eligibleAt 20250902 true := by
  constructor
  · rfl
  constructor
  · exact candidateEligible
  · change bindingForConclusion authorizedLabor.authorization 20250902 = true
    exact by decide

-- 场景 7a【维护者反例】：核准依据绑定到被审查候选 —— 混配不同依据不得通过
private def mixedBasisCandidate : Candidate Bool :=
  { id := "art14-renew-mixed", provisionId := "劳动合同法第14条第2款第3项"
    methods := [.systematic]
    basis := { kind := .counterfactualOrDraft, sourceTitle := "另一标题的草案"
               documentNumber := "草案〔2026〕1号", effectiveDate := some 20250101 }
    status := .activeAuthoritative
    applies := fun _ => True, holds := fun x => x }
private def mixedBasisLabor : AuthorizedCandidate Bool :=
  { authorization := scJudgment, candidate := mixedBasisCandidate }
example : mixedBasisLabor.authorizedForConclusion 20250902 = false := by decide
example : ¬ mixedBasisLabor.eligibleAt 20250902 true := by
  intro h
  have hne : mixedBasisLabor.candidate.basis ≠ mixedBasisLabor.authorization.basis := by decide
  exact hne h.1

example : AuthorizedConclusionAt [authorizedLabor] 20250902 true True := by
  constructor
  · refine ⟨authorizedLabor, by simp, ?_, ?_⟩
    · change bindingForConclusion authorizedLabor.authorization 20250902 = true
      exact by decide
    · exact candidateEligible
  · intro ac hmem _ helig
    simp only [List.mem_singleton] at hmem
    subst hmem
    change (laborCandidate.holds true) ↔ True
    simp [laborCandidate]

-- 场景 8：地方审判机关意见 → 无权
private def localBasis : AuthorityBasis :=
  { kind := .judicialInterpretation, sourceTitle := "某高院劳动争议指导意见", effectiveDate := some 20250101
    documentNumber := "法释〔2025〕1号" }
private def localJudgment := verified localBasis .localCourt .trialApplication spcProc
  { publishedOn := 20250101, effectiveOn := 20250101, filingDeadlineOn := 20250131, evidenceKnownOn := none } {}
example : authorize localJudgment 20250101 = .unauthorized .incompetentIssuer := by decide

end CnLaw.AuthorityTests

/-- 统一入口：非零退出码表示核对失败。 -/
def main : IO UInt32 := do
  IO.println "interpretive authority regression v3: all examples compiled and proved"
  return 0
