defmodule Mix.Tasks.MetaSelfEvolve do
  @moduledoc """
  Mix task for Meta-Evolution ↔ Self-Evolution bridge operations.

  This task provides CLI access to the bidirectional bridge between:
  - Meta-Evolution (YAML genetic library in `.aiad/meta-evolution/`)
  - Self-Evolution Coordinator (GenServer managing agent evolution)

  ## Commands

      # Show bridge status
      mix meta_self_evolve status

      # Sync genetic library to SelfEvolutionCoordinator
      mix meta_self_evolve sync

      # Trigger full bidirectional evolution cycle
      mix meta_self_evolve cycle

      # Export fitness metrics to genetic library
      mix meta_self_evolve export

      # Import traits from genetic library
      mix meta_self_evolve import

  ## Options

      --verbose    Show detailed output
      --dry-run    Preview operations without executing
      --force      Skip confirmation prompts

  ## Examples

      # Basic status check
      mix meta_self_evolve status

      # Verbose sync with details
      mix meta_self_evolve sync --verbose

      # Dry-run of full cycle
      mix meta_self_evolve cycle --dry-run

  """
  use Mix.Task

  require Logger

  @shortdoc "Meta-Evolution ↔ Self-Evolution bridge operations"

  @switches [
    verbose: :boolean,
    dry_run: :boolean,
    force: :boolean,
    min_fitness: :float,
    max_traits: :integer
  ]

  @aliases [
    v: :verbose,
    n: :dry_run,
    f: :force
  ]

  @impl Mix.Task
  def run(args) do
    {opts, args, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    # Start required applications
    Mix.Task.run("app.start")

    case args do
      ["status" | _] -> status(opts)
      ["sync" | _] -> sync(opts)
      ["cycle" | _] -> cycle(opts)
      ["export" | _] -> export_fitness(opts)
      ["import" | _] -> import_traits(opts)
      [] -> status(opts)
      _ -> usage()
    end
  end

  # ============================================================================
  # Commands
  # ============================================================================

  defp status(opts) do
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("""

    ╔═══════════════════════════════════════════════════════════════════════════════╗
    ║           🧬 META-EVOLUTION ↔ SELF-EVOLUTION BRIDGE STATUS                    ║
    ╚═══════════════════════════════════════════════════════════════════════════════╝
    """)

    # Get bridge status
    case get_bridge_status() do
      {:error, reason} ->
        Mix.shell().error("Failed to get bridge status: #{inspect(reason)}")

      status when is_map(status) ->
        print_status(status, verbose)
    end

    # Get coordinator status
    case get_coordinator_meta_status() do
      {:ok, meta_status} ->
        print_coordinator_meta_status(meta_status, verbose)

      {:error, reason} ->
        Mix.shell().error("Failed to get coordinator meta status: #{inspect(reason)}")
    end

    Mix.shell().info("")
  end

  defp sync(opts) do
    verbose = Keyword.get(opts, :verbose, false)
    dry_run = Keyword.get(opts, :dry_run, false)
    min_fitness = Keyword.get(opts, :min_fitness, 0.8)

    Mix.shell().info("\n🔄 Syncing genetic library to SelfEvolutionCoordinator...")

    if dry_run do
      Mix.shell().info("   [DRY RUN] Would sync traits with fitness >= #{min_fitness}")
      show_sync_preview(min_fitness, verbose)
    else
      case do_sync(min_fitness: min_fitness) do
        {:ok, result} ->
          Mix.shell().info("   ✅ Sync completed successfully!")
          if verbose, do: print_sync_result(result)

        {:error, reason} ->
          Mix.shell().error("   ❌ Sync failed: #{inspect(reason)}")
      end
    end
  end

  defp cycle(opts) do
    verbose = Keyword.get(opts, :verbose, false)
    dry_run = Keyword.get(opts, :dry_run, false)
    force = Keyword.get(opts, :force, false)

    Mix.shell().info("\n🔄 Triggering full bidirectional evolution cycle...")

    unless force or dry_run do
      unless Mix.shell().yes?("This will run a complete bidirectional cycle. Continue?") do
        Mix.shell().info("Aborted.")
        System.halt(0)
      end
    end

    if dry_run do
      Mix.shell().info("   [DRY RUN] Would execute:")
      Mix.shell().info("   1. Load genetic library traits")
      Mix.shell().info("   2. Apply traits to SelfEvolutionCoordinator")
      Mix.shell().info("   3. Trigger guided evolution")
      Mix.shell().info("   4. Export fitness metrics")
      Mix.shell().info("   5. Update meta-evolution dashboard")
    else
      case do_bidirectional_cycle() do
        {:ok, result} ->
          Mix.shell().info("   ✅ Bidirectional cycle completed!")
          if verbose, do: print_cycle_result(result)

        {:error, reason} ->
          Mix.shell().error("   ❌ Cycle failed: #{inspect(reason)}")
      end
    end
  end

  defp export_fitness(opts) do
    verbose = Keyword.get(opts, :verbose, false)
    dry_run = Keyword.get(opts, :dry_run, false)

    Mix.shell().info("\n📤 Exporting fitness metrics to genetic library...")

    if dry_run do
      Mix.shell().info("   [DRY RUN] Would export current fitness metrics")
      Mix.shell().info("   - Agent fitness scores")
      Mix.shell().info("   - Pattern effectiveness")
      Mix.shell().info("   - Emergence patterns")
    else
      case do_export_fitness() do
        {:ok, result} ->
          Mix.shell().info("   ✅ Export completed!")
          if verbose, do: print_export_result(result)

        {:error, reason} ->
          Mix.shell().error("   ❌ Export failed: #{inspect(reason)}")
      end
    end
  end

  defp import_traits(opts) do
    verbose = Keyword.get(opts, :verbose, false)
    dry_run = Keyword.get(opts, :dry_run, false)
    min_fitness = Keyword.get(opts, :min_fitness, 0.8)
    max_traits = Keyword.get(opts, :max_traits, 20)

    Mix.shell().info("\n📥 Importing traits from genetic library...")

    if dry_run do
      Mix.shell().info("   [DRY RUN] Would import traits:")
      Mix.shell().info("   - Min fitness: #{min_fitness}")
      Mix.shell().info("   - Max traits: #{max_traits}")
      show_import_preview(min_fitness, max_traits, verbose)
    else
      case do_import_traits(min_fitness: min_fitness, max_traits: max_traits) do
        {:ok, result} ->
          Mix.shell().info("   ✅ Import completed!")
          if verbose, do: print_import_result(result)

        {:error, reason} ->
          Mix.shell().error("   ❌ Import failed: #{inspect(reason)}")
      end
    end
  end

  defp usage do
    Mix.shell().info("""

    Usage: mix meta_self_evolve <command> [options]

    Commands:
      status    Show bridge status and connectivity
      sync      Sync genetic library to SelfEvolutionCoordinator
      cycle     Run full bidirectional evolution cycle
      export    Export fitness metrics to genetic library
      import    Import traits from genetic library

    Options:
      --verbose, -v    Show detailed output
      --dry-run, -n    Preview without executing
      --force, -f      Skip confirmation prompts
      --min-fitness    Minimum fitness threshold (default: 0.8)
      --max-traits     Maximum traits to import (default: 20)

    Examples:
      mix meta_self_evolve status
      mix meta_self_evolve sync --verbose
      mix meta_self_evolve cycle --dry-run
      mix meta_self_evolve import --min-fitness 0.9 --max-traits 10

    """)
  end

  # ============================================================================
  # Bridge Operations
  # ============================================================================

  defp get_bridge_status do
    try do
      alias Prismatic.Evolution.MetaSelfEvolveBridge
      MetaSelfEvolveBridge.status()
    rescue
      e -> {:error, Exception.message(e)}
    catch
      :exit, reason -> {:error, reason}
    end
  end

  defp get_coordinator_meta_status do
    try do
      alias Prismatic.AIAD.SelfEvolutionCoordinator
      {:ok, SelfEvolutionCoordinator.get_meta_evolution_status()}
    rescue
      e -> {:error, Exception.message(e)}
    catch
      :exit, reason -> {:error, reason}
    end
  end

  defp do_sync(opts) do
    try do
      alias Prismatic.Evolution.MetaSelfEvolveBridge
      MetaSelfEvolveBridge.sync_genetic_library(opts)
    rescue
      e -> {:error, Exception.message(e)}
    catch
      :exit, reason -> {:error, reason}
    end
  end

  defp do_bidirectional_cycle do
    try do
      alias Prismatic.Evolution.MetaSelfEvolveBridge
      MetaSelfEvolveBridge.bidirectional_cycle()
    rescue
      e -> {:error, Exception.message(e)}
    catch
      :exit, reason -> {:error, reason}
    end
  end

  defp do_export_fitness do
    try do
      alias Prismatic.Evolution.MetaSelfEvolveBridge
      MetaSelfEvolveBridge.import_self_evolve_fitness()
    rescue
      e -> {:error, Exception.message(e)}
    catch
      :exit, reason -> {:error, reason}
    end
  end

  defp do_import_traits(opts) do
    try do
      alias Prismatic.Evolution.MetaSelfEvolveBridge
      MetaSelfEvolveBridge.sync_genetic_library(opts)
    rescue
      e -> {:error, Exception.message(e)}
    catch
      :exit, reason -> {:error, reason}
    end
  end

  # ============================================================================
  # Output Formatting
  # ============================================================================

  defp print_status(status, verbose) do
    connection = Map.get(status, :connection_health, :unknown)

    connection_icon =
      case connection do
        :healthy -> "✅ Healthy"
        :partial -> "⚠️ Partial"
        :disconnected -> "❌ Disconnected"
        _ -> "❓ Unknown"
      end

    bridge_version = Map.get(status, :bridge_version, "unknown")
    last_sync = Map.get(status, :last_sync)

    Mix.shell().info("""
    📊 Bridge Status:
       Version: #{bridge_version}
       Connection: #{connection_icon}
       Last Sync: #{format_datetime(last_sync)}
    """)

    # Meta-evolution status
    if meta = Map.get(status, :meta_evolution) do
      meta_gen = Map.get(meta, :generation, "N/A")
      meta_name = Map.get(meta, :name, "N/A")
      meta_fitness = Map.get(meta, :fitness, "N/A")
      meta_status = Map.get(meta, :status, "N/A")

      Mix.shell().info("""
      🧬 Meta-Evolution:
         Generation: #{meta_gen} (#{meta_name})
         Fitness: #{meta_fitness}
         Status: #{meta_status}
      """)
    end

    # Current genetics
    if genetics = Map.get(status, :current_genetics) do
      gen_generation = Map.get(genetics, :generation, "N/A")
      gen_name = Map.get(genetics, :name, "N/A")
      gen_fitness = Map.get(genetics, :fitness, "N/A")
      gen_traits_count = Map.get(genetics, :traits_count, 0)

      Mix.shell().info("""
      📚 Current Genetics:
         Generation: #{gen_generation} (#{gen_name})
         Fitness: #{gen_fitness}
         Traits Count: #{gen_traits_count}
      """)
    end

    # Self-evolution status
    if self_evolve = Map.get(status, :self_evolution) do
      se_status = Map.get(self_evolve, :status, "N/A")
      se_generation = Map.get(self_evolve, :generation, "N/A")
      se_agent_count = Map.get(self_evolve, :agent_count, 0)
      se_avg_fitness = Map.get(self_evolve, :average_fitness, "N/A")

      Mix.shell().info("""
      🔄 Self-Evolution:
         Status: #{se_status}
         Generation: #{se_generation}
         Agent Count: #{se_agent_count}
         Avg Fitness: #{se_avg_fitness}
      """)
    end

    if verbose do
      Mix.shell().info("\n   Full Status: #{inspect(status, pretty: true)}")
    end
  end

  defp print_coordinator_meta_status(meta_status, verbose) do
    connected = Map.get(meta_status, :connected, false)

    Mix.shell().info("""
    🧬 Coordinator Meta-Evolution State:
       Connected: #{if connected, do: "✅ Yes", else: "❌ No"}
       Current Generation: #{Map.get(meta_status, :current_generation, "N/A")}
       Generation Name: #{Map.get(meta_status, :generation_name, "N/A")}
       Generation Fitness: #{Map.get(meta_status, :generation_fitness, "N/A")}
       Traits Loaded: #{Map.get(meta_status, :traits_loaded, 0)}
       Last Sync: #{format_datetime(Map.get(meta_status, :last_sync))}
    """)

    if verbose do
      if bridge_config = Map.get(meta_status, :bridge_config) do
        Mix.shell().info("   Bridge Config:")

        for {key, value} <- bridge_config do
          Mix.shell().info("     - #{key}: #{value}")
        end
      end
    end
  end

  defp print_sync_result(result) do
    traits_synced = Map.get(result, :traits_imported, Map.get(result, :traits_synced, 0))
    generation = Map.get(result, :generation, "N/A")
    duration = Map.get(result, :duration_ms, "N/A")
    timestamp = Map.get(result, :timestamp)

    Mix.shell().info("""

       Sync Details:
         Traits Imported: #{traits_synced}
         Generation: #{generation}
         Duration: #{duration}ms
         Timestamp: #{format_datetime(timestamp)}
    """)
  end

  defp print_cycle_result(result) do
    sync = if Map.get(result, :sync_success, false), do: "✅", else: "❌"
    evolution = if Map.get(result, :evolution_success, false), do: "✅", else: "❌"
    export = if Map.get(result, :export_success, false), do: "✅", else: "❌"
    dashboard = if Map.get(result, :dashboard_updated, false), do: "✅", else: "❌"
    duration = Map.get(result, :total_duration_ms, "N/A")

    Mix.shell().info("""

       Cycle Details:
         Sync: #{sync}
         Evolution: #{evolution}
         Export: #{export}
         Dashboard: #{dashboard}
         Duration: #{duration}ms
    """)
  end

  defp print_export_result(result) do
    agents = Map.get(result, :agents_exported, 0)
    patterns = Map.get(result, :patterns_exported, 0)
    fitness = Map.get(result, :fitness_updated, false)

    Mix.shell().info("""

       Export Details:
         Agents Exported: #{agents}
         Patterns Exported: #{patterns}
         Fitness Updated: #{if fitness, do: "✅", else: "❌"}
    """)
  end

  defp print_import_result(result) do
    traits = Map.get(result, :traits_imported, Map.get(result, :traits_synced, 0))
    applied = Map.get(result, :applied, false)

    Mix.shell().info("""

       Import Details:
         Traits Imported: #{traits}
         Applied to Evolution: #{if applied, do: "✅", else: "❌"}
    """)
  end

  defp show_sync_preview(min_fitness, verbose) do
    case load_genetic_library_preview(min_fitness) do
      {:ok, preview} ->
        trait_count = Map.get(preview, :trait_count, 0)
        generation_count = Map.get(preview, :generation_count, 0)
        by_generation = Map.get(preview, :by_generation, %{})

        Mix.shell().info(
          "   Would sync #{trait_count} traits from #{generation_count} generations"
        )

        if verbose do
          for {gen, traits} <- by_generation do
            Mix.shell().info("     - #{gen}: #{length(traits)} traits")
          end
        end

      {:error, reason} ->
        Mix.shell().error("   Cannot preview: #{inspect(reason)}")
    end
  end

  defp show_import_preview(min_fitness, max_traits, _verbose) do
    Mix.shell().info("   Filtering: fitness >= #{min_fitness}, max #{max_traits} traits")
  end

  defp load_genetic_library_preview(min_fitness) do
    genetic_library_path =
      Path.join([
        File.cwd!(),
        ".aiad",
        "meta-evolution",
        "genetic-library"
      ])

    if File.dir?(genetic_library_path) do
      files = Path.wildcard(Path.join(genetic_library_path, "*.yaml"))

      by_generation =
        files
        |> Enum.map(fn file ->
          case YamlElixir.read_from_file(file) do
            {:ok, data} ->
              traits = get_in(data, ["traits"]) || %{}

              filtered =
                Enum.filter(traits, fn {_k, v} ->
                  (v["fitness"] || 0) >= min_fitness
                end)

              {Path.basename(file, ".yaml"), filtered}

            _ ->
              {Path.basename(file, ".yaml"), []}
          end
        end)
        |> Enum.into(%{})

      trait_count = by_generation |> Map.values() |> Enum.map(&length/1) |> Enum.sum()

      {:ok,
       %{
         trait_count: trait_count,
         generation_count: length(files),
         by_generation: by_generation
       }}
    else
      {:error, :genetic_library_not_found}
    end
  end

  defp format_datetime(nil), do: "Never"
  defp format_datetime(%DateTime{} = dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
  defp format_datetime(other), do: inspect(other)
end
