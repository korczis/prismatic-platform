defmodule PrismaticEvil.ConfigTest do
  @moduledoc """
  Tests for the PrismaticEvil.Config module - data-driven pattern loading.
  """
  use ExUnit.Case, async: true

  alias PrismaticEvil.Config

  describe "cognitive_biases/0" do
    test "returns list of bias definitions" do
      biases = Config.cognitive_biases()

      assert is_list(biases)
      # Should have biases from the JSON file
      assert length(biases) > 0
    end

    test "bias definitions have required fields" do
      biases = Config.cognitive_biases()

      for bias <- Enum.take(biases, 5) do
        assert Map.has_key?(bias, :id)
        assert Map.has_key?(bias, :name)
        assert Map.has_key?(bias, :category)
        assert Map.has_key?(bias, :description)
      end
    end

    test "bias definitions include exploitation vectors" do
      biases = Config.cognitive_biases()

      for bias <- Enum.take(biases, 5) do
        if Map.has_key?(bias, :exploitation_vectors) do
          assert is_list(bias.exploitation_vectors)
        end
      end
    end

    test "bias definitions include linguistic patterns" do
      biases = Config.cognitive_biases()

      biases_with_patterns = Enum.filter(biases, &Map.has_key?(&1, :linguistic_patterns))

      for bias <- Enum.take(biases_with_patterns, 3) do
        assert is_list(bias.linguistic_patterns)
      end
    end
  end

  describe "get_bias/1" do
    test "returns specific bias by ID" do
      bias = Config.get_bias("confirmation_bias")

      if bias do
        assert bias.id == "confirmation_bias"
        assert is_binary(bias.name)
      end
    end

    test "returns nil for unknown bias" do
      bias = Config.get_bias("nonexistent_bias_xyz")

      assert bias == nil
    end
  end

  describe "biases_by_category/1" do
    test "filters biases by category" do
      biases = Config.biases_by_category("belief_perseverance")

      for bias <- biases do
        assert bias.category == "belief_perseverance"
      end
    end

    test "returns empty list for unknown category" do
      biases = Config.biases_by_category("nonexistent_category")

      assert biases == []
    end
  end

  describe "manipulation_techniques/0" do
    test "returns list of technique definitions" do
      techniques = Config.manipulation_techniques()

      assert is_list(techniques)
    end

    test "technique definitions have required fields" do
      techniques = Config.manipulation_techniques()

      for tech <- Enum.take(techniques, 5) do
        assert Map.has_key?(tech, :id)
        assert Map.has_key?(tech, :name)
        assert Map.has_key?(tech, :category)
      end
    end

    test "technique definitions include attack sequences" do
      techniques = Config.manipulation_techniques()

      techniques_with_sequences = Enum.filter(techniques, &Map.has_key?(&1, :attack_sequence))

      for tech <- Enum.take(techniques_with_sequences, 3) do
        assert is_list(tech.attack_sequence)
      end
    end
  end

  describe "get_technique/1" do
    test "returns specific technique by ID" do
      technique = Config.get_technique("foot_in_door")

      if technique do
        assert technique.id == "foot_in_door"
      end
    end

    test "returns nil for unknown technique" do
      technique = Config.get_technique("nonexistent_technique")

      assert technique == nil
    end
  end

  describe "techniques_by_category/1" do
    test "filters techniques by category" do
      techniques = Config.techniques_by_category("commitment_consistency")

      for tech <- techniques do
        assert tech.category == "commitment_consistency"
      end
    end
  end

  describe "deception_patterns/0" do
    test "returns list of pattern definitions" do
      patterns = Config.deception_patterns()

      assert is_list(patterns)
    end

    test "pattern definitions have required fields" do
      patterns = Config.deception_patterns()

      for pattern <- Enum.take(patterns, 5) do
        assert Map.has_key?(pattern, :id)
        assert Map.has_key?(pattern, :name)
        assert Map.has_key?(pattern, :category)
      end
    end

    test "pattern definitions include linguistic markers" do
      patterns = Config.deception_patterns()

      patterns_with_markers = Enum.filter(patterns, &Map.has_key?(&1, :linguistic_markers))

      for pattern <- Enum.take(patterns_with_markers, 3) do
        assert is_map(pattern.linguistic_markers)
      end
    end
  end

  describe "get_pattern/1" do
    test "returns specific pattern by ID" do
      pattern = Config.get_pattern("fabrication")

      if pattern do
        assert pattern.id == "fabrication"
      end
    end

    test "returns nil for unknown pattern" do
      pattern = Config.get_pattern("nonexistent_pattern")

      assert pattern == nil
    end
  end

  describe "all_linguistic_patterns/0" do
    test "returns aggregated patterns map" do
      patterns = Config.all_linguistic_patterns()

      assert is_map(patterns)
    end

    test "patterns are grouped by source" do
      patterns = Config.all_linguistic_patterns()

      for {key, values} <- patterns do
        assert is_binary(key), "pattern key must be a string, got: #{inspect(key)}"
        assert is_list(values)
      end
    end
  end

  describe "categories/0" do
    test "returns category metadata" do
      categories = Config.categories()

      assert is_map(categories)
      assert Map.has_key?(categories, :biases)
      assert Map.has_key?(categories, :techniques)
      assert Map.has_key?(categories, :patterns)
    end
  end

  describe "app_config/0" do
    test "returns application configuration" do
      config = Config.app_config()

      assert is_list(config)
      assert Keyword.has_key?(config, :analysis_depth)
      assert Keyword.has_key?(config, :confidence_threshold)
    end

    test "includes default values" do
      config = Config.app_config()

      assert config[:analysis_depth] in [:surface, :standard, :deep]
      assert is_number(config[:confidence_threshold])
    end
  end

  describe "integration_config/0" do
    test "returns integration configuration map" do
      config = Config.integration_config()

      assert is_map(config)
      assert Map.has_key?(config, :bifurcation)
      assert Map.has_key?(config, :epistemic)
      assert Map.has_key?(config, :audit)
    end

    test "integration entries have enabled flag" do
      config = Config.integration_config()

      for {_key, entry} <- config do
        assert Map.has_key?(entry, :enabled)
        assert is_boolean(entry.enabled)
      end
    end
  end

  describe "severity_weights/0" do
    test "returns severity weight map" do
      weights = Config.severity_weights()

      assert is_map(weights)
    end

    test "weights are floats between 0 and 1" do
      weights = Config.severity_weights()

      for {_key, weight} <- weights do
        assert is_float(weight)
        assert weight >= 0.0 and weight <= 1.0
      end
    end
  end

  describe "detection_difficulties/0" do
    test "returns detection difficulty map" do
      difficulties = Config.detection_difficulties()

      assert is_map(difficulties)
    end

    test "difficulties are floats between 0 and 1" do
      difficulties = Config.detection_difficulties()

      for {_key, difficulty} <- difficulties do
        assert is_number(difficulty)
        assert difficulty >= 0.0 and difficulty <= 1.0
      end
    end
  end
end
