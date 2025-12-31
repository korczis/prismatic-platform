#!/usr/bin/env elixir

# Demo script for Algorithmic Lens (Educational Analysis)
#
# This demonstrates the EDUCATIONAL analysis of platform amplification signals.
# It explains what algorithms might favor but does NOT provide optimization strategies.

# Add the lib directory to the code path
Code.prepend_path("_build/dev/lib/sparkline/ebin")

defmodule AlgorithmicLensDemo do
  alias Sparkline.Vision.PerceptionResult
  alias Sparkline.Vision.Algorithmic.Lens

  def run do
    IO.puts """
    ========================================
    ALGORITHMIC LENS DEMO (EDUCATIONAL ONLY)
    ========================================

    This demo shows how the Algorithmic Lens analyzes images
    for platform amplification signals in an EDUCATIONAL manner.

    Remember: This is for understanding, NOT optimization!
    """

    # Demo 1: Social media post with faces
    demo_social_post()
    IO.puts "\n" <> String.duplicate("=", 60) <> "\n"

    # Demo 2: Data visualization
    demo_data_viz()
    IO.puts "\n" <> String.duplicate("=", 60) <> "\n"

    # Demo 3: Meme format
    demo_meme_format()
  end

  defp demo_social_post do
    IO.puts "\n📱 DEMO 1: Social Media Post with Faces\n"

    perception = %PerceptionResult{
      text_regions: [
        %{text: "5 Tips for Success", confidence: 0.95},
        %{text: "Swipe to learn more →", confidence: 0.90}
      ],
      scene_description: "A bright, colorful image showing three people smiling directly at the camera with eye contact. Professional quality photo with vibrant colors and clear composition.",
      ocr_confidence: 0.92,
      vision_confidence: 0.95,
      cost_breakdown: %{total: 0.05},
      provider_metadata: %{vision: %{provider: :openai}}
    }

    case Lens.analyze_amplification(perception, platform: :instagram) do
      {:ok, result} ->
        IO.puts "Platform: Instagram"
        IO.puts "Amplification Potential: #{format_score(result.amplification_potential)}"
        IO.puts "\nDetected Signals:"

        result.detected_signals
        |> Enum.sort_by(fn {_k, v} -> -Map.get(v, :score, 0) end)
        |> Enum.take(5)
        |> Enum.each(fn {signal, data} ->
          IO.puts "  • #{format_signal_name(signal)}: #{format_strength(data.score)}"
        end)

        IO.puts "\nEducational Insights:"
        result.educational_insights
        |> Enum.take(3)
        |> Enum.each(&IO.puts("  • #{&1}"))

        IO.puts "\n⚠️  Key Warning:"
        result.warnings
        |> List.first()
        |> then(&IO.puts("  #{&1}"))

      {:error, reason} ->
        IO.puts "Analysis failed: #{inspect(reason)}"
    end
  end

  defp demo_data_viz do
    IO.puts "\n📊 DEMO 2: Data Visualization\n"

    perception = %PerceptionResult{
      text_regions: [
        %{text: "Q4 Revenue Growth: 45%", confidence: 0.98},
        %{text: "Source: Annual Report 2024", confidence: 0.85}
      ],
      scene_description: "Professional infographic with bar charts and line graphs showing business metrics. Clean design with company branding.",
      ocr_confidence: 0.91,
      vision_confidence: 0.93,
      cost_breakdown: %{total: 0.05},
      provider_metadata: %{}
    }

    case Lens.analyze_amplification(perception, platform: :linkedin) do
      {:ok, result} ->
        IO.puts "Platform: LinkedIn"
        IO.puts "Amplification Potential: #{format_score(result.amplification_potential)}"

        IO.puts "\nCategory Scores:"
        result.category_scores
        |> Enum.sort_by(fn {_k, v} -> -v.normalized_score end)
        |> Enum.each(fn {_category, data} ->
          IO.puts "  • #{data.name}: #{format_strength(data.normalized_score)}"
          IO.puts "    └─ #{data.educational_value}"
        end)

        IO.puts "\nRecommendations for Creators:"
        result.recommendations.for_creators
        |> Enum.take(2)
        |> Enum.each(&IO.puts("  • #{&1}"))

      {:error, reason} ->
        IO.puts "Analysis failed: #{inspect(reason)}"
    end
  end

  defp demo_meme_format do
    IO.puts "\n😂 DEMO 3: Meme Format\n"

    perception = %PerceptionResult{
      text_regions: [
        %{text: "NOBODY:", confidence: 0.95},
        %{text: "ABSOLUTELY NOBODY:", confidence: 0.95},
        %{text: "ME AT 3AM: *watching random videos*", confidence: 0.90}
      ],
      scene_description: "Meme format with text overlays and reaction image",
      ocr_confidence: 0.93,
      vision_confidence: 0.88,
      cost_breakdown: %{total: 0.05},
      provider_metadata: %{}
    }

    case Lens.analyze_amplification(perception, platform: :twitter, verbose: true) do
      {:ok, result} ->
        IO.puts "Platform: Twitter"
        IO.puts "Amplification Potential: #{format_score(result.amplification_potential)}"

        # Generate and display full report
        report = Lens.generate_report(result)

        # Display just the key sections
        report
        |> String.split("\n")
        |> Enum.filter(&String.contains?(&1, ["DETECTED", "CATEGORY", "EDUCATIONAL", "WARNING"]))
        |> Enum.take(10)
        |> Enum.each(&IO.puts/1)

        IO.puts "\n💡 Educational Context:"
        IO.puts "Meme formats spread quickly because they:"
        IO.puts "  • Use familiar templates (reduced cognitive load)"
        IO.puts "  • Enable quick remixing and personalization"
        IO.puts "  • Create in-group understanding"
        IO.puts "\n  ⚠️ But can also spread misinformation rapidly!"

      {:error, reason} ->
        IO.puts "Analysis failed: #{inspect(reason)}"
    end
  end

  defp format_score(score) when score > 0.8, do: "HIGH (#{Float.round(score, 2)})"
  defp format_score(score) when score > 0.6, do: "MODERATE-HIGH (#{Float.round(score, 2)})"
  defp format_score(score) when score > 0.4, do: "MODERATE (#{Float.round(score, 2)})"
  defp format_score(score) when score > 0.2, do: "LOW-MODERATE (#{Float.round(score, 2)})"
  defp format_score(score), do: "LOW (#{Float.round(score, 2)})"

  defp format_strength(score) when is_float(score), do: Float.round(score, 2)
  defp format_strength(score), do: score

  defp format_signal_name(signal) do
    signal
    |> to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end
end

# Run the demo
AlgorithmicLensDemo.run()