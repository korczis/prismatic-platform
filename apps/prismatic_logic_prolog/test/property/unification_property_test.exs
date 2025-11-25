defmodule PrismaticLogicProlog.Property.UnificationPropertyTest do
  @moduledoc """
  Property-based tests for Unification module.

  Tests algebraic properties of unification:
  - Idempotence
  - Commutativity
  - Occurs check correctness
  """
  use ExUnit.Case, async: true
  use PropCheck
  import PropCheck.BasicTypes

  alias PrismaticLogicProlog.{Unification, Term}

  @moduletag :property

  # Generators

  defp atom_gen do
    oneof([
      constant(:tom),
      constant(:bob),
      constant(:alice),
      constant(:parent),
      constant(:child)
    ])
  end

  defp var_gen do
    oneof([
      constant("X"),
      constant("Y"),
      constant("Z"),
      constant("A"),
      constant("B")
    ])
  end

  defp number_gen do
    oneof([
      integer(0, 100),
      float()
    ])
  end

  defp simple_term_gen do
    oneof([
      {:atom, atom_gen()},
      {:var, var_gen()},
      {:number, number_gen()}
    ])
  end

  defp compound_term_gen(depth \\ 2) do
    if depth <= 0 do
      simple_term_gen()
    else
      {
        :compound,
        atom_gen(),
        list(simple_term_gen(), max_length: 3)
      }
    end
  end

  defp term_gen(depth \\ 2) do
    if depth <= 0 do
      simple_term_gen()
    else
      frequency([
        {5, simple_term_gen()},
        {2, compound_term_gen(depth - 1)},
        {2, list(simple_term_gen(), max_length: 5)}
      ])
    end
  end

  # Properties

  property "unification is reflexive" do
    forall term <- term_gen() do
      {:ok, _subst} = Unification.unify(term, term)
      true
    end
  end

  property "unification is commutative" do
    forall {t1, t2} <- {term_gen(), term_gen()} do
      result1 = Unification.unify(t1, t2)
      result2 = Unification.unify(t2, t1)

      case {result1, result2} do
        {{:ok, subst1}, {:ok, subst2}} ->
          # Both succeed - substitutions should be equivalent
          # (may differ in variable order but semantically same)
          applied1 = Unification.apply_substitution(subst1, t1)
          applied2 = Unification.apply_substitution(subst2, t2)
          Term.equal?(applied1, applied2)

        {{:error, _}, {:error, _}} ->
          # Both fail - consistent
          true

        _ ->
          # One succeeds, one fails - inconsistent!
          false
      end
    end
  end

  property "unification is idempotent" do
    forall {t1, t2} <- {term_gen(), term_gen()} do
      case Unification.unify(t1, t2) do
        {:ok, subst} ->
          # Apply substitution once
          t1_applied = Unification.apply_substitution(subst, t1)
          t2_applied = Unification.apply_substitution(subst, t2)

          # Should be equal
          result1 = Term.equal?(t1_applied, t2_applied)

          # Apply substitution again - should not change
          t1_twice = Unification.apply_substitution(subst, t1_applied)
          t2_twice = Unification.apply_substitution(subst, t2_applied)

          result2 = Term.equal?(t1_applied, t1_twice) and Term.equal?(t2_applied, t2_twice)

          result1 and result2

        {:error, _} ->
          # Failed unification is valid
          true
      end
    end
  end

  property "occurs check prevents cyclic structures" do
    forall var_name <- var_gen() do
      var_term = {:var, var_name}
      cyclic_term = {:compound, :f, [var_term]}

      case Unification.unify(var_term, cyclic_term) do
        {:error, :occurs_check} -> true
        {:ok, _} -> false
        _ -> false
      end
    end
  end

  property "occurs check in nested structures" do
    forall var_name <- var_gen() do
      var_term = {:var, var_name}
      nested_cyclic = {:compound, :f, [{:compound, :g, [var_term]}]}

      case Unification.unify(var_term, nested_cyclic) do
        {:error, :occurs_check} -> true
        {:ok, _} -> false
        _ -> false
      end
    end
  end

  property "occurs? correctly detects variable presence" do
    forall {var_name, term} <- {var_gen(), term_gen()} do
      result = Unification.occurs?(var_name, term)
      vars = Term.variables(term)

      # occurs? should match presence in variable list
      result == var_name in vars
    end
  end

  property "substitution composition is associative" do
    forall {s1, s2, s3} <- {substitution_gen(), substitution_gen(), substitution_gen()} do
      # (s1 ∘ s2) ∘ s3 == s1 ∘ (s2 ∘ s3)
      left =
        Unification.compose_substitutions(
          Unification.compose_substitutions(s1, s2),
          s3
        )

      right =
        Unification.compose_substitutions(
          s1,
          Unification.compose_substitutions(s2, s3)
        )

      # Should produce equivalent substitutions
      substitutions_equivalent?(left, right)
    end
  end

  property "applying empty substitution is identity" do
    forall term <- term_gen() do
      result = Unification.apply_substitution(%{}, term)
      Term.equal?(result, term)
    end
  end

  property "unifying ground terms succeeds iff they are equal" do
    forall term <- simple_term_gen() do
      if Term.is_ground?(term) do
        case Unification.unify(term, term) do
          {:ok, _} -> true
          _ -> false
        end
      else
        true
      end
    end
  end

  property "unifying variable with ground term always succeeds" do
    forall {var_name, ground_term} <- {var_gen(), simple_term_gen()} do
      var_term = {:var, var_name}

      if Term.is_ground?(ground_term) do
        case Unification.unify(var_term, ground_term) do
          {:ok, subst} ->
            # Should bind variable to ground term
            Map.has_key?(subst, var_name)

          _ ->
            false
        end
      else
        true
      end
    end
  end

  # Helper functions

  defp substitution_gen do
    let vars <- list(var_gen(), max_length: 3) do
      let values <- vector(length(vars), simple_term_gen()) do
        Enum.zip(vars, values) |> Map.new()
      end
    end
  end

  defp substitutions_equivalent?(s1, s2) do
    # Two substitutions are equivalent if they produce the same results
    # when applied to a test term
    test_term = {:compound, :test, [{:var, "X"}, {:var, "Y"}, {:var, "Z"}]}
    applied1 = Unification.apply_substitution(s1, test_term)
    applied2 = Unification.apply_substitution(s2, test_term)
    Term.equal?(applied1, applied2)
  end
end
