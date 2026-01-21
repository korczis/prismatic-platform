defmodule PrismaticTraits.TraitBehaviourTest do
  use ExUnit.Case, async: true

  # Define a test trait for testing the behaviour
  defmodule TestTrait do
    use PrismaticTraits.TraitBehaviour,
      trait_type: :test,
      category: :test_category,
      base_strength: 75,
      description: "A test trait for unit testing",
      compatible_traits: [],
      opposing_traits: [],
      influence_aspects: [:test_aspect],
      context_modifiers: %{
        test_context: %{high: 1.5, low: 0.5}
      },
      state: [
        test_level: 0.8,
        secondary_level: 0.6
      ]

    @impl true
    def handle_event(%__MODULE__{} = state, %{type: :boost}) do
      %__MODULE__{state | test_level: min(1.0, state.test_level + 0.1)}
    end

    def handle_event(%__MODULE__{} = state, _), do: state
  end

  describe "trait callbacks" do
    test "trait_type/0 returns configured type" do
      assert TestTrait.trait_type() == :test
    end

    test "category/0 returns configured category" do
      assert TestTrait.category() == :test_category
    end

    test "name/0 returns formatted name" do
      assert TestTrait.name() == "Test Category"
    end

    test "description/0 returns configured description" do
      assert TestTrait.description() == "A test trait for unit testing"
    end

    test "base_strength/0 returns configured strength" do
      assert TestTrait.base_strength() == 75
    end

    test "compatible_traits/0 returns configured list" do
      assert TestTrait.compatible_traits() == []
    end

    test "opposing_traits/0 returns configured list" do
      assert TestTrait.opposing_traits() == []
    end

    test "influence_aspects/0 returns configured aspects" do
      assert TestTrait.influence_aspects() == [:test_aspect]
    end

    test "context_modifiers/0 returns configured modifiers" do
      assert TestTrait.context_modifiers() == %{test_context: %{high: 1.5, low: 0.5}}
    end
  end

  describe "state management" do
    test "new_state/0 creates struct with default values" do
      state = TestTrait.new_state()

      assert is_struct(state, TestTrait)
      assert state.test_level == 0.8
      assert state.secondary_level == 0.6
    end

    test "handle_event/2 updates state on matching event" do
      state = TestTrait.new_state()
      updated = TestTrait.handle_event(state, %{type: :boost})

      assert updated.test_level == 0.9
      assert updated.secondary_level == 0.6
    end

    test "handle_event/2 returns unchanged state on non-matching event" do
      state = TestTrait.new_state()
      updated = TestTrait.handle_event(state, %{type: :unknown})

      assert updated == state
    end
  end

  describe "weight calculation" do
    test "calculate_weight/2 returns base weight without context" do
      state = TestTrait.new_state()
      weight = TestTrait.calculate_weight(state, %{})

      # base (0.75) * state_avg (0.7) = 0.525
      assert_in_delta weight, 0.525, 0.01
    end

    test "calculate_weight/2 applies context modifiers" do
      state = TestTrait.new_state()

      weight_high = TestTrait.calculate_weight(state, %{test_context: :high})
      weight_low = TestTrait.calculate_weight(state, %{test_context: :low})

      assert weight_high > weight_low
      assert_in_delta weight_high / weight_low, 3.0, 0.1
    end
  end

  describe "prompt generation" do
    test "prompt_instructions/1 includes state information" do
      state = TestTrait.new_state()
      instructions = TestTrait.prompt_instructions(state)

      assert is_binary(instructions)
      assert String.contains?(instructions, "Current trait state:")
      assert String.contains?(instructions, "Test level: 80.0%")
      assert String.contains?(instructions, "Secondary level: 60.0%")
    end
  end
end
