#!/usr/bin/env elixir

# Start the endpoint
{:ok, _} = Application.ensure_all_started(:hackney)
{:ok, _} = Application.ensure_all_started(:httpoison)
Application.ensure_all_started(:sparkline_web)

# Wait for server to be ready
Process.sleep(1000)

# Fetch OpenAPI JSON
case HTTPoison.get("http://localhost:4000/api/openapi") do
  {:ok, %{status_code: 200, body: body}} ->
    json = Jason.decode!(body)
    json_string = Jason.encode!(json, pretty: true)

    # Check for Elixir. prefixes
    if String.contains?(json_string, "Elixir.") do
      IO.puts("❌ Found 'Elixir.' prefix in OpenAPI JSON")

      # Find and display occurrences
      json_string
      |> String.split("\n")
      |> Enum.with_index(1)
      |> Enum.filter(fn {line, _} -> String.contains?(line, "Elixir.") end)
      |> Enum.take(5)
      |> Enum.each(fn {line, num} ->
        IO.puts("   Line #{num}: #{String.trim(line)}")
      end)

      System.halt(1)
    else
      IO.puts("✅ No 'Elixir.' prefix found in OpenAPI JSON")
    end

    # Check for __struct__
    if String.contains?(json_string, "__struct__") do
      IO.puts("❌ Found '__struct__' in OpenAPI JSON")
      System.halt(1)
    else
      IO.puts("✅ No '__struct__' found in OpenAPI JSON")
    end

    # Check billing endpoints
    billing_paths =
      json["paths"]
      |> Map.keys()
      |> Enum.filter(&String.contains?(&1, "/billing/"))

    IO.puts("\n📊 Billing endpoints found: #{length(billing_paths)}")

    Enum.each(billing_paths, fn path ->
      IO.puts("   - #{path}")
    end)

    IO.puts("\n✅ OpenAPI JSON validation complete")

  {:ok, %{status_code: status}} ->
    IO.puts("❌ OpenAPI endpoint returned status #{status}")
    System.halt(1)

  {:error, reason} ->
    IO.puts("❌ Failed to fetch OpenAPI: #{inspect(reason)}")
    System.halt(1)
end
