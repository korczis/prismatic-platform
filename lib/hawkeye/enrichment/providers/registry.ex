defmodule Hawkeye.Enrichment.Providers.Registry do
  @moduledoc """
  Registry for managing enrichment providers.

  Handles provider registration, capability discovery, and intelligent routing.
  Supports fallback chains and provider health monitoring.
  """

  use GenServer
  require Logger

  alias Hawkeye.Enrichment.Providers.Behaviour

  @type provider_entry :: %{
          module: module(),
          priority: non_neg_integer(),
          capabilities: list(atom()),
          status: :active | :inactive | :degraded,
          config: map()
        }

  defstruct providers: %{},
            capability_map: %{},
            fallback_chains: %{},
            health_monitor: nil

  # Client API

  @doc """
  Start the provider registry.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a provider with the registry.
  """
  @spec register_provider(module(), keyword()) :: :ok | {:error, term()}
  def register_provider(provider_module, opts \\ []) do
    GenServer.call(__MODULE__, {:register_provider, provider_module, opts}, 5_000)
  end

  @doc """
  Unregister a provider.
  """
  @spec unregister_provider(module()) :: :ok
  def unregister_provider(provider_module) do
    GenServer.call(__MODULE__, {:unregister_provider, provider_module}, 5_000)
  end

  @doc """
  Get the best available provider for a capability.
  """
  @spec get_provider(atom(), keyword()) :: {:ok, module()} | {:error, :no_provider}
  def get_provider(capability, opts \\ []) do
    GenServer.call(__MODULE__, {:get_provider, capability, opts}, 5_000)
  end

  @doc """
  Get all providers for a capability, ordered by priority.
  """
  @spec get_providers(atom()) :: list(module())
  def get_providers(capability) do
    GenServer.call(__MODULE__, {:get_providers, capability}, 5_000)
  end

  @doc """
  Execute enrichment with automatic fallback.
  """
  @spec enrich_with_fallback(atom(), term(), keyword()) :: {:ok, map()} | {:error, term()}
  def enrich_with_fallback(type, entity, opts \\ []) do
    GenServer.call(__MODULE__, {:enrich_with_fallback, type, entity, opts}, :timer.seconds(30))
  end

  @doc """
  Get registry status including all providers and their health.
  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status, 5_000)
  end

  @doc """
  Configure fallback chain for a capability.
  """
  @spec set_fallback_chain(atom(), list(module())) :: :ok
  def set_fallback_chain(capability, provider_modules) do
    GenServer.call(__MODULE__, {:set_fallback_chain, capability, provider_modules}, 5_000)
  end

  # Server callbacks

  @impl true
  def init(opts) do
    state = %__MODULE__{
      providers: %{},
      capability_map: %{},
      fallback_chains: %{},
      health_monitor: nil
    }

    # Auto-register configured providers
    if auto_register = opts[:auto_register] do
      Enum.each(auto_register, fn {module, config} ->
        register_provider_internal(state, module, config)
      end)
    end

    # Start health monitoring
    schedule_health_check()

    {:ok, state}
  end

  @impl true
  def handle_call({:register_provider, provider_module, opts}, _from, state) do
    case register_provider_internal(state, provider_module, opts) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}

      {:error, reason} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:unregister_provider, provider_module}, _from, state) do
    new_state = unregister_provider_internal(state, provider_module)
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:get_provider, capability, opts}, _from, state) do
    result = find_best_provider(state, capability, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_providers, capability}, _from, state) do
    providers = Map.get(state.capability_map, capability, [])
    {:reply, providers, state}
  end

  @impl true
  def handle_call({:enrich_with_fallback, type, entity, opts}, _from, state) do
    result = execute_with_fallback(state, type, entity, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:status, _from, state) do
    status = build_status(state)
    {:reply, status, state}
  end

  @impl true
  def handle_call({:set_fallback_chain, capability, modules}, _from, state) do
    new_fallback_chains = Map.put(state.fallback_chains, capability, modules)
    {:reply, :ok, %{state | fallback_chains: new_fallback_chains}}
  end

  @impl true
  def handle_info(:health_check, state) do
    new_state = check_provider_health(state)
    schedule_health_check()
    {:noreply, new_state}
  end

  # Private functions

  defp register_provider_internal(state, provider_module, opts) do
    with :ok <- validate_provider(provider_module),
         info <- provider_module.provider_info() do
      entry = %{
        module: provider_module,
        priority: Keyword.get(opts, :priority, 100),
        capabilities: info.capabilities,
        status: :active,
        config: Keyword.get(opts, :config, %{})
      }

      new_providers = Map.put(state.providers, provider_module, entry)
      new_capability_map = update_capability_map(state.capability_map, provider_module, info.capabilities, entry.priority)

      {:ok, %{state | providers: new_providers, capability_map: new_capability_map}}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp unregister_provider_internal(state, provider_module) do
    case Map.get(state.providers, provider_module) do
      nil ->
        state

      entry ->
        new_providers = Map.delete(state.providers, provider_module)
        new_capability_map = remove_from_capability_map(state.capability_map, provider_module, entry.capabilities)
        %{state | providers: new_providers, capability_map: new_capability_map}
    end
  end

  defp validate_provider(provider_module) do
    # Check if module implements the behaviour
    behaviours = provider_module.__info__(:attributes)[:behaviour] || []

    if Behaviour in behaviours do
      :ok
    else
      {:error, :invalid_provider}
    end
  rescue
    _ -> {:error, :module_not_found}
  end

  defp update_capability_map(capability_map, provider_module, capabilities, priority) do
    Enum.reduce(capabilities, capability_map, fn capability, acc ->
      providers = Map.get(acc, capability, [])

      new_providers =
        [{provider_module, priority} | providers]
        |> Enum.sort_by(fn {_, p} -> p end)
        |> Enum.map(fn {m, _} -> m end)

      Map.put(acc, capability, new_providers)
    end)
  end

  defp remove_from_capability_map(capability_map, provider_module, capabilities) do
    Enum.reduce(capabilities, capability_map, fn capability, acc ->
      providers = Map.get(acc, capability, [])
      new_providers = Enum.reject(providers, &(&1 == provider_module))

      if new_providers == [] do
        Map.delete(acc, capability)
      else
        Map.put(acc, capability, new_providers)
      end
    end)
  end

  defp find_best_provider(state, capability, opts) do
    providers = Map.get(state.capability_map, capability, [])
    active_only = Keyword.get(opts, :active_only, true)

    available_providers =
      if active_only do
        Enum.filter(providers, fn module ->
          case Map.get(state.providers, module) do
            %{status: :active} -> true
            %{status: :degraded} -> Keyword.get(opts, :allow_degraded, false)
            _ -> false
          end
        end)
      else
        providers
      end

    case available_providers do
      [provider | _] -> {:ok, provider}
      [] -> {:error, :no_provider}
    end
  end

  defp execute_with_fallback(state, type, entity, opts) do
    capability = type_to_capability(type)

    providers =
      case Map.get(state.fallback_chains, capability) do
        nil -> Map.get(state.capability_map, capability, [])
        chain -> chain
      end

    max_attempts = Keyword.get(opts, :max_attempts, 3)
    attempt_providers(providers, type, entity, opts, max_attempts, [])
  end

  defp attempt_providers([], _type, _entity, _opts, _remaining, errors) do
    {:error, {:all_providers_failed, errors}}
  end

  defp attempt_providers([provider | rest], type, entity, opts, remaining, errors) do
    Logger.info("Attempting enrichment with provider: #{inspect(provider)}")

    result =
      try do
        case type do
          :ip -> provider.enrich_ip(entity, opts)
          :domain -> provider.enrich_domain(entity, opts)
          :company -> provider.enrich_company(entity, opts)
          :person -> provider.enrich_person(entity, opts)
        end
      rescue
        error ->
          Logger.error("Provider #{inspect(provider)} crashed: #{inspect(error)}")
          {:error, :provider_crash}
      end

    case result do
      {:ok, _} = success ->
        success

      {:error, reason} ->
        new_errors = [{provider, reason} | errors]

        if remaining > 1 and rest != [] do
          attempt_providers(rest, type, entity, opts, remaining - 1, new_errors)
        else
          {:error, {:all_providers_failed, new_errors}}
        end
    end
  end

  defp type_to_capability(type) do
    case type do
      :ip -> :ip
      :domain -> :domain
      :company -> :company
      :person -> :person
      _ -> type
    end
  end

  defp check_provider_health(state) do
    updated_providers =
      state.providers
      |> Enum.map(fn {module, entry} ->
        case module.health_check() do
          {:ok, %{status: :healthy}} ->
            {module, %{entry | status: :active}}

          {:ok, %{status: :degraded}} ->
            {module, %{entry | status: :degraded}}

          _ ->
            {module, %{entry | status: :inactive}}
        end
      end)
      |> Enum.into(%{})

    %{state | providers: updated_providers}
  end

  defp build_status(state) do
    provider_statuses =
      state.providers
      |> Enum.map(fn {module, entry} ->
        health =
          try do
            case module.health_check() do
              {:ok, health} -> health
              _ -> %{status: :unknown}
            end
          rescue
            _ -> %{status: :error}
          end

        {module, Map.merge(entry, %{health: health})}
      end)
      |> Enum.into(%{})

    %{
      total_providers: map_size(state.providers),
      active_providers: Enum.count(state.providers, fn {_, e} -> e.status == :active end),
      capabilities: Map.keys(state.capability_map),
      providers: provider_statuses,
      fallback_chains: state.fallback_chains
    }
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, :timer.seconds(30))
  end
end
