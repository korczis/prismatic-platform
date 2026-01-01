defmodule PrismaticModalities.TraitBridgeTest do
  use ExUnit.Case, async: true

  alias PrismaticModalities.TraitBridge

  describe "traits_to_profile/1" do
    test "converts trait collection to profile map" do
      # Simulate trait collection
      traits = %{}

      profile = TraitBridge.traits_to_profile(traits)

      assert is_map(profile)
    end

    test "handles empty traits" do
      profile = TraitBridge.traits_to_profile(%{})
      assert profile == %{}
    end
  end

  describe "translate_to_modalities/2" do
    test "translates traits to modality collection" do
      traits = %{}
      context = %{type: :professional}

      modalities = TraitBridge.translate_to_modalities(traits, context)

      assert is_map(modalities)
    end
  end

  describe "behavioral_description/3" do
    test "generates behavioral description" do
      traits = %{}
      context = %{}

      description = TraitBridge.behavioral_description(traits, context, name: "TestAgent")

      assert is_binary(description)
    end
  end

  describe "trait_to_modality_mapping/0" do
    test "returns trait type to modality category mapping" do
      mapping = TraitBridge.trait_to_modality_mapping()

      assert is_map(mapping)
      assert Map.has_key?(mapping, :cognitive)
      assert Map.has_key?(mapping, :emotional)
      assert Map.has_key?(mapping, :behavioral)
      assert Map.has_key?(mapping, :motivational)
    end
  end

  describe "dominant_modalities/3" do
    test "returns dominant modalities for traits" do
      traits = %{}
      context = %{}

      dominant = TraitBridge.dominant_modalities(traits, context, 5)

      assert is_list(dominant)
    end
  end

  describe "behavioral_profile/2" do
    test "calculates behavioral profile from traits" do
      traits = %{}
      context = %{}

      profile = TraitBridge.behavioral_profile(traits, context)

      assert is_map(profile)
    end
  end
end
