defmodule Prismatic.IR.BEAM.Registry do
  @moduledoc """
  ETS-based registry for BEAM capabilities.

  Provides fast O(1) lookup and indexing for capabilities extracted via BEAM introspection.
  Integrates with existing `PrismaticAgents.Capability.Registry` and telemetry systems.

  ## Features

  - Fast MFA → Capability lookup via ETS
  - Index by domain, category, and performance class
  - Automatic telemetry emission
  - Concurrent read access
  - Integration with existing capability registry

  ## Usage

      # Start the registry
      {:ok, _pid} = Registry.start_link()

      # Register capabilities
      :ok = Registry.register(capability)

      # Lookup by MFA
      {:ok, cap} = Registry.lookup(MyModule, :my_function, 2)

      # Query by domain
      storage_caps = Registry.by_domain(:storage)

      # Query by category
      io_bound_caps = Registry.by_category(:io_bound)

  ## Integration with Existing Systems

  - Compatible with `PrismaticAgents.Capability.Registry`
  - Emits telemetry events for `Darwinization.Telemetry`
  - Supports `Prismatic.PVM.Telemetry` integration

  """

  use GenServer

  alias Prismatic.IR.BEAM.Capability

  require Logger

  @table_name :beam_capabilities
  @index_table :beam_capability_index

  @typedoc """
  Registry options.
  """
  @type start_opts :: [
    name: GenServer.name(),
    telemetry: boolean(),
    auto_index: boolean()
  ]

  # Public API

  @doc """
  Starts the capability registry GenServer.
  """
  @spec start_link(start_opts()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> Prismatic.IR.BEAM.Registry.start_link(arg_1)
    result

    iex> Prismatic.IR.BEAM.Registry.start_link(arg_2)
    result

    iex> Prismatic.IR.BEAM.Registry.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Registers a capability in the registry.
  """
  @spec register(Capability.t()) :: :ok | {:error, term()}
  @doc """
  Executes register.

    iex> Prismatic.IR.BEAM.Registry.register(match_1)
    result

    iex> Prismatic.IR.BEAM.Registry.register(match_2)
    result

    iex> Prismatic.IR.BEAM.Registry.register(match_3)
    result
  """
  def register(%Capability{} = capability) do
    GenServer.call(__MODULE__, {:register, capability})
  end

  @doc """
  Registers multiple capabilities in a batch.
  """
  @spec register_batch([Capability.t()]) :: :ok | {:error, term()}
  @doc """
  Executes register batch.

    iex> Prismatic.IR.BEAM.Registry.register_batch(arg_1)
    result

    iex> Prismatic.IR.BEAM.Registry.register_batch(arg_2)
    result

    iex> Prismatic.IR.BEAM.Registry.register_batch(arg_3)
    result
  """
  def register_batch(capabilities) when is_list(capabilities) do
    GenServer.call(__MODULE__, {:register_batch, capabilities})
  end

  @doc """
  Looks up a capability by module, function, and arity.
  """
  @spec lookup(module(), atom(), non_neg_integer()) :: {:ok, Capability.t()} | {:error, :not_found}
  @doc """
  Executes lookup.

    iex> Prismatic.IR.BEAM.Registry.lookup(arg_1, fn x -> x end, arg_1)
    result

    iex> Prismatic.IR.BEAM.Registry.lookup(arg_2, fn x -> x end, arg_2)
    result

    iex> Prismatic.IR.BEAM.Registry.lookup(arg_3, fn x -> x end, arg_3)
    result
  """
  def lookup(module, function, arity) do
    case :ets.lookup(@table_name, {module, function, arity}) do
      [{_key, capability}] -> {:ok, capability}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Checks if a capability is registered.
  """
  @spec exists?(module(), atom(), non_neg_integer()) :: boolean()
  def exists?(module, function, arity) do
    case lookup(module, function, arity) do
      {:ok, _} -> true
      {:error, :not_found} -> false
    end
  end

  @doc """
  Finds all capabilities for a specific domain.
  """
  @spec by_domain(Capability.domain()) :: [Capability.t()]
  @doc """
  Executes by domain.

    iex> Prismatic.IR.BEAM.Registry.by_domain(arg_1)
    result

    iex> Prismatic.IR.BEAM.Registry.by_domain(arg_2)
    result

    iex> Prismatic.IR.BEAM.Registry.by_domain(arg_3)
    result
  """
  def by_domain(domain) do
    :ets.match_object(@index_table, {{:domain, domain}, :"$1"})
    |> Enum.flat_map(fn {_index_key, mfa} ->
      case :ets.lookup(@table_name, mfa) do
        [{_key, capability}] -> [capability]
        [] -> []
      end
    end)
  end

  @doc """
  Finds all capabilities for a specific category.
  """
  @spec by_category(Capability.category()) :: [Capability.t()]
  @doc """
  Executes by category.

    iex> Prismatic.IR.BEAM.Registry.by_category(arg_1)
    result

    iex> Prismatic.IR.BEAM.Registry.by_category(arg_2)
    result

    iex> Prismatic.IR.BEAM.Registry.by_category(arg_3)
    result
  """
  def by_category(category) do
    :ets.match_object(@index_table, {{:category, category}, :"$1"})
    |> Enum.flat_map(fn {_index_key, mfa} ->
      case :ets.lookup(@table_name, mfa) do
        [{_key, capability}] -> [capability]
        [] -> []
      end
    end)
  end

  @doc """
  Finds all capabilities for a specific performance class.
  """
  @spec by_performance_class(Capability.performance_class()) :: [Capability.t()]
  @doc """
  Executes by performance class.

    iex> Prismatic.IR.BEAM.Registry.by_performance_class(arg_1)
    result

    iex> Prismatic.IR.BEAM.Registry.by_performance_class(arg_2)
    result

    iex> Prismatic.IR.BEAM.Registry.by_performance_class(arg_3)
    result
  """
  def by_performance_class(performance_class) do
    :ets.match_object(@index_table, {{:performance_class, performance_class}, :"$1"})
    |> Enum.flat_map(fn {_index_key, mfa} ->
      case :ets.lookup(@table_name, mfa) do
        [{_key, capability}] -> [capability]
        [] -> []
      end
    end)
  end

  @doc """
  Finds capabilities matching all specified filters.
  """
  @spec query(keyword()) :: [Capability.t()]
  @doc """
  Executes query.

    iex> Prismatic.IR.BEAM.Registry.query(arg_1)
    result

    iex> Prismatic.IR.BEAM.Registry.query(arg_2)
    result

    iex> Prismatic.IR.BEAM.Registry.query(arg_3)
    result
  """
  def query(filters) do
    all()
    |> Enum.filter(fn capability ->
      Enum.all?(filters, fn {key, value} ->
        Map.get(capability, key) == value
      end)
    end)
  end

  @doc """
  Returns all registered capabilities.
  """
  @spec all() :: [Capability.t()]
  def all do
    :ets.tab2list(@table_name)
    |> Enum.map(&elem(&1, 1))
  end

  @doc """
  Returns the count of registered capabilities.
  """
  @spec count() :: non_neg_integer()
  def count do
    :ets.info(@table_name, :size) || 0
  end

  @doc """
  Returns registry statistics.
  """
  @spec stats() :: map()
  def stats do
    capabilities = all()

    %{
      total_count: length(capabilities),
      by_domain: group_by(capabilities, :domain),
      by_category: group_by(capabilities, :category),
      by_performance_class: group_by(capabilities, :performance_class),
      memory_usage_words: :ets.info(@table_name, :memory) || 0
    }
  end

  @doc """
  Clears all capabilities from the registry.
  """
  @spec clear() :: :ok
  def clear do
    GenServer.call(__MODULE__, :clear)
  end

  # GenServer Callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> Prismatic.IR.BEAM.Registry.init([])
    result

    iex> Prismatic.IR.BEAM.Registry.init([])
    result

    iex> Prismatic.IR.BEAM.Registry.init([])
    result
  """
  def init(opts) do
    telemetry_enabled = Keyword.get(opts, :telemetry, true)

    # Create ETS tables
    :ets.new(@table_name, [:named_table, :set, :public, read_concurrency: true])
    :ets.new(@index_table, [:named_table, :bag, :public, read_concurrency: true])

    state = %{
      telemetry_enabled: telemetry_enabled,
      start_time: DateTime.utc_now()
    }

    if telemetry_enabled do
      :telemetry.execute(
        [:prismatic, :ir, :beam, :registry, :started],
        %{},
        %{tables_created: 2}
      )
    end

    Logger.info("BEAM capability registry started with tables: #{@table_name}, #{@index_table}")

    {:ok, state}
  end

  @impl true
  def handle_call({:register, capability}, _from, %{telemetry_enabled: telemetry_enabled} = state) do
    mfa = {capability.module, capability.function, capability.arity}

    # Store capability
    :ets.insert(@table_name, {mfa, capability})

    # Create indexes
    if capability.domain do
      :ets.insert(@index_table, {{:domain, capability.domain}, mfa})
    end

    if capability.category do
      :ets.insert(@index_table, {{:category, capability.category}, mfa})
    end

    if capability.performance_class do
      :ets.insert(@index_table, {{:performance_class, capability.performance_class}, mfa})
    end

    # Emit telemetry
    if telemetry_enabled do
      :telemetry.execute(
        [:prismatic, :ir, :beam, :registry, :capability_registered],
        %{count: 1},
        %{
          module: capability.module,
          function: capability.function,
          arity: capability.arity,
          domain: capability.domain,
          category: capability.category
        }
      )
    end

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:register_batch, capabilities}, _from, %{telemetry_enabled: telemetry_enabled} = state) do
    start_time = System.monotonic_time(:millisecond)

    # Register all capabilities
    results = Enum.map(capabilities, fn capability ->
      mfa = {capability.module, capability.function, capability.arity}

      # Store capability
      :ets.insert(@table_name, {mfa, capability})

      # Create indexes
      if capability.domain do
        :ets.insert(@index_table, {{:domain, capability.domain}, mfa})
      end

      if capability.category do
        :ets.insert(@index_table, {{:category, capability.category}, mfa})
      end

      if capability.performance_class do
        :ets.insert(@index_table, {{:performance_class, capability.performance_class}, mfa})
      end

      :ok
    end)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    # Emit batch telemetry
    if telemetry_enabled do
      :telemetry.execute(
        [:prismatic, :ir, :beam, :registry, :batch_registered],
        %{count: length(capabilities), duration_ms: duration_ms},
        %{success_count: length(results)}
      )
    end

    {:reply, :ok, state}
  end

  @impl true
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from.

    iex> Prismatic.IR.BEAM.Registry.handle_call(arg_1, arg_1, match_1)
    result

    iex> Prismatic.IR.BEAM.Registry.handle_call(arg_2, arg_2, match_2)
    result

    iex> Prismatic.IR.BEAM.Registry.handle_call(arg_3, arg_3, match_3)
    result
  """
  def handle_call(:clear, _from, %{telemetry_enabled: telemetry_enabled} = state) do
    count_before = :ets.info(@table_name, :size) || 0

    :ets.delete_all_objects(@table_name)
    :ets.delete_all_objects(@index_table)

    if telemetry_enabled do
      :telemetry.execute(
        [:prismatic, :ir, :beam, :registry, :cleared],
        %{removed_count: count_before},
        %{}
      )
    end

    {:reply, :ok, state}
  end

  @impl true
  @spec terminate(atom() | term(), map()) :: :ok
  @doc """
  Executes terminate.

    iex> Prismatic.IR.BEAM.Registry.terminate(arg_1, %{key: "value"})
    result

    iex> Prismatic.IR.BEAM.Registry.terminate(arg_2, %{key: "value"})
    result

    iex> Prismatic.IR.BEAM.Registry.terminate(arg_3, %{key: "value"})
    result
  """
  def terminate(_reason, %{telemetry_enabled: telemetry_enabled}) do
    if telemetry_enabled do
      :telemetry.execute(
        [:prismatic, :ir, :beam, :registry, :terminated],
        %{final_count: count()},
        %{}
      )
    end

    Logger.info("BEAM capability registry terminated")
    :ok
  end

  # Private Helpers

  defp group_by(capabilities, field) do
    capabilities
    |> Enum.group_by(&Map.get(&1, field))
    |> Enum.map(fn {key, values} -> {key, length(values)} end)
    |> Enum.into(%{})
  end
end
