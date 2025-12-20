#!/usr/bin/env elixir

Mix.install([
  {:req, "~> 0.5"}
])

defmodule CommercialRegisterTest do
  @base_url "https://or.justice.cz/ias/ui"

  def test_endpoints do
    IO.puts("🧪 COMMERCIAL REGISTER ENDPOINT TEST")
    IO.puts("===================================")

    endpoints = [
      {"Health check", @base_url},
      {"Search (CURRENT)", "#{@base_url}/rejstrik-$firma"},
      {"Search (FIXED)", "#{@base_url}/rejstrik-firma"}
    ]

    results = Enum.map(endpoints, fn {name, url} ->
      IO.puts("\n📡 #{name}: #{url}")

      case test_url(url) do
        :ok ->
          IO.puts("   ✅ OK")
          {name, :ok}

        {:error, status} ->
          IO.puts("   ❌ HTTP #{status}")
          {name, {:error, status}}

        {:error, reason} ->
          IO.puts("   ❌ ERROR #{inspect(reason)}")
          {name, {:error, reason}}
      end
    end)

    IO.puts("\n🏁 RESULTS:")

    current = Enum.find(results, fn {name, _} -> String.contains?(name, "CURRENT") end)
    fixed = Enum.find(results, fn {name, _} -> String.contains?(name, "FIXED") end)

    case {current, fixed} do
      {{_, {:error, _}}, {_, :ok}} ->
        IO.puts("🎯 BUG CONFIRMED: 'rejstrik-$firma' should be 'rejstrik-firma'")

      {{_, :ok}, {_, :ok}} ->
        IO.puts("😕 Both URLs work - need deeper investigation")

      _ ->
        IO.puts("⚠️  Inconclusive results")
    end
  end

  defp test_url(url) do
    case Req.get(url, receive_timeout: 8_000) do
      {:ok, %Req.Response{status: status}} when status in 200..299 ->
        :ok
      {:ok, %Req.Response{status: status}} ->
        {:error, status}
      {:error, reason} ->
        {:error, reason}
    end
  end
end

CommercialRegisterTest.test_endpoints()