#!/usr/bin/env elixir
# Example 01: Basic Reflexivity Proof
#
# This example demonstrates the simplest Lean4 proof: reflexivity.
# Reflexivity proves that any value is equal to itself (x = x).
#
# The 'refl' tactic is the fundamental proof strategy in Lean4 for
# proving that two syntactically identical expressions are equal.

# Add parent directory to load path for standalone execution
Code.prepend_path("../apps/prismatic/lib")
Code.prepend_path("../apps/prismatic_core/lib")
Code.prepend_path("../apps/prismatic_support/lib")

alias Prismatic.Validation.Adapters.ReferenceLeanAdapter

# Initialize adapter
{:ok, state} = ReferenceLeanAdapter.init([])

IO.puts("\n" <> String.duplicate("=", 70))
IO.puts("Example 01: Basic Reflexivity Proof")
IO.puts(String.duplicate("=", 70))

# ============================================================================
# Example 1.1: Valid Reflexivity - Simple Variable
# ============================================================================

IO.puts("\n--- Example 1.1: Valid Reflexivity (Simple Variable) ---")
IO.puts("\nTheorem: x = x (any natural number equals itself)")
IO.puts("Proof: by refl (reflexivity)")

input_valid = %{
  "theorem" => "theorem test (x : Nat) : x = x",
  "proof" => "by refl"
}

{:ok, result, _state} = ReferenceLeanAdapter.validate(input_valid, state)

IO.puts("\nResult:")
IO.puts("  Status: #{inspect(result.status)}")
IO.puts("  Confidence: #{result.confidence}")
IO.puts("  Proof Valid: #{result.details.proof_valid}")
IO.puts("  Type Correct: #{result.details.type_correct}")
IO.puts("  Axioms Used: #{inspect(result.details.axioms_used)}")
IO.puts("  Proof Steps: #{result.details.proof_steps}")
IO.puts("  Execution Time: #{result.execution_time_ms}ms")

# Expected Output:
#   Status: :validated
#   Confidence: 1.0
#   Proof Valid: true
#   Type Correct: true
#   Axioms Used: []
#   Proof Steps: 1

# ============================================================================
# Example 1.2: Valid Reflexivity - Complex Expression
# ============================================================================

IO.puts("\n--- Example 1.2: Valid Reflexivity (Complex Expression) ---")
IO.puts("\nTheorem: a + b = a + b (addition expression equals itself)")
IO.puts("Proof: by refl")

input_complex = %{
  "theorem" => "theorem test_complex (a b : Nat) : a + b = a + b",
  "proof" => "by refl"
}

{:ok, result2, _state} = ReferenceLeanAdapter.validate(input_complex, state)

IO.puts("\nResult:")
IO.puts("  Status: #{inspect(result2.status)}")
IO.puts("  Confidence: #{result2.confidence}")
IO.puts("  Type Correct: #{result2.details.type_correct}")
IO.puts("  Formatted Theorem: #{result2.artifacts.theorem}")
IO.puts("  Formatted Proof: #{result2.artifacts.proof}")

# Expected Output:
#   Status: :validated
#   Confidence: 1.0
#   Type Correct: true
#   Formatted Theorem: "theorem test_complex (a : Nat) (b : Nat) : a + b = a + b"
#   Formatted Proof: "by refl"

# ============================================================================
# Example 1.3: Invalid Reflexivity - Different Sides
# ============================================================================

IO.puts("\n--- Example 1.3: Invalid Reflexivity (Different Sides) ---")
IO.puts("\nTheorem: x = y (different variables - NOT reflexive)")
IO.puts("Proof: by refl (this will FAIL)")

input_invalid = %{
  "theorem" => "theorem test_invalid (x y : Nat) : x = y",
  "proof" => "by refl"
}

{:ok, result3, _state} = ReferenceLeanAdapter.validate(input_invalid, state)

IO.puts("\nResult:")
IO.puts("  Status: #{inspect(result3.status)}")
IO.puts("  Confidence: #{result3.confidence}")
IO.puts("  Proof Valid: #{result3.details.proof_valid}")
IO.puts("  Proof Errors: #{inspect(result3.details.proof_errors)}")

# Expected Output:
#   Status: :failed
#   Confidence: < 1.0
#   Proof Valid: false
#   Proof Errors: ["refl tactic requires both sides to be identical"]

# ============================================================================
# Example 1.4: Invalid Reflexivity - Type Error
# ============================================================================

IO.puts("\n--- Example 1.4: Invalid Reflexivity (Unbound Variable) ---")
IO.puts("\nTheorem: x = z (z is not defined - type error)")
IO.puts("Proof: by refl")

input_type_error = %{
  "theorem" => "theorem test_type_error (x : Nat) : x = z",
  "proof" => "by refl"
}

{:ok, result4, _state} = ReferenceLeanAdapter.validate(input_type_error, state)

IO.puts("\nResult:")
IO.puts("  Status: #{inspect(result4.status)}")
IO.puts("  Type Correct: #{result4.details.type_correct}")
IO.puts("  Type Errors: #{inspect(result4.details.type_errors)}")
IO.puts("  Proof Errors: #{inspect(result4.details.proof_errors)}")

# Expected Output:
#   Status: :failed
#   Type Correct: false
#   Type Errors: ["Unbound variable: z"]
#   Proof Errors: ["refl tactic requires both sides to be identical"]

# ============================================================================
# Example 1.5: Error Handling - Invalid Syntax
# ============================================================================

IO.puts("\n--- Example 1.5: Error Handling (Invalid Syntax) ---")
IO.puts("\nTheorem: (malformed syntax)")
IO.puts("Proof: by refl")

input_malformed = %{
  "theorem" => "invalid syntax!!!",
  "proof" => "by refl"
}

case ReferenceLeanAdapter.validate(input_malformed, state) do
  {:error, {:validation_error, message}} ->
    IO.puts("\nResult: Error (as expected)")
    IO.puts("  Error Type: :validation_error")
    IO.puts("  Error Message: #{message}")

  {:ok, _result, _state} ->
    IO.puts("\nUnexpected success! Should have failed.")
end

# Expected Output:
#   Result: Error (as expected)
#   Error Type: :validation_error
#   Error Message: "Invalid theorem format: invalid syntax!!!"

# ============================================================================
# Key Takeaways
# ============================================================================

IO.puts("\n" <> String.duplicate("=", 70))
IO.puts("Key Takeaways:")
IO.puts(String.duplicate("=", 70))
IO.puts("""

1. Reflexivity (refl) proves that any expression equals itself (x = x)

2. The adapter validates THREE aspects:
   - Syntax parsing (theorem and proof format)
   - Type checking (all variables must be defined)
   - Proof correctness (refl requires identical sides)

3. Successful validation returns:
   - status: :validated
   - confidence: 1.0
   - execution_time_ms: < 10ms typically

4. Failed validation returns:
   - status: :failed
   - confidence: < 1.0
   - details with specific error messages

5. Invalid syntax raises validation_error with descriptive message

Next Steps:
  - See 02_axiom_based_proof.exs for using library axioms
  - See 03_multi_argument_theorem.exs for complex theorems
  - See 04_proof_strategies.exs for different tactics
""")
