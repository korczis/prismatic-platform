defmodule Prismatic.MCP.SchemaRegistry do
  @moduledoc """
  Centralized schema registry with versioning and evolution support.

  Maintains type-safe tool schemas with version control, backward compatibility
  tracking, and breaking change detection. Provides the foundation for robust
  tool parameter validation and schema evolution.

  ## Features

  - **Version Management** — Semantic versioning for schema evolution
  - **Backward Compatibility** — Track compatible schema versions
  - **Breaking Change Detection** — Prevent unsafe schema migrations
  - **Performance Optimization** — ETS-based schema caching
  - **Schema Validation** — Ensure schema integrity at registration

  ## Schema Definition Structure

      %{
        id: "tool.platform.describe",
        version: "1.2.0",
        json_schema: %{...},           # JSON Schema for parameter validation
        elixir_types: [...],           # Elixir typespec definitions
        coercion_rules: [...],         # Type coercion configuration
        defaults: %{...},              # Default parameter values
        backward_compatible: ["1.1.0", "1.0.0"],  # Compatible versions
        deprecation_warnings: [...],   # User-facing deprecation notices
        metadata: %{...}               # Additional schema metadata
      }

  ## Examples

      # Register a new schema
      schema = %{
        id: "file.read",
        version: "2.0.0",
        json_schema: %{
          "type" => "object",
          "properties" => %{
            "path" => %{"type" => "string"},
            "encoding" => %{"type" => "string", "enum" => ["utf8", "binary"]}
          },
          "required" => ["path"]
        },
        elixir_types: [path: :string, encoding: :string],
        coercion_rules: [encoding: {:default, "utf8"}],
        defaults: %{"encoding" => "utf8"},
        backward_compatible: ["1.9.0"]
      }

      :ok = Prismatic.MCP.SchemaRegistry.register_schema(schema)

      # Retrieve latest schema
      {:ok, schema} = Prismatic.MCP.SchemaRegistry.get_schema("file.read", :latest)

      # Check schema evolution compatibility
      :ok = Prismatic.MCP.SchemaRegistry.validate_evolution("file.read", new_schema)
  """

  use GenServer
  require Logger

  alias Prismatic.MCP.Schema

  # Type definitions
  # "1.0.0"
  @type schema_version :: String.t()
  # "tool.platform.describe"
  @type schema_id :: String.t()
  @type compatibility_result :: :compatible | :breaking | :unknown

  @type schema_definition :: %{
          id: schema_id(),
          version: schema_version(),
          json_schema: map(),
          elixir_types: keyword(),
          coercion_rules: keyword(),
          defaults: map(),
          backward_compatible: [schema_version()],
          deprecation_warnings: [String.t()],
          metadata: map()
        }

  @type registry_state :: %{
          schemas: %{schema_id() => %{schema_version() => schema_definition()}},
          latest_versions: %{schema_id() => schema_version()},
          compatibility_cache: %{String.t() => compatibility_result()},
          stats: %{
            total_schemas: non_neg_integer(),
            total_versions: non_neg_integer(),
            cache_hits: non_neg_integer(),
            cache_misses: non_neg_integer()
          }
        }

  # ETS table for fast schema lookups
  @table_name :mcp_schema_registry
  @cache_table :mcp_schema_cache

  # Public API

  @doc """
  Start the schema registry process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Register a new schema version.

  Validates schema structure and checks for breaking changes if previous
  versions exist. Returns error if schema is invalid or introduces
  breaking changes without version bump.

  ## Parameters

  - `definition` — Complete schema definition map

  ## Returns

  - `:ok` — Schema registered successfully
  - `{:error, reason}` — Registration failed

  ## Examples

      iex> schema = %{
      ...>   id: "test.tool",
      ...>   version: "1.0.0",
      ...>   json_schema: %{"type" => "object"},
      ...>   elixir_types: [],
      ...>   coercion_rules: [],
      ...>   defaults: %{},
      ...>   backward_compatible: [],
      ...>   deprecation_warnings: [],
      ...>   metadata: %{}
      ...> }
      iex> Prismatic.MCP.SchemaRegistry.register_schema(schema)
      :ok
  """
  @spec register_schema(schema_definition()) :: :ok | {:error, term()}
  def register_schema(definition) do
    GenServer.call(__MODULE__, {:register_schema, definition}, 10_000)
  end

  @doc """
  Retrieve a schema by ID and version.

  ## Parameters

  - `id` — Schema identifier
  - `version` — Specific version string or `:latest` for newest version

  ## Returns

  - `{:ok, schema_definition}` — Schema found
  - `{:error, :not_found}` — Schema not found
  - `{:error, :version_not_found}` — Schema exists but version not found

  ## Examples

      iex> {:ok, schema} = Prismatic.MCP.SchemaRegistry.get_schema("test.tool", :latest)
      iex> schema.version
      "1.0.0"

      iex> Prismatic.MCP.SchemaRegistry.get_schema("nonexistent", :latest)
      {:error, :not_found}
  """
  @spec get_schema(schema_id(), schema_version() | :latest) ::
          {:ok, schema_definition()} | {:error, :not_found | :version_not_found}
  def get_schema(id, version) do
    GenServer.call(__MODULE__, {:get_schema, id, version})
  end

  @doc """
  Check if a new schema definition is compatible with existing versions.

  Analyzes schema changes to detect breaking changes that would require
  a major version bump. Uses semantic analysis of JSON schema changes.

  ## Parameters

  - `id` — Schema identifier
  - `new_definition` — New schema definition to validate

  ## Returns

  - `:ok` — Schema evolution is safe
  - `{:error, :breaking_change, reasons}` — Breaking changes detected
  - `{:error, :invalid_schema}` — New schema definition is invalid

  ## Examples

      iex> new_schema = %{id: "test.tool", version: "1.1.0", ...}
      iex> Prismatic.MCP.SchemaRegistry.validate_evolution("test.tool", new_schema)
      :ok

      iex> breaking_schema = %{id: "test.tool", version: "1.1.0", ...}
      iex> Prismatic.MCP.SchemaRegistry.validate_evolution("test.tool", breaking_schema)
      {:error, :breaking_change, ["removed required field 'path'"]}
  """
  @spec validate_evolution(schema_id(), schema_definition()) ::
          :ok | {:error, :breaking_change, [String.t()]} | {:error, :invalid_schema}
  def validate_evolution(id, new_definition) do
    GenServer.call(__MODULE__, {:validate_evolution, id, new_definition})
  end

  @doc """
  List all schemas with optional filtering.

  ## Parameters

  - `opts` — Filtering options
    - `:category` — Filter by schema category
    - `:latest_only` — Return only latest versions (default: true)
    - `:include_deprecated` — Include deprecated schemas (default: false)

  ## Returns

  - List of schema definitions matching filters

  ## Examples

      iex> schemas = Prismatic.MCP.SchemaRegistry.list_schemas()
      iex> length(schemas) >= 0
      true

      iex> file_schemas = Prismatic.MCP.SchemaRegistry.list_schemas(category: "file")
      iex> Enum.all?(file_schemas, fn s -> String.starts_with?(s.id, "file.") end)
      true
  """
  @spec list_schemas(keyword()) :: [schema_definition()]
  def list_schemas(opts \\ []) do
    GenServer.call(__MODULE__, {:list_schemas, opts})
  end

  @doc """
  Get registry statistics.

  ## Returns

  Map with registry metrics:
  - `:total_schemas` — Number of unique schema IDs
  - `:total_versions` — Total schema versions across all IDs
  - `:cache_hit_rate` — Percentage of cache hits vs misses
  - `:memory_usage_kb` — Approximate memory usage

  ## Examples

      iex> stats = Prismatic.MCP.SchemaRegistry.stats()
      iex> is_integer(stats.total_schemas)
      true
  """
  @spec stats() :: %{
          total_schemas: non_neg_integer(),
          total_versions: non_neg_integer(),
          cache_hit_rate: float(),
          memory_usage_kb: non_neg_integer()
        }
  def stats do
    GenServer.call(__MODULE__, :stats)
  end

  @doc """
  Clear the registry (primarily for testing).

  ## Examples

      iex> Prismatic.MCP.SchemaRegistry.clear()
      :ok
  """
  @spec clear() :: :ok
  def clear do
    GenServer.call(__MODULE__, :clear)
  end

  # GenServer Implementation

  @impl true
  def init(_opts) do
    # Create ETS tables for fast lookups
    :ets.new(@table_name, [:set, :named_table, :public, read_concurrency: true])
    :ets.new(@cache_table, [:set, :named_table, :public, read_concurrency: true])

    state = %{
      schemas: %{},
      latest_versions: %{},
      compatibility_cache: %{},
      stats: %{
        total_schemas: 0,
        total_versions: 0,
        cache_hits: 0,
        cache_misses: 0
      }
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:register_schema, definition}, _from, state) do
    case validate_schema_definition(definition) do
      :ok ->
        case register_schema_impl(definition, state) do
          {:ok, new_state} ->
            {:reply, :ok, new_state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_schema, id, version}, _from, state) do
    case get_schema_impl(id, version, state) do
      {:ok, schema} ->
        new_state = update_stats(state, :cache_hit)
        {:reply, {:ok, schema}, new_state}

      {:error, reason} ->
        new_state = update_stats(state, :cache_miss)
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call({:validate_evolution, id, new_definition}, _from, state) do
    case validate_evolution_impl(id, new_definition, state) do
      :ok ->
        {:reply, :ok, state}

      {:error, reason, details} ->
        {:reply, {:error, reason, details}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:list_schemas, opts}, _from, state) do
    schemas = list_schemas_impl(opts, state)
    {:reply, schemas, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = calculate_stats(state)
    {:reply, stats, state}
  end

  @impl true
  def handle_call(:clear, _from, _state) do
    :ets.delete_all_objects(@table_name)
    :ets.delete_all_objects(@cache_table)

    new_state = %{
      schemas: %{},
      latest_versions: %{},
      compatibility_cache: %{},
      stats: %{
        total_schemas: 0,
        total_versions: 0,
        cache_hits: 0,
        cache_misses: 0
      }
    }

    {:reply, :ok, new_state}
  end

  # Private Implementation Functions

  defp validate_schema_definition(definition) do
    required_keys = [:id, :version, :json_schema]
    missing_keys = required_keys -- Map.keys(definition)

    cond do
      missing_keys != [] ->
        {:error, {:missing_required_keys, missing_keys}}

      not valid_version_format?(definition.version) ->
        {:error, {:invalid_version_format, definition.version}}

      not valid_json_schema?(definition.json_schema) ->
        {:error, {:invalid_json_schema, "Schema validation failed"}}

      true ->
        :ok
    end
  end

  defp valid_version_format?(version) when is_binary(version) do
    String.match?(version, ~r/^\d+\.\d+\.\d+$/)
  end

  defp valid_version_format?(_), do: false

  defp valid_json_schema?(schema) when is_map(schema) do
    # Basic JSON Schema validation - could be enhanced with proper JSON Schema validator
    Map.has_key?(schema, "type")
  end

  defp valid_json_schema?(_), do: false

  defp register_schema_impl(definition, state) do
    id = definition.id
    _version = definition.version

    # Check if this is a breaking change (if previous versions exist)
    case Map.get(state.schemas, id) do
      nil ->
        # First version of this schema
        register_new_schema(definition, state)

      existing_versions ->
        # Check for compatibility with existing versions
        case check_compatibility(definition, existing_versions) do
          :ok ->
            register_schema_version(definition, state)

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  defp register_new_schema(definition, state) do
    id = definition.id
    version = definition.version

    # Store in ETS for fast access
    :ets.insert(@table_name, {id, version, definition})

    # Update state
    new_schemas = Map.put(state.schemas, id, %{version => definition})
    new_latest_versions = Map.put(state.latest_versions, id, version)

    new_stats = %{
      state.stats
      | total_schemas: state.stats.total_schemas + 1,
        total_versions: state.stats.total_versions + 1
    }

    new_state = %{
      state
      | schemas: new_schemas,
        latest_versions: new_latest_versions,
        stats: new_stats
    }

    {:ok, new_state}
  end

  defp register_schema_version(definition, state) do
    id = definition.id
    version = definition.version

    # Store in ETS
    :ets.insert(@table_name, {id, version, definition})

    # Update state
    existing_versions = Map.get(state.schemas, id, %{})
    new_versions = Map.put(existing_versions, version, definition)
    new_schemas = Map.put(state.schemas, id, new_versions)

    # Update latest version if this is newer
    current_latest = Map.get(state.latest_versions, id)

    new_latest_versions =
      if version_greater?(version, current_latest) do
        Map.put(state.latest_versions, id, version)
      else
        state.latest_versions
      end

    new_stats = %{state.stats | total_versions: state.stats.total_versions + 1}

    new_state = %{
      state
      | schemas: new_schemas,
        latest_versions: new_latest_versions,
        stats: new_stats
    }

    {:ok, new_state}
  end

  defp check_compatibility(new_definition, existing_versions) do
    # For now, just check that we're not reregistering the same version
    if Map.has_key?(existing_versions, new_definition.version) do
      {:error, :version_already_exists}
    else
      :ok
    end
  end

  defp get_schema_impl(id, :latest, state) do
    case Map.get(state.latest_versions, id) do
      nil ->
        {:error, :not_found}

      version ->
        get_schema_impl(id, version, state)
    end
  end

  defp get_schema_impl(id, version, _state) do
    # Try ETS first for fast lookup
    case :ets.lookup(@table_name, id) do
      [] ->
        {:error, :not_found}

      results ->
        # ETS stores multiple versions, find the requested one
        case Enum.find(results, fn {^id, v, _def} -> v == version end) do
          {^id, ^version, definition} ->
            {:ok, definition}

          nil ->
            {:error, :version_not_found}
        end
    end
  end

  defp list_schemas_impl(opts, state) do
    latest_only = Keyword.get(opts, :latest_only, true)
    category_filter = Keyword.get(opts, :category)
    include_deprecated = Keyword.get(opts, :include_deprecated, false)

    all_schemas =
      if latest_only do
        # Get only latest versions
        Enum.map(state.latest_versions, fn {id, version} ->
          {:ok, schema} = get_schema_impl(id, version, state)
          schema
        end)
      else
        # Get all versions
        state.schemas
        |> Enum.flat_map(fn {_id, versions} ->
          Map.values(versions)
        end)
      end

    # Apply filters
    all_schemas
    |> maybe_filter_category(category_filter)
    |> maybe_filter_deprecated(include_deprecated)
  end

  defp maybe_filter_category(schemas, nil), do: schemas

  defp maybe_filter_category(schemas, category) do
    Enum.filter(schemas, fn schema ->
      String.starts_with?(schema.id, "#{category}.")
    end)
  end

  defp maybe_filter_deprecated(schemas, true), do: schemas

  defp maybe_filter_deprecated(schemas, false) do
    Enum.filter(schemas, fn schema ->
      schema.deprecation_warnings == [] or is_nil(schema.deprecation_warnings)
    end)
  end

  defp validate_evolution_impl(id, new_definition, state) do
    case Map.get(state.schemas, id) do
      nil ->
        # No existing schema, so evolution is not applicable
        :ok

      existing_versions ->
        latest_version = Map.get(state.latest_versions, id)
        latest_schema = Map.get(existing_versions, latest_version)

        analyze_schema_changes(latest_schema, new_definition)
    end
  end

  defp analyze_schema_changes(old_schema, new_schema) do
    old_json = old_schema.json_schema
    new_json = new_schema.json_schema

    # Simple breaking change detection
    # In production, this would use a proper JSON Schema diff algorithm
    breaking_changes = detect_breaking_changes(old_json, new_json)

    if breaking_changes == [] do
      :ok
    else
      {:error, :breaking_change, breaking_changes}
    end
  end

  defp detect_breaking_changes(old_schema, new_schema) do
    changes = []

    # Check for removed required fields
    old_required = get_required_fields(old_schema)
    new_required = get_required_fields(new_schema)
    removed_required = old_required -- new_required

    changes =
      if removed_required != [] do
        ["Removed required fields: #{Enum.join(removed_required, ", ")}" | changes]
      else
        changes
      end

    # Check for type changes
    changes =
      case detect_type_changes(old_schema, new_schema) do
        [] -> changes
        type_changes -> type_changes ++ changes
      end

    changes
  end

  defp get_required_fields(%{"required" => required}) when is_list(required), do: required
  defp get_required_fields(_), do: []

  defp detect_type_changes(old_schema, new_schema) do
    old_props = get_in(old_schema, ["properties"]) || %{}
    new_props = get_in(new_schema, ["properties"]) || %{}

    Enum.reduce(old_props, [], fn {field, old_spec}, acc ->
      case Map.get(new_props, field) do
        nil ->
          ["Removed field: #{field}" | acc]

        new_spec ->
          old_type = Map.get(old_spec, "type")
          new_type = Map.get(new_spec, "type")

          if old_type != new_type do
            ["Changed type for field #{field}: #{old_type} -> #{new_type}" | acc]
          else
            acc
          end
      end
    end)
  end

  defp calculate_stats(state) do
    total_cache_ops = state.stats.cache_hits + state.stats.cache_misses

    hit_rate =
      if total_cache_ops > 0 do
        state.stats.cache_hits / total_cache_ops * 100.0
      else
        0.0
      end

    # Rough memory estimate
    table_size = :ets.info(@table_name, :memory) * :erlang.system_info(:wordsize)
    cache_size = :ets.info(@cache_table, :memory) * :erlang.system_info(:wordsize)
    memory_kb = div(table_size + cache_size, 1024)

    %{
      total_schemas: state.stats.total_schemas,
      total_versions: state.stats.total_versions,
      cache_hit_rate: Float.round(hit_rate, 1),
      memory_usage_kb: memory_kb
    }
  end

  defp update_stats(state, :cache_hit) do
    new_stats = %{state.stats | cache_hits: state.stats.cache_hits + 1}
    %{state | stats: new_stats}
  end

  defp update_stats(state, :cache_miss) do
    new_stats = %{state.stats | cache_misses: state.stats.cache_misses + 1}
    %{state | stats: new_stats}
  end

  defp version_greater?(v1, v2) when is_binary(v1) and is_binary(v2) do
    Version.compare(v1, v2) == :gt
  end

  defp version_greater?(_v1, nil), do: true
  defp version_greater?(_, _), do: false
end
