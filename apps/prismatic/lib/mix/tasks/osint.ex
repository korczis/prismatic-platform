defmodule Mix.Tasks.Osint do
  @moduledoc """
  OSINT sources management Mix tasks.

  ## Available tasks:

  - `mix osint.load` - Load all OSINT sources from filesystem to Meilisearch
  - `mix osint.sync` - Force sync/reload of all sources
  - `mix osint.validate` - Validate sync status between filesystem and Meilisearch
  - `mix osint.stats` - Display statistics about indexed sources
  - `mix osint.search QUERY` - Search OSINT sources
  """

  defmodule Load do
    @moduledoc """
    Loads all OSINT sources from filesystem into Meilisearch.

    ## Usage

        mix osint.load
        mix osint.load --force        # Force reload even if index exists
        mix osint.load --quiet         # Minimal output
        mix osint.load --batch-size=50 # Custom batch size

    ## Options

    - `--force` - Force reload even if index already has documents
    - `--quiet` - Minimal output (progress only)
    - `--batch-size` - Documents per batch (default: 100)
    """

    use Mix.Task
    require Logger

    @shortdoc "Load OSINT sources from filesystem"

    @impl Mix.Task
    @spec run(term()) :: term()
    def run(args) do
      Mix.Task.run("app.start")

      {opts, _, _} =
        OptionParser.parse(args,
          switches: [force: :boolean, quiet: :boolean, batch_size: :integer],
          aliases: [f: :force, q: :quiet, b: :batch_size]
        )

      force_reload = Keyword.get(opts, :force, false)
      quiet = Keyword.get(opts, :quiet, false)
      batch_size = Keyword.get(opts, :batch_size, 100)

      unless quiet do
        Mix.shell().info("🚀 Loading OSINT sources...")
        Mix.shell().info("   Force reload: #{force_reload}")
        Mix.shell().info("   Batch size: #{batch_size}")
        Mix.shell().info("")
      end

      start_time = System.monotonic_time()

      result =
        Prismatic.OSINT.SourcesLoader.load_all_sources(
          force_reload: force_reload,
          progress: not quiet,
          batch_size: batch_size
        )

      duration_ms =
        System.convert_time_unit(System.monotonic_time() - start_time, :native, :millisecond)

      case result do
        {:ok, stats} ->
          unless quiet do
            Mix.shell().info("")
            Mix.shell().info("✅ Success!")
            Mix.shell().info("   Total sources: #{stats.total_sources}")
            Mix.shell().info("   Indexed: #{stats.indexed}")
            Mix.shell().info("   Failed: #{stats.failed}")
            Mix.shell().info("   Duration: #{Float.round(duration_ms / 1000, 2)}s")

            Mix.shell().info(
              "   Rate: #{Float.round(stats.indexed / (duration_ms / 1000), 2)} sources/sec"
            )
          else
            Mix.shell().info(
              "✅ Indexed #{stats.indexed}/#{stats.total_sources} sources in #{Float.round(duration_ms / 1000, 2)}s"
            )
          end

        {:error, reason} ->
          Mix.shell().error("❌ Failed to load sources: #{inspect(reason)}")
          exit({:shutdown, 1})
      end
    end
  end

  defmodule Sync do
    @moduledoc """
    Force sync/reload of all OSINT sources.

    This is equivalent to `mix osint.load --force`.

    ## Usage

        mix osint.sync
        mix osint.sync --batch-size=50
    """

    use Mix.Task

    @shortdoc "Force sync OSINT sources"

    @impl Mix.Task
    @spec run(term()) :: term()
    def run(args) do
      Mix.Tasks.Osint.Load.run(["--force" | args])
    end
  end

  defmodule Validate do
    @moduledoc """
    Validates synchronization status between filesystem, PostgreSQL, and Meilisearch.

    ## Usage

        mix osint.validate
        mix osint.validate --detailed  # Show detailed validation report
        mix osint.validate --repair     # Attempt to repair sync issues

    ## Options

    - `--detailed` - Show detailed validation with sample documents
    - `--repair` - Attempt automatic repair of sync issues
    - `--dry-run` - Show what would be repaired without making changes
    """

    use Mix.Task
    require Logger

    @shortdoc "Validate OSINT sync status"

    @impl Mix.Task
    @spec run(term()) :: term()
    def run(args) do
      Mix.Task.run("app.start")

      {opts, _, _} =
        OptionParser.parse(args,
          switches: [detailed: :boolean, repair: :boolean, dry_run: :boolean],
          aliases: [d: :detailed, r: :repair]
        )

      detailed = Keyword.get(opts, :detailed, false)
      repair = Keyword.get(opts, :repair, false)
      dry_run = Keyword.get(opts, :dry_run, true)

      Mix.shell().info("🔍 Validating OSINT synchronization...")
      Mix.shell().info("")

      # Quick count validation
      case Prismatic.OSINT.SyncValidator.validate_counts() do
        {:ok, count_report} ->
          Mix.shell().info("📊 Document Counts:")
          Mix.shell().info("   Meilisearch: #{count_report.meilisearch_count}")
          Mix.shell().info("   Match: #{if count_report.match, do: "✅", else: "❌"}")

          if count_report.difference != 0 do
            Mix.shell().info("   Difference: #{count_report.difference}")
          end

          Mix.shell().info("")

        {:error, reason} ->
          Mix.shell().error("❌ Count validation failed: #{inspect(reason)}")
      end

      # Full validation if detailed
      if detailed do
        Mix.shell().info("🔬 Running detailed validation...")

        case Prismatic.OSINT.SyncValidator.validate_full_sync(detailed: true) do
          {:ok, full_report} ->
            Mix.shell().info("")
            Mix.shell().info("📋 Detailed Validation Results:")
            Mix.shell().info("   Status: #{format_status(full_report.status)}")
            Mix.shell().info("   Matches: #{full_report.validation.matches}")
            Mix.shell().info("   Mismatches: #{full_report.validation.mismatches}")

            Mix.shell().info(
              "   Missing in Meilisearch: #{length(full_report.validation.missing_in_meilisearch)}"
            )

            Mix.shell().info("   Duplicates: #{length(full_report.validation.duplicates)}")
            Mix.shell().info("   Duration: #{full_report.duration_ms}ms")
            Mix.shell().info("")

            if length(full_report.validation.missing_in_meilisearch) > 0 do
              Mix.shell().info("⚠️  Missing documents (first 5):")

              full_report.validation.missing_in_meilisearch
              |> Enum.take(5)
              |> Enum.each(fn uuid ->
                Mix.shell().info("     - #{uuid}")
              end)

              Mix.shell().info("")
            end

          {:error, reason} ->
            Mix.shell().error("❌ Detailed validation failed: #{inspect(reason)}")
        end
      end

      # Repair if requested
      if repair do
        Mix.shell().info("🔧 Attempting automatic repair...")

        case Prismatic.OSINT.SyncValidator.repair_sync(dry_run: dry_run, limit: 1000) do
          {:ok, repair_report} ->
            action = if dry_run, do: "Would repair", else: "Repaired"

            Mix.shell().info("")
            Mix.shell().info("✅ #{action}:")

            Mix.shell().info(
              "   Documents to add: #{length(repair_report.to_add_to_meilisearch)}"
            )

            Mix.shell().info(
              "   Documents to remove: #{length(repair_report.to_remove_from_meilisearch)}"
            )

            Mix.shell().info("")

            if dry_run do
              Mix.shell().info("ℹ️  This was a dry run. Use --no-dry-run to apply changes.")
            end

          {:error, reason} ->
            Mix.shell().error("❌ Repair failed: #{inspect(reason)}")
        end
      end

      Mix.shell().info("✅ Validation complete")
    end

    defp format_status(:ok), do: "✅ OK"
    defp format_status(:warning), do: "⚠️  WARNING"
    defp format_status(:error), do: "❌ ERROR"
  end

  defmodule Stats do
    @moduledoc """
    Display statistics about indexed OSINT sources.

    ## Usage

        mix osint.stats
        mix osint.stats --json  # Output as JSON
    """

    use Mix.Task
    require Logger

    @shortdoc "Display OSINT statistics"

    @impl Mix.Task
    @spec run(term()) :: term()
    def run(args) do
      Mix.Task.run("app.start")

      {opts, _, _} =
        OptionParser.parse(args,
          switches: [json: :boolean],
          aliases: [j: :json]
        )

      json_output = Keyword.get(opts, :json, false)

      case Prismatic.OSINT.SourcesLoader.get_stats() do
        {:ok, stats} ->
          if json_output do
            Mix.shell().info(Jason.encode!(stats, pretty: true))
          else
            Mix.shell().info("📊 OSINT Sources Statistics:")
            Mix.shell().info("")
            Mix.shell().info("   Total documents: #{Map.get(stats, :number_of_documents, 0)}")
            Mix.shell().info("   Currently indexing: #{Map.get(stats, :is_indexing, false)}")
            Mix.shell().info("")

            if Map.has_key?(stats, :field_distribution) do
              Mix.shell().info("   Field distribution:")

              stats.field_distribution
              |> Enum.take(10)
              |> Enum.each(fn {field, count} ->
                Mix.shell().info("     - #{field}: #{count}")
              end)
            end
          end

        {:error, reason} ->
          Mix.shell().error("❌ Failed to get stats: #{inspect(reason)}")
          exit({:shutdown, 1})
      end
    end
  end

  defmodule Search do
    @moduledoc """
    Search OSINT sources.

    ## Usage

        mix osint.search "czech republic"
        mix osint.search "ares" --limit=5
        mix osint.search "business" --json
    """

    use Mix.Task
    require Logger

    @shortdoc "Search OSINT sources"

    @impl Mix.Task
    @spec run(term()) :: term()
    def run(args) do
      Mix.Task.run("app.start")

      {opts, query_parts, _} =
        OptionParser.parse(args,
          switches: [limit: :integer, json: :boolean],
          aliases: [l: :limit, j: :json]
        )

      query = Enum.join(query_parts, " ")
      limit = Keyword.get(opts, :limit, 10)
      json_output = Keyword.get(opts, :json, false)

      if query == "" do
        Mix.shell().error("❌ Please provide a search query")
        exit({:shutdown, 1})
      end

      Mix.shell().info("🔍 Searching for: \"#{query}\"")
      Mix.shell().info("")

      case Prismatic.OSINT.SourcesLoader.search(query, limit: limit) do
        {:ok, results} when is_list(results) ->
          if json_output do
            Mix.shell().info(Jason.encode!(results, pretty: true))
          else
            Mix.shell().info("Found #{length(results)} results:")
            Mix.shell().info("")

            results
            |> Enum.with_index(1)
            |> Enum.each(fn {result, idx} ->
              Mix.shell().info("#{idx}. #{result["readable_id"]} - #{result["source_name"]}")
              Mix.shell().info("   Country: #{result["country_code"]}")
              Mix.shell().info("   Type: #{result["source_type"]}")

              if result["official_url"] do
                Mix.shell().info("   URL: #{result["official_url"]}")
              end

              Mix.shell().info("")
            end)
          end

        {:ok, %{"hits" => hits}} ->
          # Handle Meilisearch response format
          if json_output do
            Mix.shell().info(Jason.encode!(hits, pretty: true))
          else
            Mix.shell().info("Found #{length(hits)} results:")
            Mix.shell().info("")

            hits
            |> Enum.with_index(1)
            |> Enum.each(fn {result, idx} ->
              Mix.shell().info("#{idx}. #{result["readable_id"]} - #{result["source_name"]}")
              Mix.shell().info("   Country: #{result["country_code"]}")
              Mix.shell().info("   Type: #{result["source_type"]}")
              Mix.shell().info("")
            end)
          end

        {:error, reason} ->
          Mix.shell().error("❌ Search failed: #{inspect(reason)}")
          exit({:shutdown, 1})
      end
    end
  end
end
