#!/usr/bin/env elixir
# Test script to verify DecisionLayerV2 is properly populated
# Run with: elixir test_decision_layer_fix.exs

Mix.install([
  {:jason, "~> 1.4"}
])

defmodule TestDecisionLayer do
  @staging_url "https://sparkline-staging.fly.dev"
  @local_url "http://localhost:4000"

  def run(environment \\ :staging) do
    base_url =
      case environment do
        :staging -> @staging_url
        :local -> @local_url
      end

    IO.puts("\n=== Testing DecisionLayerV2 Extensions ===")
    IO.puts("Environment: #{environment}")
    IO.puts("URL: #{base_url}/api/v1/jwt/analyze")

    # Test 1: Text-only viral content
    test_viral_text(base_url)

    # Test 2: Combined content
    test_combined_content(base_url)

    # Test 3: Baseline content (45-55% range)
    test_baseline_content(base_url)

    IO.puts("\n=== All tests complete ===")
  end

  defp test_viral_text(base_url) do
    IO.puts("\n📝 Test 1: Viral text content...")

    body =
      Jason.encode!(%{
        "text" =>
          "Just discovered this amazing new product that everyone needs to try! It literally changed my life overnight. Click the link in my bio to get 50% off TODAY ONLY!!! 🔥💯 #amazing #musthave #sale",
        "context" => %{
          "platform" => "instagram",
          "user_metrics" => %{"followers" => 50000, "engagement_rate" => 0.08}
        }
      })

    response = make_request("#{base_url}/api/v1/jwt/analyze", body)
    validate_response(response, "text-viral")
  end

  defp test_combined_content(base_url) do
    IO.puts("\n🖼️ Test 2: Combined text + image...")

    body =
      Jason.encode!(%{
        "text" => "Check out this amazing sunset!",
        "image_url" => "https://images.unsplash.com/photo-1506905925346-21bda4d32df4",
        "context" => %{
          "platform" => "instagram",
          "user_metrics" => %{"followers" => 1000}
        }
      })

    response = make_request("#{base_url}/api/v1/jwt/analyze", body)
    validate_response(response, "combined")
  end

  defp test_baseline_content(base_url) do
    IO.puts("\n📊 Test 3: Baseline content (45-55% range)...")

    body =
      Jason.encode!(%{
        "text" =>
          "Working on some new features today. Making good progress on the development roadmap.",
        "context" => %{
          "platform" => "linkedin",
          "user_metrics" => %{"followers" => 500}
        }
      })

    response = make_request("#{base_url}/api/v1/jwt/analyze", body)
    validate_response(response, "baseline")
  end

  defp make_request(url, body) do
    # Use curl to make the request
    cmd = """
    curl -s -X POST '#{url}' \
      -H 'Content-Type: application/json' \
      -d '#{body}'
    """

    {output, _exit_code} = System.cmd("sh", ["-c", cmd])

    case Jason.decode(output) do
      {:ok, json} ->
        json

      {:error, _} ->
        IO.puts("❌ Failed to parse response: #{output}")
        %{}
    end
  end

  defp validate_response(response, test_type) do
    # Check if extensions exists
    extensions = response["extensions"]

    if extensions do
      IO.puts("✅ extensions field exists")

      # Check if decision_layer exists
      decision_layer = extensions["decision_layer"]

      if decision_layer do
        IO.puts("✅ extensions.decision_layer exists")

        # Validate structure
        if decision_layer["version"] == "v2" do
          IO.puts("✅ decision_layer.version = 'v2'")
        else
          IO.puts("❌ decision_layer.version incorrect: #{inspect(decision_layer["version"])}")
        end

        if decision_layer["engagement_decision"] do
          IO.puts(
            "✅ decision_layer.engagement_decision = '#{decision_layer["engagement_decision"]}'"
          )
        else
          IO.puts("❌ decision_layer.engagement_decision missing")
        end

        if decision_layer["interpretation"] do
          IO.puts("✅ decision_layer.interpretation exists")
        else
          IO.puts("❌ decision_layer.interpretation missing")
        end

        # Check viral_potential for baseline test
        if test_type == "baseline" do
          viral_potential =
            get_in(response, ["analysis_traits", "virality_scores", "viral_potential"])

          if viral_potential && viral_potential >= 0.45 && viral_potential <= 0.55 do
            IO.puts(
              "✅ Baseline content in 45-55% range: #{Float.round(viral_potential * 100, 1)}%"
            )
          else
            IO.puts("⚠️ Baseline content outside 45-55% range: #{inspect(viral_potential)}")
          end
        end
      else
        IO.puts("❌ extensions.decision_layer is missing!")
        IO.puts("   extensions content: #{inspect(extensions)}")
      end
    else
      IO.puts("❌ extensions field is missing!")
      IO.puts("   Response keys: #{inspect(Map.keys(response))}")
    end

    # Also check analysis.decision
    if response["analysis"] && response["analysis"]["decision"] do
      IO.puts("✅ analysis.decision = '#{response["analysis"]["decision"]}'")
    else
      IO.puts("❌ analysis.decision missing or invalid")
    end
  end
end

# Run the tests
TestDecisionLayer.run(:staging)
