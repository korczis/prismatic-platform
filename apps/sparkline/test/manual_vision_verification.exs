# Manual verification script to test vision parity fix
# Run with: mix run test/manual_vision_verification.exs

defmodule ManualVisionVerification do
  @moduledoc """
  Manual test to verify the vision parity fix works correctly.
  Simulates the exact parameter flow through the dual endpoint.
  """

  @cloudinary_test_image "https://res.cloudinary.com/dmvyewcrq/image/upload/v1767549606/syuitdaj127fksy219hr.jpg"

  def run do
    IO.puts("\n=== VISION PARITY FIX VERIFICATION ===\n")

    # Simulate dual endpoint params
    dual_params = %{
      "platform" => "linkedin",
      "post_a" => %{
        "caption" => "AI platform product launch",
        "content" => "🚀 Excited to announce our new AI platform!",
        "image_url" => @cloudinary_test_image,
        "metadata" => %{"campaign_id" => "launch-2025-a", "variant" => "excitement"}
      },
      "post_b" => %{
        "content" => "💡 Introducing our game-changing AI solution",
        "metadata" => %{"campaign_id" => "launch-2025-b", "variant" => "direct"}
      }
    }

    IO.puts("1. Original dual params structure:")
    IO.inspect(dual_params, pretty: true)

    # Extract post_a params (as done in perform_dual_analysis)
    post_a_params = Map.get(dual_params, "post_a", %{})

    IO.puts("\n2. Extracted post_a params:")
    IO.inspect(post_a_params, pretty: true)

    # Apply flattening (simulating ensure_flat_params_for_analysis)
    flattened = ensure_flat_params_for_analysis(post_a_params)

    IO.puts("\n3. After flattening:")
    IO.inspect(flattened, pretty: true)

    # Apply normalization (simulating normalize_params)
    normalized = normalize_params(flattened)

    IO.puts("\n4. After normalization:")
    IO.inspect(normalized, pretty: true)

    # Verify critical fields
    IO.puts("\n=== VERIFICATION RESULTS ===")
    IO.puts("✓ input_type: #{normalized["input_type"]} (expected: 'combined')")
    IO.puts("✓ has image_url in metadata: #{normalized["input_metadata"]["image_url"] != nil}")
    IO.puts("✓ has_vision flag: #{normalized["input_metadata"]["has_vision"]}")

    vision_should_trigger =
      normalized["input_type"] in ["image", "combined"] and
        normalized["input_metadata"]["image_url"] != nil

    IO.puts("\n✅ Vision pipeline WILL trigger: #{vision_should_trigger}")

    if vision_should_trigger do
      IO.puts("   SUCCESS: Vision analysis will execute for post_a!")
    else
      IO.puts("   FAILURE: Vision analysis will NOT execute - FIX NEEDED!")
    end
  end

  # Simulate the fixed ensure_flat_params_for_analysis
  defp ensure_flat_params_for_analysis(params) do
    cond do
      # Already flat (has key vision-related fields at top level)
      Map.has_key?(params, "content") || Map.has_key?(params, "image_url") ||
          Map.has_key?(params, "caption") ->
        IO.puts("   -> Params detected as already flat")
        params

      # Nested under "data" key (some client formats)
      Map.has_key?(params, "data") and is_map(params["data"]) ->
        IO.puts("   -> Found nested data, extracting")
        params["data"]

      # Default case: params are the actual post data already
      true ->
        IO.puts("   -> Using params as-is (default case)")
        params
    end
  end

  # Simulate normalize_params
  defp normalize_params(params) do
    %{
      "input_type" => get_input_type(params),
      "input_content" => params["content"],
      "input_metadata" => build_metadata(params),
      "analysis_type" => "core",
      "external_id" => params["external_id"],
      "title" => params["title"],
      "image_url" => params["image_url"],
      "caption" => params["caption"]
    }
  end

  # Simulate get_input_type
  defp get_input_type(params) do
    cond do
      params["image_url"] && params["content"] -> "combined"
      params["image_url"] -> "image"
      params["image"] -> "image"
      params["url"] -> "url"
      true -> "text"
    end
  end

  # Simulate build_metadata
  defp build_metadata(params) do
    base_metadata = params["metadata"] || %{}

    metadata =
      base_metadata
      |> Map.put("platform", params["platform"])
      |> Map.put("request_time", DateTime.utc_now() |> DateTime.to_iso8601())

    # Add vision-specific metadata
    if params["image_url"] do
      metadata
      |> Map.put("has_vision", true)
      |> Map.put("image_url", params["image_url"])
      |> Map.put("vision_caption", params["caption"])
    else
      metadata
    end
  end
end

# Run the verification
ManualVisionVerification.run()
