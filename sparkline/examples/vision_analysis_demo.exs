#!/usr/bin/env elixir

# Vision Analysis Demo Script
#
# This script demonstrates how to use the vision analysis API
# Run with: elixir examples/vision_analysis_demo.exs

defmodule VisionAnalysisDemo do
  @moduledoc """
  Demo script showing vision analysis capabilities.
  """

  @api_base "http://localhost:4000/api/v1"
  @api_key System.get_env("SPARKLINE_API_KEY") || "test-api-key"

  def run do
    IO.puts("\n=== Sparkline Vision Analysis Demo ===\n")

    # Demo 1: Image-only analysis
    demo_image_analysis()

    # Demo 2: Combined text + image
    demo_combined_analysis()

    # Demo 3: Cost tracking
    demo_cost_tracking()
  end

  defp demo_image_analysis do
    IO.puts("📸 Demo 1: Image-Only Analysis")
    IO.puts("=" |> String.duplicate(40))

    params = %{
      image_url: "https://picsum.photos/800/600",
      caption: "Random test image for analysis",
      platform: "instagram"
    }

    case send_request("/analyze", params) do
      {:ok, response} ->
        IO.puts("✅ Analysis created: #{response["data"]["id"]}")
        IO.puts("   Status: #{response["data"]["status"]}")
        IO.puts("   Type: #{response["data"]["input"]["type"]}")

        # Wait for completion (in production, poll the GET endpoint)
        Process.sleep(2000)

      {:error, reason} ->
        IO.puts("❌ Error: #{reason}")
    end

    IO.puts("")
  end

  defp demo_combined_analysis do
    IO.puts("🔄 Demo 2: Combined Text + Image Analysis")
    IO.puts("=" |> String.duplicate(40))

    params = %{
      content: "Check out this amazing growth trend! 📈 Our metrics are through the roof!",
      image_url: "https://picsum.photos/800/600",
      caption: "Q4 2024 performance dashboard",
      platform: "linkedin",
      metadata: %{
        department: "marketing",
        campaign: "year-end-review"
      }
    }

    case send_request("/analyze", params) do
      {:ok, response} ->
        IO.puts("✅ Combined analysis created: #{response["data"]["id"]}")
        IO.puts("   Text preview: #{String.slice(params.content, 0..30)}...")
        IO.puts("   Has vision: #{response["data"]["input"]["metadata"]["has_vision"]}")

      {:error, reason} ->
        IO.puts("❌ Error: #{reason}")
    end

    IO.puts("")
  end

  defp demo_cost_tracking do
    IO.puts("💰 Demo 3: Cost Tracking Simulation")
    IO.puts("=" |> String.duplicate(40))

    # Simulate a completed analysis with cost data
    mock_result = %{
      "confidence_score" => 0.72,
      "vision_analysis" => %{
        "confidence" => 0.65,
        "cost" => %{
          "ocr" => 0.05,
          "vision_llm" => 0.18,
          "total" => 0.23,
          "currency" => "USD"
        },
        "warnings" => [
          "Low text clarity",
          "Unsourced statistics detected"
        ],
        "perception" => %{
          "visible_text" => "Growth: 45% YoY",
          "visual_elements" => %{
            "charts" => true,
            "logos" => false,
            "faces" => false
          }
        },
        "truth_laundering" => %{
          "detected" => true,
          "score" => 0.72,
          "specific_issues" => [
            "Chart lacks source attribution",
            "Visual authority without methodology"
          ]
        }
      }
    }

    display_cost_breakdown(mock_result)
    display_warnings(mock_result)
    display_truth_laundering(mock_result)

    IO.puts("")
  end

  defp display_cost_breakdown(result) do
    cost = result["vision_analysis"]["cost"]
    IO.puts("\n💵 Cost Breakdown:")
    IO.puts("   OCR:        $#{format_cost(cost["ocr"])}")
    IO.puts("   Vision LLM: $#{format_cost(cost["vision_llm"])}")
    IO.puts("   ---")
    IO.puts("   Total:      $#{format_cost(cost["total"])}")
    IO.puts("   Budget:     $0.30 (#{Float.round(cost["total"] / 0.30 * 100, 1)}% used)")
  end

  defp display_warnings(result) do
    warnings = result["vision_analysis"]["warnings"]
    if warnings && length(warnings) > 0 do
      IO.puts("\n⚠️  Warnings:")
      Enum.each(warnings, fn warning ->
        IO.puts("   • #{warning}")
      end)
    end
  end

  defp display_truth_laundering(result) do
    tl = result["vision_analysis"]["truth_laundering"]
    if tl["detected"] do
      IO.puts("\n🔍 Truth Laundering Analysis:")
      IO.puts("   Detected: YES (score: #{Float.round(tl["score"], 2)})")
      IO.puts("   Issues:")
      Enum.each(tl["specific_issues"], fn issue ->
        IO.puts("     • #{issue}")
      end)
    else
      IO.puts("\n✅ Truth Laundering: Not detected")
    end
  end

  defp format_cost(amount) when is_number(amount) do
    :io_lib.format("~.3f", [amount]) |> to_string()
  end
  defp format_cost(_), do: "0.000"

  defp send_request(endpoint, params) do
    url = @api_base <> endpoint
    headers = [
      {"Authorization", "Bearer #{@api_key}"},
      {"Content-Type", "application/json"}
    ]

    body = Jason.encode!(params)

    # In a real implementation, use HTTPoison or Req
    # This is a mock for demonstration
    mock_response(endpoint, params)
  end

  defp mock_response("/analyze", %{image_url: _} = params) do
    {:ok, %{
      "data" => %{
        "id" => "#{:rand.uniform(9999)}",
        "status" => "accepted",
        "input" => %{
          "type" => if(params[:content], do: "combined", else: "image"),
          "metadata" => %{
            "has_vision" => true,
            "vision_caption" => params[:caption]
          }
        }
      }
    }}
  end

  defp mock_response(_, _), do: {:error, "Unknown endpoint"}
end

# Run the demo
VisionAnalysisDemo.run()

IO.puts("\n✨ Demo complete!")
IO.puts("\nTo use in production:")
IO.puts("1. Set SPARKLINE_API_KEY environment variable")
IO.puts("2. Replace mock_response with actual HTTP calls")
IO.puts("3. Implement proper error handling and retries")
IO.puts("4. Poll GET /api/v1/analyses/:id for results\n")