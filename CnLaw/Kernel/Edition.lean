import CnLaw.Kernel.TextPosition

namespace CnLaw.Edition

abbrev Day := DatedReference.Day

abbrev EndReason := DatedReference.EndReason

structure Version where
  instrument : String
  corpusId : String
  sha256 : String
  firstDay : Day
  ending : Option (Day × EndReason)
  deriving Repr, DecidableEq

inductive State where
  | notYetInForce | inForce | ended (reason : EndReason)
  deriving Repr, DecidableEq

def Version.stateAt (v : Version) (day : Day) : State :=
  if day < v.firstDay then .notYetInForce
  else match v.ending with
  | some (stop, reason) => if day < stop then .inForce else .ended reason
  | none => .inForce

inductive Lookup where
  | unknownInstrument | outsideRecordedPeriods | unique (v : Version) | conflictingVersions
  deriving Repr, DecidableEq

/-- Text in force on a date. Facts and any case-specific transitional rule are separate. -/
def lookup (versions : List Version) (instrument : String) (day : Day) : Lookup :=
  let known := versions.filter (·.instrument == instrument)
  match known.filter (fun v => v.stateAt day == .inForce) with
  | [v] => .unique v
  | [] => if known.isEmpty then .unknownInstrument else .outsideRecordedPeriods
  | _ => .conflictingVersions

inductive EventKind where
  | enactment | amendment | repeal | expiry
  deriving Repr, DecidableEq

/-- Separate lists support insertions, removals, splits and mergers without inventing counterparts. -/
structure Change where
  before : List TextPosition
  after : List TextPosition
  deriving Repr, DecidableEq

structure Event where
  id : String
  kind : EventKind
  decided : Day
  effective : Day
  source : String
  authority : Option TextPosition := none
  oldEditions : List String
  newEditions : List String
  changes : List Change
  deriving Repr, DecidableEq

def Event.successors (event : Event) (p : TextPosition) : List TextPosition :=
  (event.changes.filter (fun c => c.before.contains p)).flatMap Change.after

/-- A unique result is an edition of the requested law that was in force that day. -/
theorem unique_sound {vs : List Version} {law : String} {day : Day} {v : Version}
    (h : lookup vs law day = .unique v) :
    v ∈ vs ∧ v.instrument = law ∧ v.stateAt day = .inForce := by
  let known := vs.filter (·.instrument == law)
  have hf : known.filter (fun row => row.stateAt day == .inForce) = [v] := by
    simp only [lookup] at h
    split at h
    · rename_i w he
      cases h
      exact he
    · split at h <;> contradiction
    · contradiction
  have hm : v ∈ known.filter (fun row => row.stateAt day == .inForce) := by rw [hf]; simp
  obtain ⟨hk, hs⟩ := List.mem_filter.mp hm
  obtain ⟨hv, hl⟩ := List.mem_filter.mp hk
  exact ⟨hv, beq_iff_eq.mp hl, beq_iff_eq.mp hs⟩

/-- A single matching input row suffices, independent of the order of all unrelated rows. -/
theorem unique_of_singleton {vs : List Version} {law : String} {day : Day} {v : Version}
    (h : (vs.filter (·.instrument == law)).filter (fun row => row.stateAt day == .inForce) = [v]) :
    lookup vs law day = .unique v := by simp [lookup, h]

/-- An arc requires an explicit source and destination in the same recorded change. -/
theorem successor_iff (event : Event) (p q : TextPosition) :
    q ∈ event.successors p ↔ ∃ change ∈ event.changes, p ∈ change.before ∧ q ∈ change.after := by
  simp only [Event.successors, List.mem_flatMap, List.mem_filter, List.contains_iff_mem]
  constructor
  · rintro ⟨c, ⟨hc, hp⟩, hq⟩
    exact ⟨c, hc, hp, hq⟩
  · rintro ⟨c, hc, hp, hq⟩
    exact ⟨c, ⟨hc, hp⟩, hq⟩

/-- The end date is excluded from a nonempty historical version interval. -/
theorem end_date_excluded (v : Version) (day : Day) (reason : EndReason)
    (h : v.ending = some (day, reason)) (hstart : v.firstDay ≤ day) :
    v.stateAt day = .ended reason := by
  simp [Version.stateAt, h, Nat.not_lt.mpr hstart]

end CnLaw.Edition
