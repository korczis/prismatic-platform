#!/usr/bin/env elixir

# CER Deployment Testing Script
# Validates Critical Entity Resilience (CER) system after deployment
# Exit codes: 0 = success, 1 = failure

defmodule CerDeploymentTest do
  @moduledoc """
  Automated CER deployment validation script.
  Tests all critical CER endpoints and functionality.
  """

  require Logger

  @default_base_url "http://localhost:4000"
  @production_url "https://#{System.get_env("FLY_APP_NAME", "prismatic-prod")}.fly.dev"
  @timeout 5_000 # 5 seconds max per request

  # Color codes for output
  @green "\e[32m"
  @red "\e[31m"
  @yellow "\e[33m"
  @blue "\e[34m"
  @reset "\e[0m"

  def run(args \\ []) do
    base_url = parse_env(args)

    IO.puts("\n#{@blue}==========================================#{@reset}")
    IO.puts("#{@blue}    CER Deployment Validation Tests      #{@reset}")
    IO.puts("#{@blue}==========================================#{@reset}")
    IO.puts("Target: #{base_url}")
    IO.puts("Timestamp: #{DateTime.utc_now() |> DateTime.to_iso8601()}")
    IO.puts("#{@blue}==========================================#{@reset}\n")

    results = [
      test_health_endpoint(base_url),
      test_cer_health_endpoint(base_url),
      test_vetting_endpoint_ico(base_url),
      test_vetting_endpoint_vetting_id(base_url),
      test_screening_endpoint(base_url),
      test_risk_assessment_endpoint(base_url),
      test_website_pages(base_url),
      test_response_times(base_url)
    ]

    # Summary
    IO.puts("\n#{@blue}==========================================#{@reset}")
    IO.puts("#{@blue}              TEST SUMMARY                #{@reset}")
    IO.puts("#{@blue}==========================================#{@reset}")

    passed = Enum.count(results, & &1)
    failed = Enum.count(results, &(!&1))
    total = length(results)

    if passed == total do
      IO.puts("#{@green}✅ ALL TESTS PASSED (#{passed}/#{total})#{@reset}")
      IO.puts("#{@green}Deployment validation SUCCESSFUL#{@reset}")
      System.halt(0)
    else
      IO.puts("#{@red}❌ TESTS FAILED (#{failed}/#{total} failed)#{@reset}")
      IO.puts("#{@yellow}⚠️  Deployment may have issues - review failures above#{@reset}")
      System.halt(1)
    end
  end

  defp parse_env(args) do
    cond do
      "--production" in args or "--prod" in args ->
        @production_url
      "--url" in args ->
        idx = Enum.find_index(args, &(&1 == "--url"))
        if idx && idx + 1 < length(args) do
          Enum.at(args, idx + 1)
        else
          @default_base_url
        end
      true ->
        @default_base_url
    end
  end

  # Test 1: Main health endpoint
  defp test_health_endpoint(base_url) do
    IO.puts("\n#{@yellow}Test 1: Main Health Endpoint#{@reset}")
    url = "#{base_url}/api/health"

    case make_request(:get, url) do
      {:ok, %{status_code: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, data} ->
            if data["overall"] == "healthy" do
              IO.puts("  #{@green}✅ Main health check: HEALTHY#{@reset}")
              IO.puts("  └─ Components: #{data["healthy_count"]}/#{data["total_count"]} healthy")
              true
            else
              IO.puts("  #{@red}❌ Main health check: UNHEALTHY#{@reset}")
              IO.puts("  └─ Status: #{data["overall"]}")
              false
            end
          _ ->
            IO.puts("  #{@red}❌ Invalid JSON response#{@reset}")
            false
        end
      {:ok, %{status_code: status}} ->
        IO.puts("  #{@red}❌ Unexpected status code: #{status}#{@reset}")
        false
      {:error, reason} ->
        IO.puts("  #{@red}❌ Request failed: #{inspect(reason)}#{@reset}")
        false
    end
  end

  # Test 2: CER-specific health endpoint
  defp test_cer_health_endpoint(base_url) do
    IO.puts("\n#{@yellow}Test 2: CER Health Endpoint#{@reset}")
    url = "#{base_url}/api/cer/health"

    case make_request(:get, url) do
      {:ok, %{status_code: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, data} ->
            services = data["services"] || %{}
            all_operational = services
              |> Map.values()
              |> Enum.all?(&(&1 == "operational"))

            if data["status"] == "healthy" && all_operational do
              IO.puts("  #{@green}✅ CER health check: HEALTHY#{@reset}")
              IO.puts("  └─ Version: #{data["version"]}")
              IO.puts("  └─ Services: #{inspect(Map.keys(services))}")
              true
            else
              IO.puts("  #{@red}❌ CER health check: Issues detected#{@reset}")
              IO.puts("  └─ Status: #{data["status"]}")
              IO.puts("  └─ Services: #{inspect(services)}")
              false
            end
          _ ->
            IO.puts("  #{@red}❌ Invalid JSON response#{@reset}")
            false
        end
      {:ok, %{status_code: status}} ->
        IO.puts("  #{@red}❌ Unexpected status code: #{status}#{@reset}")
        false
      {:error, reason} ->
        IO.puts("  #{@red}❌ Request failed: #{inspect(reason)}#{@reset}")
        false
    end
  end

  # Test 3: Vetting endpoint with ICO format
  defp test_vetting_endpoint_ico(base_url) do
    IO.puts("\n#{@yellow}Test 3: Vetting Endpoint (ICO Format)#{@reset}")
    url = "#{base_url}/api/cer/vettings/00006947"  # Test ICO

    case make_request(:get, url) do
      {:ok, %{status_code: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, data} ->
            IO.puts("  #{@green}✅ Vetting lookup (ICO): SUCCESS#{@reset}")
            IO.puts("  └─ Company: #{data["company_name"] || "N/A"}")
            IO.puts("  └─ ICO: #{data["ico"]}")
            true
          _ ->
            IO.puts("  #{@red}❌ Invalid JSON response#{@reset}")
            false
        end
      {:ok, %{status_code: 404}} ->
        # 404 is acceptable for test ICO
        IO.puts("  #{@green}✅ Vetting endpoint responding (404 for test ICO)#{@reset}")
        true
      {:ok, %{status_code: status}} ->
        IO.puts("  #{@red}❌ Unexpected status code: #{status}#{@reset}")
        false
      {:error, reason} ->
        IO.puts("  #{@red}❌ Request failed: #{inspect(reason)}#{@reset}")
        false
    end
  end

  # Test 4: Vetting endpoint with Vetting ID format
  defp test_vetting_endpoint_vetting_id(base_url) do
    IO.puts("\n#{@yellow}Test 4: Vetting Endpoint (Vetting ID Format)#{@reset}")

    # Generate a test vetting ID with today's date
    today = Date.utc_today() |> Calendar.strftime("%Y%m%d")
    test_id = "VET-#{today}-000001"
    url = "#{base_url}/api/cer/vettings/#{test_id}"

    case make_request(:get, url) do
      {:ok, %{status_code: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, data} ->
            IO.puts("  #{@green}✅ Vetting lookup (ID): SUCCESS#{@reset}")
            IO.puts("  └─ Vetting ID: #{test_id}")
            IO.puts("  └─ Company: #{data["company_name"] || "N/A"}")
            true
          _ ->
            IO.puts("  #{@red}❌ Invalid JSON response#{@reset}")
            false
        end
      {:ok, %{status_code: 404}} ->
        # 404 is acceptable for non-existent vetting ID
        IO.puts("  #{@green}✅ Vetting endpoint responding (404 for test ID)#{@reset}")
        IO.puts("  └─ Tested ID: #{test_id}")
        true
      {:ok, %{status_code: status}} ->
        IO.puts("  #{@red}❌ Unexpected status code: #{status}#{@reset}")
        false
      {:error, reason} ->
        IO.puts("  #{@red}❌ Request failed: #{inspect(reason)}#{@reset}")
        false
    end
  end

  # Test 5: Screening endpoint (read-only test)
  defp test_screening_endpoint(base_url) do
    IO.puts("\n#{@yellow}Test 5: Screening Endpoint (Validation Only)#{@reset}")

    # Just test that endpoint exists and responds correctly
    url = "#{base_url}/api/cer/screenings/SCR-TEST-000001"

    case make_request(:get, url) do
      {:ok, %{status_code: 404}} ->
        # 404 is expected for non-existent screening
        IO.puts("  #{@green}✅ Screening endpoint responding correctly#{@reset}")
        IO.puts("  └─ Returns 404 for non-existent ID (expected)")
        true
      {:ok, %{status_code: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, _data} ->
            IO.puts("  #{@green}✅ Screening endpoint responding#{@reset}")
            true
          _ ->
            IO.puts("  #{@red}❌ Invalid JSON response#{@reset}")
            false
        end
      {:ok, %{status_code: status}} when status >= 500 ->
        IO.puts("  #{@red}❌ Server error: #{status}#{@reset}")
        false
      {:ok, %{status_code: status}} ->
        # Client errors other than 404 might be OK (e.g., 401 if auth required)
        IO.puts("  #{@yellow}⚠️  Status code: #{status} (may require auth)#{@reset}")
        true
      {:error, reason} ->
        IO.puts("  #{@red}❌ Request failed: #{inspect(reason)}#{@reset}")
        false
    end
  end

  # Test 6: Risk assessment endpoint validation
  defp test_risk_assessment_endpoint(base_url) do
    IO.puts("\n#{@yellow}Test 6: Risk Assessment Endpoint#{@reset}")

    # Test with POST but empty body to check endpoint exists
    url = "#{base_url}/api/cer/risk"
    headers = [{"Content-Type", "application/json"}]
    body = Jason.encode!(%{})

    case make_request(:post, url, body, headers) do
      {:ok, %{status_code: status}} when status in [400, 422] ->
        # Bad request is expected with empty body
        IO.puts("  #{@green}✅ Risk endpoint responding (validation working)#{@reset}")
        IO.puts("  └─ Returns #{status} for invalid input (expected)")
        true
      {:ok, %{status_code: 404}} ->
        IO.puts("  #{@red}❌ Risk endpoint not found#{@reset}")
        false
      {:ok, %{status_code: status}} when status >= 500 ->
        IO.puts("  #{@red}❌ Server error: #{status}#{@reset}")
        false
      {:ok, %{status_code: status}} ->
        IO.puts("  #{@yellow}⚠️  Unexpected status: #{status}#{@reset}")
        true
      {:error, reason} ->
        IO.puts("  #{@red}❌ Request failed: #{inspect(reason)}#{@reset}")
        false
    end
  end

  # Test 7: Website pages loading
  defp test_website_pages(base_url) do
    IO.puts("\n#{@yellow}Test 7: Website Pages Loading#{@reset}")

    pages = [
      {"/", "Home page"},
      {"/dashboard", "Dashboard"},
      {"/investigations", "Investigations"}
    ]

    results = Enum.map(pages, fn {path, name} ->
      url = "#{base_url}#{path}"
      case make_request(:get, url) do
        {:ok, %{status_code: status}} when status in [200, 302] ->
          IO.puts("  #{@green}✅ #{name}: OK (#{status})#{@reset}")
          true
        {:ok, %{status_code: status}} ->
          IO.puts("  #{@red}❌ #{name}: Status #{status}#{@reset}")
          false
        {:error, _reason} ->
          IO.puts("  #{@red}❌ #{name}: Failed to load#{@reset}")
          false
      end
    end)

    Enum.all?(results)
  end

  # Test 8: Response time validation
  defp test_response_times(base_url) do
    IO.puts("\n#{@yellow}Test 8: Response Time Validation#{@reset}")

    endpoints = [
      {"/api/health", "Health API"},
      {"/api/cer/health", "CER Health API"},
      {"/", "Home Page"}
    ]

    results = Enum.map(endpoints, fn {path, name} ->
      url = "#{base_url}#{path}"
      start_time = System.monotonic_time(:millisecond)

      result = case make_request(:get, url) do
        {:ok, _response} ->
          elapsed = System.monotonic_time(:millisecond) - start_time
          if elapsed < 5000 do
            IO.puts("  #{@green}✅ #{name}: #{elapsed}ms#{@reset}")
            true
          else
            IO.puts("  #{@red}❌ #{name}: #{elapsed}ms (>5000ms limit)#{@reset}")
            false
          end
        {:error, _reason} ->
          elapsed = System.monotonic_time(:millisecond) - start_time
          IO.puts("  #{@red}❌ #{name}: Failed after #{elapsed}ms#{@reset}")
          false
      end

      result
    end)

    Enum.all?(results)
  end

  # HTTP request helper
  defp make_request(method, url, body \\ "", headers \\ []) do
    # Convert headers to proper format for httpc
    headers = [{"User-Agent", "CER-Deployment-Test/1.0"} | headers]
              |> Enum.map(fn {k, v} -> {String.to_charlist(k), String.to_charlist(v)} end)

    request =
      case method do
        :get -> {:get, {String.to_charlist(url), headers}}
        :post -> {:post, {String.to_charlist(url), headers, ~c"application/json", String.to_charlist(body)}}
      end

    # Configure httpc options
    http_options = [
      timeout: @timeout,
      connect_timeout: @timeout,
      ssl: [
        verify: :verify_none,  # For self-signed certs in dev
        versions: [:"tlsv1.2", :"tlsv1.3"]
      ]
    ]

    options = [
      body_format: :binary
    ]

    case :httpc.request(method, elem(request, 1), http_options, options) do
      {:ok, {{_, status_code, _}, _headers, body}} ->
        {:ok, %{status_code: status_code, body: to_string(body)}}
      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e ->
      {:error, Exception.message(e)}
  end
end

# Main execution
args = System.argv()

if "--help" in args do
  IO.puts("""
  CER Deployment Test Script

  Usage:
    elixir cer_deployment_test.exs [options]

  Options:
    --production, --prod    Test against production (uses FLY_APP_NAME env var)
    --url <URL>            Test against custom URL
    --help                 Show this help message

  Examples:
    elixir cer_deployment_test.exs                    # Test localhost:4000
    elixir cer_deployment_test.exs --production       # Test production
    elixir cer_deployment_test.exs --url http://staging.example.com

  Exit codes:
    0 - All tests passed
    1 - One or more tests failed
  """)
else
  # Ensure httpc is started
  :inets.start()
  :ssl.start()

  # Add Jason for JSON parsing
  Mix.install([{:jason, "~> 1.4"}], force: true)

  CerDeploymentTest.run(args)
end