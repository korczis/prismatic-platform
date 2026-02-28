#!/usr/bin/env elixir

# Quick test script to verify Commercial Register endpoints
# Usage: elixir test_commercial_register_endpoints.exs

Mix.install([
  {:req, "~> 0.5"},
  {:floki, "~> 0.35"},
  {:jason, "~> 1.4"}
])

defmodule CommercialRegisterTest do
  @moduledoc """
  Test real Commercial Register endpoints to identify issues.
  """

  require Logger

  @base_url "https://or.justice.cz/ias/ui"

  def test_endpoints do
    IO.puts("🧪 COMMERCIAL REGISTER ENDPOINT TEST")
    IO.puts("===================================")

    endpoints = [
      {"Health check (base URL)", @base_url},
      {"Search endpoint (current - WITH BUG)", "#{@base_url}/rejstrik-$firma"},
      {"Search endpoint (corrected)", "#{@base_url}/rejstrik-firma"},
      {"Detail endpoint", "#{@base_url}/rejstrik-firma.vysledky"}
    ]

    results = Enum.map(endpoints, fn {name, url} ->
      IO.puts("\n📡 Testing: #{name}")
      IO.puts("   URL: #{url}")

      case test_url(url) do
        :ok ->
          IO.puts("   Result: ✅ OK")
          {name, :ok}

        {:error, status} ->
          IO.puts("   Result: ❌ HTTP #{status}")
          {name, {:error, status}}

        {:error, :timeout} ->
          IO.puts("   Result: ⏰ TIMEOUT")
          {name, {:error, :timeout}}

        {:error, reason} ->
          IO.puts("   Result: ❌ ERROR #{inspect(reason)}")
          {name, {:error, reason}}
      end
    end)

    IO.puts("\n🏁 SUMMARY")
    IO.puts("==========")

    Enum.each(results, fn {name, result} ->
      status = case result do
        :ok -> "✅ OK"
        {:error, reason} -> "❌ #{inspect(reason)}"
      end

      IO.puts("#{status} #{name}")
    end)

    # Check if the bug is confirmed
    current_result = Enum.find(results, fn {name, _} -> String.contains?(name, "current - WITH BUG") end)
    corrected_result = Enum.find(results, fn {name, _} -> String.contains?(name, "corrected") end)

    case {current_result, corrected_result} do
      {{_, {:error, _}}, {_, :ok}} ->
        IO.puts("\n🎯 BUG CONFIRMED: URL typo 'rejstrik-$firma' should be 'rejstrik-firma'")
        System.halt(1)

      {{_, :ok}, {_, :ok}} ->
        IO.puts("\n😕 BOTH URLs WORK: Need deeper investigation")
        System.halt(0)

      {{_, :ok}, {_, {:error, _}}} ->
        IO.puts("\n🤔 UNEXPECTED: Current URL works but corrected doesn't")
        System.halt(0)

      _ ->
        IO.puts("\n⚠️  BOTH URLS FAILED: Network or server issues")
        System.halt(2)
    end
  end

  defp test_url(url) do
    case Req.get(url, receive_timeout: 10_000, connect_timeout: 5_000) do
      {:ok, %Req.Response{status: status}} when status in 200..299 ->
        :ok

      {:ok, %Req.Response{status: status}} ->
        {:error, status}

      {:error, %Req.HTTPError{reason: :timeout}} ->
        {:error, :timeout}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def test_real_search do
    IO.puts("\n🔍 TESTING REAL SEARCH")
    IO.puts("======================")

    # Test with a known large Czech company
    test_company = "České dráhy"
    search_url = "#{@base_url}/rejstrik-firma"

    params = [
      {"subjektNazev", test_company},
      {"typHledani", "STARTS_WITH"}
    ]

    IO.puts("Testing search for: #{test_company}")

    case Req.get(search_url, params: params, receive_timeout: 15_000) do
      {:ok, %Req.Response{status: 200, body: html_body}} ->
        IO.puts("✅ Search returned 200 OK")

        # Basic HTML validation
        case Floki.parse_document(html_body) do
          {:ok, document} ->
            # Look for typical search results patterns
            company_links = Floki.find(document, "a[href*='subjektId']")
            table_rows = Floki.find(document, "table tr")
            result_count = length(company_links)

            IO.puts("   Parsed HTML successfully")
            IO.puts("   Found #{result_count} company links")
            IO.puts("   Found #{length(table_rows)} table rows")

            if result_count > 0 do
              IO.puts("✅ Search appears to work - found results")
            else
              IO.puts("⚠️  No search results found (might be parsing issue)")
            end

          {:error, reason} ->
            IO.puts("❌ Failed to parse HTML: #{inspect(reason)}")
        end

      {:ok, %Req.Response{status: status}} ->
        IO.puts("❌ Search failed with HTTP #{status}")

      {:error, reason} ->
        IO.puts("❌ Search failed: #{inspect(reason)}")
    end
  end
end

# Run the tests
CommercialRegisterTest.test_endpoints()
CommercialRegisterTest.test_real_search()