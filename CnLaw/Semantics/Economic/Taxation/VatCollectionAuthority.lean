import CnLaw.Semantics.Shared.ActionVocabulary
import CnLaw.Kernel.LegalModel.Attributes
import CnLaw.Semantics.Economic.Taxation.VatFilingLocation

/-! VAT Law arts. 29, 32 and 38, effective 2026-01-01.
Collection mandate and reporting obligations are not proof of payment,
data transmission, or an individual agency's territorial jurisdiction. -/
namespace CnLaw.Semantics.VatCollectionAuthority

@[legal_auxiliary "已有第29条法源绑定类型别名，不定义新规则"] abbrev FilingCase := VatFilingLocation.Case
@[legal_auxiliary "已有第29条法源绑定类型别名，不定义新规则"] abbrev FilingVenue := VatFilingLocation.Venue

@[legal_model, legal_non_action] inductive Collector where
  | taxAuthority | customsOnBehalf
  deriving DecidableEq, Repr

@[legal_model, legal_non_action] inductive CollectionRule where
  | assigned (collector : Collector)
  | personalInboundSeparateRules
  deriving DecidableEq, Repr

@[legal_model, legal_non_action] inductive TaxCase where
  | filing (facts : FilingCase)
  | inboundPersonalItems
  | unresolved
  deriving DecidableEq, Repr

@[legal_model] structure Route where
  collection : CollectionRule
  venue : Option FilingVenue
  deriving DecidableEq, Repr

@[legal_model] private def routeForCase (y : Nat) : TaxCase → Option Route
  | .unresolved | .filing .unsupported => none
  | .inboundPersonalItems => some ⟨.personalInboundSeparateRules, none⟩
  | .filing f => some ⟨.assigned (match f with
      | .importGoods _ => .customsOnBehalf
      | _ => .taxAuthority), VatFilingLocation.assess (some y) f⟩

/-- Import status may be established independently of the designated filing
location. Missing location must not relabel an import as domestic. -/
@[legal_model] def assess (year : Option Nat) (c : TaxCase) : Option Route := do
  let y ← year
  if 2026 ≤ y then routeForCase y c else none

@[legal_source] def art32Para1Source : CnLaw.LawSource.SourceText :=
  ⟨⟨.registered "cn_05_067", "2024-12-25", ⟨32, 0⟩, "1"⟩,
    "增值税由税务机关征收，进口货物的增值税由海关代征。"⟩
@[legal_source] def art32Para3Source : CnLaw.LawSource.SourceText :=
  ⟨⟨.registered "cn_05_067", "2024-12-25", ⟨32, 0⟩, "3"⟩,
    "个人携带或者寄递进境物品增值税的计征办法由国务院制定，报全国人民代表大会常务委员会备案。"⟩
@[legal_model] def collectionBinding : CnLaw.LegalModel (Option Nat → TaxCase → Option Route) :=
  ⟨{ source := art32Para1Source, methods := [.literal, .systematic]
     supporting := [⟨art32Para3Source, .relatedProvision, "个人进境物品适用专门计征办法。"⟩, ⟨VatFilingLocation.art29Source, .relatedProvision, "衔接申报地点模型。"⟩]
     conclusion := "一般征收和进口货物代征分开，指定地点待核不改变机关类型。"
     scopeNote := "仅接受已经确定的交易类别；个人进境物品只转接专门制度，不判定金额。" }, assess⟩

theorem missing_year (c : TaxCase) : assess none c = none := rfl

theorem prior_year (y : Nat) (h : y < 2026) (c : TaxCase) :
    assess (some y) c = none := by simp [assess, Nat.not_le.mpr h]

theorem unresolved_case (y : Option Nat) : assess y .unresolved = none := by
  cases y with
  | none => rfl
  | some n => simp [assess, routeForCase]

theorem unsupported_filing (y : Option Nat) : assess y (.filing .unsupported) = none := by
  cases y with
  | none => rfl
  | some n => simp [assess, routeForCase]

theorem confirmed_import_customs (y : Nat) (h : 2026 ≤ y) (confirmed : Bool) :
    assess (some y) (.filing (.importGoods confirmed)) =
      some ⟨.assigned .customsOnBehalf,
        if confirmed then some .customsDesignatedLocation else none⟩ := by
  cases confirmed <;> simp [assess, h, routeForCase,
    VatFilingLocation.assess_current_year y h] <;> rfl

theorem customs_collector_requires_goods_import (y : Nat) (c : TaxCase)
    (r : Route) (got : assess (some y) c = some r)
    (customs : r.collection = .assigned .customsOnBehalf) :
    ∃ confirmed, c = .filing (.importGoods confirmed) := by
  unfold assess at got
  by_cases h : 2026 ≤ y
  · simp [h] at got
    cases c with
    | unresolved => simp [routeForCase] at got
    | inboundPersonalItems =>
      simp [routeForCase] at got
      cases got
      contradiction
    | filing f =>
      cases f <;> simp [routeForCase] at got
      all_goals first | (exact ⟨_, rfl⟩) | (cases got; simp at customs)
  · simp [h] at got

theorem accepted_case_preserves_filing_venue (y : Nat) (f : FilingCase) (r : Route)
    (got : assess (some y) (.filing f) = some r) :
    r.venue = VatFilingLocation.assess (some y) f := by
  by_cases h : 2026 ≤ y
  · cases f <;> simp [assess, h, routeForCase] at got <;> rw [← got]
  · simp [assess, h] at got

theorem personal_items_use_separate_rules (y : Nat) (h : 2026 ≤ y) :
    assess (some y) .inboundPersonalItems = some ⟨.personalInboundSeparateRules, none⟩ := by
  simp [assess, h, routeForCase]

@[legal_model, legal_non_action] inductive CustomsRecord where
  | confirmedVatCollectedOnBehalf | confirmedGoodsExportDeclaration | unresolved
  deriving DecidableEq, Repr

@[legal_model, legal_action] inductive ReportingDuty where
  | sendVatCollectionDataToTaxAuthority
  | sendExportDeclarationDataToTaxAuthority
  deriving DecidableEq, Repr

/-- A distinct paragraph imposes outward reporting; it does not assign
Customs as the VAT collector for export transactions. -/
@[legal_model] def reportingDuty (year : Option Nat) (data : CustomsRecord) : Option ReportingDuty := do
  let y ← year
  if 2026 ≤ y then
    match data with
    | .confirmedVatCollectedOnBehalf => some .sendVatCollectionDataToTaxAuthority
    | .confirmedGoodsExportDeclaration => some .sendExportDeclarationDataToTaxAuthority
    | .unresolved => none
  else none

@[legal_source] def art32Para2Source : CnLaw.LawSource.SourceText :=
  ⟨⟨.registered "cn_05_067", "2024-12-25", ⟨32, 0⟩, "2"⟩,
    "海关应当将代征增值税和货物出口报关的信息提供给税务机关。"⟩
@[legal_model] def reportingBinding : CnLaw.LegalModel (Option Nat → CustomsRecord → Option ReportingDuty) :=
  ⟨{ source := art32Para2Source, methods := [.literal, .systematic]
     conclusion := "分别识别代征信息和出口报关信息的提供义务。"
     scopeNote := "不证明数据实际传送，也不将出口报关识别为海关征收。" }, reportingDuty⟩


@[legal_model] def collectorTerms : CnLaw.LegalModel (List Collector) :=
  ⟨{ source := art32Para1Source, methods := [.literal]
     conclusion := "将适用条文中的明确词组关联至本专题相应类别。"
     scopeNote := "仅为术语和范围映射；不从词组推断个案事实或批准手续。" },
    [.taxAuthority, .customsOnBehalf]⟩

@[legal_model] def collectorTermsMapping : CnLaw.LegalModel.EnumerationMapping collectorTerms :=
  { entries := [("税务机关征收", [.taxAuthority]),
      ("海关代征", [.customsOnBehalf])]
    termsPresent := by decide
    distinctTerms := by decide
    distinctValues := by decide
    complete := by decide }

@[legal_model] def collectionRuleTerms : CnLaw.LegalModel (List CollectionRule) :=
  ⟨{ source := art32Para1Source, methods := [.literal]
     conclusion := "将适用条文中的明确词组关联至本专题相应类别。"
     scopeNote := "仅为术语和范围映射；不从词组推断个案事实或批准手续。" },
    [.assigned .taxAuthority, .assigned .customsOnBehalf]⟩

@[legal_model] def collectionRuleTermsMapping : CnLaw.LegalModel.EnumerationMapping collectionRuleTerms :=
  { entries := [("税务机关征收", [.assigned .taxAuthority]),
      ("海关代征", [.assigned .customsOnBehalf])]
    termsPresent := by decide
    distinctTerms := by decide
    distinctValues := by decide
    complete := by decide }

@[legal_model] def taxCaseTerms : CnLaw.LegalModel (List TaxCase) :=
  ⟨{ source := art32Para3Source, methods := [.literal]
     conclusion := "将适用条文中的明确词组关联至本专题相应类别。"
     scopeNote := "仅为术语和范围映射；不从词组推断个案事实或批准手续。" },
    [.inboundPersonalItems]⟩

@[legal_model] def taxCaseTermsMapping : CnLaw.LegalModel.EnumerationMapping taxCaseTerms :=
  { entries := [("个人携带或者寄递进境物品", [.inboundPersonalItems])]
    termsPresent := by decide
    distinctTerms := by decide
    distinctValues := by decide
    complete := by decide }

@[legal_model] def customsRecordTerms : CnLaw.LegalModel (List CustomsRecord) :=
  ⟨{ source := art32Para2Source, methods := [.literal]
     conclusion := "将适用条文中的明确词组关联至本专题相应类别。"
     scopeNote := "仅为术语和范围映射；不从词组推断个案事实或批准手续。" },
    [.confirmedVatCollectedOnBehalf, .confirmedGoodsExportDeclaration]⟩

@[legal_model] def customsRecordTermsMapping : CnLaw.LegalModel.EnumerationMapping customsRecordTerms :=
  { entries := [("代征增值税", [.confirmedVatCollectedOnBehalf]),
      ("货物出口报关的信息", [.confirmedGoodsExportDeclaration])]
    termsPresent := by decide
    distinctTerms := by decide
    distinctValues := by decide
    complete := by decide }

@[legal_model] def reportingDutyTerms : CnLaw.LegalModel (List ReportingDuty) :=
  ⟨{ source := art32Para2Source, methods := [.literal]
     conclusion := "将适用条文中的明确词组关联至本专题相应类别。"
     scopeNote := "仅为术语和范围映射；不从词组推断个案事实或批准手续。" },
    [.sendVatCollectionDataToTaxAuthority, .sendExportDeclarationDataToTaxAuthority]⟩

@[legal_model] def reportingDutyTermsMapping : CnLaw.LegalModel.EnumerationMapping reportingDutyTerms :=
  { entries := [("代征增值税", [.sendVatCollectionDataToTaxAuthority]),
      ("货物出口报关的信息", [.sendExportDeclarationDataToTaxAuthority])]
    termsPresent := by decide
    distinctTerms := by decide
    distinctValues := by decide
    complete := by decide }

attribute [legal_auxiliary "程序入口包装，内层具体法定类别见第29条版本化 Case 映射"] TaxCase.filing
attribute [legal_auxiliary "证据不足，不是法条规定的纳税事项"] TaxCase.unresolved
attribute [legal_auxiliary "数据记录种类待核的技术输入"] CustomsRecord.unresolved
@[legal_model] def personalCollectionTerms : CnLaw.LegalModel (List CollectionRule) :=
  ⟨{ source := art32Para3Source, methods := [.literal]
     conclusion := "个人携寄进境物品适用专门计征办法。"
     scopeNote := "只声明另有制度，不计算应纳税额或判定具体征收机关。"}, [.personalInboundSeparateRules]⟩

@[legal_model] def personalCollectionMapping : CnLaw.LegalModel.EnumerationMapping personalCollectionTerms :=
  { entries := [("个人携带或者寄递进境物品增值税的计征办法", [.personalInboundSeparateRules])]
    termsPresent := by decide
    distinctTerms := by decide
    distinctValues := by decide
    complete := by decide }
@[legal_model] def reportingDutyAction : CnLaw.LegalModel (ReportingDuty → List CnLaw.Semantics.Shared.ActionVocabulary.Action) :=
  ⟨{ source := art32Para2Source, methods := [.literal], conclusion := "向税务机关提供该条信息记录为报告行为，不替代信息类型或接收机关。",
     scopeNote := "共享动作只是上位词义，不扩大本条适用范围。" }, fun _ => [.report]⟩

theorem export_reporting_iff (y : Nat) (data : CustomsRecord) :
    reportingDuty (some y) data = some .sendExportDeclarationDataToTaxAuthority ↔
      2026 ≤ y ∧ data = .confirmedGoodsExportDeclaration := by
  by_cases h : 2026 ≤ y <;> cases data <;> simp [reportingDuty, h]

theorem collection_reporting_iff (y : Nat) (data : CustomsRecord) :
    reportingDuty (some y) data = some .sendVatCollectionDataToTaxAuthority ↔
      2026 ≤ y ∧ data = .confirmedVatCollectedOnBehalf := by
  by_cases h : 2026 ≤ y <;> cases data <;> simp [reportingDuty, h]

example : assess (some 2026) (.filing .ordinaryFixedPlace) =
    some ⟨.assigned .taxAuthority, some .ownTaxOffice⟩ := by decide
example : assess (some 2026) (.filing (.importGoods true)) =
    some ⟨.assigned .customsOnBehalf, some .customsDesignatedLocation⟩ := by decide
example : assess (some 2026) (.filing (.importGoods false)) =
    some ⟨.assigned .customsOnBehalf, none⟩ := by decide
example : assess (some 2026) (.filing (.noFixedPlace (some true))) =
    some ⟨.assigned .taxAuthority, some .ownTaxOfficeRecovery⟩ := by decide
example : assess (some 2026) (.filing (.withholding (some true))) =
    some ⟨.assigned .taxAuthority, some .transactionTaxOffice⟩ := by decide
example : assess (some 2026) (.filing (.fixedCrossCountyBranch .crossProvince none)) =
    some ⟨.assigned .taxAuthority, none⟩ := by decide
example : assess (some 2026) .inboundPersonalItems =
    some ⟨.personalInboundSeparateRules, none⟩ := by decide
example : assess (some 2025) (.filing (.importGoods true)) = none := by decide
example : reportingDuty (some 2026) .confirmedGoodsExportDeclaration =
    some .sendExportDeclarationDataToTaxAuthority := by decide
example : reportingDuty (some 2026) .confirmedVatCollectedOnBehalf =
    some .sendVatCollectionDataToTaxAuthority := by decide
example : reportingDuty none .confirmedGoodsExportDeclaration = none := by decide
example : reportingDuty (some 2026) .unresolved = none := by decide

end CnLaw.Semantics.VatCollectionAuthority
