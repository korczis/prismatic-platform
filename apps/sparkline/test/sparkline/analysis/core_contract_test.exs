defmodule Sparkline.Analysis.CoreContractTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Sparkline.Analysis.{CoreContract, CoreEngine}

  describe "CoreContract.CoreAnalysisInput" do
    test "validates required fields" do
      valid_input = %{
        content: "Test content for analysis",
        platform: "x",
        deterministic_seed: 12_345
      }

      assert {:ok, _} = CoreContract.validate_input(valid_input)
    end

    test "rejects missing required fields" do
      invalid_input = %{platform: "x"}

      assert {:error, errors} = CoreContract.validate_input(invalid_input)
      assert errors[:content]
      assert errors[:deterministic_seed]
    end

    test "validates platform enum" do
      invalid = %{
        content: "Test",
        platform: "invalid_platform",
        deterministic_seed: 123
      }

      assert {:error, errors} = CoreContract.validate_input(invalid)
      assert errors[:platform]
    end

    test "validates content length limits" do
      long_content = String.duplicate("a", 10_001)

      invalid = %{
        content: long_content,
        platform: "x",
        deterministic_seed: 123
      }

      assert {:error, errors} = CoreContract.validate_input(invalid)
      assert errors[:content]
    end

    test "validates optional fields with constraints" do
      input = %{
        content: "Test",
        platform: "x",
        deterministic_seed: 123,
        # Too low
        simulation_iterations: 50,
        # Too high
        counterfactual_depth: 10
      }

      assert {:error, errors} = CoreContract.validate_input(input)
      assert errors[:simulation_iterations]
      assert errors[:counterfactual_depth]
    end
  end

  describe "JSON Schema validation" do
    test "input schema is valid JSON Schema" do
      schema = CoreContract.input_schema()

      assert schema["$schema"] == "http://json-schema.org/draft-07/schema#"
      assert schema["type"] == "object"
      assert "content" in schema["required"]
      assert "platform" in schema["required"]
      assert "deterministic_seed" in schema["required"]
    end

    test "result schema is valid JSON Schema" do
      schema = CoreContract.result_schema()

      assert schema["$schema"] == "http://json-schema.org/draft-07/schema#"
      assert schema["type"] == "object"
      assert schema["properties"]["api_version"]["const"] == "1.0.0"
    end

    test "result schema includes all CORE features" do
      schema = CoreContract.result_schema()
      props = schema["properties"]

      # LITE-compatible fields
      assert props["confidence_score"]
      assert props["top_reasons"]
      assert props["weak_signals"]
      assert props["epistemic"]
      assert props["recommendations"]

      # CORE-specific fields
      assert props["distribution_simulation"]
      assert props["platform_gates"]
      assert props["counterfactuals"]
      assert props["audience_resonance"]
      assert props["epistemic_split"]
    end
  end

  describe "Contract specification" do
    test "contract is marked as FROZEN" do
      spec = CoreContract.contract_specification()

      assert spec["version"] == "1.0.0"
      assert spec["contract_status"] == "FROZEN"
      assert spec["deterministic_guarantee"] == true
      assert spec["backwards_compatibility"] == true
    end

    test "includes performance targets" do
      spec = CoreContract.contract_specification()
      targets = spec["performance_targets"]

      assert targets["lite_mode"] == "< 2 seconds"
      assert targets["core_mode"] == "< 10 seconds"
      assert targets["pro_mode"] == "< 30 seconds"
    end

    test "includes deprecation policy" do
      spec = CoreContract.contract_specification()

      assert spec["deprecation_policy"] == "6 months notice required"
      assert spec["migration_guide_url"]
    end
  end

  describe "OpenAPI specification" do
    test "generates valid OpenAPI 3.0 spec" do
      spec = CoreContract.openapi_spec()

      assert spec["openapi"] == "3.0.0"
      assert spec["info"]["version"] == "1.0.0"
      assert spec["info"]["title"] =~ "SPARKLINE"

      # Check paths
      assert spec["paths"]["/api/v1/analyze"]["post"]

      # Check schemas
      assert spec["components"]["schemas"]["CoreAnalysisInput"]
      assert spec["components"]["schemas"]["CoreAnalysisResult"]

      # Check security
      assert spec["components"]["securitySchemes"]["ApiKey"]
    end
  end

  describe "Determinism property tests" do
    property "same input always produces same seed calculation" do
      check all(
              content <- string(:alphanumeric, min_length: 1, max_length: 1000),
              platform <- member_of(["x", "linkedin", "instagram", "tiktok"]),
              seed <- positive_integer()
            ) do
        input1 = %CoreContract.CoreAnalysisInput{
          content: content,
          platform: platform,
          deterministic_seed: seed,
          target_audience: "general",
          content_goal: "engagement"
        }

        input2 = %CoreContract.CoreAnalysisInput{
          content: content,
          platform: platform,
          deterministic_seed: seed,
          target_audience: "general",
          content_goal: "engagement"
        }

        # Create features (deterministic from content)
        features = extract_test_features(content)

        # Initialize seeds identically
        :rand.seed(:exsss, {seed, seed, seed})
        result1 = CoreEngine.run_distribution_simulation(input1, features)

        :rand.seed(:exsss, {seed, seed, seed})
        result2 = CoreEngine.run_distribution_simulation(input2, features)

        # Results should be identical
        assert result1.viral_probability == result2.viral_probability
        assert result1.engagement_distribution == result2.engagement_distribution
        assert result1.iterations_run == result2.iterations_run
      end
    end

    property "different seeds produce different results" do
      check all(
              content <- string(:alphanumeric, min_length: 50, max_length: 200),
              platform <- member_of(["x", "linkedin"]),
              seed1 <- integer(1..1000),
              offset <- integer(1..1000)
            ) do
        # Ensure different seeds
        seed2 = seed1 + offset

        input1 = build_test_input(content, platform, seed1)
        input2 = build_test_input(content, platform, seed2)

        features = extract_test_features(content)

        :rand.seed(:exsss, {seed1, seed1, seed1})
        result1 = CoreEngine.run_distribution_simulation(input1, features)

        :rand.seed(:exsss, {seed2, seed2, seed2})
        result2 = CoreEngine.run_distribution_simulation(input2, features)

        # With different seeds, at least one of these metrics should differ
        # (checking multiple metrics because with small samples some might coincide)
        different =
          result1.viral_probability != result2.viral_probability or
            result1.engagement_distribution.p50 != result2.engagement_distribution.p50 or
            result1.peak_performance_window != result2.peak_performance_window

        assert different, "Results should differ with different seeds"
      end
    end

    property "platform gates are deterministic" do
      check all(
              content <- string(:alphanumeric, min_length: 10, max_length: 500),
              seed <- positive_integer()
            ) do
        input = build_test_input(content, "x", seed)
        features = extract_test_features(content)
        weak_signals = []

        # Run multiple times with same input
        results =
          for _ <- 1..3 do
            CoreEngine.evaluate_platform_gates(input, features, weak_signals)
          end

        # All results should be identical
        first = hd(results)

        for result <- tl(results) do
          assert result.primary_platform == first.primary_platform
          assert result.platform_scores == first.platform_scores
          assert result.optimal_sequence == first.optimal_sequence
        end
      end
    end

    property "counterfactuals generation is deterministic" do
      check all(
              content <- string(:alphanumeric, min_length: 50, max_length: 200),
              depth <- integer(1..5),
              seed <- positive_integer()
            ) do
        input_map = %{
          content: content,
          platform: "instagram",
          deterministic_seed: seed,
          counterfactual_depth: depth,
          target_audience: "general",
          content_goal: "engagement"
        }

        {:ok, input} = CoreContract.validate_input(input_map)
        features = extract_test_features(content)

        # Generate counterfactuals multiple times
        results =
          for _ <- 1..3 do
            CoreEngine.generate_counterfactuals(input, features)
          end

        # All should be identical
        first = hd(results)

        for result <- tl(results) do
          assert result.scenario_count == first.scenario_count
          assert length(result.scenarios) == length(first.scenarios)

          # Check each scenario
          Enum.zip(result.scenarios, first.scenarios)
          |> Enum.each(fn {s1, s2} ->
            assert s1.description == s2.description
            assert s1.modification_type == s2.modification_type
            assert s1.predicted_improvement == s2.predicted_improvement
          end)
        end
      end
    end
  end

  describe "Performance requirements" do
    test "CORE analysis completes within 10 seconds for typical input" do
      input_map = %{
        content:
          "This is a test post about #technology and #innovation. Check out our latest breakthrough!",
        platform: "linkedin",
        deterministic_seed: 42,
        simulation_iterations: 1000,
        counterfactual_depth: 2,
        target_audience: "professional",
        content_goal: "engagement"
      }

      # Validate and create proper input struct
      {:ok, input} = CoreContract.validate_input(input_map)

      features = extract_test_features(input.content)
      weak_signals = []

      start = System.monotonic_time(:millisecond)
      result = CoreEngine.analyze(input, features, weak_signals)
      duration = System.monotonic_time(:millisecond) - start

      # Must be under 10 seconds
      assert duration < 10_000
      assert result.api_version == "1.0.0"
      assert result.analysis_mode == "core"
      assert result.deterministic_seed == 42
    end

    @tag :benchmark
    test "CORE analysis with max iterations stays under limit" do
      input_map = %{
        content: String.duplicate("Test content ", 100),
        platform: "x",
        deterministic_seed: 999,
        # Maximum allowed
        simulation_iterations: 10_000,
        # Maximum allowed
        counterfactual_depth: 5,
        target_audience: "general",
        content_goal: "engagement"
      }

      # Validate and create proper input struct
      {:ok, input} = CoreContract.validate_input(input_map)

      features = extract_test_features(input.content)
      weak_signals = []

      start = System.monotonic_time(:millisecond)
      _result = CoreEngine.analyze(input, features, weak_signals)
      duration = System.monotonic_time(:millisecond) - start

      # Even with max parameters, should complete reasonably
      # 15 seconds grace for max load
      assert duration < 15_000
    end
  end

  # Helper functions

  defp extract_test_features(content) do
    %{
      length: String.length(content),
      word_count: length(String.split(content)),
      sentences: length(String.split(content, ~r/[.!?]/)),
      hashtags: Regex.scan(~r/#\w+/, content) |> List.flatten(),
      mentions: Regex.scan(~r/@\w+/, content) |> List.flatten(),
      urls: Regex.scan(~r/https?:\/\/[^\s]+/, content) |> List.flatten(),
      emojis: [],
      sentiment_indicators: %{positive_count: 0, negative_count: 0},
      engagement_triggers: []
    }
  end

  defp build_test_input(content, platform, seed) do
    input_map = %{
      content: content,
      platform: platform,
      deterministic_seed: seed,
      target_audience: "general",
      content_goal: "engagement",
      # Small for testing
      simulation_iterations: 100
    }

    {:ok, input} = CoreContract.validate_input(input_map)
    input
  end
end
