defmodule PrismaticHydra.Bridge.AdapterRegistry do
  @moduledoc """
  Auto-discovering registry for all OSINT adapters.

  At boot time, scans the `PrismaticOsintSources.Adapters` namespace to discover
  all available adapters across all categories (Czech, Global, Sanctions, EU, UK, US, Universal).
  Stores adapter specs in ETS for fast concurrent access.

  ## Discovery Process

  1. Scans loaded modules matching `PrismaticOsintSources.Adapters.*`
  2. Classifies each adapter by category based on module namespace
  3. Detects capabilities via function export checks
  4. Stores `AdapterSpec` structs in ETS

  ## Usage

      # List all adapters
      AdapterRegistry.list_all()

      # Filter by category
      AdapterRegistry.list_by_category(:czech)

      # Get specific adapter
      AdapterRegistry.get("czech_ares")

      # Get registry status
      AdapterRegistry.status()
  """

  use GenServer

  alias PrismaticHydra.Bridge.AdapterSpec

  @table_name :prismatic_hydra_adapter_registry
  @adapter_namespace PrismaticOsintSources.Adapters

  @category_mapping %{
    "Czech" => :czech,
    "Global" => :global,
    "Sanctions" => :sanctions,
    "EU" => :eu,
    "Uk" => :uk,
    "Us" => :us,
    "Universal" => :universal
  }

  # -- Public API --

  @doc """
  Starts the adapter registry GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns all registered adapter specs.
  """
  @spec list_all() :: [AdapterSpec.t()]
  def list_all do
    @table_name
    |> :ets.tab2list()
    |> Enum.map(fn {_key, spec} -> spec end)
    |> Enum.sort_by(fn spec -> {spec.priority, spec.name} end)
  end

  @doc """
  Returns adapters for a specific category.
  """
  @spec list_by_category(AdapterSpec.category()) :: [AdapterSpec.t()]
  def list_by_category(category) when is_atom(category) do
    Enum.filter(list_all(), fn spec -> spec.category == category end)
  end

  @doc """
  Returns an adapter spec by its registry key.

  The key is derived from the module name (e.g., "czech_ares" for Czech.Ares).
  """
  @spec get(String.t()) :: {:ok, AdapterSpec.t()} | {:error, :not_found}
  def get(key) when is_binary(key) do
    case :ets.lookup(@table_name, key) do
      [{^key, spec}] -> {:ok, spec}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Returns the total number of registered adapters.
  """
  @spec count() :: non_neg_integer()
  def count do
    :ets.info(@table_name, :size)
  end

  @doc """
  Returns a count of adapters per category.
  """
  @spec count_by_category() :: %{atom() => non_neg_integer()}
  def count_by_category do
    list_all()
    |> Enum.group_by(fn spec -> spec.category end)
    |> Map.new(fn {category, specs} -> {category, length(specs)} end)
  end

  @doc """
  Returns adapters that have a specific capability.
  """
  @spec list_by_capability(AdapterSpec.capability()) :: [AdapterSpec.t()]
  def list_by_capability(capability) when is_atom(capability) do
    Enum.filter(list_all(), fn spec -> AdapterSpec.has_capability?(spec, capability) end)
  end

  @doc """
  Returns the registry status summary.
  """
  @spec status() :: map()
  def status do
    %{
      total_adapters: count(),
      by_category: count_by_category(),
      table: @table_name,
      discovery_namespace: inspect(@adapter_namespace)
    }
  end

  @doc """
  Forces a re-discovery of all adapters.
  """
  @spec rediscover() :: :ok
  def rediscover do
    GenServer.call(__MODULE__, :rediscover, 15_000)
  end

  # -- GenServer Callbacks --

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    table =
      :ets.new(@table_name, [
        :named_table,
        :set,
        :public,
        read_concurrency: true
      ])

    adapter_count = discover_and_register()

    emit_telemetry(:registry_started, %{adapter_count: adapter_count})
    {:ok, %{table: table, discovery_count: adapter_count}}
  end

  @impl true
  @spec handle_call(term(), GenServer.from(), map()) :: {:reply, term(), map()}
  def handle_call(:rediscover, _from, state) do
    :ets.delete_all_objects(@table_name)
    adapter_count = discover_and_register()
    emit_telemetry(:registry_rediscovered, %{adapter_count: adapter_count})
    {:reply, :ok, %{state | discovery_count: adapter_count}}
  end

  # -- Private Functions --

  @spec discover_and_register() :: non_neg_integer()
  defp discover_and_register do
    adapters = discover_adapters()

    Enum.each(adapters, fn {key, spec} ->
      :ets.insert(@table_name, {key, spec})
    end)

    length(adapters)
  end

  @spec discover_adapters() :: [{String.t(), AdapterSpec.t()}]
  defp discover_adapters do
    prefix = Atom.to_string(@adapter_namespace) <> "."

    :code.all_loaded()
    |> Enum.map(fn {module, _path} -> module end)
    |> Enum.filter(fn module ->
      mod_string = Atom.to_string(module)
      String.starts_with?(mod_string, prefix) and not mix_task_module?(mod_string)
    end)
    |> Enum.map(fn module -> build_adapter_entry(module) end)
    |> Enum.reject(&is_nil/1)
  end

  @spec build_adapter_entry(module()) :: {String.t(), AdapterSpec.t()} | nil
  defp build_adapter_entry(module) do
    parts = Module.split(module)

    case classify_adapter(parts) do
      {:ok, category} ->
        key = derive_registry_key(parts, category)

        case AdapterSpec.new(module, category: category) do
          {:ok, spec} -> {key, spec}
          {:error, _reason} -> nil
        end

      :skip ->
        nil
    end
  end

  @spec classify_adapter([String.t()]) :: {:ok, AdapterSpec.category()} | :skip
  defp classify_adapter(parts) do
    # Expected pattern: ["PrismaticOsintSources", "Adapters", Category, Name]
    case parts do
      ["PrismaticOsintSources", "Adapters", category_str | _rest] ->
        case Map.get(@category_mapping, category_str) do
          nil -> :skip
          category -> {:ok, category}
        end

      _ ->
        :skip
    end
  end

  @spec derive_registry_key([String.t()], atom()) :: String.t()
  defp derive_registry_key(parts, category) do
    adapter_name =
      parts
      |> Enum.drop(3)
      |> Enum.join(".")
      |> Macro.underscore()
      |> String.replace("/", "_")

    "#{category}_#{adapter_name}"
  end

  @spec mix_task_module?(String.t()) :: boolean()
  defp mix_task_module?(mod_string) do
    String.contains?(mod_string, "Mix.Tasks")
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_hydra, :adapter_registry, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
