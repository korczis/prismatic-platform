defmodule TestStratifiedIntegration do
  @moduledoc """
  Integration test for stratified counterfactuals
  Run with: STRATIFIED_COUNTERFACTUALS=true mix run test_stratified_integration.exs
  """

  alias SparklineWeb.Api.V1.AnalysisJSON

  def run do
    IO.puts("\n=== Testing Stratified Counterfactuals Integration ===\n")

    # Test data simulating real analysis result
    analysis = %{
      id: "test-123",
      status: "completed",
      inserted_at: ~U[2024-01-01 00:00:00Z],
      processing_time_ms: 500,
      input_type: "text",
      result_data: %{
        "meta" => %{
          "engine_version" => "1.3.0",
          "request_id" => "test-123"
        },
        "analysis" => %{
          "decision" => "revise_content",
          "confidence" => 0.65,
          "score" => 0.7
        },
        "analysis_traits" => %{
          "trait_profile" => %{
            "emotional_hooks" => 0.45,
            "curiosity_gaps" => 0.52,
            "openness" => 0.6,
            # Will test safe reframing
            "neuroticism" => 0.3
          },
          "virality_scores" => %{
            "viral_potential" => 0.48
          }
        },
        "platform_intelligence" => %{
          "decision_gates" => %{
            "x" => %{
              "gate_pass_probability" => 0.455,
              "threshold" => 0.6
            },
            "linkedin" => %{
              "gate_pass_probability" => 0.62,
              "threshold" => 0.6
            }
          }
        },
        "counterfactuals" => [
          %{
            "type" => "headline",
            # Test empty content fallback
            "content" => "",
            "delta" => 0.24,
            "confidence" => 0.86,
            "explanation" => "Headlines with numbers get 36% more engagement"
          },
          %{
            "type" => "format",
            # Test nil content fallback
            "content" => nil,
            "delta" => 0.19,
            "confidence" => 0.82
          },
          %{
            "type" => "timing",
            "delta" => 0.15,
            "confidence" => 0.75
            # No content field at all
          }
        ],
        "counterfactuals_all" => [],
        "explanations" => %{
          "why" => [],
          "assumptions" => [],
          "limits" => []
        },
        "debug_available" => true,
        "interpretation" => %{}
      }
    }

    # Enable feature flag
    System.put_env("STRATIFIED_COUNTERFACTUALS", "true")

    # Call the canonical function
    result = AnalysisJSON.canonical(%{analysis: analysis})

    # Extract stratified counterfactuals
    extension = get_in(result, ["extensions", "counterfactuals"])

    if extension do
      IO.puts("✅ Extension enabled: #{extension["enabled"]}")
      IO.puts("📌 Version: #{extension["version"]}")
      IO.puts("📋 Contract: #{inspect(extension["contract"])}")
      IO.puts("\n")

      # Check Tier 1
      tier_1 = get_in(extension, ["stratified", "tier_1"]) || []
      IO.puts("📊 TIER 1 (Fundamentals): #{length(tier_1)} items")

      Enum.each(tier_1, fn item ->
        IO.puts("  - Type: #{item["type"]}")
        IO.puts("    Content: #{String.slice(item["content"], 0, 100)}")
        validate_tier_1_content(item["content"])
      end)

      # Check Tier 2
      tier_2 = get_in(extension, ["stratified", "tier_2"]) || []
      IO.puts("\n📊 TIER 2 (Strategic): #{length(tier_2)} items")

      Enum.each(tier_2, fn item ->
        IO.puts("  - Signal: #{item["signal_key"]} (#{item["signal_value"]})")
        IO.puts("    Content: #{String.slice(item["content"], 0, 100)}")
        validate_tier_2_content(item["content"], item["signal_key"])
      end)

      # Check Tier 3
      tier_3 = get_in(extension, ["stratified", "tier_3"]) || []
      IO.puts("\n📊 TIER 3 (Experimental): #{length(tier_3)} items")

      Enum.each(tier_3, fn item ->
        IO.puts("  - Type: #{item["type"]}")
        IO.puts("    Source: #{item["signal_source"]}")
        IO.puts("    Content: #{String.slice(item["content"], 0, 100)}")
        validate_tier_3_content(item)
      end)

      # Check 'all' field
      all_items = get_in(extension, ["stratified", "all"]) || []
      IO.puts("\n📊 ALL (UI-ready): #{length(all_items)} total items")
      IO.puts("  Contract format: #{extension["contract"]["all_format"]}")

      # Validate counts match
      expected = length(tier_1) + length(tier_2) + length(tier_3)

      if length(all_items) == expected do
        IO.puts("  ✅ Count validation: PASSED (#{expected} items)")
      else
        IO.puts("  ❌ Count validation: FAILED (expected #{expected}, got #{length(all_items)})")
      end

      # Summary
      IO.puts("\n=== VALIDATION SUMMARY ===")

      IO.puts(
        "✅ Issue 1 (Tier 1 concrete): #{if tier_1_concrete?(tier_1), do: "PASSED", else: "FAILED"}"
      )

      IO.puts(
        "✅ Issue 2 (all UI-ready): #{if ui_ready_contract?(extension), do: "PASSED", else: "FAILED"}"
      )

      IO.puts(
        "✅ Issue 3 (Tier 2 actionable): #{if tier_2_actionable?(tier_2), do: "PASSED", else: "FAILED"}"
      )

      IO.puts("✅ Issue 4 (Tier 3 safe): #{if tier_3_safe?(tier_3), do: "PASSED", else: "FAILED"}")
    else
      IO.puts("❌ Extension not found!")
    end

    # Cleanup
    System.delete_env("STRATIFIED_COUNTERFACTUALS")
  end

  defp validate_tier_1_content(content) do
    cond do
      content =~ "enhance content engagement strategy" ->
        IO.puts("    ⚠️  WARNING: Too generic!")

      content =~ ~r/\+\d+%/ ->
        IO.puts("    ✅ Specific metrics found")

      content =~ ~r/(specific|number|bullet|hashtag|9-10am)/ ->
        IO.puts("    ✅ Concrete actions found")

      true ->
        IO.puts("    ⚠️  Could be more specific")
    end
  end

  defp validate_tier_2_content(content, signal_key) do
    cond do
      content =~ ~r/optimize (creativity|openness)/ ->
        IO.puts("    ⚠️  WARNING: Psychometric language detected!")

      signal_key == "neuroticism" && content =~ "neuroticism" ->
        IO.puts("    ❌ ERROR: Neuroticism not reframed!")

      content =~ "signal:" || content =~ "→ action:" ->
        IO.puts("    ✅ Signal→Action mapping found")

      true ->
        IO.puts("    ⚠️  Missing clear action mapping")
    end
  end

  defp validate_tier_3_content(item) do
    content = item["content"]
    type = item["type"]
    source = item["signal_source"]

    issues = []

    if content =~ ~r/neuroticism|extraversion|agreeableness/i do
      issues = ["Uses risky trait language" | issues]
    end

    if type == "experimental_trait" do
      issues = ["Should be experimental_modality" | issues]
    end

    if source =~ "analysis_traits" do
      issues = ["Should use content_signals" | issues]
    end

    if Enum.empty?(issues) do
      IO.puts("    ✅ Safe content modality framing")
    else
      Enum.each(issues, &IO.puts("    ❌ #{&1}"))
    end
  end

  defp tier_1_concrete?(tier_1) do
    Enum.all?(tier_1, fn item ->
      content = item["content"]

      !(content =~ "enhance content engagement strategy") &&
        (content =~ ~r/\+\d+%/ || content =~ ~r/(specific|number|bullet|hashtag|9-10am)/)
    end)
  end

  defp ui_ready_contract?(extension) do
    extension["contract"]["all_format"] == "ui_ready_flattened_list"
  end

  defp tier_2_actionable?(tier_2) do
    Enum.all?(tier_2, fn item ->
      content = item["content"]

      !(content =~ ~r/optimize (creativity|openness)/) &&
        (content =~ "signal:" || content =~ "→ action:")
    end)
  end

  defp tier_3_safe?(tier_3) do
    Enum.all?(tier_3, fn item ->
      !(item["content"] =~ ~r/neuroticism|extraversion|agreeableness/i) &&
        item["type"] != "experimental_trait" &&
        !(item["signal_source"] =~ "analysis_traits")
    end)
  end
end

# Run the test
TestStratifiedIntegration.run()
