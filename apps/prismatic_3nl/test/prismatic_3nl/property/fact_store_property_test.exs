defmodule Prismatic3NL.L1Logic.FactStore.PropertyTest do
  @moduledoc """
  Property-based tests for the L1 Logic FactStore using StreamData.

  Verifies invariants for the ETS-backed fact storage system:
  - Idempotency: asserting the same fact multiple times yields the same state
  - Retraction symmetry: assert then retract returns to initial state
  - Index consistency: first-arg index always matches facts table
  - Count monotonicity: count increases on assert, decreases on retract
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic3NL.L1Logic.FactStore

  # ============================================================================
  # Generators
  # ============================================================================

  @doc """
  Generates valid predicate atoms for Prolog-style facts.
  Predicates are lowercase atoms following Prolog conventions.
  """
  defp predicate_generator do
    gen all(
          name <- string(:alphanumeric, min_length: 1, max_length: 20),
          name != ""
        ) do
      # Ensure lowercase first char for Prolog predicate convention
      first_char = name |> String.first() |> String.downcase()
      rest = String.slice(name, 1..-1//1) |> String.downcase()
      String.to_atom(first_char <> rest)
    end
  end

  @doc """
  Generates argument terms for facts.
  Supports atoms, integers, binaries, and nested lists.
  """
  defp arg_generator do
    one_of([
      # Atoms (lowercase for constants, uppercase for variables in Prolog style)
      map(string(:alphanumeric, min_length: 1, max_length: 15), fn s ->
        String.to_atom(String.downcase(s))
      end),
      # Integers
      integer(-1000..1000),
      # Strings
      string(:printable, min_length: 0, max_length: 30),
      # Nested lists (shallow)
      list_of(integer(), min_length: 0, max_length: 5)
    ])
  end

  @doc """
  Generates a list of arguments for a fact with specified arity.
  """
  defp args_generator(arity \\ nil) do
    case arity do
      nil -> list_of(arg_generator(), min_length: 0, max_length: 5)
      n when is_integer(n) and n >= 0 -> list_of(arg_generator(), length: n)
    end
  end

  @doc """
  Generates a complete fact tuple {predicate, args}.
  """
  defp fact_generator do
    gen all(
          predicate <- predicate_generator(),
          args <- args_generator()
        ) do
      {predicate, args}
    end
  end

  @doc """
  Generates a batch of facts for bulk operations.
  """
  defp fact_batch_generator(min_size \\ 1, max_size \\ 20) do
    list_of(fact_generator(), min_length: min_size, max_length: max_size)
  end

  # ============================================================================
  # Property Tests - Idempotency
  # ============================================================================

  describe "Idempotency Properties" do
    property "asserting the same fact multiple times is idempotent" do
      check all(
              predicate <- predicate_generator(),
              args <- args_generator(),
              repeat_count <- integer(2..10)
            ) do
        {:ok, store} = FactStore.start_link(max_facts: 1_000)

        # Assert the same fact multiple times
        for _ <- 1..repeat_count do
          assert :ok = FactStore.assert(store, predicate, args)
        end

        # Count should be 1 (idempotent)
        assert FactStore.count(store) == 1

        # Should exist exactly once
        facts = FactStore.get_all(store, predicate)
        assert length(facts) == 1
        assert args in facts

        GenServer.stop(store)
      end
    end

    property "idempotency holds for multiple unique facts" do
      check all(facts <- fact_batch_generator(2, 15)) do
        {:ok, store} = FactStore.start_link(max_facts: 1_000)

        # Assert each fact twice
        for {predicate, args} <- facts do
          FactStore.assert(store, predicate, args)
          FactStore.assert(store, predicate, args)
        end

        # Count should equal number of unique facts
        unique_facts = Enum.uniq(facts)
        assert FactStore.count(store) == length(unique_facts)

        GenServer.stop(store)
      end
    end
  end

  # ============================================================================
  # Property Tests - Retraction Symmetry
  # ============================================================================

  describe "Retraction Symmetry Properties" do
    property "assert then retract returns to empty state for single fact" do
      check all(
              predicate <- predicate_generator(),
              args <- args_generator()
            ) do
        {:ok, store} = FactStore.start_link(max_facts: 1_000)

        # Initial state
        assert FactStore.count(store) == 0
        refute FactStore.exists?(store, predicate, args)

        # Assert
        assert :ok = FactStore.assert(store, predicate, args)
        assert FactStore.count(store) == 1
        assert FactStore.exists?(store, predicate, args)

        # Retract
        assert :ok = FactStore.retract(store, predicate, args)
        assert FactStore.count(store) == 0
        refute FactStore.exists?(store, predicate, args)

        GenServer.stop(store)
      end
    end

    property "retraction is idempotent (multiple retracts are safe)" do
      check all(
              predicate <- predicate_generator(),
              args <- args_generator(),
              retract_count <- integer(1..5)
            ) do
        {:ok, store} = FactStore.start_link(max_facts: 1_000)

        # Assert then retract multiple times
        FactStore.assert(store, predicate, args)

        for _ <- 1..retract_count do
          assert :ok = FactStore.retract(store, predicate, args)
        end

        # Should be empty after first retract, subsequent are no-ops
        assert FactStore.count(store) == 0
        refute FactStore.exists?(store, predicate, args)

        GenServer.stop(store)
      end
    end

    property "retracting non-existent fact is a safe no-op" do
      check all(
              predicate <- predicate_generator(),
              args <- args_generator()
            ) do
        {:ok, store} = FactStore.start_link(max_facts: 1_000)

        # Retract without asserting
        assert :ok = FactStore.retract(store, predicate, args)
        assert FactStore.count(store) == 0

        GenServer.stop(store)
      end
    end

    property "assert-retract-assert cycle preserves fact" do
      check all(
              predicate <- predicate_generator(),
              args <- args_generator()
            ) do
        {:ok, store} = FactStore.start_link(max_facts: 1_000)

        # Assert -> Retract -> Assert
        FactStore.assert(store, predicate, args)
        FactStore.retract(store, predicate, args)
        FactStore.assert(store, predicate, args)

        # Fact should exist
        assert FactStore.count(store) == 1
        assert FactStore.exists?(store, predicate, args)

        GenServer.stop(store)
      end
    end
  end

  # ============================================================================
  # Property Tests - Index Consistency
  # ============================================================================

  describe "Index Consistency Properties" do
    property "first-arg index returns subset of get_all results" do
      check all(
              predicate <- predicate_generator(),
              args <- args_generator(2)
            ) do
        {:ok, store} = FactStore.start_link(max_facts: 1_000)

        # Skip if args is empty (no first arg to index)
        if length(args) > 0 do
          FactStore.assert(store, predicate, args)

          first_arg = hd(args)
          indexed_facts = FactStore.get_by_first_arg(store, predicate, first_arg)
          all_facts = FactStore.get_all(store, predicate)

          # Indexed facts should be a subset of all facts
          assert Enum.all?(indexed_facts, fn fact -> fact in all_facts end)
        end

        GenServer.stop(store)
      end
    end

    property "index consistency maintained across multiple facts with same first arg" do
      check all(
              predicate <- predicate_generator(),
              first_arg <- arg_generator(),
              second_args <- list_of(arg_generator(), min_length: 2, max_length: 5)
            ) do
        {:ok, store} = FactStore.start_link(max_facts: 1_000)

        # Assert multiple facts with same first arg
        facts =
          for second_arg <- second_args do
            args = [first_arg, second_arg]
            FactStore.assert(store, predicate, args)
            args
          end

        unique_facts = Enum.uniq(facts)

        # Get by first arg should return all facts with that first arg
        indexed_facts = FactStore.get_by_first_arg(store, predicate, first_arg)

        # All unique facts should be in indexed results
        for fact <- unique_facts do
          assert fact in indexed_facts
        end

        GenServer.stop(store)
      end
    end

    property "index is updated correctly after retraction" do
      check all(
              predicate <- predicate_generator(),
              first_arg <- arg_generator(),
              second_arg <- arg_generator()
            ) do
        {:ok, store} = FactStore.start_link(max_facts: 1_000)

        args = [first_arg, second_arg]

        # Assert and verify index
        FactStore.assert(store, predicate, args)
        assert args in FactStore.get_by_first_arg(store, predicate, first_arg)

        # Retract and verify index is updated
        FactStore.retract(store, predicate, args)
        refute args in FactStore.get_by_first_arg(store, predicate, first_arg)

        GenServer.stop(store)
      end
    end
  end

  # ============================================================================
  # Property Tests - Count Monotonicity
  # ============================================================================

  describe "Count Monotonicity Properties" do
    property "count increases by 1 on new fact assertion" do
      check all(facts <- fact_batch_generator(1, 10)) do
        {:ok, store} = FactStore.start_link(max_facts: 1_000)

        unique_facts = Enum.uniq(facts)

        for {predicate, args} <- unique_facts do
          before_count = FactStore.count(store)
          FactStore.assert(store, predicate, args)
          after_count = FactStore.count(store)

          # Count should increase by exactly 1 for new facts
          assert after_count == before_count + 1
        end

        assert FactStore.count(store) == length(unique_facts)

        GenServer.stop(store)
      end
    end

    property "count decreases by 1 on fact retraction" do
      check all(facts <- fact_batch_generator(2, 10)) do
        {:ok, store} = FactStore.start_link(max_facts: 1_000)

        unique_facts = Enum.uniq(facts)

        # Assert all facts
        for {predicate, args} <- unique_facts do
          FactStore.assert(store, predicate, args)
        end

        initial_count = FactStore.count(store)

        # Retract facts one by one
        for {{predicate, args}, idx} <- Enum.with_index(unique_facts) do
          before_count = FactStore.count(store)
          FactStore.retract(store, predicate, args)
          after_count = FactStore.count(store)

          # Count should decrease by exactly 1
          assert after_count == before_count - 1
          assert after_count == initial_count - idx - 1
        end

        assert FactStore.count(store) == 0

        GenServer.stop(store)
      end
    end

    property "count is non-negative invariant" do
      check all(
              facts <- fact_batch_generator(1, 10),
              extra_retracts <- integer(0..5)
            ) do
        {:ok, store} = FactStore.start_link(max_facts: 1_000)

        # Assert facts
        for {predicate, args} <- facts do
          FactStore.assert(store, predicate, args)
        end

        # Retract all facts plus extra retracts
        for {predicate, args} <- facts do
          FactStore.retract(store, predicate, args)
        end

        # Extra retracts on already retracted facts
        for _ <- 1..extra_retracts do
          {predicate, args} = Enum.random(facts)
          FactStore.retract(store, predicate, args)
        end

        # Count should never go negative
        assert FactStore.count(store) >= 0

        GenServer.stop(store)
      end
    end
  end

  # ============================================================================
  # Property Tests - Statistics Consistency
  # ============================================================================

  describe "Statistics Consistency Properties" do
    property "stats.fact_count matches count()" do
      check all(facts <- fact_batch_generator(0, 15)) do
        {:ok, store} = FactStore.start_link(max_facts: 1_000)

        for {predicate, args} <- facts do
          FactStore.assert(store, predicate, args)
        end

        stats = FactStore.stats(store)
        count = FactStore.count(store)

        assert stats.fact_count == count

        GenServer.stop(store)
      end
    end

    property "predicate_count matches number of unique predicates" do
      check all(facts <- fact_batch_generator(1, 20)) do
        {:ok, store} = FactStore.start_link(max_facts: 1_000)

        for {predicate, args} <- facts do
          FactStore.assert(store, predicate, args)
        end

        stats = FactStore.stats(store)
        unique_predicates = facts |> Enum.map(fn {p, _} -> p end) |> Enum.uniq()

        assert stats.predicate_count == length(unique_predicates)

        GenServer.stop(store)
      end
    end

    property "per-predicate counts sum to total count" do
      check all(facts <- fact_batch_generator(1, 20)) do
        {:ok, store} = FactStore.start_link(max_facts: 1_000)

        for {predicate, args} <- facts do
          FactStore.assert(store, predicate, args)
        end

        stats = FactStore.stats(store)
        sum_of_predicate_counts = stats.predicates |> Map.values() |> Enum.sum()

        assert sum_of_predicate_counts == stats.fact_count

        GenServer.stop(store)
      end
    end

    property "utilization is fact_count / max_facts" do
      check all(
              facts <- fact_batch_generator(1, 50),
              max_facts <- integer(100..500)
            ) do
        {:ok, store} = FactStore.start_link(max_facts: max_facts)

        for {predicate, args} <- facts do
          FactStore.assert(store, predicate, args)
        end

        stats = FactStore.stats(store)
        expected_utilization = stats.fact_count / max_facts

        # Allow for floating point comparison
        assert_in_delta stats.utilization, expected_utilization, 0.0001

        GenServer.stop(store)
      end
    end
  end

  # ============================================================================
  # Property Tests - Export Consistency
  # ============================================================================

  describe "Export Consistency Properties" do
    property "export contains all asserted facts" do
      check all(
              predicate <- predicate_generator(),
              args <- args_generator(2)
            ) do
        {:ok, store} = FactStore.start_link(max_facts: 1_000)

        FactStore.assert(store, predicate, args)

        export = FactStore.export(store)

        # Export should contain the predicate name
        assert String.contains?(export, Atom.to_string(predicate))
        # Export should end with a period (Prolog syntax)
        if String.length(export) > 0 do
          assert String.contains?(export, ".")
        end

        GenServer.stop(store)
      end
    end

    property "export is empty string for empty store" do
      check all(_ <- constant(nil)) do
        {:ok, store} = FactStore.start_link(max_facts: 1_000)

        export = FactStore.export(store)
        assert export == ""

        GenServer.stop(store)
      end
    end
  end

  # ============================================================================
  # Property Tests - Clear Operation
  # ============================================================================

  describe "Clear Operation Properties" do
    property "clear removes all facts" do
      check all(facts <- fact_batch_generator(1, 30)) do
        {:ok, store} = FactStore.start_link(max_facts: 1_000)

        for {predicate, args} <- facts do
          FactStore.assert(store, predicate, args)
        end

        assert FactStore.count(store) > 0

        :ok = FactStore.clear(store)

        assert FactStore.count(store) == 0
        stats = FactStore.stats(store)
        assert stats.predicate_count == 0
        assert stats.predicates == %{}

        GenServer.stop(store)
      end
    end

    property "clear followed by assert works correctly" do
      check all(
              initial_facts <- fact_batch_generator(1, 10),
              new_facts <- fact_batch_generator(1, 10)
            ) do
        {:ok, store} = FactStore.start_link(max_facts: 1_000)

        # Initial facts
        for {predicate, args} <- initial_facts do
          FactStore.assert(store, predicate, args)
        end

        # Clear
        FactStore.clear(store)

        # New facts
        for {predicate, args} <- new_facts do
          FactStore.assert(store, predicate, args)
        end

        unique_new_facts = Enum.uniq(new_facts)
        assert FactStore.count(store) == length(unique_new_facts)

        GenServer.stop(store)
      end
    end
  end

  # ============================================================================
  # Property Tests - Max Facts Limit
  # ============================================================================

  describe "Max Facts Limit Properties" do
    property "max_facts limit is enforced" do
      check all(
              max_facts <- integer(5..20),
              extra_facts <- integer(1..10)
            ) do
        {:ok, store} = FactStore.start_link(max_facts: max_facts)

        # Fill to max
        results =
          for i <- 1..(max_facts + extra_facts) do
            FactStore.assert(store, :item, [i])
          end

        # First max_facts should succeed
        successful = Enum.count(results, fn r -> r == :ok end)
        failed = Enum.count(results, fn r -> r == {:error, :max_facts_exceeded} end)

        assert successful == max_facts
        assert failed == extra_facts
        assert FactStore.count(store) == max_facts

        GenServer.stop(store)
      end
    end
  end
end
