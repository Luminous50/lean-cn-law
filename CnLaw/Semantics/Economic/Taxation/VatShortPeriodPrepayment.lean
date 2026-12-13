import CnLaw.Kernel.LegalModel.Attributes
import CnLaw.Semantics.Economic.Taxation.VatFilingBaseline

/-! VAT Law arts. 30 para. 2, 31 and 38; implementing regulation arts. 45–46.
Only ordinary domestic periods on a confirmed civil-calendar short-cycle
schedule are computed. The
input is their confirmed period end, not the date of an individual sale.
No actual holiday-adjusted deadline, amount, or determination of lateness. -/
namespace CnLaw.Semantics.VatShortPeriodPrepayment
open VatFilingBaseline (Date daysInMonth eligible)

@[legal_model, legal_non_action] inductive Period where
  | tenDay | fifteenDay | outsideShortPeriods | unknown
  deriving DecidableEq, Repr

@[legal_model, legal_non_action] inductive PrepaymentRule where
  | confirmedOrdinary | specialOrOverlapping | unresolved
  deriving DecidableEq, Repr

@[legal_model] structure Deadlines where
  unadjustedPrepaymentLimit : Date
  unadjustedMonthlyFilingLimit : Date
  deriving DecidableEq, Repr

@[legal_model] def matchesPeriodEnd (p : Period) (d : Date) : Bool :=
  match p with
  | .tenDay => decide (d.day = 10 ∨ d.day = 20 ∨ d.day = daysInMonth d.year d.month)
  | .fifteenDay => decide (d.day = 15 ∨ d.day = daysInMonth d.year d.month)
  | .outsideShortPeriods | .unknown => false

@[legal_auxiliary "公历跨月构造，不产生法律义务"] private def nextMonthDay (d : Date) (day : Nat) : Date :=
  ⟨if d.month = 12 then d.year + 1 else d.year,
    if d.month = 12 then 1 else d.month + 1, day⟩

@[legal_auxiliary "公历短周期模型内部的五天日期运算，不产生法律义务"] private def plusFive (d : Date) : Date :=
  if d.day = daysInMonth d.year d.month then nextMonthDay d 5
  else {d with day := d.day + 5}

/-- 'Ordinary' means the caller resolved special and overlapping prepayment
rules. No result does not imply that no tax or prepayment is due. -/
@[legal_model] def assess (p : Period) (r : PrepaymentRule) (periodEnd : Date) : Option Deadlines :=
  if r = .confirmedOrdinary ∧ eligible periodEnd = true ∧ matchesPeriodEnd p periodEnd = true
  then some ⟨plusFive periodEnd, nextMonthDay periodEnd 15⟩
  else none

@[legal_source] def art30Para2Source : CnLaw.LawSource.SourceText :=
  ⟨⟨.registered "cn_05_067", "2024-12-25", ⟨30, 0⟩, "2"⟩,
    "纳税人以一个月或者一个季度为一个计税期间的，自期满之日起十五日内申报纳税；以十日或者十五日为一个计税期间的，自次月一日起十五日内申报纳税。"⟩
@[legal_source] def art31Para1Source : CnLaw.LawSource.SourceText :=
  ⟨⟨.registered "cn_05_067", "2024-12-25", ⟨31, 0⟩, "1"⟩,
    "纳税人以十日或者十五日为一个计税期间的，应当自期满之日起五日内预缴税款。"⟩
@[legal_source] def art31Para2Source : CnLaw.LawSource.SourceText :=
  ⟨⟨.registered "cn_05_067", "2024-12-25", ⟨31, 0⟩, "2"⟩,
    "法律、行政法规对纳税人预缴税款另有规定的，从其规定。"⟩
@[legal_model] def baselineBinding : CnLaw.LegalModel (Period → PrepaymentRule → Date → Option Deadlines) :=
  ⟨{ source := art31Para1Source, methods := [.literal, .systematic]
     supporting := [⟨art30Para2Source, .relatedProvision, "区分预缴与申报。"⟩, ⟨art31Para2Source, .relatedProvision, "保留特别规则优先。"⟩]
     conclusion := "普通短期周期预缴基准为期满后第五日；次月申报另列。"
     scopeNote := "未顺延截止日；公历短周期由调用方核实，专项或交叉规则不计算。" }, assess⟩


@[legal_model] def periodTerms : CnLaw.LegalModel (List Period) :=
  ⟨{ source := art31Para1Source, methods := [.literal]
     conclusion := "将适用条文中的明确词组关联至本专题相应类别。"
     scopeNote := "仅为术语和范围映射；不从词组推断个案事实或批准手续。" },
    [.tenDay, .fifteenDay]⟩

@[legal_model] def periodTermsMapping : CnLaw.LegalModel.EnumerationMapping periodTerms :=
  { entries := [("十日", [.tenDay]),
      ("十五日", [.fifteenDay])]
    termsPresent := by decide
    distinctTerms := by decide
    distinctValues := by decide
    complete := by decide }

@[legal_model] def prepaymentRuleTerms : CnLaw.LegalModel (List PrepaymentRule) :=
  ⟨{ source := art31Para2Source, methods := [.literal]
     conclusion := "将适用条文中的明确词组关联至本专题相应类别。"
     scopeNote := "仅为术语和范围映射；不从词组推断个案事实或批准手续。" },
    [.specialOrOverlapping]⟩

@[legal_model] def prepaymentRuleTermsMapping : CnLaw.LegalModel.EnumerationMapping prepaymentRuleTerms :=
  { entries := [("另有规定", [.specialOrOverlapping])]
    termsPresent := by decide
    distinctTerms := by decide
    distinctValues := by decide
    complete := by decide }

attribute [legal_auxiliary "本切片范围外的技术状态，不单列月、季或按次纳税规则"] Period.outsideShortPeriods
attribute [legal_auxiliary "计税期间待核的技术状态"] Period.unknown
attribute [legal_auxiliary "确认没有专项覆盖后的技术输入，不是条文第二款明列的其他规则"] PrepaymentRule.confirmedOrdinary
attribute [legal_auxiliary "专项或重叠规则是否适用未查明，不是法定预缴类别"] PrepaymentRule.unresolved

theorem accepted_iff (p : Period) (r : PrepaymentRule) (d : Date) :
    (assess p r d).isSome = true ↔
      r = .confirmedOrdinary ∧ eligible d = true ∧ matchesPeriodEnd p d = true := by
  simp [assess]

theorem no_default_when_special (p : Period) (d : Date) :
    assess p .specialOrOverlapping d = none := by simp [assess]

theorem unresolved_rule_refused (p : Period) (d : Date) :
    assess p .unresolved d = none := by simp [assess]

theorem outside_short_periods_refused (r : PrepaymentRule) (d : Date) :
    assess .outsideShortPeriods r d = none := by simp [assess, matchesPeriodEnd]

theorem unknown_period_refused (r : PrepaymentRule) (d : Date) :
    assess .unknown r d = none := by simp [assess, matchesPeriodEnd]

theorem invalid_end_refused (p : Period) (r : PrepaymentRule) (d : Date)
    (h : eligible d = false) : assess p r d = none := by simp [assess, h]

theorem accepted_deadlines (p : Period) (r : PrepaymentRule) (d : Date) (out : Deadlines)
    (h : assess p r d = some out) :
    out = ⟨plusFive d, nextMonthDay d 15⟩ := by
  unfold assess at h
  split at h
  · exact (Option.some.inj h).symm
  · contradiction

theorem month_end_prepaid_day_five (p : Period) (r : PrepaymentRule) (d : Date)
    (out : Deadlines) (h : assess p r d = some out)
    (last : d.day = daysInMonth d.year d.month) :
    out.unadjustedPrepaymentLimit = nextMonthDay d 5 := by
  rw [accepted_deadlines p r d out h]
  simp [plusFive, last]

theorem intra_month_prepaid_after_five (p : Period) (r : PrepaymentRule) (d : Date)
    (out : Deadlines) (h : assess p r d = some out)
    (notLast : d.day ≠ daysInMonth d.year d.month) :
    out.unadjustedPrepaymentLimit = {d with day := d.day + 5} := by
  rw [accepted_deadlines p r d out h]
  simp [plusFive, notLast]

theorem filing_baseline_fifteen (p : Period) (r : PrepaymentRule) (d : Date) (out : Deadlines)
    (h : assess p r d = some out) :
    out.unadjustedMonthlyFilingLimit = nextMonthDay d 15 := by
  rw [accepted_deadlines p r d out h]

theorem december_period_end (p : Period) (r : PrepaymentRule) (y : Nat)
    (out : Deadlines) (h : assess p r ⟨y, 12, 31⟩ = some out) :
    out = ⟨⟨y + 1, 1, 5⟩, ⟨y + 1, 1, 15⟩⟩ := by
  rw [accepted_deadlines p r ⟨y, 12, 31⟩ out h]
  simp [plusFive, daysInMonth, nextMonthDay]

theorem may_not_confuse_payment_and_filing (p : Period) (r : PrepaymentRule) (d : Date)
    (out : Deadlines) (h : assess p r d = some out) :
    out.unadjustedPrepaymentLimit ≠ out.unadjustedMonthlyFilingLimit := by
  rw [accepted_deadlines p r d out h]
  simp only [plusFive]
  split
  · intro eq
    cases (congrArg Date.day eq)
  · intro eq
    have eqM := congrArg Date.month eq
    simp only [nextMonthDay] at eqM
    split at eqM <;> omega

example : assess .tenDay .confirmedOrdinary ⟨2026, 2, 10⟩ =
    some ⟨⟨2026, 2, 15⟩, ⟨2026, 3, 15⟩⟩ := by decide
example : assess .tenDay .confirmedOrdinary ⟨2026, 2, 20⟩ =
    some ⟨⟨2026, 2, 25⟩, ⟨2026, 3, 15⟩⟩ := by decide
example : assess .fifteenDay .confirmedOrdinary ⟨2026, 2, 15⟩ =
    some ⟨⟨2026, 2, 20⟩, ⟨2026, 3, 15⟩⟩ := by decide
example : assess .fifteenDay .confirmedOrdinary ⟨2026, 2, 28⟩ =
    some ⟨⟨2026, 3, 5⟩, ⟨2026, 3, 15⟩⟩ := by decide
example : assess .fifteenDay .confirmedOrdinary ⟨2028, 2, 29⟩ =
    some ⟨⟨2028, 3, 5⟩, ⟨2028, 3, 15⟩⟩ := by decide
example : assess .tenDay .confirmedOrdinary ⟨2026, 12, 31⟩ =
    some ⟨⟨2027, 1, 5⟩, ⟨2027, 1, 15⟩⟩ := by decide
example : assess .tenDay .confirmedOrdinary ⟨2025, 12, 31⟩ = none := by decide
example : assess .tenDay .confirmedOrdinary ⟨2026, 4, 31⟩ = none := by decide
example : assess .tenDay .confirmedOrdinary ⟨2100, 2, 29⟩ = none := by decide
example : assess .fifteenDay .confirmedOrdinary ⟨2026, 5, 20⟩ = none := by decide
example : assess .tenDay .confirmedOrdinary ⟨2026, 5, 15⟩ = none := by decide
example : assess .tenDay .specialOrOverlapping ⟨2026, 5, 31⟩ = none := by decide
example : assess .fifteenDay .unresolved ⟨2026, 5, 31⟩ = none := by decide
example : assess .outsideShortPeriods .confirmedOrdinary ⟨2026, 5, 31⟩ = none := by decide

end CnLaw.Semantics.VatShortPeriodPrepayment
