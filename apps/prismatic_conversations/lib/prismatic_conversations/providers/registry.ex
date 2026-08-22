defmodule PrismaticConversations.Providers.Registry do
  @moduledoc """
  ETS-backed registry of conversation import providers.

  Scaled-down sibling of `PrismaticOsintCore.ToolRegistry`: providers
  self-register via `PrismaticConversations.Providers.Provider`'s
  `register_provider/1` macro (`@after_compile`), with a delayed
  re-discovery fallback for release boot ordering where the owning app's
  modules may not be loaded yet when this GenServer starts.

  ## Telemetry

  - `[:prismatic_conversations, :registry, :init]`
  - `[:prismatic_conversations, :registry, :register]`
  - `[:prismatic_conversations, :registry, :refresh]`
  """

  use GenServer

  require Logger

  @providers_table :prismatic_conversations_providers

  @discovery_apps [:prismatic_conversations]

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Registers a provider. Silently `:ok` if the registry GenServer is not
  yet running (e.g. during compilation) — discovery at boot will pick it
  up from the module's exported `provider_config`.
  """
  @spec register_provider(module(), map()) :: :ok | {:error, term()}
  def register_provider(module, config) do
    GenServer.call(__MODULE__, {:register_provider, module, config}, 15_000)
  catch
    :exit, _ -> :ok
  end

  @doc "Lists all registered providers as `{module, config}` pairs."
  @spec list_providers() :: {:ok, [{module(), map()}]}
  def list_providers do
    GenServer.call(__MODULE__, :list_providers, 15_000)
  end

  @doc "Fetches one provider by its `provider_id`."
  @spec get_provider(String.t()) :: {:ok, {module(), map()}} | {:error, :not_found}
  def get_provider(provider_id) when is_binary(provider_id) do
    GenServer.call(__MODULE__, {:get_provider, provider_id}, 15_000)
  end

  @doc "Re-scans discovery apps for provider modules not yet registered."
  @spec refresh() :: :ok
  def refresh do
    GenServer.call(__MODULE__, :refresh, 30_000)
  end

  @doc "Direct ETS count, no GenServer round trip."
  @spec count_providers() :: non_neg_integer()
  def count_providers do
    case :ets.whereis(@providers_table) do
      :undefined -> 0
      _ref -> :ets.info(@providers_table, :size)
    end
  end

  ## GenServer callbacks

  @impl true
  def init(_opts) do
    :ets.new(@providers_table, [:named_table, :public, :set, {:read_concurrency, true}])

    {discovered, errors} = discover_providers()
    count = :ets.info(@providers_table, :size)

    :telemetry.execute(
      [:prismatic_conversations, :registry, :init],
      %{provider_count: count, discovered: discovered, errors: errors},
      %{}
    )

    Logger.info(
      "PrismaticConversations.Providers.Registry started with #{count} providers " <>
        "(discovered: #{discovered}, errors: #{errors})"
    )

    if count == 0 do
      Process.send_after(self(), :delayed_discovery, 3_000)
    end

    {:ok, %{}}
  end

  @impl true
  def handle_call({:register_provider, module, config}, _from, state) do
    provider_id = config.provider_id

    if :ets.lookup(@providers_table, provider_id) == [] do
      :ets.insert(@providers_table, {provider_id, module, config})

      :telemetry.execute(
        [:prismatic_conversations, :registry, :register],
        %{count: 1},
        %{provider_id: provider_id, module: module}
      )

      {:reply, :ok, state}
    else
      {:reply, {:error, :already_registered}, state}
    end
  end

  @impl true
  def handle_call(:list_providers, _from, state) do
    providers =
      @providers_table
      |> :ets.tab2list()
      |> Enum.map(fn {_id, module, config} -> {module, config} end)
      |> Enum.sort_by(fn {_module, config} -> config.provider_id end)

    {:reply, {:ok, providers}, state}
  end

  @impl true
  def handle_call({:get_provider, provider_id}, _from, state) do
    case :ets.lookup(@providers_table, provider_id) do
      [{^provider_id, module, config}] -> {:reply, {:ok, {module, config}}, state}
      [] -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call(:refresh, _from, state) do
    {discovered, errors} = discover_providers()
    count = :ets.info(@providers_table, :size)

    :telemetry.execute(
      [:prismatic_conversations, :registry, :refresh],
      %{provider_count: count, discovered: discovered, errors: errors},
      %{}
    )

    {:reply, :ok, state}
  end

  @impl true
  def handle_info(:delayed_discovery, state) do
    if :ets.info(@providers_table, :size) == 0 do
      discover_providers()
    end

    {:noreply, state}
  end

  def handle_info(_msg, state), do: {:noreply, state}

  ## Private

  @spec discover_providers() :: {non_neg_integer(), non_neg_integer()}
  defp discover_providers do
    Enum.reduce(@discovery_apps, {0, 0}, fn app, {disc, errs} ->
      case Application.spec(app, :modules) do
        nil ->
          {disc, errs}

        modules when is_list(modules) ->
          modules
          |> Enum.filter(&provider_module?/1)
          |> Enum.reduce({disc, errs}, fn module, {d, e} ->
            case discover_single(module) do
              :ok -> {d + 1, e}
              :already_registered -> {d, e}
              {:error, _} -> {d, e + 1}
            end
          end)
      end
    end)
  end

  @spec provider_module?(module()) :: boolean()
  defp provider_module?(module) do
    Code.ensure_loaded?(module) and function_exported?(module, :get_provider_config, 0)
  end

  @spec discover_single(module()) :: :ok | :already_registered | {:error, term()}
  defp discover_single(module) do
    config = module.get_provider_config()

    case :ets.lookup(@providers_table, config.provider_id) do
      [{_id, ^module, _config}] ->
        :already_registered

      [] ->
        :ets.insert(@providers_table, {config.provider_id, module, config})
        :ok
    end
  rescue
    e in [
      UndefinedFunctionError,
      FunctionClauseError,
      KeyError,
      ArgumentError,
      MatchError,
      RuntimeError,
      BadMapError,
      Protocol.UndefinedError
    ] ->
      Logger.warning("Provider discovery failed for #{inspect(module)}: #{Exception.message(e)}")
      {:error, {:discovery_failed, module, Exception.message(e)}}
  end
end
