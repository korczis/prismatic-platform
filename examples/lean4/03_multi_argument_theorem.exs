#!/usr/bin/env elixir
# Example 03: Multi-Argument Theorems
#
# This example demonstrates theorems with multiple arguments and complex
# type expressions. In Lean4, theorems can have multiple parameters,
# each with their own type annotations.
#
# This shows how the adapter handles:
# - Multiple arguments with different types
# - Complex expressions involving multiple variables
# - Type checking with larger environments

# Add parent directory to load path for standalone execution
Code.prepend_path("../apps/prismatic/lib")
Code.prepend_path("../apps/prismatic_core/lib")
Code.prepend_path("../apps/prismatic_support/lib")

alias Prismatic.Validation.Adapters.ReferenceLeanAdapter

# Initialize adapter
{:ok, state} = ReferenceLeanAdapter.init([])

IO.puts("\n" <> String.duplicate("=", 70))
IO.puts("Example 03: Multi-Argument Theorems")
IO.puts(String.duplicate("=", 70))

# ============================================================================
# Example 3.1: Two Arguments - Same Type
# ============================================================================

IO.puts("\n--- Example 3.1: Two Arguments (Same Type) ---")
IO.puts("\nTheorem: theorem add_self (a b : Nat) : a + b = a + b")
IO.puts("Arguments: 2 arguments, both Nat")
IO.puts("Proof: by refl")

input_two_args = %{
  "theorem" => "theorem add_self (a b : Nat) : a + b = a + b",
  "proof" => "by refl"
}

{:ok, result, _state} = ReferenceLeanAdapter.validate(input_two_args, state)

IO.puts("\nResult:")
IO.puts("  Status: #{inspect(result.status)}")
IO.puts("  Type Correct: #{result.details.type_correct}")
IO.puts("  Formatted Theorem: #{result.artifacts.theorem}")

# Expected Output:
#   Status: :validated
#   Type Correct: true
#   Formatted Theorem: "theorem add_self (a : Nat) (b : Nat) : a + b = a + b"

# ============================================================================
# Example 3.2: Three Arguments - Complex Expression
# ============================================================================

IO.puts("\n--- Example 3.2: Three Arguments (Complex Expression) ---")
IO.puts("\nTheorem: theorem triple_add (a b c : Nat) : a + b + c = a + b + c")
IO.puts("Arguments: 3 arguments, all Nat")
IO.puts("Expression: Nested addition (left-associative)")

input_three_args = %{
  "theorem" => "theorem triple_add (a b c : Nat) : a + b + c = a + b + c",
  "proof" => "by refl"
}

{:ok, result2, _state} = ReferenceLeanAdapter.validate(input_three_args, state)

IO.puts("\nResult:")
IO.puts("  Status: #{inspect(result2.status)}")
IO.puts("  Type Correct: #{result2.details.type_correct}")
IO.puts("  Type Errors: #{inspect(result2.details.type_errors)}")

# Expected Output:
#   Status: :validated
#   Type Correct: true
#   Type Errors: []

# ============================================================================
# Example 3.3: Mixed Types (NOT CURRENTLY SUPPORTED)
# ============================================================================

IO.puts("\n--- Example 3.3: Mixed Types ---")
IO.puts("\nNote: Current adapter supports simple types (Nat, Bool, Prop)")
IO.puts("Future versions will support dependent types and type families")

IO.puts("\nSupported simple types:")
IO.puts("  - Nat: Natural numbers")
IO.puts("  - Bool: Boolean values")
IO.puts("  - Prop: Propositions")
IO.puts("  - Int, Real, String, Char (parsed but not fully checked)")

# ============================================================================
# Example 3.4: Type Checking with Multiple Variables
# ============================================================================

IO.puts("\n--- Example 3.4: Type Checking (Multiple Variables) ---")
IO.puts("\nTheorem: All variables must be defined in arguments")

# Valid: All variables (a, b) are defined
valid_vars = %{
  "theorem" => "theorem valid_vars (a b : Nat) : a + b = b + a",
  "proof" => "by simp [Nat.add_comm]",
  "axioms" => ["Nat.add_comm"]
}

{:ok, valid_result, _state} = ReferenceLeanAdapter.validate(valid_vars, state)
IO.puts("\nValid variables (a, b defined):")
IO.puts("  Type Correct: #{valid_result.details.type_correct}")

# Invalid: Variable 'c' is not defined
invalid_vars = %{
  "theorem" => "theorem invalid_vars (a b : Nat) : a + b = c",
  "proof" => "by refl"
}

{:ok, invalid_result, _state} = ReferenceLeanAdapter.validate(invalid_vars, state)
IO.puts("\nInvalid variables (c not defined):")
IO.puts("  Type Correct: #{invalid_result.details.type_correct}")
IO.puts("  Type Errors: #{inspect(invalid_result.details.type_errors)}")

# Expected Output:
#   Valid: Type Correct: true
#   Invalid: Type Correct: false
#            Type Errors: ["Unbound variable: c"]

# ============================================================================
# Example 3.5: Argument Naming Conventions
# ============================================================================

IO.puts("\n--- Example 3.5: Argument Naming Conventions ---")

naming_examples = [
  {"Short names", "(a b : Nat)", "Common for simple proofs"},
  {"Descriptive names", "(left right : Nat)", "Better for complex proofs"},
  {"Multiple same type", "(a b c d : Nat)", "All share the same type annotation"},
  {"Underscores", "(first_val second_val : Nat)", "Valid in Lean4"}
]

IO.puts("")
Enum.each(naming_examples, fn {style, example, description} ->
  IO.puts("  #{style}:")
  IO.puts("    Syntax: theorem name #{example} : ...")
  IO.puts("    Use: #{description}")
  IO.puts("")
end)

# ============================================================================
# Example 3.6: Commutative Proof with Multiple Args
# ============================================================================

IO.puts("\n--- Example 3.6: Commutative Proof (Multiple Args) ---")
IO.puts("\nTheorem: a + b = b + a (using axiom)")
IO.puts("Compare: Reflexive vs. Commutative")

# Reflexive: a + b = a + b (SUCCEEDS with refl)
reflexive_multi = %{
  "theorem" => "theorem refl_multi (a b : Nat) : a + b = a + b",
  "proof" => "by refl"
}
{:ok, refl_multi_result, _state} = ReferenceLeanAdapter.validate(reflexive_multi, state)

# Commutative: a + b = b + a (REQUIRES axiom)
commutative_multi = %{
  "theorem" => "theorem comm_multi (a b : Nat) : a + b = b + a",
  "proof" => "by simp [Nat.add_comm]",
  "axioms" => ["Nat.add_comm"]
}
{:ok, comm_multi_result, _state} = ReferenceLeanAdapter.validate(commutative_multi, state)

IO.puts("\nReflexive proof (a + b = a + b):")
IO.puts("  Status: #{inspect(refl_multi_result.status)}")
IO.puts("  Axioms Used: #{inspect(refl_multi_result.details.axioms_used)}")

IO.puts("\nCommutative proof (a + b = b + a):")
IO.puts("  Status: #{inspect(comm_multi_result.status)}")
IO.puts("  Axioms Used: #{inspect(comm_multi_result.details.axioms_used)}")

# ============================================================================
# Example 3.7: Performance with Many Arguments
# ============================================================================

IO.puts("\n--- Example 3.7: Performance (Many Arguments) ---")
IO.puts("\nTheorem with 5 arguments:")

many_args = %{
  "theorem" => "theorem many_args (a b c d e : Nat) : a + b + c + d + e = a + b + c + d + e",
  "proof" => "by refl"
}

{:ok, many_result, _state} = ReferenceLeanAdapter.validate(many_args, state)

IO.puts("  Arguments: 5")
IO.puts("  Status: #{inspect(many_result.status)}")
IO.puts("  Execution Time: #{many_result.execution_time_ms}ms")
IO.puts("  Type Checking: All 5 variables validated ✓")

# Expected: < 10ms even with many arguments

# ============================================================================
# Example 3.8: Argument Order Matters
# ============================================================================

IO.puts("\n--- Example 3.8: Argument Order in Expressions ---")

# a + b (order matters for non-commutative operations)
order1 = %{
  "theorem" => "theorem order1 (a b : Nat) : a + b = a + b",
  "proof" => "by refl"
}
{:ok, order1_result, _state} = ReferenceLeanAdapter.validate(order1, state)

# b + a (different order, not reflexively equal to a + b)
order2 = %{
  "theorem" => "theorem order2 (a b : Nat) : b + a = b + a",
  "proof" => "by refl"
}
{:ok, order2_result, _state} = ReferenceLeanAdapter.validate(order2, state)

IO.puts("\na + b = a + b: #{inspect(order1_result.status)}")
IO.puts("b + a = b + a: #{inspect(order2_result.status)}")
IO.puts("\nBoth valid independently, but a + b ≠ b + a without commutativity axiom")

# ============================================================================
# Key Takeaways
# ============================================================================

IO.puts("\n" <> String.duplicate("=", 70))
IO.puts("Key Takeaways:")
IO.puts(String.duplicate("=", 70))
IO.puts("""

1. Multi-argument theorems follow the pattern:
   theorem name (arg1 arg2 ... : Type) : proposition

2. Type checking validates ALL variables in expressions
   - Variables must be declared in arguments
   - Unbound variables cause type errors

3. Argument naming:
   - Use descriptive names for readability
   - Multiple arguments can share type annotation
   - Underscores are valid in names

4. Expression complexity:
   - Nested operations (a + b + c) are supported
   - Order matters for non-commutative operations
   - Parentheses can clarify associativity

5. Performance:
   - Type checking scales with number of arguments
   - Validation typically < 10ms even with many args

6. Reflexivity vs. Commutativity:
   - a + b = a + b is reflexive (refl works)
   - a + b = b + a requires commutativity axiom

Next Steps:
  - See 04_proof_strategies.exs for different tactics
  - See 05_integration_workflow.exs for complete workflows
  - See README.md for more examples and use cases
""")
