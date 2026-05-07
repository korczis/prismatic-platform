defmodule Prismatic.IR.BEAM.Capability do
  @moduledoc """
  IR Capability struct for BEAM introspection.

  Represents extracted capability information from Elixir modules using BEAM introspection.
  Designed for integration with existing IR/PVM infrastructure and telemetry systems.

  ## Usage

      capability = %IRCapability{
        module: MyModule,
        function: :my_function,
        arity: 2,
        category: :cpu_bound,
        domain: :storage,
        performance_class: :fast,
        constraints: %Constraints{requires_network?: false},
        cost_profile: %CostProfile{latency_estimate_ms: 5}
      }

  ## Integration with Existing Systems

  - Works with `Prismatic.PVM.Telemetry` for performance tracking
  - Compatible with `PrismaticAgents.Capability.Registry` for agent capabilities
  - Integrates with `Darwinization.Telemetry` for fitness tracking

  """

  alias Prismatic.IR.BEAM.{Constraints, CostProfile, IOProfile}

  @typedoc """
  Main capability structure extracted from BEAM introspection.
  """
  @type t :: %__MODULE__{
          # Core MFA identification
          module: module(),
          function: atom(),
          arity: non_neg_integer(),

          # Classification metadata
          category: category(),
          domain: domain(),
          performance_class: performance_class(),

          # Runtime characteristics
          io_profile: IOProfile.t() | nil,
          cost_profile: CostProfile.t() | nil,
          constraints: Constraints.t() | nil,

          # BEAM introspection metadata
          beam_metadata: map(),

          # Extracted from BEAM
          documentation: String.t() | nil,
          typespec: term() | nil,
          attributes: [term()],

          # Integration fields
          telemetry_events: [tuple()],
          registry_key: String.t() | nil,

          # Timestamps
          extracted_at: DateTime.t(),
          last_updated_at: DateTime.t()
        }

  @typedoc """
  Capability categories based on computational characteristics.
  """
  # I/O intensive operations (file, network, database)
  @type category ::
          :io_bound
          # CPU intensive operations (computation, encoding)
          | :cpu_bound
          # External API calls (HTTP, third-party services)
          | :external_api
          # Simple lookups (ETS, maps, constants)
          | :lookup
          # Process coordination (GenServer calls, supervision)
          | :coordination
          # Data transformation (parsing, validation, formatting)
          | :transformation
          # Data aggregation (reduce, collect, summarize)
          | :aggregation

  @typedoc """
  Domain classification for organizational purposes.
  """
  # Storage operations (ETS, Ecto, file system)
  @type domain ::
          :storage
          # Workflow and task orchestration
          | :orchestration
          # Agent-related operations
          | :agents
          # Monitoring and metrics
          | :telemetry
          # OSINT data collection and analysis
          | :osint
          # IR/PVM compilation and execution
          | :ir_pvm
          # Mycelial pattern operations
          | :mycelium
          # Genetic algorithm operations
          | :mendel
          # Web interface operations
          | :web
          # MCP server operations
          | :mcp
          # Quality gates and validation
          | :quality
          # Infrastructure and system operations
          | :infrastructure
          # Unclassified operations
          | :unknown

  @typedoc """
  Performance class for latency expectations.
  """
  # < 1ms (constants, simple lookups)
  @type performance_class ::
          :instant
          # 1-10ms (ETS operations, simple computations)
          | :fast
          # 10-100ms (database queries, moderate computation)
          | :medium
          # 100ms-1s (complex operations, external calls)
          | :slow
          # > 1s (heavy processing, large data operations)
          | :batch
          # Continuous/long-running operations
          | :streaming

  defstruct [
    # Core MFA
    :module,
    :function,
    :arity,

    # Classification
    :category,
    :domain,
    :performance_class,

    # Profiles
    :io_profile,
    :cost_profile,
    :constraints,

    # BEAM metadata
    :beam_metadata,
    :documentation,
    :typespec,
    :attributes,

    # Integration
    :telemetry_events,
    :registry_key,

    # Timestamps
    :extracted_at,
    :last_updated_at
  ]

  @doc """
  Creates a new capability with default values and current timestamp.
  """
  @spec new(module(), atom(), non_neg_integer(), keyword()) :: t()
  def new(module, function, arity, opts \\ []) do
    now = DateTime.utc_now()

    %__MODULE__{
      module: module,
      function: function,
      arity: arity,
      category: Keyword.get(opts, :category, :unknown),
      domain: Keyword.get(opts, :domain, :unknown),
      performance_class: Keyword.get(opts, :performance_class, :medium),
      beam_metadata: Keyword.get(opts, :beam_metadata, %{}),
      attributes: Keyword.get(opts, :attributes, []),
      telemetry_events: Keyword.get(opts, :telemetry_events, []),
      extracted_at: now,
      last_updated_at: now
    }
  end

  @doc """
  Generates a unique registry key for this capability.
  Format: "module:function/arity"
  """
  @spec registry_key(t()) :: String.t()
  def registry_key(%__MODULE__{module: module, function: function, arity: arity}) do
    "#{module}:#{function}/#{arity}"
  end

  @doc """
  Updates the last_updated_at timestamp.
  """
  @spec touch(t()) :: t()
  def touch(%__MODULE__{} = capability) do
    %{capability | last_updated_at: DateTime.utc_now()}
  end

  @doc """
  Merges new metadata while preserving existing structure.
  """
  @spec merge_metadata(t(), map()) :: t()
  def merge_metadata(%__MODULE__{beam_metadata: existing} = capability, new_metadata) do
    %{capability | beam_metadata: Map.merge(existing || %{}, new_metadata), last_updated_at: DateTime.utc_now()}
  end

  @doc """
  Validates that a capability struct is properly formed.
  """
  @spec valid?(t()) :: boolean()
  def valid?(%__MODULE__{module: module, function: function, arity: arity})
      when is_atom(module) and is_atom(function) and is_integer(arity) and arity >= 0 do
    true
  end

  def valid?(_), do: false

  @doc """
  Converts capability to a map for JSON serialization.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = capability) do
    capability
    |> Map.from_struct()
    |> Map.update(:extracted_at, nil, &DateTime.to_iso8601/1)
    |> Map.update(:last_updated_at, nil, &DateTime.to_iso8601/1)
  end

  @doc """
  Creates capability from a map (JSON deserialization).
  """
  @spec from_map(map()) :: {:ok, t()} | {:error, term()}
  def from_map(map) when is_map(map) do
    capability =
      struct!(
        __MODULE__,
        map
        |> atomize_keys()
        |> parse_timestamps()
      )

    if valid?(capability) do
      {:ok, capability}
    else
      {:error, :invalid_capability}
    end
  rescue
    e -> {:error, e}
  end

  # Private helpers

  defp atomize_keys(map) do
    Enum.reduce(map, %{}, fn
      {key, value}, acc when is_binary(key) ->
        Map.put(acc, String.to_existing_atom(key), value)

      {key, value}, acc ->
        Map.put(acc, key, value)
    end)
  rescue
    # Return original if atomization fails
    _ -> map
  end

  defp parse_timestamps(map) do
    map
    |> parse_timestamp(:extracted_at)
    |> parse_timestamp(:last_updated_at)
  end

  defp parse_timestamp(map, key) do
    case Map.get(map, key) do
      nil ->
        map

      timestamp when is_binary(timestamp) ->
        case DateTime.from_iso8601(timestamp) do
          {:ok, dt, _} -> Map.put(map, key, dt)
          _ -> map
        end

      _ ->
        map
    end
  end
end
