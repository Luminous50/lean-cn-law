/-!
# 全国 300 部现行法律全量多模型语义扫雷：10 项实锤新发现的 Lean 4 形式化证明

本模块对 2026 年 12 月全国 300 部现行全国性法律全量语义扫雷（DeepSeek-R1 + Step-5 独立双模型通读、
确定性原文逐字校验、跨模型对抗盲审及人工法条复核）中确认的 **10 项代表性规范缺陷**给出纯 Lean 4.36.0
形式化模型、反例证明与修法补丁验证（涵盖跨法条号错位、纯整数无解、同法穷尽清单漏项、行政罚则倒挂、
罪刑区间倒挂、程序接收主体死锁与合议庭审判长唯一性冲突）：

1. **《国家赔偿法》第 19 条第（三）项 × 2018《刑事诉讼法》**：援引的 4 个刑诉法条号全部因 2018 年修法顺移错位；
2. **《选举法》第 31 条第 2 款**：换届间接选举应选 1 名代表时，差额比例（多 1/5 至 1/2）在自然数域严格无解；
3. **《公司法》（2023）第 161 条 × 第 162 条**：相邻条款的穷尽例外清单漏列第 161 条新增的三项异议股东回购情形；
4. **《保险法》（2015）第 159 条**：违法所得 49,999 元罚款上限 30 万元，刚满 50,000 元时反降至 25 万元；
5. **《刑法》第 333 条第 2 款 × 第 234 条第 1 款**：暴力强迫卖血未致伤最低 5 年，字面转致故意伤害轻伤最高却仅 3 年；
6. **《农民专业合作社法》第 59 条第 2 款 × 第 62 条**：联合社依法不设理事会时，第 62 条“书面提交理事会”接收主体为空；
7. **《人民法院组织法》第 30 条第 2 款**：院长与庭长同时参加同一合议庭时，“由一名法官担任”与“均由自己担任”势冲突；
8. **《证券法》第 103、124 条 × 2023《公司法》**：两处仍援引《公司法》第 146 条，该条在 2023 年修订中已变为类别股表决，原任职禁令已顺移至第 178 条；
9. **《消费者权益保护法》第 56 条**：无违法所得最高可罚 50 万元，有违法所得 1 元时按 10 倍上限反仅能罚 10 元，在 `(0 元, 5 万元)` 全区间倒挂；
10. **《特种设备安全法》第 72 条 × 第 90、91 条**：第 72 条明定四级事故，但第 90、91 条单位与主要负责人罚款档位均只列至重大事故，漏列特别重大事故。

全部证明严格零 `sorry`、零自定义 `axiom`，仅依赖标准逻辑公理 `{propext, Classical.choice, Quot.sound}`。
-/

namespace CnLaw.Semantics.NationalSweepDiscoveries

/-! ## 一、《国家赔偿法》第 19 条第（三）项 × 2018《刑事诉讼法》：4 处条号全数错位 -/

/-- 2018 年修正《刑事诉讼法》相关条文的实质规范主题。 -/
inductive Cpl2018Topic where
  | pleaLeniencyPrinciple          -- 第15条：认罪认罚从宽制度
  | nonProsecutionStatutory        -- 第16条：法定不追究刑事责任（原2012年第15条）
  | pleaOpinionHearing             -- 第173条第2款：认罪认罚听取意见（原2012年第173条第2款为微罪不起诉）
  | minorOffenseNonProsecution     -- 第177条第2款：微罪不起诉（原2012年第173条第2款）
  | commutationParoleProposal      -- 第273条第2款：减刑假释建议书（原2012年第273条第2款为附条件不起诉期满）
  | conditionalNonProsecutionEnd   -- 第284条第2款：未成年人附条件不起诉期满不起诉（原2012年第273条第2款）
  | juvenileSocialInvestigation    -- 第279条：未成年人社会调查（原2012年第279条为和解不起诉）
  | reconciliationNonProsecution   -- 第290条：当事人和解公诉案件不起诉（原2012年第279条）
  | other
  deriving DecidableEq, Repr

/-- 2018 年修正《刑事诉讼法》按（条号, 款号）索引的实际内容。 -/
def cpl2018Topic : Nat × Option Nat → Cpl2018Topic
  | (15, none)    => .pleaLeniencyPrinciple
  | (16, none)    => .nonProsecutionStatutory
  | (173, some 2) => .pleaOpinionHearing
  | (177, some 2) => .minorOffenseNonProsecution
  | (273, some 2) => .commutationParoleProposal
  | (284, some 2) => .conditionalNonProsecutionEnd
  | (279, none)   => .juvenileSocialInvestigation
  | (290, none)   => .reconciliationNonProsecution
  | _             => .other

/-- 该条文在 2018 年《刑事诉讼法》中是否属于“不追究刑事责任”的免责实体条文。 -/
def isNonProsecutionBasis : Cpl2018Topic → Bool
  | .nonProsecutionStatutory      => true
  | .minorOffenseNonProsecution   => true
  | .conditionalNonProsecutionEnd => true
  | .reconciliationNonProsecution => true
  | _                             => false

/-- 现行《国家赔偿法》第 19 条第（三）项正文显式援引的 4 个条号（仍沿用 2012 年刑诉法编号）。 -/
def stateCompArt19Item3CurrentRefs : List (Nat × Option Nat) :=
  [(15, none), (173, some 2), (273, some 2), (279, none)]

/-- 修订对齐 2018 年《刑事诉讼法》后的 4 个对应条号。 -/
def stateCompArt19Item3PatchedRefs : List (Nat × Option Nat) :=
  [(16, none), (177, some 2), (284, some 2), (290, none)]

/-- 现行《国家赔偿法》第 19 条第（三）项援引的 4 处刑诉法条号，在 2018 年现行刑诉法中无一指向“不追究刑事责任”条款。 -/
theorem stateComp_art19_all_four_refs_shifted :
    stateCompArt19Item3CurrentRefs.all (fun r => !isNonProsecutionBasis (cpl2018Topic r)) = true := by
  decide

/-- 现行第 19 条第（三）项首引之刑诉法第 15 条在 2018 年法中已变为“认罪认罚从宽制度”。 -/
theorem stateComp_art19_ref15_hits_plea_leniency :
    cpl2018Topic (15, none) = .pleaLeniencyPrinciple := by
  rfl

/-- 修法同步调整为第 16、177(2)、284(2)、290 条后，全部 4 处引用 100% 精确命中“不追究刑事责任”实体条款。 -/
theorem stateComp_art19_patched_all_four_valid :
    stateCompArt19Item3PatchedRefs.all (fun r => isNonProsecutionBasis (cpl2018Topic r)) = true := by
  decide

/-! ## 二、《选举法》第 31 条第 2 款：换届间接选举单名额无自然数解 -/

/-- 间接选举差额法定条件（第 31 条第 2 款后段）：候选人数 `c` 多于应选名额 `n` 的 1/5 至 1/2，
即 `6 * n ≤ 5 * c ∧ 2 * c ≤ 3 * n`（精确整数不等式，零浮点）。 -/
def indirectElectionValid (seats candidates : Nat) : Prop :=
  6 * seats ≤ 5 * candidates ∧ 2 * candidates ≤ 3 * seats

/-- 直接选举差额法定条件（第 31 条第 2 款前段）：候选人数 `c` 多于应选名额 `n` 的 1/3 至 1 倍，
即 `4 * n ≤ 3 * c ∧ c ≤ 2 * n`。 -/
def directElectionValid (seats candidates : Nat) : Prop :=
  4 * seats ≤ 3 * candidates ∧ candidates ≤ 2 * seats

/-- 严格数学证明：换届间接选举应选 1 名代表时，法定差额比例区间 `[1.2, 1.5]` 在自然数集合中无解。 -/
theorem election_art31_indirect_one_seat_no_solution :
    ∀ candidates : Nat, ¬ indirectElectionValid 1 candidates := by
  intro c h
  unfold indirectElectionValid at h
  omega

/-- 对照验证：间接选举应选 2 名代表时，`c = 3` 是唯一自然数解。 -/
theorem election_art31_indirect_two_seats_unique_three :
    ∀ candidates : Nat, indirectElectionValid 2 candidates ↔ candidates = 3 := by
  intro c
  unfold indirectElectionValid
  omega

/-- 对照验证：直接选举（多 1/3 至 1 倍）在任意应选名额 `n ≥ 1` 下恒存在合法候选人数（`c = 2n`）。 -/
theorem election_art31_direct_always_solvable (seats : Nat) (h : seats ≥ 1) :
    ∃ candidates : Nat, directElectionValid seats candidates := by
  refine ⟨2 * seats, ?_⟩
  unfold directElectionValid
  omega

/-- 修法补丁验证：增补“应选代表为一人时，代表候选人应为二人”后，任意名额 `n ≥ 1` 的换届间接选举恒有整数解。 -/
def indirectElectionPatched (seats candidates : Nat) : Prop :=
  if seats = 1 then candidates = 2 else indirectElectionValid seats candidates

theorem election_art31_indirect_patched_always_solvable (seats : Nat) (h : seats ≥ 1) :
    ∃ candidates : Nat, indirectElectionPatched seats candidates := by
  by_cases h1 : seats = 1
  · subst h1
    exact ⟨2, by simp [indirectElectionPatched]⟩
  · refine ⟨seats + (seats + 4) / 5, ?_⟩
    simp only [indirectElectionPatched, h1, ↓reduceIte, indirectElectionValid]
    omega

/-! ## 三、《公司法》（2023 修订）第 161 条 × 第 162 条：相邻条款穷尽例外清单漏项 -/

/-- 股份有限公司异议股东回购或法定回购事由分类。 -/
inductive ShareBuybackGround where
  | capitalReduction             -- 第162条第1款第（一）项：减少注册资本
  | mergerWithShareholderCorp    -- 第162条第1款第（二）项：与持有本公司股份的其他公司合并
  | employeeIncentive            -- 第162条第1款第（三）项：员工持股计划或股权激励
  | dissentMergerOrSplit         -- 第162条第1款第（四）项：对合并、分立决议持异议
  | convertibleBond              -- 第162条第1款第（五）项：转换可转债
  | listedValueDefense           -- 第162条第1款第（六）项：上市公司维护公司价值及股东权益
  | art161FiveYearNoDividend     -- 第161条第1款第（一）项：连续五年盈利不分配利润（非公开发行）
  | art161TransferMajorAssets    -- 第161条第1款第（二）项：转让主要财产（非公开发行）
  | art161TermExtension          -- 第161条第1款第（三）项：营业期限届满修章存续（非公开发行）
  deriving DecidableEq, Repr

/-- 第 161 条第 1 款赋予非公开发行股份公司异议股东请求回购的法定情形。 -/
def permittedByCompanyArt161 : ShareBuybackGround → Bool
  | .art161FiveYearNoDividend  => true
  | .art161TransferMajorAssets => true
  | .art161TermExtension       => true
  | _                          => false

/-- 第 162 条第 1 款穷尽列举（一）至（六）项的字面除外情形（未列明第 161 条情形）。 -/
def permittedByCompanyArt162Literal : ShareBuybackGround → Bool
  | .capitalReduction          => true
  | .mergerWithShareholderCorp => true
  | .employeeIncentive         => true
  | .dissentMergerOrSplit      => true
  | .convertibleBond           => true
  | .listedValueDefense        => true
  | _                          => false

/-- 第 161 条新增的全部三类异议股东回购情形，按第 162 条第 1 款字面穷尽清单均被禁止，构成同法相邻条款逻辑冲突。 -/
theorem company_art161_art162_all_three_grounds_conflict (g : ShareBuybackGround)
    (h : permittedByCompanyArt161 g = true) :
    permittedByCompanyArt162Literal g = false := by
  cases g <;> simp_all [permittedByCompanyArt161, permittedByCompanyArt162Literal]

/-- 修法补丁：在第 162 条第 1 款除外清单中增列第 161 条情形后，第 161 条全部情形均获统一允许。 -/
def permittedByCompanyArt162Patched (g : ShareBuybackGround) : Bool :=
  permittedByCompanyArt162Literal g || permittedByCompanyArt161 g

theorem company_art161_art162_patched_consistent (g : ShareBuybackGround)
    (h : permittedByCompanyArt161 g = true) :
    permittedByCompanyArt162Patched g = true := by
  simp [permittedByCompanyArt162Patched, h]

/-! ## 四、《保险法》（2015 修正）第 159 条：行政罚款上限轻重倒挂（多赚 1 元反少罚 5 万元） -/

/-- 《保险法》第 159 条法定罚款上限（单位：分）：
- 违法所得不足 5 万元（`< 5,000,000` 分）：上限 30 万元（`30,000,000` 分）；
- 违法所得 5 万元以上（`≥ 5,000,000` 分）：上限为违法所得的 5 倍。 -/
def insuranceArt159MaxFineFen (illegalGainFen : Nat) : Nat :=
  if illegalGainFen < 5_000_000 then
    30_000_000
  else
    5 * illegalGainFen

/-- 精准倒挂反例：违法所得 49,999 元罚款上限 30 万元；多赚 1 元至 50,000 元，罚款上限反降至 25 万元（倒挂 5 万元）。 -/
theorem insurance_art159_ceiling_inversion_witness :
    insuranceArt159MaxFineFen 4_999_900 = 30_000_000 ∧
    insuranceArt159MaxFineFen 5_000_000 = 25_000_000 ∧
    insuranceArt159MaxFineFen 5_000_000 + 5_000_000 = insuranceArt159MaxFineFen 4_999_900 := by
  decide

/-- 全称倒挂区间刻画：违法所得在 `[5 万元, 6 万元)` 闭开区间内的任意数额，其法定最高罚款均严格低于无违法所得时的 30 万元上限。 -/
theorem insurance_art159_inversion_band (gainFen : Nat)
    (hLo : 5_000_000 ≤ gainFen) (hHi : gainFen < 6_000_000) :
    insuranceArt159MaxFineFen gainFen < insuranceArt159MaxFineFen 0 := by
  unfold insuranceArt159MaxFineFen
  have hnot : ¬ gainFen < 5_000_000 := by omega
  simp [hnot]
  omega

/-- 修法方案 A：将“不足 5 万元”档上限与 5 倍口径对齐（5万 × 5 = 25万）；全称证明单调不降。 -/
def insuranceArt159PatchedCap25w (illegalGainFen : Nat) : Nat :=
  if illegalGainFen < 5_000_000 then 25_000_000 else 5 * illegalGainFen

theorem insurance_art159_patchA_monotone (g1 g2 : Nat) (h : g1 ≤ g2) :
    insuranceArt159PatchedCap25w g1 ≤ insuranceArt159PatchedCap25w g2 := by
  unfold insuranceArt159PatchedCap25w
  split <;> split <;> omega

/-- 修法方案 B：保留 30 万元定额上限，将分界线由 5 万元调至 6 万元（30万 ÷ 5）；全称证明单调不降。 -/
def insuranceArt159PatchedThreshold6w (illegalGainFen : Nat) : Nat :=
  if illegalGainFen < 6_000_000 then 30_000_000 else 5 * illegalGainFen

theorem insurance_art159_patchB_monotone (g1 g2 : Nat) (h : g1 ≤ g2) :
    insuranceArt159PatchedThreshold6w g1 ≤ insuranceArt159PatchedThreshold6w g2 := by
  unfold insuranceArt159PatchedThreshold6w
  split <;> split <;> omega

/-! ## 五、《刑法》第 333 条第 2 款 × 第 234 条第 1 款：暴力强迫卖血致轻伤字面刑罚倒挂 -/

/-- 暴力强迫卖血后果分级。 -/
inductive ForcedBloodOutcome where
  | noInjury       -- 未造成伤害：第333条第1款后段，5年至10年有期徒刑（60–120个月）
  | minorInjury    -- 造成轻伤：按第333条第2款字面转致第234条第1款，3年以下（0–36个月）
  | seriousInjury  -- 造成重伤：转致第234条第2款，3年至10年（36–120个月）
  deriving DecidableEq, Repr

/-- 按条文字面转致得到的有期徒刑上下限（单位：月）。 -/
def art333LiteralMonthsRange : ForcedBloodOutcome → Nat × Nat
  | .noInjury      => (60, 120)
  | .minorInjury   => (0, 36)
  | .seriousInjury => (36, 120)

/-- 严格证明字面罪刑倒挂：暴力强迫卖血致人轻伤的法定最高刑（36 个月）严格低于未致伤的法定最低刑（60 个月），倒挂 24 个月。 -/
theorem criminal_art333_minor_injury_ceiling_below_no_injury_floor :
    (art333LiteralMonthsRange .minorInjury).2 + 24 = (art333LiteralMonthsRange .noInjury).1 ∧
    (art333LiteralMonthsRange .minorInjury).2 < (art333LiteralMonthsRange .noInjury).1 := by
  decide

/-- 修法/合宪性限缩方案：第 333 条第 2 款明确改为“致人重伤或者死亡，或者依照从一重处断原则”，轻伤仍按强迫卖血罪（60–120 个月）从重处罚，下限不再倒挂。 -/
def art333PatchedMonthsRange : ForcedBloodOutcome → Nat × Nat
  | .noInjury      => (60, 120)
  | .minorInjury   => (60, 120)
  | .seriousInjury => (60, 120)

theorem criminal_art333_patched_floor_monotone :
    (art333PatchedMonthsRange .noInjury).1 ≤ (art333PatchedMonthsRange .minorInjury).1 ∧
    (art333PatchedMonthsRange .minorInjury).1 ≤ (art333PatchedMonthsRange .seriousInjury).1 := by
  decide

/-! ## 六、《农民专业合作社法》第 59 条第 2 款 × 第 62 条：不设理事会联合社退社接收主体落空 -/

/-- 农民专业合作社联合社治理机构配置（第 59 条允许仅设成员大会与理事长，不设理事会）。 -/
structure CooperativeUnionOrg where
  hasCouncil : Bool    -- 是否根据需要设立理事会（第59条第2款可选）
  hasChair   : Bool    -- 是否设有理事长/成员大会代表（第59条第1款必设）
  deriving DecidableEq, Repr

/-- 按第 62 条字面（仅向理事会提出书面退社），接收退社申请的法定主体是否实际存在。 -/
def art62LiteralWithdrawalRecipientExists (org : CooperativeUnionOrg) : Bool :=
  org.hasCouncil

/-- 补齐同法第 25 条“向理事长或者理事会提出”后的接收主体存在性。 -/
def art62PatchedWithdrawalRecipientExists (org : CooperativeUnionOrg) : Bool :=
  org.hasCouncil || org.hasChair

/-- 依法不设理事会（`hasCouncil = false`）的合法联合社，按第 62 条字面无法找到书面退社接收主体。 -/
theorem coop_art59_art62_no_council_recipient_deadlock (org : CooperativeUnionOrg)
    (hNoCouncil : org.hasCouncil = false) :
    art62LiteralWithdrawalRecipientExists org = false := by
  simp [art62LiteralWithdrawalRecipientExists, hNoCouncil]

/-- 补入“理事长或者理事会”后，只要联合社设有法定理事长或理事会，成员退社申请恒有确定接收主体。 -/
theorem coop_art62_patched_recipient_always_exists (org : CooperativeUnionOrg)
    (hChair : org.hasChair = true) :
    art62PatchedWithdrawalRecipientExists org = true := by
  simp [art62PatchedWithdrawalRecipientExists, hChair]

/-! ## 七、《人民法院组织法》第 30 条第 2 款：院长与庭长同庭参审时的“双审判长”势冲突 -/

/-- 合议庭参审官员配置。 -/
structure CollegialPanelOfficers where
  presidentPresent     : Bool  -- 院长是否参加审理
  divisionChiefPresent : Bool  -- 庭长是否参加审理
  deriving DecidableEq, Repr

/-- 按第 30 条第 2 款后句“院长或者庭长参加审理案件时，由自己担任审判长”字面统计必须自任审判长的人数。 -/
def mandatorySelfPresidingCount (p : CollegialPanelOfficers) : Nat :=
  (if p.presidentPresent then 1 else 0) + (if p.divisionChiefPresent then 1 else 0)

/-- 院长与庭长同时参加同一合议庭审理时，字面强制自任审判长人数为 2，与前句“由一名法官担任审判长”（人数 = 1）直接冲突。 -/
theorem courtOrg_art30_dual_presiding_conflict :
    mandatorySelfPresidingCount ⟨true, true⟩ = 2 ∧
    mandatorySelfPresidingCount ⟨true, true⟩ ≠ 1 := by
  decide

/-- 补入层级优先序（院长优先于庭长）后的唯一审判长指派函数。 -/
inductive PresidingRole where
  | courtPresident
  | divisionChief
  | designatedJudge
  deriving DecidableEq, Repr

def resolvePresidingJudge (p : CollegialPanelOfficers) : PresidingRole :=
  if p.presidentPresent then .courtPresident
  else if p.divisionChiefPresent then .divisionChief
  else .designatedJudge

/-- 按优先序指派后，任意参审组合恒产生唯一确定的审判长角色，且院长与庭长同庭时由院长担任。 -/
theorem courtOrg_art30_priority_resolves_conflict :
    resolvePresidingJudge ⟨true, true⟩ = .courtPresident ∧
    resolvePresidingJudge ⟨false, true⟩ = .divisionChief ∧
    resolvePresidingJudge ⟨false, false⟩ = .designatedJudge := by
  decide

/-! ## 八、《证券法》第 103、124 条 × 2023《公司法》第 146 / 178 条：任职禁令援引条号错位 -/

/-- 2023 年修订《公司法》（2024 年 7 月 1 日施行）相关条文的实质主题。 -/
inductive Company2023Topic where
  | classShareVote               -- 第146条：发行类别股的公司特别事项表决
  | officerDisqualification      -- 第178条：不得担任董监高的法定情形（原2018年第146条）
  | other
  deriving DecidableEq, Repr

def company2023Topic : Nat → Company2023Topic
  | 146 => .classShareVote
  | 178 => .officerDisqualification
  | _   => .other

/-- 现行《证券法》第 103 条与第 124 条所引的《公司法》条号（仍沿用 2018 年《公司法》第 146 条）。 -/
def securitiesLawCurrentCompanyRefs : List Nat := [146, 146]

/-- 修订对齐 2023 年《公司法》后的对应条号（第 178 条）。 -/
def securitiesLawPatchedCompanyRefs : List Nat := [178, 178]

/-- 《证券法》第 103 条、第 124 条援引的《公司法》第 146 条，在现行 2023《公司法》中已指向类别股表决而非任职禁令。 -/
theorem securities_art103_art124_company_ref_shifted :
    securitiesLawCurrentCompanyRefs.all (fun n => company2023Topic n == .classShareVote) = true ∧
    securitiesLawCurrentCompanyRefs.all (fun n => company2023Topic n != .officerDisqualification) = true := by
  decide

/-- 同步修订为《公司法》第 178 条后，两处援引全部精确命中董监高任职禁止条款。 -/
theorem securities_art103_art124_patched_valid :
    securitiesLawPatchedCompanyRefs.all (fun n => company2023Topic n == .officerDisqualification) = true := by
  decide

/-! ## 九、《消费者权益保护法》第 56 条：零违法所得最高罚 50 万元，有 1 元违法所得反仅最高罚 10 元 -/

/-- 《消费者权益保护法》第 56 条法定罚款上限（单位：分）：
- 没有违法所得（`illegalGainFen = 0`）：上限 50 万元（`50,000,000` 分）；
- 有违法所得（`illegalGainFen > 0`）：上限为违法所得的 10 倍。 -/
def consumerArt56MaxFineFen (illegalGainFen : Nat) : Nat :=
  if illegalGainFen = 0 then
    50_000_000
  else
    10 * illegalGainFen

/-- 精确倒挂见证：零违法所得上限 50 万元，有 1 元（100 分）违法所得时上限骤降至 10 元（1,000 分），落差 499,990 元。 -/
theorem consumer_art56_one_yuan_inversion_witness :
    consumerArt56MaxFineFen 0 = 50_000_000 ∧
    consumerArt56MaxFineFen 100 = 1_000 ∧
    consumerArt56MaxFineFen 100 < consumerArt56MaxFineFen 0 := by
  decide

/-- 全称倒挂区间刻画：违法所得严格大于 0 且不足 5 万元（`0 < g < 5,000,000` 分）的任意数额，罚款上限均严格低于无违法所得时的 50 万元上限。 -/
theorem consumer_art56_inversion_band (gainFen : Nat)
    (hPos : 0 < gainFen) (hLt : gainFen < 5_000_000) :
    consumerArt56MaxFineFen gainFen < consumerArt56MaxFineFen 0 := by
  unfold consumerArt56MaxFineFen
  have hne : gainFen ≠ 0 := by omega
  simp [hne]
  omega

/-- 修法补丁：将“没有违法所得的”改为“没有违法所得或者违法所得不足五万元的，处以五十万元以下的罚款”；全称证明全局单调不降。 -/
def consumerArt56PatchedMaxFineFen (illegalGainFen : Nat) : Nat :=
  if illegalGainFen < 5_000_000 then 50_000_000 else 10 * illegalGainFen

theorem consumer_art56_patched_monotone (g1 g2 : Nat) (h : g1 ≤ g2) :
    consumerArt56PatchedMaxFineFen g1 ≤ consumerArt56PatchedMaxFineFen g2 := by
  unfold consumerArt56PatchedMaxFineFen
  split <;> split <;> omega

/-! ## 十、《特种设备安全法》第 72 条 × 第 90、91 条：四级事故体系在罚则中漏列“特别重大事故” -/

/-- 《特种设备安全法》第 72 条规定的四级特种设备事故等级。 -/
inductive SpecialEquipAccidentLevel where
  | general        -- 一般事故
  | larger         -- 较大事故
  | major          -- 重大事故
  | extraordinary  -- 特别重大事故
  deriving DecidableEq, Repr

/-- 第 90 条（单位罚款区间，单位：万元）字面仅列举前三档，未涵盖特别重大事故。 -/
def specialEquipArt90UnitFineRangeWan : SpecialEquipAccidentLevel → Option (Nat × Nat)
  | .general       => some (10, 20)
  | .larger        => some (20, 50)
  | .major         => some (50, 200)
  | .extraordinary => none

/-- 第 91 条（主要负责人上一年年收入罚款百分比）字面仅列举前三档，未涵盖特别重大事故。 -/
def specialEquipArt91ChiefIncomePct : SpecialEquipAccidentLevel → Option Nat
  | .general       => some 30
  | .larger        => some 40
  | .major         => some 60
  | .extraordinary => none

/-- 严格证明漏项：第 72 条明确确立的“特别重大事故”在第 90 条与第 91 条中均无对应罚款档位。 -/
theorem specialEquip_art90_art91_omit_extraordinary :
    specialEquipArt90UnitFineRangeWan .extraordinary = none ∧
    specialEquipArt91ChiefIncomePct .extraordinary = none := by
  decide

/-- 修法补丁：按《安全生产法》梯度增补第（四）项特别重大事故档位后，全部四级事故均获覆盖且罚款单调递增。 -/
def specialEquipArt90PatchedMinWan : SpecialEquipAccidentLevel → Nat
  | .general       => 10
  | .larger        => 20
  | .major         => 50
  | .extraordinary => 200

def specialEquipArt91PatchedPct : SpecialEquipAccidentLevel → Nat
  | .general       => 30
  | .larger        => 40
  | .major         => 60
  | .extraordinary => 80

theorem specialEquip_patched_all_four_levels_strictly_increasing :
    specialEquipArt90PatchedMinWan .general < specialEquipArt90PatchedMinWan .larger ∧
    specialEquipArt90PatchedMinWan .larger < specialEquipArt90PatchedMinWan .major ∧
    specialEquipArt90PatchedMinWan .major < specialEquipArt90PatchedMinWan .extraordinary ∧
    specialEquipArt91PatchedPct .general < specialEquipArt91PatchedPct .larger ∧
    specialEquipArt91PatchedPct .larger < specialEquipArt91PatchedPct .major ∧
    specialEquipArt91PatchedPct .major < specialEquipArt91PatchedPct .extraordinary := by
  decide

end CnLaw.Semantics.NationalSweepDiscoveries
