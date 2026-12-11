import CnLaw.Kernel.Basic

namespace CnLaw.DatedReference

/-- Chronologically sortable, already validated YYYYMMDD keys. -/
abbrev Day := Nat
structure Target where
  instrument : String
  article : Nat
  suffix : Nat := 0
  paragraph : Nat
  deriving DecidableEq, Repr

structure Window where
  target : Target
  begins : Day
  ends : Option Day
  deriving DecidableEq, Repr

def Window.covers (w : Window) (q : Target) (d : Day) : Bool :=
  decide (q = w.target ∧ w.begins ≤ d ∧ (w.ends.isNone ∨ d < w.ends.getD 0))

inductive Answer where
  | unknownTarget | outsideKnownWindows | unique (w : Window) | conflict
  deriving Repr, DecidableEq

def resolve (rows : List Window) (q : Target) (d : Day) : Answer :=
  match rows.filter (·.covers q d) with
  | [] => if rows.any (fun w => w.target == q) then .outsideKnownWindows else .unknownTarget
  | [w] => .unique w
  | _ => .conflict

theorem unique_sound {rows : List Window} {q : Target} {d : Day} {w : Window}
    (h : resolve rows q d = .unique w) : w ∈ rows ∧ w.covers q d = true := by
  have hf : rows.filter (·.covers q d) = [w] := by
    unfold resolve at h
    split at h
    · split at h <;> contradiction
    · rename_i v he
      cases h
      exact he
    · contradiction
  have hm : w ∈ rows.filter (·.covers q d) := by rw [hf]; simp
  exact List.mem_filter.mp hm

theorem exactEndExcluded (w : Window) (d : Day) (h : w.ends = some d) :
    w.covers w.target d = false := by
  simp [Window.covers, h]

structure RepealEvent where
  authority : Target
  target : Target
  date : Day
  deriving Repr, DecidableEq

/-- Reason why an edition or provision ceased to be in force as a text. -/
inductive EndReason where
  | superseded
  | repealed
  | expired
  deriving DecidableEq, Repr, Inhabited

/-- Text validity status on a calendar day.
Text validity is strictly separate from case-specific intertemporal applicability. -/
inductive ValidityStatus where
  | notYetInForce
  | inForce
  | superseded
  | repealed
  | expired
  deriving DecidableEq, Repr, Inhabited

def ValidityStatus.ofEndReason : EndReason → ValidityStatus
  | .superseded => .superseded
  | .repealed => .repealed
  | .expired => .expired

/-- Structural scope to which a validity window attaches within one corpus edition. -/
inductive ValidityScope where
  | corpus (corpusId : String)
  | provision (corpusId : String) (article : ArticleId) (path : StructuralPath)
  deriving DecidableEq, Repr, Inhabited

/-- Prefix test on arbitrary-depth structural paths (`[]` prefixes every path). -/
def pathPrefix : StructuralPath → StructuralPath → Bool
  | [], _ => true
  | _ :: _, [] => false
  | a :: as, b :: bs => a == b && pathPrefix as bs

theorem pathPrefix_refl : ∀ (p : StructuralPath), pathPrefix p p = true
  | [] => rfl
  | a :: as => by simp [pathPrefix, pathPrefix_refl as]

theorem pathPrefix_length_le : ∀ {p q : StructuralPath},
    pathPrefix p q = true → p.length ≤ q.length
  | [], _, _ => Nat.zero_le _
  | _ :: _, [], h => by simp [pathPrefix] at h
  | a :: as, b :: bs, h => by
    simp only [pathPrefix, Bool.and_eq_true] at h
    exact Nat.succ_le_succ (pathPrefix_length_le h.2)

theorem pathPrefix_same_length_eq : ∀ {p₁ p₂ q : StructuralPath},
    pathPrefix p₁ q = true → pathPrefix p₂ q = true → p₁.length = p₂.length → p₁ = p₂
  | [], [], _, _, _, _ => rfl
  | [], _ :: _, _, _, _, hl => by simp at hl
  | _ :: _, [], _, _, _, hl => by simp at hl
  | _ :: _, _ :: _, [], h₁, _, _ => by simp [pathPrefix] at h₁
  | a :: as, b :: bs, c :: cs, h₁, h₂, hl => by
    simp only [pathPrefix, Bool.and_eq_true, beq_iff_eq] at h₁ h₂
    have htail : as = bs := pathPrefix_same_length_eq h₁.2 h₂.2 (Nat.succ.inj hl)
    rw [h₁.1, h₂.1, htail]

namespace ValidityScope

def covers (s : ValidityScope) (corpusId : String) (article : ArticleId)
    (path : StructuralPath) : Bool :=
  match s with
  | .corpus cid => cid == corpusId
  | .provision cid art p => cid == corpusId && art == article && pathPrefix p path

def isExact (s : ValidityScope) (corpusId : String) (article : ArticleId)
    (path : StructuralPath) : Bool :=
  match s with
  | .corpus _ => false
  | .provision cid art p => cid == corpusId && art == article && p == path

def specificity : ValidityScope → Nat
  | .corpus _ => 0
  | .provision _ _ p => p.length + 1

theorem isExact_covers {s : ValidityScope} {cid : String} {art : ArticleId}
    {path : StructuralPath} (h : s.isExact cid art path = true) :
    s.covers cid art path = true := by
  cases s with
  | corpus _ => simp [isExact] at h
  | provision c a p =>
    simp only [isExact, Bool.and_eq_true, beq_iff_eq] at h
    rcases h with ⟨⟨hc, ha⟩, hp⟩
    subst hc ha hp
    simp [covers, pathPrefix_refl]

theorem covers_specificity_le {s : ValidityScope} {cid : String} {art : ArticleId}
    {path : StructuralPath} (h : s.covers cid art path = true) :
    s.specificity ≤ path.length + 1 := by
  cases s with
  | corpus _ => exact Nat.zero_le _
  | provision _ _ p =>
    simp only [covers, Bool.and_eq_true] at h
    exact Nat.succ_le_succ (pathPrefix_length_le h.2)

theorem isExact_specificity {s : ValidityScope} {cid : String} {art : ArticleId}
    {path : StructuralPath} (h : s.isExact cid art path = true) :
    s.specificity = path.length + 1 := by
  cases s with
  | corpus _ => simp [isExact] at h
  | provision _ _ p =>
    simp only [isExact, Bool.and_eq_true, beq_iff_eq] at h
    rw [specificity, h.2]

theorem covers_same_specificity_eq {s₁ s₂ : ValidityScope} {cid : String}
    {art : ArticleId} {path : StructuralPath}
    (h₁ : s₁.covers cid art path = true) (h₂ : s₂.covers cid art path = true)
    (hsp : s₁.specificity = s₂.specificity) : s₁ = s₂ := by
  cases s₁ with
  | corpus c₁ =>
    cases s₂ with
    | corpus c₂ =>
      simp only [covers, beq_iff_eq] at h₁ h₂
      rw [h₁, h₂]
    | provision _ _ _ => simp [specificity] at hsp
  | provision c₁ a₁ p₁ =>
    cases s₂ with
    | corpus _ => simp [specificity] at hsp
    | provision c₂ a₂ p₂ =>
      simp only [covers, Bool.and_eq_true, beq_iff_eq] at h₁ h₂
      simp only [specificity] at hsp
      have hp : p₁ = p₂ := pathPrefix_same_length_eq h₁.2 h₂.2 (Nat.succ.inj hsp)
      rw [h₁.1.1, h₂.1.1, h₁.1.2, h₂.1.2, hp]

end ValidityScope

/-- A half-open validity interval `[begins, stop)` attached to a corpus or any structural path. -/
structure ProvisionWindow where
  scope : ValidityScope
  begins : Day
  ending : Option (Day × EndReason)
  deriving DecidableEq, Repr

namespace ProvisionWindow

def statusAt (w : ProvisionWindow) (d : Day) : ValidityStatus :=
  if d < w.begins then .notYetInForce
  else match w.ending with
  | some (stop, reason) => if d < stop then .inForce else ValidityStatus.ofEndReason reason
  | none => .inForce

def isEndedAt (w : ProvisionWindow) (d : Day) : Bool :=
  match w.ending with
  | some (stop, _) => decide (w.begins ≤ d ∧ stop ≤ d)
  | none => false

/-- A recorded half-open interval `[begins, stop)` is well-formed when `begins < stop`
(or open-ended). -/
def validInterval (w : ProvisionWindow) : Bool :=
  match w.ending with
  | some (stop, _) => decide (w.begins < stop)
  | none => true

theorem statusAt_before_begins (w : ProvisionWindow) (d : Day) (h : d < w.begins) :
    w.statusAt d = .notYetInForce := by
  simp [statusAt, h]

theorem statusAt_inForce_iff (w : ProvisionWindow) (d : Day) :
    w.statusAt d = .inForce ↔
      w.begins ≤ d ∧ ∀ stop reason, w.ending = some (stop, reason) → d < stop := by
  unfold statusAt
  by_cases hlt : d < w.begins
  · constructor
    · intro h; simp [hlt] at h
    · intro h; exact absurd h.1 (Nat.not_le.mpr hlt)
  · have hge : w.begins ≤ d := Nat.le_of_not_lt hlt
    cases he : w.ending with
    | none => simp [hlt, hge]
    | some pair =>
      rcases pair with ⟨stop, reason⟩
      by_cases hstop : d < stop
      · simp [hlt, hge, hstop]
      · cases reason <;> simp [hlt, hstop, ValidityStatus.ofEndReason]

theorem statusAt_ended (w : ProvisionWindow) (d stop : Day) (reason : EndReason)
    (hstart : w.begins ≤ d) (hend : w.ending = some (stop, reason)) (hstop : stop ≤ d) :
    w.statusAt d = ValidityStatus.ofEndReason reason := by
  have h1 : ¬ d < w.begins := Nat.not_lt.mpr hstart
  have h2 : ¬ d < stop := Nat.not_lt.mpr hstop
  simp [statusAt, h1, hend, h2]

theorem not_inForce_cases {w : ProvisionWindow} {d : Day} (h : w.statusAt d ≠ .inForce) :
    d < w.begins ∨ w.isEndedAt d = true := by
  by_cases hlt : d < w.begins
  · exact Or.inl hlt
  · right
    have hge : w.begins ≤ d := Nat.le_of_not_lt hlt
    cases he : w.ending with
    | none =>
      exfalso
      apply h
      simp [statusAt, hlt, he]
    | some pair =>
      rcases pair with ⟨stop, reason⟩
      by_cases hstop : d < stop
      · exfalso
        apply h
        simp [statusAt, hlt, he, hstop]
      · have hle : stop ≤ d := Nat.le_of_not_lt hstop
        simp [isEndedAt, he, hge, hle]

end ProvisionWindow

/-- Kind of verified text-validity boundary exception:
- `earlyCommencement`: a narrower provision enters into force as text before an ancestor;
- `retainedValidity`: a narrower provision remains in force as text after an ancestor ends
  (strictly distinct from case-specific intertemporal applicability of repealed text to past facts). -/
inductive BoundaryExceptionKind where
  | earlyCommencement
  | retainedValidity
  deriving DecidableEq, Repr, Inhabited

/-- Record of a text-validity boundary exception.
The kernel NEVER treats `authorityRef` as self-certifying authorization: an independent
rule/authority verification layer must supply the `verify` predicate certifying that the
exception is legally authorized for its scope and period. -/
structure BoundaryException where
  kind : BoundaryExceptionKind
  ancestorScope : ValidityScope
  targetScope : ValidityScope
  begins : Day
  ending : Option Day
  authorityRef : String
  deriving DecidableEq, Repr

namespace BoundaryException

/-- Whether `ex` is certified by `verify`, has a well-formed half-open interval,
and targets `(anc, cid, art, path)` (where `anc` itself encloses `(cid, art, path)`)
for boundary direction `kind`. -/
def applicable (verify : BoundaryException → Bool) (kind : BoundaryExceptionKind)
    (ex : BoundaryException) (anc : ProvisionWindow)
    (cid : String) (art : ArticleId) (path : StructuralPath) : Bool :=
  verify ex &&
  (ex.kind == kind) &&
  (ex.ancestorScope == anc.scope) &&
  anc.scope.covers cid art path &&
  ex.targetScope.covers cid art path &&
  decide (anc.scope.specificity < ex.targetScope.specificity) &&
  (ex.ending.isNone || decide (ex.begins < ex.ending.getD 0))

/-- Whether `ex` is certified by `verify` and authorizes position `(cid, art, path)` on day `d`
to depart from the boundary of enclosing ancestor `anc`. -/
def authorizes (verify : BoundaryException → Bool) (ex : BoundaryException)
    (anc : ProvisionWindow) (cid : String) (art : ArticleId)
    (path : StructuralPath) (d : Day) : Bool :=
  let dirOk := match ex.kind with
    | .earlyCommencement => decide (d < anc.begins)
    | .retainedValidity => anc.isEndedAt d
  ex.applicable verify ex.kind anc cid art path &&
  decide (ex.begins ≤ d) &&
  (ex.ending.isNone || decide (d < ex.ending.getD 0)) &&
  dirOk

end BoundaryException

/-- Check whether a list of half-open intervals `[begins, ending)` completely covers
the finite half-open interval `[lo, hi)` without gaps (supports single or chained extensions). -/
def intervalsCoverRange : Nat → Day → Day → List (Day × Option Day) → Bool
  | 0, lo, hi, _ => decide (hi ≤ lo)
  | fuel + 1, lo, hi, ivs =>
    if hi ≤ lo then true
    else
      let covering := ivs.filter (fun iv => decide (iv.1 ≤ lo))
      if covering.any (fun iv => iv.2.isNone) then true
      else
        let nextLo := covering.foldl (fun acc iv => Nat.max acc (iv.2.getD 0)) lo
        if nextLo ≤ lo then false
        else intervalsCoverRange fuel nextLo hi ivs

private theorem foldl_max_exists :
    ∀ (l : List (Day × Option Day)) (init d : Day),
      init ≤ d → d < l.foldl (fun acc iv => Nat.max acc (iv.2.getD 0)) init →
      ∃ iv ∈ l, d < iv.2.getD 0
  | [], init, d, hle, hlt => by
    simp only [List.foldl] at hlt
    exact absurd hlt (Nat.not_lt.mpr hle)
  | x :: xs, init, d, hle, hlt => by
    simp only [List.foldl] at hlt
    by_cases hdx : d < x.2.getD 0
    · exact ⟨x, List.mem_cons_self, hdx⟩
    · have hmax : Nat.max init (x.2.getD 0) ≤ d := Nat.max_le.mpr ⟨hle, Nat.le_of_not_lt hdx⟩
      obtain ⟨iv, hmem, hiv⟩ := foldl_max_exists xs (Nat.max init (x.2.getD 0)) d hmax hlt
      exact ⟨iv, List.mem_cons_of_mem x hmem, hiv⟩

/-- Soundness of greedy interval-union coverage: whenever `intervalsCoverRange` returns `true`,
every calendar day `d ∈ [lo, hi)` is covered by some interval in `ivs`. -/
theorem intervalsCoverRange_sound :
    ∀ (fuel : Nat) (lo hi : Day) (ivs : List (Day × Option Day)),
      intervalsCoverRange fuel lo hi ivs = true →
      ∀ d, lo ≤ d → d < hi →
        ∃ iv ∈ ivs, iv.1 ≤ d ∧ (iv.2.isNone = true ∨ d < iv.2.getD 0)
  | 0, lo, hi, _, h, d, hlo, hhi => by
    simp only [intervalsCoverRange, decide_eq_true_eq] at h
    exact absurd hhi (Nat.not_lt.mpr (Nat.le_trans h hlo))
  | fuel + 1, lo, hi, ivs, h, d, hlo, hhi => by
    unfold intervalsCoverRange at h
    split at h
    · rename_i hge
      exact absurd hhi (Nat.not_lt.mpr (Nat.le_trans hge hlo))
    · dsimp only at h
      split at h
      · rename_i hopen
        obtain ⟨iv, hmem, hnone⟩ := List.any_eq_true.mp hopen
        obtain ⟨hiv_in, hiv_le⟩ := List.mem_filter.mp hmem
        have h1 : iv.1 ≤ lo := of_decide_eq_true hiv_le
        exact ⟨iv, hiv_in, Nat.le_trans h1 hlo, Or.inl hnone⟩
      · split at h
        · cases h
        · let nextLo := (ivs.filter (fun iv => decide (iv.1 ≤ lo))).foldl
            (fun acc iv => Nat.max acc (iv.2.getD 0)) lo
          by_cases hd : d < nextLo
          · obtain ⟨iv, hmem, hiv_lt⟩ := foldl_max_exists _ lo d hlo hd
            obtain ⟨hiv_in, hiv_le⟩ := List.mem_filter.mp hmem
            have h1 : iv.1 ≤ lo := of_decide_eq_true hiv_le
            exact ⟨iv, hiv_in, Nat.le_trans h1 hlo, Or.inr hiv_lt⟩
          · have hge : nextLo ≤ d := Nat.le_of_not_lt hd
            exact intervalsCoverRange_sound fuel nextLo hi ivs h d hge hhi

/-- Exact early-commencement protrusion `[child.begins, min(anc.begins, child.ending))`
when `child` starts before `anc`. Returns `none` when `anc.begins ≤ child.begins`. -/
def earlyProtrusion (anc child : ProvisionWindow) : Option (Day × Day) :=
  if child.begins < anc.begins then
    let hi := match child.ending with
      | some (cStop, _) => Nat.min anc.begins cStop
      | none => anc.begins
    some (child.begins, hi)
  else
    none

/-- Exact retained-validity protrusion `[max(ancStop, child.begins), childStop)` when
both `anc` and `child` have finite end dates and `ancStop < childStop`. -/
def finiteRetainedProtrusion (anc child : ProvisionWindow) : Option (Day × Day) :=
  match anc.ending, child.ending with
  | some (ancStop, _), some (childStop, _) =>
    if ancStop < childStop then
      some (Nat.max ancStop child.begins, childStop)
    else
      none
  | _, _ => none

/-- Provenance of a determined validity status: either directly recorded on the exact
structural position, or explicitly inherited from an enclosing ancestor scope. -/
inductive ValidityBasis where
  | direct (window : ProvisionWindow)
  | inherited (window : ProvisionWindow)
  deriving DecidableEq, Repr

namespace ValidityBasis

def window : ValidityBasis → ProvisionWindow
  | .direct w => w
  | .inherited w => w

def isDirect : ValidityBasis → Bool
  | .direct _ => true
  | .inherited _ => false

end ValidityBasis

/-- Reason why text validity cannot be determined for a query. -/
inductive UnknownReason where
  | unverifiedDigest
  | nonexistentPosition
  | missingValidityData
  deriving DecidableEq, Repr, Inhabited

/-- Result of querying text validity at an arbitrary-depth position on a calendar day. -/
inductive ValidityAnswer where
  | unknown (reason : UnknownReason)
  | determined (status : ValidityStatus) (basis : ValidityBasis)
  | conflict
  deriving DecidableEq, Repr

def hasScopeConflict : List ProvisionWindow → Bool
  | [] => false
  | w :: ws => ws.any (fun u => u.scope == w.scope) || hasScopeConflict ws

def maxSpecificity : List ProvisionWindow → Nat
  | [] => 0
  | w :: ws => Nat.max w.scope.specificity (maxSpecificity ws)

private theorem specificity_le_maxSpecificity : ∀ {rows : List ProvisionWindow} {w : ProvisionWindow},
    w ∈ rows → w.scope.specificity ≤ maxSpecificity rows
  | [], _, h => nomatch h
  | _ :: us, w, h => by
    simp only [List.mem_cons] at h
    unfold maxSpecificity
    rcases h with rfl | hmem
    · exact Nat.le_max_left _ _
    · exact Nat.le_trans (specificity_le_maxSpecificity hmem) (Nat.le_max_right _ _)

def basisFor (w : ProvisionWindow) (corpusId : String) (article : ArticleId)
    (path : StructuralPath) : ValidityBasis :=
  if w.scope.isExact corpusId article path then .direct w else .inherited w

/-- Effective end date of `child` when checking early protrusion against `anc` inside
a matched ancestor chain `matched`: if `child` has its own finite end, use it; if `child`
is open-ended, cap it by the earliest end date of any intermediate ancestor between `anc`
and `child` that has no verified `retainedValidity` exception. -/
def effectiveEndFor (verify : BoundaryException → Bool)
    (exceptions : List BoundaryException) (matched : List ProvisionWindow)
    (cid : String) (art : ArticleId) (path : StructuralPath)
    (anc child : ProvisionWindow) : Option Day :=
  match child.ending with
  | some (cStop, _) => some cStop
  | none =>
    let mids := matched.filter (fun m =>
      decide (anc.scope.specificity < m.scope.specificity) &&
      decide (m.scope.specificity < child.scope.specificity) &&
      m.ending.isSome &&
      !(exceptions.any (fun ex => ex.applicable verify .retainedValidity m cid art path)))
    mids.foldl (fun acc m =>
      match m.ending with
      | some (mStop, _) =>
        match acc with
        | none => some mStop
        | some cur => some (Nat.min cur mStop)
      | none => acc) none

/-- Check whether `child` protrudes outside its strictly enclosing ancestor `anc`'s
validity interval without certified `BoundaryException`(s) covering the exact
set-difference protrusion(s) and scoping over `child.scope`:
- Early span: `[child.begins, min(anc.begins, effectiveEnd))`;
- Finite retained span: `[max(anc.ending, child.begins), child.ending)`;
- Open-ended child starting at or after `anc.ending`: requires at least one certified
  retained exception covering `child.begins`. -/
def pairBoundaryConflictWith (verify : BoundaryException → Bool)
    (exceptions : List BoundaryException) (matched : List ProvisionWindow)
    (cid : String) (art : ArticleId) (path : StructuralPath)
    (anc child : ProvisionWindow) : Bool :=
  if decide (anc.scope.specificity < child.scope.specificity) then
    let childScoped (kind : BoundaryExceptionKind) (ex : BoundaryException) : Bool :=
      ex.applicable verify kind anc cid art path &&
      decide (ex.targetScope.specificity ≤ child.scope.specificity)
    let earlyViol :=
      if child.begins < anc.begins then
        let hi := match effectiveEndFor verify exceptions matched cid art path anc child with
          | some effStop => Nat.min anc.begins effStop
          | none => anc.begins
        let ivs := (exceptions.filter (childScoped .earlyCommencement)).map
            (fun ex => (ex.begins, ex.ending))
        !(intervalsCoverRange (ivs.length + 1) child.begins hi ivs)
      else
        false
    let lateViol :=
      match finiteRetainedProtrusion anc child with
      | some (lo, hi) =>
        let ivs := (exceptions.filter (childScoped .retainedValidity)).map
            (fun ex => (ex.begins, ex.ending))
        !(intervalsCoverRange (ivs.length + 1) lo hi ivs)
      | none =>
        match anc.ending, child.ending with
        | some (ancStop, _), none =>
          decide (ancStop ≤ child.begins) &&
          !(exceptions.any (fun ex =>
            childScoped .retainedValidity ex &&
            decide (ex.begins ≤ child.begins) &&
            (ex.ending.isNone || decide (child.begins < ex.ending.getD 0))))
        | _, _ => false
    earlyViol || lateViol
  else
    false

/-- Two-window specialization of `pairBoundaryConflictWith` (no intermediate ancestors). -/
def pairBoundaryConflict (verify : BoundaryException → Bool)
    (exceptions : List BoundaryException) (cid : String) (art : ArticleId)
    (path : StructuralPath) (anc child : ProvisionWindow) : Bool :=
  pairBoundaryConflictWith verify exceptions [anc, child] cid art path anc child

def hasBoundaryConflict (verify : BoundaryException → Bool)
    (exceptions : List BoundaryException) (cid : String) (art : ArticleId)
    (path : StructuralPath) (matched : List ProvisionWindow) : Bool :=
  matched.any (fun anc =>
    matched.any (fun child => pairBoundaryConflictWith verify exceptions matched cid art path anc child))

/-- Internal resolver on an already-filtered list of matching windows, enforcing
parent-child interval containment unless backed by a verified `BoundaryException`. -/
private def resolveMatchedWith (verify : BoundaryException → Bool)
    (exceptions : List BoundaryException) (matched : List ProvisionWindow)
    (corpusId : String) (article : ArticleId) (path : StructuralPath) (d : Day) : ValidityAnswer :=
  if matched.isEmpty then
    .unknown .missingValidityData
  else if !(matched.all ProvisionWindow.validInterval) then
    .conflict
  else if hasScopeConflict matched then
    .conflict
  else if hasBoundaryConflict verify exceptions corpusId article path matched then
    .conflict
  else
    let top := matched.filter (fun w => w.scope.specificity == maxSpecificity matched)
    match top with
    | [w] =>
      let st := w.statusAt d
      if st == .inForce then
        let unexcusedEnded := matched.filter (fun u =>
          decide (u.scope.specificity < w.scope.specificity) &&
          u.isEndedAt d &&
          !(exceptions.any (fun ex => ex.authorizes verify u corpusId article path d)))
        let unexcusedNotStarted := matched.filter (fun u =>
          decide (u.scope.specificity < w.scope.specificity) &&
          decide (d < u.begins) &&
          !(exceptions.any (fun ex => ex.authorizes verify u corpusId article path d)))
        if !unexcusedEnded.isEmpty then
          if w.ending.isNone then
            match unexcusedEnded.filter (fun u => u.scope.specificity == maxSpecificity unexcusedEnded) with
            | [a] => .determined (a.statusAt d) (.inherited a)
            | _ => .conflict
          else
            .conflict
        else if !unexcusedNotStarted.isEmpty then
          .conflict
        else
          .determined st (basisFor w corpusId article path)
      else
        .determined st (basisFor w corpusId article path)
    | _ => .conflict

/-- Resolve text validity for `(corpusId, article, path)` on `d` with an explicit,
independently verified boundary-exception layer (`verify`, `exceptions`). -/
def resolveProvisionWith (verify : BoundaryException → Bool)
    (exceptions : List BoundaryException) (rows : List ProvisionWindow)
    (corpusId : String) (article : ArticleId) (path : StructuralPath) (d : Day) : ValidityAnswer :=
  resolveMatchedWith verify exceptions
    (rows.filter (fun w => w.scope.covers corpusId article path))
    corpusId article path d

/-- Default text-validity resolution with no boundary exceptions: child validity intervals
are strictly contained within their enclosing ancestors' intervals. -/
def resolveProvision (rows : List ProvisionWindow) (corpusId : String)
    (article : ArticleId) (path : StructuralPath) (d : Day) : ValidityAnswer :=
  resolveProvisionWith (fun _ => false) [] rows corpusId article path d

private theorem basisFor_window (w : ProvisionWindow) (cid : String) (art : ArticleId)
    (path : StructuralPath) : (basisFor w cid art path).window = w := by
  unfold basisFor
  split <;> rfl

private theorem basisFor_isDirect (w : ProvisionWindow) (cid : String) (art : ArticleId)
    (path : StructuralPath) :
    (basisFor w cid art path).isDirect = w.scope.isExact cid art path := by
  unfold basisFor
  cases h : w.scope.isExact cid art path <;> simp [ValidityBasis.isDirect]

private theorem resolveMatchedWith_determined_sound
    {verify : BoundaryException → Bool} {exceptions : List BoundaryException}
    {matched : List ProvisionWindow} {cid : String} {art : ArticleId}
    {path : StructuralPath} {d : Day} {st : ValidityStatus} {basis : ValidityBasis}
    (hall : ∀ w ∈ matched, w.scope.covers cid art path = true)
    (h : resolveMatchedWith verify exceptions matched cid art path d = .determined st basis) :
    basis.window ∈ matched ∧
    basis.window.statusAt d = st ∧
    basis.isDirect = basis.window.scope.isExact cid art path := by
  unfold resolveMatchedWith at h
  dsimp only at h
  split at h
  · cases h
  · split at h
    · cases h
    · split at h
      · cases h
      · split at h
        · cases h
        · split at h
          · rename_i w htop
            have hw_mem_top : w ∈ matched.filter (fun u => u.scope.specificity == maxSpecificity matched) := by
              rw [htop]; simp
            have hw_matched : w ∈ matched := (List.mem_filter.mp hw_mem_top).1
            split at h
            · split at h
              · split at h
                · split at h
                  · rename_i a ha_eq
                    cases h
                    let unexcusedEnded := matched.filter (fun u =>
                      decide (u.scope.specificity < w.scope.specificity) &&
                      u.isEndedAt d &&
                      !(exceptions.any (fun ex => ex.authorizes verify u cid art path d)))
                    have ha_mem_top : a ∈ unexcusedEnded.filter
                        (fun u => u.scope.specificity == maxSpecificity unexcusedEnded) := by
                      rw [ha_eq]; simp
                    have ha_ended : a ∈ unexcusedEnded := (List.mem_filter.mp ha_mem_top).1
                    have ha_pair := List.mem_filter.mp ha_ended
                    have ha_lt : a.scope.specificity < w.scope.specificity := by
                      have h1 := (Bool.and_eq_true_iff.mp ha_pair.2).1
                      have h2 := (Bool.and_eq_true_iff.mp h1).1
                      exact of_decide_eq_true h2
                    have hw_le : w.scope.specificity ≤ path.length + 1 :=
                      ValidityScope.covers_specificity_le (hall w hw_matched)
                    have ha_not_exact : a.scope.isExact cid art path = false := by
                      cases hex : a.scope.isExact cid art path
                      · rfl
                      · have heq := ValidityScope.isExact_specificity hex
                        omega
                    exact ⟨ha_pair.1, rfl,
                      by simp [ValidityBasis.isDirect, ValidityBasis.window, ha_not_exact]⟩
                  · cases h
                · cases h
              · split at h
                · cases h
                · cases h
                  exact ⟨by simpa [basisFor_window] using hw_matched,
                    by simp [basisFor_window],
                    by simp [basisFor_isDirect, basisFor_window]⟩
            · cases h
              exact ⟨by simpa [basisFor_window] using hw_matched,
                by simp [basisFor_window],
                by simp [basisFor_isDirect, basisFor_window]⟩
          · cases h

theorem resolveProvisionWith_determined_sound
    {verify : BoundaryException → Bool} {exceptions : List BoundaryException}
    {rows : List ProvisionWindow} {cid : String} {art : ArticleId}
    {path : StructuralPath} {d : Day} {st : ValidityStatus} {basis : ValidityBasis}
    (h : resolveProvisionWith verify exceptions rows cid art path d = .determined st basis) :
    basis.window ∈ rows ∧
    basis.window.scope.covers cid art path = true ∧
    basis.window.statusAt d = st ∧
    basis.isDirect = basis.window.scope.isExact cid art path := by
  unfold resolveProvisionWith at h
  have hall : ∀ w ∈ rows.filter (fun u => u.scope.covers cid art path),
      w.scope.covers cid art path = true := fun w hw => (List.mem_filter.mp hw).2
  obtain ⟨hmem, hst, hdir⟩ := resolveMatchedWith_determined_sound hall h
  obtain ⟨hrow, hcov⟩ := List.mem_filter.mp hmem
  exact ⟨hrow, hcov, hst, hdir⟩

theorem resolveProvision_determined_sound
    {rows : List ProvisionWindow} {cid : String} {art : ArticleId}
    {path : StructuralPath} {d : Day} {st : ValidityStatus} {basis : ValidityBasis}
    (h : resolveProvision rows cid art path d = .determined st basis) :
    basis.window ∈ rows ∧
    basis.window.scope.covers cid art path = true ∧
    basis.window.statusAt d = st ∧
    basis.isDirect = basis.window.scope.isExact cid art path :=
  resolveProvisionWith_determined_sound h

private theorem resolveMatchedWith_inForce_ancestors_authorized
    {verify : BoundaryException → Bool} {exceptions : List BoundaryException}
    {matched : List ProvisionWindow} {cid : String} {art : ArticleId}
    {path : StructuralPath} {d : Day} {basis : ValidityBasis}
    (h : resolveMatchedWith verify exceptions matched cid art path d = .determined .inForce basis) :
    ∀ anc ∈ matched, anc.statusAt d ≠ .inForce →
      ∃ ex ∈ exceptions, ex.authorizes verify anc cid art path d = true := by
  unfold resolveMatchedWith at h
  dsimp only at h
  split at h
  · cases h
  · split at h
    · cases h
    · split at h
      · cases h
      · split at h
        · cases h
        · split at h
          · rename_i w htop
            have hw_mem_top : w ∈ matched.filter (fun u => u.scope.specificity == maxSpecificity matched) := by
              rw [htop]; simp
            have hw_spec : w.scope.specificity = maxSpecificity matched :=
              beq_iff_eq.mp (List.mem_filter.mp hw_mem_top).2
            split at h
            · rename_i hw_inForce_beq
              have hw_inForce : w.statusAt d = .inForce := beq_iff_eq.mp hw_inForce_beq
              split at h
              · split at h
                · split at h
                  · rename_i a ha_eq
                    injection h with hst_eq _
                    let unexcusedEnded := matched.filter (fun u =>
                      decide (u.scope.specificity < w.scope.specificity) &&
                      u.isEndedAt d &&
                      !(exceptions.any (fun ex => ex.authorizes verify u cid art path d)))
                    have ha_mem_top : a ∈ unexcusedEnded.filter
                        (fun u => u.scope.specificity == maxSpecificity unexcusedEnded) := by
                      rw [ha_eq]; simp
                    have ha_ended : a ∈ unexcusedEnded := (List.mem_filter.mp ha_mem_top).1
                    have ha_isEnded : a.isEndedAt d = true := by
                      have h1 := (Bool.and_eq_true_iff.mp (List.mem_filter.mp ha_ended).2).1
                      exact (Bool.and_eq_true_iff.mp h1).2
                    -- Contradiction: an ended window cannot have statusAt d = inForce.
                    exfalso
                    unfold ProvisionWindow.isEndedAt at ha_isEnded
                    cases he : a.ending with
                    | none => simp [he] at ha_isEnded
                    | some pair =>
                      rcases pair with ⟨stop, reason⟩
                      simp [he] at ha_isEnded
                      have hst := ProvisionWindow.statusAt_ended a d stop reason ha_isEnded.1 he ha_isEnded.2
                      rw [hst_eq] at hst
                      cases reason <;> simp [ValidityStatus.ofEndReason] at hst
                  · cases h
                · cases h
              · rename_i he_not_nonempty
                split at h
                · cases h
                · rename_i hns_not_nonempty
                  have hns_empty : (matched.filter (fun u =>
                      decide (u.scope.specificity < w.scope.specificity) &&
                      decide (d < u.begins) &&
                      !(exceptions.any (fun ex => ex.authorizes verify u cid art path d)))).isEmpty = true := by
                    cases hc : (matched.filter (fun u =>
                        decide (u.scope.specificity < w.scope.specificity) &&
                        decide (d < u.begins) &&
                        !(exceptions.any (fun ex => ex.authorizes verify u cid art path d)))).isEmpty
                    · exact absurd (by simp [hc]) hns_not_nonempty
                    · rfl
                  have he_empty : (matched.filter (fun u =>
                      decide (u.scope.specificity < w.scope.specificity) &&
                      u.isEndedAt d &&
                      !(exceptions.any (fun ex => ex.authorizes verify u cid art path d)))).isEmpty = true := by
                    cases hc : (matched.filter (fun u =>
                        decide (u.scope.specificity < w.scope.specificity) &&
                        u.isEndedAt d &&
                        !(exceptions.any (fun ex => ex.authorizes verify u cid art path d)))).isEmpty
                    · exact absurd (by simp [hc]) he_not_nonempty
                    · rfl
                  have hns_nil := List.isEmpty_iff.mp hns_empty
                  have he_nil := List.isEmpty_iff.mp he_empty
                  intro anc hanc_mem hanc_ne
                  have hanc_le : anc.scope.specificity ≤ w.scope.specificity := by
                    rw [hw_spec]
                    exact specificity_le_maxSpecificity hanc_mem
                  have hanc_lt : anc.scope.specificity < w.scope.specificity := by
                    rcases Nat.lt_or_eq_of_le hanc_le with hlt | heq
                    · exact hlt
                    · exfalso
                      have hanc_top : anc ∈ matched.filter (fun u => u.scope.specificity == maxSpecificity matched) := by
                        apply List.mem_filter.mpr
                        exact ⟨hanc_mem, beq_iff_eq.mpr (heq.trans hw_spec)⟩
                      rw [htop] at hanc_top
                      simp only [List.mem_singleton] at hanc_top
                      subst hanc_top
                      exact hanc_ne hw_inForce
                  rcases ProvisionWindow.not_inForce_cases hanc_ne with hlt | hended
                  · cases hany : exceptions.any (fun ex => ex.authorizes verify anc cid art path d) with
                    | true => exact List.any_eq_true.mp hany
                    | false =>
                      exfalso
                      have hmem_ns : anc ∈ matched.filter (fun u =>
                          decide (u.scope.specificity < w.scope.specificity) &&
                          decide (d < u.begins) &&
                          !(exceptions.any (fun ex => ex.authorizes verify u cid art path d))) := by
                        apply List.mem_filter.mpr
                        exact ⟨hanc_mem, by simp [hanc_lt, hlt, hany]⟩
                      rw [hns_nil] at hmem_ns
                      cases hmem_ns
                  · cases hany : exceptions.any (fun ex => ex.authorizes verify anc cid art path d) with
                    | true => exact List.any_eq_true.mp hany
                    | false =>
                      exfalso
                      have hmem_e : anc ∈ matched.filter (fun u =>
                          decide (u.scope.specificity < w.scope.specificity) &&
                          u.isEndedAt d &&
                          !(exceptions.any (fun ex => ex.authorizes verify u cid art path d))) := by
                        apply List.mem_filter.mpr
                        exact ⟨hanc_mem, by simp [hanc_lt, hended, hany]⟩
                      rw [he_nil] at hmem_e
                      cases hmem_e
            · rename_i hw_not_inForce
              injection h with hst_eq _
              exact absurd hst_eq (by simpa using hw_not_inForce)
          · cases h

/-- Substantive cross-window invariant: whenever resolution returns a determined `inForce`,
every covering ancestor window in `rows` that is not itself `inForce` on day `d`
(whether not yet in force or already ended) MUST have a verified `BoundaryException`
in `exceptions` authorizing this exact position and day. -/
theorem resolveProvisionWith_inForce_ancestors_authorized
    {verify : BoundaryException → Bool} {exceptions : List BoundaryException}
    {rows : List ProvisionWindow} {cid : String} {art : ArticleId}
    {path : StructuralPath} {d : Day} {basis : ValidityBasis}
    (h : resolveProvisionWith verify exceptions rows cid art path d = .determined .inForce basis) :
    ∀ anc ∈ rows, anc.scope.covers cid art path = true →
      anc.statusAt d ≠ .inForce →
      ∃ ex ∈ exceptions, ex.authorizes verify anc cid art path d = true := by
  unfold resolveProvisionWith at h
  intro anc hrow hcov hne
  exact resolveMatchedWith_inForce_ancestors_authorized h anc (List.mem_filter.mpr ⟨hrow, hcov⟩) hne

/-- Default cross-window containment invariant: without verified boundary exceptions,
a provision can be determined `inForce` on day `d` ONLY if every covering ancestor
window in `rows` is also `inForce` on day `d`. -/
theorem resolveProvision_inForce_all_ancestors_inForce
    {rows : List ProvisionWindow} {cid : String} {art : ArticleId}
    {path : StructuralPath} {d : Day} {basis : ValidityBasis}
    (h : resolveProvision rows cid art path d = .determined .inForce basis) :
    ∀ anc ∈ rows, anc.scope.covers cid art path = true → anc.statusAt d = .inForce := by
  intro anc hrow hcov
  by_cases hst : anc.statusAt d = .inForce
  · exact hst
  · exfalso
    obtain ⟨ex, hmem, _⟩ :=
      resolveProvisionWith_inForce_ancestors_authorized h anc hrow hcov hst
    cases hmem

private theorem resolveMatchedWith_unknown_iff_nil
    {verify : BoundaryException → Bool} {exceptions : List BoundaryException}
    {matched : List ProvisionWindow} {cid : String} {art : ArticleId}
    {path : StructuralPath} {d : Day} :
    resolveMatchedWith verify exceptions matched cid art path d = .unknown .missingValidityData ↔
      matched = [] := by
  unfold resolveMatchedWith
  cases matched with
  | nil => simp
  | cons w ws =>
    constructor
    · intro h
      have hne : (w :: ws).isEmpty = false := rfl
      rw [hne] at h
      simp only [Bool.false_eq_true, ↓reduceIte] at h
      split at h
      · cases h
      · split at h
        · cases h
        · split at h
          · cases h
          · split at h
            · split at h
              · split at h
                · split at h
                  · split at h <;> cases h
                  · cases h
                · split at h <;> cases h
              · cases h
            · cases h
    · intro h; cases h

theorem resolveProvision_unknown_iff_no_match
    {rows : List ProvisionWindow} {cid : String} {art : ArticleId}
    {path : StructuralPath} {d : Day} :
    resolveProvision rows cid art path d = .unknown .missingValidityData ↔
      ∀ w ∈ rows, w.scope.covers cid art path = false := by
  unfold resolveProvision resolveProvisionWith
  rw [resolveMatchedWith_unknown_iff_nil, List.filter_eq_nil_iff]
  constructor
  · intro h w hw
    cases hm : w.scope.covers cid art path
    · rfl
    · exact absurd hm (h w hw)
  · intro h w hw
    simp [h w hw]

private theorem effectiveEndFor_pair (verify : BoundaryException → Bool)
    (exceptions : List BoundaryException) (cid : String) (art : ArticleId)
    (path : StructuralPath) (anc child : ProvisionWindow) :
    effectiveEndFor verify exceptions [anc, child] cid art path anc child =
      child.ending.map Prod.fst := by
  unfold effectiveEndFor
  cases hc : child.ending with
  | some pair => rfl
  | none => simp

theorem resolveProvision_sibling_isolation
    (cid : String) (begins : Day) (ending : Option (Day × EndReason))
    (override : ProvisionWindow) (art : ArticleId) (path : StructuralPath) (d : Day)
    (hvalid : (ProvisionWindow.mk (.corpus cid) begins ending).validInterval = true)
    (hno : override.scope.covers cid art path = false) :
    let cw : ProvisionWindow := ⟨.corpus cid, begins, ending⟩
    resolveProvision [cw, override] cid art path d = .determined (cw.statusAt d) (.inherited cw) := by
  intro cw
  have hcm : cw.scope.covers cid art path = true := by simp [cw, ValidityScope.covers]
  have hce : cw.scope.isExact cid art path = false := by simp [cw, ValidityScope.isExact]
  unfold resolveProvision resolveProvisionWith resolveMatchedWith
  simp [hcm, hno, hvalid, hasScopeConflict, hasBoundaryConflict, pairBoundaryConflictWith,
    maxSpecificity, basisFor, hce, cw]

/-- A direct provision window within its corpus bounds overrides the corpus window
(e.g., partial delayed commencement or earlier partial repeal/expiry) whenever it is
not claiming `inForce` after the corpus has ended. -/
theorem resolveProvision_direct_overrides_corpus
    (cid : String) (cBegins : Day) (cEnding : Option (Day × EndReason))
    (art : ArticleId) (path : StructuralPath)
    (oBegins : Day) (oEnding : Option (Day × EndReason)) (d : Day)
    (hcValid : (ProvisionWindow.mk (.corpus cid) cBegins cEnding).validInterval = true)
    (hoValid : (ProvisionWindow.mk (.provision cid art path) oBegins oEnding).validInterval = true)
    (hStart : cBegins ≤ oBegins)
    (hEnd : ∀ cStop cReason, cEnding = some (cStop, cReason) →
      oBegins < cStop ∧ ∀ oStop oReason, oEnding = some (oStop, oReason) → oStop ≤ cStop)
    (hNotPastEnd : (ProvisionWindow.mk (.provision cid art path) oBegins oEnding).statusAt d ≠ .inForce ∨
      (ProvisionWindow.mk (.corpus cid) cBegins cEnding).isEndedAt d = false) :
    let cw : ProvisionWindow := ⟨.corpus cid, cBegins, cEnding⟩
    let ow : ProvisionWindow := ⟨.provision cid art path, oBegins, oEnding⟩
    resolveProvision [cw, ow] cid art path d = .determined (ow.statusAt d) (.direct ow) := by
  intro cw ow
  have hcm : cw.scope.covers cid art path = true := by simp [cw, ValidityScope.covers]
  have hom : ow.scope.covers cid art path = true := by
    simp [ow, ValidityScope.covers, pathPrefix_refl]
  have hoe : (ValidityScope.provision cid art path).isExact cid art path = true := by
    simp [ValidityScope.isExact]
  have hmax : maxSpecificity [cw, ow] = path.length + 1 := by
    simp [maxSpecificity, ValidityScope.specificity, cw, ow]
  have hnotEarly : ¬ oBegins < cBegins := Nat.not_lt.mpr hStart
  have hnoPair : pairBoundaryConflictWith (fun _ => false) [] [cw, ow] cid art path cw ow = false := by
    unfold pairBoundaryConflictWith
    simp only [ValidityScope.specificity, Nat.zero_lt_succ, decide_true, ↓reduceIte,
      hnotEarly, Bool.false_or, cw, ow]
    cases hc : cEnding with
    | none => simp [finiteRetainedProtrusion]
    | some cpair =>
      rcases cpair with ⟨cStop, cReason⟩
      obtain ⟨hLt, hLe⟩ := hEnd cStop cReason hc
      cases ho : oEnding with
      | none =>
        have hnot : ¬ cStop ≤ oBegins := Nat.not_le.mpr hLt
        simp [finiteRetainedProtrusion, hnot]
      | some opair =>
        rcases opair with ⟨oStop, oReason⟩
        have hnot : ¬ cStop < oStop := Nat.not_lt.mpr (hLe oStop oReason ho)
        simp [finiteRetainedProtrusion, hnot]
  have hnoPairSelfC : pairBoundaryConflictWith (fun _ => false) [] [cw, ow] cid art path cw cw = false := by
    simp [pairBoundaryConflictWith]
  have hnoPairSelfO : pairBoundaryConflictWith (fun _ => false) [] [cw, ow] cid art path ow ow = false := by
    simp [pairBoundaryConflictWith]
  have hnoPairRev : pairBoundaryConflictWith (fun _ => false) [] [cw, ow] cid art path ow cw = false := by
    simp [pairBoundaryConflictWith, ValidityScope.specificity, cw, ow]
  have hnoBound : hasBoundaryConflict (fun _ => false) [] cid art path [cw, ow] = false := by
    simp only [hasBoundaryConflict, List.any_cons, List.any_nil,
      hnoPairSelfC, hnoPair, hnoPairRev, hnoPairSelfO, Bool.or_false]
  unfold resolveProvision resolveProvisionWith resolveMatchedWith
  simp only [List.filter, hcm, hom, List.isEmpty, Bool.false_eq_true, ↓reduceIte,
    List.all_cons, List.all_nil, hcValid, hoValid, Bool.and_true, Bool.not_true,
    hasScopeConflict, List.any, Bool.or_self, hnoBound,
    hmax, ValidityScope.specificity, cw, ow]
  have h0ne : (0 == path.length + 1) = false := by simp
  simp only [h0ne, beq_self_eq_true, basisFor, hoe, ↓reduceIte]
  rcases hNotPastEnd with hst | hnotended
  · have hbeq : (ow.statusAt d == ValidityStatus.inForce) = false := beq_false_of_ne hst
    simp [ow, hbeq]
  · cases hst : (ow.statusAt d == ValidityStatus.inForce) with
    | false => simp
    | true =>
      have hoInForce : ow.statusAt d = .inForce := beq_iff_eq.mp hst
      have hdGeO : oBegins ≤ d := (ProvisionWindow.statusAt_inForce_iff ow d).mp hoInForce |>.1
      have hnotLtC : ¬ d < cBegins := Nat.not_lt.mpr (Nat.le_trans hStart hdGeO)
      simp [hnotLtC, hnotended]

/-- Unverified child window ending strictly later than its terminated corpus window is
rejected as `conflict` on every calendar day (never returning `inForce`). -/
theorem resolveProvision_conflict_of_late_child_end
    (cid : String) (cBegins cStop : Day) (cReason : EndReason)
    (art : ArticleId) (path : StructuralPath)
    (oBegins oStop : Day) (oReason : EndReason) (d : Day)
    (hLate : cStop < oStop) :
    let cw : ProvisionWindow := ⟨.corpus cid, cBegins, some (cStop, cReason)⟩
    let ow : ProvisionWindow := ⟨.provision cid art path, oBegins, some (oStop, oReason)⟩
    resolveProvision [cw, ow] cid art path d = .conflict := by
  intro cw ow
  have hcm : cw.scope.covers cid art path = true := by simp [cw, ValidityScope.covers]
  have hom : ow.scope.covers cid art path = true := by
    simp [ow, ValidityScope.covers, pathPrefix_refl]
  unfold resolveProvision resolveProvisionWith resolveMatchedWith
  simp only [List.filter, hcm, hom, List.isEmpty, Bool.false_eq_true, ↓reduceIte]
  cases hv : ([cw, ow].all ProvisionWindow.validInterval) with
  | false => simp
  | true =>
    simp only [List.all_cons, List.all_nil, Bool.and_true, Bool.and_eq_true] at hv
    have hoLt : oBegins < oStop := by
      simpa [ProvisionWindow.validInterval, ow] using hv.2
    have hMaxLt : Nat.max cStop oBegins < oStop := Nat.max_lt.mpr ⟨hLate, hoLt⟩
    have hnotLe : ¬ oStop ≤ Nat.max cStop oBegins := Nat.not_le.mpr hMaxLt
    have hpair : pairBoundaryConflictWith (fun _ => false) [] [cw, ow] cid art path cw ow = true := by
      unfold pairBoundaryConflictWith
      simp [ValidityScope.specificity, finiteRetainedProtrusion, hLate,
        intervalsCoverRange, hnotLe, cw, ow]
    have hbound : hasBoundaryConflict (fun _ => false) [] cid art path [cw, ow] = true := by
      unfold hasBoundaryConflict
      simp [hpair]
    simp only [Bool.not_true, Bool.false_eq_true, ↓reduceIte, hbound]
    split
    · rfl
    · simp

/-- Unverified child window commencing strictly earlier than its corpus window is
rejected as `conflict` on every calendar day (never returning `inForce`). -/
theorem resolveProvision_conflict_of_early_child_start
    (cid : String) (cBegins : Day) (cEnding : Option (Day × EndReason))
    (art : ArticleId) (path : StructuralPath)
    (oBegins : Day) (oEnding : Option (Day × EndReason)) (d : Day)
    (hEarly : oBegins < cBegins) :
    let cw : ProvisionWindow := ⟨.corpus cid, cBegins, cEnding⟩
    let ow : ProvisionWindow := ⟨.provision cid art path, oBegins, oEnding⟩
    resolveProvision [cw, ow] cid art path d = .conflict := by
  intro cw ow
  have hcm : cw.scope.covers cid art path = true := by simp [cw, ValidityScope.covers]
  have hom : ow.scope.covers cid art path = true := by
    simp [ow, ValidityScope.covers, pathPrefix_refl]
  unfold resolveProvision resolveProvisionWith resolveMatchedWith
  simp only [List.filter, hcm, hom, List.isEmpty, Bool.false_eq_true, ↓reduceIte]
  cases hv : ([cw, ow].all ProvisionWindow.validInterval) with
  | false => simp
  | true =>
    simp only [List.all_cons, List.all_nil, Bool.and_true, Bool.and_eq_true] at hv
    have heff : effectiveEndFor (fun _ => false) [] [cw, ow] cid art path cw ow =
        ow.ending.map Prod.fst := effectiveEndFor_pair _ _ _ _ _ cw ow
    have hpair : pairBoundaryConflictWith (fun _ => false) [] [cw, ow] cid art path cw ow = true := by
      unfold pairBoundaryConflictWith
      rw [heff]
      cases ho : oEnding with
      | none =>
        have hnotLe : ¬ cBegins ≤ oBegins := Nat.not_le.mpr hEarly
        simp [ValidityScope.specificity, hEarly, ho, intervalsCoverRange, hnotLe, cw, ow]
      | some opair =>
        rcases opair with ⟨oStop, oReason⟩
        have hoLt : oBegins < oStop := by
          simpa [ProvisionWindow.validInterval, ow, ho] using hv.2
        have hMinGt : oBegins < Nat.min cBegins oStop := Nat.lt_min.mpr ⟨hEarly, hoLt⟩
        have hnotLe : ¬ Nat.min cBegins oStop ≤ oBegins := Nat.not_le.mpr hMinGt
        simp [ValidityScope.specificity, hEarly, ho, intervalsCoverRange, hnotLe, cw, ow]
    have hbound : hasBoundaryConflict (fun _ => false) [] cid art path [cw, ow] = true := by
      unfold hasBoundaryConflict
      simp [hpair]
    simp only [Bool.not_true, Bool.false_eq_true, ↓reduceIte, hbound]
    split
    · rfl
    · simp

theorem resolveProvision_inherits_corpus_end
    (cid : String) (cBegins : Day) (cStop : Day) (cReason : EndReason)
    (art : ArticleId) (path : StructuralPath) (oBegins : Day) (d : Day)
    (hOrder : cBegins ≤ oBegins) (hBeforeStop : oBegins < cStop)
    (hcStop : cStop ≤ d) :
    let cw : ProvisionWindow := ⟨.corpus cid, cBegins, some (cStop, cReason)⟩
    let ow : ProvisionWindow := ⟨.provision cid art path, oBegins, none⟩
    resolveProvision [cw, ow] cid art path d =
      .determined (ValidityStatus.ofEndReason cReason) (.inherited cw) := by
  intro cw ow
  have hcLtStop : cBegins < cStop := Nat.lt_of_le_of_lt hOrder hBeforeStop
  have hcStart : cBegins ≤ d := Nat.le_trans (Nat.le_of_lt hcLtStop) hcStop
  have hoStart : oBegins ≤ d := Nat.le_trans (Nat.le_of_lt hBeforeStop) hcStop
  have hcm : cw.scope.covers cid art path = true := by simp [cw, ValidityScope.covers]
  have hom : ow.scope.covers cid art path = true := by
    simp [ow, ValidityScope.covers, pathPrefix_refl]
  have host : ow.statusAt d = .inForce := by
    have hnot : ¬ d < oBegins := Nat.not_lt.mpr hoStart
    simp [ow, ProvisionWindow.statusAt, hnot]
  have hcend : cw.isEndedAt d = true := by
    simp [cw, ProvisionWindow.isEndedAt, hcStart, hcStop]
  have hcst : cw.statusAt d = ValidityStatus.ofEndReason cReason :=
    ProvisionWindow.statusAt_ended cw d cStop cReason hcStart rfl hcStop
  have hnoEarly : ¬ oBegins < cBegins := Nat.not_lt.mpr hOrder
  have hnoLate : ¬ cStop ≤ oBegins := Nat.not_le.mpr hBeforeStop
  unfold resolveProvision resolveProvisionWith resolveMatchedWith
  simp [List.filter, hcm, hom, ProvisionWindow.validInterval, hcLtStop,
    hasScopeConflict, hasBoundaryConflict, pairBoundaryConflictWith,
    finiteRetainedProtrusion, hnoEarly, hnoLate, maxSpecificity,
    ValidityScope.specificity, cw, ow, host, hcend, hcst]

/-- Completeness for verified boundary exceptions: whenever a valid child window `child`
strictly narrower than a valid ancestor `anc` has no boundary conflict (`pairBoundaryConflict = false`)
and is `inForce` on day `d` (with open-ended retention authorized if `child.ending = none` and
`anc` has already ended), `resolveProvisionWith` returns `.determined .inForce`.
In particular, for finite child intervals (including disjoint early-commencement or
post-termination intervals), covering the exact set-difference protrusions `earlyProtrusion`
and `finiteRetainedProtrusion` is sufficient for every `inForce` day of `child`. -/
theorem resolveProvisionWith_authorized_child_inForce
    {verify : BoundaryException → Bool} {exceptions : List BoundaryException}
    {anc child : ProvisionWindow} {cid : String} {art : ArticleId}
    {path : StructuralPath} {d : Day}
    (hAncCov : anc.scope.covers cid art path = true)
    (hChildCov : child.scope.covers cid art path = true)
    (hSpec : anc.scope.specificity < child.scope.specificity)
    (hAncValid : anc.validInterval = true)
    (hChildValid : child.validInterval = true)
    (hNoConflict : pairBoundaryConflict verify exceptions cid art path anc child = false)
    (hInForce : child.statusAt d = .inForce)
    (hOpenRetained : child.ending = none → anc.isEndedAt d = true →
      ∃ ex ∈ exceptions, ex.authorizes verify anc cid art path d = true) :
    resolveProvisionWith verify exceptions [anc, child] cid art path d =
      .determined .inForce (basisFor child cid art path) := by
  have hNeScope : child.scope ≠ anc.scope := by
    intro heq
    rw [heq] at hSpec
    exact Nat.lt_irrefl _ hSpec
  have hMax : maxSpecificity [anc, child] = child.scope.specificity := by
    simp only [maxSpecificity, Nat.max_zero]
    exact Nat.max_eq_right (Nat.le_of_lt hSpec)
  have hNoSelfA : pairBoundaryConflictWith verify exceptions [anc, child] cid art path anc anc = false := by
    simp [pairBoundaryConflictWith]
  have hNoSelfC : pairBoundaryConflictWith verify exceptions [anc, child] cid art path child child = false := by
    simp [pairBoundaryConflictWith]
  have hNoRev : pairBoundaryConflictWith verify exceptions [anc, child] cid art path child anc = false := by
    have hnot : ¬ child.scope.specificity < anc.scope.specificity := Nat.not_lt.mpr (Nat.le_of_lt hSpec)
    simp [pairBoundaryConflictWith, hnot]
  have hNoPairW : pairBoundaryConflictWith verify exceptions [anc, child] cid art path anc child = false :=
    hNoConflict
  have hNoBound : hasBoundaryConflict verify exceptions cid art path [anc, child] = false := by
    simp only [hasBoundaryConflict, List.any_cons, List.any_nil,
      hNoSelfA, hNoPairW, hNoRev, hNoSelfC, Bool.or_false]
  have hChildBounds := (ProvisionWindow.statusAt_inForce_iff child d).mp hInForce
  have hPairFalse := hNoPairW
  unfold pairBoundaryConflictWith at hPairFalse
  simp only [hSpec, decide_true, ↓reduceIte, Bool.or_eq_false_iff] at hPairFalse
  -- 1. If `d < anc.begins`, the exact early protrusion is covered so an early exception authorizes `d`
  have hNotStartAuth : d < anc.begins →
      exceptions.any (fun ex => ex.authorizes verify anc cid art path d) = true := by
    intro hlt
    have hcLtA : child.begins < anc.begins := Nat.lt_of_le_of_lt hChildBounds.1 hlt
    have heff : effectiveEndFor verify exceptions [anc, child] cid art path anc child =
        child.ending.map Prod.fst := effectiveEndFor_pair _ _ _ _ _ anc child
    have hdLtHi : d < match child.ending.map Prod.fst with
        | some effStop => Nat.min anc.begins effStop
        | none => anc.begins := by
      cases hc : child.ending with
      | none => exact hlt
      | some pair =>
        rcases pair with ⟨cStop, cReason⟩
        exact Nat.lt_min.mpr ⟨hlt, hChildBounds.2 cStop cReason hc⟩
    have hCov : intervalsCoverRange
        (((exceptions.filter (fun ex =>
          ex.applicable verify .earlyCommencement anc cid art path &&
          decide (ex.targetScope.specificity ≤ child.scope.specificity))).map
          (fun ex => (ex.begins, ex.ending))).length + 1)
        child.begins
        (match child.ending.map Prod.fst with
          | some effStop => Nat.min anc.begins effStop
          | none => anc.begins)
        ((exceptions.filter (fun ex =>
          ex.applicable verify .earlyCommencement anc cid art path &&
          decide (ex.targetScope.specificity ≤ child.scope.specificity))).map
          (fun ex => (ex.begins, ex.ending))) = true := by
      have h1 := hPairFalse.1
      rw [heff] at h1
      simpa [hcLtA] using h1
    obtain ⟨iv, hivMem, hivLo, hivHi⟩ :=
      intervalsCoverRange_sound _ _ _ _ hCov d hChildBounds.1 hdLtHi
    obtain ⟨ex, hexFilt, rfl⟩ := List.mem_map.mp hivMem
    obtain ⟨hexIn, hexCond⟩ := List.mem_filter.mp hexFilt
    have hexApp : ex.applicable verify .earlyCommencement anc cid art path = true :=
      (Bool.and_eq_true_iff.mp hexCond).1
    have hexKind : ex.kind = .earlyCommencement := by
      unfold BoundaryException.applicable at hexApp
      simp only [Bool.and_eq_true, beq_iff_eq] at hexApp
      exact hexApp.1.1.1.1.1.2
    apply List.any_eq_true.mpr
    refine ⟨ex, hexIn, ?_⟩
    unfold BoundaryException.authorizes
    rw [hexKind]
    rcases hivHi with hnone | hstop
    · simp [hexApp, hivLo, hnone, hlt]
    · simp [hexApp, hivLo, hstop, hlt]
  -- 2. If `anc.isEndedAt d = true`, a retained exception authorizes `d`
  have hEndedAuth : anc.isEndedAt d = true →
      exceptions.any (fun ex => ex.authorizes verify anc cid art path d) = true := by
    intro hAncEnded
    cases hc : child.ending with
    | none =>
      obtain ⟨ex, hexIn, hexAuth⟩ := hOpenRetained hc hAncEnded
      exact List.any_eq_true.mpr ⟨ex, hexIn, hexAuth⟩
    | some cpair =>
      rcases cpair with ⟨cStop, cReason⟩
      cases ha : anc.ending with
      | none => simp [ProvisionWindow.isEndedAt, ha] at hAncEnded
      | some apair =>
        rcases apair with ⟨aStop, aReason⟩
        have haLeD : aStop ≤ d := by
          unfold ProvisionWindow.isEndedAt at hAncEnded
          simp [ha] at hAncEnded
          exact hAncEnded.2
        have hdLtC : d < cStop := hChildBounds.2 cStop cReason hc
        have haLtC : aStop < cStop := Nat.lt_of_le_of_lt haLeD hdLtC
        have hMaxLeD : Nat.max aStop child.begins ≤ d := Nat.max_le.mpr ⟨haLeD, hChildBounds.1⟩
        have hProt : finiteRetainedProtrusion anc child = some (Nat.max aStop child.begins, cStop) := by
          simp [finiteRetainedProtrusion, ha, hc, haLtC]
        have hCov : intervalsCoverRange
            (((exceptions.filter (fun ex =>
              ex.applicable verify .retainedValidity anc cid art path &&
              decide (ex.targetScope.specificity ≤ child.scope.specificity))).map
              (fun ex => (ex.begins, ex.ending))).length + 1)
            (Nat.max aStop child.begins) cStop
            ((exceptions.filter (fun ex =>
              ex.applicable verify .retainedValidity anc cid art path &&
              decide (ex.targetScope.specificity ≤ child.scope.specificity))).map
              (fun ex => (ex.begins, ex.ending))) = true := by
          have h2 := hPairFalse.2
          rw [hProt] at h2
          simpa using h2
        obtain ⟨iv, hivMem, hivLo, hivHi⟩ :=
          intervalsCoverRange_sound _ _ _ _ hCov d hMaxLeD hdLtC
        obtain ⟨ex, hexFilt, rfl⟩ := List.mem_map.mp hivMem
        obtain ⟨hexIn, hexCond⟩ := List.mem_filter.mp hexFilt
        have hexApp : ex.applicable verify .retainedValidity anc cid art path = true :=
          (Bool.and_eq_true_iff.mp hexCond).1
        have hexKind : ex.kind = .retainedValidity := by
          unfold BoundaryException.applicable at hexApp
          simp only [Bool.and_eq_true, beq_iff_eq] at hexApp
          exact hexApp.1.1.1.1.1.2
        apply List.any_eq_true.mpr
        refine ⟨ex, hexIn, ?_⟩
        unfold BoundaryException.authorizes
        rw [hexKind]
        rcases hivHi with hnone | hstop
        · simp [hexApp, hivLo, hnone, hAncEnded]
        · simp [hexApp, hivLo, hstop, hAncEnded]
  have hSpecNe : (anc.scope.specificity == child.scope.specificity) = false :=
    beq_false_of_ne (Nat.ne_of_lt hSpec)
  have hNsFlag :
      (decide (anc.scope.specificity < child.scope.specificity) &&
        decide (d < anc.begins) &&
        !(exceptions.any (fun ex => ex.authorizes verify anc cid art path d))) = false := by
    by_cases hlt : d < anc.begins
    · simp [hSpec, hlt, hNotStartAuth hlt]
    · simp [hlt]
  have hEndFlag :
      (decide (anc.scope.specificity < child.scope.specificity) &&
        anc.isEndedAt d &&
        !(exceptions.any (fun ex => ex.authorizes verify anc cid art path d))) = false := by
    cases hend : anc.isEndedAt d with
    | false => simp
    | true => simp [hSpec, hEndedAuth hend]
  unfold resolveProvisionWith resolveMatchedWith
  simp only [List.filter, hAncCov, hChildCov, List.isEmpty, Bool.false_eq_true, ↓reduceIte,
    List.all_cons, List.all_nil, hAncValid, hChildValid, Bool.and_true, Bool.not_true,
    hasScopeConflict, List.any, Bool.or_self, hNoBound, hMax, hSpecNe, beq_self_eq_true,
    hInForce, hNsFlag, hEndFlag, Nat.lt_irrefl, decide_false, Bool.false_and]
  simp [hNeScope]

end CnLaw.DatedReference
