defmodule PrismaticModalities.ManagerTest do
  use ExUnit.Case, async: true

  alias PrismaticModalities.Manager

  describe "new/1" do
    test "creates empty modality collection" do
      collection = Manager.new()
      assert collection == %{}
    end

    test "creates collection with modalities" do
      collection = Manager.new([])
      assert is_map(collection)
    end
  end

  describe "from_traits/2" do
    test "creates modality collection from trait profile" do
      trait_profile = %{
        analytical_rigor: 0.8,
        verbal_fluency: 0.7,
        creativity: 0.6
      }

      collection = Manager.from_traits(trait_profile)

      assert is_map(collection)
    end

    test "creates empty collection from empty trait profile" do
      collection = Manager.from_traits(%{})
      assert is_map(collection)
    end
  end

  describe "behavioral_profile/1" do
    test "calculates behavioral profile from collection" do
      collection = Manager.new()
      profile = Manager.behavioral_profile(collection)

      assert is_map(profile)
      assert Map.has_key?(profile, :verbal_communication)
      assert Map.has_key?(profile, :cognitive_expression)
      assert Map.has_key?(profile, :emotional_expression)
    end
  end

  describe "stats/1" do
    test "returns statistics for collection" do
      collection = Manager.new()
      stats = Manager.stats(collection)

      assert is_map(stats)
      assert Map.has_key?(stats, :total_modalities)
      assert Map.has_key?(stats, :by_category)
      assert Map.has_key?(stats, :average_expression)
    end
  end

  describe "dominant_modality/1" do
    test "returns nil for empty collection" do
      collection = Manager.new()
      assert Manager.dominant_modality(collection) == nil
    end
  end

  describe "to_behavioral_prompt/2" do
    test "generates minimal format prompt" do
      collection = Manager.new()
      prompt = Manager.to_behavioral_prompt(collection, format: :minimal, name: "TestAgent")

      assert is_binary(prompt)
      assert String.contains?(prompt, "TestAgent")
    end

    test "generates detailed format prompt" do
      collection = Manager.new()
      prompt = Manager.to_behavioral_prompt(collection, format: :detailed, name: "TestAgent")

      assert is_binary(prompt)
    end
  end
end
