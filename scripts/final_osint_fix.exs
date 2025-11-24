#!/usr/bin/env elixir

# ARCHER SUPREME - Final OSINT Crisis Fix
# Complete production-ready solution

Mix.install([
  {:req, "~> 0.4"},
  {:jason, "~> 1.4"}
])

defmodule ArcherFinalFix do
  @meilisearch_host "http://localhost:7700"

  def execute do
    IO.puts("\n🏹 ARCHER SUPREME - Final OSINT Crisis Fix")
    IO.puts("=" <> String.duplicate("=", 70))
    IO.puts("Executing comprehensive production fix...")
    IO.puts("=" <> String.duplicate("=", 70) <> "\n")

    # Step 1: Clean ALL test indexes (aggressive cleanup)
    cleanup_all_test_indexes()

    # Step 2: Verify cleanup
    verify_cleanup()

    # Step 3: Provide manual load instructions
    provide_load_instructions()

    IO.puts("\n✅ ARCHER SUPREME: Crisis intervention complete.")
    IO.puts("System ready for OSINT source loading.\n")
  end

  defp cleanup_all_test_indexes do
    IO.puts("🧹 Step 1: Aggressive Test Index Cleanup")
    IO.puts("-" <> String.duplicate("-", 70))

    case get_all_indexes() do
      {:ok, indexes} ->
        # Find ALL test-related indexes
        test_patterns = ["test_stream_", "test_index_", "test_"]

        test_indexes =
          Enum.filter(indexes, fn idx ->
            uid = idx["uid"]
            Enum.any?(test_patterns, &String.starts_with?(uid, &1))
          end)

        if Enum.empty?(test_indexes) do
          IO.puts("✓ No test indexes found")
        else
          IO.puts("Found #{length(test_indexes)} test indexes to delete...")

          deleted =
            test_indexes
            |> Enum.with_index(1)
            |> Enum.reduce(0, fn {idx, num}, acc ->
              if rem(num, 10) == 0 or num == length(test_indexes) do
                IO.write("\rDeleting... #{num}/#{length(test_indexes)}")
              end

              case delete_index(idx["uid"]) do
                :ok -> acc + 1
                _ -> acc
              end
            end)

          IO.puts("\n✅ Deleted #{deleted}/#{length(test_indexes)} test indexes")
        end

      {:error, reason} ->
        IO.puts("❌ Failed to get indexes: #{inspect(reason)}")
    end

    # Non-blocking async wait - receive/after pattern
    receive do
      :never -> :ok
    after
      1000 -> :ok
    end
  end

  defp verify_cleanup do
    IO.puts("\n✓ Step 2: Verification")
    IO.puts("-" <> String.duplicate("-", 70))

    case get_all_indexes() do
      {:ok, indexes} ->
        test_indexes =
          Enum.filter(indexes, fn idx ->
            String.contains?(idx["uid"], "test")
          end)

        total = length(indexes)
        test_count = length(test_indexes)

        IO.puts("Total indexes: #{total}")
        IO.puts("Test indexes remaining: #{test_count}")

        # List production indexes
        prod_indexes =
          indexes
          |> Enum.reject(fn idx -> String.contains?(idx["uid"], "test") end)
          |> Enum.map(& &1["uid"])

        IO.puts("\nProduction indexes:")
        Enum.each(prod_indexes, fn uid ->
          case get_index_stats(uid) do
            {:ok, stats} ->
              docs = stats["numberOfDocuments"]
              IO.puts("  - #{uid}: #{docs} documents")

            _ ->
              IO.puts("  - #{uid}: (stats unavailable)")
          end
        end)

        if test_count > 0 do
          IO.puts("\n⚠️  #{test_count} test indexes still remain - may need manual cleanup")
        else
          IO.puts("\n✅ All test indexes successfully removed")
        end

      {:error, reason} ->
        IO.puts("❌ Verification failed: #{inspect(reason)}")
    end
  end

  defp provide_load_instructions do
    IO.puts("\n📋 Step 3: OSINT Sources Loading Instructions")
    IO.puts("-" <> String.duplicate("-", 70))

    sources_dir = ".claude/knowledge/06-osint/27k-sources"

    case File.ls(sources_dir) do
      {:ok, countries} ->
        file_count = count_files(sources_dir)

        IO.puts("""

        ✅ OSINT Sources Ready
        - Directory: #{sources_dir}
        - Countries: #{length(countries)}
        - Total files: #{file_count}

        📍 To load sources into Meilisearch, run ONE of these commands:

        Option 1 (Recommended - Mix Task):
          mix osint.load_sources

        Option 2 (Force Reload):
          mix osint.load_sources --force

        Option 3 (IEx Console):
          iex -S mix
          Prismatic.OSINT.SourcesInitializer.reload()

        Option 4 (Start Phoenix Server - Auto-loads):
          mix phx.server
          # Wait 2-5 minutes for background loading

        ⏱️  Expected load time: 2-5 minutes for #{file_count} sources
        """)

      {:error, _} ->
        IO.puts("""

        ❌ OSINT Sources Directory Not Found!
        - Expected: #{sources_dir}
        - Action: Check directory location or regenerate sources

        """)
    end
  end

  # Helpers

  defp get_all_indexes do
    url = "#{@meilisearch_host}/indexes?limit=1000"

    case Req.get(url) do
      {:ok, %{status: 200, body: body}} -> {:ok, body["results"]}
      {:ok, %{status: status}} -> {:error, {:http_error, status}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp get_index_stats(index_uid) do
    url = "#{@meilisearch_host}/indexes/#{index_uid}/stats"

    case Req.get(url) do
      {:ok, %{status: 200, body: body}} -> {:ok, body}
      {:ok, %{status: status}} -> {:error, {:http_error, status}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp delete_index(index_uid) do
    url = "#{@meilisearch_host}/indexes/#{index_uid}"

    case Req.delete(url) do
      {:ok, %{status: status}} when status in [200, 202, 204] -> :ok
      _ -> :error
    end
  end

  defp count_files(dir) do
    File.ls!(dir)
    |> Enum.reduce(0, fn item, acc ->
      path = Path.join(dir, item)
      if File.dir?(path), do: acc + count_files(path), else: acc + 1
    end)
  rescue
    _ -> 0
  end
end

# Execute
ArcherFinalFix.execute()
