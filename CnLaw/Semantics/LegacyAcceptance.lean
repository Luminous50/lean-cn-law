import CnLaw.Semantics.Succession
import CnLaw.Kernel.Interpretation

/-! Civil Code Arts. 201, 203, 1121, 1124 and 1133; succession interpretation I
Art. 44. Dates are Gregorian day ordinals. Chronology is established evidence.
The two readings of pre-death knowledge carry different legal authority. -/
namespace CnLaw.Semantics.LegacyAcceptance

open CnLaw.Semantics.Succession

inductive Beneficiary where
  | statutoryHeir | otherPerson | organizationOrState
  deriving DecidableEq, Repr

/-- An effective testamentary disposition of personal property under Art. 1133(2–3). -/
def role : Beneficiary → RoleInSuccession
  | .statutoryHeir => .heir
  | .otherPerson | .organizationOrState => .legatee

inductive Reading where
  | caseDeath       -- Shijingshan court explanation; prompt notice in the adjudicated case
  | draftNotice     -- SPC consultation draft of 10 November 2026, Art. 12(1)
  deriving DecidableEq, Repr

inductive Knowledge where
  | beforeDeath (learnedDeath : Option Nat)
  | afterOpening (learnedLegacy : Option Nat)
  deriving DecidableEq, Repr

/-- Status specifically for extrapolating to the hypothetical late-notice case.
The published court account concerned prompt notice. The other source is a draft. -/
def lateNoticeStatus : Reading → Interpretation.CandidateStatus
  | .caseDeath => .unverified
  | .draftNotice => .counterfactual

theorem late_notice_comparisons_outside_current (r : Reading) :
    (lateNoticeStatus r).inCurrentRuleSet = false := by cases r <;> rfl

/-- The death reading needs no date of actual notice. Any *supplied* evidence
of notice or post-opening knowledge must still be chronologically possible. -/
def anchor (reading : Reading) (death : Nat) (known : Knowledge) : Option Nat :=
  match known with
  | .afterOpening d => d.filter (fun day => decide (death ≤ day))
  | .beforeDeath d =>
      if d.any (fun day => decide (day < death)) then none
      else match reading with
        | .caseDeath => some death
        | .draftNotice => d

/-- The calendar returns the nominal day itself or the first day after the
statutory holiday. Missing calendar evidence and backward adjustments are rejected. -/
abbrev ClosingCalendar := Nat → Option Nat

def deadline (cal : ClosingCalendar) (first : Nat) : Option Nat :=
  let nominal := first + 60
  (cal nominal).filter (fun last => decide (nominal ≤ last))

inductive Window where
  | unestablished | beforeAnchor | within | late
  deriving DecidableEq, Repr

/-- Day-level inquiry, before any applicable Art. 203 closing hour on the final day.
An effective declaration on the anchor day is possible; counting starts the next day. -/
def assess (cal : ClosingCalendar) (reading : Reading) (death : Nat) (known : Knowledge)
    (day : Nat) : Window :=
  match anchor reading death known with
  | none => .unestablished
  | some first =>
      if day < first then .beforeAnchor
      else if day ≤ first + 60 then .within
      else match deadline cal first with
        | none => .unestablished
        | some last => if day ≤ last then .within else .late

inductive PartyStep where
  | participating | joinAsCoPlaintiff | exclude | needsEvidence
  deriving DecidableEq, Repr

def remainingParty (willing : Bool) : PartyStep :=
  if willing then .participating else .joinAsCoPlaintiff

/-- For an heir, waiver is an established legally effective written waiver.
The legatee's sixty-day clock does not apply to this branch. -/
def heirParty (effectiveWaiver willing : Bool) : PartyStep :=
  if effectiveWaiver then .exclude else remainingParty willing

inductive LegacyRecord where
  | timelyAcceptance | timelyWaiver | noDeclaration
  deriving DecidableEq, Repr

/-- Art. 44, after litigation starts. Affirmative records represent established
timely declarations; for silence, supply the window as of the procedural inquiry. -/
def legacyParty (record : LegacyRecord) (asOf : Window) (willing : Bool) : PartyStep :=
  match record with
  | .timelyWaiver => .exclude
  | .timelyAcceptance => remainingParty willing
  | .noDeclaration => match asOf with
    | .late => .exclude
    | .unestablished => .needsEvidence
    | .within | .beforeAnchor => remainingParty willing

inductive Declaration where
  | noneEstablished | disputed | accepted (day : Nat) | waived (day : Nat)
  deriving DecidableEq, Repr

/-- The record is complete through the inquiry day, and any affirmative
statement has legally taken effect on the supplied date. A contested record
cannot be silently treated as no declaration. -/
def proceduralStep (cal : ClosingCalendar) (r : Reading) (death : Nat) (k : Knowledge)
    (evidence : Declaration) (inquiry : Nat) (willing : Bool) : PartyStep :=
  if inquiry < death then .needsEvidence else
    let asOf := assess cal r death k inquiry
    let statement := fun (day : Nat) (action : LegacyRecord) =>
      if inquiry < day then PartyStep.needsEvidence
      else match assess cal r death k day with
        | .within => legacyParty action asOf willing
        | .late => legacyParty .noDeclaration asOf willing
        | _ => .needsEvidence
    match evidence with
    | .disputed => .needsEvidence
    | .noneEstablished => legacyParty .noDeclaration asOf willing
    | .accepted day => statement day .timelyAcceptance
    | .waived day => statement day .timelyWaiver

theorem role_and_silence (b : Beneficiary) :
    silenceOutcomeAfterDeadline (role b) = .accepted ↔ b = .statutoryHeir := by
  cases b <;> decide

theorem post_opening_known (r : Reading) (death learned : Nat) (h : death ≤ learned) :
    anchor r death (.afterOpening (some learned)) = some learned := by simp [anchor, h]

theorem missing_post_opening (r : Reading) (death day : Nat) (cal : ClosingCalendar) :
    assess cal r death (.afterOpening none) day = .unestablished := rfl

theorem earlier_evidence_invalid (r : Reading) (death learned : Nat) (h : learned < death) :
    anchor r death (.beforeDeath (some learned)) = none ∧
    anchor r death (.afterOpening (some learned)) = none := by
  simp [anchor, h]

theorem two_anchors (death notice : Nat) (h : death ≤ notice) :
    anchor .caseDeath death (.beforeDeath (some notice)) = some death ∧
    anchor .draftNotice death (.beforeDeath (some notice)) = some notice := by
  simp [anchor, Nat.not_lt.mpr h]

theorem missing_date_depends_on_basis (death : Nat) :
    anchor .caseDeath death (.beforeDeath none) = some death ∧
    anchor .draftNotice death (.beforeDeath none) = none := ⟨rfl, rfl⟩

theorem deadline_iff (cal : ClosingCalendar) (first last : Nat) :
    deadline cal first = some last ↔ cal (first + 60) = some last ∧ first + 60 ≤ last := by
  cases h : cal (first + 60) with
  | none => simp [deadline, h]
  | some d => simp [deadline, h]

theorem last_day_and_next (cal : ClosingCalendar) (r : Reading) (death first last : Nat)
    (k : Knowledge) (a : anchor r death k = some first) (d : deadline cal first = some last) :
    assess cal r death k last = .within ∧ assess cal r death k (last + 1) = .late := by
  have bound := ((deadline_iff cal first last).mp d).2
  simp [assess, a, d, show ¬last < first by omega, show ¬last + 1 < first by omega,
    show ¬last + 1 ≤ first + 60 by omega]

theorem known_first_sixty (cal : ClosingCalendar) (r : Reading) (death first day : Nat)
    (k : Knowledge) (a : anchor r death k = some first) (lo : first ≤ day) (hi : day ≤ first + 60) :
    assess cal r death k day = .within := by simp [assess, a, Nat.not_lt.mpr lo, hi]

theorem disputed_is_unresolved (cal : ClosingCalendar) (r : Reading) (death day : Nat)
    (k : Knowledge) (w : Bool) :
    proceduralStep cal r death k .disputed day w = .needsEvidence := by
  simp [proceduralStep]

theorem late_silence_only_with_evidence (w : Bool) (t : Window) :
    legacyParty .noDeclaration t w = .exclude ↔ t = .late := by
  cases t <;> cases w <;> decide

theorem waiver_and_joinder (t : Window) (w : Bool) :
    legacyParty .timelyWaiver t w = .exclude ∧
    legacyParty .timelyAcceptance t false = .joinAsCoPlaintiff ∧
    heirParty true w = .exclude ∧ heirParty false false = .joinAsCoPlaintiff := by
  exact ⟨rfl, rfl, rfl, rfl⟩

/-- Ordinals relative to 10 January 2026: 11 March = 60, 26 March = 75,
27 March = 76, 25 May = 135. Both nominal closing days are working days. -/
theorem march_declaration :
    assess some .caseDeath 0 (.beforeDeath (some 75)) 76 = .late ∧
    assess some .draftNotice 0 (.beforeDeath (some 75)) 76 = .within ∧
    deadline some 0 = some 60 ∧ deadline some 75 = some 135 ∧
    proceduralStep some .caseDeath 0 (.beforeDeath (some 75)) (.accepted 76) 140 false = .exclude ∧
    proceduralStep some .draftNotice 0 (.beforeDeath (some 75)) (.accepted 76) 140 false =
      .joinAsCoPlaintiff := by decide

theorem disputed_readings_disagree :
    Interpretation.DisagreeOn (fun day : Nat => 75 ≤ day)
      (fun day => assess some .caseDeath 0 (.beforeDeath (some 75)) day = .within)
      (fun day => assess some .draftNotice 0 (.beforeDeath (some 75)) day = .within) := by
  exact ⟨76, by decide, Or.inr ⟨by decide, by decide⟩⟩

theorem holiday_boundary :
    let cal : ClosingCalendar := fun d => if d = 60 then some 62 else some d
    assess cal .caseDeath 0 (.afterOpening (some 0)) 61 = .within ∧
    assess cal .caseDeath 0 (.afterOpening (some 0)) 62 = .within ∧
    assess cal .caseDeath 0 (.afterOpening (some 0)) 63 = .late := by decide

end CnLaw.Semantics.LegacyAcceptance
