import CnLaw.Kernel.Organization
import CnLaw.Kernel.DatedReference
import CnLaw.Kernel.TextPosition
import CnLaw.Semantics.Legislation.Authority
import CnLaw.Semantics.Legislation.Conflict
import CnLaw.Semantics.Legislation.Rules
import CnLaw.Generated.LegislationLaw

/-!
# CnLaw.Semantics.OrganizationAuthority — 版本化组织法、区划代码规则与跨规范授权回归模型

本模块将通用内核 `CnLaw.Kernel.Organization` 与现行及历史版本化中国法源连接（回应 #138），
不向通用内核硬编码任何中国特定机关枚举或法定权限：

1. **平滑衔接既有《立法法》语义模型**：将 `Legislation.Body`、`Legislation.Authority`、
   `Legislation.Rules.Department` 统一映射到规范 `OrgId` / `OrgType`，证明部门规章主体资格
   与 `Legislation.Rules.competentDepartment` 完全等价；`authorityGrantOfArt12` 保留第 13 条
   授权要件与五年期限约束并接收历法核定的半开截止日（不拼造非法日历日期），避免多套并行机构模型；
2. **版本化区划代码与边界语义**（民政部令第 79 号《行政区划代码管理办法》第 6 条第 1–4 款、
   第 11 条、第 18 条，`2025-09-01` 施行；GB/T 2260-2007 仅作为推荐性编码元数据，不作为
   设立建制或授予职权的法源），并包含**上海 2015 年撤销原闸北区（`310108`）、原静安区（`310106`）
   并设立新静安区（`310106`）**（国函〔2015〕183 号，`2015-10-13` 批复）以及**变界保码**、
   **改隶换码**与**施行后禁止复用任何历史废码**回归算例；
3. **2023 年国务院机构改革与 2024 年《国务院组织法》第 14 条回归算例**：
   刻画中国证监会（`csrc`）由“国务院直属事业单位”调整为“国务院直属机构”的跨时期身份演变，
   衔接 2023 年《立法法》第 91 条部门规章权限，验证同机构跨日期类型变化、越权拦截、
   期限边界、禁止转授权、未决事实与有权机关裁决保留未决，以及单一组织隶属关系不能替代法定授权；
4. **2021 年 4 月 29 日全国人大常委会自贸试验区暂时调整适用有关法律规定决定**（通过时依据
   2015 年《立法法》第 13 条，2023 年《立法法》修正后重编为第 16 条并增补第 2 款；决定自
   `2021-07-01` 施行、三年期限至 `2024-07-01`，覆盖民办教育促进法、会计法、注册会计师法、
   拍卖法、银行业监督管理法、商业银行法、保险法七部法律及试点区所在县等参照执行区域）：
   采用同日耦合的 `evaluateProvisionWithAdjustments` 验证区内/区外、参照区、期间内外、
   功能区边界未知保持未决、期满无后续决定时不推定延续或恢复、明确恢复后不再受旧试点边界
   或原受权主体变更阻塞，且严格分离全国文本效力与个案适用；
5. **与 `DatedReference.resolveProvisionWith` 的端到端授权桥接**：
   以 `verifyBoundaryExceptionWith` 将组织权限、地域锚定、授权标识绑定及起止日存续核验
   接入条款级边界例外验证。
-/

namespace CnLaw.Semantics.OrganizationAuthority

open CnLaw.Organization
open CnLaw.DatedReference
open CnLaw.Semantics.Legislation

/-! ## 1. 与既有《立法法》模型的统一映射（零并行机构模型） -/

def npcOrgId : OrgId := ⟨"cn-npc"⟩
def npcscOrgId : OrgId := ⟨"cn-npcsc"⟩
def stateCouncilOrgId : OrgId := ⟨"cn-state-council"⟩
def csrcOrgId : OrgId := ⟨"cn-csrc"⟩
def nfraOrgId : OrgId := ⟨"cn-nfra"⟩
def pbocOrgId : OrgId := ⟨"cn-pboc"⟩
def naoOrgId : OrgId := ⟨"cn-nao"⟩
def shanghaiGovOrgId : OrgId := ⟨"cn-shanghai-gov"⟩
def shZhabeiGovOrgId : OrgId := ⟨"cn-sh-zhabei-gov-old"⟩
def shJinganNewGovOrgId : OrgId := ⟨"cn-sh-jingan-gov-new"⟩
def samplePublicInstOrgId : OrgId := ⟨"cn-sample-direct-public-institution"⟩
def sampleThirdAgencyOrgId : OrgId := ⟨"cn-sample-third-agency"⟩

/-- 将既有 `Legislation.Body` 映射到统一 `OrgId`；`.other` 返回 `none`，不将未识别主体混入单一桶。 -/
def orgIdOfBody : Body → Option OrgId
  | .npc => some npcOrgId
  | .standingCommittee => some npcscOrgId
  | .stateCouncil => some stateCouncilOrgId
  | .other => none

/-- 将既有 `Legislation.Authority`（《立法法》第 105–106 条裁决机关）映射到统一 `OrgId`。
`.issuingBody` 依赖具体规范的制定机关，保留 `none` 由上下文解析。 -/
def orgIdOfConflictAuthority : Legislation.Authority → Option OrgId
  | .standingCommittee => some npcscOrgId
  | .stateCouncil => some stateCouncilOrgId
  | .issuingBody => none

-- 版本化法定机构类型标签（由 2023《立法法》、2024《国务院组织法》与地方组织法语义模块定义，非内核硬编码）
def orgTypeNationalLegislature : OrgType := ⟨"prc.national_legislature"⟩
def orgTypeStandingCommittee : OrgType := ⟨"prc.national_legislature_sc"⟩
def orgTypeCentralGovernment : OrgType := ⟨"prc.central_peoples_government"⟩
def orgTypeConstituentDept : OrgType := ⟨"prc.sc_constituent_department"⟩
def orgTypeDirectAdminAgency : OrgType := ⟨"prc.sc_direct_agency_admin"⟩
def orgTypeDirectNonAdminAgency : OrgType := ⟨"prc.sc_direct_agency_non_admin"⟩
def orgTypeDirectPublicInstitution : OrgType := ⟨"prc.sc_direct_public_institution"⟩
def orgTypeStatuteDesignated : OrgType := ⟨"prc.statute_designated_agency"⟩
def orgTypeProvincialGov : OrgType := ⟨"prc.local_provincial_government"⟩
def orgTypeLocalDistrictGov : OrgType := ⟨"prc.local_district_government"⟩
def orgTypeOther : OrgType := ⟨"prc.other"⟩

/-- 2024 年《国务院组织法》第 14 条第 2 款与 2023 年《立法法》第 91 条第 1 款所列部门规章制定主体类型。 -/
def departmentalRulemakingTypes2024 : List OrgType :=
  [orgTypeConstituentDept, orgTypeDirectAdminAgency, orgTypeStatuteDesignated]

/-- 版本化资格规则：判断给定 `OrgType` 是否属于 2024 年《国务院组织法》第 14 条与
2023 年《立法法》第 91 条规定的部门规章制定主体。 -/
def departmentalRulemakingEligible2024 (t : OrgType) : Bool :=
  departmentalRulemakingTypes2024.contains t

/-- 将既有 `Legislation.Rules.Department` 与行政管理职能标志统一映射到版本化 `OrgType`。 -/
def orgTypeOfDepartment (d : Rules.Department) (administrativeFunctions : Bool) : OrgType :=
  match d with
  | .ministry | .commission | .centralBank | .auditOffice => orgTypeConstituentDept
  | .directlyManaged =>
    if administrativeFunctions then orgTypeDirectAdminAgency else orgTypeDirectNonAdminAgency
  | .institutionSpecifiedByLaw => orgTypeStatuteDesignated
  | .other => orgTypeOther

/-- 统一模型一致性定理：通过 `orgTypeOfDepartment` 映射后的 `departmentalRulemakingEligible2024`
与既有 `Legislation.Rules.competentDepartment` 在全部输入上完全一致。 -/
theorem orgTypeOfDepartment_agrees_with_legislation_art91
    (d : Rules.Department) (adminFn : Bool) :
    departmentalRulemakingEligible2024 (orgTypeOfDepartment d adminFn) =
      Rules.competentDepartment d adminFn := by
  cases d <;> cases adminFn <;> decide

/-- 将 2023 年《立法法》第 12–13 条的 `Legislation.Grant` 桥接为内核 `AuthorityGrant`（fail-closed）：
- 要求 `g.issuer` 为全国人大或常委会、`g.recipient` 为国务院、`g.termsSpecified = true`，
  且满足第 13 条第 2 款五年上限（或另有规定）；
- 接收由调用方按法定历法核定的半开区间截止日 `exclusiveEndDay`（须满足 `g.startDay < exclusiveEndDay`
  且 `g.lastDay < exclusiveEndDay`），避免对 `YYYYMMDD` 键直接 `+ 1` 拼造非法日历日期（如 `20240631`）。 -/
def authorityGrantOfArt12 (grantId : String) (g : Grant) (exclusiveEndDay : Day)
    (matterLabels : List String) (territory : TerritoryRefMode)
    (citation : String) : Option AuthorityGrant :=
  if (g.issuer == .npc || g.issuer == .standingCommittee) &&
      g.recipient == .stateCouncil &&
      g.termsSpecified &&
      (g.differentTermSpecified || decide (g.lastDay ≤ g.fiveYearLastDay)) &&
      decide (g.startDay < exclusiveEndDay) &&
      decide (g.lastDay < exclusiveEndDay) then
    some
      { grantId := grantId
        source := .specificDelegation
        grantor := orgIdOfBody g.issuer
        grantee := stateCouncilOrgId
        allowedGranteeTypes := [orgTypeCentralGovernment]
        matters := matterLabels
        territory := territory
        begins := g.startDay
        ending := some (exclusiveEndDay, .expired)
        redelegationAllowed := false
        basis :=
          { sourceKind := "legislation_law"
            title := "中华人民共和国立法法（2023年修正）"
            provision := some ⟨"legislation_law", ⟨12, 0⟩, []⟩
            citation := citation } }
  else
    none

/-- 桥接后的第 12 条授权在受权机关以外的主体试图行使时，与 `Legislation.no_redelegation`
一致地拒绝转授权（《立法法》第 15 条第 2 款）。 -/
theorem bridged_art12_prohibits_redelegation (orgs : List OrgRecord) (grantId : String)
    (g : Grant) (exclusiveEndDay : Day) (matterLabels : List String)
    (terr : TerritoryRefMode) (cit : String) (ag : AuthorityGrant) (req : AuthorityRequest)
    (hbridge : authorityGrantOfArt12 grantId g exclusiveEndDay matterLabels terr cit = some ag)
    (hstart : g.startDay ≤ req.day) (hend : req.day < exclusiveEndDay)
    (hne : req.actor ≠ stateCouncilOrgId) :
    evaluateAuthority orgs ag req = .denied .prohibitedRedelegation := by
  unfold authorityGrantOfArt12 at hbridge
  split at hbridge
  · rename_i hcond
    cases hbridge
    simp only [Bool.and_eq_true, Bool.or_eq_true, beq_iff_eq, decide_eq_true_eq] at hcond
    apply specific_delegation_no_redelegation
    · simp only [AuthorityGrant.validInterval, AuthorityGrant.endDay, Option.map_some, intervalValid]
      exact decide_eq_true hcond.1.2
    · simp only [AuthorityGrant.activeOn, AuthorityGrant.endDay, Option.map_some,
        intervalContains, Bool.and_eq_true]
      exact ⟨decide_eq_true hstart, decide_eq_true hend⟩
    · rfl
    · rcases hcond.1.1.1.1.1 with hi | hi <;> simp [orgIdOfBody, hi]
    · exact hne
  · cases hbridge

/-! ## 2. 版本化行政区划代码规则与上海 2015 闸北/静安合并回归 -/

/-- 《行政区划代码管理办法》（民政部令第 79 号，2025-06-30 公布，2025-09-01 施行）
第 6 条第 2–4 款规定的行政区划代码处置动作。 -/
inductive DivisionCodeAction where
  | issueNewCode
  | retireCode
  | retireOldAndIssueNew
  | retainExistingCode
  | adjustCorrespondingCode
  deriving DecidableEq, Repr

/-- 行政区划变更情形（完整覆盖《行政区划代码管理办法》第 6 条第 2、3、4 款）：
- 第 2 款：设立（一）、撤销（二）、隶属关系（含代管关系）发生变化（三）；
- 第 3 款：变更行政区域界线、迁移人民政府（派出机关）驻地、变更行政区划名称；
- 第 4 款：上级行政区划代码发生变化。 -/
inductive DivisionChangeTrigger where
  | establishment
  | dissolution
  | affiliationChange
  | boundaryChange
  | rename
  | seatRelocation
  | superiorCodeChange
  deriving DecidableEq, Repr

/-- 2025 年《行政区划代码管理办法》第 6 条第 2–4 款版本化语义规则。
注意：GB/T 2260-2007 / GB/T 10114-2003 属推荐性国标编码规则，本身不构成设立行政区划或授予权限的法源。 -/
def adminDivisionCodeAction2025 : DivisionChangeTrigger → DivisionCodeAction
  | .establishment => .issueNewCode
  | .dissolution => .retireCode
  | .affiliationChange => .retireOldAndIssueNew
  | .boundaryChange | .rename | .seatRelocation => .retainExistingCode
  | .superiorCodeChange => .adjustCorrespondingCode

/-- 区分规范性法源与推荐性技术标准：推荐性国家标准（如 GB/T 2260）不能单独作为设立地域或授予职权的法源。 -/
def isAuthorityCreatingSourceKind : String → Bool
  | "constitution" | "organic_law" | "legislation_law" | "substantive_law"
  | "npc_decision" | "npc_sc_decision" | "state_council_regulation"
  | "state_council_approval" | "departmental_rule" | "administrative_entrustment" => true
  | _ => false

theorem adminDivisionCodeAction2025_art6_iff (tr : DivisionChangeTrigger) :
    (adminDivisionCodeAction2025 tr = .retainExistingCode ↔
      tr = .boundaryChange ∨ tr = .rename ∨ tr = .seatRelocation) ∧
    (adminDivisionCodeAction2025 tr = .retireOldAndIssueNew ↔ tr = .affiliationChange) ∧
    (adminDivisionCodeAction2025 tr = .retireCode ↔ tr = .dissolution) ∧
    (adminDivisionCodeAction2025 tr = .issueNewCode ↔ tr = .establishment) ∧
    (adminDivisionCodeAction2025 tr = .adjustCorrespondingCode ↔ tr = .superiorCodeChange) := by
  cases tr <;> decide

theorem recommended_standard_not_authority_source :
    isAuthorityCreatingSourceKind "recommended_standard_gb_t_2260" = false ∧
    isAuthorityCreatingSourceKind "recommended_standard_gb_t_10114" = false ∧
    isAuthorityCreatingSourceKind "state_council_approval" = true ∧
    isAuthorityCreatingSourceKind "npc_sc_decision" = true := by
  decide

-- 地域与区划档案（上海 2015 闸北/静安合并 + 变界保码 + 改隶换码 + 全国与自贸区）
def cnNationalTerritoryId : TerritoryId := ⟨"cn-national"⟩
def shanghaiTerritoryId : TerritoryId := ⟨"cn-shanghai"⟩
def shZhabeiOldId : TerritoryId := ⟨"cn-sh-zhabei-old"⟩
def shJinganOldId : TerritoryId := ⟨"cn-sh-jingan-old"⟩
def shJinganNewId : TerritoryId := ⟨"cn-sh-jingan-new"⟩
def pilotFtzTerritoryId : TerritoryId := ⟨"cn-pilot-ftz"⟩
def pilotFtzHostCountyId : TerritoryId := ⟨"cn-pilot-ftz-host-county"⟩
def sampleCityAId : TerritoryId := ⟨"cn-sample-city-a"⟩
def sampleCityBId : TerritoryId := ⟨"cn-sample-city-b"⟩
def sampleBoundaryShiftDivId : TerritoryId := ⟨"cn-sample-boundary-shift-district"⟩
def sampleAffiliationShiftDivId : TerritoryId := ⟨"cn-sample-affiliation-shift-county"⟩

def shZhabeiOldBoundary : BoundaryId := ⟨"bnd-sh-zhabei-pre-20151013"⟩
def shJinganOldBoundary : BoundaryId := ⟨"bnd-sh-jingan-pre-20151013"⟩
def shJinganNewBoundary : BoundaryId := ⟨"bnd-sh-jingan-post-20151013"⟩

def gbt2260Code (c : String) : TerritoryCode := ⟨"GB/T 2260", c⟩

/-- 示例历史地域档案（半开区间 `[begins, ending)`）：
- 2015 年 10 月 13 日国务院《关于同意上海市调整部分行政区划的批复》（国函〔2015〕183 号）
  撤销原闸北区、原静安区（1960 年 1 月恢复建制后存续至 2015 年），设立新的静安区；
- 同期包含“变界保码”与“改隶换码”两个结构回归样例（含上级 `sampleCityAId`/`sampleCityBId` 完整记录），
  以及全国/自贸试验区节点。 -/
def sampleTerritories : List TerritoryRecord :=
  [ { territory := cnNationalTerritoryId, name := "中华人民共和国", kind := "national"
      parent := none, boundary := ⟨"bnd-cn-national"⟩
      begins := 19491001, ending := none, basisRef := "宪法" }
  , { territory := shanghaiTerritoryId, name := "上海市", kind := "municipality"
      parent := some cnNationalTerritoryId, boundary := ⟨"bnd-shanghai"⟩
      begins := 19491001, ending := none, basisRef := "直辖市建制" }
  , { territory := shZhabeiOldId, name := "闸北区", kind := "district"
      parent := some shanghaiTerritoryId, boundary := shZhabeiOldBoundary
      begins := 19560101, ending := some (20151013, .merged)
      successor := some shJinganNewId, basisRef := "国函〔2015〕183号" }
  , { territory := shJinganOldId, name := "静安区（原）", kind := "district"
      parent := some shanghaiTerritoryId, boundary := shJinganOldBoundary
      begins := 19600101, ending := some (20151013, .merged)
      successor := some shJinganNewId, basisRef := "1960年1月恢复建制；国函〔2015〕183号撤销合并" }
  , { territory := shJinganNewId, name := "静安区（新）", kind := "district"
      parent := some shanghaiTerritoryId, boundary := shJinganNewBoundary
      begins := 20151013, ending := none, basisRef := "国函〔2015〕183号" }
  , { territory := pilotFtzTerritoryId, name := "中国自由贸易试验区（试点范围）", kind := "functional_zone"
      parent := some cnNationalTerritoryId, boundary := ⟨"bnd-pilot-ftz-2021"⟩
      begins := 20130929, ending := none, basisRef := "国务院批准设立各自由贸易试验区总体方案" }
  , { territory := pilotFtzHostCountyId, name := "自贸试验区所在县（不设区的市、市辖区）", kind := "county_or_district"
      parent := some cnNationalTerritoryId, boundary := ⟨"bnd-pilot-ftz-host-county"⟩
      begins := 20130929, ending := none, basisRef := "2021-04-29全国人大常委会授权决定参照执行范围" }
  , { territory := sampleCityAId, name := "示例地级市A", kind := "prefecture_city"
      parent := some cnNationalTerritoryId, boundary := ⟨"bnd-sample-city-a"⟩
      begins := 20000101, ending := none, basisRef := "示例地级市建制" }
  , { territory := sampleCityBId, name := "示例地级市B", kind := "prefecture_city"
      parent := some cnNationalTerritoryId, boundary := ⟨"bnd-sample-city-b"⟩
      begins := 20000101, ending := none, basisRef := "示例地级市建制" }
  -- 变界保码：同一 TerritoryId 在 2026-01-01 调整地理界线，建制身份与代码不变
  , { territory := sampleBoundaryShiftDivId, name := "示例变界区", kind := "district"
      parent := some sampleCityAId, boundary := ⟨"bnd-shift-v1"⟩
      begins := 20200101, ending := some (20260101, .boundaryChanged)
      successor := some sampleBoundaryShiftDivId, basisRef := "示例变界批复" }
  , { territory := sampleBoundaryShiftDivId, name := "示例变界区", kind := "district"
      parent := some sampleCityAId, boundary := ⟨"bnd-shift-v2"⟩
      begins := 20260101, ending := none, basisRef := "示例变界批复" }
  -- 改隶换码：同一 TerritoryId 在 2026-03-01 变更隶属关系（由 A 市划归 B 市），建制身份持续但按第 6 条第 2 款第 3 项换码
  , { territory := sampleAffiliationShiftDivId, name := "示例改隶县", kind := "county"
      parent := some sampleCityAId, boundary := ⟨"bnd-affil-v1"⟩
      begins := 20200101, ending := some (20260301, .affiliationChanged)
      successor := some sampleAffiliationShiftDivId, basisRef := "示例改隶批复" }
  , { territory := sampleAffiliationShiftDivId, name := "示例改隶县", kind := "county"
      parent := some sampleCityBId, boundary := ⟨"bnd-affil-v1"⟩
      begins := 20260301, ending := none, basisRef := "示例改隶批复" }
  ]

/-- 示例行政区划代码档案（`GB 2260` 始于 1980 年 `GB 2260-80`）：
- 原闸北区 `310108` 于 `2015-10-13` 废止并永久留存历史档案；
- 原静安区 `310106` 于 `2015-10-13` 结束，新静安区自同日承接 `310106`（属 2025 年《行政区划代码管理办法》
  第 18 条施行前既有过渡情形，且二者边界与建制身份在档案中严格区分）；
- 变界保码样例按第 6 条第 3 款持续使用同一代码 `990101`；
- 改隶换码样例按第 6 条第 2 款第 3 项在 `2026-03-01`（2025-09-01 新规施行后）废止旧码 `990121`
  并启用新码 `990221`，满足第 11 条第 3 款废码永不复用。 -/
def sampleTerritoryCodes : List TerritoryCodeRecord :=
  [ { territory := shZhabeiOldId, code := gbt2260Code "310108"
      begins := 19800101, ending := some 20151013, retired := true
      basisRef := "GB 2260-80 起编制；国函〔2015〕183号废止" }
  , { territory := shJinganOldId, code := gbt2260Code "310106"
      begins := 19800101, ending := some 20151013, retired := true
      basisRef := "GB 2260-80 起编制；国函〔2015〕183号撤销原建制" }
  , { territory := shJinganNewId, code := gbt2260Code "310106"
      begins := 20151013, ending := none, retired := false
      basisRef := "国函〔2015〕183号（2025年办法第18条施行前既有代码承接）" }
  , { territory := sampleBoundaryShiftDivId, code := gbt2260Code "990101"
      begins := 20200101, ending := none, retired := false
      basisRef := "《行政区划代码管理办法》第6条第3款（变界沿用原码）" }
  , { territory := sampleAffiliationShiftDivId, code := gbt2260Code "990121"
      begins := 20200101, ending := some 20260301, retired := true
      basisRef := "《行政区划代码管理办法》第6条第2款第3项（改隶废止原码）" }
  , { territory := sampleAffiliationShiftDivId, code := gbt2260Code "990221"
      begins := 20260301, ending := none, retired := false
      basisRef := "《行政区划代码管理办法》第6条第2款第3项（改隶编制新码）" }
  ]

/-- 上海 2015 年撤销原闸北区、原静安区并设立新静安区回归验证：
1. 2015-06-01：原闸北区（`310108`）与原静安区（`310106`，旧边界）均有效，新静安区尚未设立；
2. 2016-06-01：原闸北区与原静安区均已 `.ended .merged`，新静安区生效且地理边界不同于原静安区；
3. 原闸北区代码 `310108` 在 2016-06-01 解析为 `.retired`（永久留存历史可查），`310106` 指向新静安区；
4. 指向原闸北固定历史边界的规范在合并后（2016-06-01）仍锚定 `.anchored`，在设立前（1900-01-01）
   则为 `.unanchored`，而指向原闸北动态建制的引用在合并后失效 `.unanchored`。 -/
theorem shanghai_2015_merger_entities_and_codes :
    (match resolveTerritoryAt sampleTerritories shZhabeiOldId 20150601 with
      | .active r => r.boundary == shZhabeiOldBoundary
      | _ => false) = true ∧
    resolveTerritoryAt sampleTerritories shJinganNewId 20150601 = .notYetEstablished ∧
    (match resolveTerritoryAt sampleTerritories shZhabeiOldId 20160601 with
      | .ended .merged r => r.successor == some shJinganNewId
      | _ => false) = true ∧
    (match resolveTerritoryAt sampleTerritories shJinganOldId 20160601 with
      | .ended .merged r => r.boundary == shJinganOldBoundary
      | _ => false) = true ∧
    (match resolveTerritoryAt sampleTerritories shJinganNewId 20160601 with
      | .active r => r.boundary == shJinganNewBoundary && r.boundary != shJinganOldBoundary
      | _ => false) = true ∧
    (match resolveCodeAt sampleTerritoryCodes (gbt2260Code "310108") 20150601 with
      | .active r => r.territory == shZhabeiOldId
      | _ => false) = true ∧
    (match resolveCodeAt sampleTerritoryCodes (gbt2260Code "310108") 20160601 with
      | .retired r => r.territory == shZhabeiOldId
      | _ => false) = true ∧
    (match resolveCodeAt sampleTerritoryCodes (gbt2260Code "310106") 20150601 with
      | .active r => r.territory == shJinganOldId
      | _ => false) = true ∧
    (match resolveCodeAt sampleTerritoryCodes (gbt2260Code "310106") 20160601 with
      | .active r => r.territory == shJinganNewId
      | _ => false) = true ∧
    territoryRefAnchored sampleTerritories (.fixedHistorical shZhabeiOldId shZhabeiOldBoundary) 20160601 = .anchored ∧
    territoryRefAnchored sampleTerritories (.fixedHistorical shJinganNewId shJinganNewBoundary) 19000101 = .unanchored ∧
    territoryRefAnchored sampleTerritories (.dynamicDivision shZhabeiOldId) 20160601 = .unanchored := by
  decide

/-- 变界保码、改隶换码与 2025-09-01 施行后废码永不复用回归验证（含负例：2026 年试图复用
2015 年废止的原闸北代码 `310108` 必须被 `noRetiredCodeReuseSince` 拦截为 `false`）。 -/
theorem boundary_change_same_code_and_affiliation_change_new_code :
    let illegalReuseRecord : TerritoryCodeRecord :=
      { territory := sampleCityBId, code := gbt2260Code "310108"
        begins := 20260101, ending := none, retired := false
        basisRef := "反例：2025年办法施行后违规复用历史废码" }
    -- 变界保码：边界由 v1 变为 v2，同一 TerritoryId 与代码 990101 均持续有效
    (match resolveTerritoryAt sampleTerritories sampleBoundaryShiftDivId 20251231,
           resolveTerritoryAt sampleTerritories sampleBoundaryShiftDivId 20260101 with
      | .active r1, .active r2 => r1.boundary != r2.boundary && r1.territory == r2.territory
      | _, _ => false) = true ∧
    (match resolveCodeAt sampleTerritoryCodes (gbt2260Code "990101") 20251231,
           resolveCodeAt sampleTerritoryCodes (gbt2260Code "990101") 20260101 with
      | .active c1, .active c2 => c1.territory == sampleBoundaryShiftDivId && c2.territory == sampleBoundaryShiftDivId
      | _, _ => false) = true ∧
    -- 改隶换码：同一 TerritoryId 隶属由 A 市改为 B 市，旧码 990121 废止留存、新码 990221 启用
    (match resolveTerritoryAt sampleTerritories sampleAffiliationShiftDivId 20260228,
           resolveTerritoryAt sampleTerritories sampleAffiliationShiftDivId 20260301 with
      | .active r1, .active r2 =>
        r1.parent == some sampleCityAId && r2.parent == some sampleCityBId && r1.territory == r2.territory
      | _, _ => false) = true ∧
    (match resolveCodeAt sampleTerritoryCodes (gbt2260Code "990121") 20260301,
           resolveCodeAt sampleTerritoryCodes (gbt2260Code "990221") 20260301 with
      | .retired cOld, .active cNew =>
        cOld.territory == sampleAffiliationShiftDivId && cNew.territory == sampleAffiliationShiftDivId
      | _, _ => false) = true ∧
    -- 2025-09-01 施行后现行样本满足废码永不复用，而 2026 年复用 2015 废码 `310108` 被拦截
    noRetiredCodeReuseSince sampleTerritoryCodes 20250901 = true ∧
    noRetiredCodeReuseSince (sampleTerritoryCodes ++ [illegalReuseRecord]) 20250901 = false := by
  decide

/-! ## 3. 2023 年国务院机构改革与 2024 年《国务院组织法》第 14 条回归模型 -/

/-- 示例组织沿革档案：
- 全国人大（1954-09-15 一届全国人大一次会议开幕）、全国人大常委会（1954-09-27 选举产生）、
  国务院（1954-09-27 组建）、中国人民银行、审计署；
- 中国证监会（`csrcOrgId`）：
  - `2023-03-10` 之前为“国务院直属事业单位”（1998 年国务院机构改革确定为正部级直属事业单位；
    注：`2023-03-10` 系十四届全国人大一次会议批准《国务院机构改革方案》之日，具体职能交接与
    “三定”细化生效日可按专项文件进一步切片登记）；
  - `2023-03-10` 起调整为“国务院直属机构”（具有资本市场行政管理职能，划入发改委企业债审核职责，
    投资者保护职责划入国家金融监督管理总局 `nfraOrgId`）；
- 国家金融监督管理总局（`nfraOrgId`）：`2023-03-10` 改革方案批准组建（正式挂牌日为 `2023-05-18`，
  此处按改革方案批准日登记并注明挂牌日期差异）；
- 上海市人民政府及下辖原闸北区政府、新静安区政府（显式关联上下级关系）；
- 一个普通国务院直属事业单位样例（`samplePublicInstOrgId`）与第三方机构样例（`sampleThirdAgencyOrgId`）。 -/
def sampleOrgs : List OrgRecord :=
  [ { org := npcOrgId, name := "全国人民代表大会", orgType := orgTypeNationalLegislature
      superior := none, territory := cnNationalTerritoryId
      functions := ["basic_law_enactment", "delegation", "institutional_reform_approval"]
      begins := 19540915, ending := none, basisRef := "宪法第57条、第62条" }
  , { org := npcscOrgId, name := "全国人民代表大会常务委员会", orgType := orgTypeStandingCommittee
      superior := some npcOrgId, territory := cnNationalTerritoryId
      functions := ["law_enactment", "law_interpretation", "delegation", "temp_adjustment_decision"]
      begins := 19540927, ending := none, basisRef := "1954年宪法；现行宪法第57条、第67条" }
  , { org := stateCouncilOrgId, name := "国务院", orgType := orgTypeCentralGovernment
      superior := some npcOrgId, territory := cnNationalTerritoryId
      functions := ["administrative_regulation", "pilot_implementation", "departmental_supervision"]
      begins := 19540927, ending := none, basisRef := "宪法第85条、第89条" }
  , { org := pbocOrgId, name := "中国人民银行", orgType := orgTypeConstituentDept
      superior := some stateCouncilOrgId, territory := cnNationalTerritoryId
      functions := ["monetary_policy", "financial_regulation"]
      begins := 19830917, ending := none, basisRef := "国务院组织法、中国人民银行法" }
  , { org := naoOrgId, name := "审计署", orgType := orgTypeConstituentDept
      superior := some stateCouncilOrgId, territory := cnNationalTerritoryId
      functions := ["national_audit"]
      begins := 19830915, ending := none, basisRef := "宪法第91条、国务院组织法、审计法" }
  , { org := csrcOrgId, name := "中国证券监督管理委员会", orgType := orgTypeDirectPublicInstitution
      superior := some stateCouncilOrgId, territory := cnNationalTerritoryId
      functions := ["securities_supervision", "investor_protection"]
      begins := 19980401, ending := some (20230310, .reclassified)
      successor := some csrcOrgId, basisRef := "1998年国务院机构改革（原国务院直属正部级事业单位）" }
  , { org := csrcOrgId, name := "中国证券监督管理委员会", orgType := orgTypeDirectAdminAgency
      superior := some stateCouncilOrgId, territory := cnNationalTerritoryId
      functions := ["securities_supervision", "corporate_bond_issuance_review"]
      begins := 20230310, ending := none
      basisRef := "2023年国务院机构改革方案（2023-03-10十四届全国人大一次会议批准，调整为国务院直属机构）" }
  , { org := nfraOrgId, name := "国家金融监督管理总局", orgType := orgTypeDirectAdminAgency
      superior := some stateCouncilOrgId, territory := cnNationalTerritoryId
      functions := ["financial_supervision", "investor_protection"]
      begins := 20230310, ending := none
      basisRef := "2023年国务院机构改革方案（2023-03-10批准组建，2023-05-18正式挂牌，国务院直属机构）" }
  , { org := shanghaiGovOrgId, name := "上海市人民政府", orgType := orgTypeProvincialGov
      superior := some stateCouncilOrgId, territory := shanghaiTerritoryId
      functions := ["provincial_administration"]
      begins := 19491001, ending := none, basisRef := "宪法、地方组织法" }
  , { org := shZhabeiGovOrgId, name := "上海市闸北区人民政府", orgType := orgTypeLocalDistrictGov
      superior := some shanghaiGovOrgId, territory := shZhabeiOldId
      functions := ["district_administration"]
      begins := 19560101, ending := some (20151013, .merged)
      successor := some shJinganNewGovOrgId, basisRef := "国函〔2015〕183号" }
  , { org := shJinganNewGovOrgId, name := "上海市静安区人民政府（新）", orgType := orgTypeLocalDistrictGov
      superior := some shanghaiGovOrgId, territory := shJinganNewId
      functions := ["district_administration"]
      begins := 20151013, ending := none, basisRef := "国函〔2015〕183号" }
  , { org := samplePublicInstOrgId, name := "示例国务院直属事业单位（无规章制定授权）"
      orgType := orgTypeDirectPublicInstitution
      superior := some stateCouncilOrgId, territory := cnNationalTerritoryId
      functions := ["research_service"]
      begins := 20000101, ending := none, basisRef := "示例机构设置文件" }
  , { org := sampleThirdAgencyOrgId, name := "示例第三方机构", orgType := orgTypeOther
      superior := some stateCouncilOrgId, territory := cnNationalTerritoryId
      functions := ["general_coordination"]
      begins := 20000101, ending := none, basisRef := "示例机构设置文件" }
  ]

/-- 示例带时间区间的组织关系（成员、上级、监督与承继关系）。 -/
def sampleOrgRelations : List OrgRelation :=
  [ { subject := pbocOrgId, relation := .constituentMemberOf, object := stateCouncilOrgId
      begins := 19830917, ending := none, basisRef := "国务院组织法" }
  , { subject := csrcOrgId, relation := .custom "direct_agency_of", object := stateCouncilOrgId
      begins := 20230310, ending := none, basisRef := "2023年国务院机构改革方案" }
  , { subject := shanghaiGovOrgId, relation := .superiorOf, object := shJinganNewGovOrgId
      begins := 20151013, ending := none, basisRef := "地方组织法、国函〔2015〕183号" }
  , { subject := shJinganNewGovOrgId, relation := .successorOf, object := shZhabeiGovOrgId
      begins := 20151013, ending := none, basisRef := "国函〔2015〕183号" }
  ]

/-- 2024 年《国务院组织法》第 14 条第 2 款项下，以“具有行政管理职能的直属机构”路径
授予中国证监会的部门规章制定权限模型（自 `2024-03-11` 施行；`provision` 为 `none` 因
2024 年《国务院组织法》正文尚未作为独立语料入库，衔接的 2023 年《立法法》第 91 条见 `citation`）。 -/
def csrcDepartmentalRuleGrant2024 : AuthorityGrant :=
  { grantId := "sc-organic-2024-art14-csrc-rule"
    source := .inherent
    grantor := none
    grantee := csrcOrgId
    allowedGranteeTypes := departmentalRulemakingTypes2024
    matters := ["securities_supervision", "corporate_bond_issuance_review"]
    territory := .dynamicDivision cnNationalTerritoryId
    begins := 20240311
    ending := none
    redelegationAllowed := false
    basis :=
      { sourceKind := "organic_law"
        title := "中华人民共和国国务院组织法（2024年修订）"
        provision := none
        citation := "2024年《国务院组织法》第14条第2款（与2023年《立法法》第91条第1款衔接）" } }

/-- 2023 年《立法法》第 91 条第 1 款（直接锚定已入库语料 `legislation_law` 第 91 条第 1 款）。 -/
def csrcLegislationArt91Grant2023 : AuthorityGrant :=
  { grantId := "legislation-2023-art91-csrc-rule"
    source := .inherent
    grantor := none
    grantee := csrcOrgId
    allowedGranteeTypes := departmentalRulemakingTypes2024
    matters := ["securities_supervision", "corporate_bond_issuance_review"]
    territory := .dynamicDivision cnNationalTerritoryId
    begins := 20230315
    ending := none
    redelegationAllowed := false
    basis :=
      { sourceKind := "legislation_law"
        title := "中华人民共和国立法法（2023年修正）"
        provision := some ⟨"legislation_law", ⟨91, 0⟩, [1]⟩
        citation := "2023年《立法法》第91条第1款" } }

/-- 若误以“直属机构”路径为普通国务院直属事业单位主张规章制定权，
即使该机构在组织上隶属于国务院（`superior = some stateCouncilOrgId`），仍因机构类型不符被拒绝。 -/
def samplePublicInstDirectAgencyClaim : AuthorityGrant :=
  { csrcDepartmentalRuleGrant2024 with
    grantId := "invalid-public-inst-direct-agency-claim"
    grantee := samplePublicInstOrgId
    matters := ["research_service"] }

/-- 示例有期限专项授权（测试期限届满与禁止转授权边界）。 -/
def csrcTempDelegationGrant : AuthorityGrant :=
  { grantId := "sample-temp-delegation-csrc"
    source := .specificDelegation
    grantor := some stateCouncilOrgId
    grantee := csrcOrgId
    allowedGranteeTypes := [orgTypeDirectAdminAgency]
    matters := ["pilot_bond_registration"]
    territory := .dynamicDivision cnNationalTerritoryId
    begins := 20230501
    ending := some (20250501, .expired)
    redelegationAllowed := false
    basis :=
      { sourceKind := "state_council_regulation"
        title := "示例专项授权决定"
        citation := "2023-05-01 至 2025-05-01（半开区间）" } }

/-- 2023 年机构改革与 2024 年《国务院组织法》第 14 条核心回归定理：
1. 同一 `OrgId`（`csrcOrgId`）在 2022-06-01 为 `orgTypeDirectPublicInstitution`，在 2024-05-01 为 `orgTypeDirectAdminAgency`；
2. 2024-05-01 证监会在职责范围内依 2024《国务院组织法》第 14 条与 2023《立法法》第 91 条制定部门规章 → `.authorized`；
3. 2024-03-10（2024《国务院组织法》施行前一日）按该依据主张 → `.denied .beforeGrantEffective`；
4. 越权事项（如已划转国家金融监管总局的 `investor_protection`）→ `.denied .outsideMatterScope`；
5. 普通国务院直属事业单位虽隶属国务院（`superior = some stateCouncilOrgId`），仍 → `.denied .ineligibleOrgType`；
6. 有期限专项授权在期满日 `2025-05-01` → `.denied (.grantEnded .expired)`；
7. 第三方机构试图代为行使专项授权 → `.denied .prohibitedRedelegation`；
8. 未查明事实与需有权机关裁决的情形保持明确未决，绝不假定布尔值。 -/
theorem csrc_2023_reform_and_2024_organic_law_regression :
    -- 1. 同一机构跨日期法定类型变更
    (match resolveOrgAt sampleOrgs csrcOrgId 20220601, resolveOrgAt sampleOrgs csrcOrgId 20240501 with
      | .active rBefore, .active rAfter =>
        rBefore.orgType == orgTypeDirectPublicInstitution &&
        rAfter.orgType == orgTypeDirectAdminAgency
      | _, _ => false) = true ∧
    -- 2a. 2024-05-01 依 2024《国务院组织法》第14条获授权（含地域锚定）
    (match evaluateAuthorityWithTerritories sampleOrgs sampleTerritories csrcDepartmentalRuleGrant2024
        ⟨csrcOrgId, "corporate_bond_issuance_review", 20240501, .established, .established, .negated, false⟩ with
      | .authorized _ rec => rec.orgType == orgTypeDirectAdminAgency
      | _ => false) = true ∧
    -- 2b. 2023-06-01 依 2023《立法法》第91条获授权
    (match evaluateAuthorityWithTerritories sampleOrgs sampleTerritories csrcLegislationArt91Grant2023
        ⟨csrcOrgId, "securities_supervision", 20230601, .established, .established, .negated, false⟩ with
      | .authorized _ rec => rec.orgType == orgTypeDirectAdminAgency
      | _ => false) = true ∧
    -- 3. 2024《国务院组织法》施行前一日不得适用该条文依据
    evaluateAuthorityWithTerritories sampleOrgs sampleTerritories csrcDepartmentalRuleGrant2024
      ⟨csrcOrgId, "securities_supervision", 20240310, .established, .established, .negated, false⟩ =
      .denied .beforeGrantEffective ∧
    -- 4. 越权事项（如已划出职责）被拒绝
    evaluateAuthorityWithTerritories sampleOrgs sampleTerritories csrcDepartmentalRuleGrant2024
      ⟨csrcOrgId, "investor_protection", 20240501, .established, .established, .negated, false⟩ =
      .denied .outsideMatterScope ∧
    -- 5. 单一组织隶属关系（隶属国务院）不能替代法定规章制定主体资格
    (match resolveOrgAt sampleOrgs samplePublicInstOrgId 20240501 with
      | .active r => r.superior == some stateCouncilOrgId
      | _ => false) = true ∧
    evaluateAuthorityWithTerritories sampleOrgs sampleTerritories samplePublicInstDirectAgencyClaim
      ⟨samplePublicInstOrgId, "research_service", 20240501, .established, .established, .negated, false⟩ =
      .denied .ineligibleOrgType ∧
    -- 6. 期限边界：最后一日 2025-04-30 有效，届满日 2025-05-01 终止
    (match evaluateAuthorityWithTerritories sampleOrgs sampleTerritories csrcTempDelegationGrant
        ⟨csrcOrgId, "pilot_bond_registration", 20250430, .established, .established, .negated, false⟩ with
      | .authorized _ _ => true
      | _ => false) = true ∧
    evaluateAuthorityWithTerritories sampleOrgs sampleTerritories csrcTempDelegationGrant
      ⟨csrcOrgId, "pilot_bond_registration", 20250501, .established, .established, .negated, false⟩ =
      .denied (.grantEnded .expired) ∧
    -- 7. 禁止转授权
    evaluateAuthorityWithTerritories sampleOrgs sampleTerritories csrcTempDelegationGrant
      ⟨sampleThirdAgencyOrgId, "pilot_bond_registration", 20240501, .established, .established, .negated, false⟩ =
      .denied .prohibitedRedelegation ∧
    -- 8. 未查明事实与需有权机关裁决的情形保持明确未决
    evaluateAuthorityWithTerritories sampleOrgs sampleTerritories csrcDepartmentalRuleGrant2024
      ⟨csrcOrgId, "securities_supervision", 20240501, .established, .undetermined, .negated, false⟩ =
      .undetermined .exerciseConditionUndetermined ∧
    evaluateAuthorityWithTerritories sampleOrgs sampleTerritories csrcDepartmentalRuleGrant2024
      ⟨csrcOrgId, "securities_supervision", 20240501, .established, .established, .negated, true⟩ =
      .undetermined .requiresCompetentAdjudication :=
  ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩

/-- 实体法职权、行政委托、机构撤销/合并与带时态组织关系回归验证：
1. 实体法职权（`.statutorySubstantive`）：改革前证监会在 `2022-06-01` 虽为“国务院直属事业单位”，
   仍可依实体法特别授权行使证券监管职权，与 2024 年组织法“直属机构”路径明确区分；
2. 行政委托（`.entrustment`）：受托主体在委托机关存续且委托范围内可行使职权，但缺省禁止转委托；
   一旦委托机关撤销/合并（2015-10-13 撤销的原闸北区政府），在 2016-06-01 委托即因委托机关不再存续而被拒绝；
3. 已撤销/合并的机构自身（原闸北区政府）在 2016-06-01 不得继续行使职权（`.denied .granteeNotActive`）；
4. 带时态组织关系（`sampleOrgRelations`）：央行属国务院组成部门、证监会自 `2023-03-10` 起为国务院直属机构、
   上海市政府为新静安区政府上级、新静安区政府自 `2015-10-13` 起承继原闸北区政府。 -/
theorem substantive_entrustment_dissolution_and_relations_regression :
    let csrcPre2023Substantive : AuthorityGrant :=
      { grantId := "securities-law-csrc-substantive"
        source := .statutorySubstantive
        grantor := none
        grantee := csrcOrgId
        allowedGranteeTypes := [orgTypeDirectPublicInstitution, orgTypeDirectAdminAgency]
        matters := ["securities_supervision"]
        territory := .dynamicDivision cnNationalTerritoryId
        begins := 19990701
        ending := none
        redelegationAllowed := false
        basis :=
          { sourceKind := "substantive_law"
            title := "中华人民共和国证券法"
            citation := "实体法授予国务院证券监督管理机构监管职权（1999-07-01施行）" } }
    let zhabeiEntrustment : AuthorityGrant :=
      { grantId := "zhabei-gov-entrustment"
        source := .entrustment
        grantor := some shZhabeiGovOrgId
        grantee := sampleThirdAgencyOrgId
        allowedGranteeTypes := []
        matters := ["local_inspection"]
        territory := .dynamicDivision shZhabeiOldId
        begins := 20140101
        ending := none
        redelegationAllowed := false
        basis :=
          { sourceKind := "administrative_entrustment"
            title := "示例行政委托书"
            citation := "原闸北区人民政府行政委托" } }
    let zhabeiOwnGrant : AuthorityGrant :=
      { grantId := "zhabei-gov-inherent"
        source := .inherent
        grantor := none
        grantee := shZhabeiGovOrgId
        allowedGranteeTypes := [orgTypeLocalDistrictGov]
        matters := ["district_administration"]
        territory := .dynamicDivision shZhabeiOldId
        begins := 19560101
        ending := none
        redelegationAllowed := false
        basis :=
          { sourceKind := "organic_law"
            title := "地方各级人民代表大会和地方各级人民政府组织法"
            citation := "市辖区人民政府职权" } }
    -- 1. 改革前实体法职权在 2022-06-01 成立
    (match evaluateAuthorityWithTerritories sampleOrgs sampleTerritories csrcPre2023Substantive
        ⟨csrcOrgId, "securities_supervision", 20220601, .established, .established, .negated, false⟩ with
      | .authorized _ rec => rec.orgType == orgTypeDirectPublicInstitution
      | _ => false) = true ∧
    -- 2a. 合并前（2015-06-01）原闸北区政府行政委托有效
    (match evaluateAuthorityWithTerritories sampleOrgs sampleTerritories zhabeiEntrustment
        ⟨sampleThirdAgencyOrgId, "local_inspection", 20150601, .established, .established, .negated, false⟩ with
      | .authorized _ _ => true
      | _ => false) = true ∧
    -- 2b. 合并前尝试转委托给其他主体被拒绝
    evaluateAuthorityWithTerritories sampleOrgs sampleTerritories zhabeiEntrustment
      ⟨samplePublicInstOrgId, "local_inspection", 20150601, .established, .established, .negated, false⟩ =
      .denied .prohibitedRedelegation ∧
    -- 2c. 合并后（2016-06-01）原闸北区政府已撤销，委托因委托机关不再存续而被拒绝
    evaluateAuthority sampleOrgs zhabeiEntrustment
      ⟨sampleThirdAgencyOrgId, "local_inspection", 20160601, .established, .established, .negated, false⟩ =
      .denied .grantorNotActive ∧
    -- 3. 已撤销的原闸北区政府自身在合并后不得继续行使职权
    evaluateAuthority sampleOrgs zhabeiOwnGrant
      ⟨shZhabeiGovOrgId, "district_administration", 20160601, .established, .established, .negated, false⟩ =
      .denied .granteeNotActive ∧
    -- 4. 带时态组织关系
    hasActiveRelationAt sampleOrgRelations pbocOrgId .constituentMemberOf stateCouncilOrgId 20240501 = true ∧
    hasActiveRelationAt sampleOrgRelations csrcOrgId (.custom "direct_agency_of") stateCouncilOrgId 20220601 = false ∧
    hasActiveRelationAt sampleOrgRelations csrcOrgId (.custom "direct_agency_of") stateCouncilOrgId 20240501 = true ∧
    hasActiveRelationAt sampleOrgRelations shanghaiGovOrgId .superiorOf shJinganNewGovOrgId 20160601 = true ∧
    hasActiveRelationAt sampleOrgRelations shJinganNewGovOrgId .successorOf shZhabeiGovOrgId 20160601 = true := by
  dsimp only
  exact ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩

/-! ## 4. 2021-04-29 全国人大常委会自贸试验区暂时调整适用有关法律规定决定 -/

/-- 《中华人民共和国会计法》第 36 条第 1 款受控测试全国文本效力窗口：
用于隔离检验“全国文本有效”与“自贸区暂时调整适用”的分离性质
（注：现实中 2017 年修正《会计法》已于 2024 年 6 月 28 日由十四届全国人大常委会第十次会议修改、
2024 年 7 月 1 日施行；下方回归同时验证无后续记录时的 `.postExpiryUndetermined` 及登记修法后的
`.supersededBySubsequentAmendment` 分支）。 -/
def accountingLawArt36Scope : ValidityScope :=
  .provision "accounting_law" ⟨36, 0⟩ [1]

def accountingLawControlledWindow : ProvisionWindow :=
  { scope := .corpus "accounting_law"
    begins := 20171105
    ending := none }

/-- 2021 年 4 月 29 日第十三届全国人大常委会第二十八次会议通过的
《关于授权国务院在自由贸易试验区暂时调整适用有关法律规定的决定》回归模型：
- 通过时依据 **2015 年《立法法》第 13 条**（2023 年《立法法》修正后重编为**第 16 条**并增补第 2 款）；
- 施行日期：`2021-07-01`；授权期限：三年，半开区间 `[20210701, 20240701)`；
- 涉及七部法律（民办教育促进法、会计法、注册会计师法、拍卖法、银行业监督管理法、商业银行法、保险法），
  此处以《会计法》第 36 条第 1 款（代理记账业务审批改革）为具体条款验证样例；
- 主试点区域：自由贸易试验区；参照执行区域：自贸试验区所在县、不设区的市、市辖区的其他区域；
- 默认 `postExpiry := .noneRecorded`：期满后不推定继续调整，也不在无后续决定时静默推定恢复。 -/
def ftzAccountingAdj2021 : TempAdjustment :=
  { adjustmentId := "npcsc-20210429-ftz-accounting-art36-p1"
    targetScope := accountingLawArt36Scope
    kind := .adjust
    grantor := npcscOrgId
    grantee := stateCouncilOrgId
    allowedGrantorTypes := [orgTypeNationalLegislature, orgTypeStandingCommittee]
    allowedGranteeTypes := [orgTypeCentralGovernment]
    territory := .functionalZone pilotFtzTerritoryId
    referenceTerritories := [.referenceArea pilotFtzTerritoryId pilotFtzHostCountyId]
    matters := ["bookkeeping_agency_approval"]
    begins := 20210701
    ending := 20240701
    adjustmentContent := "在自由贸易试验区内暂时调整适用《会计法》第36条第1款有关中介机构从事代理记账业务审批规定；所在县、不设区的市、市辖区其他区域参照执行。"
    basis :=
      { sourceKind := "npc_sc_decision"
        title := "全国人民代表大会常务委员会关于授权国务院在自由贸易试验区暂时调整适用有关法律规定的决定"
        provision := none
        citation := "2021年4月29日第十三届全国人大常委会第二十八次会议依据2015年《立法法》第13条（2023年修正后为第16条）通过，2021年7月1日起施行，期限三年" }
    postExpiry := .noneRecorded }

/-- 自贸试验区 2021 年授权决定全维度回归验证（全程使用同日耦合的 `evaluateProvisionWithAdjustments`）：
1. 全国文本效力始终为 `.determined .inForce`（局部暂时调整绝不将全国文本标为废止/无效）；
2. 施行前一日（`2021-06-30`）即使在自贸区内也适用原法 `.inForceUnmodified`；
3. 期间内（`2022-05-01`）自贸区内 → `.temporarilyAdjusted ... false`；
4. 同日（`2022-05-01`）区外且非参照区 → `.inForceUnmodified`；
5. 同日（`2022-05-01`）自贸区所在县等参照执行区域：参照条件成立 → `.temporarilyAdjusted ... true`；参照条件未查明 → `.undetermined`；
6. 同日（`2022-05-01`）功能区地理归属无法确定 → `.undetermined .territoryMembershipUndetermined`；
7. 届满日（`2024-07-01`）无后续修法/延长/恢复记录 → `.postExpiryUndetermined`（不推定延续亦不推定恢复）；
8. 显式登记后续恢复决定后，即使功能区归属未知（`.undetermined`），也一致返回 `.inForceUnmodified`；
   显式登记延长或修法决定后，分别给出 `.temporarilyAdjusted` 与 `.supersededBySubsequentAmendment`；
9. 若全国文本本身已废止（`.repealed`），同日耦合查询返回 `.textNotInForce .repealed`（绝不复活已废止条文）。 -/
theorem ftz_2021_temp_adjustment_regression :
    let rows := [accountingLawControlledWindow]
    let repealedRows : List ProvisionWindow :=
      [{ scope := .corpus "accounting_law", begins := 20171105, ending := some (20220101, .repealed) }]
    let restoredAdj := { ftzAccountingAdj2021 with postExpiry := .restored 20240701 "示例恢复决定" }
    let extendedAdj := { ftzAccountingAdj2021 with postExpiry := .extended 20260701 "示例延长授权决定" }
    let amendedAdj := { ftzAccountingAdj2021 with postExpiry := .amended 20240701 "2024年修正会计法（2024-07-01施行）" }
    -- 1. 全国文本本身仍为现行有效（严格区别于全国废止）
    resolveProvision rows "accounting_law" ⟨36, 0⟩ [1] 20220501 =
      .determined .inForce (.inherited accountingLawControlledWindow) ∧
    -- 2. 施行前一日（2021-06-30）区内仍适用原法
    evaluateProvisionWithAdjustments (fun _ => false) [] rows sampleOrgs sampleTerritories
      [(ftzAccountingAdj2021, ⟨20210630, "bookkeeping_agency_approval", .established, .negated, .negated⟩)]
      "accounting_law" ⟨36, 0⟩ [1] 20210630 = .inForceUnmodified ∧
    -- 3. 期间内（2022-05-01）自贸区内暂时调整适用
    evaluateProvisionWithAdjustments (fun _ => false) [] rows sampleOrgs sampleTerritories
      [(ftzAccountingAdj2021, ⟨20220501, "bookkeeping_agency_approval", .established, .negated, .negated⟩)]
      "accounting_law" ⟨36, 0⟩ [1] 20220501 = .temporarilyAdjusted ftzAccountingAdj2021 false ∧
    -- 4. 同日区外不受影响
    evaluateProvisionWithAdjustments (fun _ => false) [] rows sampleOrgs sampleTerritories
      [(ftzAccountingAdj2021, ⟨20220501, "bookkeeping_agency_approval", .negated, .negated, .negated⟩)]
      "accounting_law" ⟨36, 0⟩ [1] 20220501 = .inForceUnmodified ∧
    -- 5a. 同日所在县等参照执行区域（参照条件确认成立）
    evaluateProvisionWithAdjustments (fun _ => false) [] rows sampleOrgs sampleTerritories
      [(ftzAccountingAdj2021, ⟨20220501, "bookkeeping_agency_approval", .negated, .established, .established⟩)]
      "accounting_law" ⟨36, 0⟩ [1] 20220501 = .temporarilyAdjusted ftzAccountingAdj2021 true ∧
    -- 5b. 同日参照执行条件未查明 → 保持未决
    evaluateProvisionWithAdjustments (fun _ => false) [] rows sampleOrgs sampleTerritories
      [(ftzAccountingAdj2021, ⟨20220501, "bookkeeping_agency_approval", .negated, .established, .undetermined⟩)]
      "accounting_law" ⟨36, 0⟩ [1] 20220501 = .undetermined .territoryMembershipUndetermined ∧
    -- 6. 同日功能区范围无法确定 → 保持未决
    evaluateProvisionWithAdjustments (fun _ => false) [] rows sampleOrgs sampleTerritories
      [(ftzAccountingAdj2021, ⟨20220501, "bookkeeping_agency_approval", .undetermined, .negated, .negated⟩)]
      "accounting_law" ⟨36, 0⟩ [1] 20220501 = .undetermined .territoryMembershipUndetermined ∧
    -- 7. 期满日（2024-07-01）无后续决定记录 → 明确未决（不推定延续或恢复）
    evaluateProvisionWithAdjustments (fun _ => false) [] rows sampleOrgs sampleTerritories
      [(ftzAccountingAdj2021, ⟨20240701, "bookkeeping_agency_approval", .established, .negated, .negated⟩)]
      "accounting_law" ⟨36, 0⟩ [1] 20240701 = .postExpiryUndetermined ftzAccountingAdj2021 ∧
    -- 8a. 明确恢复决定生效后，即使功能区归属未知（`.undetermined`）也一致恢复为 `.inForceUnmodified`
    evaluateProvisionWithAdjustments (fun _ => false) [] rows sampleOrgs sampleTerritories
      [(restoredAdj, ⟨20240701, "bookkeeping_agency_approval", .undetermined, .negated, .negated⟩)]
      "accounting_law" ⟨36, 0⟩ [1] 20240701 = .inForceUnmodified ∧
    -- 8b. 登记延长授权决定（延至 2026-07-01）→ 延长期内继续暂时调整
    evaluateProvisionWithAdjustments (fun _ => false) [] rows sampleOrgs sampleTerritories
      [(extendedAdj, ⟨20250101, "bookkeeping_agency_approval", .established, .negated, .negated⟩)]
      "accounting_law" ⟨36, 0⟩ [1] 20250101 = .temporarilyAdjusted extendedAdj false ∧
    -- 8c. 登记明确修法决定（2024-07-01 施行修订后法律）→ 标注已由后续修法替代
    evaluateProvisionWithAdjustments (fun _ => false) [] rows sampleOrgs sampleTerritories
      [(amendedAdj, ⟨20240701, "bookkeeping_agency_approval", .established, .negated, .negated⟩)]
      "accounting_law" ⟨36, 0⟩ [1] 20240701 =
      .supersededBySubsequentAmendment amendedAdj "2024年修正会计法（2024-07-01施行）" ∧
    -- 9. 若全国文本本身已废止，区域调整不会错误复活
    evaluateProvisionWithAdjustments (fun _ => false) [] repealedRows sampleOrgs sampleTerritories
      [(ftzAccountingAdj2021, ⟨20220501, "bookkeeping_agency_approval", .established, .negated, .negated⟩)]
      "accounting_law" ⟨36, 0⟩ [1] 20220501 = .textNotInForce .repealed := by
  dsimp only
  exact ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩

/-! ## 5. 与 `DatedReference.resolveProvisionWith` 的端到端授权桥接验证 -/

/-- 端到端桥接算例：由 `verifyBoundaryExceptionWith` 将组织法权限、地域锚定、
授权标识绑定与起止日存续核验直接注入 `DatedReference.resolveProvisionWith`：
1. 经有效授权且 `ex.authorityRef == grant.grantId`、请求日期落于例外窗口内的证书背书 → `.determined .inForce (.direct ...)`；
2. 禁止转授权（第三方机构行使）→ `.conflict`；
3. 无关授权（`grantId` 与 `ex.authorityRef` 不一致，如证监会部门规章授权）→ `.conflict`；
4. 跨时期冒用已撤销机关（如 2015 年撤销的原闸北区政府以 2014 年日期请求背书 2024 年例外）→ `.conflict`。 -/
theorem dated_reference_boundary_exception_org_bridge_regression :
    let lawWin : ProvisionWindow :=
      { scope := .corpus "sample_statute", begins := 20240701, ending := none }
    let earlyArtWin : ProvisionWindow :=
      { scope := .provision "sample_statute" ⟨10, 0⟩ [], begins := 20240315, ending := none }
    let ex : BoundaryException :=
      { kind := .earlyCommencement
        ancestorScope := .corpus "sample_statute"
        targetScope := .provision "sample_statute" ⟨10, 0⟩ []
        begins := 20240315
        ending := some 20240701
        authorityRef := "npcsc-statute-commencement-power" }
    let validGrant : AuthorityGrant :=
      { grantId := "npcsc-statute-commencement-power"
        source := .inherent
        grantor := none
        grantee := npcscOrgId
        allowedGranteeTypes := [orgTypeStandingCommittee]
        matters := ["early_commencement_clause"]
        territory := .dynamicDivision cnNationalTerritoryId
        begins := 20240315
        ending := some (20240701, .expired)
        redelegationAllowed := false
        basis :=
          { sourceKind := "npc_sc_decision"
            title := "全国人大常委会提前施行附则条款"
            citation := "2024-03-15 至 2024-07-01" } }
    let staleDissolvedGrant : AuthorityGrant :=
      { grantId := "npcsc-statute-commencement-power"
        source := .inherent
        grantor := none
        grantee := shZhabeiGovOrgId
        allowedGranteeTypes := [orgTypeLocalDistrictGov]
        matters := ["early_commencement_clause"]
        territory := .dynamicDivision shZhabeiOldId
        begins := 20100101
        ending := none
        redelegationAllowed := false
        basis :=
          { sourceKind := "organic_law"
            title := "反例：已撤销机关开放式授权"
            citation := "用于检验 request.day 与 ex.begins 绑定" } }
    let validReq : AuthorityRequest :=
      ⟨npcscOrgId, "early_commencement_clause", 20240401, .established, .established, .negated, false⟩
    let redelegReq : AuthorityRequest :=
      ⟨sampleThirdAgencyOrgId, "early_commencement_clause", 20240401, .established, .established, .negated, false⟩
    let unrelatedReq : AuthorityRequest :=
      ⟨csrcOrgId, "corporate_bond_issuance_review", 20240401, .established, .established, .negated, false⟩
    let staleReq : AuthorityRequest :=
      ⟨shZhabeiGovOrgId, "early_commencement_clause", 20140101, .established, .established, .negated, false⟩
    let validCerts : List BoundaryExceptionCert := [⟨ex, validGrant, validReq⟩]
    let redelegCerts : List BoundaryExceptionCert := [⟨ex, validGrant, redelegReq⟩]
    let unrelatedCerts : List BoundaryExceptionCert := [⟨ex, csrcDepartmentalRuleGrant2024, unrelatedReq⟩]
    let staleCerts : List BoundaryExceptionCert := [⟨ex, staleDissolvedGrant, staleReq⟩]
    resolveProvisionWith (verifyBoundaryExceptionWith sampleOrgs sampleTerritories validCerts) [ex]
      [lawWin, earlyArtWin] "sample_statute" ⟨10, 0⟩ [] 20240401 =
      .determined .inForce (.direct earlyArtWin) ∧
    resolveProvisionWith (verifyBoundaryExceptionWith sampleOrgs sampleTerritories redelegCerts) [ex]
      [lawWin, earlyArtWin] "sample_statute" ⟨10, 0⟩ [] 20240401 = .conflict ∧
    resolveProvisionWith (verifyBoundaryExceptionWith sampleOrgs sampleTerritories unrelatedCerts) [ex]
      [lawWin, earlyArtWin] "sample_statute" ⟨10, 0⟩ [] 20240401 = .conflict ∧
    resolveProvisionWith (verifyBoundaryExceptionWith sampleOrgs sampleTerritories staleCerts) [ex]
      [lawWin, earlyArtWin] "sample_statute" ⟨10, 0⟩ [] 20240401 = .conflict := by
  dsimp only
  exact ⟨rfl, rfl, rfl, rfl⟩

end CnLaw.Semantics.OrganizationAuthority
