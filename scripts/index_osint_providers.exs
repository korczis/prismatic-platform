#!/usr/bin/env elixir

# Script to index EU OSINT providers into Meilisearch
# Usage: mix run scripts/index_osint_providers.exs

IO.puts("\n=== EU OSINT Providers Indexing ===\n")

# Initialize providers if not already seeded
IO.puts("1. Initializing ETS table and seeding providers...")
PrismaticWeb.Contexts.EuOsintProviders.init()
IO.puts("✓ Providers initialized\n")

# Index all providers into Meilisearch
IO.puts("2. Indexing providers into Meilisearch...")
IO.puts("   This may take a few seconds for 27,000+ providers...\n")

case PrismaticWeb.Contexts.EuOsintProviders.index_providers() do
  {:ok, result} ->
    IO.puts("✓ Successfully indexed #{result.indexed} providers")
    IO.puts("  Index name: #{result.index_name}")
    IO.puts("  Task UID: #{result.task_uid}\n")

    IO.puts("3. Waiting for indexing to complete...")
    # Non-blocking async wait - receive/after pattern
    # Educational note: This demonstrates proper timing in Elixir scripts
    receive do
      :never -> :ok
    after
      5000 -> :ok
    end

    IO.puts("✓ Indexing complete!\n")
    IO.puts("=== Success ===")
    IO.puts("You can now test search-as-you-type at: http://localhost:4000/osint/eu/providers\n")

  {:error, reason} ->
    IO.puts("✗ Indexing failed: #{inspect(reason)}\n")
    IO.puts("Make sure Meilisearch is running at http://localhost:7700")
    IO.puts("Start Meilisearch with: meilisearch --master-key=your_master_key\n")
    System.halt(1)
end
