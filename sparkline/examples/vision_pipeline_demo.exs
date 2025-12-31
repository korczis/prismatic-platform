#!/usr/bin/env elixir

# Vision Analysis Pipeline Demo
# Shows the complete integration of all vision components

Mix.install([
  {:sparkline, path: ".", runtime: false}
])

defmodule VisionPipelineDemo do
  @moduledoc """
  Demonstration of the complete vision analysis pipeline.
  """

  alias Sparkline.Vision.Analyzer

  def run do
    IO.puts("\n========================================")
    IO.puts("   Vision Analysis Pipeline Demo")
    IO.puts("========================================\n")

    # Demo scenarios with different confidence levels and contexts
    scenarios = [
      %{
        name: "High Confidence Scientific Chart",
        image_url: "https://example.com/scientific-chart.png",
        opts: [
          base_epistemic_confidence: 0.85,
          epistemic_context: %{
            sources: ["Nature Journal 2024", "peer-reviewed study"],
            methodology: %{
              sample_size: 5000,
              limitations_noted: true,
              statistical_methods: true
            },
            data_source: "WHO Global Health Observatory",
            peer_review_indicators: %{journal_mentioned: true, doi_present: true}
          },
          provider: :openai,
          platform: :linkedin
        ],
        expected: "Should maintain high confidence due to strong evidence"
      },
      %{
        name: "Viral Infographic with No Sources",
        image_url: "https://example.com/viral-infographic.png",
        opts: [
          base_epistemic_confidence: 0.45,
          epistemic_context: %{
            sources: [],
            methodology: %{},
            data_available: false
          },
          provider: :anthropic,
          platform: :instagram
        ],
        expected: "Should detect truth laundering and reduce confidence"
      },
      %{
        name: "Corporate Dashboard Screenshot",
        image_url: "https://example.com/dashboard.png",
        opts: [
          base_epistemic_confidence: 0.60,
          epistemic_context: %{
            sources: ["Internal analytics platform"],
            data_source: "Company CRM",
            collection_date: "2024-12",
            original_context: true
          },
          include_ocr: true,
          platform: :twitter
        ],
        expected: "Moderate confidence with potential authority gap warnings"
      }
    ]

    # Run each scenario
    Enum.each(scenarios, &run_scenario/1)

    IO.puts("\n========================================")
    IO.puts("   Demo Complete!")
    IO.puts("========================================\n")
  end

  defp run_scenario(scenario) do
    IO.puts("\n----------------------------------------")
    IO.puts("Scenario: #{scenario.name}")
    IO.puts("Expected: #{scenario.expected}")
    IO.puts("----------------------------------------\n")

    # For demo purposes, we'll use mock image data
    mock_image_data = generate_mock_image_data(scenario.name)

    # Run the complete pipeline
    case Analyzer.analyze(mock_image_data, scenario.opts) do
      {:ok, result} ->
        display_results(result)
        analyze_outcome(result, scenario)

      {:error, reason} ->
        IO.puts("❌ Analysis failed: #{inspect(reason)}")
    end

    # Add delay between scenarios for readability
    Process.sleep(500)
  end

  defp generate_mock_image_data(scenario_name) do
    # Generate different mock data based on scenario
    case scenario_name do
      "High Confidence Scientific Chart" ->
        # Simulate high-quality scientific chart data
        "mock_scientific_chart_binary_data"

      "Viral Infographic with No Sources" ->
        # Simulate flashy infographic without sources
        "mock_viral_infographic_binary_data"

      "Corporate Dashboard Screenshot" ->
        # Simulate corporate dashboard
        "mock_dashboard_binary_data"

      _ ->
        "mock_generic_image_data"
    end
  end

  defp display_results(result) do
    IO.puts("📊 Analysis Results:")
    IO.puts("   Request ID: #{result.request_id}")
    IO.puts("   Processing Time: #{result.processing_time_ms}ms")

    # Confidence Analysis
    IO.puts("\n🎯 Confidence Analysis:")
    IO.puts("   Base Epistemic: #{format_percentage(result.base_epistemic_confidence)}")
    IO.puts("   Final Confidence: #{format_percentage(result.confidence.final)}")
    confidence_change = result.confidence.final - result.base_epistemic_confidence
    change_symbol = if confidence_change < 0, do: "↓", else: if confidence_change > 0, do: "↑", else: "→"
    IO.puts("   Change: #{change_symbol} #{format_percentage(abs(confidence_change))}")

    # Safety Checks
    IO.puts("\n🛡️ Safety Checks:")
    IO.puts("   Hallucination Guard: #{if result.hallucination_guard.guard_applied, do: "✓ Applied", else: "✗ Skipped"}")
    if result.hallucination_guard.unreadable_count > 0 do
      IO.puts("     └─ Unreadable regions: #{result.hallucination_guard.unreadable_count}")
    end

    IO.puts("   Truth Laundering Risk: #{format_risk_level(result.truth_laundering.risk_level)}")
    if result.truth_laundering.authority_gap > 0.15 do
      IO.puts("     └─ Authority Gap: #{format_percentage(result.truth_laundering.authority_gap)}")
    end

    # Algorithmic Analysis (if present)
    if result.algorithmic_analysis do
      IO.puts("\n📈 Algorithmic Lens (Educational):")
      IO.puts("   Amplification Potential: #{format_percentage(result.algorithmic_analysis.amplification_potential)}")
      if length(result.algorithmic_analysis.educational_insights) > 0 do
        IO.puts("   Key Insights:")
        Enum.take(result.algorithmic_analysis.educational_insights, 3)
        |> Enum.each(fn insight ->
          IO.puts("     • #{insight}")
        end)
      end
    end

    # Warnings
    if length(result.warnings) > 0 do
      IO.puts("\n⚠️ Warnings:")
      result.warnings
      |> Enum.take(5)
      |> Enum.each(fn warning ->
        severity_icon = case warning.severity do
          :critical -> "🔴"
          :high -> "🟠"
          :medium -> "🟡"
          _ -> "🟢"
        end
        IO.puts("   #{severity_icon} [#{warning.source}] #{warning.message}")
      end)
    end

    # Recommendations
    if result.recommendations.for_consumers != [] or result.recommendations.for_creators != [] do
      IO.puts("\n💡 Recommendations:")

      if result.recommendations.for_consumers != [] do
        IO.puts("   For Consumers:")
        Enum.take(result.recommendations.for_consumers, 3)
        |> Enum.each(fn rec ->
          IO.puts("     • #{rec}")
        end)
      end

      if result.recommendations.for_creators != [] do
        IO.puts("   For Creators:")
        Enum.take(result.recommendations.for_creators, 3)
        |> Enum.each(fn rec ->
          IO.puts("     • #{rec}")
        end)
      end
    end

    # Cost
    IO.puts("\n💰 Cost Analysis:")
    IO.puts("   OCR: $#{Decimal.to_string(result.cost.ocr)}")
    IO.puts("   Vision LLM: $#{Decimal.to_string(result.cost.vision_llm)}")
    IO.puts("   Total: $#{Decimal.to_string(result.cost.total)} #{result.cost.currency}")
  end

  defp analyze_outcome(result, scenario) do
    IO.puts("\n📋 Outcome Analysis:")

    # Check if outcome matches expectation
    confidence_decreased = result.confidence.final < result.base_epistemic_confidence
    truth_laundering_detected = result.truth_laundering.risk_level not in [:none, :low]

    case scenario.name do
      "High Confidence Scientific Chart" ->
        if !confidence_decreased and result.confidence.final >= 0.80 do
          IO.puts("   ✅ As expected: High confidence maintained with strong evidence")
        else
          IO.puts("   ⚠️ Unexpected: Confidence was reduced despite strong evidence")
        end

      "Viral Infographic with No Sources" ->
        if truth_laundering_detected and confidence_decreased do
          IO.puts("   ✅ As expected: Truth laundering detected, confidence reduced")
        else
          IO.puts("   ⚠️ Unexpected: Failed to detect issues with unsourced content")
        end

      "Corporate Dashboard Screenshot" ->
        if result.truth_laundering.risk_level in [:medium, :high] do
          IO.puts("   ✅ As expected: Moderate authority gap detected")
        else
          IO.puts("   ⚠️ Different than expected risk assessment")
        end

      _ ->
        IO.puts("   ℹ️ Analysis complete")
    end
  end

  defp format_percentage(value) when is_float(value) do
    "#{Float.round(value * 100, 1)}%"
  end
  defp format_percentage(_), do: "N/A"

  defp format_risk_level(:critical), do: "🔴 Critical"
  defp format_risk_level(:high), do: "🟠 High"
  defp format_risk_level(:medium), do: "🟡 Medium"
  defp format_risk_level(:low), do: "🟢 Low"
  defp format_risk_level(_), do: "⚪ None"
end

# Run the demo
VisionPipelineDemo.run()