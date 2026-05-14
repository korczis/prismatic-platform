defmodule Mix.Tasks.Aiad.Import do
  @moduledoc """
  Import agents from Claude Code registry back into AIAD format.

  Implements reverse sync (Registry → AIAD) with conflict detection,
  validation, and safe write-back support.

  ## Features

  - **Registry Parsing**: Parse AGENT_REGISTRY.md into AIAD format
  - **Conflict Detection**: Detect conflicts with existing AIAD agents
  - **Safe Write-Back**: Create/update .agent.md files in .aiad/agents/
  - **Validation**: Validate agent specs before writing
  - **Backup Support**: Automatic backup of modified agents
  - **Dry-Run Mode**: Preview changes before writing

  ## Usage

      # Import all agents from registry
      mix aiad.import

      # Import with dry-run preview
      mix aiad.import --dry-run

      # Import from specific file
      mix aiad.import --from .claude/AGENT_REGISTRY.md

      # Import with conflict resolution
      mix aiad.import --strategy registry-wins
      mix aiad.import --strategy aiad-wins
      mix aiad.import --strategy manual

      # Import specific agents
      mix aiad.import --only estimator,planner

      # Import with validation
      mix aiad.import --validate

  ## Options

  - `--from` - Source registry file [default: .claude/AGENT_REGISTRY.md]
  - `--to` - Target AIAD directory [default: .aiad/agents/]
  - `--strategy` - Conflict resolution (registry-wins, aiad-wins, manual) [default: manual]
  - `--dry-run` - Preview changes without writing
  - `--validate` - Validate agents before writing
  - `--backup` - Create backup before writing [default: true]
  - `--only` - Comma-separated list of agent IDs to import
  - `--skip` - Comma-separated list of agent IDs to skip
  - `--stats` - Show detailed statistics
  - `--json` - Output JSON format

  ## Examples

      # Standard import workflow
      mix aiad.import --validate --stats

      # Preview changes
      mix aiad.import --dry-run --stats

      # Import with registry-wins strategy
      mix aiad.import --strategy registry-wins

      # Import specific agents
      mix aiad.import --only estimator.v1,planner.v1

  ## Safety

  This task modifies .aiad/agents/ files. Always:
  - Review changes with --dry-run first
  - Commit existing work before importing
  - Use --backup to preserve original files
  - Run --validate to ensure correctness

  ## Exit Codes

  - 0: Success
  - 1: Import failed
  - 2: Validation failed
  - 3: Conflict resolution required
  """

  use Mix.Task

  require Logger

  @shortdoc "Import agents from Claude Code registry to AIAD format"

  @requirements ["app.config"]

  # Detect AIAD lib path (from umbrella root)
  @aiad_lib_path Path.expand("../../../../../../.aiad/lib", __DIR__)

  # NOTE (2026-05-12): The legacy `if File.dir?(@aiad_lib_path) do
  # Code.prepend_path(...); Code.require_file(...) end` block executed at
  # MODULE-LOAD time (i.e., on every `mix compile` that loads this Mix task,
  # which is most of them). That redefined `AIAD.Parser`/`AIAD.Extractor`/
  # `AIAD.Builder` already shipped under `apps/prismatic/lib/aiad/`, producing
  # `redefining module …` warnings on every umbrella compile and pushing
  # warmup over budget. Defer to function-call time via
  # `ensure_aiad_modules_loaded/0` so the load only happens when the task is
  # actually invoked.

  alias AIAD.Bridge.Parser

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    ensure_aiad_modules_loaded()

    {opts, _args, _invalid} =
      OptionParser.parse(args,
        strict: [
          from: :string,
          to: :string,
          strategy: :string,
          dry_run: :boolean,
          validate: :boolean,
          backup: :boolean,
          only: :string,
          skip: :string,
          stats: :boolean,
          json: :boolean
        ],
        aliases: [
          f: :from,
          t: :to,
          s: :strategy,
          d: :dry_run,
          v: :validate
        ]
      )

    start_time = System.monotonic_time(:millisecond)

    result = perform_import(opts)

    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, output} ->
        if Keyword.get(opts, :json, false) do
          output_json(output, duration)
        else
          output_text(output, duration, opts)
        end

        exit({:shutdown, 0})

      {:error, reason} ->
        Mix.shell().error("\n❌ Import failed: #{reason}")
        exit({:shutdown, 1})
    end
  end

  # Perform import from registry to AIAD
  defp perform_import(opts) do
    config = parse_import_config(opts)
    print_import_banner(config)

    with {:ok, registry_agents} <- parse_registry_file(config.from),
         {:ok, filtered_agents} <- filter_and_validate_agents(registry_agents, config),
         {:ok, existing_agents} <- load_existing_agents_map(config.to),
         :ok <- check_conflicts(filtered_agents, existing_agents, config.strategy),
         {:ok, write_results} <- write_all_agents(filtered_agents, existing_agents, config) do
      build_import_result(write_results, filtered_agents, config)
    end
  end

  defp parse_import_config(opts) do
    %{
      from: Keyword.get(opts, :from, ".claude/AGENT_REGISTRY.md"),
      to: Keyword.get(opts, :to, ".aiad/agents/"),
      strategy: normalize_strategy(Keyword.get(opts, :strategy, "manual")),
      dry_run: Keyword.get(opts, :dry_run, false),
      validate_first: Keyword.get(opts, :validate, true),
      backup: Keyword.get(opts, :backup, true),
      only_agents: parse_agent_list(Keyword.get(opts, :only)),
      skip_agents: parse_agent_list(Keyword.get(opts, :skip))
    }
  end

  defp print_import_banner(config) do
    Mix.shell().info("\n=== AIAD Import (Registry → AIAD) ===")
    Mix.shell().info("From: #{config.from}")
    Mix.shell().info("To: #{config.to}")
    Mix.shell().info("Strategy: #{config.strategy}")
    Mix.shell().info("Mode: #{if config.dry_run, do: "DRY RUN", else: "LIVE"}")
    Mix.shell().info("")
  end

  defp parse_registry_file(from) do
    Mix.shell().info("Parsing registry...")

    case Parser.parse_agent_registry(from) do
      {:ok, registry_agents} ->
        Mix.shell().info("✓ Parsed #{length(registry_agents)} agents from registry")
        {:ok, registry_agents}

      {:error, reason} ->
        {:error, "Failed to parse registry: #{inspect(reason)}"}
    end
  end

  defp filter_and_validate_agents(registry_agents, config) do
    # Filter agents
    filtered_agents = filter_agents(registry_agents, config.only_agents, config.skip_agents)
    Mix.shell().info("✓ Processing #{length(filtered_agents)} agents")

    # Validate if requested
    if config.validate_first do
      validate_filtered_agents(filtered_agents)
    else
      {:ok, filtered_agents}
    end
  end

  defp validate_filtered_agents(filtered_agents) do
    Mix.shell().info("\nValidating agents...")
    validation_errors = validate_agents(filtered_agents)

    if validation_errors != [] do
      print_validation_errors(validation_errors)
      exit({:shutdown, 2})
    end

    Mix.shell().info("✓ All agents valid")
    {:ok, filtered_agents}
  end

  defp print_validation_errors(validation_errors) do
    Mix.shell().error("⚠️  Validation failed for #{length(validation_errors)} agents")

    Enum.each(validation_errors, fn {id, errors} ->
      Mix.shell().info("  #{id}:")

      Enum.each(errors, fn error ->
        Mix.shell().info("    - #{error}")
      end)
    end)
  end

  defp load_existing_agents_map(to) do
    existing_agents = load_existing_agents(to)
    Mix.shell().info("✓ Found #{map_size(existing_agents)} existing AIAD agents")
    {:ok, existing_agents}
  end

  defp check_conflicts(filtered_agents, existing_agents, strategy) do
    conflicts = detect_conflicts(filtered_agents, existing_agents, strategy)

    if conflicts != [] and strategy == :manual do
      print_conflicts_and_exit(conflicts)
    end

    :ok
  end

  defp print_conflicts_and_exit(conflicts) do
    Mix.shell().info("")
    Mix.shell().error("⚠️  Conflicts detected (#{length(conflicts)} agents)")
    Mix.shell().info("\nUse --strategy registry-wins or --strategy aiad-wins to auto-resolve")
    Mix.shell().info("Or manually resolve conflicts in .aiad/agents/")
    Mix.shell().info("")

    Enum.each(conflicts, fn conflict ->
      Mix.shell().info("  - #{conflict.agent_id}")
    end)

    exit({:shutdown, 3})
  end

  defp write_all_agents(filtered_agents, existing_agents, config) do
    Mix.shell().info("\nWriting agents to #{config.to}...")

    write_results =
      filtered_agents
      |> Enum.map(fn agent ->
        write_agent_file(
          agent,
          config.to,
          config.strategy,
          existing_agents,
          config.dry_run,
          config.backup
        )
      end)

    {:ok, write_results}
  end

  defp build_import_result(write_results, filtered_agents, config) do
    results = analyze_write_results(write_results)
    conflicts_count = length(detect_conflicts(filtered_agents, %{}, config.strategy))

    {:ok,
     %{
       registry_file: config.from,
       aiad_directory: config.to,
       strategy: config.strategy,
       dry_run: config.dry_run,
       agents_processed: length(filtered_agents),
       agents_written: results.written,
       agents_skipped: results.skipped,
       agents_failed: results.failed,
       conflicts_detected: conflicts_count,
       conflicts_resolved: if(conflicts_count != 0, do: conflicts_count, else: 0)
     }}
  end

  # Load existing AIAD agents
  defp load_existing_agents(aiad_dir) do
    if File.dir?(aiad_dir) do
      Path.join(aiad_dir, "*.agent.md")
      |> Path.wildcard()
      |> Enum.map(&load_agent_file/1)
      |> Enum.reject(&is_nil/1)
      |> Enum.into(%{}, fn agent -> {Map.get(agent, "id"), agent} end)
    else
      %{}
    end
  end

  # Load single agent file
  defp load_agent_file(file_path) do
    # Use AIAD.Parser + AIAD.Extractor to extract agent spec from .agent.md files
    case AIAD.Parser.parse_file(file_path) do
      {:ok, parsed} ->
        case AIAD.Extractor.extract_specs(parsed) do
          {:ok, %{"agents" => [agent_spec | _]}} ->
            # Successfully extracted agent spec
            agent_spec

          {:ok, %{"agents" => []}} ->
            # No agent spec found in file
            Logger.debug("[AIAD.Import] No agent spec found in #{file_path}")
            nil

          {:error, reason} ->
            Logger.warning(
              "[AIAD.Import] Failed to extract agent spec from #{file_path}: #{inspect(reason)}"
            )

            nil
        end

      {:error, reason} ->
        Logger.warning("[AIAD.Import] Failed to read/parse file #{file_path}: #{inspect(reason)}")
        nil
    end
  end

  # Detect conflicts between registry and AIAD agents
  defp detect_conflicts(registry_agents, existing_agents, strategy) do
    if strategy == :manual do
      registry_agents
      |> Enum.map(fn agent ->
        id = Map.get(agent, "id")

        case Map.get(existing_agents, id) do
          nil ->
            nil

          existing_agent ->
            if has_conflicts?(agent, existing_agent) do
              %{agent_id: id, registry: agent, aiad: existing_agent}
            else
              nil
            end
        end
      end)
      |> Enum.reject(&is_nil/1)
    else
      # Auto-resolve based on strategy
      []
    end
  end

  # Check if two agents have conflicts
  defp has_conflicts?(agent1, agent2) do
    Map.get(agent1, "version") != Map.get(agent2, "version") or
      Map.get(agent1, "roles") != Map.get(agent2, "roles") or
      Map.get(agent1, "capabilities") != Map.get(agent2, "capabilities")
  end

  # Validate agents
  defp validate_agents(agents) do
    agents
    |> Enum.map(fn agent ->
      errors = validate_agent(agent)

      if errors != [] do
        {Map.get(agent, "id"), errors}
      else
        nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  # Validate single agent
  defp validate_agent(agent) do
    errors = []
    agent_id = Map.get(agent, "id")
    agent_version = Map.get(agent, "version")
    agent_roles = Map.get(agent, "roles")

    errors =
      if is_nil(agent_id) or agent_id == "" do
        ["Missing agent ID" | errors]
      else
        errors
      end

    errors =
      if is_nil(agent_version) or agent_version == "" do
        ["Missing version" | errors]
      else
        errors
      end

    errors =
      if is_nil(agent_roles) or agent_roles == [] do
        ["Missing roles" | errors]
      else
        errors
      end

    Enum.reverse(errors)
  end

  # Write agent to AIAD file
  defp write_agent_file(agent, aiad_dir, strategy, existing_agents, dry_run, backup) do
    id = Map.get(agent, "id", "unknown")
    filename = "#{String.replace(id, ".", "-")}.agent.md"
    filepath = Path.join(aiad_dir, filename)

    existing_agent = Map.get(existing_agents, id)

    # Determine if we should write based on strategy
    should_write =
      case {existing_agent, strategy} do
        {nil, _} -> true
        {_existing, :registry_wins} -> true
        {_existing, :aiad_wins} -> false
        {_existing, :manual} -> false
      end

    if should_write do
      # Create backup if file exists
      if backup and File.exists?(filepath) and not dry_run do
        backup_path = "#{filepath}.backup-#{timestamp()}"
        File.copy!(filepath, backup_path)
      end

      # Generate AIAD format content
      content = agent_to_aiad_markdown(agent)

      if dry_run do
        {:ok, %{agent_id: id, action: :would_write, path: filepath}}
      else
        # Ensure directory exists
        File.mkdir_p!(aiad_dir)

        case File.write(filepath, content) do
          :ok ->
            {:ok, %{agent_id: id, action: :written, path: filepath}}

          {:error, reason} ->
            {:error, %{agent_id: id, action: :failed, reason: reason}}
        end
      end
    else
      {:ok, %{agent_id: id, action: :skipped, reason: "strategy: #{strategy}"}}
    end
  end

  # Convert agent to AIAD markdown format
  defp agent_to_aiad_markdown(agent) do
    id = Map.get(agent, "id", "unknown")
    name = Map.get(agent, "name") || format_name_from_id(id)
    version = Map.get(agent, "version", "1.0.0")
    roles = Map.get(agent, "roles", [])
    capabilities = Map.get(agent, "capabilities", [])
    description = Map.get(agent, "description", "")
    metadata = Map.get(agent, "metadata", %{})

    """
    # #{name}

    #{description}

    ```agent-spec yaml
    id: "#{id}"
    version: "#{version}"
    roles: #{format_yaml_list(roles)}
    capabilities: #{format_yaml_list(capabilities)}
    #{format_metadata(metadata)}
    ```

    ## Usage

    ```bash
    /#{String.replace(id, ".v1", "")}
    ```

    ## Description

    #{description}

    ## Roles

    #{format_roles(roles)}

    ## Capabilities

    #{format_capabilities(capabilities)}

    ---

    *Generated by AIAD Import*
    *Source: Claude Code AGENT_REGISTRY.md*
    """
  end

  # Format YAML list
  defp format_yaml_list([]), do: "[]"

  defp format_yaml_list(items) do
    formatted =
      items
      |> Enum.map(fn item -> "  - \"#{item}\"" end)
      |> Enum.join("\n")

    "\n#{formatted}"
  end

  # Format metadata
  defp format_metadata(metadata) when metadata == %{}, do: ""

  defp format_metadata(metadata) do
    metadata
    |> Enum.map(fn {key, value} ->
      "#{key}: \"#{value}\""
    end)
    |> Enum.join("\n")
  end

  # Format roles section
  defp format_roles([]), do: "No roles defined."

  defp format_roles(roles) do
    roles
    |> Enum.map(fn role -> "- **#{String.capitalize(role)}**" end)
    |> Enum.join("\n")
  end

  # Format capabilities section
  defp format_capabilities([]), do: "No capabilities defined."

  defp format_capabilities(capabilities) do
    capabilities
    |> Enum.map(fn cap -> "- #{format_capability_name(cap)}" end)
    |> Enum.join("\n")
  end

  # Format capability name
  defp format_capability_name(cap) do
    cap
    |> String.split("-")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  # Format name from ID
  defp format_name_from_id(id) do
    id
    |> String.split(".")
    |> hd()
    |> String.split("-")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  # Analyze write results
  defp analyze_write_results(results) do
    written = Enum.count(results, fn r -> match?({:ok, %{action: :written}}, r) end)
    skipped = Enum.count(results, fn r -> match?({:ok, %{action: :skipped}}, r) end)
    failed = Enum.count(results, fn r -> match?({:error, _}, r) end)

    %{written: written, skipped: skipped, failed: failed}
  end

  # Parse comma-separated agent list
  defp parse_agent_list(nil), do: nil

  defp parse_agent_list(str) do
    str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  # Filter agents based on only/skip lists
  defp filter_agents(agents, nil, nil), do: agents

  defp filter_agents(agents, only_list, skip_list) do
    agents
    |> Enum.filter(fn agent ->
      id = agent["id"]

      include_by_only = is_nil(only_list) or id in only_list
      exclude_by_skip = not is_nil(skip_list) and id in skip_list

      include_by_only and not exclude_by_skip
    end)
  end

  # Output as JSON
  defp output_json(result, duration) do
    output =
      result
      |> Map.put(:duration_ms, duration)
      |> Map.put(
        :timestamp,
        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      )

    IO.puts(Jason.encode!(output))
  end

  # Output as text
  defp output_text(result, duration, opts) do
    show_stats = Keyword.get(opts, :stats, false)

    Mix.shell().info("\n=== Import Results ===")

    if result.dry_run do
      Mix.shell().info("Mode: DRY RUN (no changes written)")
    end

    Mix.shell().info("\nAgents:")
    Mix.shell().info("  Processed: #{result.agents_processed}")
    Mix.shell().info("  Written: #{result.agents_written}")
    Mix.shell().info("  Skipped: #{result.agents_skipped}")
    Mix.shell().info("  Failed: #{result.agents_failed}")

    if result.conflicts_detected > 0 do
      Mix.shell().info("\nConflicts:")
      Mix.shell().info("  Detected: #{result.conflicts_detected}")
      Mix.shell().info("  Resolved: #{result.conflicts_resolved}")
    end

    if show_stats do
      Mix.shell().info("\nImport Details:")
      Mix.shell().info("  Registry: #{result.registry_file}")
      Mix.shell().info("  AIAD Directory: #{result.aiad_directory}")
      Mix.shell().info("  Strategy: #{result.strategy}")
    end

    Mix.shell().info("\nDuration: #{duration}ms")
    Mix.shell().info("\n✅ Import completed successfully")
  end

  # Normalize strategy string to atom
  defp normalize_strategy("aiad-wins"), do: :aiad_wins
  defp normalize_strategy("aiad_wins"), do: :aiad_wins
  defp normalize_strategy("registry-wins"), do: :registry_wins
  defp normalize_strategy("registry_wins"), do: :registry_wins
  defp normalize_strategy("manual"), do: :manual
  defp normalize_strategy(_), do: :manual

  # Generate timestamp
  defp timestamp do
    DateTime.utc_now()
    |> DateTime.truncate(:second)
    |> DateTime.to_iso8601()
    |> String.replace(":", "-")
  end

  # Lazy-load `.aiad/lib/*.ex` only when this task actually runs. Idempotent:
  # `Code.ensure_loaded?/1` short-circuits the second invocation.
  defp ensure_aiad_modules_loaded do
    if File.dir?(@aiad_lib_path) and not Code.ensure_loaded?(AIAD.Bridge.Parser) do
      Code.prepend_path(@aiad_lib_path)

      for file <- ~w(json.ex parser.ex extractor.ex builder.ex) do
        path = Path.join(@aiad_lib_path, file)
        if File.exists?(path), do: Code.require_file(path)
      end
    end
  end
end
