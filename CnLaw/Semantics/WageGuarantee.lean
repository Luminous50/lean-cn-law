import CnLaw.Generated.ConstructionWageGuarantee

/-!
《工程建设领域农民工工资保证金规定》（人社部发〔2021〕65号）第20条。
仅评估施工总承包单位一次实际使用后的完整履行记录（至少观察至期限届满）。
第19条支付事实及第29条适用分类由外部核实。金额为分，工作日从使用起
按外部核实的口径计数，0 可表示当即履行。未提供记录表示截至届满未履行。
-/

namespace CnLaw.Semantics.WageGuarantee

inductive Regime where
  | newProject
  | ongoingWithoutDeposit
  | legacy
  deriving DecidableEq

/-- 现金原已足额，期间无其他本金变动。paid 为截至该日累计补入本金。 -/
structure Payment where
  day : Nat
  paid : Nat

/-- 范围以外部已核实的等价类编码，同码当且仅当担保范围相同。 -/
structure Letter where
  scope : Nat
  amount : Nat

/-- 记录已核实的新银行保函。开立在先，提供可缺失。 -/
structure Issue where
  opened : Nat
  letter : Letter
  delivered : Option Nat

inductive Record where
  | cash (required : Nat) (payment : Option Payment)
  | bank (original : Letter) (replacement : Option Issue)

def Record.base : Record → Nat
  | .cash required _ => required
  | .bank original _ => original.amount

/-- 数据矛盾与逾期履行分开。 -/
def coherent : Record → Bool
  | .bank _ (some i) =>
    decide (0 < i.letter.amount) && (i.delivered.all fun d => decide (i.opened ≤ d))
  | _ => true

/-- 第20条第2款末句，仅判断因开立新函而失效这一事由。 -/
def superseded (replacement : Option Issue) (asOf : Nat) : Bool :=
  replacement.any fun i => decide (i.opened ≤ asOf)

def fulfilled (used : Nat) : Record → Bool
  | .cash required payment => payment.any fun p =>
    decide (p.day ≤ 10 ∧ required ≤ required - used + p.paid)
  | .bank original replacement => replacement.any fun i =>
    i.delivered.any fun d =>
      decide (d ≤ 10 ∧ i.letter.scope = original.scope ∧ i.letter.amount = original.amount)

/-- none 表示旧制、未使用或输入无效。some 仅评价第20条的按期履行。 -/
def assess (r : Regime) (used : Nat) (record : Record) : Option Bool :=
  if r ≠ .legacy ∧ 0 < used ∧ used ≤ record.base ∧ coherent record = true then
    some (fulfilled used record)
  else none

theorem invalid_issue_iff (o n : Letter) (a d : Nat) :
    coherent (.bank o (some ⟨a, n, some d⟩)) = false ↔ n.amount = 0 ∨ d < a := by
  simp [coherent]
  grind

theorem excluded_iff (r : Regime) (u : Nat) (x : Record) :
    assess r u x = none ↔ r = .legacy ∨ u = 0 ∨ x.base < u ∨ coherent x = false := by
  simp [assess, ite_eq_right_iff]
  grind

theorem cash_iff (r : Regime) (u b : Nat) (p : Payment) :
    assess r u (.cash b (some p)) = some true ↔
      r ≠ .legacy ∧ 0 < u ∧ u ≤ b ∧ p.day ≤ 10 ∧ u ≤ p.paid := by
  simp [assess, Record.base, coherent, fulfilled]
  grind

theorem cash_missing (r : Regime) (u b : Nat) (hr : r ≠ .legacy) (hu : 0 < u) (hb : u ≤ b) :
    assess r u (.cash b none) = some false := by
  simp [assess, hr, hu, hb, Record.base, coherent, fulfilled]

theorem bank_iff (r : Regime) (u : Nat) (o n : Letter) (a d : Nat) :
    assess r u (.bank o (some ⟨a, n, some d⟩)) = some true ↔
      r ≠ .legacy ∧ 0 < u ∧ u ≤ o.amount ∧ a ≤ d ∧ d ≤ 10 ∧
        n.scope = o.scope ∧ n.amount = o.amount := by
  simp [assess, Record.base, coherent, fulfilled]
  grind

theorem bank_missing (r : Regime) (u : Nat) (o : Letter)
    (hr : r ≠ .legacy) (hu : 0 < u) (hb : u ≤ o.amount) :
    assess r u (.bank o none) = some false := by
  simp [assess, hr, hu, hb, Record.base, coherent, fulfilled]

theorem opened_only (r : Regime) (u : Nat) (o n : Letter) (a : Nat)
    (hr : r ≠ .legacy) (hu : 0 < u) (hb : u ≤ o.amount) (hn : 0 < n.amount) :
    assess r u (.bank o (some ⟨a, n, none⟩)) = some false := by
  simp [assess, hr, hu, hb, hn, Record.base, coherent, fulfilled]

theorem superseded_iff (i : Issue) (t : Nat) :
    superseded (some i) t = true ↔ i.opened ≤ t := by
  simp [superseded]

theorem no_opening (t : Nat) : superseded none t = false := by rfl

theorem residual_fails (r : Regime) (u : Nat) (o : Letter) (a d scope : Nat)
    (hr : r ≠ .legacy) (hu : 0 < u) (hb : u < o.amount) (had : a ≤ d) :
    assess r u (.bank o (some ⟨a, ⟨scope, o.amount - u⟩, some d⟩)) = some false := by
  simp [assess, hr, hu, Nat.le_of_lt hb, had, Record.base, coherent, fulfilled]
  grind

example : assess .newProject 8000000
    (.bank ⟨1, 30000000⟩ (some ⟨10, ⟨1, 22000000⟩, some 10⟩)) = some false := by decide

example : assess .newProject 8000000
    (.bank ⟨1, 30000000⟩ (some ⟨10, ⟨1, 30000000⟩, some 10⟩)) = some true := by decide

end CnLaw.Semantics.WageGuarantee
