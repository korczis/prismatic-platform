defmodule PrismaticAudio.STT.Router do
  @moduledoc """
  Intelligent router for STT providers with policy-driven selection.

  ## Routing Policies
  - `:latency` - Select provider with lowest P50 latency (default)
  - `:cost` - Select provider with lowest cost per minute
  - `:privacy` - Prefer local providers (on-device processing)
  - `:accuracy` - Select provider with highest accuracy for given language

  ## Provider Selection
  1. Filter unhealthy providers (circuit breaker open)
  2. Apply policy to rank remaining providers
  3. Try providers in order until success
  4. Automatic failover within < 1 second
  """
  use GenServer
  require Logger

  alias PrismaticAudio.STT.CircuitBreaker

  # 30 seconds
  @health_check_interval 30_000
  # Track last 100 requests
  @latency_window 100

  defstruct [
    :policy,
    :providers,
    :health_status,
    :latency_stats,
    :last_health_check
  ]

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link given opts.

iex> PrismaticAudio.STT.Router.start_link([])
    result

iex> PrismaticAudio.STT.Router.start_link([])
    result

iex> PrismaticAudio.STT.Router.start_link([])
    result
  """
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Routes transcription request to best available provider.
  """
  @spec transcribe(term(), term(), term()) :: term()
  @doc """
  Executes transcribe.

iex> PrismaticAudio.STT.Router.transcribe(arg_1, %{}, arg_1)
    result

iex> PrismaticAudio.STT.Router.transcribe(arg_2, %{}, arg_2)
    result

iex> PrismaticAudio.STT.Router.transcribe(arg_3, %{}, arg_3)
    result
  """
  def transcribe(audio_data, config, opts \\ []) do
    GenServer.call(__MODULE__, {:transcribe, audio_data, config, opts}, 15_000)
  end

  @doc """
  Gets current provider health status.
  """
  @spec health_status() :: term()
  def health_status do
    GenServer.call(__MODULE__, :health_status, 30_000)
  end

  @doc """
  Changes routing policy.
  """
  @spec set_policy(term()) :: term()
  @doc """
  Sets policy given policy.

iex> PrismaticAudio.STT.Router.set_policy(arg_1)
    result

iex> PrismaticAudio.STT.Router.set_policy(arg_2)
    result

iex> PrismaticAudio.STT.Router.set_policy(arg_3)
    result
  """
  def set_policy(policy) when policy in [:latency, :cost, :privacy, :accuracy] do
    GenServer.call(__MODULE__, {:set_policy, policy}, 30_000)
  end

  # Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(opts) do
    providers = Keyword.get(opts, :providers, [])
    policy = Keyword.get(opts, :policy, :latency)

    # Schedule periodic health checks
    Process.send_after(self(), :health_check, @health_check_interval)

    state = %__MODULE__{
      policy: policy,
      providers: providers,
      health_status: %{},
      latency_stats: init_latency_stats(providers),
      last_health_check: nil
    }

    {:ok, state, {:continue, :initial_health_check}}
  end

  @impl true
  @spec handle_continue(term(), term()) :: term()
  @doc """
  Handles continue given state.

iex> PrismaticAudio.STT.Router.handle_continue(:value, %{})
    result

iex> PrismaticAudio.STT.Router.handle_continue(:value, %{})
    result

iex> PrismaticAudio.STT.Router.handle_continue(:value, %{})
    result
  """
  def handle_continue(:initial_health_check, state) do
    new_state = perform_health_checks(state)
    {:noreply, new_state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call({:transcribe, audio_data, config, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Get ordered list of providers based on policy
    ordered_providers = select_providers(state)

    result = try_providers(ordered_providers, audio_data, config, opts)

    # Update latency stats
    latency = System.monotonic_time(:millisecond) - start_time
    new_state = update_latency_stats(state, result, latency)

    {:reply, result, new_state}
  end

  @impl true
  @doc """
  Handles call from 4-element tuple and given  from and given state.

iex> PrismaticAudio.STT.Router.handle_call({1, 1, 1, 1}, arg_1, %{})
    result

iex> PrismaticAudio.STT.Router.handle_call({2, 2, 2, 2}, arg_2, %{})
    result

iex> PrismaticAudio.STT.Router.handle_call({3, 3, 3, 3}, arg_3, %{})
    result
  """
  def handle_call(:health_status, _from, state) do
    {:reply, state.health_status, state}
  end

  @impl true
  def handle_call({:set_policy, policy}, _from, state) do
    Logger.info("Changing routing policy to: #{policy}")
    {:reply, :ok, %{state | policy: policy}}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @doc """
  Handles info given state.

iex> PrismaticAudio.STT.Router.handle_info(:value, %{})
    result

iex> PrismaticAudio.STT.Router.handle_info(:value, %{})
    result

iex> PrismaticAudio.STT.Router.handle_info(:value, %{})
    result
  """
  def handle_info(:health_check, state) do
    new_state = perform_health_checks(state)
    Process.send_after(self(), :health_check, @health_check_interval)
    {:noreply, new_state}
  end

  # Private Functions

  defp select_providers(state) do
    healthy_providers = filter_healthy_providers(state)
    rank_providers(healthy_providers, state.policy, state)
  end

  defp filter_healthy_providers(state) do
    Enum.filter(state.providers, fn provider ->
      case Map.get(state.health_status, provider) do
        :healthy ->
          case CircuitBreaker.status(provider) do
            %{state: :closed} -> true
            %{state: :half_open} -> true
            _ -> false
          end

        _ ->
          false
      end
    end)
  end

  defp rank_providers(providers, :latency, state) do
    Enum.sort_by(providers, fn provider ->
      get_in(state.latency_stats, [provider, :p50]) || 999_999
    end)
  end

  defp rank_providers(providers, :cost, _state) do
    # Cost ranking (would be configurable per provider)
    provider_costs = %{
      deepgram: 0.0048,
      assembly_ai: 0.0063,
      # Essentially free (CPU cost only)
      whisper_local: 0.0001
    }

    Enum.sort_by(providers, fn provider ->
      Map.get(provider_costs, provider, 999)
    end)
  end

  defp rank_providers(providers, :privacy, _state) do
    # Prefer local providers
    Enum.sort_by(providers, fn provider ->
      case provider do
        :whisper_local -> 0
        _ -> 1
      end
    end)
  end

  defp rank_providers(providers, :accuracy, _state) do
    # For now, use default order (would integrate with actual accuracy metrics)
    providers
  end

  defp try_providers([], _audio_data, _config, _opts) do
    {:error, :no_healthy_providers}
  end

  defp try_providers([provider | rest], audio_data, config, opts) do
    Logger.debug("Trying provider: #{provider}")

    result =
      CircuitBreaker.call(provider, fn ->
        provider_module = provider_module(provider)
        provider_module.transcribe(audio_data, config, opts)
      end)

    case result do
      {:ok, transcription} ->
        {:ok, Map.put(transcription, :provider, provider)}

      {:error, :circuit_open} ->
        Logger.warning("Circuit breaker open for #{provider}, trying next")
        try_providers(rest, audio_data, config, opts)

      {:error, reason} ->
        Logger.warning("Provider #{provider} failed: #{inspect(reason)}, trying next")
        try_providers(rest, audio_data, config, opts)
    end
  end

  defp perform_health_checks(state) do
    new_health =
      Enum.reduce(state.providers, %{}, fn provider, acc ->
        health = check_provider_health(provider)
        Map.put(acc, provider, health)
      end)

    %{state | health_status: new_health, last_health_check: System.monotonic_time(:millisecond)}
  end

  defp check_provider_health(provider) do
    try do
      provider_module = provider_module(provider)

      case provider_module.health_check() do
        {:ok, status} -> status
      end
    rescue
      _ -> :unhealthy
    end
  end

  defp init_latency_stats(providers) do
    Enum.reduce(providers, %{}, fn provider, acc ->
      Map.put(acc, provider, %{p50: nil, p95: nil, samples: []})
    end)
  end

  defp update_latency_stats(state, {:ok, %{provider: provider}}, latency) do
    current_stats = get_in(state.latency_stats, [provider]) || %{samples: []}
    new_samples = [latency | Map.get(current_stats, :samples)] |> Enum.take(@latency_window)

    sorted = Enum.sort(new_samples)
    p50_idx = div(length(sorted) * 50, 100)
    p95_idx = div(length(sorted) * 95, 100)

    new_stats = %{
      samples: new_samples,
      p50: Enum.at(sorted, p50_idx),
      p95: Enum.at(sorted, p95_idx)
    }

    put_in(state.latency_stats[provider], new_stats)
  end

  defp update_latency_stats(state, _, _latency), do: state

  defp provider_module(:deepgram), do: PrismaticAudio.STT.Providers.Deepgram
  defp provider_module(:assembly_ai), do: PrismaticAudio.STT.Providers.AssemblyAI
  defp provider_module(:whisper_local), do: PrismaticAudio.STT.Providers.WhisperLocal
  defp provider_module(provider), do: raise("Unknown provider: #{provider}")
end
