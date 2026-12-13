import CnLaw.Semantics.Shared.ActionVocabulary
import CnLaw.Kernel.LegalModel.Attributes
/-!
Article 29 of the VAT Law; Article 42 of its implementing regulation.
Conditional venue classification, not determination of the actual competent office.
Each input is an already established fact for the selected statutory case.
-/
namespace CnLaw.Semantics.VatFilingLocation

@[legal_model, legal_non_action] inductive Approval where
  | absent | provincial | central
  deriving DecidableEq, Repr

@[legal_model, legal_non_action] inductive BranchRelation where
  | intraProvinceCrossCounty | crossProvince
  deriving DecidableEq, Repr

@[legal_model, legal_non_action] inductive Venue where
  | ownTaxOffice | separateHeadAndBranch | headAggregationPermitted
  | transactionTaxOffice | ownTaxOfficeRecovery
  | realEstateTaxOffice | resourceTaxOffice | constructionTaxOffice
  | customsDesignatedLocation
  deriving DecidableEq, Repr

@[legal_model, legal_action] inductive NaturalPersonActivity where
  | saleOrLeaseOfRealEstate | transferOfNaturalResourceUseRight | construction
  deriving DecidableEq, Repr

@[legal_model, legal_non_action] inductive Case where
  | ordinaryFixedPlace
  | fixedCrossCountyBranch (relation : BranchRelation) (approval : Option Approval)
  | noFixedPlace (alreadyMissedFiling : Option Bool)
  | naturalPersonSpecial (activity : NaturalPersonActivity)
  | importGoods (customsLocationConfirmed : Bool)
  | withholding (foreignLocation : Option Bool)
  | unsupported
  deriving DecidableEq, Repr

@[legal_model] private def filingLocation : Case → Option Venue
  | .ordinaryFixedPlace => some .ownTaxOffice
  | .fixedCrossCountyBranch _ none => none
  | .fixedCrossCountyBranch _ (some .absent) => some .separateHeadAndBranch
  | .fixedCrossCountyBranch .intraProvinceCrossCounty (some .provincial) =>
      some .headAggregationPermitted
  | .fixedCrossCountyBranch .crossProvince (some .central) =>
      some .headAggregationPermitted
  | .fixedCrossCountyBranch _ (some _) => none
  | .noFixedPlace (some false) => some .transactionTaxOffice
  | .noFixedPlace (some true) => some .ownTaxOfficeRecovery
  | .noFixedPlace none => none
  | .naturalPersonSpecial .saleOrLeaseOfRealEstate => some .realEstateTaxOffice
  | .naturalPersonSpecial .transferOfNaturalResourceUseRight => some .resourceTaxOffice
  | .naturalPersonSpecial .construction => some .constructionTaxOffice
  | .importGoods true => some .customsDesignatedLocation
  | .importGoods false => none
  | .withholding (some false) => some .ownTaxOffice
  | .withholding (some true) => some .transactionTaxOffice
  | .withholding none => none
  | .unsupported => none

theorem ordinary_fixed_place :
    filingLocation .ordinaryFixedPlace = some .ownTaxOffice := rfl

theorem cross_county_absent_approval (r : BranchRelation) :
    filingLocation (.fixedCrossCountyBranch r (some .absent)) = some .separateHeadAndBranch := by
  cases r <;> rfl

theorem aggregation_requires_matching_approval (r : BranchRelation) (a : Option Approval) :
    filingLocation (.fixedCrossCountyBranch r a) = some .headAggregationPermitted ↔
      (r = .intraProvinceCrossCounty ∧ a = some .provincial) ∨
      (r = .crossProvince ∧ a = some .central) := by
  cases r <;> cases a with
  | none => decide
  | some approval => cases approval <;> decide

theorem no_fixed_place_initial_filing :
    filingLocation (.noFixedPlace (some false)) = some .transactionTaxOffice := rfl

theorem no_fixed_place_recovery_is_not_initial_filing :
    filingLocation (.noFixedPlace (some true)) = some .ownTaxOfficeRecovery ∧
    filingLocation (.noFixedPlace (some true)) ≠ some .transactionTaxOffice := by decide

theorem special_natural_person_locations :
    filingLocation (.naturalPersonSpecial .saleOrLeaseOfRealEstate) = some .realEstateTaxOffice ∧
    filingLocation (.naturalPersonSpecial .transferOfNaturalResourceUseRight) =
      some .resourceTaxOffice ∧
    filingLocation (.naturalPersonSpecial .construction) = some .constructionTaxOffice := by decide

theorem imports_require_confirmed_customs_location (confirmed : Bool) :
    filingLocation (.importGoods confirmed) = some .customsDesignatedLocation ↔
      confirmed = true := by cases confirmed <;> decide

theorem foreign_withholding_uses_transaction_location :
    filingLocation (.withholding (some true)) = some .transactionTaxOffice := rfl

theorem domestic_withholding_uses_own_location :
    filingLocation (.withholding (some false)) = some .ownTaxOffice := rfl

theorem missing_evidence_fails_closed (r : BranchRelation) :
    filingLocation (.fixedCrossCountyBranch r none) = none ∧
    filingLocation (.noFixedPlace none) = none ∧
    filingLocation (.importGoods false) = none ∧
    filingLocation (.withholding none) = none := by cases r <;> decide

/-- The caller confirms the rule version and statutory case; year alone does
not establish that later amendments or special rules are inapplicable. -/
@[legal_model] def assess (year : Option Nat) (c : Case) : Option Venue := do
  let y ← year
  if 2026 ≤ y then filingLocation c else none

@[legal_source] def art29Source : CnLaw.LawSource.SourceText :=
  ⟨⟨.registered "cn_05_067", "2024-12-25", ⟨29, 0⟩, "1"⟩,
    "增值税纳税地点，按照下列规定确定：
（一）有固定生产经营场所的纳税人，应当向其机构所在地或者居住地主管税务机关申报纳税。总机构和分支机构不在同一县（市）的，应当分别向各自所在地的主管税务机关申报纳税；经省级以上财政、税务主管部门批准，可以由总机构汇总向总机构所在地的主管税务机关申报纳税。
（二）无固定生产经营场所的纳税人，应当向其应税交易发生地主管税务机关申报纳税；未申报纳税的，由其机构所在地或者居住地主管税务机关补征税款。
（三）自然人销售或者租赁不动产，转让自然资源使用权，提供建筑服务，应当向不动产所在地、自然资源所在地、建筑服务发生地主管税务机关申报纳税。
（四）进口货物的纳税人，应当按照海关规定的地点申报纳税。
（五）扣缴义务人，应当向其机构所在地或者居住地主管税务机关申报缴纳扣缴的税款；机构所在地或者居住地在境外的，应当向应税交易发生地主管税务机关申报缴纳扣缴的税款。"⟩

@[legal_source] def regulation42Source : CnLaw.LawSource.SourceText :=
  ⟨⟨.pending "vat-implementing-regulation-826" "中华人民共和国增值税法实施条例", "2025-12-25", ⟨42, 0⟩, "1"⟩,
    "增值税法第二十九条第一项所称经省级以上财政、税务主管部门批准可以由总机构汇总申报纳税，是指有固定生产经营场所的纳税人，总机构和分支机构不在同一省（自治区、直辖市）内的，经国务院财政、税务主管部门批准，可以由总机构汇总向总机构所在地的主管税务机关申报纳税；总机构和分支机构在同一省（自治区、直辖市）内但不在同一县（市、区、旗）内的，经省（自治区、直辖市）财政、税务主管部门批准，可以由总机构汇总向总机构所在地的主管税务机关申报纳税。"⟩

@[legal_model] def venueBinding : CnLaw.LegalModel (Option Nat → Case → Option Venue) :=
  ⟨{ source := art29Source, methods := [.literal, .systematic]
     supporting := [⟨regulation42Source, .relatedProvision, "确定同省跨县和跨省的批准层级。"⟩]
     conclusion := "按已核实事实选择主管机关的地点类别；没有批准证据并不等于确认无批准。"
     scopeNote := "不从地址推定辖区；同省跨县与跨省批准层级依实施条例第四十二条；不覆盖专项预缴。" }, assess⟩

@[legal_model] def approvalTerms : CnLaw.LegalModel (List Approval) :=
  ⟨{ source := regulation42Source, methods := [.literal]
     conclusion := "将适用条文中的明确词组关联至本专题相应类别。"
     scopeNote := "仅为术语和范围映射；不从词组推断个案事实或批准手续。" },
    [.provincial, .central]⟩

@[legal_model] def approvalTermsMapping : CnLaw.LegalModel.EnumerationMapping approvalTerms :=
  { entries := [("经省（自治区、直辖市）财政、税务主管部门批准", [.provincial]),
      ("经国务院财政、税务主管部门批准", [.central])]
    termsPresent := by decide
    distinctTerms := by decide
    distinctValues := by decide
    complete := by decide }

@[legal_model] def branchRelationTerms : CnLaw.LegalModel (List BranchRelation) :=
  ⟨{ source := regulation42Source, methods := [.literal]
     conclusion := "将适用条文中的明确词组关联至本专题相应类别。"
     scopeNote := "仅为术语和范围映射；不从词组推断个案事实或批准手续。" },
    [.intraProvinceCrossCounty, .crossProvince]⟩

@[legal_model] def branchRelationTermsMapping : CnLaw.LegalModel.EnumerationMapping branchRelationTerms :=
  { entries := [("在同一省（自治区、直辖市）内但不在同一县（市、区、旗）内", [.intraProvinceCrossCounty]),
      ("不在同一省（自治区、直辖市）内", [.crossProvince])]
    termsPresent := by decide
    distinctTerms := by decide
    distinctValues := by decide
    complete := by decide }

@[legal_model] def naturalPersonActivityTerms : CnLaw.LegalModel (List NaturalPersonActivity) :=
  ⟨{ source := art29Source, methods := [.literal]
     conclusion := "将适用条文中的明确词组关联至本专题相应类别。"
     scopeNote := "仅为术语和范围映射；不从词组推断个案事实或批准手续。" },
    [.saleOrLeaseOfRealEstate, .transferOfNaturalResourceUseRight, .construction]⟩

@[legal_model] def naturalPersonActivityTermsMapping : CnLaw.LegalModel.EnumerationMapping naturalPersonActivityTerms :=
  { entries := [("销售或者租赁不动产", [.saleOrLeaseOfRealEstate]),
      ("转让自然资源使用权", [.transferOfNaturalResourceUseRight]),
      ("提供建筑服务", [.construction])]
    termsPresent := by decide
    distinctTerms := by decide
    distinctValues := by decide
    complete := by decide }

@[legal_model] def venueTerms : CnLaw.LegalModel (List Venue) :=
  ⟨{ source := art29Source, methods := [.literal]
     conclusion := "将适用条文中的明确词组关联至本专题相应类别。"
     scopeNote := "仅为术语和范围映射；不从词组推断个案事实或批准手续。" },
    [.ownTaxOffice, .separateHeadAndBranch, .headAggregationPermitted, .transactionTaxOffice, .ownTaxOfficeRecovery, .realEstateTaxOffice, .resourceTaxOffice, .constructionTaxOffice, .customsDesignatedLocation]⟩

@[legal_model] def venueTermsMapping : CnLaw.LegalModel.EnumerationMapping venueTerms :=
  { entries := [("机构所在地或者居住地主管税务机关申报纳税", [.ownTaxOffice]),
      ("各自所在地的主管税务机关", [.separateHeadAndBranch]),
      ("总机构所在地的主管税务机关", [.headAggregationPermitted]),
      ("应税交易发生地主管税务机关", [.transactionTaxOffice]),
      ("主管税务机关补征税款", [.ownTaxOfficeRecovery]),
      ("不动产所在地", [.realEstateTaxOffice]),
      ("自然资源所在地", [.resourceTaxOffice]),
      ("建筑服务发生地", [.constructionTaxOffice]),
      ("海关规定的地点", [.customsDesignatedLocation])]
    termsPresent := by decide
    distinctTerms := by decide
    distinctValues := by decide
    complete := by decide }

@[legal_model] def caseTerms : CnLaw.LegalModel (List Case) :=
  ⟨{ source := art29Source, methods := [.literal]
     conclusion := "将适用条文中的明确词组关联至本专题相应类别。"
     scopeNote := "仅为术语和范围映射；不从词组推断个案事实或批准手续。" },
    [.ordinaryFixedPlace, .fixedCrossCountyBranch .intraProvinceCrossCounty none, .fixedCrossCountyBranch .crossProvince none, .noFixedPlace none, .naturalPersonSpecial .saleOrLeaseOfRealEstate, .naturalPersonSpecial .transferOfNaturalResourceUseRight, .naturalPersonSpecial .construction, .importGoods false, .withholding none]⟩

@[legal_model] def caseTermsMapping : CnLaw.LegalModel.EnumerationMapping caseTerms :=
  { entries := [("有固定生产经营场所的纳税人", [.ordinaryFixedPlace]),
      ("总机构和分支机构不在同一县（市）", [.fixedCrossCountyBranch .intraProvinceCrossCounty none, .fixedCrossCountyBranch .crossProvince none]),
      ("无固定生产经营场所的纳税人", [.noFixedPlace none]),
      ("自然人销售或者租赁不动产", [.naturalPersonSpecial .saleOrLeaseOfRealEstate]),
      ("转让自然资源使用权", [.naturalPersonSpecial .transferOfNaturalResourceUseRight]),
      ("提供建筑服务", [.naturalPersonSpecial .construction]),
      ("进口货物的纳税人", [.importGoods false]),
      ("扣缴义务人", [.withholding none])]
    termsPresent := by decide
    distinctTerms := by decide
    distinctValues := by decide
    complete := by decide }

@[legal_model] def approvedBranchPairs : CnLaw.LegalModel (List Case) :=
  ⟨{ source := regulation42Source, methods := [.literal]
     conclusion := "分别关联跨省的国务院部门批准与省内跨县的省级部门批准。"
     scopeNote := "组合是可汇总的已核实条件，不按两个维度各自独立推断适用。" },
    [.fixedCrossCountyBranch .crossProvince (some .central),
     .fixedCrossCountyBranch .intraProvinceCrossCounty (some .provincial)]⟩

@[legal_model] def approvedBranchPairMapping : CnLaw.LegalModel.EnumerationMapping approvedBranchPairs :=
  { entries :=
      [("经国务院财政、税务主管部门批准",
        [.fixedCrossCountyBranch .crossProvince (some .central)]),
       ("经省（自治区、直辖市）财政、税务主管部门批准",
        [.fixedCrossCountyBranch .intraProvinceCrossCounty (some .provincial)])]
    termsPresent := by decide
    distinctTerms := by decide
    distinctValues := by decide
    complete := by decide }

attribute [legal_auxiliary "核实无批准的外部证据状态，不是条文明列的批准机关层级"] Approval.absent
attribute [legal_auxiliary "外部证据不支持本模型的技术状态，不是法定纳税人类别"] Case.unsupported
@[legal_model] def naturalPersonActivityAction : CnLaw.LegalModel (NaturalPersonActivity → List CnLaw.Semantics.Shared.ActionVocabulary.Action) :=
  ⟨{ source := art29Source, methods := [.literal], conclusion := "共享上位概念仅记录实施相关交易行为；实际销售、租赁、转让或提供服务的类型和属地仍依本专题精确类别。",
     scopeNote := "共享动作只是上位词义，不扩大本条适用范围。" }, fun _ => [.conduct]⟩

theorem assess_current_year (y : Nat) (h : 2026 ≤ y) (c : Case) :
    assess (some y) c = filingLocation c := by simp [assess, h]

theorem prior_year_refused (y : Nat) (h : y < 2026) (c : Case) :
    assess (some y) c = none := by simp [assess, Nat.not_le.mpr h]

theorem missing_year_refused (c : Case) : assess none c = none := rfl

theorem unsupported_refused (y : Option Nat) : assess y .unsupported = none := by
  cases y with
  | none => rfl
  | some n => simp [assess, filingLocation]

theorem assess_aggregation_iff (year : Option Nat) (r : BranchRelation) (a : Option Approval) :
    assess year (.fixedCrossCountyBranch r a) = some .headAggregationPermitted ↔
      (∃ y, year = some y ∧ 2026 ≤ y) ∧
        ((r = .intraProvinceCrossCounty ∧ a = some .provincial) ∨
         (r = .crossProvince ∧ a = some .central)) := by
  cases year with
  | none => simp [assess]
  | some y => by_cases h : 2026 ≤ y
              · simp [assess_current_year y h, h, aggregation_requires_matching_approval]
              · simp [assess, h]

-- End-to-end regression at the public entry point.
example : assess (some 2026) (.fixedCrossCountyBranch .crossProvince (some .provincial)) =
    none := by decide
example : assess (some 2026) (.fixedCrossCountyBranch .crossProvince (some .central)) =
    some .headAggregationPermitted := by decide
example : assess (some 2026)
    (.fixedCrossCountyBranch .intraProvinceCrossCounty (some .provincial)) =
    some .headAggregationPermitted := by decide
example : assess (some 2026) (.fixedCrossCountyBranch .crossProvince (some .absent)) =
    some .separateHeadAndBranch := by decide
example : assess (some 2026) (.noFixedPlace (some true)) = some .ownTaxOfficeRecovery := by decide
example : assess (some 2026) (.noFixedPlace (some false)) = some .transactionTaxOffice := by decide
example : assess (some 2025) (.importGoods true) = none := by decide
example : assess (some 2026) (.importGoods false) = none := by decide
example : assess (some 2026) (.importGoods true) = some .customsDesignatedLocation := by decide
example : assess (some 2026) (.withholding (some true)) = some .transactionTaxOffice := by decide
example : assess (some 2026) (.withholding none) = none := by decide

end CnLaw.Semantics.VatFilingLocation
