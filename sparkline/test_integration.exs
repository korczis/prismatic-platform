#!/usr/bin/env elixir

# Integration test for Platform Algorithm Lens
# Tests actual integration with CoreEngine

defmodule IntegrationTest do
  def test_full_analysis do
    IO.puts("\n🏹 ARCHER SUPREME INTEGRATION TEST - Platform Algorithm Lens\n")
    IO.puts("=" <> String.duplicate("=", 78))

    # Test content
    content = """
    Just launched our new AI-powered productivity tool! 🚀

    Check it out at example.com/launch

    #AI #Productivity #Startup #Tech #Innovation
    """

    input = %{
      "content" => content,
      "platform" => "linkedin",
      "metadata" => %{
        "author" => "test_user"
      }
    }

    IO.puts("\nTesting with content:")
    IO.puts(content)
    IO.puts("\nTarget platform: LinkedIn")
    IO.puts("\n" <> String.duplicate("-", 80))

    # Run analysis
    IO.puts("\n📊 Running CoreEngine analysis...")

    case Sparkline.Analysis.CoreEngine.analyze(input) do
      {:ok, result} ->
        IO.puts("✅ Analysis successful!")
        IO.puts("\n🎯 Key Results:")
        IO.puts("  Verdict: #{result.verdict}")
        IO.puts("  Confidence: #{result.confidence}")
        IO.puts("  Platform Score: #{get_in(result, [:platform_analysis, "linkedin", :score])}")

        # Check for algorithmic_lens
        if Map.has_key?(result, :algorithmic_lens) do
          IO.puts("\n✅ ALGORITHMIC LENS DETECTED!")
          lens = result.algorithmic_lens

          IO.puts("\n📱 Platform Lens Analysis:")

          Enum.each(lens.platform_lens, fn {platform, data} ->
            IO.puts("\n  #{String.upcase(to_string(platform))}:")
            IO.puts("    Reach Score: #{data.reach_score}")
            IO.puts("    Compatibility: #{data.compatibility}")
            IO.puts("    Risk Level: #{data.risk_level}")

            if data.algorithm_factors do
              IO.puts("    Algorithm Factors:")

              Enum.each(data.algorithm_factors, fn factor ->
                IO.puts("      - #{factor.type}: #{factor.strength} (#{factor.explanation})")
              end)
            end
          end)

          IO.puts("\n📊 Summary:")
          IO.puts("  Primary Tension: #{lens.summary.primary_tension}")
          IO.puts("  Divergence Score: #{lens.summary.divergence_score}")
          IO.puts("  Disclaimer: #{lens.summary.disclaimer}")

          if lens.epistemic_conflicts && length(lens.epistemic_conflicts) > 0 do
            IO.puts("\n⚠️  Epistemic Conflicts:")

            Enum.each(lens.epistemic_conflicts, fn conflict ->
              IO.puts("  - #{conflict.type}: #{conflict.description}")
              IO.puts("    Threshold: #{conflict.threshold_violated}")
            end)
          end

          # Test JSON encoding
          IO.puts("\n🔧 Testing JSON encoding...")

          case Jason.encode(result) do
            {:ok, _json} ->
              IO.puts("✅ Result is JSON-encodable!")

            {:error, reason} ->
              IO.puts("❌ JSON encoding failed: #{inspect(reason)}")
          end
        else
          IO.puts("\n❌ ALGORITHMIC LENS NOT FOUND IN RESULT!")
          IO.puts("Available keys: #{inspect(Map.keys(result))}")
        end

      {:error, reason} ->
        IO.puts("❌ Analysis failed: #{inspect(reason)}")
    end

    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("🏹 ARCHER SUPREME - Integration Test Complete")
  end

  def test_multiple_platforms do
    IO.puts("\n\n📱 Testing Multiple Platforms...")
    IO.puts(String.duplicate("-", 80))

    platforms = ["linkedin", "x", "instagram", "tiktok", "threads"]

    content = "Breaking: Major tech announcement coming tomorrow! Stay tuned! 🔥"

    Enum.each(platforms, fn platform ->
      input = %{
        "content" => content,
        "platform" => platform,
        "metadata" => %{"author" => "test_user"}
      }

      case Sparkline.Analysis.CoreEngine.analyze(input) do
        {:ok, result} ->
          lens_data =
            get_in(result, [:algorithmic_lens, :platform_lens, String.to_existing_atom(platform)])

          if lens_data do
            IO.puts(
              "\n#{String.upcase(platform)}: Reach=#{lens_data.reach_score}, Risk=#{lens_data.risk_level}"
            )
          else
            IO.puts("\n#{String.upcase(platform)}: No lens data")
          end

        {:error, _} ->
          IO.puts("\n#{String.upcase(platform)}: Analysis failed")
      end
    end)
  end
end

# Run the tests
IntegrationTest.test_full_analysis()
IntegrationTest.test_multiple_platforms()
