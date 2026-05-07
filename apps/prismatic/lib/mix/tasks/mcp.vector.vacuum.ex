defmodule Mix.Tasks.Mcp.Vector.Vacuum do
  @moduledoc """
  Cleanup and maintenance for vector memory indexes.

  Performs various maintenance operations including:
  - Removing expired/stale documents
  - Optimizing index size
  - Clearing embedding cache
  - Repairing inconsistencies
  - Performance analysis

  ## Usage

      # Full vacuum (all operations)
      mix mcp.vector.vacuum

      # Specific operations only
      mix mcp.vector.vacuum --operations cleanup,optimize

      # Target specific indexes
      mix mcp.vector.vacuum --indexes llm_memory,societies

      # Dry run (show what would be done)
      mix mcp.vector.vacuum --dry-run

      # Clean documents older than N days
      mix mcp.vector.vacuum --older-than 90

  ## Operations

  - `cleanup` - Remove expired/stale documents
  - `optimize` - Optimize index performance
  - `cache_clear` - Clear embedding cache
  - `repair` - Fix inconsistencies
  - `analyze` - Performance analysis

  ## Examples

      # Remove old LLM conversation turns (90+ days)
      mix mcp.vector.vacuum --indexes llm_memory --older-than 90

      # Clear embedding cache
      mix mcp.vector.vacuum --operations cache_clear

      # Full maintenance on all indexes
      mix mcp.vector.vacuum --operations cleanup,optimize,analyze
  """

  use Mix.Task
  require Logger

  alias Prismatic.Embeddings.Cache, as: EmbeddingsCache
  alias Prismatic.Storage.Meilisearch.Adapter, as: MeiliAdapter

  @shortdoc "Cleanup and maintenance for vector memory"

  @available_operations ["cleanup", "optimize", "cache_clear", "repair", "analyze"]

  @index_names [
    "mcp_blackboard",
    "mcp_tools",
    "mcp_executions",
    "societies",
    "llm_memory"
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    # Start required applications
    Mix.Task.run("app.start")

    {opts, _} =
      OptionParser.parse!(args,
        strict: [
          operations: :string,
          indexes: :string,
          older_than: :integer,
          dry_run: :boolean
        ]
      )

    # Parse options
    operations = parse_operations(Map.get(opts, :operations))
    indexes = parse_indexes(Map.get(opts, :indexes))
    older_than_days = Map.get(opts, :older_than)
    dry_run = Map.get(opts, :dry_run, false)

    Mix.shell().info("🧹 Meilisearch Vector Memory Vacuum")
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("Operations: #{Enum.join(operations, ", ")}")
    Mix.shell().info("Indexes: #{Enum.join(indexes, ", ")}")
    if older_than_days, do: Mix.shell().info("Clean older than: #{older_than_days} days")
    if dry_run, do: Mix.shell().info("🔍 DRY RUN MODE")
    Mix.shell().info("")

    # Execute operations
    results =
      Enum.map(operations, fn operation ->
        execute_operation(operation, indexes, older_than_days, dry_run)
      end)

    # Summary
    Mix.shell().info("\n📊 Vacuum Summary")
    Mix.shell().info("=" |> String.duplicate(60))

    success_count = Enum.count(results, &(&1 == :ok))
    failure_count = length(results) - success_count

    Mix.shell().info("✅ Successful: #{success_count}/#{length(results)}")

    if failure_count > 0 do
      Mix.shell().error("❌ Failed: #{failure_count}")
    end

    if success_count == length(results) do
      Mix.shell().info("\n✨ Vacuum completed successfully!")
      :ok
    else
      Mix.shell().error("\n⚠️  Some operations failed.")
      System.halt(1)
    end
  end

  ## Private Functions

  defp parse_operations(nil), do: @available_operations

  defp parse_operations(ops_str) do
    ops_str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&(&1 in @available_operations))
  end

  defp parse_indexes(nil), do: @index_names

  defp parse_indexes(indexes_str) do
    indexes_str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&(&1 in @index_names))
  end

  defp execute_operation("cleanup", indexes, older_than_days, dry_run) do
    Mix.shell().info("\n🗑️  Cleanup Operation")
    Mix.shell().info("-" |> String.duplicate(60))

    cutoff_date =
      if older_than_days do
        DateTime.add(
          DateTime.utc_now() |> DateTime.truncate(:second),
          -older_than_days * 86_400,
          :second
        )
      else
        nil
      end

    Enum.each(indexes, fn index_name ->
      cleanup_index(index_name, cutoff_date, dry_run)
    end)

    :ok
  end

  defp execute_operation("optimize", indexes, _older_than_days, dry_run) do
    Mix.shell().info("\n⚡ Optimize Operation")
    Mix.shell().info("-" |> String.duplicate(60))

    Enum.each(indexes, fn index_name ->
      optimize_index(index_name, dry_run)
    end)

    :ok
  end

  defp execute_operation("cache_clear", _indexes, _older_than_days, dry_run) do
    Mix.shell().info("\n🧹 Cache Clear Operation")
    Mix.shell().info("-" |> String.duplicate(60))

    if dry_run do
      stats = EmbeddingsCache.stats()
      Mix.shell().info("🔍 DRY RUN - Would clear cache:")
      Mix.shell().info("   Entries: #{stats.total_entries}")
      Mix.shell().info("   Memory: #{format_bytes(stats.memory_bytes)}")
    else
      stats_before = EmbeddingsCache.stats()
      EmbeddingsCache.clear()
      Mix.shell().info("✅ Cache cleared")
      Mix.shell().info("   Freed: #{format_bytes(stats_before.memory_bytes)}")
    end

    :ok
  end

  defp execute_operation("repair", indexes, _older_than_days, dry_run) do
    Mix.shell().info("\n🔧 Repair Operation")
    Mix.shell().info("-" |> String.duplicate(60))

    Enum.each(indexes, fn index_name ->
      repair_index(index_name, dry_run)
    end)

    :ok
  end

  defp execute_operation("analyze", indexes, _older_than_days, _dry_run) do
    Mix.shell().info("\n📊 Analyze Operation")
    Mix.shell().info("-" |> String.duplicate(60))

    Enum.each(indexes, fn index_name ->
      analyze_index(index_name)
    end)

    :ok
  end

  defp cleanup_index(index_name, cutoff_date, dry_run) do
    Mix.shell().info("Cleaning: #{index_name}")

    case MeiliAdapter.get_stats(index_name) do
      {:ok, stats} ->
        total_docs = stats["numberOfDocuments"] || 0
        Mix.shell().info("  Current documents: #{total_docs}")

        if cutoff_date do
          cutoff_unix = DateTime.to_unix(cutoff_date)
          filter = "timestamp < #{cutoff_unix}"

          if dry_run do
            # Count documents that would be deleted
            case MeiliAdapter.search(index_name, %{q: "", filter: filter, limit: 0}) do
              {:ok, %{"estimatedTotalHits" => count}} ->
                Mix.shell().info("  🔍 Would delete: #{count} documents")

              {:error, reason} ->
                Mix.shell().error("  ❌ Failed to count: #{inspect(reason)}")
            end
          else
            # Actual deletion
            case MeiliAdapter.delete_documents(index_name, filter: filter) do
              {:ok, _task} ->
                Mix.shell().info("  ✅ Cleanup initiated")

              {:error, reason} ->
                Mix.shell().error("  ❌ Cleanup failed: #{inspect(reason)}")
            end
          end
        else
          Mix.shell().info("  ℹ️  No cutoff date specified, skipping cleanup")
        end

      {:error, reason} ->
        Mix.shell().error("  ❌ Failed to get stats: #{inspect(reason)}")
    end
  end

  defp optimize_index(index_name, dry_run) do
    Mix.shell().info("Optimizing: #{index_name}")

    if dry_run do
      Mix.shell().info("  🔍 DRY RUN - Would optimize index")
    else
      # Meilisearch doesn't have explicit optimize command
      # But we can refresh settings to trigger optimization
      case MeiliAdapter.get_settings(index_name) do
        {:ok, settings} ->
          case MeiliAdapter.update_settings(index_name, settings) do
            {:ok, _} ->
              Mix.shell().info("  ✅ Settings refreshed")

            {:error, reason} ->
              Mix.shell().error("  ❌ Failed: #{inspect(reason)}")
          end

        {:error, reason} ->
          Mix.shell().error("  ❌ Failed to get settings: #{inspect(reason)}")
      end
    end
  end

  defp repair_index(index_name, dry_run) do
    Mix.shell().info("Repairing: #{index_name}")

    # Check for documents with missing embeddings
    case MeiliAdapter.search(index_name, %{q: "", limit: 100}) do
      {:ok, %{"hits" => hits}} ->
        missing_embeddings =
          Enum.count(hits, fn doc ->
            is_nil(Map.get(doc, "embedding")) || Map.get(doc, "embedding") == []
          end)

        if missing_embeddings > 0 do
          Mix.shell().info("  ⚠️  Found #{missing_embeddings} documents with missing embeddings")

          if dry_run do
            Mix.shell().info("  🔍 DRY RUN - Would regenerate embeddings")
          else
            Mix.shell().info("  ℹ️  Run backfill to regenerate embeddings")
          end
        else
          Mix.shell().info("  ✅ No issues found")
        end

      {:error, reason} ->
        Mix.shell().error("  ❌ Failed to check: #{inspect(reason)}")
    end
  end

  defp analyze_index(index_name) do
    Mix.shell().info("Analyzing: #{index_name}")

    case MeiliAdapter.get_stats(index_name) do
      {:ok, stats} ->
        Mix.shell().info("  📊 Statistics:")
        Mix.shell().info("     Documents: #{stats["numberOfDocuments"]}")
        Mix.shell().info("     Indexing: #{stats["isIndexing"]}")

        if field_dist = stats["fieldDistribution"] do
          Mix.shell().info("  📊 Field Distribution:")

          Enum.each(field_dist, fn {field, count} ->
            Mix.shell().info("     #{field}: #{count}")
          end)
        end

      {:error, reason} ->
        Mix.shell().error("  ❌ Failed: #{inspect(reason)}")
    end

    # Check search performance
    start_time = System.monotonic_time(:millisecond)

    case MeiliAdapter.search(index_name, %{q: "test", limit: 10}) do
      {:ok, %{"processingTimeMs" => proc_time}} ->
        total_time = System.monotonic_time(:millisecond) - start_time
        Mix.shell().info("  ⚡ Performance:")
        Mix.shell().info("     Processing: #{proc_time}ms")
        Mix.shell().info("     Total: #{total_time}ms")

      {:error, reason} ->
        Mix.shell().error("  ❌ Performance test failed: #{inspect(reason)}")
    end
  end

  defp format_bytes(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_bytes(bytes) when bytes < 1024 * 1024, do: "#{Float.round(bytes / 1024, 2)} KB"

  defp format_bytes(bytes) when bytes < 1024 * 1024 * 1024 do
    "#{Float.round(bytes / (1024 * 1024), 2)} MB"
  end

  defp format_bytes(bytes), do: "#{Float.round(bytes / (1024 * 1024 * 1024), 2)} GB"
end
