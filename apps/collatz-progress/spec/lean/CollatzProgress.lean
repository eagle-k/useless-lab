import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Positivity.Basic
import Mathlib.Tactic.Ring

/-!
Exact mathematical model of PositiveBigInt.step and Run.advance.
Progress is rational; floating-point display and UI actions are outside this model.
-/
namespace CollatzProgress

/-- The arithmetic step, including the raw step from 1 to 4. -/
def step (n : ℕ) : ℕ :=
  if n % 2 = 0 then n / 2 else 3 * n + 1

/-- Run.advance stops at completion, before applying the arithmetic step. -/
def advance (n : ℕ) : ℕ :=
  if n = 1 then n else step n

/-- Exact progress in percent, on positive inputs. -/
def progress (n : ℕ) : ℚ := 100 / (n : ℚ)

theorem step_pos {n : ℕ} (hn : 0 < n) : 0 < step n := by
  unfold step
  split_ifs with he
  · have : 2 ≤ n := by omega
    omega
  · omega

theorem advance_pos {n : ℕ} (hn : 0 < n) : 0 < advance n := by
  unfold advance
  split_ifs
  · exact hn
  · exact step_pos hn

theorem progress_bounds {n : ℕ} (hn : 0 < n) :
    0 < progress n ∧ progress n ≤ 100 := by
  have hp : (0 : ℚ) < n := by exact_mod_cast hn
  have h1 : (1 : ℚ) ≤ n := by exact_mod_cast hn
  constructor
  · exact div_pos (by norm_num) hp
  · unfold progress
    apply (div_le_iff₀ hp).2
    linarith

theorem progress_eq_100_iff {n : ℕ} (hn : 0 < n) :
    progress n = 100 ↔ n = 1 := by
  have hp : (0 : ℚ) < n := by exact_mod_cast hn
  unfold progress
  rw [div_eq_iff (ne_of_gt hp)]
  constructor
  · intro h
    have : (n : ℚ) = 1 := by linarith
    exact_mod_cast this
  · intro h
    subst n
    norm_num

theorem advance_one : advance 1 = 1 := by decide

/-- State after k scheduled steps (completed states remain fixed). -/
def orbit (n : ℕ) : ℕ → ℕ
  | 0 => n
  | k + 1 => advance (orbit n k)

theorem orbit_pos {n : ℕ} (hn : 0 < n) (k : ℕ) : 0 < orbit n k := by
  induction k with
  | zero => exact hn
  | succ k ih => exact advance_pos ih

theorem orbit_one (k : ℕ) : orbit 1 k = 1 := by
  induction k with
  | zero => rfl
  | succ k ih => simpa [orbit, ih] using advance_one

theorem orbit_stays_finished {n k : ℕ} (h : orbit n k = 1) (t : ℕ) :
    orbit n (k + t) = 1 := by
  induction t with
  | zero => simpa using h
  | succ t ih => simpa [Nat.add_succ, orbit, ih] using advance_one

theorem even_progress_doubles {n : ℕ} (_hn : 0 < n) (he : n % 2 = 0) :
    progress (advance n) = 2 * progress n := by
  have hne : n ≠ 1 := by omega
  have htwice : n / 2 * 2 = n := by omega
  have hcast : (n : ℚ) = (n / 2 : ℕ) * (2 : ℚ) := by
    exact_mod_cast htwice.symm
  simp only [advance, if_neg hne, step, if_pos he, progress]
  rw [hcast]
  ring

theorem odd_progress_less_than_third {n : ℕ} (hn : 0 < n)
    (hodd : n % 2 ≠ 0) (hunfinished : n ≠ 1) :
    progress (advance n) < progress n / 3 := by
  have hp : (0 : ℚ) < n := by exact_mod_cast hn
  have hnext : (0 : ℚ) < 3 * n + 1 := by positivity
  simp only [advance, if_neg hunfinished, step, if_neg hodd, progress]
  push_cast
  rw [div_div]
  apply (div_lt_div_iff₀ hnext (by positivity)).2
  nlinarith

/-- A single step does not lower progress exactly when it is finished or even. -/
theorem progress_le_advance_iff {n : ℕ} (hn : 0 < n) :
    progress n ≤ progress (advance n) ↔ n = 1 ∨ n % 2 = 0 := by
  constructor
  · intro h
    by_cases hfinished : n = 1
    · exact Or.inl hfinished
    · right
      by_contra hodd
      have hdrop := odd_progress_less_than_third hn hodd hfinished
      have hpos := (progress_bounds hn).1
      linarith
  · rintro (hfinished | heven)
    · subst n
      simp [advance]
    · rw [even_progress_doubles hn heven]
      have hpos := (progress_bounds hn).1
      linarith

/-- Taking the first step shifts the orbit by one tick. -/
theorem orbit_advance (n k : ℕ) : orbit (advance n) k = orbit n (k + 1) := by
  induction k with
  | zero => rfl
  | succ k ih => simpa only [orbit] using congrArg advance ih

private theorem progress_monotone_head_tail (n : ℕ) :
    Monotone (fun k => progress (orbit n k)) ↔
      progress n ≤ progress (advance n) ∧
      Monotone (fun k => progress (orbit (advance n) k)) := by
  constructor
  · intro h
    constructor
    · have h01 := h (show (0 : ℕ) ≤ 1 by omega)
      exact h01
    · intro a b hab
      simpa only [orbit_advance] using h (Nat.add_le_add_right hab 1)
  · rintro ⟨hhead, htail⟩
    apply monotone_nat_of_le_succ
    intro k
    cases k with
    | zero => exact hhead
    | succ k => simpa only [orbit_advance] using htail (Nat.le_succ k)

private theorem power_of_two_of_progress_monotone (n : ℕ) :
    0 < n → Monotone (fun k => progress (orbit n k)) → ∃ e : ℕ, n = 2 ^ e := by
  induction n using Nat.strong_induction_on with
  | h n ih =>
    intro hn hmonotone
    obtain ⟨hhead, htail⟩ := (progress_monotone_head_tail n).1 hmonotone
    rcases (progress_le_advance_iff hn).1 hhead with hfinished | heven
    · exact ⟨0, by simpa using hfinished⟩
    · have hne : n ≠ 1 := by omega
      have hhalf : 0 < n / 2 := by omega
      have hlt : n / 2 < n := by omega
      have ha : advance n = n / 2 := by simp [advance, hne, step, heven]
      rw [ha] at htail
      obtain ⟨e, he⟩ := ih (n / 2) hlt hhalf htail
      refine ⟨e + 1, ?_⟩
      rw [pow_succ, ← he]
      omega

private theorem progress_monotone_of_power_of_two (e : ℕ) :
    Monotone (fun k => progress (orbit (2 ^ e) k)) := by
  induction e with
  | zero =>
    intro a b _hab
    simp [orbit_one]
  | succ e ih =>
    have hp : 0 < (2 : ℕ) ^ (e + 1) := by positivity
    have heven : (2 : ℕ) ^ (e + 1) % 2 = 0 := by rw [pow_succ]; omega
    have hne : (2 : ℕ) ^ (e + 1) ≠ 1 := by
      have : 0 < (2 : ℕ) ^ e := by positivity
      rw [pow_succ]
      omega
    have ha : advance (2 ^ (e + 1)) = 2 ^ e := by
      rw [advance, if_neg hne, step, if_pos heven, pow_succ]
      omega
    apply (progress_monotone_head_tail _).2
    constructor
    · exact (progress_le_advance_iff hp).2 (Or.inr heven)
    · simpa only [ha] using ih

/-- Progress is nondecreasing for all time iff the initial value is a power of two.
The exponent may be zero: a run starting at 1 is already complete. -/
theorem progress_monotone_iff_power_of_two {n : ℕ} (hn : 0 < n) :
    Monotone (fun k => progress (orbit n k)) ↔ ∃ e : ℕ, n = 2 ^ e := by
  constructor
  · exact power_of_two_of_progress_monotone n hn
  · rintro ⟨e, rfl⟩
    exact progress_monotone_of_power_of_two e

/-- Starting at 3, progress falls at the first tick: 100/3 to 10. -/
theorem progress_not_always_monotone :
    ¬ (∀ n : ℕ, 0 < n → Monotone (fun k => progress (orbit n k))) := by
  intro h
  have h01 := h 3 (by norm_num) (show (0 : ℕ) ≤ 1 by omega)
  norm_num [orbit, advance, step, progress] at h01

private theorem step_eq_one {m : ℕ} (h : step m = 1) : m = 2 := by
  unfold step at h
  split_ifs at h <;> omega

private theorem step_eq_two {m : ℕ} (h : step m = 2) : m = 4 := by
  unfold step at h
  split_ifs at h <;> omega

private theorem step_eq_four {m : ℕ} (h : step m = 4) : m = 8 ∨ m = 1 := by
  unfold step at h
  split_ifs at h <;> omega

private theorem step_eq_eight {m : ℕ} (h : step m = 8) : m = 16 := by
  unfold step at h
  split_ifs at h <;> omega

/-- A run that completes from any start other than 1, 2, 4 or 8 reaches 1
for the first time through 16, 8, 4, 2. Collatz is not assumed: completion is a hypothesis. -/
theorem finishes_through_sixteen {n k : ℕ}
    (hstart : n ≠ 1 ∧ n ≠ 2 ∧ n ≠ 4 ∧ n ≠ 8) (hfinished : orbit n k = 1) :
    ∃ j : ℕ, (∀ i < j + 4, orbit n i ≠ 1) ∧
      orbit n j = 16 ∧ orbit n (j + 1) = 8 ∧ orbit n (j + 2) = 4 ∧
      orbit n (j + 3) = 2 ∧ orbit n (j + 4) = 1 := by
  classical
  obtain ⟨h1, h2, h4, h8⟩ := hstart
  have hex : ∃ k, orbit n k = 1 := ⟨k, hfinished⟩
  have hfirst : orbit n (Nat.find hex) = 1 := Nat.find_spec hex
  have hmin : ∀ i < Nat.find hex, orbit n i ≠ 1 := fun i hi => Nat.find_min hex hi
  -- Before the first completion, every tick is a raw arithmetic step.
  have hstep : ∀ i, i + 1 ≤ Nat.find hex → orbit n (i + 1) = step (orbit n i) := by
    intro i hi
    show advance (orbit n i) = step (orbit n i)
    rw [advance, if_neg (hmin i (by omega))]
  obtain ⟨a, ha⟩ : ∃ a, Nat.find hex = a + 1 := by
    rcases hz : Nat.find hex with _ | a
    · rw [hz] at hfirst
      exact absurd hfirst h1
    · exact ⟨a, rfl⟩
  have o2 : orbit n a = 2 := step_eq_one (by rw [← hstep a (by omega), ← ha]; exact hfirst)
  obtain ⟨b, rfl⟩ : ∃ b, a = b + 1 := by
    rcases a with _ | b
    · exact absurd o2 h2
    · exact ⟨b, rfl⟩
  have o4 : orbit n b = 4 := step_eq_two (by rw [← hstep b (by omega)]; exact o2)
  obtain ⟨c, rfl⟩ : ∃ c, b = c + 1 := by
    rcases b with _ | c
    · exact absurd o4 h4
    · exact ⟨c, rfl⟩
  have o8 : orbit n c = 8 := by
    rcases step_eq_four (by rw [← hstep c (by omega)]; exact o4) with h | h
    · exact h
    · exact absurd h (hmin c (by omega))
  obtain ⟨d, rfl⟩ : ∃ d, c = d + 1 := by
    rcases c with _ | d
    · exact absurd o8 h8
    · exact ⟨d, rfl⟩
  have o16 : orbit n d = 16 := step_eq_eight (by rw [← hstep d (by omega)]; exact o8)
  refine ⟨d, fun i hi => hmin i (by omega), o16, o8, o4, o2, ?_⟩
  rw [← ha]
  exact hfirst

/-- In progress terms: the last four ticks double 6.25 % up to 100 %. -/
theorem finishes_by_doubling {n k : ℕ}
    (hstart : n ≠ 1 ∧ n ≠ 2 ∧ n ≠ 4 ∧ n ≠ 8) (hfinished : orbit n k = 1) :
    ∃ j : ℕ, (∀ i < j + 4, orbit n i ≠ 1) ∧
      progress (orbit n j) = 25 / 4 ∧ progress (orbit n (j + 1)) = 25 / 2 ∧
      progress (orbit n (j + 2)) = 25 ∧ progress (orbit n (j + 3)) = 50 ∧
      progress (orbit n (j + 4)) = 100 := by
  obtain ⟨j, hmin, o16, o8, o4, o2, o1⟩ := finishes_through_sixteen hstart hfinished
  refine ⟨j, hmin, ?_, ?_, ?_, ?_, ?_⟩ <;>
    simp only [progress, o16, o8, o4, o2, o1] <;> norm_num

/-- The Collatz conjecture is a proposition only; no termination is assumed. -/
def CollatzConjecture : Prop :=
  ∀ n : ℕ, 0 < n → ∃ k : ℕ, orbit n k = 1

end CollatzProgress
