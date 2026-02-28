defmodule PrismaticTraits.ManagerTest do
  use ExUnit.Case, async: true

  alias PrismaticTraits.Manager

  # Test traits
  defmodule TraitA do
    use PrismaticTraits.TraitBehaviour,
      trait_type: :cognitive,
      category: :analytical,
      base_strength: 80,
      compatible_traits: [],
      opposing_traits: [],
      state: [level: 0.8]

    @impl true
    def handle_event(%__MODULE__{} = state, %{type: :boost}) do
      %__MODULE__{state | level: min(1.0, state.level + 0.1)}
    end

    def handle_event(%__MODULE__{} = state, _), do: state
  end

  defmodule TraitB do
    use PrismaticTraits.TraitBehaviour,
      trait_type: :emotional,
      category: :calm,
      base_strength: 70,
      compatible_traits: [TraitA],
      opposing_traits: [],
      state: [serenity: 0.7]
  end

  describe "new/1" do
    test "creates trait collection from list" do
      traits =
        Manager.new([
          {TraitA, TraitA.new_state()},
          {TraitB, TraitB.new_state()}
        ])

      assert map_size(traits) == 2
      assert Map.has_key?(traits, TraitA)
      assert Map.has_key?(traits, TraitB)
    end

    test "creates empty collection" do
      traits = Manager.new([])
      assert traits == %{}
    end
  end

  describe "add_trait/3" do
    test "adds trait with default state" do
      traits = Manager.new([])
      updated = Manager.add_trait(traits, TraitA)

      assert Map.has_key?(updated, TraitA)
      assert updated[TraitA].level == 0.8
    end

    test "adds trait with custom state" do
      traits = Manager.new([])
      updated = Manager.add_trait(traits, TraitA, %{level: 0.5})

      assert updated[TraitA] == %{level: 0.5}
    end
  end

  describe "remove_trait/2" do
    test "removes trait from collection" do
      traits =
        Manager.new([
          {TraitA, TraitA.new_state()},
          {TraitB, TraitB.new_state()}
        ])

      updated = Manager.remove_trait(traits, TraitA)

      refute Map.has_key?(updated, TraitA)
      assert Map.has_key?(updated, TraitB)
    end
  end

  describe "update_trait/3" do
    test "updates existing trait state" do
      traits = Manager.new([{TraitA, TraitA.new_state()}])
      updated = Manager.update_trait(traits, TraitA, %{level: 0.9})

      assert updated[TraitA] == %{level: 0.9}
    end

    test "ignores non-existent trait" do
      traits = Manager.new([])
      updated = Manager.update_trait(traits, TraitA, %{level: 0.9})

      assert updated == traits
    end
  end

  describe "process_event/2" do
    test "processes event through all traits" do
      traits =
        Manager.new([
          {TraitA, TraitA.new_state()},
          {TraitB, TraitB.new_state()}
        ])

      updated = Manager.process_event(traits, %{type: :boost})

      # TraitA should be boosted
      assert updated[TraitA].level == 0.9
      # TraitB should be unchanged
      assert updated[TraitB].serenity == 0.7
    end
  end

  describe "calculate_weights/2" do
    test "calculates weights for all traits" do
      traits =
        Manager.new([
          {TraitA, TraitA.new_state()},
          {TraitB, TraitB.new_state()}
        ])

      weights = Manager.calculate_weights(traits, %{})

      assert is_map(weights)
      assert Map.has_key?(weights, TraitA)
      assert Map.has_key?(weights, TraitB)
      assert is_float(weights[TraitA])
      assert is_float(weights[TraitB])
    end
  end

  describe "to_system_message/3" do
    test "generates default system message" do
      traits =
        Manager.new([
          {TraitA, TraitA.new_state()},
          {TraitB, TraitB.new_state()}
        ])

      message = Manager.to_system_message(traits, %{}, name: "TestBot")

      assert is_binary(message)
      assert String.contains?(message, "TestBot")
      assert String.contains?(message, "personality traits")
    end

    test "generates minimal system message" do
      traits = Manager.new([{TraitA, TraitA.new_state()}])

      message = Manager.to_system_message(traits, %{}, name: "Bot", format: :minimal)

      assert String.contains?(message, "Bot")
      assert String.contains?(message, "Analytical")
    end
  end

  describe "dominant_trait/2" do
    test "returns highest weighted trait" do
      traits =
        Manager.new([
          {TraitA, TraitA.new_state()},
          {TraitB, TraitB.new_state()}
        ])

      {module, weight} = Manager.dominant_trait(traits, %{})

      assert module in [TraitA, TraitB]
      assert is_float(weight)
    end
  end

  describe "filter_by_type/2" do
    test "filters traits by type" do
      traits =
        Manager.new([
          {TraitA, TraitA.new_state()},
          {TraitB, TraitB.new_state()}
        ])

      cognitive = Manager.filter_by_type(traits, :cognitive)
      emotional = Manager.filter_by_type(traits, :emotional)

      assert Map.has_key?(cognitive, TraitA)
      refute Map.has_key?(cognitive, TraitB)
      assert Map.has_key?(emotional, TraitB)
      refute Map.has_key?(emotional, TraitA)
    end
  end

  describe "stats/1" do
    test "returns collection statistics" do
      traits =
        Manager.new([
          {TraitA, TraitA.new_state()},
          {TraitB, TraitB.new_state()}
        ])

      stats = Manager.stats(traits)

      assert stats.total_traits == 2
      assert stats.by_type[:cognitive] == 1
      assert stats.by_type[:emotional] == 1
      assert TraitA in stats.trait_modules
      assert TraitB in stats.trait_modules
    end
  end
end
