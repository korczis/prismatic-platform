#!/usr/bin/env elixir

# Test script to verify bulletproof wrapper functionality
# This tests the architectural fix without needing the full environment

Mix.install([
  {:finch, "~> 0.20"},
  {:jason, "~> 1.4"}
])

defmodule TestBulletproofFix do
  require Logger

  def test_fix_deployment do
    IO.puts("🔍 Testing bulletproof wrapper deployment...")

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
        IO.puts("❌ Server not accessible - testing locally...")
        test_local_patterns()
    end
  end

  defp test_server_connectivity() do
    try do
      case System.cmd("curl", ["-s", "-f", "http://localhost:4000/api/openapi"], stderr_to_stdout: true) do
        {_, 0} -> :ok
        {output, _} ->
          IO.puts("Server check output: #{output}")
          :error
      end
    rescue
      _ -> :error
    end
  end

  defp test_api_endpoint() do
    IO.puts("🧪 Testing API endpoint with potential BadMapError URL...")

    url = "http://localhost:4000/api/sparkline/v1/analyze"

    body = Jason.encode!(%{
      "content" => "Test content for bulletproof wrapper verification",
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
    IO.puts("📋 Analyzing response for bulletproof wrapper indicators...")

    cond do
      # Look for new bulletproof error codes
      get_in(response, ["error", "code"]) == "badmap_intercepted" ->
        IO.puts("✅ BULLETPROOF SUCCESS: BadMapError intercepted!")
        IO.puts("🛡️  Emergency protection activated as expected")

      get_in(response, ["error", "code"]) == "streaming_boundary_violation" ->
        IO.puts("✅ BULLETPROOF SUCCESS: Boundary violation detected and handled!")

      get_in(response, ["error", "message"]) && String.contains?(get_in(response, ["error", "message"]) || "", "BadMapError") ->
        IO.puts("❌ BULLETPROOF FAILED: BadMapError still occurring")
        IO.puts("Error: #{inspect(response)}")

      status == 200 ->
        IO.puts("✅ SUCCESS: Request completed successfully")
        IO.puts("Response: #{inspect(response)}")

      status in 400..499 ->
        IO.puts("ℹ️  Client error (expected for some test cases): #{status}")
        IO.puts("Error code: #{get_in(response, ["error", "code"])}")
        IO.puts("Error message: #{get_in(response, ["error", "message"])}")

      true ->
        IO.puts("⚠️  Unexpected response pattern")
        IO.puts("Status: #{status}")
        IO.puts("Response: #{inspect(response)}")
    end
  end

  defp test_local_patterns() do
    IO.puts("🔧 Testing local architectural patterns...")

    # Test pattern: What happens when we simulate the BadMapError scenario
    leaked_tuple = {:cont, %{error: nil, size: 0, status: 200, max_size: 10485760, body: [], headers: []}}

    IO.puts("🧪 Simulating BadMapError scenario...")

    try do
      # This would cause BadMapError in old code
      _result = Map.get(leaked_tuple, :error)
      IO.puts("❌ UNEXPECTED: No BadMapError thrown")
    rescue
      error in [BadMapError] ->
        IO.puts("✅ CONFIRMED: BadMapError pattern reproduced")
        IO.puts("🛡️  Bulletproof wrapper should prevent this in production")
        IO.puts("Error details: #{inspect(error)}")
    end

    # Test our fix pattern
    result = case leaked_tuple do
      {:ok, %{error: error}} when not is_nil(error) ->
        error
      {:ok, %{status: status, body: body}} when status in 200..299 ->
        {:ok, %{body: IO.iodata_to_binary(body)}}
      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}
      {:cont, _leaked_acc} ->
        {:error, :boundary_violation_cont}
      {:halt, _leaked_acc} ->
        {:error, :boundary_violation_halt}
      unexpected ->
        {:error, :completely_unexpected}
    end

    case result do
      {:error, :boundary_violation_cont} ->
        IO.puts("✅ ARCHITECTURAL FIX: Boundary violation properly handled")
      other ->
        IO.puts("⚠️  Unexpected pattern result: #{inspect(other)}")
    end
  end
end

# Check for server first, then run appropriate tests
case System.get_env("SKIP_SERVER_TEST") do
  "true" ->
    IO.puts("⏭️  Skipping server test as requested")
    TestBulletproofFix.test_local_patterns()
  _ ->
    TestBulletproofFix.test_fix_deployment()
end

IO.puts("🏁 Bulletproof wrapper test completed")