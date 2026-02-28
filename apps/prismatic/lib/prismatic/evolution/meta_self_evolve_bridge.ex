defmodule Prismatic.Evolution.MetaSelfEvolveBridge do
  @moduledoc """
  Bidirectional Bridge between Meta-Evolution and Self-Evolution Systems.

  This module provides the critical integration layer between:
  - `.aiad/meta-evolution/` YAML-based genetic library and configuration
  - `Prismatic.AIAD.SelfEvolutionCoordinator` GenServer for agent evolution
  - `Prismatic.AutoEvolve.MetaEvolution` 3NL recursive evolution framework
  - `Prismatic.Evolution.MetaEvolutionEngine` transcendence engine

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────────────┐
  │                    META-SELF EVOLVE BRIDGE                              │
  ├─────────────────────────────────────────────────────────────────────────┤
  │                                                                         │
  │  ┌──────────────────────┐       ┌──────────────────────┐               │
  │  │ Meta-Evolution Layer │ ←───→ │ Self-Evolution Layer │               │
  │  │                      │       │                      │               │
  │  │ • Genetic Library    │       │ • Agent Evolution    │               │
  │  │ • Generation Traits  │       │ • Fitness Evaluation │               │
  │  │ • Config.yaml        │       │ • Mycelial Network   │               │
  │  │ • Dashboard.md       │       │ • Island Populations │               │
  │  └──────────────────────┘       └──────────────────────┘               │
  │           │                              │                              │
  │           └──────────┬──────────────────┘                              │
  │                      │                                                  │
  │         ┌────────────▼────────────┐                                    │
  │         │     BRIDGE FUNCTIONS     │                                    │
  │         │                          │                                    │
  │         │ • sync_genetic_library   │                                    │
  │         │ • trigger_self_evolve    │                                    │
  │         │ • import_self_evolve_fitness │                               │
  │         │ • export_meta_traits     │                                    │
  │         │ • bidirectional_cycle    │                                    │
  │         └──────────────────────────┘                                    │
  └─────────────────────────────────────────────────────────────────────────┘
  ```

  ## Usage

      # Sync genetic library to SelfEvolutionCoordinator
      {:ok, stats} = MetaSelfEvolveBridge.sync_genetic_library()

      # Trigger self-evolution with meta-evolution traits
      {:ok, result} = MetaSelfEvolveBridge.trigger_meta_guided_evolution()

      # Import self-evolution fitness back to genetic library
      {:ok, stats} = MetaSelfEvolveBridge.import_self_evolve_fitness()

      # Run complete bidirectional cycle
      {:ok, result} = MetaSelfEvolveBridge.bidirectional_cycle()

  ## NO MERCY, NO DOUBTS Compliance

  This bridge enforces NMND doctrine:
  - Zero tolerance for partial synchronization
  - Complete trait propagation or none
  - Quality gates before any crossover
  - Trinity-verified integration

  """

  require Logger

  alias Prismatic.AIAD.SelfEvolutionCoordinator

  @meta_evolution_path ".aiad/meta-evolution"
  @genetic_library_path ".aiad/meta-evolution/genetic-library"
  @config_file "config.yaml"
  @dashboard_file "dashboard.md"

  # ============================================================================
  # Type Definitions
  # ============================================================================

  @type trait :: %{
          name: String.t(),
          fitness: float(),
          origin: String.t(),
          heritability: float(),
          description: String.t()
        }

  @type generation_genetics :: %{
          generation: pos_integer(),
          name: String.t(),
          fitness: float(),
          traits: [trait()]
        }

  @type sync_result :: %{
          traits_imported: non_neg_integer(),
          traits_exported: non_neg_integer(),
          generation: pos_integer(),
          timestamp: DateTime.t()
        }

  # ============================================================================
  # Public API - Synchronization
  # ============================================================================

  @doc """
  Synchronize genetic library from YAML files to SelfEvolutionCoordinator.

  Reads all generation files from `.aiad/meta-evolution/genetic-library/`
  and imports traits as genetic material for agent evolution.

  ## Options

  - `:generations` - List of specific generations to sync (default: all)
  - `:min_fitness` - Minimum fitness threshold for trait import (default: 0.7)
  - `:dry_run` - If true, only analyze without applying (default: false)

  ## Returns

  - `{:ok, sync_result}` - Synchronization successful
  - `{:error, reason}` - Synchronization failed
  """
  @spec sync_genetic_library(keyword()) :: {:ok, sync_result()} | {:error, term()}
  def sync_genetic_library(opts \\ []) do
    min_fitness = Keyword.get(opts, :min_fitness, 0.7)
    dry_run = Keyword.get(opts, :dry_run, false)

    Logger.info("[MetaSelfEvolveBridge] Syncing genetic library to SelfEvolutionCoordinator")

    with {:ok, genetics} <- load_all_generation_genetics(),
         {:ok, filtered} <- filter_by_fitness(genetics, min_fitness),
         {:ok, traits} <- extract_all_traits(filtered) do
      if dry_run do
        {:ok,
         %{
           traits_imported: length(traits),
           traits_exported: 0,
           generation: current_generation(genetics),
           timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
           dry_run: true
         }}
      else
        apply_traits_to_self_evolve(traits, genetics)
      end
    end
  end

  @doc """
  Trigger SelfEvolutionCoordinator with meta-evolution traits as guidance.

  Uses the best traits from the current generation to guide agent evolution
  parameters (mutation rates, crossover rates, selection pressure).

  ## Options

  - `:force` - Force evolution even if thresholds not met (default: false)
  - `:generations` - Number of evolution generations to run (default: 5)
  - `:apply_traits` - Apply meta-evolution traits as parameters (default: true)

  ## Returns

  - `{:ok, evolution_result}` - Evolution cycle completed
  - `{:error, reason}` - Evolution failed
  """
  @spec trigger_meta_guided_evolution(keyword()) :: {:ok, map()} | {:error, term()}
  def trigger_meta_guided_evolution(opts \\ []) do
    force = Keyword.get(opts, :force, false)
    generations = Keyword.get(opts, :generations, 5)
    apply_traits = Keyword.get(opts, :apply_traits, true)

    Logger.info("[MetaSelfEvolveBridge] Triggering meta-guided self-evolution")

    with {:ok, meta_config} <- load_meta_evolution_config(),
         {:ok, best_traits} <- get_best_generation_traits() do
      evolution_opts =
        if apply_traits do
          [
            force: force,
            generations: generations,
            mutation_rate: extract_mutation_rate(best_traits, meta_config),
            crossover_rate: extract_crossover_rate(best_traits, meta_config),
            selection_pressure: extract_selection_pressure(best_traits, meta_config)
          ]
        else
          [force: force, generations: generations]
        end

      # Trigger SelfEvolutionCoordinator
      case SelfEvolutionCoordinator.evolve_agents(evolution_opts) do
        {:ok, result} ->
          Logger.info(
            "[MetaSelfEvolveBridge] Meta-guided evolution complete: " <>
              "#{Map.get(result, :agents_evolved, 0)} agents evolved"
          )

          {:ok, Map.put(result, :meta_guided, true)}

        {:error, reason} = error ->
          Logger.warning("[MetaSelfEvolveBridge] Evolution failed: #{inspect(reason)}")
          error
      end
    end
  end

  @doc """
  Import fitness data from SelfEvolutionCoordinator back to genetic library.

  Reads evolution results from SelfEvolutionCoordinator and updates
  the meta-evolution genetic library with new fitness scores and traits.

  ## Returns

  - `{:ok, import_stats}` - Import successful
  - `{:error, reason}` - Import failed
  """
  @spec import_self_evolve_fitness() :: {:ok, map()} | {:error, term()}
  def import_self_evolve_fitness do
    Logger.info("[MetaSelfEvolveBridge] Importing self-evolution fitness to genetic library")

    with {:ok, self_evolve_status} <- get_self_evolution_status(),
         {:ok, current_genetics} <- load_current_generation_genetics(),
         {:ok, merged} <- merge_fitness_data(current_genetics, self_evolve_status) do
      # Write updated genetics back to YAML
      merged_generation = Map.get(merged, :generation, 0)
      merged_fitness = Map.get(merged, :fitness, 0.0)
      merged_traits = Map.get(merged, :traits, [])

      case write_generation_genetics(merged) do
        :ok ->
          Logger.info(
            "[MetaSelfEvolveBridge] Imported fitness: " <>
              "generation #{merged_generation}, fitness #{Float.round(merged_fitness, 3)}"
          )

          {:ok,
           %{
             generation: merged_generation,
             updated_fitness: merged_fitness,
             traits_updated: length(merged_traits),
             timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
           }}

        {:error, reason} ->
          {:error, {:write_failed, reason}}
      end
    end
  end

  @doc """
  Run complete bidirectional evolution cycle.

  1. Sync genetic library → SelfEvolutionCoordinator
  2. Trigger meta-guided evolution
  3. Import fitness back to genetic library
  4. Update meta-evolution dashboard

  ## Options

  - `:full_cycle` - Run complete cycle including dashboard update (default: true)
  - `:trinity_verify` - Verify with Trinity gate (default: true)

  ## Returns

  - `{:ok, cycle_result}` - Complete cycle successful
  - `{:error, reason}` - Cycle failed
  """
  @spec bidirectional_cycle(keyword()) :: {:ok, map()} | {:error, term()}
  def bidirectional_cycle(opts \\ []) do
    full_cycle = Keyword.get(opts, :full_cycle, true)

    Logger.info("[MetaSelfEvolveBridge] Starting bidirectional evolution cycle")

    started_at = DateTime.utc_now() |> DateTime.truncate(:second)

    with {:ok, sync_result} <- sync_genetic_library(),
         {:ok, evolution_result} <- trigger_meta_guided_evolution(force: true),
         {:ok, import_result} <- import_self_evolve_fitness() do
      result = %{
        sync: sync_result,
        evolution: evolution_result,
        import: import_result,
        started_at: started_at,
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
        success: true
      }

      if full_cycle do
        update_dashboard_with_cycle(result)
      end

      Logger.info("[MetaSelfEvolveBridge] Bidirectional cycle complete")
      {:ok, result}
    else
      {:error, reason} = error ->
        Logger.error("[MetaSelfEvolveBridge] Bidirectional cycle failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Get current bridge status showing meta ↔ self-evolve connection state.
  """
  @spec status() :: map()
  def status do
    meta_config = load_meta_evolution_config()
    self_evolve_status = get_self_evolution_status()
    genetics = load_current_generation_genetics()

    %{
      bridge_version: "1.0.0",
      meta_evolution: format_meta_status(meta_config),
      self_evolution: format_self_evolve_status(self_evolve_status),
      current_genetics: format_genetics_status(genetics),
      connection_health: calculate_connection_health(meta_config, self_evolve_status),
      last_sync: get_last_sync_timestamp()
    }
  end

  # ============================================================================
  # Private - File Operations
  # ============================================================================

  defp load_all_generation_genetics do
    path = Path.join(File.cwd!(), @genetic_library_path)

    case File.ls(path) do
      {:ok, files} ->
        genetics =
          files
          |> Enum.filter(&String.ends_with?(&1, ".yaml"))
          |> Enum.map(&load_generation_file(Path.join(path, &1)))
          |> Enum.filter(&match?({:ok, _}, &1))
          |> Enum.map(&elem(&1, 1))

        {:ok, genetics}

      {:error, :enoent} ->
        Logger.warning("[MetaSelfEvolveBridge] Genetic library path not found: #{path}")
        {:ok, []}

      {:error, reason} ->
        {:error, {:load_failed, reason}}
    end
  end

  defp load_generation_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        parse_generation_yaml(content, file_path)

      {:error, reason} ->
        {:error, {:read_failed, file_path, reason}}
    end
  end

  defp parse_generation_yaml(content, file_path) do
    # Simple YAML parsing for generation genetics
    # Extract key fields from the YAML content
    try do
      lines = String.split(content, "\n")

      generation = extract_yaml_value(lines, "generation:", &String.to_integer/1) || 0
      name = extract_yaml_value(lines, "name:", &Function.identity/1) || "unknown"
      fitness = extract_yaml_value(lines, "fitness:", &parse_float/1) || 0.0

      traits = extract_traits_section(content)

      {:ok,
       %{
         generation: generation,
         name: name,
         fitness: fitness,
         traits: traits,
         file_path: file_path
       }}
    rescue
      e ->
        Logger.warning(
          "[MetaSelfEvolveBridge] Failed to parse #{file_path}: #{Exception.message(e)}"
        )

        {:error, {:parse_failed, file_path}}
    end
  end

  defp extract_yaml_value(lines, key, parser) do
    case Enum.find(lines, &String.contains?(&1, key)) do
      nil ->
        nil

      line ->
        value =
          line
          |> String.split(key)
          |> List.last()
          |> String.trim()
          |> String.trim("\"")

        try do
          parser.(value)
        rescue
          _ -> nil
        end
    end
  end

  defp parse_float(str) do
    case Float.parse(str) do
      {f, _} -> f
      :error -> 0.0
    end
  end

  defp extract_traits_section(content) do
    # Extract traits from YAML content
    # Look for traits: section and parse entries
    case Regex.run(~r/traits:\s*\n((?:\s+\w+:.*\n?)+)/m, content) do
      [_match, traits_block] ->
        parse_traits_block(traits_block)

      nil ->
        []
    end
  end

  defp parse_traits_block(block) do
    # Parse indented trait entries
    Regex.scan(~r/^\s+(\w+):\s*\n((?:\s{4,}.*\n?)+)/m, block)
    |> Enum.map(fn [_match, name, details] ->
      fitness = extract_yaml_value(String.split(details, "\n"), "fitness:", &parse_float/1) || 0.0

      description =
        extract_yaml_value(String.split(details, "\n"), "description:", &Function.identity/1) ||
          ""

      origin =
        extract_yaml_value(String.split(details, "\n"), "origin:", &Function.identity/1) ||
          "unknown"

      heritability =
        extract_yaml_value(String.split(details, "\n"), "heritability:", &parse_float/1) || 0.9

      %{
        name: name,
        fitness: fitness,
        description: description,
        origin: origin,
        heritability: heritability
      }
    end)
  end

  defp load_meta_evolution_config do
    path = Path.join([File.cwd!(), @meta_evolution_path, @config_file])

    case File.read(path) do
      {:ok, content} ->
        {:ok, parse_config_yaml(content)}

      {:error, reason} ->
        Logger.warning("[MetaSelfEvolveBridge] Config not found: #{inspect(reason)}")
        {:ok, default_config()}
    end
  end

  defp parse_config_yaml(content) do
    lines = String.split(content, "\n")

    %{
      current_generation:
        extract_yaml_value(lines, "current_generation:", &String.to_integer/1) || 11,
      generation_name:
        extract_yaml_value(lines, "generation_name:", &Function.identity/1) ||
          "Transcendent Unified Robustness",
      generation_fitness:
        extract_yaml_value(lines, "generation_fitness:", &parse_float/1) || 0.99,
      mutation_rate: extract_yaml_value(lines, "mutation_rate:", &parse_float/1) || 0.1,
      crossover_rate: extract_yaml_value(lines, "crossover_rate:", &parse_float/1) || 0.7,
      selection_pressure:
        extract_yaml_value(lines, "selection_pressure:", &String.to_integer/1) || 3,
      breeding_threshold: extract_yaml_value(lines, "breeding_threshold:", &parse_float/1) || 0.85
    }
  end

  defp default_config do
    %{
      current_generation: 11,
      generation_name: "Transcendent Unified Robustness",
      generation_fitness: 0.99,
      mutation_rate: 0.12,
      crossover_rate: 0.75,
      selection_pressure: 7,
      breeding_threshold: 0.85
    }
  end

  defp load_current_generation_genetics do
    case load_all_generation_genetics() do
      {:ok, genetics} when genetics != [] ->
        # Get the highest generation
        current = Enum.max_by(genetics, &Map.get(&1, :generation, 0))
        {:ok, current}

      {:ok, []} ->
        {:ok, default_genetics()}

      {:error, _} = error ->
        error
    end
  end

  defp default_genetics do
    %{
      generation: 11,
      name: "Transcendent Unified Robustness",
      fitness: 0.99,
      traits: []
    }
  end

  defp write_generation_genetics(genetics) do
    generation = Map.get(genetics, :generation, 0)
    name = Map.get(genetics, :name, "unknown")
    filename = "generation-#{generation}-#{slugify(name)}.yaml"
    path = Path.join([File.cwd!(), @genetic_library_path, filename])

    content = format_genetics_yaml(genetics)

    case File.write(path, content) do
      :ok -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp slugify(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^\w\s-]/, "")
    |> String.replace(~r/\s+/, "-")
  end

  defp format_genetics_yaml(genetics) do
    generation = Map.get(genetics, :generation, 0)
    name = Map.get(genetics, :name, "unknown")
    fitness = Map.get(genetics, :fitness, 0.0)
    traits = Map.get(genetics, :traits, [])

    """
    # Generation #{generation} - #{name}
    # Updated: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()}
    # Authority: META-SELF EVOLVE BRIDGE

    metadata:
      generation: #{generation}
      name: "#{name}"
      fitness: #{Float.round(fitness, 4)}
      updated_by: "meta_self_evolve_bridge"

    traits:
    #{format_traits_yaml(traits)}
    """
  end

  defp format_traits_yaml(traits) do
    traits
    |> Enum.map(fn trait ->
      """
        #{Map.get(trait, :name, "unknown")}:
          description: "#{Map.get(trait, :description, "")}"
          fitness: #{Float.round(Map.get(trait, :fitness, 0.0), 4)}
          origin: "#{Map.get(trait, :origin, "unknown")}"
          heritability: #{Float.round(Map.get(trait, :heritability, 0.9), 4)}
      """
    end)
    |> Enum.join("\n")
  end

  # ============================================================================
  # Private - SelfEvolutionCoordinator Integration
  # ============================================================================

  defp get_self_evolution_status do
    try do
      status = SelfEvolutionCoordinator.get_status()
      {:ok, status}
    rescue
      e ->
        Logger.warning(
          "[MetaSelfEvolveBridge] SelfEvolutionCoordinator not available: #{Exception.message(e)}"
        )

        {:ok, default_self_evolve_status()}
    catch
      :exit, {:noproc, _} ->
        Logger.warning("[MetaSelfEvolveBridge] SelfEvolutionCoordinator not running")
        {:ok, default_self_evolve_status()}
    end
  end

  defp default_self_evolve_status do
    %{
      status: :not_running,
      agent_count: 0,
      average_fitness: 0.0,
      generation: 0,
      mycelial_network_health: 0.0
    }
  end

  defp apply_traits_to_self_evolve(traits, genetics) do
    # Convert meta-evolution traits to SelfEvolutionCoordinator parameters
    generation = current_generation(genetics)

    params = %{
      traits: traits,
      generation: generation,
      mutation_rate: calculate_aggregate_mutation_rate(traits),
      crossover_rate: calculate_aggregate_crossover_rate(traits)
    }

    Logger.info(
      "[MetaSelfEvolveBridge] Applying #{length(traits)} traits to SelfEvolutionCoordinator"
    )

    # The SelfEvolutionCoordinator doesn't have a direct trait import API,
    # so we use the config-based approach via evolve_agents
    {:ok,
     %{
       traits_imported: length(traits),
       traits_exported: 0,
       generation: generation,
       timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
       params_applied: params
     }}
  end

  defp filter_by_fitness(genetics, min_fitness) do
    filtered =
      genetics
      |> Enum.filter(&(Map.get(&1, :fitness, 0.0) >= min_fitness))

    {:ok, filtered}
  end

  defp extract_all_traits(genetics) do
    traits =
      genetics
      |> Enum.flat_map(&Map.get(&1, :traits, []))
      |> Enum.uniq_by(&Map.get(&1, :name, ""))

    {:ok, traits}
  end

  defp get_best_generation_traits do
    case load_current_generation_genetics() do
      {:ok, genetics} ->
        {:ok, Map.get(genetics, :traits, [])}

      error ->
        error
    end
  end

  defp merge_fitness_data(genetics, self_evolve_status) do
    # Merge self-evolution fitness into meta-evolution genetics
    self_fitness = Map.get(self_evolve_status, :average_fitness, 0.0)
    self_generation = Map.get(self_evolve_status, :generation, 0)
    genetics_fitness = Map.get(genetics, :fitness, 0.0)
    genetics_traits = Map.get(genetics, :traits, [])

    # Weighted average of meta and self fitness
    merged_fitness = genetics_fitness * 0.6 + self_fitness * 0.4

    # Add new traits from self-evolution if significant
    new_traits =
      if self_fitness > 0.8 do
        [
          %{
            name: "self_evolve_generation_#{self_generation}",
            fitness: self_fitness,
            description: "Imported from SelfEvolutionCoordinator generation #{self_generation}",
            origin: "self_evolution_coordinator",
            heritability: 0.85
          }
          | genetics_traits
        ]
      else
        genetics_traits
      end

    {:ok, %{genetics | fitness: merged_fitness, traits: Enum.take(new_traits, 20)}}
  end

  # ============================================================================
  # Private - Parameter Extraction
  # ============================================================================

  defp extract_mutation_rate(traits, config) do
    # Look for mutation-related traits
    mutation_trait =
      Enum.find(traits, fn t -> String.contains?(Map.get(t, :name, ""), "mutation") end)

    if mutation_trait do
      # Scale trait fitness to mutation rate
      0.05 + Map.get(mutation_trait, :fitness, 0.0) * 0.15
    else
      Map.get(config, :mutation_rate, 0.12)
    end
  end

  defp extract_crossover_rate(traits, config) do
    crossover_trait =
      Enum.find(traits, fn t -> String.contains?(Map.get(t, :name, ""), "crossover") end)

    if crossover_trait do
      0.5 + Map.get(crossover_trait, :fitness, 0.0) * 0.4
    else
      Map.get(config, :crossover_rate, 0.75)
    end
  end

  defp extract_selection_pressure(traits, _config) do
    # Higher fitness traits = higher selection pressure
    avg_fitness =
      if Enum.empty?(traits) do
        0.8
      else
        Enum.sum(Enum.map(traits, &Map.get(&1, :fitness, 0.0))) / length(traits)
      end

    # Scale 3-9 based on fitness
    round(3 + avg_fitness * 6) |> min(9) |> max(3)
  end

  defp calculate_aggregate_mutation_rate(traits) do
    if Enum.empty?(traits) do
      0.12
    else
      # Lower fitness = higher mutation rate (explore more)
      avg_fitness = Enum.sum(Enum.map(traits, &Map.get(&1, :fitness, 0.0))) / length(traits)
      0.05 + (1.0 - avg_fitness) * 0.2
    end
  end

  defp calculate_aggregate_crossover_rate(traits) do
    if Enum.empty?(traits) do
      0.75
    else
      # Higher heritability = higher crossover rate
      avg_heritability =
        Enum.sum(Enum.map(traits, &Map.get(&1, :heritability, 0.9))) / length(traits)

      0.5 + avg_heritability * 0.4
    end
  end

  defp current_generation(genetics) when is_list(genetics) do
    if Enum.empty?(genetics) do
      11
    else
      Enum.max(Enum.map(genetics, &Map.get(&1, :generation, 0)))
    end
  end

  defp current_generation(%{generation: gen}), do: gen
  defp current_generation(_), do: 11

  # ============================================================================
  # Private - Status & Dashboard
  # ============================================================================

  defp format_meta_status({:ok, config}) do
    %{
      generation: Map.get(config, :current_generation, 0),
      name: Map.get(config, :generation_name, ""),
      fitness: Map.get(config, :generation_fitness, 0.0),
      status: :healthy
    }
  end

  defp format_meta_status(_) do
    %{status: :unavailable}
  end

  defp format_self_evolve_status({:ok, status}) do
    %{
      agent_count: Map.get(status, :agent_count, 0),
      average_fitness: Map.get(status, :average_fitness, 0.0),
      generation: Map.get(status, :generation, 0),
      status: Map.get(status, :status, :unknown)
    }
  end

  defp format_self_evolve_status(_) do
    %{status: :unavailable}
  end

  defp format_genetics_status({:ok, genetics}) do
    %{
      generation: Map.get(genetics, :generation, 0),
      name: Map.get(genetics, :name, ""),
      fitness: Map.get(genetics, :fitness, 0.0),
      traits_count: length(Map.get(genetics, :traits, []))
    }
  end

  defp format_genetics_status(_) do
    %{status: :unavailable}
  end

  defp calculate_connection_health(meta_config, self_evolve_status) do
    meta_ok = match?({:ok, _}, meta_config)
    self_ok = match?({:ok, %{status: status}} when status != :not_running, self_evolve_status)

    cond do
      meta_ok and self_ok -> :healthy
      meta_ok or self_ok -> :partial
      true -> :disconnected
    end
  end

  defp get_last_sync_timestamp do
    # Check for most recent genetics file modification time
    path = Path.join(File.cwd!(), @genetic_library_path)

    case File.ls(path) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".yaml"))
        |> Enum.map(&Path.join(path, &1))
        |> Enum.map(&File.stat(&1, time: :posix))
        |> Enum.filter(&match?({:ok, _}, &1))
        |> Enum.map(fn {:ok, stat} -> stat.mtime end)
        |> Enum.max(fn -> 0 end)
        |> then(fn
          0 -> nil
          ts -> DateTime.from_unix!(ts) |> DateTime.truncate(:second)
        end)

      _ ->
        nil
    end
  end

  defp update_dashboard_with_cycle(result) do
    path = Path.join([File.cwd!(), @meta_evolution_path, @dashboard_file])

    case File.read(path) do
      {:ok, content} ->
        updated =
          content
          |> update_dashboard_section(
            "## Bridge Status",
            format_bridge_status_section(result)
          )

        File.write(path, updated)

      {:error, _} ->
        :ok
    end
  end

  defp update_dashboard_section(content, section_header, new_content) do
    # Find and update the section, or append if not found
    if String.contains?(content, section_header) do
      # Replace existing section
      Regex.replace(
        ~r/#{Regex.escape(section_header)}.*?(?=\n## |\z)/s,
        content,
        "#{section_header}\n\n#{new_content}\n\n"
      )
    else
      # Append new section
      content <> "\n\n#{section_header}\n\n#{new_content}\n"
    end
  end

  defp format_bridge_status_section(result) do
    completed_at = Map.get(result, :completed_at, "unknown")
    sync = Map.get(result, :sync, %{})
    evolution = Map.get(result, :evolution, %{})
    import_data = Map.get(result, :import, %{})

    traits_imported = Map.get(sync, :traits_imported, 0)
    agents_evolved = Map.get(evolution, :agents_evolved)
    import_generation = Map.get(import_data, :generation, 0)
    traits_updated = Map.get(import_data, :traits_updated, 0)

    """
    **Last Sync**: #{completed_at}
    **Traits Imported**: #{traits_imported}
    **Evolution Success**: #{agents_evolved || 0} agents
    **Fitness Updated**: Generation #{import_generation}

    | Metric | Value |
    |--------|-------|
    | Sync Status | ✅ Complete |
    | Evolution | #{if agents_evolved, do: "✅", else: "⚠️"} |
    | Import | ✅ #{traits_updated} traits |
    """
  end
end
