import CnLaw.Generated.WorkInjuryRegulationArticle25
import Std.Tactic

/-! 《工伤保险条例》第25条，国务院令第586号修订，2011-01-01施行。
仅核验设区的市级劳动能力鉴定委员会的专家组人数、作出结论的期限。
限材料完整、未放弃且未终止的工伤鉴定。专家库、随机性、相关性和送达另核。 -/

namespace CnLaw.Semantics.WorkInjuryAssessment

theorem source_paragraphs :
    Generated.WorkInjuryRegulationArticle25.sec_25.hasPath [1] = true ∧
    Generated.WorkInjuryRegulationArticle25.sec_25.hasPath [2] = true ∧
    Generated.WorkInjuryRegulationArticle25.sec_25.hasPath [3] = false := by decide

/-- 已抽取的不同专家人数。未知用 none，已知零人不合规。 -/
def panel (count : Option Nat) : Option Bool :=
  count.map fun n => decide (n = 3 ∨ n = 5)

/-- 从收到申请到作出结论的总日数与经核实的改期顺延日数。
日期倒置、顺延未明或超过总日数时，调用方传 none。 -/
structure Period where
  elapsed : Nat
  postponed : Nat
  valid : postponed ≤ elapsed

/-- 必要性与实际行使延长30日的权限分开查明。 -/
def extension (necessary exercised : Option Bool) : Option Bool :=
  match necessary, exercised with
  | some false, _ | _, some false => some false
  | some true, some true => some true
  | _, _ => none

/-- 两道上限均含当日。仅在延长会影响判断时才需要查明延长事实。 -/
def timely (period : Option Period) (necessary exercised : Option Bool) : Option Bool :=
  period.bind fun p =>
    if p.elapsed ≤ 60 + p.postponed then some true
    else if p.elapsed ≤ 90 + p.postponed then extension necessary exercised
    else some false

theorem panel_pass_iff (n : Option Nat) :
    panel n = some true ↔ n = some 3 ∨ n = some 5 := by
  cases n <;> simp [panel]

theorem panel_fail_iff (n : Option Nat) :
    panel n = some false ↔ ∃ k, n = some k ∧ k ≠ 3 ∧ k ≠ 5 := by
  cases n <;> simp [panel]

theorem panel_pending_iff (n : Option Nat) : panel n = none ↔ n = none := by
  cases n <;> simp [panel]

theorem extension_pass_iff (n e : Option Bool) :
    extension n e = some true ↔ n = some true ∧ e = some true := by
  rcases n with _ | (_ | _) <;> rcases e with _ | (_ | _) <;> decide

theorem extension_fail_iff (n e : Option Bool) :
    extension n e = some false ↔ n = some false ∨ e = some false := by
  rcases n with _ | (_ | _) <;> rcases e with _ | (_ | _) <;> decide

theorem missing_period (n e : Option Bool) : timely none n e = none := rfl

theorem ordinary (p : Period) (n e : Option Bool) (h : p.elapsed ≤ 60 + p.postponed) :
    timely (some p) n e = some true := by
  simp [timely, h]

theorem extension_window (p : Period) (n e : Option Bool)
    (lo : 60 + p.postponed < p.elapsed) (hi : p.elapsed ≤ 90 + p.postponed) :
    timely (some p) n e = extension n e := by
  simp [timely, Nat.not_le.mpr lo, hi]

theorem overdue (p : Period) (n e : Option Bool) (h : 90 + p.postponed < p.elapsed) :
    timely (some p) n e = some false := by
  have h60 : ¬ p.elapsed ≤ 60 + p.postponed := by omega
  simp [timely, h60, Nat.not_le.mpr h]

theorem pending_iff (p : Period) (n e : Option Bool) :
    timely (some p) n e = none ↔
      60 + p.postponed < p.elapsed ∧ p.elapsed ≤ 90 + p.postponed ∧
      n ≠ some false ∧ e ≠ some false ∧ (n = none ∨ e = none) := by
  have he : extension n e = none ↔
      n ≠ some false ∧ e ≠ some false ∧ (n = none ∨ e = none) := by
    rcases n with _ | (_ | _) <;> rcases e with _ | (_ | _) <;> decide
  by_cases lo : p.elapsed ≤ 60 + p.postponed
  · simp [ordinary p n e lo, Nat.not_lt.mpr lo]
  have h := Nat.lt_of_not_ge lo
  by_cases hi : p.elapsed ≤ 90 + p.postponed
  · simp [extension_window p n e h hi, he, h, hi]
  · simp [overdue p n e (Nat.lt_of_not_ge hi), hi]

theorem four_on_day_55 (n e : Option Bool) :
    panel (some 4) = some false ∧ timely (some ⟨55, 0, by decide⟩) n e = some true :=
  ⟨rfl, rfl⟩

end CnLaw.Semantics.WorkInjuryAssessment
