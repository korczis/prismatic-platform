#!/usr/bin/env elixir

# Test script to verify the image ingestion fix works
# This will test the API directly without needing to run the full server

Mix.install([
  {:finch, "~> 0.13"},
  {:jason, "~> 1.3"}
])

defmodule TestImageFix do
  require Logger

  def test_api_call do
    # Start Finch
    {:ok, _} = Finch.start_link(name: TestFinch)

    url = "http://localhost:4000/api/sparkline/v1/analyze"

    body = Jason.encode!(%{
      "content" => "Test content",
      "image_url" => "https://upload.wikimedia.org/wikipedia/commons/thumb/a/a9/Example.jpg/1200px-Example.jpg",
      "platform" => "x",
      "timing" => "standard"
    })

    headers = [
      {"Content-Type", "application/json"},
      {"Accept", "application/json"}
    ]

    request = Finch.build(:post, url, headers, body)

    case Finch.request(request, TestFinch) do
      {:ok, %{status: status, body: response_body}} ->
        IO.puts("Status: #{status}")
        IO.puts("Response: #{response_body}")

        case Jason.decode(response_body) do
          {:ok, decoded} ->
            IO.puts("Decoded response: #{inspect(decoded)}")
            check_for_badmap_error(decoded)
          {:error, _} ->
            IO.puts("Could not decode JSON response")
        end

      {:error, error} ->
        IO.puts("Request failed: #{inspect(error)}")
    end
  end

  defp check_for_badmap_error(response) do
    error_message = get_in(response, ["error", "message"]) ||
                   get_in(response, ["error"]) ||
                   inspect(response)

    if String.contains?(error_message, "BadMapError") or
       String.contains?(error_message, "{:cont,") do
      IO.puts("❌ BADMAP ERROR STILL PRESENT!")
      IO.puts("Error: #{error_message}")
    else
      IO.puts("✅ No BadMapError detected - fix appears to be working")
    end
  end
end

# Check if server is running first
case System.cmd("curl", ["-s", "http://localhost:4000/api/openapi"]) do
  {_, 0} ->
    IO.puts("Server appears to be running, testing API...")
    TestImageFix.test_api_call()
  _ ->
    IO.puts("❌ Server not running on localhost:4000")
    IO.puts("Please start the server with: mix phx.server")
end