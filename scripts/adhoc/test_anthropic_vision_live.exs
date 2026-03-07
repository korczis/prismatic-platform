#!/usr/bin/env elixir

# Test script to verify Anthropic vision provider is working
# This will make a real API call to Claude vision

Mix.install([
  {:finch, "~> 0.20"},
  {:jason, "~> 1.4"}
])

defmodule TestAnthropicVision do
  require Logger

  def test_vision_analysis do
    IO.puts("🔍 Testing Anthropic Vision Provider...")

    # Start Finch for HTTP requests
    case Finch.start_link(name: TestFinch) do
      {:ok, _} ->
        IO.puts("✅ Finch started successfully")
      {:error, reason} ->
        IO.puts("❌ Finch start failed: #{inspect(reason)}")
        exit(:finch_failed)
    end

    # Check if server is accessible
    case test_server_connectivity() do
      :ok ->
        IO.puts("✅ Server connectivity verified")
        test_api_endpoint()
      :error ->
        IO.puts("❌ Server not accessible")
        IO.puts("Please start the server with: ANTHROPIC_API_KEY=sk-ant-... VISION_PROVIDER=anthropic mix phx.server")
    end
  end

  defp test_server_connectivity do
    try do
      case System.cmd("curl", ["-s", "-f", "http://localhost:4000/api/openapi"], stderr_to_stdout: true) do
        {_, 0} -> :ok
        _ -> :error
      end
    rescue
      _ -> :error
    end
  end

  defp test_api_endpoint do
    IO.puts("🧪 Testing API endpoint with image analysis (Anthropic provider)...")

    url = "http://localhost:4000/api/sparkline/v1/analyze"

    # Use a real image URL for testing
    body = Jason.encode!(%{
      "content" => "Test content for vision analysis with Anthropic Claude",
      "image_url" => "https://upload.wikimedia.org/wikipedia/commons/thumb/a/a9/Example.jpg/1200px-Example.jpg",
      "platform" => "x",
      "timing" => "standard"
    })

    headers = [
      {"Content-Type", "application/json"},
      {"Accept", "application/json"}
    ]

    request = Finch.build(:post, url, headers, body)

    case Finch.request(request, TestFinch, receive_timeout: 30_000) do
      {:ok, %{status: status, body: response_body}} ->
        IO.puts("📊 Response Status: #{status}")

        case Jason.decode(response_body) do
          {:ok, decoded} ->
            analyze_response(decoded, status)
          {:error, json_error} ->
            IO.puts("❌ JSON decode error: #{inspect(json_error)}")
            IO.puts("Raw response: #{response_body}")
        end

      {:error, error} ->
        IO.puts("❌ Request failed: #{inspect(error)}")
    end
  end

  defp analyze_response(response, status) do
    IO.puts("📋 Analyzing response for vision provider...")

    cond do
      # Check if vision analysis was performed
      get_in(response, ["vision_analysis"]) ->
        IO.puts("✅ ANTHROPIC VISION SUCCESS: Vision analysis present")
        IO.puts("🎯 Provider: #{get_in(response, ["vision_analysis", "provider"]) || "unknown"}")

        if get_in(response, ["vision_analysis", "scene_description"]) do
          IO.puts("📸 Scene: #{String.slice(get_in(response, ["vision_analysis", "scene_description"]), 0..100)}...")
        end

        if get_in(response, ["vision_analysis", "cost"]) do
          IO.puts("💰 Cost: $#{get_in(response, ["vision_analysis", "cost", "total"])}")
        end

      # Check for mock mode indicator
      get_in(response, ["metadata", "provider"]) == "mock" ->
        IO.puts("⚠️  MOCK MODE: Vision provider is still in mock mode")
        IO.puts("Check ANTHROPIC_API_KEY and VISION_PROVIDER environment variables")

      status == 200 ->
        IO.puts("✅ SUCCESS: Request completed successfully")
        IO.puts("Response keys: #{inspect(Map.keys(response))}")

      status in 400..499 ->
        IO.puts("ℹ️  Client error: #{status}")
        IO.puts("Error code: #{get_in(response, ["error", "code"])}")
        IO.puts("Error message: #{get_in(response, ["error", "message"])}")

      true ->
        IO.puts("⚠️  Unexpected response pattern")
        IO.puts("Status: #{status}")
        IO.puts("Response: #{inspect(response)}")
    end
  end
end

# Check for environment variables
anthropic_key = System.get_env("ANTHROPIC_API_KEY")
vision_provider = System.get_env("VISION_PROVIDER")

if anthropic_key && vision_provider == "anthropic" do
  IO.puts("✅ Environment configured for Anthropic vision")
  TestAnthropicVision.test_vision_analysis()
else
  IO.puts("❌ Missing environment configuration")
  IO.puts("Please set: ANTHROPIC_API_KEY and VISION_PROVIDER=anthropic")
  IO.puts("")
  IO.puts("Example:")
  IO.puts("  export ANTHROPIC_API_KEY='sk-ant-...'")
  IO.puts("  export VISION_PROVIDER='anthropic'")
  IO.puts("  elixir #{__ENV__.file}")
end

IO.puts("🏁 Test completed")
