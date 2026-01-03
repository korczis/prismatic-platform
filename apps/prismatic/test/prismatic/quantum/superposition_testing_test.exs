defmodule Prismatic.Quantum.SuperpositionTestingTest do
  @moduledoc """
  GENERATION 19 SUPERPOSITION TESTING TEST SUITE

  Validates parallel state validation and optimal collapse capabilities.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Quantum.SuperpositionTesting

  @moduletag :gen19_quantum

  setup do
    start_supervised!(SuperpositionTesting)
    :ok
  end

  describe "create_superposition/2" do
    test "creates superposition of multiple states" do
      states = [
        %{config: :a, value: 1},
        %{config: :b, value: 2},
        %{config: :c, value: 3}
      ]

      {:ok, superposition_id} = SuperpositionTesting.create_superposition(states)

      assert is_binary(superposition_id)
      assert String.starts_with?(superposition_id, "superpos-")
    end

    test "creates superposition with metadata" do
      states = [%{v: 1}, %{v: 2}]
      metadata = %{source: :test}

      {:ok, superposition_id} = SuperpositionTesting.create_superposition(states, metadata)

      {:ok, superposition} = SuperpositionTesting.get_superposition(superposition_id)
      assert superposition.metadata.source == :test
    end

    test "rejects empty state list" do
      assert {:error, :empty_states} = SuperpositionTesting.create_superposition([])
    end
  end

  describe "validate_all/2" do
    test "validates all states in parallel" do
      states = [
        %{value: 10},
        %{value: 20},
        %{value: 30}
      ]

      {:ok, superposition_id} = SuperpositionTesting.create_superposition(states)

      validator = fn state -> state.value > 0 end

      {:ok, results} = SuperpositionTesting.validate_all(superposition_id, validator)

      assert length(results) == 3
      assert Enum.all?(results, & &1.valid)
    end

    test "correctly identifies invalid states" do
      states = [
        %{value: 10},
        # Invalid
        %{value: -5},
        %{value: 30}
      ]

      {:ok, superposition_id} = SuperpositionTesting.create_superposition(states)

      validator = fn state -> state.value > 0 end

      {:ok, results} = SuperpositionTesting.validate_all(superposition_id, validator)

      assert length(results) == 3

      valid_count = Enum.count(results, & &1.valid)
      assert valid_count == 2

      invalid = Enum.find(results, fn r -> not r.valid end)
      assert invalid.state.value == -5
    end

    test "handles validation errors gracefully" do
      states = [%{value: 10}, %{value: nil}]

      {:ok, superposition_id} = SuperpositionTesting.create_superposition(states)

      # Validator that crashes on nil
      validator = fn state ->
        if state.value == nil, do: raise("nil value"), else: true
      end

      {:ok, results} = SuperpositionTesting.validate_all(superposition_id, validator)

      assert length(results) == 2
      valid_count = Enum.count(results, & &1.valid)
      assert valid_count == 1
    end
  end

  describe "assert_all_valid/2" do
    test "returns :all_valid when all states pass" do
      states = [%{ok: true}, %{ok: true}, %{ok: true}]

      {:ok, superposition_id} = SuperpositionTesting.create_superposition(states)

      assert {:ok, :all_valid} =
               SuperpositionTesting.assert_all_valid(superposition_id, fn _ -> true end)
    end

    test "returns :some_invalid with indices when some fail" do
      states = [
        # valid
        %{value: 1},
        # invalid
        %{value: 0},
        # valid
        %{value: 2},
        # invalid
        %{value: 0}
      ]

      {:ok, superposition_id} = SuperpositionTesting.create_superposition(states)

      condition = fn state -> state.value > 0 end

      {:ok, :some_invalid, invalid_indices} =
        SuperpositionTesting.assert_all_valid(superposition_id, condition)

      assert 1 in invalid_indices
      assert 3 in invalid_indices
      assert length(invalid_indices) == 2
    end
  end

  describe "collapse_to_optimal/2" do
    test "collapses to highest fitness state" do
      states = [
        %{quality: 70},
        # Best
        %{quality: 95},
        %{quality: 80}
      ]

      {:ok, superposition_id} = SuperpositionTesting.create_superposition(states)

      fitness_fn = fn state -> state.quality end

      {:ok, optimal} = SuperpositionTesting.collapse_to_optimal(superposition_id, fitness_fn)

      assert optimal.quality == 95
    end

    test "marks superposition as collapsed" do
      states = [%{v: 1}, %{v: 2}]

      {:ok, superposition_id} = SuperpositionTesting.create_superposition(states)

      {:ok, _optimal} =
        SuperpositionTesting.collapse_to_optimal(superposition_id, fn s -> s.v end)

      {:ok, superposition} = SuperpositionTesting.get_superposition(superposition_id)
      assert superposition.collapsed == true
    end

    test "returns cached result for already collapsed superposition" do
      states = [%{v: 1}, %{v: 3}, %{v: 2}]

      {:ok, superposition_id} = SuperpositionTesting.create_superposition(states)

      {:ok, optimal1} =
        SuperpositionTesting.collapse_to_optimal(superposition_id, fn s -> s.v end)

      {:ok, optimal2} =
        SuperpositionTesting.collapse_to_optimal(superposition_id, fn s -> s.v end)

      assert optimal1 == optimal2
    end
  end

  describe "collapse_to_first_valid/2" do
    test "returns first valid state" do
      states = [
        %{valid: false, order: 1},
        %{valid: false, order: 2},
        # First valid
        %{valid: true, order: 3},
        %{valid: true, order: 4}
      ]

      {:ok, superposition_id} = SuperpositionTesting.create_superposition(states)

      validator = fn state -> state.valid end

      {:ok, first_valid} =
        SuperpositionTesting.collapse_to_first_valid(superposition_id, validator)

      assert first_valid.order == 3
    end

    test "returns error when no valid states" do
      states = [%{valid: false}, %{valid: false}]

      {:ok, superposition_id} = SuperpositionTesting.create_superposition(states)

      validator = fn state -> state.valid end

      assert {:error, :no_valid_states} =
               SuperpositionTesting.collapse_to_first_valid(superposition_id, validator)
    end
  end

  describe "get_superposition/1" do
    test "returns superposition details" do
      states = [%{a: 1}, %{b: 2}]

      {:ok, superposition_id} = SuperpositionTesting.create_superposition(states)

      {:ok, superposition} = SuperpositionTesting.get_superposition(superposition_id)

      assert superposition.id == superposition_id
      assert length(superposition.states) == 2
      assert superposition.collapsed == false
    end

    test "returns error for non-existent superposition" do
      assert {:error, :not_found} = SuperpositionTesting.get_superposition("non-existent")
    end
  end

  describe "delete_superposition/1" do
    test "deletes existing superposition" do
      {:ok, superposition_id} = SuperpositionTesting.create_superposition([%{v: 1}])

      assert :ok = SuperpositionTesting.delete_superposition(superposition_id)
      assert {:error, :not_found} = SuperpositionTesting.get_superposition(superposition_id)
    end

    test "returns error for non-existent superposition" do
      assert {:error, :not_found} = SuperpositionTesting.delete_superposition("non-existent")
    end
  end

  describe "get_stats/0" do
    test "returns comprehensive statistics" do
      {:ok, stats} = SuperpositionTesting.get_stats()

      assert is_binary(stats.testing_id)
      assert %DateTime{} = stats.started_at
      assert is_integer(stats.uptime_seconds)
      assert is_integer(stats.active_superpositions)
      assert is_integer(stats.total_validations)
      assert is_integer(stats.total_collapses)
      assert is_integer(stats.optimal_selections)
    end
  end

  describe "property_test/3" do
    test "runs full property test workflow" do
      states = [
        %{quality: 80, valid: true},
        %{quality: 95, valid: true},
        %{quality: 60, valid: true}
      ]

      validator = fn s -> s.valid end
      fitness_fn = fn s -> s.quality end

      {:ok, result} = SuperpositionTesting.property_test(states, validator, fitness_fn)

      assert is_binary(result.superposition_id)
      assert length(result.validation_results) == 3
      assert result.all_valid == true
      assert result.optimal_state.quality == 95
    end
  end
end
