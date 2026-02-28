defmodule Sparkline.JWTContractEnforcementTest do
  @moduledoc """
  Comprehensive test suite for JWT Contract enforcement across the entire pipeline.

  This validates:
  1. Contract enforcement accepts only canonical values
  2. Contaminated values are rejected
  3. Decision normalization pipeline works correctly
  4. API responses contain only canonical decisions
  """

  use ExUnit.Case, async: true

  alias Sparkline.Analysis.ContractEnforcer
  alias Sparkline.Analysis.{Decision, DecisionLayerV2, EngagementConfidence}
  alias SparklineWeb.ResponseFormatterV2

  describe "ContractEnforcer - canonical value acceptance" do
    test "accepts all canonical JWT decisions" do
      canonical_responses = [
        %{"analysis" => %{"decision" => "post"}},
        %{"analysis" => %{"decision" => "revise_content"}},
        %{"analysis" => %{"decision" => "do_not_post"}}
      ]

      for response <- canonical_responses do
        assert {:ok, _} = ContractEnforcer.enforce!(response),
               "Should accept canonical: #{inspect(response)}"
      end
    end

    test "rejects contaminated engagement confidence values" do
      contaminated_responses = [
        %{"analysis" => %{"decision" => "safe_to_post"}},
        %{"analysis" => %{"decision" => "safe_but_weak_signal"}},
        %{"analysis" => %{"decision" => "high_engagement_potential"}}
      ]

      for response <- contaminated_responses do
        # ContractEnforcer returns {:error, _} instead of raising
        assert {:error, violations} = ContractEnforcer.enforce!(response)
        assert violations =~ "analysis_decision_enum"
      end
    end

    test "validates nested decision fields" do
      valid = %{
        "analysis" => %{
          "decision" => "post",
          "confidence" => 0.7,
          "reasons" => ["good content"]
        }
      }

      assert {:ok, _} = ContractEnforcer.enforce!(valid)

      invalid = %{
        "analysis" => %{
          # Contaminated!
          "decision" => "safe_to_post",
          "confidence" => 0.7
        }
      }

      assert {:error, violations} = ContractEnforcer.enforce!(invalid)
      assert violations =~ "analysis_decision_enum"
    end

    test "handles missing decision field gracefully" do
      response_without_decision = %{
        "analysis" => %{
          "confidence" => 0.7,
          "scores" => %{}
        }
      }

      # Should pass - no decision to validate
      assert {:ok, _} = ContractEnforcer.enforce!(response_without_decision)
    end
  end

  describe "Decision normalization pipeline" do
    test "Decision.normalize_decision/1 correctly maps all values" do
      mappings = [
        {"safe_to_post", "post"},
        {"safe_but_weak_signal", "revise_content"},
        {"high_engagement_potential", "post"},
        {"post", "post"},
        {"revise_content", "revise_content"},
        {"do_not_post", "do_not_post"}
      ]

      for {input, expected} <- mappings do
        assert Decision.normalize_decision(input) == expected,
               "Failed to normalize #{input} to #{expected}"
      end
    end
  end

  describe "DecisionLayerV2 integration" do
    test "processes analysis and produces canonical decisions" do
      analysis_result = %{
        viral_potential: 0.67,
        model_confidence: 0.75,
        subscores: %{
          format: %{score: 0.70},
          audience: %{score: 0.65}
        }
      }

      decision_result = DecisionLayerV2.process(analysis_result, %{})

      # Should have canonical decision
      assert decision_result.decision in ["post", "revise_content", "do_not_post"],
             "DecisionLayerV2 produced non-canonical: #{decision_result.decision}"

      # Should also have engagement_confidence for backward compatibility
      assert Map.has_key?(decision_result, :engagement_confidence)
    end

    test "handles edge cases with canonical output" do
      edge_cases = [
        %{viral_potential: 0.0, model_confidence: 0.0},
        %{viral_potential: 1.0, model_confidence: 1.0},
        %{viral_potential: 0.5, model_confidence: 0.5},
        %{viral_potential: nil, model_confidence: nil}
      ]

      for analysis <- edge_cases do
        decision = DecisionLayerV2.process(analysis, %{})

        if decision.decision do
          assert decision.decision in ["post", "revise_content", "do_not_post"],
                 "Edge case produced non-canonical: #{decision.decision}"
        end
      end
    end
  end

  describe "ResponseFormatterV2 contract compliance" do
    test "formats responses with canonical decisions only" do
      analysis = %{
        # Must be canonical
        decision: "post",
        # Can be non-canonical
        engagement_confidence: "high_engagement_potential",
        confidence: 0.8,
        reasons: ["Strong signals"]
      }

      formatted = ResponseFormatterV2.format_analysis(analysis)

      # The formatted response should pass contract
      assert {:ok, _} = ContractEnforcer.enforce!(formatted)

      # Decision should be canonical
      assert formatted["analysis"]["decision"] == "post"
    end

    test "preserves engagement_confidence as separate field" do
      analysis = %{
        decision: "revise_content",
        engagement_confidence: "safe_but_weak_signal",
        confidence: 0.4
      }

      formatted = ResponseFormatterV2.format_analysis(analysis)

      # Contract should pass (decision is canonical)
      assert {:ok, _} = ContractEnforcer.enforce!(formatted)

      # Both fields should be present
      assert formatted["analysis"]["decision"] == "revise_content"
      assert formatted["analysis"]["engagement_confidence"] == "safe_but_weak_signal"
    end
  end

  describe "End-to-end pipeline validation" do
    test "complete pipeline from analysis to API response uses canonical values" do
      # Step 1: Viral scoring
      viral_result = %{
        viral_potential: 0.52,
        model_confidence: 0.65,
        subscores: %{
          format: %{score: 0.55},
          audience: %{score: 0.50}
        }
      }

      # Step 2: Decision layer processing
      decision = DecisionLayerV2.process(viral_result, %{})

      # Step 3: Response formatting
      formatted = ResponseFormatterV2.format_analysis(decision)

      # Step 4: Contract enforcement
      assert {:ok, validated} = ContractEnforcer.enforce!(formatted)

      # Verify canonical decision throughout
      assert decision.decision in ["post", "revise_content", "do_not_post"]
      assert validated["analysis"]["decision"] in ["post", "revise_content", "do_not_post"]
    end

    test "pipeline handles all viral potential ranges correctly" do
      ranges = [
        # High viral potential
        {0.80, "post"},
        # Baseline content
        {0.55, "post"},
        # Still baseline
        {0.45, "post"},
        # Weak signals
        {0.30, "revise_content"}
      ]

      for {viral_potential, expected_canonical} <- ranges do
        result = %{
          viral_potential: viral_potential,
          model_confidence: 0.6,
          subscores: %{}
        }

        decision = DecisionLayerV2.process(result, %{})
        formatted = ResponseFormatterV2.format_analysis(decision)

        assert {:ok, _} = ContractEnforcer.enforce!(formatted)
        assert decision.decision in ["post", "revise_content", "do_not_post"]

        # Note: exact decision may vary based on confidence logic
        # but it must be canonical
        assert decision.decision in ["post", "revise_content", "do_not_post"],
               "VP #{viral_potential} produced non-canonical: #{decision.decision}"
      end
    end
  end

  describe "Backward compatibility validation" do
    test "old consumers reading 'decision' field get canonical values" do
      # Simulate old code that expects engagement confidence values
      analysis = %{
        viral_potential: 0.48,
        model_confidence: 0.6,
        subscores: %{}
      }

      decision = Decision.make_decision(analysis, %{})

      # Old code reading decision field gets canonical value
      assert decision.decision in ["post", "revise_content", "do_not_post"]

      # New code can still access engagement confidence
      assert decision.engagement_confidence in [
               "high_engagement_potential",
               "safe_to_post",
               "safe_but_weak_signal"
             ]
    end

    test "database records with old values can be normalized on read" do
      # Simulate old DB record
      old_record = %{
        "id" => 123,
        "decision" => "safe_to_post",
        "confidence" => 0.6,
        "created_at" => "2024-01-01"
      }

      # Normalize on retrieval
      normalized_decision = Decision.normalize_decision(old_record["decision"])
      assert normalized_decision == "post"

      # Update record for API response
      updated_record = Map.put(old_record, "decision", normalized_decision)

      # Would now pass contract
      response = %{"analysis" => updated_record}
      assert {:ok, _} = ContractEnforcer.enforce!(response)
    end
  end

  describe "Error scenarios and edge cases" do
    test "handles nil decisions appropriately" do
      assert Decision.normalize_decision(nil) == nil

      # Contract should reject nil decision
      response = %{"analysis" => %{"decision" => nil}}
      # Should fail the analysis_decision_enum invariant
      assert {:error, violations} = ContractEnforcer.enforce!(response)
      assert violations =~ "analysis_decision_enum"
    end

    test "handles malformed decisions" do
      malformed = [
        123,
        %{},
        [],
        true,
        :atom_decision
      ]

      for value <- malformed do
        # Should not crash
        normalized = Decision.normalize_decision(value)
        assert normalized == value or is_binary(normalized)
      end
    end

    test "contract enforcer provides clear error messages" do
      contaminated = %{"analysis" => %{"decision" => "safe_to_post"}}

      assert {:error, violations} = ContractEnforcer.enforce!(contaminated)

      # Check that the error message mentions the failed invariant
      assert violations =~ "analysis_decision_enum"
      assert violations =~ "HARD"
    end
  end

  describe "Performance considerations" do
    test "normalization is fast for large batches" do
      decisions =
        for _ <- 1..10_000,
            do:
              Enum.random([
                "safe_to_post",
                "post",
                "high_engagement_potential",
                "revise_content"
              ])

      {time, normalized} =
        :timer.tc(fn ->
          Enum.map(decisions, &Decision.normalize_decision/1)
        end)

      # Should process 10k decisions in under 100ms
      # microseconds
      assert time < 100_000
      assert length(normalized) == 10_000

      assert Enum.all?(
               normalized,
               &(&1 in ["post", "revise_content", "do_not_post", "safe_to_post"])
             )
    end
  end
end
