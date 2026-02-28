#!/usr/bin/env elixir

# Test script for Phase 2 Asset Discovery implementation

alias PrismaticApi.AssetDiscovery.Pipeline

IO.puts("\n===== PHASE 2 ASSET DISCOVERY TEST =====\n")

# Test 1: Discovery for github.com
IO.puts("Test 1: Discovering assets for github.com...")
case Pipeline.discover("github.com") do
  {:ok, result} ->
    IO.puts("✅ Discovery successful!")
    IO.puts("Discovery ID: #{result["discovery_id"]}")
    IO.puts("Status: #{result["status"]}")
    IO.puts("Assets found: #{length(result["assets"])}")

    Enum.each(result["assets"], fn asset ->
      IO.puts("  - #{asset["type"]} asset discovered")
    end)

  {:error, reason} ->
    IO.puts("❌ Discovery failed: #{inspect(reason)}")
end

IO.puts("\n-----")

# Test 2: Invalid domain
IO.puts("\nTest 2: Testing invalid domain...")
case Pipeline.discover("not-a-valid-domain") do
  {:ok, _} ->
    IO.puts("❌ Should have failed for invalid domain!")

  {:error, :invalid_domain} ->
    IO.puts("✅ Correctly rejected invalid domain")

  {:error, reason} ->
    IO.puts("❌ Unexpected error: #{inspect(reason)}")
end

IO.puts("\n-----")

# Test 3: Retrieve discovery by ID
IO.puts("\nTest 3: Testing retrieval by discovery ID...")
# First create a discovery
case Pipeline.discover("example.com") do
  {:ok, %{"discovery_id" => disc_id}} ->
    IO.puts("Created discovery: #{disc_id}")

    # Now retrieve it
    case Pipeline.get_discovery(disc_id) do
      {:ok, retrieved} ->
        IO.puts("✅ Successfully retrieved discovery")
        IO.puts("Domain: #{retrieved["domain"]}")
        IO.puts("Status: #{retrieved["status"]}")

      {:error, reason} ->
        IO.puts("❌ Failed to retrieve: #{inspect(reason)}")
    end

  {:error, reason} ->
    IO.puts("❌ Failed to create discovery: #{inspect(reason)}")
end

IO.puts("\n===== TEST COMPLETE =====\n")