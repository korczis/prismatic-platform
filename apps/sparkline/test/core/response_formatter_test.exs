defmodule Sparkline.Core.ResponseFormatterTest do
  @moduledoc """
  Tests for the ResponseFormatter canonical contract implementation.

  Ensures:
  - Canonical response structure
  - No empty strings in production mode
  - Proper stratification
  - Debug mode gates legacy fields
  - Deterministic ordering
  """

  use ExUnit.Case, async: true
  alias Sparkline.Core.ResponseFormatter

  describe "format_response/2" do
    setup do
      # Mock orchestrator result
      orchestrator_result = %{
        mode: :core,
        request_id: "test_123",
        timestamp: DateTime.utc_now(),
        orchestration_time_ms: 15.5,
        lite_results: %{
          confidence_score: 0.85,
          credibility: :high
        },
        core_results: %{
          counterfactual: %{
            processing_time_ms: 45,
            counterfactuals: [
              %{
                change: "headline_question",
                delta: 0.23,
                explanation: "Add compelling question to headline",
                confidence: 0.85,
                implementation: %{
                  before: "Current headline",
                  after: "What if you used a question?",
                  effort: "low",
                  cost: "$0"
                }
              },
              %{
                change: "timing_optimization",
                delta: 0.15,
                explanation: "Post at peak time",
                confidence: 0.87,
                implementation: %{
                  before: "Posted at 2pm",
                  after: "Schedule for 9am",
                  effort: "low",
                  cost: "$0"
                }
              },
              %{
                change: "hashtag_optimization",
                delta: 0.08,
                explanation: "Use optimal hashtag count",
                confidence: 0.65,
                implementation: %{
                  before: "2 hashtags",
                  after: "Use 5-7 strategic hashtags",
                  effort: "low",
                  cost: "$0"
                }
              }
            ]
          }
        },
        summary: %{
          confidence_score: 0.85,
          recommendation: "High confidence content"
        },
        metadata: %{
          text_length: 150,
          author: "test_user"
        },
        errors: []
      }

      {:ok, orchestrator_result: orchestrator_result}
    end

    test "produces canonical structure in production mode", %{orchestrator_result: result} do
      response = ResponseFormatter.format_response(result, debug: false)

      # Check canonical structure exists
      assert Map.has_key?(response, :extensions)
      assert get_in(response, [:extensions, :counterfactuals, :stratified])

      stratified = get_in(response, [:extensions, :counterfactuals, :stratified])
      assert Map.has_key?(stratified, :all)
      assert Map.has_key?(stratified, :tier_1)
      assert Map.has_key?(stratified, :tier_2)
      assert Map.has_key?(stratified, :tier_3)

      # Check no legacy fields in production
      refute Map.has_key?(response, :lite_results)
      refute Map.has_key?(response, :core_results)
      refute Map.has_key?(response, :counterfactuals)
      refute Map.has_key?(response, :counterfactuals_all)
    end

    test "includes legacy fields in debug mode", %{orchestrator_result: result} do
      response = ResponseFormatter.format_response(result, debug: true)

      # Check canonical structure still exists
      assert get_in(response, [:extensions, :counterfactuals, :stratified])

      # Check legacy fields present
      assert Map.has_key?(response, :lite_results)
      assert Map.has_key?(response, :core_results)
      assert Map.has_key?(response, :counterfactuals)
      assert Map.has_key?(response, :counterfactuals_all)
    end

    test "never includes empty strings in canonical response", %{orchestrator_result: result} do
      # Add some empty strings to test filtering
      result =
        put_in(result, [:core_results, :counterfactual, :counterfactuals], [
          %{
            change: "test_change",
            # Empty string should be filtered
            explanation: "",
            confidence: 0.8,
            delta: 0.2,
            implementation: %{
              before: "something",
              # Empty string should be filtered
              after: "",
              effort: "low"
            }
          },
          %{
            change: "valid_change",
            explanation: "Valid explanation",
            confidence: 0.7,
            delta: 0.15,
            implementation: %{
              before: "before state",
              after: "after state",
              # Empty optional field should be nil
              signal_source: "",
              effort: "medium"
            }
          }
        ])

      response = ResponseFormatter.format_response(result, debug: false)
      stratified = get_in(response, [:extensions, :counterfactuals, :stratified])

      # Check all items for empty strings
      all_items = stratified.all ++ stratified.tier_1 ++ stratified.tier_2 ++ stratified.tier_3

      Enum.each(all_items, fn item ->
        # No field should have empty string value
        Enum.each(item, fn {_key, value} ->
          refute value == ""
        end)

        # Check implementation details
        if Map.has_key?(item, :implementation) do
          Enum.each(item.implementation, fn {_key, value} ->
            refute value == ""
          end)
        end
      end)
    end

    test "stratifies counterfactuals correctly", %{orchestrator_result: result} do
      # Set up counterfactuals with different confidence/impact levels
      result =
        put_in(result, [:core_results, :counterfactual, :counterfactuals], [
          # Tier 1: High confidence (>0.8), high impact (>0.2)
          %{
            change: "tier1_item",
            explanation: "High impact change",
            confidence: 0.85,
            delta: 0.25,
            implementation: %{effort: "low"}
          },
          # Tier 2: Moderate confidence (>0.6), moderate impact (>0.1)
          %{
            change: "tier2_item",
            explanation: "Moderate impact change",
            confidence: 0.70,
            delta: 0.12,
            implementation: %{effort: "medium"}
          },
          # Tier 3: Lower values
          %{
            change: "tier3_item",
            explanation: "Lower impact change",
            confidence: 0.55,
            delta: 0.05,
            implementation: %{effort: "high"}
          }
        ])

      response = ResponseFormatter.format_response(result, debug: false)
      stratified = get_in(response, [:extensions, :counterfactuals, :stratified])

      # Check tier assignments
      assert length(stratified.tier_1) == 1
      assert length(stratified.tier_2) == 1
      assert length(stratified.tier_3) == 1

      # Verify tier 1 has high impact item
      assert hd(stratified.tier_1).content =~ "High impact"

      # Verify all list contains all items
      assert length(stratified.all) == 3
    end

    test "maintains deterministic ordering", %{orchestrator_result: result} do
      response1 = ResponseFormatter.format_response(result, debug: false)
      response2 = ResponseFormatter.format_response(result, debug: false)

      # Same input should produce same ordered output
      assert response1 == response2

      stratified = get_in(response1, [:extensions, :counterfactuals, :stratified])

      # Check all list is properly sorted
      all_items = stratified.all

      # Verify sorting by ui_priority, then tier, then impact desc
      Enum.chunk_every(all_items, 2, 1, :discard)
      |> Enum.each(fn [a, b] ->
        # Lower ui_priority should come first, or if equal, check other criteria
        if a.ui_priority == b.ui_priority do
          if a.tier == b.tier do
            # Within same tier, higher impact should come first
            assert a.impact >= b.impact
          else
            assert a.tier <= b.tier
          end
        else
          assert a.ui_priority <= b.ui_priority
        end
      end)
    end

    test "validates canonical contract invariants", %{orchestrator_result: result} do
      response = ResponseFormatter.format_response(result, debug: false)

      # Validate the response meets contract
      assert :ok = ResponseFormatter.validate_canonical_response(response)

      stratified = get_in(response, [:extensions, :counterfactuals, :stratified])

      # Length invariant: all = tier_1 + tier_2 + tier_3
      total_tier_items =
        length(stratified.tier_1) + length(stratified.tier_2) + length(stratified.tier_3)

      assert length(stratified.all) == total_tier_items

      # No duplicates invariant
      all_contents = Enum.map(stratified.all, & &1.content)
      assert length(all_contents) == length(Enum.uniq(all_contents))

      # Required fields present
      Enum.each(stratified.all, fn item ->
        assert Map.has_key?(item, :content)
        assert Map.has_key?(item, :category)
        assert Map.has_key?(item, :tier)
        assert Map.has_key?(item, :type)
        assert Map.has_key?(item, :ui_priority)
      end)
    end

    test "handles missing counterfactuals gracefully" do
      result = %{
        mode: :core,
        request_id: "test_123",
        timestamp: DateTime.utc_now(),
        orchestration_time_ms: 10.0,
        lite_results: %{},
        # No counterfactual data
        core_results: %{},
        summary: %{},
        metadata: %{},
        errors: []
      }

      response = ResponseFormatter.format_response(result, debug: false)
      stratified = get_in(response, [:extensions, :counterfactuals, :stratified])

      # Should have empty lists but valid structure
      assert stratified.all == []
      assert stratified.tier_1 == []
      assert stratified.tier_2 == []
      assert stratified.tier_3 == []
    end

    test "marks experimental items correctly" do
      result = %{
        mode: :core,
        request_id: "test_123",
        timestamp: DateTime.utc_now(),
        orchestration_time_ms: 10.0,
        lite_results: %{},
        core_results: %{
          counterfactual: %{
            counterfactuals: [
              %{
                change: "experimental_feature",
                explanation: "EXPERIMENT: Try new format",
                confidence: 0.5,
                delta: 0.1,
                implementation: %{effort: "high"}
              }
            ]
          }
        },
        summary: %{},
        metadata: %{},
        errors: []
      }

      response = ResponseFormatter.format_response(result, debug: false)
      stratified = get_in(response, [:extensions, :counterfactuals, :stratified])

      # Find the experimental item
      experimental_items =
        Enum.filter(stratified.all, fn item ->
          String.starts_with?(item.content || "", "EXPERIMENT:")
        end)

      assert length(experimental_items) == 1
    end

    test "removes psychometric language from content" do
      result = %{
        mode: :core,
        request_id: "test_123",
        timestamp: DateTime.utc_now(),
        orchestration_time_ms: 10.0,
        lite_results: %{},
        core_results: %{
          counterfactual: %{
            counterfactuals: [
              %{
                change: "tone_adjustment",
                # Original has percentage claims - should be kept in data but not content
                explanation: "Improve engagement by adjusting tone",
                confidence: 0.75,
                # 18% improvement - numeric OK
                delta: 0.18,
                implementation: %{
                  before: "Current tone",
                  after: "Professional tone",
                  effort: "low"
                }
              }
            ]
          }
        },
        summary: %{},
        metadata: %{},
        errors: []
      }

      response = ResponseFormatter.format_response(result, debug: false)
      stratified = get_in(response, [:extensions, :counterfactuals, :stratified])

      # Check no percentage symbols in content fields
      Enum.each(stratified.all, fn item ->
        refute String.contains?(item.content || "", "%")
        # But numeric delta/improvement_potential fields are OK
        assert is_number(item.impact)
      end)
    end
  end
end
