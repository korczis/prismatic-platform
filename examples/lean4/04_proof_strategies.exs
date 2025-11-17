#!/usr/bin/env elixir
# Example 04: Proof Strategies (Tactics)
#
# This example demonstrates the different proof tactics supported by the
# Lean4 adapter. Tactics are proof strategies that construct formal proofs.
#
# Supported tactics:
# - refl/rfl: Reflexivity (x = x)
# - intro: Introduce variables
# - simp: Simplification using axioms
# - apply: Apply another theorem
#
# Each tactic has specific use cases and requirements.

# Add parent directory to load path for standalone execution
Code.prepend_path("../apps/prismatic/lib")
Code.prepend_path("../apps/prismatic_core/lib")
Code.prepend_path("../apps/prismatic_support/lib")

alias Prismatic.Validation.Adapters.ReferenceLeanAdapter

# Initialize adapter
{:ok, state} = ReferenceLeanAdapter.init([])

IO.puts("\n" <> String.duplicate("=", 70))
IO.puts("Example 04: Proof Strategies (Tactics)")
IO.puts(String.duplicate("=", 70))

# ============================================================================
# Tactic 1: REFL (Reflexivity)
# ============================================================================

IO.puts("\n" <> String.duplicate("-", 70))
IO.puts("TACTIC 1: REFL (Reflexivity)")
IO.puts(String.duplicate("-", 70))

IO.puts("\nDescription:")
IO.puts("  Proves that any expression equals itself (x = x)")
IO.puts("  Works ONLY when both sides are syntactically identical")

IO.puts("\n--- Example 4.1.1: Simple Reflexivity ---")
refl_simple = %{
  "theorem" => "theorem refl_simple (x : Nat) : x = x",
  "proof" => "by refl"
}
{:ok, result1_1, _state} = ReferenceLeanAdapter.validate(refl_simple, state)
IO.puts("  Theorem: x = x")
IO.puts("  Status: #{inspect(result1_1.status)}")
IO.puts("  ✓ Both sides identical → refl succeeds")

IO.puts("\n--- Example 4.1.2: Complex Reflexivity ---")
refl_complex = %{
  "theorem" => "theorem refl_complex (a b : Nat) : a + b = a + b",
  "proof" => "by refl"
}
{:ok, result1_2, _state} = ReferenceLeanAdapter.validate(refl_complex, state)
IO.puts("  Theorem: a + b = a + b")
IO.puts("  Status: #{inspect(result1_2.status)}")
IO.puts("  ✓ Expression identical on both sides → refl succeeds")

IO.puts("\n--- Example 4.1.3: Failed Reflexivity ---")
refl_fail = %{
  "theorem" => "theorem refl_fail (a b : Nat) : a = b",
  "proof" => "by refl"
}
{:ok, result1_3, _state} = ReferenceLeanAdapter.validate(refl_fail, state)
IO.puts("  Theorem: a = b")
IO.puts("  Status: #{inspect(result1_3.status)}")
IO.puts("  ✗ Different variables → refl fails")
IO.puts("  Error: #{inspect(result1_3.details.proof_errors)}")

IO.puts("\nWhen to use:")
IO.puts("  ✓ Proving x = x, a + b = a + b, etc.")
IO.puts("  ✗ Proving a + b = b + a (requires commutativity)")

# ============================================================================
# Tactic 2: INTRO (Introduction)
# ============================================================================

IO.puts("\n" <> String.duplicate("-", 70))
IO.puts("TACTIC 2: INTRO (Introduction)")
IO.puts(String.duplicate("-", 70))

IO.puts("\nDescription:")
IO.puts("  Introduces variables into the proof context")
IO.puts("  Requires theorem to have arguments")

IO.puts("\n--- Example 4.2.1: Valid Introduction ---")
intro_valid = %{
  "theorem" => "theorem intro_valid (x : Nat) : x = x",
  "proof" => "by intro"
}
{:ok, result2_1, _state} = ReferenceLeanAdapter.validate(intro_valid, state)
IO.puts("  Theorem: (x : Nat) : x = x")
IO.puts("  Status: #{inspect(result2_1.status)}")
IO.puts("  ✓ Has argument 'x' → intro succeeds")

IO.puts("\n--- Example 4.2.2: Multiple Arguments ---")
intro_multi = %{
  "theorem" => "theorem intro_multi (a b : Nat) : a + b = a + b",
  "proof" => "by intro"
}
{:ok, result2_2, _state} = ReferenceLeanAdapter.validate(intro_multi, state)
IO.puts("  Theorem: (a b : Nat) : a + b = a + b")
IO.puts("  Status: #{inspect(result2_2.status)}")
IO.puts("  ✓ Has arguments 'a' and 'b' → intro succeeds")

IO.puts("\nWhen to use:")
IO.puts("  ✓ Theorems with arguments/hypotheses")
IO.puts("  ✓ Setting up proof context before other tactics")

# ============================================================================
# Tactic 3: SIMP (Simplification)
# ============================================================================

IO.puts("\n" <> String.duplicate("-", 70))
IO.puts("TACTIC 3: SIMP (Simplification with Axioms)")
IO.puts(String.duplicate("-", 70))

IO.puts("\nDescription:")
IO.puts("  Simplifies expressions using library axioms")
IO.puts("  Syntax: by simp [Axiom1, Axiom2, ...]")

IO.puts("\n--- Example 4.3.1: Single Axiom ---")
simp_single = %{
  "theorem" => "theorem simp_single (a b : Nat) : a + b = b + a",
  "proof" => "by simp [Nat.add_comm]",
  "axioms" => ["Nat.add_comm"]
}
{:ok, result3_1, _state} = ReferenceLeanAdapter.validate(simp_single, state)
IO.puts("  Theorem: a + b = b + a")
IO.puts("  Proof: by simp [Nat.add_comm]")
IO.puts("  Status: #{inspect(result3_1.status)}")
IO.puts("  Axioms Used: #{inspect(result3_1.details.axioms_used)}")

IO.puts("\n--- Example 4.3.2: Multiple Axioms ---")
simp_multi = %{
  "theorem" => "theorem simp_multi (a b : Nat) : a + b = b + a",
  "proof" => "by simp [Nat.add_comm, Nat.add_assoc]",
  "axioms" => ["Nat.add_comm", "Nat.add_assoc", "Nat.zero_add"]
}
{:ok, result3_2, _state} = ReferenceLeanAdapter.validate(simp_multi, state)
IO.puts("  Theorem: a + b = b + a")
IO.puts("  Proof: by simp [Nat.add_comm, Nat.add_assoc]")
IO.puts("  Status: #{inspect(result3_2.status)}")
IO.puts("  Axioms Used: #{inspect(result3_2.details.axioms_used)}")
IO.puts("  Note: Only used axioms tracked (Nat.zero_add not used)")

IO.puts("\n--- Example 4.3.3: Missing Axiom ---")
simp_missing = %{
  "theorem" => "theorem simp_missing (a b : Nat) : a + b = b + a",
  "proof" => "by simp [Nat.add_comm]",
  "axioms" => []  # Empty!
}
{:ok, result3_3, _state} = ReferenceLeanAdapter.validate(simp_missing, state)
IO.puts("  Theorem: a + b = b + a")
IO.puts("  Proof: by simp [Nat.add_comm]")
IO.puts("  Axioms Available: []")
IO.puts("  Status: #{inspect(result3_3.status)}")
IO.puts("  Error: #{inspect(result3_3.details.proof_errors)}")

IO.puts("\nWhen to use:")
IO.puts("  ✓ Proving semantically equal but not identical expressions")
IO.puts("  ✓ Leveraging library theorems (commutativity, associativity)")
IO.puts("  ✗ When both sides are already identical (use refl)")

# ============================================================================
# Tactic 4: APPLY (Application)
# ============================================================================

IO.puts("\n" <> String.duplicate("-", 70))
IO.puts("TACTIC 4: APPLY (Theorem Application)")
IO.puts(String.duplicate("-", 70))

IO.puts("\nDescription:")
IO.puts("  Applies another theorem or lemma to prove the goal")
IO.puts("  Syntax: by apply [theorem_name]")

IO.puts("\n--- Example 4.4.1: Apply Built-in ---")
apply_builtin = %{
  "theorem" => "theorem apply_builtin (x : Nat) : x = x",
  "proof" => "by apply [rfl]"
}
{:ok, result4_1, _state} = ReferenceLeanAdapter.validate(apply_builtin, state)
IO.puts("  Theorem: x = x")
IO.puts("  Proof: by apply [rfl]")
IO.puts("  Status: #{inspect(result4_1.status)}")
IO.puts("  Axioms Used: #{inspect(result4_1.details.axioms_used)}")
IO.puts("  Note: 'rfl' is the reflexivity theorem")

IO.puts("\n--- Example 4.4.2: Apply Custom Theorem ---")
apply_custom = %{
  "theorem" => "theorem apply_custom (a b : Nat) : a + b = b + a",
  "proof" => "by apply [add_commutativity]"
}
{:ok, result4_2, _state} = ReferenceLeanAdapter.validate(apply_custom, state)
IO.puts("  Theorem: a + b = b + a")
IO.puts("  Proof: by apply [add_commutativity]")
IO.puts("  Status: #{inspect(result4_2.status)}")
IO.puts("  Axioms Used: #{inspect(result4_2.details.axioms_used)}")
IO.puts("  Note: Tracks theorem being applied")

IO.puts("\nWhen to use:")
IO.puts("  ✓ Reusing previously proven theorems")
IO.puts("  ✓ Breaking complex proofs into smaller lemmas")
IO.puts("  ✓ Applying library theorems directly")

# ============================================================================
# Tactic Comparison Matrix
# ============================================================================

IO.puts("\n" <> String.duplicate("=", 70))
IO.puts("TACTIC COMPARISON MATRIX")
IO.puts(String.duplicate("=", 70))

comparison_table = """

┌──────────┬───────────────────────┬────────────────┬──────────────────┐
│ Tactic   │ Use Case              │ Requires       │ Example          │
├──────────┼───────────────────────┼────────────────┼──────────────────┤
│ refl     │ Identical expressions │ Nothing        │ x = x            │
│ intro    │ Introduce variables   │ Arguments      │ (x : Nat) : ...  │
│ simp     │ Semantic equality     │ Axioms         │ a+b = b+a        │
│ apply    │ Reuse theorems        │ Theorem name   │ apply [rfl]      │
└──────────┴───────────────────────┴────────────────┴──────────────────┘
"""

IO.puts(comparison_table)

# ============================================================================
# Choosing the Right Tactic
# ============================================================================

IO.puts("\n" <> String.duplicate("-", 70))
IO.puts("DECISION TREE: Choosing the Right Tactic")
IO.puts(String.duplicate("-", 70))

decision_tree = """

Question 1: Are both sides of the equality IDENTICAL?
  YES → Use 'refl'
  NO  → Go to Question 2

Question 2: Do you have library axioms that apply?
  YES → Use 'simp [axioms...]'
  NO  → Go to Question 3

Question 3: Can you apply an existing theorem?
  YES → Use 'apply [theorem]'
  NO  → Go to Question 4

Question 4: Does the theorem have arguments to introduce?
  YES → Use 'intro' (then follow tree again)
  NO  → May need advanced tactics (not in simple adapter)
"""

IO.puts(decision_tree)

# ============================================================================
# Advanced Example: Combining Understanding
# ============================================================================

IO.puts("\n" <> String.duplicate("-", 70))
IO.puts("ADVANCED: Understanding Tactic Selection")
IO.puts(String.duplicate("-", 70))

examples = [
  {"x = x", "refl", "Identical sides"},
  {"a + b = a + b", "refl", "Identical expressions"},
  {"a + b = b + a", "simp [Nat.add_comm]", "Needs commutativity"},
  {"(x : Nat) : x = x", "intro then refl", "Has argument"},
  {"a + b = b + a", "apply [Nat.add_comm]", "Direct theorem application"}
]

IO.puts("")
Enum.each(examples, fn {theorem, tactic, reason} ->
  IO.puts("Theorem: #{theorem}")
  IO.puts("  Best Tactic: #{tactic}")
  IO.puts("  Reason: #{reason}")
  IO.puts("")
end)

# ============================================================================
# Key Takeaways
# ============================================================================

IO.puts("\n" <> String.duplicate("=", 70))
IO.puts("Key Takeaways:")
IO.puts(String.duplicate("=", 70))
IO.puts("""

1. REFL (Reflexivity)
   - Fastest and simplest tactic
   - Works only for identical expressions
   - No axioms or external dependencies needed

2. INTRO (Introduction)
   - Sets up proof context by introducing variables
   - Requires theorem to have arguments
   - Often used as first step before other tactics

3. SIMP (Simplification)
   - Most powerful for non-trivial proofs
   - Requires axioms to be provided explicitly
   - Tracks which axioms were actually used

4. APPLY (Application)
   - Reuses existing theorems/lemmas
   - Good for modular proof construction
   - Tracks theorem dependencies

5. Tactic Selection
   - Choose based on proof structure
   - Start simple (refl) before trying complex tactics
   - Understand axiom requirements

6. Performance
   - All tactics execute in < 10ms typically
   - refl is fastest (no external lookups)
   - simp performance depends on axiom count

Next Steps:
  - See 05_integration_workflow.exs for complete workflows
  - See README.md for production usage patterns
  - Explore test suite for edge cases
""")
