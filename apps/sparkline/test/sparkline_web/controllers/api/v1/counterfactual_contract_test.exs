defmodule SparklineWeb.Api.V1.CounterfactualContractTest do
  @moduledoc """
  STEP 3.2.1: Enforcement tests for counterfactual contract rules.
  These tests MUST pass or the system is not compliant with production requirements.
  """
  use SparklineWeb.ConnCase, async: true
  alias SparklineWeb.Api.V1.AnalysisJSON

  describe "counterfactual copy perfection enforcement" do
    test "MUST NOT contain psychometric language in user-visible copy" do
      # Forbidden terms that should NEVER appear in counterfactual content
      forbidden_terms = [
        "extraversion",
        "neuroticism",
        "Big Five",
        "personality trait",
        "psychometric"
      ]

      # Generate sample response with counterfactuals
      response = build_test_response_with_counterfactuals()

      # Extract all counterfactual content
      all_content = extract_all_counterfactual_content(response)

      # Assert no forbidden terms appear
      for term <- forbidden_terms do
        for content <- all_content do
          refute String.contains?(String.downcase(content), String.downcase(term)),
                 "Found forbidden psychometric term '#{term}' in counterfactual content: #{content}"
        end
      end
    end

    test "MUST NOT contain unproven percentage performance claims" do
      # Generate sample response
      response = build_test_response_with_counterfactuals()

      # Extract all counterfactual content
      all_content = extract_all_counterfactual_content(response)

      # Pattern to detect percentage claims like "+50% engagement"
      percentage_pattern = ~r/\+\d+%\s*(engagement|reach|performance|clicks|views)/i

      for content <- all_content do
        refute Regex.match?(percentage_pattern, content),
               "Found unproven percentage claim in: #{content}"
      end
    end

    test "MUST have deterministic UI ordering" do
      # Generate response multiple times with same input
      responses =
        for _ <- 1..5 do
          build_test_response_with_counterfactuals()
        end

      # Extract ordering from each response
      orderings =
        Enum.map(responses, fn resp ->
          case resp do
            %{"extensions" => %{"counterfactuals" => %{"stratified" => %{"all" => items}}}} ->
              Enum.map(items, fn item ->
                {item["ui_priority"], item["type"], item["tier"]}
              end)

            _ ->
              []
          end
        end)

      # All orderings must be identical
      first_ordering = List.first(orderings)

      for ordering <- orderings do
        assert ordering == first_ordering,
               "UI ordering is not deterministic across multiple calls"
      end
    end

    test "MUST maintain tier-to-language mapping rules" do
      response = build_test_response_with_counterfactuals()

      case response do
        %{"extensions" => %{"counterfactuals" => %{"stratified" => stratified}}} ->
          # Tier 1: Must be concrete single actions
          tier_1_items = stratified["tier_1"] || []

          for item <- tier_1_items do
            assert item["tier"] == "fundamentals"
            assert item["ui_priority"] == 1
            # Content must include action verbs
            assert String.match?(
                     item["content"],
                     ~r/\b(Add|Include|Use|Convert|Post|Create|Replace)\b/i
                   ),
                   "Tier 1 item missing concrete action verb: #{item["content"]}"
          end

          # Tier 2: Must be actionable content edits
          tier_2_items = stratified["tier_2"] || []

          for item <- tier_2_items do
            assert item["tier"] == "strategic"
            assert item["ui_priority"] == 2
            # Must not contain traits or psychology terms
            refute String.contains?(String.downcase(item["content"]), "personality")
            refute String.contains?(String.downcase(item["content"]), "trait")
          end

          # Tier 3: Must be marked as EXPERIMENT
          tier_3_items = stratified["tier_3"] || []

          for item <- tier_3_items do
            assert item["tier"] == "experimental"
            assert item["ui_priority"] == 3

            assert String.starts_with?(item["content"], "EXPERIMENT:") ||
                     String.contains?(item["content"], "EXPERIMENT"),
                   "Tier 3 item not marked as experiment: #{item["content"]}"
          end

        _ ->
          flunk("Response missing expected counterfactual structure")
      end
    end

    test "ui_priority field is required and follows contract" do
      response = build_test_response_with_counterfactuals()

      case response do
        %{"extensions" => %{"counterfactuals" => %{"stratified" => %{"all" => items}}}} ->
          for item <- items do
            assert Map.has_key?(item, "ui_priority"),
                   "Item missing required ui_priority field"

            assert item["ui_priority"] in [1, 2, 3],
                   "ui_priority must be 1, 2, or 3, got: #{item["ui_priority"]}"

            # Verify priority matches tier
            case item["tier"] do
              "fundamentals" -> assert item["ui_priority"] == 1
              "strategic" -> assert item["ui_priority"] == 2
              "experimental" -> assert item["ui_priority"] == 3
              other -> flunk("Unknown tier: #{other}")
            end
          end

        _ ->
          flunk("Response missing counterfactual structure")
      end
    end

    test "Big Five trait names are mapped to neutral proxies" do
      response = build_test_response_with_counterfactuals()

      # Check analysis_traits for proper mapping
      case response do
        %{"analysis_traits" => traits} when is_map(traits) ->
          # Personality traits should be mapped to neutral names
          if personality_traits = traits["personality_traits"] do
            refute Map.has_key?(personality_traits, "openness")
            refute Map.has_key?(personality_traits, "extraversion")
            refute Map.has_key?(personality_traits, "neuroticism")

            # Should have neutral mapped names instead
            assert Map.has_key?(personality_traits, "creative_thinking") ||
                     Map.has_key?(personality_traits, "engagement_style") ||
                     Map.has_key?(personality_traits, "consistency_level")
          end

        # No traits in this response
        _ ->
          :ok
      end
    end
  end

  # Helper function to build a test response with counterfactuals
  defp build_test_response_with_counterfactuals do
    analysis = %Sparkline.Analysis.Analysis{
      id: "test-123",
      status: "completed",
      input_type: "text",
      inserted_at: DateTime.utc_now(),
      processing_time_ms: 500,
      result_data: build_test_result_data()
    }

    # Call the canonical function which includes stratified counterfactuals
    AnalysisJSON.canonical(%{analysis: analysis})
  end

  defp build_test_result_data do
    %{
      "meta" => %{"request_id" => "test-123"},
      "analysis" => %{
        "decision" => "post",
        "confidence" => 0.7
      },
      "analysis_traits" => %{
        "trait_profile" => %{
          "openness" => 0.6,
          "creativity" => 0.5
        },
        "virality_scores" => %{
          "viral_potential" => 0.45
        }
      },
      "platform_intelligence" => %{
        "decision_gates" => %{
          "x" => %{"probability" => 0.5},
          "linkedin" => %{"probability" => 0.4}
        }
      },
      "counterfactuals" => [
        %{
          "type" => "headline",
          "explanation" => "Add numbers to headline",
          "delta" => 0.15,
          "confidence" => 0.8
        },
        %{
          "type" => "format",
          "explanation" => "Use bullet points",
          "delta" => 0.1,
          "confidence" => 0.7
        }
      ],
      "interpretation" => %{},
      "explanations" => %{
        "why" => [],
        "assumptions" => [],
        "limits" => []
      }
    }
  end

  defp extract_all_counterfactual_content(response) do
    case response do
      %{"extensions" => %{"counterfactuals" => %{"stratified" => stratified}}} ->
        all_items =
          (stratified["tier_1"] || []) ++
            (stratified["tier_2"] || []) ++
            (stratified["tier_3"] || []) ++
            (stratified["all"] || [])

        all_items
        |> Enum.map(fn item -> item["content"] || "" end)
        |> Enum.filter(fn content -> content != "" end)
        |> Enum.uniq()

      _ ->
        []
    end
  end
end
