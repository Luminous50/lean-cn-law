import CnLaw.Kernel.Organization
import CnLaw.Kernel.DatedReference
import CnLaw.Kernel.TextPosition
import CnLaw.Kernel.Edition
import CnLaw.Semantics.Legislation.Authority
import CnLaw.Semantics.Legislation.Conflict
import CnLaw.Semantics.Legislation.Rules
import CnLaw.Generated.LegislationLaw

/-!
# CnLaw.Semantics.OrganizationAuthority — 版本化组织法、区划代码规则与跨规范授权回归模型

本模块将通用内核 `CnLaw.Kernel.Organization` 与现行及历史版本化中国法源连接（回应 #138），
不向通用内核硬编码任何中国特定机关枚举或法定权限，并严格区分**官方实证档案**与**受控假设算例**：

1. **平滑衔接既有《立法法》语义模型**：
   - 将 `Legislation.Body`、`Legislation.Authority`、`Legislation.Rules.Department` 统一映射到规范
     `OrgId` / `OrgType`，证明部门规章主体资格与 `Legislation.Rules.competentDepartment` 全输入等价；
   - `authorityGrantOfArt12` 与 `authorityRequestOfArt12` 严格沿用原 `Legislation.Grant` / `Exercise`
     登记的授权事项（经单射 `matterKeyOfReserved` 编码，不允许调用端覆写）、排除事项（`mayDelegateSubject`）、
     法律已制定限制（`governedByLaw`）、第 13 条要件与五年上限，并通过公历后继日 `nextYmdDay`
     精确换算半开截止日（杜绝任意延长期限或拼造非法日历日期）。
2. **官方实证档案一：区划代码规则与上海 2015–2016 闸北／静安合并**：
   - 形式化《行政区划代码管理办法》（民政部令第 79 号，2025-09-01 施行）第 6 条第 2–4 款、第 11、18 条
     并区分 GB/T 2260 非授权利源；
   - 分别记录国务院批复日（`2015-10-13`，国函〔2015〕183 号，市工作大会 `2015-11-04`）与新静安区
     第一届人大一次会议召开及新政权机关正式依法履职日（`2016-03-30`）。
3. **官方实证档案二：2023 年国务院机构改革与 2024 年《国务院组织法》第 14 条**：
   - 分别记录中国证监会 1998 年原直属事业单位阶段、`2023-03-10` 全国人大批准机构改革方案日、
     `2023-04-21` 证监会与国家发改委联合公告〔2023〕45 号启动企业债审核职责划转 6 个月过渡期
     （至 `2023-10-20`，`2023-10-23` 转常规，〔2023〕54 号）、以及 `2023-10-29` 证监会“三定”规定施行日
     （`2023-11-10` 公布），衔接 2023 年《立法法》第 91 条与 2024 年《国务院组织法》第 14 条，
     并验证允许转委托场景下必须具备显式 `DelegationLink` 链条（仅凭主体 `OrgType` 合格绝不放行）。
4. **官方实证档案三：2021-04-29 自贸试验区暂时调整决定与《会计法》2017→2024 双版本沿革**：
   - 通过 `CnLaw.Edition.Version` 与 `CnLaw.Edition.Event` 复现 2017 年修正《会计法》第 36 条第 1 款
     至 2024 年修正《会计法》（`2024-06-28` 通过，`2024-07-01` 施行）第 34 条第 1 款的真实版本切换与条号沿革；
   - 参照执行区域以显式 `TerritoryRelation.referenceExecutionFor` 为依据；验证与查询无关的地域档案冲突
     不会污染被查询条文。
5. **受控假设算例（明确与官方实证分离）**：
   - 在独立区块 `HypotheticalFixtures` 中检验期满无后续记录（`.postExpiryUndetermined`）、明确恢复、
     延长、修法分支，以及变界保码／改隶换码与废码复用拦截。
6. **与 `DatedReference.resolveProvisionWith` 的端到端授权桥接**：
   - 核验 `grantId`、`targetScope`、`kind`、实际查询日期 `queryDay`、地域锚定与授权链条的完整绑定，
     并证明同 `grantId` 跨法冒用、跨措施类型冒用、跨日期错配、禁止转授权与已撤销机关冒用全部被拒绝。
-/

namespace CnLaw.Semantics.OrganizationAuthority

open CnLaw.Organization
open CnLaw.DatedReference
open CnLaw.Semantics.Legislation

/-! ## 1. 公历 YYYYMMDD 校验与精确后继日换算（服务《立法法》第 12 条闭→半开区间桥接） -/

def isLeapYear (y : Nat) : Bool :=
  (y % 4 == 0 && y % 100 != 0) || y % 400 == 0

def daysInMonth (y m : Nat) : Nat :=
  match m with
  | 1 | 3 | 5 | 7 | 8 | 10 | 12 => 31
  | 4 | 6 | 9 | 11 => 30
  | 2 => if isLeapYear y then 29 else 28
  | _ => 0

/-- 校验 `YYYYMMDD` 整数键是否为合法公历日期（年份 ≥ 1，月份 1–12，日期 1..daysInMonth）。 -/
def isValidYmd (d : Nat) : Bool :=
  let y := d / 10000
  let m := (d / 100) % 100
  let day := d % 100
  decide (1 ≤ y) && decide (1 ≤ m) && decide (m ≤ 12) &&
    decide (1 ≤ day) && decide (day ≤ daysInMonth y m)

/-- 计算合法 `YYYYMMDD` 公历日期的次日（精确处理大小月、闰年二月及跨年）；非法日期返回 `none`。 -/
def nextYmdDay (d : Nat) : Option Nat :=
  if !isValidYmd d then none
  else
    let y := d / 10000
    let m := (d / 100) % 100
    let day := d % 100
    if day < daysInMonth y m then
      some (y * 10000 + m * 100 + (day + 1))
    else if m < 12 then
      some (y * 10000 + (m + 1) * 100 + 1)
    else
      some ((y + 1) * 10000 + 101)

/-- 公历次日严格大于原日期，且对任意合法 `YYYYMMDD` 日期 `x` 满足闭区间与半开区间的精确等价
(`x ≤ d ↔ x < d'`)。 -/
theorem nextYmdDay_exact_bound {d d' : Nat} (h : nextYmdDay d = some d') :
    d < d' ∧ ∀ x : Nat, isValidYmd x = true → (x ≤ d ↔ x < d') := by
  unfold nextYmdDay at h
  cases hv : isValidYmd d with
  | false => simp [hv] at h
  | true =>
    simp only [hv, Bool.not_true, Bool.false_eq_true, ↓reduceIte] at h
    have hv' := hv
    unfold isValidYmd at hv'
    simp only [Bool.and_eq_true, decide_eq_true_eq] at hv'
    rcases hv' with ⟨⟨⟨⟨hy, hm1⟩, hm12⟩, hd1⟩, hdm⟩
    have hle31 : ∀ y m, daysInMonth y m ≤ 31 := by
      intro y m
      unfold daysInMonth
      split <;> try omega
      split <;> omega
    have hdm31 : daysInMonth (d / 10000) ((d / 100) % 100) ≤ 31 := hle31 _ _
    have hsplit : d = (d / 10000) * 10000 + ((d / 100) % 100) * 100 + d % 100 := by omega
    by_cases hday : d % 100 < daysInMonth (d / 10000) ((d / 100) % 100)
    · simp only [hday, ↓reduceIte, Option.some.injEq] at h
      subst h
      constructor
      · omega
      · intro x _
        omega
    · simp only [hday, ↓reduceIte] at h
      have hdm_eq : d % 100 = daysInMonth (d / 10000) ((d / 100) % 100) := by omega
      by_cases hm : (d / 100) % 100 < 12
      · simp only [hm, ↓reduceIte, Option.some.injEq] at h
        subst h
        constructor
        · omega
        · intro x hx
          unfold isValidYmd at hx
          simp only [Bool.and_eq_true, decide_eq_true_eq] at hx
          rcases hx with ⟨⟨⟨⟨hxy, hxm1⟩, hxm12⟩, hxd1⟩, hxdm⟩
          have hxsplit : x = (x / 10000) * 10000 + ((x / 100) % 100) * 100 + x % 100 := by omega
          have hx31 : x % 100 ≤ 31 := Nat.le_trans hxdm (hle31 _ _)
          constructor
          · intro hle; omega
          · intro hlt
            by_cases hyeq : x / 10000 = d / 10000
            · by_cases hmeq : (x / 100) % 100 = (d / 100) % 100
              · rw [hyeq, hmeq] at hxdm
                omega
              · omega
            · omega
      · simp only [hm, ↓reduceIte, Option.some.injEq] at h
        subst h
        have hm_eq : (d / 100) % 100 = 12 := by omega
        have hdm12 : daysInMonth (d / 10000) 12 = 31 := rfl
        have hd31 : d % 100 = 31 := by rw [hm_eq, hdm12] at hdm_eq; exact hdm_eq
        constructor
        · omega
        · intro x hx
          unfold isValidYmd at hx
          simp only [Bool.and_eq_true, decide_eq_true_eq] at hx
          rcases hx with ⟨⟨⟨⟨hxy, hxm1⟩, hxm12⟩, hxd1⟩, hxdm⟩
          have hxsplit : x = (x / 10000) * 10000 + ((x / 100) % 100) * 100 + x % 100 := by omega
          have hxdm_le31 : x % 100 ≤ 31 := Nat.le_trans hxdm (hle31 _ _)
          constructor
          · intro hle; omega
          · intro hlt; omega

/-! ## 2. 与既有《立法法》模型的统一映射与严格第 12 条适配器（零并行机构模型） -/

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

/-- 《立法法》第 11 条法律保留事项到规范事项键的单射编码。 -/
def matterKeyOfReserved : ReservedMatter → String
  | .sovereignty => "legislation.art11.sovereignty"
  | .stateOrgans => "legislation.art11.state_organs"
  | .autonomousInstitutions => "legislation.art11.autonomous_institutions"
  | .crimePenalty => "legislation.art11.crime_penalty"
  | .politicalOrPersonalLiberty => "legislation.art11.political_or_personal_liberty"
  | .basicTax => "legislation.art11.basic_tax"
  | .takingPrivateProperty => "legislation.art11.taking_private_property"
  | .basicCivil => "legislation.art11.basic_civil"
  | .basicEconomic => "legislation.art11.basic_economic"
  | .litigationArbitration => "legislation.art11.litigation_arbitration"
  | .otherReserved => "legislation.art11.other_reserved"

theorem matterKeyOfReserved_injective (m₁ m₂ : ReservedMatter)
    (h : matterKeyOfReserved m₁ = matterKeyOfReserved m₂) : m₁ = m₂ := by
  cases m₁ <;> cases m₂ <;> simp [matterKeyOfReserved] at h ⊢

/-- 严格桥接 2023 年《立法法》第 12–13 条的 `Legislation.Grant`：
- 直接沿用 `g.matters`（经单射 `matterKeyOfReserved` 编码，调用端不可覆写事项列表）；
- 强制校验 `g.issuer ∈ {npc, standingCommittee}`、`g.recipient = stateCouncil`、
  `g.termsSpecified = true` 与第 13 条第 2 款五年期限上限；
- 校验 `g.startDay` 与 `g.lastDay` 均为合法 `YYYYMMDD` 公历日期，且由 `nextYmdDay g.lastDay`
  自动计算唯一真实半开截止日（调用端不可传入更晚日期拉长授权期）。 -/
def authorityGrantOfArt12 (grantId : String) (g : Grant)
    (territory : TerritoryRefMode) (citation : String) : Option AuthorityGrant :=
  if (g.issuer == .npc || g.issuer == .standingCommittee) &&
      g.recipient == .stateCouncil &&
      g.termsSpecified &&
      (g.differentTermSpecified || decide (g.lastDay ≤ g.fiveYearLastDay)) &&
      isValidYmd g.startDay &&
      decide (g.startDay ≤ g.lastDay) then
    match nextYmdDay g.lastDay with
    | none => none
    | some exclusiveEndDay =>
      some
        { grantId := grantId
          source := .specificDelegation
          grantor := orgIdOfBody g.issuer
          grantee := stateCouncilOrgId
          allowedGranteeTypes := [orgTypeCentralGovernment]
          matters := g.matters.map matterKeyOfReserved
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

/-- 严格桥接 `Legislation.Exercise` 为内核 `AuthorityRequest`：
完整保留公历日期合法性（`isValidYmd e.day`，拦截诸如 `20240631` 的非法日期）、第 12 条排除事项
（犯罪与刑罚、政治权利/人身自由、司法制度、“等事项”适用或未核查）以及第 14 条“已制定法律则相应
立法事项授权终止”（`governedByLaw`）限制。
其中 `furtherExclusions = .unexamined` 保留为 `.undetermined`，绝不静默放行。 -/
def authorityRequestOfArt12 (e : Exercise) (inTerritory : FactStatus) : AuthorityRequest :=
  let actorOrg : OrgId := (orgIdOfBody e.actor).getD ⟨"cn-legislation-other-body"⟩
  let excluded : FactStatus :=
    if e.governedByLaw || e.judicialSystem ||
        e.matter == .crimePenalty || e.matter == .politicalOrPersonalLiberty ||
        e.furtherExclusions == .applies then
      .established
    else if e.furtherExclusions == .unexamined then
      .undetermined
    else
      .negated
  { actor := actorOrg
    matter := matterKeyOfReserved e.matter
    day := e.day
    inTerritory := inTerritory
    conditionsMet := FactStatus.ofBool
      (isValidYmd e.day && e.practicalNeed && e.withinStatedScope && e.withinPurposeAndPrinciples)
    excludedByException := excluded
    requiresCompetentAdjudication := false }

/-- 桥接后的第 12 条授权与原 `Legislation.art12Authorized` 的无条件可靠性定理：
只要桥接请求在内核中获 `.authorized`（无需任何外部日期前置假设），则必满足原模型全部条件
`art12Authorized g e = true`（含公历日期合法、授权事项成员资格、排除事项清白、未制定法律、
真实截止日内、禁止转授权与五年期限）。 -/
theorem bridged_art12_authorized_implies_legislation_art12
    {orgs : List OrgRecord} {grantId : String} {g : Grant} {terr : TerritoryRefMode}
    {cit : String} {ag : AuthorityGrant} {e : Exercise} {inTerr : FactStatus}
    {gOut : AuthorityGrant} {rec : OrgRecord}
    (hbridge : authorityGrantOfArt12 grantId g terr cit = some ag)
    (hauth : evaluateAuthority orgs ag (authorityRequestOfArt12 e inTerr) = .authorized gOut rec) :
    art12Authorized g e = true := by
  unfold authorityGrantOfArt12 at hbridge
  split at hbridge
  · rename_i hcond
    cases hnext : nextYmdDay g.lastDay with
    | none => simp [hnext] at hbridge
    | some stop =>
      simp only [hnext, Option.some.injEq] at hbridge
      subst hbridge
      simp only [Bool.and_eq_true, Bool.or_eq_true, beq_iff_eq, decide_eq_true_eq] at hcond
      rcases hcond with ⟨⟨⟨⟨⟨hissuer, hrecip⟩, hterms⟩, hfive⟩, _⟩, _⟩
      obtain ⟨_, _, hact, hmat, _, _, _, _, hexc, hreqCond, _, _, hsrc⟩ :=
        evaluateAuthority_authorized_sound hauth
      have hsrc' := hsrc rfl
      have hactor : e.actor = .stateCouncil := by
        have hEq := hsrc'.1
        unfold authorityRequestOfArt12 at hEq
        cases ha : e.actor <;> simp [ha, orgIdOfBody, npcOrgId, npcscOrgId, stateCouncilOrgId] at hEq
        rfl
      have hmem : e.matter ∈ g.matters := by
        have hmem_map : matterKeyOfReserved e.matter ∈ g.matters.map matterKeyOfReserved :=
          List.contains_iff_mem.mp hmat
        rcases List.mem_map.mp hmem_map with ⟨m, hm_in, hm_eq⟩
        have heq := matterKeyOfReserved_injective m e.matter hm_eq
        subst heq
        exact hm_in
      have hconds : isValidYmd e.day = true ∧ e.practicalNeed = true ∧
          e.withinStatedScope = true ∧ e.withinPurposeAndPrinciples = true := by
        unfold authorityRequestOfArt12 at hreqCond
        dsimp only at hreqCond
        cases hdv : isValidYmd e.day <;> cases hp : e.practicalNeed <;>
          cases hs : e.withinStatedScope <;> cases hpp : e.withinPurposeAndPrinciples <;>
          simp [hdv, hp, hs, hpp, FactStatus.ofBool] at hreqCond ⊢
      have hdates : g.startDay ≤ e.day ∧ e.day ≤ g.lastDay := by
        simp only [AuthorityGrant.activeOn, AuthorityGrant.endDay, Option.map_some,
          intervalContains, authorityRequestOfArt12, Bool.and_eq_true] at hact
        have hbound := (nextYmdDay_exact_bound hnext).2 e.day hconds.1
        exact ⟨of_decide_eq_true hact.1, hbound.mpr (of_decide_eq_true hact.2)⟩
      have hexcl : e.governedByLaw = false ∧ mayDelegateSubject e.matter e.judicialSystem e.furtherExclusions = true := by
        unfold authorityRequestOfArt12 at hexc
        dsimp only at hexc
        cases hgov : e.governedByLaw with
        | true => simp [hgov] at hexc
        | false =>
          cases hjud : e.judicialSystem with
          | true => simp [hgov, hjud] at hexc
          | false =>
            cases hm : e.matter <;> cases hf : e.furtherExclusions <;>
              simp [hgov, hjud, hm, hf] at hexc ⊢ <;>
              decide
      unfold art12Authorized
      have hissuer_b : (g.issuer == .npc || g.issuer == .standingCommittee) = true := by
        rcases hissuer with h | h <;> simp [h]
      have hfive_b : (g.differentTermSpecified || decide (g.lastDay ≤ g.fiveYearLastDay)) = true := by
        rcases hfive with h | h <;> simp [h]
      simp [hissuer_b, hrecip, hactor, hterms, hmem, hconds.2.1, hconds.2.2.1, hconds.2.2.2,
        hexcl.1, hexcl.2, hdates.1, hdates.2, hfive_b]
  · cases hbridge

/-- 桥接后的第 12 条授权在受权机关以外的主体试图行使时，与 `Legislation.no_redelegation`
一致地拒绝转授权（《立法法》第 15 条第 2 款）。 -/
theorem bridged_art12_prohibits_redelegation (orgs : List OrgRecord) (grantId : String)
    (g : Grant) (terr : TerritoryRefMode) (cit : String) (ag : AuthorityGrant)
    (e : Exercise) (inTerr : FactStatus)
    (hdayValid : isValidYmd e.day = true)
    (hbridge : authorityGrantOfArt12 grantId g terr cit = some ag)
    (hstart : g.startDay ≤ e.day) (hend : e.day ≤ g.lastDay)
    (hne : e.actor ≠ .stateCouncil) :
    evaluateAuthority orgs ag (authorityRequestOfArt12 e inTerr) =
      .denied .prohibitedRedelegation := by
  unfold authorityGrantOfArt12 at hbridge
  split at hbridge
  · rename_i hcond
    cases hnext : nextYmdDay g.lastDay with
    | none => simp [hnext] at hbridge
    | some stop =>
      simp only [hnext, Option.some.injEq] at hbridge
      subst hbridge
      simp only [Bool.and_eq_true, Bool.or_eq_true, beq_iff_eq, decide_eq_true_eq] at hcond
      have hlt_stop : e.day < stop := (nextYmdDay_exact_bound hnext).2 e.day hdayValid |>.mp hend
      have hstart_lt_stop : g.startDay < stop := Nat.lt_of_le_of_lt hstart hlt_stop
      apply specific_delegation_no_redelegation
      · simp only [AuthorityGrant.validInterval, AuthorityGrant.endDay, Option.map_some, intervalValid]
        exact decide_eq_true hstart_lt_stop
      · simp only [AuthorityGrant.activeOn, AuthorityGrant.endDay, Option.map_some,
          intervalContains, authorityRequestOfArt12, Bool.and_eq_true]
        exact ⟨decide_eq_true hstart, decide_eq_true hlt_stop⟩
      · rfl
      · rcases hcond.1.1.1.1.1 with hi | hi <;> simp [orgIdOfBody, hi]
      · unfold authorityRequestOfArt12
        cases ha : e.actor <;>
          simp [ha, orgIdOfBody, npcOrgId, npcscOrgId, stateCouncilOrgId] at hne ⊢
  · cases hbridge

/-! ## 3. 版本化行政区划代码规则与官方实证档案（上海 2015 批复 vs 2016 机关正式成立） -/

/-- 《行政区划代码管理办法》（民政部令第 79 号，2025-06-30 公布，2025-09-01 施行）
第 6 条第 2–4 款规定的行政区划代码处置动作。 -/
inductive DivisionCodeAction where
  | issueNewCode
  | retireCode
  | retireOldAndIssueNew
  | retainExistingCode
  | adjustCorrespondingCode
  deriving DecidableEq, Repr

/-- 行政区划变更情形（完整覆盖《行政区划代码管理办法》第 6 条第 2、3、4 款）。 -/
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

-- 官方实证地域标识
def cnNationalTerritoryId : TerritoryId := ⟨"cn-national"⟩
def shanghaiTerritoryId : TerritoryId := ⟨"cn-shanghai"⟩
def shZhabeiOldId : TerritoryId := ⟨"cn-sh-zhabei-old"⟩
def shJinganOldId : TerritoryId := ⟨"cn-sh-jingan-old"⟩
def shJinganNewId : TerritoryId := ⟨"cn-sh-jingan-new"⟩
def pilotFtzTerritoryId : TerritoryId := ⟨"cn-pilot-ftz"⟩
def pilotFtzHostCountyId : TerritoryId := ⟨"cn-pilot-ftz-host-county"⟩

def shZhabeiOldBoundary : BoundaryId := ⟨"bnd-sh-zhabei-pre-20151013"⟩
def shJinganOldBoundary : BoundaryId := ⟨"bnd-sh-jingan-pre-20151013"⟩
def shJinganNewBoundary : BoundaryId := ⟨"bnd-sh-jingan-post-20151013"⟩

def gbt2260Code (c : String) : TerritoryCode := ⟨"GB/T 2260", c⟩

/-- **官方实证地域档案**（半开区间 `[begins, ending)`，不包含任何虚构测试区划）：
- 国务院 `2015-10-13` 批复《关于同意上海市调整部分行政区划的批复》（国函〔2015〕183 号，
  `2015-11-04` 上海市召开“撤二建一”工作大会）撤销原闸北区、原静安区（1960 年 1 月恢复建制），
  批准设立新的静安区；新政权机关正式成立日（`2016-03-30`）另见 `empiricalOrgs`；
- 自贸试验区及其所在县、不设区的市、市辖区节点。 -/
def empiricalTerritories : List TerritoryRecord :=
  [ { territory := cnNationalTerritoryId, name := "中华人民共和国", kind := "national"
      parent := none, boundary := ⟨"bnd-cn-national"⟩
      begins := 19491001, ending := none, basisRef := "宪法" }
  , { territory := shanghaiTerritoryId, name := "上海市", kind := "municipality"
      parent := some cnNationalTerritoryId, boundary := ⟨"bnd-shanghai"⟩
      begins := 19491001, ending := none, basisRef := "直辖市建制" }
  , { territory := shZhabeiOldId, name := "闸北区", kind := "district"
      parent := some shanghaiTerritoryId, boundary := shZhabeiOldBoundary
      begins := 19560101, ending := some (20151013, .merged)
      successor := some shJinganNewId, basisRef := "国函〔2015〕183号（2015-10-13国务院批复撤销）" }
  , { territory := shJinganOldId, name := "静安区（原）", kind := "district"
      parent := some shanghaiTerritoryId, boundary := shJinganOldBoundary
      begins := 19600101, ending := some (20151013, .merged)
      successor := some shJinganNewId, basisRef := "1960年1月恢复建制；国函〔2015〕183号批复撤销合并" }
  , { territory := shJinganNewId, name := "静安区（新）", kind := "district"
      parent := some shanghaiTerritoryId, boundary := shJinganNewBoundary
      begins := 20151013, ending := none
      basisRef := "国函〔2015〕183号（2015-10-13批复设立区划；2015-11-04工作大会；2016-03-30一届人大一次会议正式履职）" }
  , { territory := pilotFtzTerritoryId, name := "中国自由贸易试验区（试点范围）", kind := "functional_zone"
      parent := some cnNationalTerritoryId, boundary := ⟨"bnd-pilot-ftz-2021"⟩
      begins := 20130929, ending := none, basisRef := "国务院批准设立各自由贸易试验区总体方案" }
  , { territory := pilotFtzHostCountyId, name := "自贸试验区所在县（不设区的市、市辖区）", kind := "county_or_district"
      parent := some cnNationalTerritoryId, boundary := ⟨"bnd-pilot-ftz-host-county"⟩
      begins := 20130929, ending := none, basisRef := "2021-04-29全国人大常委会授权决定参照执行范围" }
  ]

/-- **官方实证地域关系档案**：明确记录自贸试验区所在县（`pilotFtzHostCountyId`）与自贸试验区
（`pilotFtzTerritoryId`）之间的法定参照执行关系（`referenceExecutionFor`）；
非自贸试验区所在区（如上海市新静安区 `shJinganNewId`）无此关系，即使存续也不得主张参照执行。 -/
def empiricalTerritoryRelations : List TerritoryRelation :=
  [ { subject := pilotFtzTerritoryId, relation := .locatedIn, object := pilotFtzHostCountyId
      begins := 20130929, ending := none, basisRef := "自贸试验区片区区位关系" }
  , { subject := pilotFtzHostCountyId, relation := .referenceExecutionFor, object := pilotFtzTerritoryId
      begins := 20210701, ending := some 20240701
      basisRef := "2021-04-29全国人大常委会决定：自由贸易试验区所在县、不设区的市、市辖区的其他区域参照执行" }
  ]

/-- **官方实证行政区划代码档案**（`GB 2260` 始于 1980 年 `GB 2260-80`）。 -/
def empiricalTerritoryCodes : List TerritoryCodeRecord :=
  [ { territory := shZhabeiOldId, code := gbt2260Code "310108"
      begins := 19800101, ending := some 20151013, retired := true
      basisRef := "GB 2260-80 起编制；国函〔2015〕183号废止" }
  , { territory := shJinganOldId, code := gbt2260Code "310106"
      begins := 19800101, ending := some 20151013, retired := true
      basisRef := "GB 2260-80 起编制；国函〔2015〕183号撤销原建制" }
  , { territory := shJinganNewId, code := gbt2260Code "310106"
      begins := 20151013, ending := none, retired := false
      basisRef := "国函〔2015〕183号（2025年办法第18条施行前既有代码承接）" }
  ]

/-! ## 4. 官方实证组织档案（分阶段记录方案批准、职责划转过渡、三定生效与新政权成立日） -/

/-- **官方实证组织沿革档案**：
- **中国证监会（`csrcOrgId`）** 严格区分四个官方阶段：
  1. `1998-04-01`–`2023-03-10`：1998 年国务院机构改革确定的正部级国务院直属事业单位；
  2. `2023-03-10`–`2023-04-21`：十四届全国人大一次会议批准《国务院机构改革方案》确定调整为国务院直属机构
     （尚未启动企业债审核职责交接）；
  3. `2023-04-21`–`2023-10-29`：2023 年 4 月 21 日证监会与国家发改委联合公告〔2023〕45 号启动企业债发行审核职责
     划转 6 个月过渡期（至 2023-10-20；2023-10-23 起按〔2023〕54 号转常规）；
  4. `2023-10-29` 起：《中国证券监督管理委员会职能配置、内设机构和人员编制规定》（“三定”规定）正式施行
     （2023-11-10 正式公布），投资者保护职责划归国家金融监管总局，企业债审核职责正式落入三定职能。
- **上海市原闸北区政府与新静安区政府**：
  严格区分 `2015-10-13` 国务院区划调整批复（`2015-11-04` 上海市工作大会启动筹建过渡）与
  `2016-03-30` 新静安区第一届人民代表大会第一次会议召开、新静安区人民政府正式依法履职两个时间节点。 -/
def empiricalOrgs : List OrgRecord :=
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
  -- 中国证监会四阶段官方沿革
  , { org := csrcOrgId, name := "中国证券监督管理委员会", orgType := orgTypeDirectPublicInstitution
      superior := some stateCouncilOrgId, territory := cnNationalTerritoryId
      functions := ["securities_supervision", "investor_protection"]
      begins := 19980401, ending := some (20230310, .reclassified)
      successor := some csrcOrgId, basisRef := "1998年国务院机构改革（原国务院直属正部级事业单位）" }
  , { org := csrcOrgId, name := "中国证券监督管理委员会", orgType := orgTypeDirectAdminAgency
      superior := some stateCouncilOrgId, territory := cnNationalTerritoryId
      functions := ["securities_supervision", "investor_protection"]
      begins := 20230310, ending := some (20230421, .functionsTransferred)
      successor := some csrcOrgId
      basisRef := "2023-03-10十四届全国人大一次会议批准《国务院机构改革方案》（调整为国务院直属机构，职责交接筹备期）" }
  , { org := csrcOrgId, name := "中国证券监督管理委员会", orgType := orgTypeDirectAdminAgency
      superior := some stateCouncilOrgId, territory := cnNationalTerritoryId
      functions := ["securities_supervision", "investor_protection", "corporate_bond_issuance_review_transition"]
      begins := 20230421, ending := some (20231029, .functionsTransferred)
      successor := some csrcOrgId
      basisRef := "2023-04-21证监会、国家发改委联合公告〔2023〕45号（企业债发行审核职责划转过渡期，2023-10-23转常规〔2023〕54号；投资者保护职责保留至2023-10-29三定施行）" }
  , { org := csrcOrgId, name := "中国证券监督管理委员会", orgType := orgTypeDirectAdminAgency
      superior := some stateCouncilOrgId, territory := cnNationalTerritoryId
      functions := ["securities_supervision", "corporate_bond_issuance_review"]
      begins := 20231029, ending := none
      basisRef := "《中国证券监督管理委员会职能配置、内设机构和人员编制规定》（2023-10-29施行，2023-11-10公布）" }
  -- 国家金融监督管理总局（2023-03-10 批准组建，2023-05-18 正式挂牌）
  , { org := nfraOrgId, name := "国家金融监督管理总局", orgType := orgTypeDirectAdminAgency
      superior := some stateCouncilOrgId, territory := cnNationalTerritoryId
      functions := ["financial_supervision", "investor_protection"]
      begins := 20230518, ending := none
      basisRef := "2023-03-10改革方案批准组建，2023-05-18正式挂牌成立（国务院直属机构）" }
  -- 上海市人民政府与原闸北／新静安区政府（严格区分 2015-10-13 区划批复与 2016-03-30 新机关正式履职）
  , { org := shanghaiGovOrgId, name := "上海市人民政府", orgType := orgTypeProvincialGov
      superior := some stateCouncilOrgId, territory := shanghaiTerritoryId
      functions := ["provincial_administration"]
      begins := 19491001, ending := none, basisRef := "宪法、地方组织法" }
  , { org := shZhabeiGovOrgId, name := "上海市闸北区人民政府", orgType := orgTypeLocalDistrictGov
      superior := some shanghaiGovOrgId, territory := shZhabeiOldId
      functions := ["district_administration"]
      begins := 19560101, ending := some (20160330, .merged)
      successor := some shJinganNewGovOrgId
      basisRef := "国函〔2015〕183号批复撤二建一，2015-11-04启动筹建过渡，至2016-03-30新静安区一届人大一次会议结束过渡" }
  , { org := shJinganNewGovOrgId, name := "上海市静安区人民政府（新）", orgType := orgTypeLocalDistrictGov
      superior := some shanghaiGovOrgId, territory := shJinganNewId
      functions := ["district_administration"]
      begins := 20160330, ending := none
      basisRef := "2016-03-30上海市静安区第一届人民代表大会第一次会议召开，新静安区人民政府正式依法履职" }
  ]

/-- 官方实证带时间区间的组织关系（成员、上级与承继关系）。 -/
def empiricalOrgRelations : List OrgRelation :=
  [ { subject := pbocOrgId, relation := .constituentMemberOf, object := stateCouncilOrgId
      begins := 19830917, ending := none, basisRef := "国务院组织法" }
  , { subject := csrcOrgId, relation := .custom "direct_agency_of", object := stateCouncilOrgId
      begins := 20230310, ending := none, basisRef := "2023年国务院机构改革方案" }
  , { subject := shanghaiGovOrgId, relation := .superiorOf, object := shJinganNewGovOrgId
      begins := 20160330, ending := none, basisRef := "地方组织法、2016-03-30新静安区政府成立" }
  , { subject := shJinganNewGovOrgId, relation := .successorOf, object := shZhabeiGovOrgId
      begins := 20160330, ending := none, basisRef := "国函〔2015〕183号及2016-03-30一届人大一次会议" }
  ]

/-- 上海 2015–2016 闸北／静安合并实证回归验证：
严格区分 `2015-10-13` 国务院区划批复与 `2016-03-30` 新政权机关正式成立两个时间节点：
1. `2015-06-01`（批复前）：原闸北区（`310108`）与原静安区（`310106`）有效，新静安区区划与新政府均未成立；
2. `2015-12-01`（批复后、正式履职前过渡期）：新静安区区划已批复设立（`310106`），但新静安区政府尚未正式
   履职（`.notYetEstablished`），原闸北区政府仍处于过渡存续期；
3. `2016-06-01`（正式履职后）：原闸北区政府已 `.ended .merged`，新静安区政府 `.active`；
   原闸北区代码 `310108` 永久留存为 `.retired`；固定历史边界锚定在 2016 有效、在 1900 无效。 -/
theorem shanghai_2015_2016_merger_empirical_regression :
    -- 1. 2015-06-01（国务院批复前）
    (match resolveTerritoryAt empiricalTerritories shZhabeiOldId 20150601 with
      | .active r => r.boundary == shZhabeiOldBoundary
      | _ => false) = true ∧
    resolveTerritoryAt empiricalTerritories shJinganNewId 20150601 = .notYetEstablished ∧
    -- 2. 2015-12-01（2015-10-13 批复后、2016-03-30 新机关正式履职前过渡期）
    (match resolveTerritoryAt empiricalTerritories shJinganNewId 20151201 with
      | .active r => r.boundary == shJinganNewBoundary && r.boundary != shJinganOldBoundary
      | _ => false) = true ∧
    resolveOrgAt empiricalOrgs shJinganNewGovOrgId 20151201 = .notYetEstablished ∧
    (match resolveOrgAt empiricalOrgs shZhabeiGovOrgId 20151201 with
      | .active _ => true
      | _ => false) = true ∧
    -- 3. 2016-06-01（2016-03-30 新静安区一届人大一次会议召开后）
    (match resolveOrgAt empiricalOrgs shZhabeiGovOrgId 20160601 with
      | .ended .merged r => r.successor == some shJinganNewGovOrgId
      | _ => false) = true ∧
    (match resolveOrgAt empiricalOrgs shJinganNewGovOrgId 20160601 with
      | .active r => r.superior == some shanghaiGovOrgId
      | _ => false) = true ∧
    -- 4. 历史代码与固定边界锚定
    (match resolveCodeAt empiricalTerritoryCodes (gbt2260Code "310108") 20150601 with
      | .active r => r.territory == shZhabeiOldId
      | _ => false) = true ∧
    (match resolveCodeAt empiricalTerritoryCodes (gbt2260Code "310108") 20160601 with
      | .retired r => r.territory == shZhabeiOldId
      | _ => false) = true ∧
    territoryRefAnchored empiricalTerritories empiricalTerritoryRelations
      (.fixedHistorical shZhabeiOldId shZhabeiOldBoundary) 20160601 = .anchored ∧
    territoryRefAnchored empiricalTerritories empiricalTerritoryRelations
      (.fixedHistorical shJinganNewId shJinganNewBoundary) 19000101 = .unanchored ∧
    territoryRefAnchored empiricalTerritories empiricalTerritoryRelations
      (.dynamicDivision shZhabeiOldId) 20160601 = .unanchored :=
  ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩

/-! ## 5. 2023 年国务院机构改革与 2024 年《国务院组织法》第 14 条实证回归及授权链条验证 -/

/-- 2024 年《国务院组织法》第 14 条第 2 款项下，以“具有行政管理职能的直属机构”路径
授予中国证监会的部门规章制定权限（自 `2024-03-11` 施行）。 -/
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

/-- 2023 年《立法法》第 91 条第 1 款（直接锚定仓库已入库语料 `legislation_law` 第 91 条第 1 款）。 -/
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

/- 独立受控假设命名空间：集中存放全部合成/对照测试组织，确保 `empiricalOrgs` 与
`empiricalTerritories` 不混入任何虚构机构或虚构区划。 -/
namespace HypotheticalFixtures

def samplePublicInstOrgId : OrgId := ⟨"hyp-direct-public-institution"⟩
def sampleThirdAgencyOrgId : OrgId := ⟨"hyp-third-agency"⟩
def sampleEligibleDelegateOrgId : OrgId := ⟨"hyp-eligible-delegate-agency"⟩

def controlOrgs : List OrgRecord :=
  [ { org := samplePublicInstOrgId, name := "假设国务院直属事业单位（无规章制定授权）"
      orgType := orgTypeDirectPublicInstitution
      superior := some stateCouncilOrgId, territory := cnNationalTerritoryId
      functions := ["research_service"]
      begins := 20000101, ending := none, basisRef := "受控假设对照：无特别法定授权的直属事业单位" }
  , { org := sampleThirdAgencyOrgId, name := "假设第三方机构", orgType := orgTypeOther
      superior := some stateCouncilOrgId, territory := cnNationalTerritoryId
      functions := ["general_coordination"]
      begins := 20000101, ending := none, basisRef := "受控假设对照：无直属机构规章资格的第三方主体" }
  , { org := sampleEligibleDelegateOrgId, name := "假设具同等机构类型但未获转授权链条的直属机构"
      orgType := orgTypeDirectAdminAgency
      superior := some stateCouncilOrgId, territory := cnNationalTerritoryId
      functions := ["general_supervision"]
      begins := 20200101, ending := none, basisRef := "受控假设对照：检验转授权必须具备显式授权链条" }
  ]

end HypotheticalFixtures

/-- 对照反例：普通国务院直属事业单位虽隶属国务院，仍不得适用“具有行政管理职能的直属机构”路径。 -/
def samplePublicInstDirectAgencyClaim : AuthorityGrant :=
  { csrcDepartmentalRuleGrant2024 with
    grantId := "invalid-public-inst-direct-agency-claim"
    grantee := HypotheticalFixtures.samplePublicInstOrgId
    matters := ["research_service"] }

/-- 2023 年机构改革（四阶段精准日期）、2024 年《国务院组织法》第 14 条与显式授权链条回归定理：
1. 证监会四阶段沿革：`2022-06-01`（原直属事业单位）→ `2023-03-20`（方案批准后、企业债交接前）→
   `2023-06-01`（〔2023〕45 号过渡期，投资者保护职责仍在过渡）→ `2023-11-15`（`2023-10-29`“三定”施行后）；
   国家金融监督管理总局在 `2023-04-01`（正式挂牌 `2023-05-18` 之前）为 `.notYetEstablished`，`2023-06-01` 为 `.active`；
2. 2024《国务院组织法》第 14 条与 2023《立法法》第 91 条权限核验、施行前一日拒绝、越权拒绝、
   单一组织隶属关系不替代法定权限；
3. **显式转授权链条验证**：即使 `redelegationAllowed = true` 且目标机构 `HypotheticalFixtures.sampleEligibleDelegateOrgId`
   具有完全合格的 `orgTypeDirectAdminAgency`，在缺少有效 `DelegationLink` 时仍返回
   `.denied .missingDelegationChain`；仅在存在有效、同 `grantId`、同事项且存续的 `DelegationLink` 时放行；
4. 未查明事实与需有权机关裁决的情形保持明确 `.undetermined`。 -/
theorem csrc_2023_reform_and_2024_organic_law_regression :
    let testOrgs := empiricalOrgs ++ HypotheticalFixtures.controlOrgs
    let delegableGrant : AuthorityGrant :=
      { grantId := "sample-delegable-entrustment"
        source := .entrustment
        grantor := some stateCouncilOrgId
        grantee := csrcOrgId
        allowedGranteeTypes := [orgTypeDirectAdminAgency]
        matters := ["market_inspection"]
        territory := .dynamicDivision cnNationalTerritoryId
        begins := 20240101
        ending := some (20260101, .expired)
        redelegationAllowed := true
        basis :=
          { sourceKind := "administrative_entrustment"
            title := "受控假设对照：明确允许转委托的行政委托"
            citation := "用于检验转授权必须具备显式 DelegationLink 链条" } }
    let validLink : DelegationLink :=
      { grantId := "sample-delegable-entrustment"
        delegator := csrcOrgId
        delegatee := HypotheticalFixtures.sampleEligibleDelegateOrgId
        matter := "market_inspection"
        begins := 20240201
        ending := some 20250201
        basisRef := "受控假设对照：显式转委托链条" }
    -- 1. 证监会四阶段与国家金融监管总局挂牌时点严格区分（纯实证 empiricalOrgs）
    (match resolveOrgAt empiricalOrgs csrcOrgId 20220601,
           resolveOrgAt empiricalOrgs csrcOrgId 20230320,
           resolveOrgAt empiricalOrgs csrcOrgId 20230601,
           resolveOrgAt empiricalOrgs csrcOrgId 20231115 with
      | .active r1, .active r2, .active r3, .active r4 =>
        r1.orgType == orgTypeDirectPublicInstitution &&
        r2.orgType == orgTypeDirectAdminAgency && !r2.functions.contains "corporate_bond_issuance_review_transition" &&
        r3.functions.contains "corporate_bond_issuance_review_transition" &&
        r3.functions.contains "investor_protection" &&
        r4.functions.contains "corporate_bond_issuance_review" &&
        !r4.functions.contains "investor_protection"
      | _, _, _, _ => false) = true ∧
    resolveOrgAt empiricalOrgs nfraOrgId 20230401 = .notYetEstablished ∧
    (match resolveOrgAt empiricalOrgs nfraOrgId 20230601 with
      | .active r => r.orgType == orgTypeDirectAdminAgency
      | _ => false) = true ∧
    -- 2. 2024《国务院组织法》第 14 条与 2023《立法法》第 91 条授权、施行前边界与越权拦截
    (match evaluateAuthorityWithTerritories empiricalOrgs empiricalTerritories empiricalTerritoryRelations
        csrcDepartmentalRuleGrant2024
        ⟨csrcOrgId, "corporate_bond_issuance_review", 20240501, .established, .established, .negated, false⟩ with
      | .authorized _ rec => rec.orgType == orgTypeDirectAdminAgency
      | _ => false) = true ∧
    evaluateAuthorityWithTerritories empiricalOrgs empiricalTerritories empiricalTerritoryRelations
      csrcDepartmentalRuleGrant2024
      ⟨csrcOrgId, "securities_supervision", 20240310, .established, .established, .negated, false⟩ =
      .denied .beforeGrantEffective ∧
    evaluateAuthorityWithTerritories empiricalOrgs empiricalTerritories empiricalTerritoryRelations
      csrcDepartmentalRuleGrant2024
      ⟨csrcOrgId, "investor_protection", 20240501, .established, .established, .negated, false⟩ =
      .denied .outsideMatterScope ∧
    -- 3. 单一组织隶属关系不替代法定权限（对照样例）
    evaluateAuthorityWithTerritories testOrgs empiricalTerritories empiricalTerritoryRelations
      samplePublicInstDirectAgencyClaim
      ⟨HypotheticalFixtures.samplePublicInstOrgId, "research_service", 20240501, .established, .established, .negated, false⟩ =
      .denied .ineligibleOrgType ∧
    -- 4a. 转授权链条缺失：即使主体机构类型合格且 redelegationAllowed = true，仍拒绝
    evaluateAuthorityWithTerritories testOrgs empiricalTerritories empiricalTerritoryRelations
      delegableGrant
      ⟨HypotheticalFixtures.sampleEligibleDelegateOrgId, "market_inspection", 20240501, .established, .established, .negated, false⟩ [] =
      .denied .missingDelegationChain ∧
    -- 4b. 存在有效显式 DelegationLink 链条 → 放行
    (match evaluateAuthorityWithTerritories testOrgs empiricalTerritories empiricalTerritoryRelations
        delegableGrant
        ⟨HypotheticalFixtures.sampleEligibleDelegateOrgId, "market_inspection", 20240501, .established, .established, .negated, false⟩
        [validLink] with
      | .authorized _ _ => true
      | _ => false) = true ∧
    -- 4c. 链条已过有效期（2025-02-01）→ 拒绝
    evaluateAuthorityWithTerritories testOrgs empiricalTerritories empiricalTerritoryRelations
      delegableGrant
      ⟨HypotheticalFixtures.sampleEligibleDelegateOrgId, "market_inspection", 20250201, .established, .established, .negated, false⟩
      [validLink] = .denied .missingDelegationChain ∧
    -- 5. 未查明事实与需有权机关裁决保持未决
    evaluateAuthorityWithTerritories empiricalOrgs empiricalTerritories empiricalTerritoryRelations
      csrcDepartmentalRuleGrant2024
      ⟨csrcOrgId, "securities_supervision", 20240501, .established, .undetermined, .negated, false⟩ =
      .undetermined .exerciseConditionUndetermined ∧
    evaluateAuthorityWithTerritories empiricalOrgs empiricalTerritories empiricalTerritoryRelations
      csrcDepartmentalRuleGrant2024
      ⟨csrcOrgId, "securities_supervision", 20240501, .established, .established, .negated, true⟩ =
      .undetermined .requiresCompetentAdjudication := by
  dsimp only
  exact ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩

/-- 实体法职权、行政委托、机关撤销与《立法法》第 12 条严格适配器回归验证：
验证 `authorityGrantOfArt12` / `authorityRequestOfArt12` 严格沿用原 `Grant` 事项、排除事项、
`governedByLaw`、公历合法性校验（拒绝 `20240631`）与精确公历次日边界（`2024-06-30` → 次日 `2024-07-01`）。 -/
theorem substantive_entrustment_and_art12_adapter_regression :
    let testOrgs := empiricalOrgs ++ HypotheticalFixtures.controlOrgs
    let art12Grant : Grant :=
      ⟨.standingCommittee, .stateCouncil, [.basicTax], true, 20210701, 20240630, 20260701, false⟩
    let exOk : Exercise :=
      ⟨.basicTax, 20240630, .stateCouncil, true, true, true, false, .cleared, false⟩
    let exBogusDate : Exercise := { exOk with day := 20240631 }
    let exExpired : Exercise := { exOk with day := 20240701 }
    let exGoverned : Exercise := { exOk with governedByLaw := true }
    let exCrime : Exercise := { exOk with matter := .crimePenalty }
    let exUnexamined : Exercise := { exOk with furtherExclusions := .unexamined }
    let exRedeleg : Exercise := { exOk with actor := .other }
    let zhabeiEntrustment : AuthorityGrant :=
      { grantId := "zhabei-gov-entrustment"
        source := .entrustment
        grantor := some shZhabeiGovOrgId
        grantee := HypotheticalFixtures.sampleThirdAgencyOrgId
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
    -- 1. 公历次日换算（含大小月、闰年与跨年）
    nextYmdDay 20240630 = some 20240701 ∧
    nextYmdDay 20240228 = some 20240229 ∧
    nextYmdDay 20240229 = some 20240301 ∧
    nextYmdDay 20230228 = some 20230301 ∧
    nextYmdDay 20241231 = some 20250101 ∧
    nextYmdDay 20240631 = none ∧
    -- 2. 第 12 条适配器：2024-06-30（末日）获授权，非法日期 20240631 被拒绝，次日 2024-07-01 届满，
    --    已立法/排除事项/未核查/转授权均被拦截
    (match authorityGrantOfArt12 "art12-tax-2021" art12Grant (.dynamicDivision cnNationalTerritoryId) "示例税法授权" with
      | some ag =>
        (match evaluateAuthorityWithTerritories empiricalOrgs empiricalTerritories empiricalTerritoryRelations
            ag (authorityRequestOfArt12 exOk .established) with
          | .authorized _ _ => true | _ => false) &&
        (evaluateAuthorityWithTerritories empiricalOrgs empiricalTerritories empiricalTerritoryRelations
            ag (authorityRequestOfArt12 exBogusDate .established) == .denied .exerciseConditionFailed) &&
        (evaluateAuthorityWithTerritories empiricalOrgs empiricalTerritories empiricalTerritoryRelations
            ag (authorityRequestOfArt12 exExpired .established) == .denied (.grantEnded .expired)) &&
        (evaluateAuthorityWithTerritories empiricalOrgs empiricalTerritories empiricalTerritoryRelations
            ag (authorityRequestOfArt12 exGoverned .established) == .denied .statutoryExclusionApplies) &&
        (evaluateAuthorityWithTerritories empiricalOrgs empiricalTerritories empiricalTerritoryRelations
            ag (authorityRequestOfArt12 exCrime .established) == .denied .outsideMatterScope) &&
        (evaluateAuthorityWithTerritories empiricalOrgs empiricalTerritories empiricalTerritoryRelations
            ag (authorityRequestOfArt12 exUnexamined .established) == .undetermined .exceptionStatusUndetermined) &&
        (evaluateAuthorityWithTerritories empiricalOrgs empiricalTerritories empiricalTerritoryRelations
            ag (authorityRequestOfArt12 exRedeleg .established) == .denied .prohibitedRedelegation)
      | none => false) = true ∧
    -- 3. 原闸北区政府合并过渡结束后（2016-03-30），原委托失效；组织关系按 2016-03-30 生效
    evaluateAuthority testOrgs zhabeiEntrustment
      ⟨HypotheticalFixtures.sampleThirdAgencyOrgId, "local_inspection", 20160601, .established, .established, .negated, false⟩ =
      .denied .grantorNotActive ∧
    hasActiveRelationAt empiricalOrgRelations shJinganNewGovOrgId .successorOf shZhabeiGovOrgId 20151201 = false ∧
    hasActiveRelationAt empiricalOrgRelations shJinganNewGovOrgId .successorOf shZhabeiGovOrgId 20160601 = true := by
  dsimp only
  exact ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩

/-! ## 6. 官方实证档案三：2021-04-29 自贸区暂时调整决定与《会计法》2017→2024 双版本沿革 -/

/-- 2017 年修正《会计法》（`2017-11-05` 施行，`2024-07-01` 由 2024 年修正本取代）与
2024 年修正《会计法》（`2024-06-28` 十四届全国人大常委会第十次会议通过，`2024-07-01` 施行）
双版本沿革模型：原 2017 年第 36 条第 1 款在 2024 年修正本中重编为第 34 条第 1 款。
注：因《会计法》正文尚未作为独立语料文件入库 `corpus/`，此处 `sha256` 字段采用外部官方版本
占位标识（`external-official-*`），非 `corpus/manifest.json` 校验摘要。 -/
def accountingLaw2017Version : Edition.Version :=
  { instrument := "accounting_law"
    corpusId := "accounting_law_2017"
    sha256 := "external-official-20171105"
    firstDay := 20171105
    ending := some (20240701, .superseded) }

def accountingLaw2024Version : Edition.Version :=
  { instrument := "accounting_law"
    corpusId := "accounting_law_2024"
    sha256 := "external-official-20240701"
    firstDay := 20240701
    ending := none }

def accountingLawVersions : List Edition.Version :=
  [accountingLaw2017Version, accountingLaw2024Version]

def accounting2017Art36P1Pos : TextPosition :=
  ⟨"accounting_law_2017", "external-official-20171105", ⟨36, 0⟩, [1]⟩

def accounting2024Art34P1Pos : TextPosition :=
  ⟨"accounting_law_2024", "external-official-20240701", ⟨34, 0⟩, [1]⟩

/-- 2024 年 6 月 28 日《关于修改〈中华人民共和国会计法〉的决定》条款沿革事件（2017 第 36 条第 1 款 → 2024 第 34 条第 1 款）。 -/
def accountingLaw2024AmendmentEvent : Edition.Event :=
  { id := "accounting_law_2024_amendment"
    kind := .amendment
    decided := 20240628
    effective := 20240701
    source := "第十四届全国人大常委会第十次会议关于修改《中华人民共和国会计法》的决定（2024年6月28日通过，2024年7月1日施行）"
    oldEditions := ["accounting_law_2017"]
    newEditions := ["accounting_law_2024"]
    changes := [⟨[accounting2017Art36P1Pos], [accounting2024Art34P1Pos]⟩] }

/-- 《会计法》双版本全国文本效力窗口（实证：`2017` 版于 `2024-07-01` 被 `2024` 版取代）。 -/
def accountingLawEmpiricalWindows : List ProvisionWindow :=
  [ { scope := .corpus "accounting_law_2017", begins := 20171105, ending := some (20240701, .superseded) }
  , { scope := .corpus "accounting_law_2024", begins := 20240701, ending := none }
  ]

/-- 2021-04-29 全国人大常委会自贸试验区暂时调整适用决定（《会计法》2017 修正本第 36 条第 1 款）：
- 通过时依据 **2015 年《立法法》第 13 条**（2023 年修正后重编为**第 16 条**并增补第 2 款）；
- `2021-07-01` 施行，期限三年至 `2024-07-01`；
- 参照执行区域绑定显式 `TerritoryRelation.referenceExecutionFor`（`pilotFtzHostCountyId`）。 -/
def ftzAccounting2017Adj : TempAdjustment :=
  { adjustmentId := "npcsc-20210429-ftz-accounting2017-art36-p1"
    targetScope := .provision "accounting_law_2017" ⟨36, 0⟩ [1]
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
    adjustmentContent := "在自由贸易试验区内暂时调整适用2017年修正《会计法》第36条第1款有关代理记账业务审批规定；所在县、不设区的市、市辖区其他区域参照执行。"
    basis :=
      { sourceKind := "npc_sc_decision"
        title := "全国人民代表大会常务委员会关于授权国务院在自由贸易试验区暂时调整适用有关法律规定的决定"
        provision := none
        citation := "2021年4月29日第十三届全国人大常委会第二十八次会议依据2015年《立法法》第13条（2023年修正后为第16条）通过，2021年7月1日起施行，期限三年" }
    postExpiry := .amended 20240701 "2024年6月28日《关于修改〈中华人民共和国会计法〉的决定》（2024年7月1日施行，原第36条改为第34条）" }

/-- **官方实证回归**：2021 年自贸试验区授权决定 + 《会计法》2017→2024 双版本沿革 +
显式参照区关系依据 + 无关地域档案冲突隔离：
1. `2022-05-01`：`Edition.lookup` 选中 `accounting_law_2017`；全国文本 `.inForce`；
   自贸区内 `.temporarilyAdjusted ... false`；区外 `.inForceUnmodified`；
   具有显式 `.referenceExecutionFor` 关系的所在县 → `.temporarilyAdjusted ... true`；
   无参照执行关系的真实非自贸区市辖区（上海市新静安区 `shJinganNewId`）→ `.unanchored`；
   功能区归属未知 → `.undetermined .territoryMembershipUndetermined`；
2. `2021-06-30`（施行前一日）：区内仍 `.inForceUnmodified`；
3. `2024-07-01`（2024 修正《会计法》施行日）：`Edition.lookup` 切换至 `accounting_law_2024`；
   沿革事件将 `accounting_law_2017` 第 36 条第 1 款映射为 `accounting_law_2024` 第 34 条第 1 款（双向可溯）；
   旧版第 36 条第 1 款文本效力为 `.textNotInForce .superseded`，新版第 34 条第 1 款为 `.inForceUnmodified`；
4. **无关地域档案冲突隔离**：即使档案中存在与本查询无关的地域冲突（如在 `shJinganNewId` 注入重叠冲突，
   且调整列表中还包含指向该冲突地域的另一部法调整项），查询 `accounting_law_2017` 第 36 条第 1 款
   仍正常返回 `.temporarilyAdjusted`，绝不被无关地域冲突污染！ -/
theorem ftz_2021_empirical_accounting_two_editions_and_isolation :
    let corruptedTerritories : List TerritoryRecord :=
      empiricalTerritories ++
        [{ territory := shJinganNewId, name := "受控冲突测试记录", kind := "district"
           parent := some shanghaiTerritoryId, boundary := ⟨"bnd-corrupted"⟩
           begins := 20180101, ending := none, basisRef := "受控冲突测试记录（与会计法自贸区查询无关）" }]
    let unrelatedConflictedAdj : TempAdjustment :=
      { ftzAccounting2017Adj with
        adjustmentId := "unrelated-other-statute-adj"
        targetScope := .provision "other_unrelated_law" ⟨1, 0⟩ []
        territory := .dynamicDivision shJinganNewId
        referenceTerritories := [] }
    let ctx2022InFtz : CaseContext :=
      ⟨20220501, "bookkeeping_agency_approval", .established, .negated, .negated⟩
    -- 1. 版本选择与 2017→2024 第36条→第34条沿革
    Edition.lookup accountingLawVersions "accounting_law" 20220501 = .unique accountingLaw2017Version ∧
    Edition.lookup accountingLawVersions "accounting_law" 20240701 = .unique accountingLaw2024Version ∧
    accountingLaw2024AmendmentEvent.successors accounting2017Art36P1Pos = [accounting2024Art34P1Pos] ∧
    accountingLaw2024AmendmentEvent.predecessors accounting2024Art34P1Pos = [accounting2017Art36P1Pos] ∧
    -- 2. 2021-06-30（施行前一日）区内适用原法
    evaluateProvisionWithAdjustments (fun _ => false) [] accountingLawEmpiricalWindows
      empiricalOrgs empiricalTerritories empiricalTerritoryRelations
      [(ftzAccounting2017Adj, ⟨20210630, "bookkeeping_agency_approval", .established, .negated, .negated⟩)]
      "accounting_law_2017" ⟨36, 0⟩ [1] 20210630 = .inForceUnmodified ∧
    -- 3. 2022-05-01：自贸区内暂时调整、区外原法、有关系参照县调整、无关系区未锚定、边界未知未决
    evaluateProvisionWithAdjustments (fun _ => false) [] accountingLawEmpiricalWindows
      empiricalOrgs empiricalTerritories empiricalTerritoryRelations
      [(ftzAccounting2017Adj, ctx2022InFtz)]
      "accounting_law_2017" ⟨36, 0⟩ [1] 20220501 = .temporarilyAdjusted ftzAccounting2017Adj false ∧
    evaluateProvisionWithAdjustments (fun _ => false) [] accountingLawEmpiricalWindows
      empiricalOrgs empiricalTerritories empiricalTerritoryRelations
      [(ftzAccounting2017Adj, ⟨20220501, "bookkeeping_agency_approval", .negated, .negated, .negated⟩)]
      "accounting_law_2017" ⟨36, 0⟩ [1] 20220501 = .inForceUnmodified ∧
    evaluateProvisionWithAdjustments (fun _ => false) [] accountingLawEmpiricalWindows
      empiricalOrgs empiricalTerritories empiricalTerritoryRelations
      [(ftzAccounting2017Adj, ⟨20220501, "bookkeeping_agency_approval", .negated, .established, .established⟩)]
      "accounting_law_2017" ⟨36, 0⟩ [1] 20220501 = .temporarilyAdjusted ftzAccounting2017Adj true ∧
    territoryRefAnchored empiricalTerritories empiricalTerritoryRelations
      (.referenceArea pilotFtzTerritoryId shJinganNewId) 20220501 = .unanchored ∧
    evaluateProvisionWithAdjustments (fun _ => false) [] accountingLawEmpiricalWindows
      empiricalOrgs empiricalTerritories empiricalTerritoryRelations
      [(ftzAccounting2017Adj, ⟨20220501, "bookkeeping_agency_approval", .undetermined, .negated, .negated⟩)]
      "accounting_law_2017" ⟨36, 0⟩ [1] 20220501 = .undetermined .territoryMembershipUndetermined ∧
    -- 4. 2024-07-01：2017 版已取代，2024 版第 34 条第 1 款全国生效
    evaluateProvisionWithAdjustments (fun _ => false) [] accountingLawEmpiricalWindows
      empiricalOrgs empiricalTerritories empiricalTerritoryRelations
      [(ftzAccounting2017Adj, ⟨20240701, "bookkeeping_agency_approval", .established, .negated, .negated⟩)]
      "accounting_law_2017" ⟨36, 0⟩ [1] 20240701 = .textNotInForce .superseded ∧
    evaluateProvisionWithAdjustments (fun _ => false) [] accountingLawEmpiricalWindows
      empiricalOrgs empiricalTerritories empiricalTerritoryRelations
      [(ftzAccounting2017Adj, ⟨20240701, "bookkeeping_agency_approval", .established, .negated, .negated⟩)]
      "accounting_law_2024" ⟨34, 0⟩ [1] 20240701 = .inForceUnmodified ∧
    -- 5. 与查询无关的地域档案冲突（含另一部法挂接该冲突地域）不影响会计法第 36 条第 1 款查询结果
    evaluateProvisionWithAdjustments (fun _ => false) [] accountingLawEmpiricalWindows
      empiricalOrgs corruptedTerritories empiricalTerritoryRelations
      [(unrelatedConflictedAdj, ctx2022InFtz), (ftzAccounting2017Adj, ctx2022InFtz)]
      "accounting_law_2017" ⟨36, 0⟩ [1] 20220501 = .temporarilyAdjusted ftzAccounting2017Adj false := by
  dsimp only
  exact ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩

/-! ## 7. 受控假设算例（与上方官方实证档案严格隔离） -/

/-- **受控假设回归**：专门用于检验内核在以下抽象规则分支的行为（全部使用合成测试标识符，
不与任何官方实证历史混写）：
1. 2025 年《行政区划代码管理办法》变界保码、改隶换码与施行后禁止复用历史废码（含复用 `310108` 反例）；
2. 试点期满在无后续决定记录时的 `.postExpiryUndetermined`、明确恢复（含边界未知与原受权主体撤销后仍恢复）、
   延长及修法替代分支。 -/
theorem hypothetical_code_and_post_expiry_branches_regression :
    let cityA : TerritoryId := ⟨"hyp-city-a"⟩
    let cityB : TerritoryId := ⟨"hyp-city-b"⟩
    let shiftDiv : TerritoryId := ⟨"hyp-boundary-shift-div"⟩
    let affilDiv : TerritoryId := ⟨"hyp-affiliation-shift-div"⟩
    let hypTerritories : List TerritoryRecord :=
      empiricalTerritories ++
      [ { territory := cityA, name := "假设市A", kind := "prefecture_city"
          parent := some cnNationalTerritoryId, boundary := ⟨"hyp-bnd-a"⟩
          begins := 20000101, ending := none, basisRef := "受控假设样例" }
      , { territory := cityB, name := "假设市B", kind := "prefecture_city"
          parent := some cnNationalTerritoryId, boundary := ⟨"hyp-bnd-b"⟩
          begins := 20000101, ending := none, basisRef := "受控假设样例" }
      , { territory := shiftDiv, name := "假设变界区", kind := "district"
          parent := some cityA, boundary := ⟨"hyp-bnd-shift-v1"⟩
          begins := 20200101, ending := some (20260101, .boundaryChanged)
          successor := some shiftDiv, basisRef := "受控假设样例：变界保码" }
      , { territory := shiftDiv, name := "假设变界区", kind := "district"
          parent := some cityA, boundary := ⟨"hyp-bnd-shift-v2"⟩
          begins := 20260101, ending := none, basisRef := "受控假设样例：变界保码" }
      , { territory := affilDiv, name := "假设改隶县", kind := "county"
          parent := some cityA, boundary := ⟨"hyp-bnd-affil"⟩
          begins := 20200101, ending := some (20260301, .affiliationChanged)
          successor := some affilDiv, basisRef := "受控假设样例：改隶换码" }
      , { territory := affilDiv, name := "假设改隶县", kind := "county"
          parent := some cityB, boundary := ⟨"hyp-bnd-affil"⟩
          begins := 20260301, ending := none, basisRef := "受控假设样例：改隶换码" }
      ]
    let hypCodes : List TerritoryCodeRecord :=
      empiricalTerritoryCodes ++
      [ { territory := shiftDiv, code := gbt2260Code "990101"
          begins := 20200101, ending := none, retired := false
          basisRef := "《行政区划代码管理办法》第6条第3款（变界沿用原码）" }
      , { territory := affilDiv, code := gbt2260Code "990121"
          begins := 20200101, ending := some 20260301, retired := true
          basisRef := "《行政区划代码管理办法》第6条第2款第3项（改隶废止原码）" }
      , { territory := affilDiv, code := gbt2260Code "990221"
          begins := 20260301, ending := none, retired := false
          basisRef := "《行政区划代码管理办法》第6条第2款第3项（改隶编制新码）" }
      ]
    let illegalReuse : TerritoryCodeRecord :=
      { territory := cityB, code := gbt2260Code "310108"
        begins := 20260101, ending := none, retired := false
        basisRef := "反例：2025年办法施行后违规复用历史废码" }
    let hypRows : List ProvisionWindow :=
      [{ scope := .corpus "hypothetical_pilot_statute", begins := 20180101, ending := none }]
    let hypAdjNone : TempAdjustment :=
      { ftzAccounting2017Adj with
        adjustmentId := "hyp-pilot-no-followup"
        targetScope := .provision "hypothetical_pilot_statute" ⟨10, 0⟩ [1]
        postExpiry := .noneRecorded }
    let hypAdjRestored := { hypAdjNone with postExpiry := .restored 20240701 "假设恢复决定" }
    let hypAdjExtended := { hypAdjNone with postExpiry := .extended 20260701 "假设延长授权决定" }
    -- 1. 变界保码、改隶换码与废码禁止复用
    (match resolveTerritoryAt hypTerritories shiftDiv 20251231,
           resolveTerritoryAt hypTerritories shiftDiv 20260101 with
      | .active r1, .active r2 => r1.boundary != r2.boundary && r1.territory == r2.territory
      | _, _ => false) = true ∧
    (match resolveCodeAt hypCodes (gbt2260Code "990121") 20260301,
           resolveCodeAt hypCodes (gbt2260Code "990221") 20260301 with
      | .retired cOld, .active cNew => cOld.territory == affilDiv && cNew.territory == affilDiv
      | _, _ => false) = true ∧
    noRetiredCodeReuseSince hypCodes 20250901 = true ∧
    noRetiredCodeReuseSince (hypCodes ++ [illegalReuse]) 20250901 = false ∧
    -- 2. 期满无后续记录 → postExpiryUndetermined（不推定延续或恢复）
    evaluateProvisionWithAdjustments (fun _ => false) [] hypRows
      empiricalOrgs empiricalTerritories empiricalTerritoryRelations
      [(hypAdjNone, ⟨20240701, "bookkeeping_agency_approval", .established, .negated, .negated⟩)]
      "hypothetical_pilot_statute" ⟨10, 0⟩ [1] 20240701 = .postExpiryUndetermined hypAdjNone ∧
    -- 3. 明确恢复生效后，即使功能区边界未知仍恢复为 inForceUnmodified
    evaluateProvisionWithAdjustments (fun _ => false) [] hypRows
      empiricalOrgs empiricalTerritories empiricalTerritoryRelations
      [(hypAdjRestored, ⟨20240701, "bookkeeping_agency_approval", .undetermined, .negated, .negated⟩)]
      "hypothetical_pilot_statute" ⟨10, 0⟩ [1] 20240701 = .inForceUnmodified ∧
    -- 4. 明确延长期间内继续调整，延长期届满后再无决定仍返回 postExpiryUndetermined
    evaluateProvisionWithAdjustments (fun _ => false) [] hypRows
      empiricalOrgs empiricalTerritories empiricalTerritoryRelations
      [(hypAdjExtended, ⟨20250101, "bookkeeping_agency_approval", .established, .negated, .negated⟩)]
      "hypothetical_pilot_statute" ⟨10, 0⟩ [1] 20250101 = .temporarilyAdjusted hypAdjExtended false ∧
    evaluateProvisionWithAdjustments (fun _ => false) [] hypRows
      empiricalOrgs empiricalTerritories empiricalTerritoryRelations
      [(hypAdjExtended, ⟨20260701, "bookkeeping_agency_approval", .established, .negated, .negated⟩)]
      "hypothetical_pilot_statute" ⟨10, 0⟩ [1] 20260701 = .postExpiryUndetermined hypAdjExtended := by
  dsimp only
  exact ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩

/-! ## 8. 与 `DatedReference.resolveProvisionWith` 的端到端全要素绑定授权桥接验证 -/

/-- 端到端全要素原子绑定桥接算例：由 `verifyBoundaryExceptionWith` 将组织权限、地域锚定、
`grantId`、原子三元组 `⟨kind, ancestorScope, targetScope⟩`、实际查询日期 `queryDay` 与
`DelegationLink` 授权链条一并接入 `DatedReference.resolveProvisionWith`：
1. 全要素匹配的合法证书在 `2024-04-01` 解析为 `.determined .inForce (.direct ...)`；
2. 主法生效后（`2024-08-01`）历史提前施行核验仍正常通过，返回 `.determined .inForce (.direct ...)`；
3. **跨法冒用拦截**：同一个 `grantId` 与请求套用到**另一部法**（`other_statute`）→ `.conflict`；
4. **越级伪造 `ancestorScope` 拦截**：仅授权条级上级例外却伪造整法级 `ancestorScope` → 验真返回 `false`；
5. **笛卡尔交叉配对拦截**：同时授权 `(Art 10, earlyCommencement)` 与 `(Art 20, retainedValidity)` 的同一授权，
   试图交叉认证 `(Art 10, retainedValidity)` → 验真返回 `false`；
6. **查询日期错配拦截**：在例外有效期内以 `request.day = 2024-04-01` 为 `queryDay = 2024-05-01` 背书 → `.conflict`；
7. **禁止转授权拦截**与**已撤销机关跨期冒用拦截** → `.conflict`；
8. **桥接中的显式授权链条验证**：可转委托授权下，无 `DelegationLink` 链条返回 `.conflict`，
   提供有效 `DelegationLink` 链条返回 `.determined .inForce (.direct ...)`。 -/
theorem dated_reference_boundary_exception_org_bridge_regression :
    let testOrgs := empiricalOrgs ++ HypotheticalFixtures.controlOrgs
    let lawWin : ProvisionWindow :=
      { scope := .corpus "sample_statute", begins := 20240701, ending := none }
    let earlyArtWin : ProvisionWindow :=
      { scope := .provision "sample_statute" ⟨10, 0⟩ [], begins := 20240315, ending := none }
    let otherLawWin : ProvisionWindow :=
      { scope := .corpus "other_statute", begins := 20240701, ending := none }
    let otherEarlyArtWin : ProvisionWindow :=
      { scope := .provision "other_statute" ⟨10, 0⟩ [], begins := 20240315, ending := none }
    let ex : BoundaryException :=
      { kind := .earlyCommencement
        ancestorScope := .corpus "sample_statute"
        targetScope := .provision "sample_statute" ⟨10, 0⟩ []
        begins := 20240315
        ending := some 20240701
        authorityRef := "npcsc-statute-commencement-power" }
    let otherStatuteEx : BoundaryException :=
      { kind := .earlyCommencement
        ancestorScope := .corpus "other_statute"
        targetScope := .provision "other_statute" ⟨10, 0⟩ []
        begins := 20240315
        ending := some 20240701
        authorityRef := "npcsc-statute-commencement-power" }
    let forgedAncestorEx : BoundaryException :=
      { kind := .retainedValidity
        ancestorScope := .corpus "sample_statute"
        targetScope := .provision "sample_statute" ⟨20, 0⟩ [1]
        begins := 20240315
        ending := some 20240701
        authorityRef := "npcsc-statute-commencement-power" }
    let crossPairedEx : BoundaryException :=
      { kind := .retainedValidity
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
        authorizedExceptions :=
          [ ⟨.earlyCommencement, .corpus "sample_statute", .provision "sample_statute" ⟨10, 0⟩ []⟩
          , ⟨.retainedValidity, .provision "sample_statute" ⟨20, 0⟩ [], .provision "sample_statute" ⟨20, 0⟩ [1]⟩ ]
        basis :=
          { sourceKind := "npc_sc_decision"
            title := "全国人大常委会提前施行附则条款"
            citation := "2024-03-15 至 2024-07-01" } }
    let staleDissolvedGrant : AuthorityGrant :=
      { validGrant with
        grantee := shZhabeiGovOrgId
        allowedGranteeTypes := [orgTypeLocalDistrictGov]
        territory := .dynamicDivision shZhabeiOldId
        begins := 20100101
        ending := none }
    let delegableBridgeGrant : AuthorityGrant :=
      { validGrant with
        grantId := "delegable-bridge-grant"
        source := .entrustment
        grantor := some stateCouncilOrgId
        grantee := csrcOrgId
        allowedGranteeTypes := [orgTypeDirectAdminAgency]
        redelegationAllowed := true }
    let delegableBridgeEx : BoundaryException :=
      { ex with authorityRef := "delegable-bridge-grant" }
    let bridgeLink : DelegationLink :=
      { grantId := "delegable-bridge-grant"
        delegator := csrcOrgId
        delegatee := HypotheticalFixtures.sampleEligibleDelegateOrgId
        matter := "early_commencement_clause"
        begins := 20240315
        ending := some 20240701
        basisRef := "受控假设对照：边界例外桥接转委托链条" }
    let reqApr01 : AuthorityRequest :=
      ⟨npcscOrgId, "early_commencement_clause", 20240401, .established, .established, .negated, false⟩
    let redelegReq : AuthorityRequest :=
      ⟨HypotheticalFixtures.sampleThirdAgencyOrgId, "early_commencement_clause", 20240401, .established, .established, .negated, false⟩
    let staleReq : AuthorityRequest :=
      ⟨shZhabeiGovOrgId, "early_commencement_clause", 20140101, .established, .established, .negated, false⟩
    let delegateReq : AuthorityRequest :=
      ⟨HypotheticalFixtures.sampleEligibleDelegateOrgId, "early_commencement_clause", 20240401, .established, .established, .negated, false⟩
    let validCerts : List BoundaryExceptionCert := [⟨ex, validGrant, reqApr01⟩]
    let otherStatuteCerts : List BoundaryExceptionCert := [⟨otherStatuteEx, validGrant, reqApr01⟩]
    let forgedAncestorCerts : List BoundaryExceptionCert := [⟨forgedAncestorEx, validGrant, reqApr01⟩]
    let crossPairedCerts : List BoundaryExceptionCert := [⟨crossPairedEx, validGrant, reqApr01⟩]
    let redelegCerts : List BoundaryExceptionCert := [⟨ex, validGrant, redelegReq⟩]
    let staleCerts : List BoundaryExceptionCert := [⟨ex, staleDissolvedGrant, staleReq⟩]
    let bridgeDelegCerts : List BoundaryExceptionCert := [⟨delegableBridgeEx, delegableBridgeGrant, delegateReq⟩]
    -- 1. 合法证书在查询日 2024-04-01 通过
    resolveProvisionWith
      (verifyBoundaryExceptionWith empiricalOrgs empiricalTerritories empiricalTerritoryRelations [] validCerts 20240401)
      [ex] [lawWin, earlyArtWin] "sample_statute" ⟨10, 0⟩ [] 20240401 =
      .determined .inForce (.direct earlyArtWin) ∧
    -- 2. 主法生效后（2024-08-01）历史提前施行核验仍正常通过
    resolveProvisionWith
      (verifyBoundaryExceptionWith empiricalOrgs empiricalTerritories empiricalTerritoryRelations [] validCerts 20240801)
      [ex] [lawWin, earlyArtWin] "sample_statute" ⟨10, 0⟩ [] 20240801 =
      .determined .inForce (.direct earlyArtWin) ∧
    -- 3. 同一 grantId 与请求给另一部法验真 → 拒绝（.conflict）
    resolveProvisionWith
      (verifyBoundaryExceptionWith empiricalOrgs empiricalTerritories empiricalTerritoryRelations [] otherStatuteCerts 20240401)
      [otherStatuteEx] [otherLawWin, otherEarlyArtWin] "other_statute" ⟨10, 0⟩ [] 20240401 = .conflict ∧
    -- 4. 越级伪造 ancestorScope（条级授权冒充整法级）→ 验真返回 false
    verifyBoundaryExceptionWith empiricalOrgs empiricalTerritories empiricalTerritoryRelations []
      forgedAncestorCerts 20240401 forgedAncestorEx = false ∧
    -- 5. 笛卡尔交叉配对（Art 10 混配 retainedValidity）→ 验真返回 false
    verifyBoundaryExceptionWith empiricalOrgs empiricalTerritories empiricalTerritoryRelations []
      crossPairedCerts 20240401 crossPairedEx = false ∧
    -- 6. 例外期内实际查询日错配（2024-04-01 凭证用于 2024-05-01 查询）→ 拒绝（.conflict）
    resolveProvisionWith
      (verifyBoundaryExceptionWith empiricalOrgs empiricalTerritories empiricalTerritoryRelations [] validCerts 20240501)
      [ex] [lawWin, earlyArtWin] "sample_statute" ⟨10, 0⟩ [] 20240501 = .conflict ∧
    -- 7. 禁止转授权与已撤销机关跨期冒用 → 拒绝（.conflict）
    resolveProvisionWith
      (verifyBoundaryExceptionWith testOrgs empiricalTerritories empiricalTerritoryRelations [] redelegCerts 20240401)
      [ex] [lawWin, earlyArtWin] "sample_statute" ⟨10, 0⟩ [] 20240401 = .conflict ∧
    resolveProvisionWith
      (verifyBoundaryExceptionWith empiricalOrgs empiricalTerritories empiricalTerritoryRelations [] staleCerts 20240401)
      [ex] [lawWin, earlyArtWin] "sample_statute" ⟨10, 0⟩ [] 20240401 = .conflict ∧
    -- 8. 桥接中的显式 DelegationLink 链条：无链条拒绝，有有效链条通过
    resolveProvisionWith
      (verifyBoundaryExceptionWith testOrgs empiricalTerritories empiricalTerritoryRelations [] bridgeDelegCerts 20240401)
      [delegableBridgeEx] [lawWin, earlyArtWin] "sample_statute" ⟨10, 0⟩ [] 20240401 = .conflict ∧
    resolveProvisionWith
      (verifyBoundaryExceptionWith testOrgs empiricalTerritories empiricalTerritoryRelations [bridgeLink] bridgeDelegCerts 20240401)
      [delegableBridgeEx] [lawWin, earlyArtWin] "sample_statute" ⟨10, 0⟩ [] 20240401 =
      .determined .inForce (.direct earlyArtWin) := by
  dsimp only
  exact ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩

end CnLaw.Semantics.OrganizationAuthority
