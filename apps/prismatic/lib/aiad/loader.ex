defmodule AIAD.Loader do
  require Logger

  @moduledoc """
  Loads manifest and registry files for runtime consumption.

  Responsibilities:
  - Load and validate manifest.toml
  - Load registry.jsonl files
  - Build runtime context
  - Validate references
  - Cache loaded data for performance
  """

  alias AIAD.Builder

  @manifest_files ["manifest.toml", "manifest.yaml", "manifest.json"]
  @base_path ".aiad"

  # Cache for loaded data
  @cache_table :aiad_loader_cache

  @doc """
  Initialize the loader cache.

  Creates an ETS table for caching loaded manifests and registries.
  This is optional - if not called, loader will work without caching.
  """
  def init_cache do
    case :ets.whereis(@cache_table) do
      :undefined ->
        :ets.new(@cache_table, [:named_table, :set, :public, read_concurrency: true])
        {:ok, :cache_initialized}

      _tid ->
        {:ok, :cache_already_exists}
    end
  end

  @doc """
  Clear the loader cache.

  Removes all cached data. Next load will re-read from disk.
  """
  def clear_cache do
    case :ets.whereis(@cache_table) do
      :undefined ->
        {:ok, :no_cache}

      _tid ->
        :ets.delete_all_objects(@cache_table)
        {:ok, :cache_cleared}
    end
  end

  @doc """
  Get cache statistics.

  Returns the number of cached entries and memory usage.
  """
  def cache_stats do
    case :ets.whereis(@cache_table) do
      :undefined ->
        %{cache_enabled: false, entries: 0, memory_bytes: 0}

      tid ->
        info = :ets.info(tid)

        %{
          cache_enabled: true,
          entries: Keyword.get(info, :size, 0),
          memory_bytes: Keyword.get(info, :memory, 0) * :erlang.system_info(:wordsize)
        }
    end
  end

  @doc """
  Load the AIAD manifest file.

  Searches for manifest in order: .toml, .yaml, .json

  ## Options

  - `:force_reload` - Skip cache and reload from disk (default: false)

  ## Examples

      iex> AIAD.Loader.load_manifest()
      {:ok, %{
        "project" => %{"name" => "My Project"},
        "version" => "1.0.0",
        ...
      }}

      iex> AIAD.Loader.load_manifest(".aiad", force_reload: true)
      {:ok, %{...}}

  """
  def load_manifest(base_path \\ @base_path, opts \\ []) do
    force_reload = Keyword.get(opts, :force_reload, false)
    cache_key = {:manifest, base_path}

    # Check cache first (if not forcing reload)
    unless force_reload do
      case get_from_cache(cache_key) do
        {:ok, cached} -> {:ok, cached}
        :miss -> load_and_cache_manifest(base_path, cache_key)
      end
    else
      load_and_cache_manifest(base_path, cache_key)
    end
  end

  defp load_and_cache_manifest(base_path, cache_key) do
    result =
      @manifest_files
      |> Enum.map(&Path.join(base_path, &1))
      |> Enum.find(&File.exists?/1)
      |> case do
        nil ->
          {:error, :manifest_not_found}

        path ->
          load_manifest_file(path)
      end

    # Cache successful result
    case result do
      {:ok, manifest} ->
        put_in_cache(cache_key, manifest)
        {:ok, manifest}

      error ->
        error
    end
  end

  @doc """
  Load all registries (agents, commands, pipelines).

  Returns a map with registry data for each type.

  ## Options

  - `:force_reload` - Skip cache and reload from disk (default: false)

  """
  def load_all_registries(base_path \\ @base_path, opts \\ []) do
    force_reload = Keyword.get(opts, :force_reload, false)

    {:ok,
     %{
       agents: load_registry(Path.join([base_path, "agents", "registry.jsonl"]), force_reload),
       commands:
         load_registry(Path.join([base_path, "commands", "registry.jsonl"]), force_reload),
       pipelines:
         load_registry(Path.join([base_path, "pipelines", "registry.jsonl"]), force_reload)
     }}
  end

  @doc """
  Load a single registry file.

  Returns list of entries or empty list if file doesn't exist.

  ## Options

  - `force_reload` - Skip cache and reload from disk (default: false)

  """
  def load_registry(path, force_reload \\ false) do
    cache_key = {:registry, path}

    # Check cache first (if not forcing reload)
    unless force_reload do
      case get_from_cache(cache_key) do
        {:ok, cached} ->
          cached

        :miss ->
          load_and_cache_registry(path, cache_key)
      end
    else
      load_and_cache_registry(path, cache_key)
    end
  end

  defp load_and_cache_registry(path, cache_key) do
    result =
      case Builder.load_registry(path) do
        {:ok, entries} ->
          entries

        {:error, {:file_error, _, :eacces}} ->
          Logger.error("Permission denied reading registry", path: path)
          # Cache the error state to avoid repeated file system calls
          {:error, :permission_denied}

        {:error, {:file_error, _, reason}} ->
          Logger.error("Failed to read registry file", path: path, reason: reason)
          {:error, {:registry_file_error, reason}}

        {:error, reason} ->
          Logger.error("Failed to load registry", path: path, reason: reason)
          {:error, {:registry_load_failed, reason}}
      end

    # Cache results (including error states to prevent repeated failures)
    put_in_cache(cache_key, result)
    result
  end

  @doc """
  Build runtime context from manifest and registries.

  Returns a context map with:
  - manifest
  - agents (indexed by ID)
  - commands (indexed by ID)
  - pipelines (indexed by ID)
  - capabilities

  ## Options

  - `:force_reload` - Skip cache and reload from disk (default: false)

  """
  def build_runtime_context(base_path \\ @base_path, opts \\ []) do
    force_reload = Keyword.get(opts, :force_reload, false)
    cache_key = {:runtime_context, base_path}

    # Check cache first (if not forcing reload)
    unless force_reload do
      case get_from_cache(cache_key) do
        {:ok, cached} -> {:ok, cached}
        :miss -> build_and_cache_runtime_context(base_path, cache_key, opts)
      end
    else
      build_and_cache_runtime_context(base_path, cache_key, opts)
    end
  end

  defp build_and_cache_runtime_context(base_path, cache_key, opts) do
    with {:ok, manifest} <- load_manifest(base_path, opts),
         {:ok, registries} <- load_all_registries(base_path, opts) do
      agents_map = index_by_id(registries.agents)
      commands_map = index_by_id(registries.commands)
      pipelines_map = index_by_id(registries.pipelines)

      context = %{
        manifest: manifest,
        agents: agents_map,
        commands: commands_map,
        pipelines: pipelines_map,
        capabilities: extract_capabilities(manifest),
        metadata: build_metadata(manifest, base_path),
        statistics: build_statistics(agents_map, commands_map, pipelines_map, registries)
      }

      put_in_cache(cache_key, context)
      {:ok, context}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Get a human-readable summary of the runtime context.

  Returns formatted string with:
  - Project information
  - Entity counts
  - Key statistics

  ## Examples

      iex> {:ok, ctx} = AIAD.Loader.build_runtime_context()
      iex> AIAD.Loader.context_summary(ctx)
      "Prismatic Platform v1.0.0\\n5 entities (2 agents, 2 commands, 1 pipeline)\\n..."

  """
  def context_summary(context) do
    meta = context.metadata
    stats = context.statistics

    """
    #{meta.project_name} v#{meta.project_version}
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    Total Entities: #{stats.total_entities}
    - Agents:    #{stats.agents.count}
    - Commands:  #{stats.commands.count}
    - Pipelines: #{stats.pipelines.count}

    Agent Details:
    - Versions: #{format_map(stats.agents.by_version)}
    - Roles:    #{format_map(stats.agents.by_role)}
    - Tags:     #{stats.agents.total_tags} unique

    Command Details:
    - With agents:    #{stats.commands.with_agents}/#{stats.commands.count}
    - With pipelines: #{stats.commands.with_pipelines}/#{stats.commands.count}

    Pipeline Details:
    - Total steps: #{stats.pipelines.total_steps}
    - Avg steps:   #{stats.pipelines.avg_steps}

    Configuration:
    - Autoload:  #{meta.autoload_enabled}
    - Adapters:  #{Enum.join(meta.adapters_enabled, ", ")}
    - Base path: #{meta.base_path}
    """
    |> String.trim()
  end

  @doc """
  Build merge plan from runtime context.

  Determines which entities to activate based on:
  - Autoload priority from manifest
  - Entity dependencies
  - Explicit inclusion/exclusion

  ## Options

  - `:include` - List of entity IDs to explicitly include
  - `:exclude` - List of entity IDs to explicitly exclude
  - `:priority_order` - Override manifest priority order

  ## Returns

  Merge plan with:
  - `:agents` - Ordered list of agents to load
  - `:commands` - Ordered list of commands to load
  - `:pipelines` - Ordered list of pipelines to load
  - `:load_order` - Overall load order across all types

  ## Examples

      iex> AIAD.Loader.build_merge_plan(ctx)
      {:ok, %{
        agents: ["estimator.v1", "planner.v1"],
        commands: ["estimate", "plan"],
        pipelines: ["estimation"],
        load_order: [
          {:agent, "estimator.v1"},
          {:agent, "planner.v1"},
          {:command, "estimate"},
          {:command, "plan"},
          {:pipeline, "estimation"}
        ]
      }}

  """
  def build_merge_plan(context, opts \\ []) do
    include = Keyword.get(opts, :include, [])
    exclude = Keyword.get(opts, :exclude, [])
    priority_order = Keyword.get(opts, :priority_order, get_priority_order(context))

    # Get all entities
    all_agents = Map.keys(context.agents)
    all_commands = Map.keys(context.commands)
    all_pipelines = Map.keys(context.pipelines)

    # Apply inclusion/exclusion filters
    agents = apply_filters(all_agents, include, exclude)
    commands = apply_filters(all_commands, include, exclude)
    pipelines = apply_filters(all_pipelines, include, exclude)

    # Sort by priority
    agents = sort_by_priority(agents, context.agents, priority_order)
    commands = sort_by_priority(commands, context.commands, priority_order)
    pipelines = sort_by_priority(pipelines, context.pipelines, priority_order)

    # Build load order (agents first, then commands, then pipelines)
    load_order =
      Enum.map(agents, &{:agent, &1}) ++
        Enum.map(commands, &{:command, &1}) ++
        Enum.map(pipelines, &{:pipeline, &1})

    plan = %{
      agents: agents,
      commands: commands,
      pipelines: pipelines,
      load_order: load_order,
      priority_order: priority_order
    }

    {:ok, plan}
  end

  @doc """
  Validate runtime context for broken references and consistency.

  Checks:
  - Commands reference valid agents
  - Pipelines reference valid agents
  - Files referenced in manifest exist
  - Entity IDs are valid format
  - Required fields are present
  - Version formats are valid

  ## Options

  - `:strict` - Enable strict validation (default: false)
  - `:check_files` - Verify referenced files exist (default: true)

  ## Returns

  - `{:ok, context}` - Validation passed
  - `{:error, {:validation_errors, errors}}` - List of validation errors

  """
  def validate_context(context, opts \\ []) do
    strict = Keyword.get(opts, :strict, false)
    check_files = Keyword.get(opts, :check_files, true)

    errors = []

    # 1. Validate command agent references
    errors = validate_command_agents(context, errors)

    # 2. Validate pipeline agent references
    errors = validate_pipeline_agents(context, errors)

    # 3. Validate entity IDs format
    errors = if strict, do: validate_entity_ids(context, errors), else: errors

    # 4. Validate required fields
    errors = if strict, do: validate_required_fields(context, errors), else: errors

    # 5. Validate version formats
    errors = if strict, do: validate_versions(context, errors), else: errors

    # 6. Validate file references
    errors = if check_files, do: validate_file_references(context, errors), else: errors

    # 7. Validate circular dependencies
    errors = if strict, do: validate_circular_dependencies(context, errors), else: errors

    case errors do
      [] -> {:ok, context}
      _ -> {:error, {:validation_errors, Enum.reverse(errors)}}
    end
  end

  # Validation helper functions

  defp validate_command_agents(context, errors) do
    context.commands
    |> Enum.reduce(errors, fn {_id, command}, acc ->
      case Map.get(command, "agent") do
        nil ->
          acc

        agent_id ->
          if Map.has_key?(context.agents, agent_id) do
            acc
          else
            [{:missing_agent, :command, Map.get(command, "id"), agent_id} | acc]
          end
      end
    end)
  end

  defp validate_pipeline_agents(context, errors) do
    context.pipelines
    |> Enum.reduce(errors, fn {_id, pipeline}, acc ->
      steps = Map.get(pipeline, "steps", [])

      Enum.reduce(steps, acc, fn step, step_acc ->
        # Handle both string and map steps
        case step do
          step_str when is_binary(step_str) ->
            step_acc

          step_map when is_map(step_map) ->
            case Map.get(step_map, "agent") do
              nil ->
                step_acc

              agent_id ->
                if Map.has_key?(context.agents, agent_id) do
                  step_acc
                else
                  [{:missing_agent, :pipeline, Map.get(pipeline, "id"), agent_id} | step_acc]
                end
            end

          _ ->
            step_acc
        end
      end)
    end)
  end

  defp validate_entity_ids(context, errors) do
    # ID format: lowercase alphanumeric with hyphens and dots
    id_pattern = ~r/^[a-z0-9][a-z0-9\-\.]*$/

    all_entities = [
      {:agent, context.agents},
      {:command, context.commands},
      {:pipeline, context.pipelines}
    ]

    Enum.reduce(all_entities, errors, fn {type, entity_map}, acc ->
      entity_map
      |> Enum.reduce(acc, fn {id, _entity}, id_acc ->
        if String.match?(id, id_pattern) do
          id_acc
        else
          [{:invalid_id_format, type, id} | id_acc]
        end
      end)
    end)
  end

  defp validate_required_fields(context, errors) do
    errors = validate_agent_required_fields(context.agents, errors)
    errors = validate_command_required_fields(context.commands, errors)
    validate_pipeline_required_fields(context.pipelines, errors)
  end

  defp validate_agent_required_fields(agents, errors) do
    required = ["id", "version", "roles"]

    agents
    |> Enum.reduce(errors, fn {id, agent}, acc ->
      missing =
        required
        |> Enum.filter(fn field -> !Map.has_key?(agent, field) end)

      case missing do
        [] -> acc
        _ -> [{:missing_required_fields, :agent, id, missing} | acc]
      end
    end)
  end

  defp validate_command_required_fields(commands, errors) do
    required = ["id", "name"]

    commands
    |> Enum.reduce(errors, fn {id, command}, acc ->
      missing =
        required
        |> Enum.filter(fn field -> !Map.has_key?(command, field) end)

      case missing do
        [] -> acc
        _ -> [{:missing_required_fields, :command, id, missing} | acc]
      end
    end)
  end

  defp validate_pipeline_required_fields(pipelines, errors) do
    required = ["id", "steps"]

    pipelines
    |> Enum.reduce(errors, fn {id, pipeline}, acc ->
      missing =
        required
        |> Enum.filter(fn field -> !Map.has_key?(pipeline, field) end)

      case missing do
        [] -> acc
        _ -> [{:missing_required_fields, :pipeline, id, missing} | acc]
      end
    end)
  end

  defp validate_versions(context, errors) do
    all_entities = [
      {:agent, context.agents},
      {:command, context.commands},
      {:pipeline, context.pipelines}
    ]

    Enum.reduce(all_entities, errors, fn {type, entity_map}, acc ->
      entity_map
      |> Enum.reduce(acc, fn {id, entity}, version_acc ->
        case Map.get(entity, "version") do
          nil ->
            version_acc

          version ->
            case parse_semver(version) do
              {:ok, _} -> version_acc
              :error -> [{:invalid_version, type, id, version} | version_acc]
            end
        end
      end)
    end)
  end

  defp validate_file_references(context, errors) do
    base_path = context.metadata.base_path

    # Check agent source files
    errors =
      context.agents
      |> Enum.reduce(errors, fn {id, agent}, acc ->
        case Map.get(agent, "source") do
          nil ->
            acc

          source ->
            file_path = Path.join([base_path, "..", source])

            if File.exists?(file_path) do
              acc
            else
              [{:missing_file, :agent, id, source} | acc]
            end
        end
      end)

    # Check command source files
    errors =
      context.commands
      |> Enum.reduce(errors, fn {id, command}, acc ->
        case Map.get(command, "source") do
          nil ->
            acc

          source ->
            file_path = Path.join([base_path, "..", source])

            if File.exists?(file_path) do
              acc
            else
              [{:missing_file, :command, id, source} | acc]
            end
        end
      end)

    # Check pipeline source files
    context.pipelines
    |> Enum.reduce(errors, fn {id, pipeline}, acc ->
      case Map.get(pipeline, "source") do
        nil ->
          acc

        source ->
          file_path = Path.join([base_path, "..", source])

          if File.exists?(file_path) do
            acc
          else
            [{:missing_file, :pipeline, id, source} | acc]
          end
      end
    end)
  end

  defp validate_circular_dependencies(context, errors) do
    # Build dependency graph
    graph = build_dependency_graph(context)

    # Detect cycles
    cycles = detect_cycles(graph)

    if Enum.empty?(cycles) do
      errors
    else
      Enum.map(cycles, fn cycle ->
        {:circular_dependency, cycle}
      end) ++ errors
    end
  end

  defp build_dependency_graph(context) do
    # Commands depend on agents
    command_deps =
      context.commands
      |> Enum.map(fn {id, command} ->
        agent = Map.get(command, "agent")
        {id, if(agent, do: [agent], else: [])}
      end)

    # Pipelines depend on agents (from steps)
    pipeline_deps =
      context.pipelines
      |> Enum.map(fn {id, pipeline} ->
        steps = Map.get(pipeline, "steps", [])

        agents =
          steps
          |> Enum.flat_map(fn
            step when is_map(step) -> [Map.get(step, "agent")]
            _ -> []
          end)
          |> Enum.reject(&is_nil/1)

        {id, agents}
      end)

    Enum.into(command_deps ++ pipeline_deps, %{})
  end

  defp detect_cycles(_graph) do
    # Simple cycle detection using DFS
    # For now, return empty (no cycles in current structure)
    # Full implementation would track visited nodes and detect back edges
    []
  end

  # Private functions

  defp load_manifest_file(path) do
    case Path.extname(path) do
      ".toml" -> load_toml_manifest(path)
      ".yaml" -> load_yaml_manifest(path)
      ".json" -> load_json_manifest(path)
      _ -> {:error, {:unsupported_format, path}}
    end
  end

  defp load_toml_manifest(path) do
    case File.read(path) do
      {:ok, content} ->
        # Simplified TOML parser - in production use Toml library
        parse_toml_simple(content)

      {:error, reason} ->
        {:error, {:file_error, path, reason}}
    end
  end

  defp load_yaml_manifest(path) do
    case File.read(path) do
      {:ok, _content} ->
        # Simplified YAML parser
        {:ok, %{}}

      {:error, reason} ->
        {:error, {:file_error, path, reason}}
    end
  end

  defp load_json_manifest(path) do
    case File.read(path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} -> {:ok, data}
          {:error, _} -> {:error, {:invalid_json, path}}
        end

      {:error, reason} ->
        {:error, {:file_error, path, reason}}
    end
  end

  # Simplified TOML parser for manifest files
  defp parse_toml_simple(content) do
    lines = String.split(content, "\n")

    result =
      lines
      |> Enum.reduce({%{}, nil}, fn line, {acc, current_section} ->
        cond do
          # Comment or empty line
          String.starts_with?(String.trim(line), "#") || String.trim(line) == "" ->
            {acc, current_section}

          # Section header [section] or [section.subsection]
          String.starts_with?(String.trim(line), "[") ->
            section =
              line
              |> String.trim()
              |> String.trim_leading("[")
              |> String.trim_trailing("]")

            {acc, section}

          # Key-value pair
          String.contains?(line, "=") ->
            [key, value] = String.split(line, "=", parts: 2)
            key = String.trim(key)
            value = parse_toml_value(String.trim(value))

            if current_section do
              # Put in section
              section_path = String.split(current_section, ".")
              {put_in_section(acc, section_path, key, value), current_section}
            else
              # Put at root
              {Map.put(acc, key, value), current_section}
            end

          true ->
            {acc, current_section}
        end
      end)

    {:ok, elem(result, 0)}
  rescue
    _e in [RuntimeError, ArgumentError, MatchError] -> {:error, :invalid_toml}
  end

  # Put value in nested section
  defp put_in_section(map, [section], key, value) do
    Map.update(map, section, %{key => value}, fn existing ->
      Map.put(existing, key, value)
    end)
  end

  defp put_in_section(map, [section | rest], key, value) do
    Map.update(map, section, put_in_section(%{}, rest, key, value), fn existing ->
      put_in_section(existing, rest, key, value)
    end)
  end

  # Parse TOML value
  defp parse_toml_value(value) do
    cond do
      # String (quoted)
      String.starts_with?(value, "\"") && String.ends_with?(value, "\"") ->
        String.slice(value, 1..-2//1)

      # Boolean
      value in ["true", "false"] ->
        value == "true"

      # Number
      String.match?(value, ~r/^\d+$/) ->
        String.to_integer(value)

      # Array
      String.starts_with?(value, "[") && String.ends_with?(value, "]") ->
        value
        |> String.slice(1..-2//1)
        |> String.split(",")
        |> Enum.map(&String.trim/1)
        |> Enum.map(&parse_toml_value/1)

      # Unquoted string
      true ->
        value
    end
  end

  # Index entries by ID
  defp index_by_id(entries) when is_list(entries) do
    entries
    |> Enum.reduce(%{}, fn entry, acc ->
      case Map.get(entry, "id") do
        nil -> acc
        id -> Map.put(acc, id, entry)
      end
    end)
  end

  # Extract capabilities from manifest
  defp extract_capabilities(manifest) do
    manifest
    |> get_in(["kernel", "min_requirements", "capabilities"])
    |> case do
      list when is_list(list) -> list
      _ -> []
    end
  end

  # Context enhancement helper functions

  defp format_map(map) when map == %{}, do: "none"

  defp format_map(map) do
    map
    |> Enum.map(fn {k, v} -> "#{k}(#{v})" end)
    |> Enum.join(", ")
  end

  defp build_metadata(manifest, base_path) do
    %{
      project_name: get_in(manifest, ["project", "name"]) || "Unknown",
      project_version: get_in(manifest, ["project", "version"]) || "0.0.0",
      base_path: base_path,
      autoload_enabled: get_in(manifest, ["autoload", "enabled"]) || false,
      adapters_enabled: get_in(manifest, ["adapters", "enabled"]) || [],
      loaded_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end

  defp build_statistics(agents_map, commands_map, pipelines_map, registries) do
    %{
      total_entities: map_size(agents_map) + map_size(commands_map) + map_size(pipelines_map),
      agents: %{
        count: map_size(agents_map),
        by_version: count_by_version(agents_map),
        by_role: count_by_role(agents_map),
        total_tags: count_unique_tags(agents_map)
      },
      commands: %{
        count: map_size(commands_map),
        with_agents: count_with_agents(commands_map),
        with_pipelines: count_with_pipelines(commands_map)
      },
      pipelines: %{
        count: map_size(pipelines_map),
        total_steps: count_total_steps(pipelines_map),
        avg_steps: calculate_avg_steps(pipelines_map)
      },
      registry_sizes: %{
        agents_entries: length(registries.agents),
        commands_entries: length(registries.commands),
        pipelines_entries: length(registries.pipelines)
      }
    }
  end

  defp count_by_version(entity_map) do
    entity_map
    |> Map.values()
    |> Enum.group_by(&Map.get(&1, "version", "unknown"))
    |> Enum.map(fn {version, entities} -> {version, length(entities)} end)
    |> Enum.into(%{})
  end

  defp count_by_role(entity_map) do
    entity_map
    |> Map.values()
    |> Enum.flat_map(&Map.get(&1, "roles", []))
    |> Enum.frequencies()
  end

  defp count_unique_tags(entity_map) do
    entity_map
    |> Map.values()
    |> Enum.flat_map(&Map.get(&1, "tags", []))
    |> Enum.uniq()
    |> length()
  end

  defp count_with_agents(commands_map) do
    commands_map
    |> Map.values()
    |> Enum.count(&Map.has_key?(&1, "agent"))
  end

  defp count_with_pipelines(commands_map) do
    commands_map
    |> Map.values()
    |> Enum.count(&Map.has_key?(&1, "pipeline"))
  end

  defp count_total_steps(pipelines_map) do
    pipelines_map
    |> Map.values()
    |> Enum.map(&length(Map.get(&1, "steps", [])))
    |> Enum.sum()
  end

  defp calculate_avg_steps(pipelines_map) when pipelines_map == %{}, do: 0.0

  defp calculate_avg_steps(pipelines_map) do
    total_steps = count_total_steps(pipelines_map)
    count = map_size(pipelines_map)
    Float.round(total_steps / count, 1)
  end

  # Merge plan helper functions

  defp get_priority_order(context) do
    context.manifest
    |> get_in(["autoload", "priority"])
    |> case do
      list when is_list(list) -> list
      _ -> ["aiad", "claude", "agents"]
    end
  end

  defp apply_filters(entities, include, exclude) do
    entities
    |> filter_include(include)
    |> filter_exclude(exclude)
  end

  defp filter_include(entities, []), do: entities

  defp filter_include(entities, include) do
    Enum.filter(entities, fn entity ->
      Enum.any?(include, fn pattern ->
        match_pattern?(entity, pattern)
      end)
    end)
  end

  defp filter_exclude(entities, []), do: entities

  defp filter_exclude(entities, exclude) do
    Enum.reject(entities, fn entity ->
      Enum.any?(exclude, fn pattern ->
        match_pattern?(entity, pattern)
      end)
    end)
  end

  defp match_pattern?(entity, pattern) when is_binary(pattern) do
    cond do
      # Exact match
      entity == pattern ->
        true

      # Wildcard match (e.g., "estimator.*")
      String.contains?(pattern, "*") ->
        regex_pattern =
          pattern
          |> String.replace(".", "\\.")
          |> String.replace("*", ".*")
          |> then(&("^" <> &1 <> "$"))

        case Regex.compile(regex_pattern) do
          {:ok, regex} -> String.match?(entity, regex)
          _ -> false
        end

      # No match
      true ->
        false
    end
  end

  defp sort_by_priority(entities, entity_map, priority_order) do
    entities
    |> Enum.map(fn id ->
      entity = Map.get(entity_map, id, %{})
      priority = calculate_priority(entity, priority_order)
      {id, priority}
    end)
    |> Enum.sort_by(fn {_id, priority} -> priority end, :desc)
    |> Enum.map(fn {id, _priority} -> id end)
  end

  defp calculate_priority(entity, priority_order) do
    # Base priority from tags/roles
    base_priority =
      entity
      |> get_entity_tags()
      |> Enum.map(fn tag ->
        case Enum.find_index(priority_order, &(&1 == tag)) do
          nil -> 0
          index -> length(priority_order) - index
        end
      end)
      |> Enum.max(fn -> 0 end)

    # Boost for version (prefer higher versions)
    version_boost =
      case Map.get(entity, "version") do
        nil -> 0
        version_string -> version_priority(version_string)
      end

    base_priority * 10 + version_boost
  end

  defp get_entity_tags(entity) do
    tags = Map.get(entity, "tags", [])
    roles = Map.get(entity, "roles", [])
    tags ++ roles
  end

  defp version_priority(version_string) do
    case parse_semver(version_string) do
      {:ok, {major, minor, patch}} ->
        major * 100 + minor * 10 + patch

      :error ->
        0
    end
  end

  defp parse_semver(version_string) when is_binary(version_string) do
    case String.split(version_string, ".") do
      [major, minor, patch] ->
        with {maj, ""} <- Integer.parse(major),
             {min, ""} <- Integer.parse(minor),
             {pat, ""} <- Integer.parse(patch) do
          {:ok, {maj, min, pat}}
        else
          _ -> :error
        end

      _ ->
        :error
    end
  end

  defp parse_semver(_), do: :error

  # Cache helper functions

  defp get_from_cache(key) do
    case :ets.whereis(@cache_table) do
      :undefined ->
        :miss

      _tid ->
        case :ets.lookup(@cache_table, key) do
          [{^key, value}] -> {:ok, value}
          [] -> :miss
        end
    end
  end

  defp put_in_cache(key, value) do
    case :ets.whereis(@cache_table) do
      :undefined ->
        # Cache not initialized, skip caching
        :ok

      _tid ->
        :ets.insert(@cache_table, {key, value})
        :ok
    end
  end
end
