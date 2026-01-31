#!/usr/bin/env elixir

# Integration test for Perimeter API endpoints
# Run from project root after starting server: elixir test_api_endpoints.exs

Mix.install([
  {:httpoison, "~> 2.2"},
  {:jason, "~> 1.4"}
])

defmodule ApiEndpointTest do
  def run(base_url \\ "http://localhost:4000") do
    IO.puts("\n=== Testing Prismatic Perimeter API Endpoints ===\n")
    IO.puts("Base URL: #{base_url}")

    endpoints = [
      # OpenAPI spec
      %{
        method: :get,
        path: "/api/perimeter/openapi.json",
        description: "OpenAPI Specification",
        headers: []
      },

      # Security Ratings
      %{
        method: :post,
        path: "/api/v1/security-ratings",
        description: "Create Security Rating",
        headers: ["X-API-Key": "***REMOVED***"],
        body: %{domain: "example.com", include_history: true}
      },
      %{
        method: :get,
        path: "/api/v1/security-ratings/example.com",
        description: "Get Security Rating",
        headers: ["X-API-Key": "***REMOVED***"]
      },

      # Asset Discovery
      %{
        method: :post,
        path: "/api/v1/asset-discovery",
        description: "Start Asset Discovery",
        headers: ["X-API-Key": "***REMOVED***"],
        body: %{target: "example.com", depth: "shallow"}
      },
      %{
        method: :get,
        path: "/api/v1/assets",
        description: "List Assets",
        headers: ["X-API-Key": "***REMOVED***"]
      },

      # Compliance
      %{
        method: :post,
        path: "/api/v1/compliance",
        description: "Assess Compliance",
        headers: ["X-API-Key": "***REMOVED***"],
        body: %{target: "example.com", frameworks: ["nis2", "zkb"]}
      },

      # Risk Scoring
      %{
        method: :post,
        path: "/api/v1/risk-score",
        description: "Calculate Risk Score",
        headers: ["X-API-Key": "***REMOVED***"],
        body: %{target: "example.com", include_factors: true}
      },

      # Vulnerabilities
      %{
        method: :get,
        path: "/api/v1/vulnerabilities",
        description: "List Vulnerabilities",
        headers: ["X-API-Key": "***REMOVED***"]
      }
    ]

    results = Enum.map(endpoints, fn endpoint ->
      test_endpoint(base_url, endpoint)
    end)

    # Summary
    success_count = Enum.count(results, & &1.success)
    total_count = length(results)

    IO.puts("\n=== Summary ===")
    IO.puts("Passed: #{success_count}/#{total_count}")

    if success_count == total_count do
      IO.puts("\n✓ All endpoints working correctly!")
    else
      IO.puts("\n✗ Some endpoints failed. Review the output above.")
    end
  end

  defp test_endpoint(base_url, endpoint) do
    url = "#{base_url}#{endpoint.path}"

    IO.puts("\n[#{String.upcase(to_string(endpoint.method))}] #{endpoint.description}")
    IO.puts("  URL: #{url}")

    headers = [{"Content-Type", "application/json"} | Map.get(endpoint, :headers, [])]

    result = case endpoint.method do
      :get ->
        HTTPoison.get(url, headers)
      :post ->
        body = Jason.encode!(Map.get(endpoint, :body, %{}))
        HTTPoison.post(url, body, headers)
    end

    case result do
      {:ok, response} ->
        status = response.status_code
        success = status >= 200 and status < 300

        if success do
          IO.puts("  ✓ Status: #{status}")

          # Try to parse JSON response
          case Jason.decode(response.body) do
            {:ok, json} ->
              keys = Map.keys(json) |> Enum.take(5) |> Enum.join(", ")
              IO.puts("  Response keys: #{keys}")
            {:error, _} ->
              IO.puts("  Response: #{String.slice(response.body, 0, 100)}...")
          end
        else
          IO.puts("  ✗ Status: #{status}")
          IO.puts("  Error: #{String.slice(response.body, 0, 200)}...")
        end

        %{endpoint: endpoint.path, success: success, status: status}

      {:error, error} ->
        IO.puts("  ✗ Connection error: #{inspect(error.reason)}")
        %{endpoint: endpoint.path, success: false, error: error.reason}
    end
  end
end

# Check if server is provided as argument
case System.argv() do
  [url] -> ApiEndpointTest.run(url)
  _ ->
    IO.puts("Note: You can specify a custom base URL as an argument")
    IO.puts("Example: elixir test_api_endpoints.exs http://localhost:4001")
    ApiEndpointTest.run()
end