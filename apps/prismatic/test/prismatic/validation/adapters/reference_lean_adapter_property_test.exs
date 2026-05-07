defmodule Prismatic.Validation.Adapters.ReferenceLeanAdapterPropertyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.Validation.Adapters.ReferenceLeanAdapter
  alias Prismatic.Validation.Adapters.ReferenceLeanAdapter.Parser
  alias Prismatic.Validation.Adapters.ReferenceLeanAdapter.ProofChecker
  alias Prismatic.Validation.Adapters.ReferenceLeanAdapter.TypeChecker

  @moduledoc """
  Property-based tests for Lean4 adapter invariants.

  Tests the following properties:
  - Parser invariants (round-trip, syntax rejection)
  - Type checker invariants (determinism, error detection)
  - Proof checker invariants (validation consistency)
  - End-to-end adapter invariants
  """

  # ============================================================================
  # GENERATORS
  # ============================================================================

  @doc """
  Generator for valid variable names (1-10 chars, lowercase)
  """
  defp valid_var_name do
    gen all(
          length <- integer(1..10),
          chars <- list_of(string(:alphanumeric, min_length: 1, max_length: 1), length: length)
        ) do
      Enum.join(chars) |> String.downcase()
    end
  end

  @doc """
  Generator for valid theorem names (alphanumeric + underscore)
  """
  defp valid_theorem_name do
    gen all(
          prefix <- member_of(["test", "lemma", "prop", "fact"]),
          suffix <- integer(1..999)
        ) do
      "#{prefix}_#{suffix}"
    end
  end

  @doc """
  Generator for valid Lean4 types
  """
  defp valid_type do
    member_of([:Nat, :Bool, :Prop, :Int])
  end

  @doc """
  Generator for simple valid theorems (single variable reflexivity)
  """
  defp simple_reflexive_theorem do
    gen all(
          name <- valid_theorem_name(),
          var <- valid_var_name(),
          type <- valid_type()
        ) do
      "theorem #{name} (#{var} : #{type}) : #{var} = #{var}"
    end
  end

  @doc """
  Generator for multi-arg reflexive theorems
  """
  defp multi_arg_reflexive_theorem do
    gen all(
          name <- valid_theorem_name(),
          var1 <- valid_var_name(),
          var2 <- valid_var_name(),
          type <- valid_type()
        ) do
      expr = "#{var1} + #{var2}"
      "theorem #{name} (#{var1} #{var2} : #{type}) : #{expr} = #{expr}"
    end
  end

  @doc """
  Generator for well-typed theorems (no unbound variables)
  """
  defp well_typed_theorem do
    frequency([
      {3, simple_reflexive_theorem()},
      {2, multi_arg_reflexive_theorem()}
    ])
  end

  @doc """
  Generator for theorems with unbound variables
  """
  defp theorem_with_unbound_var do
    gen all(
          name <- valid_theorem_name(),
          var <- valid_var_name(),
          unbound_var <- valid_var_name(),
          type <- valid_type()
        ) do
      "theorem #{name} (#{var} : #{type}) : #{var} = #{unbound_var}"
    end
  end

  @doc """
  Generator for valid reflexivity proofs
  """
  defp valid_refl_proof do
    constant("by refl")
  end

  @doc """
  Generator for valid intro proofs
  """
  defp valid_intro_proof do
    constant("by intro")
  end

  @doc """
  Generator for simp proofs with axioms
  """
  defp simp_proof_with_axioms(axiom_count \\ 1..3) do
    gen all(count <- integer(axiom_count)) do
      axioms = Enum.map(1..count, fn i -> "Nat.axiom_#{i}" end)
      "by simp [#{Enum.join(axioms, ", ")}]"
    end
  end

  @doc """
  Generator for valid proofs
  """
  defp valid_proof do
    frequency([
      {5, valid_refl_proof()},
      {2, valid_intro_proof()},
      {3, simp_proof_with_axioms()}
    ])
  end

  @doc """
  Generator for invalid theorem syntax
  """
  defp invalid_theorem_syntax do
    member_of([
      "invalid syntax!!!",
      "theorem",
      "theorem test",
      "theorem test (",
      "theorem test (x",
      "not a theorem at all"
    ])
  end

  @doc """
  Generator for invalid proof syntax
  """
  defp invalid_proof_syntax do
    member_of([
      "invalid proof",
      "by",
      "by unknown_tactic",
      "proof without by keyword",
      "by simp [unclosed"
    ])
  end

  # ============================================================================
  # PARSER INVARIANTS
  # ============================================================================

  property "parser: valid theorems always parse successfully" do
    check all(theorem_str <- well_typed_theorem(), max_runs: 100) do
      # Should not raise
      assert {name, args, type_expr} = Parser.parse_theorem(theorem_str)
      assert is_atom(name)
      assert is_list(args)
      assert is_tuple(type_expr) or is_atom(type_expr)
    end
  end

  property "parser: parsed theorems can be formatted and reparsed" do
    check all(theorem_str <- well_typed_theorem(), max_runs: 100) do
      # Parse original
      parsed1 = Parser.parse_theorem(theorem_str)

      # Format back to string
      formatted = format_theorem(parsed1)

      # Parse again
      parsed2 = Parser.parse_theorem(formatted)

      # Should produce same result (normalize for comparison)
      assert normalize_theorem(parsed1) == normalize_theorem(parsed2)
    end
  end

  property "parser: rejects invalid theorem syntax consistently" do
    check all(invalid_str <- invalid_theorem_syntax(), max_runs: 100) do
      assert_raise ArgumentError, fn ->
        Parser.parse_theorem(invalid_str)
      end
    end
  end

  property "parser: rejects invalid proof syntax consistently" do
    check all(invalid_str <- invalid_proof_syntax(), max_runs: 100) do
      assert_raise ArgumentError, fn ->
        Parser.parse_proof(invalid_str)
      end
    end
  end

  property "parser: valid proofs always parse successfully" do
    check all(proof_str <- valid_proof(), max_runs: 100) do
      assert {tactic, args} = Parser.parse_proof(proof_str)
      assert is_atom(tactic)
      assert is_list(args)
    end
  end

  # ============================================================================
  # TYPE CHECKER INVARIANTS
  # ============================================================================

  property "type checker: well-typed theorems never produce type errors" do
    check all(theorem_str <- well_typed_theorem(), max_runs: 100) do
      parsed = Parser.parse_theorem(theorem_str)
      result = TypeChecker.check_theorem(parsed)

      assert result.valid == true
      assert result.errors == []
    end
  end

  property "type checker: deterministic (same input → same output)" do
    check all(theorem_str <- well_typed_theorem(), max_runs: 100) do
      parsed = Parser.parse_theorem(theorem_str)

      # Check multiple times
      result1 = TypeChecker.check_theorem(parsed)
      result2 = TypeChecker.check_theorem(parsed)
      result3 = TypeChecker.check_theorem(parsed)

      # All results should be identical
      assert result1 == result2
      assert result2 == result3
    end
  end

  property "type checker: unbound variables always detected" do
    check all(theorem_str <- theorem_with_unbound_var(), max_runs: 100) do
      parsed = Parser.parse_theorem(theorem_str)
      result = TypeChecker.check_theorem(parsed)

      assert result.valid == false
      assert !Enum.empty?(result.errors)
      assert Enum.any?(result.errors, &String.contains?(&1, "Unbound variable"))
    end
  end

  # ============================================================================
  # PROOF CHECKER INVARIANTS
  # ============================================================================

  property "proof checker: valid reflexivity proofs always succeed" do
    check all(theorem_str <- simple_reflexive_theorem(), max_runs: 100) do
      parsed_theorem = Parser.parse_theorem(theorem_str)
      parsed_proof = Parser.parse_proof("by refl")

      result = ProofChecker.check_proof(parsed_theorem, parsed_proof, [])

      assert result.valid == true
      assert result.errors == []
      assert result.steps == 1
    end
  end

  property "proof checker: deterministic (same input → same output)" do
    check all(theorem_str <- simple_reflexive_theorem(), max_runs: 100) do
      parsed_theorem = Parser.parse_theorem(theorem_str)
      parsed_proof = Parser.parse_proof("by refl")

      # Check multiple times
      result1 = ProofChecker.check_proof(parsed_theorem, parsed_proof, [])
      result2 = ProofChecker.check_proof(parsed_theorem, parsed_proof, [])
      result3 = ProofChecker.check_proof(parsed_theorem, parsed_proof, [])

      # All results should be identical
      assert result1 == result2
      assert result2 == result3
    end
  end

  property "proof checker: missing axioms always detected" do
    check all(
            theorem_str <- well_typed_theorem(),
            proof_axioms <- list_of(string(:alphanumeric), min_length: 1, max_length: 3),
            max_runs: 100
          ) do
      # Create proof requiring axioms
      proof_str = "by simp [#{Enum.join(proof_axioms, ", ")}]"
      parsed_theorem = Parser.parse_theorem(theorem_str)
      parsed_proof = Parser.parse_proof(proof_str)

      # Check with empty axioms (should fail)
      result = ProofChecker.check_proof(parsed_theorem, parsed_proof, [])

      assert result.valid == false
      assert Enum.any?(result.errors, &String.contains?(&1, "Missing axioms"))
    end
  end

  property "proof checker: provided axioms enable proof validation" do
    check all(
            theorem_str <- well_typed_theorem(),
            axiom_count <- integer(1..3),
            max_runs: 100
          ) do
      # Create axioms
      axioms = Enum.map(1..axiom_count, fn i -> "Nat.axiom_#{i}" end)
      proof_str = "by simp [#{Enum.join(axioms, ", ")}]"

      parsed_theorem = Parser.parse_theorem(theorem_str)
      parsed_proof = Parser.parse_proof(proof_str)

      # Check with required axioms provided
      result = ProofChecker.check_proof(parsed_theorem, parsed_proof, axioms)

      assert result.valid == true
      assert result.errors == []
      assert result.axioms_used == axioms
    end
  end

  # ============================================================================
  # END-TO-END ADAPTER INVARIANTS
  # ============================================================================

  property "adapter: valid input always produces result" do
    check all(
            theorem_str <- well_typed_theorem(),
            max_runs: 100
          ) do
      {:ok, state} = ReferenceLeanAdapter.init([])

      input = %{
        "theorem" => theorem_str,
        "proof" => "by refl"
      }

      # Should not crash
      result = ReferenceLeanAdapter.validate(input, state)

      assert {:ok, validation_result, _new_state} = result
      assert is_map(validation_result)
      assert Map.has_key?(validation_result, :status)
      assert Map.has_key?(validation_result, :confidence)
    end
  end

  property "adapter: validation is deterministic" do
    check all(theorem_str <- well_typed_theorem(), max_runs: 100) do
      {:ok, state} = ReferenceLeanAdapter.init([])

      input = %{
        "theorem" => theorem_str,
        "proof" => "by refl"
      }

      # Validate multiple times
      {:ok, result1, _} = ReferenceLeanAdapter.validate(input, state)
      {:ok, result2, _} = ReferenceLeanAdapter.validate(input, state)
      {:ok, result3, _} = ReferenceLeanAdapter.validate(input, state)

      # Status and confidence should be identical
      assert result1.status == result2.status
      assert result1.status == result3.status
      assert result1.confidence == result2.confidence
      assert result1.confidence == result3.confidence
    end
  end

  property "adapter: confidence reduces with errors" do
    check all(
            well_typed <- well_typed_theorem(),
            ill_typed <- theorem_with_unbound_var(),
            max_runs: 100
          ) do
      {:ok, state} = ReferenceLeanAdapter.init([])

      well_typed_input = %{
        "theorem" => well_typed,
        "proof" => "by refl"
      }

      ill_typed_input = %{
        "theorem" => ill_typed,
        "proof" => "by refl"
      }

      {:ok, well_typed_result, _} = ReferenceLeanAdapter.validate(well_typed_input, state)
      {:ok, ill_typed_result, _} = ReferenceLeanAdapter.validate(ill_typed_input, state)

      # Well-typed should have higher confidence
      assert well_typed_result.confidence >= ill_typed_result.confidence
    end
  end

  property "adapter: artifacts preserve input data" do
    check all(theorem_str <- well_typed_theorem(), max_runs: 100) do
      {:ok, state} = ReferenceLeanAdapter.init([])

      input = %{
        "theorem" => theorem_str,
        "proof" => "by refl"
      }

      {:ok, result, _} = ReferenceLeanAdapter.validate(input, state)

      # Artifacts should contain theorem and proof
      assert Map.has_key?(result, :artifacts)
      assert Map.has_key?(result.artifacts, :theorem)
      assert Map.has_key?(result.artifacts, :proof)
      assert is_binary(result.artifacts.theorem)
      assert is_binary(result.artifacts.proof)
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  @doc """
  Format a parsed theorem back to string representation.
  """
  defp format_theorem({name, args, type_expr}) do
    args_str = Enum.map(args, &format_arg/1) |> Enum.join(" ")
    "theorem #{name} #{args_str} : #{format_type(type_expr)}"
  end

  defp format_arg({var, type}) do
    "(#{var} : #{format_type(type)})"
  end

  defp format_type(type) when is_atom(type), do: Atom.to_string(type)

  defp format_type({:arrow, left, right}) do
    "#{format_type(left)} → #{format_type(right)}"
  end

  defp format_type({:eq, left, right}) do
    "#{format_expr(left)} = #{format_expr(right)}"
  end

  defp format_type(type), do: inspect(type)

  defp format_expr(expr) when is_atom(expr), do: Atom.to_string(expr)

  defp format_expr({:add, left, right}) do
    "#{format_expr(left)} + #{format_expr(right)}"
  end

  defp format_expr({:mul, left, right}) do
    "#{format_expr(left)} * #{format_expr(right)}"
  end

  defp format_expr(expr), do: inspect(expr)

  @doc """
  Normalize theorem representation for comparison.
  Handles minor formatting differences while preserving structure.
  """
  defp normalize_theorem({name, args, type_expr}) do
    {name, normalize_args(args), normalize_type(type_expr)}
  end

  defp normalize_args(args) do
    Enum.sort_by(args, fn {var, _type} -> Atom.to_string(var) end)
  end

  defp normalize_type(type) when is_atom(type), do: type

  defp normalize_type({:eq, left, right}) do
    {:eq, normalize_expr(left), normalize_expr(right)}
  end

  defp normalize_type({:arrow, left, right}) do
    {:arrow, normalize_type(left), normalize_type(right)}
  end

  defp normalize_type(type), do: type

  defp normalize_expr(expr) when is_atom(expr), do: expr

  defp normalize_expr({op, left, right}) when op in [:add, :mul] do
    {op, normalize_expr(left), normalize_expr(right)}
  end

  defp normalize_expr(expr), do: expr
end
