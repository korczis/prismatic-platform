#!/usr/bin/env elixir
# Example 02: Axiom-Based Proofs
#
# This example demonstrates how to prove theorems using library axioms.
# Axioms are pre-proven facts that can be used to construct new proofs.
#
# The 'simp' tactic simplifies expressions using a list of axioms,
# allowing us to prove theorems that aren't reflexively true.

# Add parent directory to load path for standalone execution
Code.prepend_path("../apps/prismatic/lib")
Code.prepend_path("../apps/prismatic_core/lib")
Code.prepend_path("../apps/prismatic_support/lib")

alias Prismatic.Validation.Adapters.ReferenceLeanAdapter

# Initialize adapter
{:ok, state} = ReferenceLeanAdapter.init([])

IO.puts("\n" <> String.duplicate("=", 70))
IO.puts("Example 02: Axiom-Based Proofs")
IO.puts(String.duplicate("=", 70))

# ============================================================================
# Example 2.1: Valid Axiom-Based Proof - Commutativity
# ============================================================================

IO.puts("\n--- Example 2.1: Valid Axiom-Based Proof (Commutativity) ---")
IO.puts("\nTheorem: a + b = b + a (addition is commutative)")
IO.puts("Axioms Available: [Nat.add_comm]")
IO.puts("Proof: by simp [Nat.add_comm]")

input_commutative = %{
  "theorem" => "theorem add_comm (a b : Nat) : a + b = b + a",
  "proof" => "by simp [Nat.add_comm]",
  "axioms" => ["Nat.add_comm"]
}

{:ok, result, _state} = ReferenceLeanAdapter.validate(input_commutative, state)

IO.puts("\nResult:")
IO.puts("  Status: #{inspect(result.status)}")
IO.puts("  Confidence: #{result.confidence}")
IO.puts("  Proof Valid: #{result.details.proof_valid}")
IO.puts("  Axioms Used: #{inspect(result.details.axioms_used)}")
IO.puts("  Proof Steps: #{result.details.proof_steps}")

# Expected Output:
#   Status: :validated
#   Confidence: 1.0
#   Proof Valid: true
#   Axioms Used: ["Nat.add_comm"]
#   Proof Steps: 1

# ============================================================================
# Example 2.2: Missing Axiom Error
# ============================================================================

IO.puts("\n--- Example 2.2: Missing Axiom Error ---")
IO.puts("\nTheorem: a + b = b + a")
IO.puts("Axioms Available: [] (EMPTY - axiom not provided)")
IO.puts("Proof: by simp [Nat.add_comm] (this will FAIL)")

input_missing_axiom = %{
  "theorem" => "theorem add_comm_fail (a b : Nat) : a + b = b + a",
  "proof" => "by simp [Nat.add_comm]",
  "axioms" => []  # Empty list - axiom not available!
}

{:ok, result2, _state} = ReferenceLeanAdapter.validate(input_missing_axiom, state)

IO.puts("\nResult:")
IO.puts("  Status: #{inspect(result2.status)}")
IO.puts("  Confidence: #{result2.confidence}")
IO.puts("  Proof Valid: #{result2.details.proof_valid}")
IO.puts("  Proof Errors: #{inspect(result2.details.proof_errors)}")

# Expected Output:
#   Status: :failed
#   Confidence: < 1.0
#   Proof Valid: false
#   Proof Errors: ["Missing axioms: Nat.add_comm"]

# ============================================================================
# Example 2.3: Multiple Axioms
# ============================================================================

IO.puts("\n--- Example 2.3: Multiple Axioms ---")
IO.puts("\nTheorem: a + b = b + a")
IO.puts("Axioms Available: [Nat.add_comm, Nat.add_assoc, Nat.zero_add]")
IO.puts("Proof: by simp [Nat.add_comm, Nat.add_assoc]")

input_multiple_axioms = %{
  "theorem" => "theorem complex_add (a b : Nat) : a + b = b + a",
  "proof" => "by simp [Nat.add_comm, Nat.add_assoc]",
  "axioms" => ["Nat.add_comm", "Nat.add_assoc", "Nat.zero_add"]
}

{:ok, result3, _state} = ReferenceLeanAdapter.validate(input_multiple_axioms, state)

IO.puts("\nResult:")
IO.puts("  Status: #{inspect(result3.status)}")
IO.puts("  Axioms Used: #{inspect(result3.details.axioms_used)}")
IO.puts("  Note: Only axioms actually used in proof are tracked")

# Expected Output:
#   Status: :validated
#   Axioms Used: ["Nat.add_comm", "Nat.add_assoc"]
#   Note: Nat.zero_add was available but not used

# ============================================================================
# Example 2.4: Subset of Axioms Missing
# ============================================================================

IO.puts("\n--- Example 2.4: Subset of Axioms Missing ---")
IO.puts("\nTheorem: a + b = b + a")
IO.puts("Axioms Available: [Nat.add_assoc] (missing Nat.add_comm)")
IO.puts("Proof: by simp [Nat.add_comm, Nat.add_assoc]")

input_partial_axioms = %{
  "theorem" => "theorem partial_axioms (a b : Nat) : a + b = b + a",
  "proof" => "by simp [Nat.add_comm, Nat.add_assoc]",
  "axioms" => ["Nat.add_assoc"]  # Only one of two required axioms!
}

{:ok, result4, _state} = ReferenceLeanAdapter.validate(input_partial_axioms, state)

IO.puts("\nResult:")
IO.puts("  Status: #{inspect(result4.status)}")
IO.puts("  Proof Valid: #{result4.details.proof_valid}")
IO.puts("  Proof Errors: #{inspect(result4.details.proof_errors)}")

# Expected Output:
#   Status: :failed
#   Proof Valid: false
#   Proof Errors: ["Missing axioms: Nat.add_comm"]

# ============================================================================
# Example 2.5: Common Library Axioms
# ============================================================================

IO.puts("\n--- Example 2.5: Common Library Axioms ---")
IO.puts("\nDemonstrating various library axioms:")

common_axioms = [
  {"Nat.add_comm", "a + b = b + a", "Addition is commutative"},
  {"Nat.add_assoc", "(a + b) + c = a + (b + c)", "Addition is associative"},
  {"Nat.zero_add", "0 + a = a", "Zero is left identity for addition"},
  {"Nat.mul_comm", "a * b = b * a", "Multiplication is commutative"},
  {"Bool.and_comm", "a && b = b && a", "Logical AND is commutative"}
]

IO.puts("")
Enum.each(common_axioms, fn {name, theorem, description} ->
  IO.puts("  #{name}")
  IO.puts("    Theorem: #{theorem}")
  IO.puts("    Description: #{description}")
  IO.puts("")
end)

# ============================================================================
# Example 2.6: Axiom vs. Reflexivity
# ============================================================================

IO.puts("\n--- Example 2.6: When to Use Axioms vs. Reflexivity ---")

IO.puts("\n✓ Use REFLEXIVITY (refl) when:")
IO.puts("  - Both sides are SYNTACTICALLY IDENTICAL")
IO.puts("  - Example: x = x, a + b = a + b")

IO.puts("\n✓ Use AXIOMS (simp) when:")
IO.puts("  - Both sides are SEMANTICALLY EQUAL but not identical")
IO.puts("  - Example: a + b = b + a (requires commutativity axiom)")

IO.puts("\nDemonstration:")

# This SUCCEEDS with refl
reflexivity_input = %{
  "theorem" => "theorem refl_demo (a b : Nat) : a + b = a + b",
  "proof" => "by refl"
}
{:ok, refl_result, _state} = ReferenceLeanAdapter.validate(reflexivity_input, state)
IO.puts("\n  Reflexivity: a + b = a + b → #{inspect(refl_result.status)}")

# This FAILS with refl
try do
  non_reflexive_input = %{
    "theorem" => "theorem non_refl_demo (a b : Nat) : a + b = b + a",
    "proof" => "by refl"
  }
  {:ok, non_refl_result, _state} = ReferenceLeanAdapter.validate(non_reflexive_input, state)
  IO.puts("  Reflexivity: a + b = b + a → #{inspect(non_refl_result.status)}")
end

# This SUCCEEDS with axiom
axiom_input = %{
  "theorem" => "theorem axiom_demo (a b : Nat) : a + b = b + a",
  "proof" => "by simp [Nat.add_comm]",
  "axioms" => ["Nat.add_comm"]
}
{:ok, axiom_result, _state} = ReferenceLeanAdapter.validate(axiom_input, state)
IO.puts("  Axiom: a + b = b + a → #{inspect(axiom_result.status)}")

# ============================================================================
# Key Takeaways
# ============================================================================

IO.puts("\n" <> String.duplicate("=", 70))
IO.puts("Key Takeaways:")
IO.puts(String.duplicate("=", 70))
IO.puts("""

1. Axioms are pre-proven theorems used to construct new proofs
   - Must be explicitly provided in the "axioms" list
   - Adapter tracks which axioms were actually used

2. The 'simp' tactic simplifies expressions using axioms
   - Syntax: by simp [Axiom1, Axiom2, ...]
   - All referenced axioms must be available

3. Missing axioms cause validation failure
   - Error message lists missing axioms
   - Partial axiom availability still fails

4. Common library axioms include:
   - Nat.add_comm (commutativity)
   - Nat.add_assoc (associativity)
   - Nat.zero_add (identity)
   - Many more in real Lean4 standard library

5. Choose the right tactic:
   - refl: Syntactically identical expressions
   - simp: Semantically equal expressions (requires axioms)

Next Steps:
  - See 03_multi_argument_theorem.exs for complex theorems
  - See 04_proof_strategies.exs for more tactics
  - See 05_integration_workflow.exs for complete workflows
""")
