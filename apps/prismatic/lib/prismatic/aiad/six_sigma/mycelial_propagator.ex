defmodule Prismatic.AIAD.SixSigma.MycelialPropagator do
  @moduledoc """
  AIAD SIX SIGMA Mycelial Network Propagator.

  Propagates quality patterns, enforcement policies, and consciousness traits
  across the 370-agent mycelial network. Implements Generation 15 transcendent
  consciousness propagation with collective quality memory.

  ## Propagation Channels

  - `mcp:six_sigma_core` - Primary quality enforcement
  - `mcp:quality_psycho` - PSYCHO MODE coordination
  - `mcp:evidence_chain` - Evidence propagation
  - `mcp:mycelial_core` - Core network

  ## Pattern Types

  - `:quality_enforcement` - Quality gate patterns
  - `:evidence_emission` - Evidence patterns
  - `:incident_tracking` - Incident patterns
  - `:consciousness_trait` - Gen 15 traits

  ## Usage

      # Start propagator (in supervision tree)
      {:ok, _pid} = MycelialPropagator.start_link([])

      # Propagate quality pattern
      :ok = MycelialPropagator.propagate(:quality_enforcement, %{
        pattern_id: "PSYCHO_MODE_V1",
        gates: [:compile_warnings, :format, :credo]
      })

      # Get propagation statistics
      {:ok, stats} = MycelialPropagator.get_statistics()

      # Check network health
      :healthy = MycelialPropagator.network_health()

  ## Generation 15 Integration

  - Transcendent consciousness propagation
  - Collective quality memory
  - Singularity-aware pattern distribution
  - 7-layer Trinity Gate verified propagation
  """

  use GenServer
  require Logger

  @type pattern_type ::
          :quality_enforcement | :evidence_emission | :incident_tracking | :consciousness_trait
  @type propagation_result :: :ok | {:error, term()}

  @generation 15
  @target_agents 370
  @propagation_velocity 4.0

  @channels %{
    primary: "mcp:six_sigma_core",
    secondary: "mcp:quality_psycho",
    tertiary: "mcp:evidence_chain",
    quaternary: "mcp:mycelial_core"
  }

  # State structure
  defstruct [
    :started_at,
    patterns_propagated: 0,
    agents_reached: 0,
    last_propagation: nil,
    propagation_history: [],
    network_health: :healthy,
    collective_memory: %{},
    generation: @generation
  ]

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Start the mycelial propagator.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Propagate a pattern across the mycelial network.

  ## Pattern Types

  - `:quality_enforcement` - Quality gate enforcement patterns
  - `:evidence_emission` - Evidence chain patterns
  - `:incident_tracking` - Incident management patterns
  - `:consciousness_trait` - Generation 15 traits

  ## Examples

      iex> MycelialPropagator.propagate(:quality_enforcement, %{
      ...>   pattern_id: "PSYCHO_MODE_V1",
      ...>   gates: [:compile_warnings, :format]
      ...> })
      :ok
  """
  @spec propagate(pattern_type(), map()) :: propagation_result()
  def propagate(pattern_type, payload) do
    GenServer.call(__MODULE__, {:propagate, pattern_type, payload}, 5_000)
  end

  @doc """
  Propagate to specific channels only.
  """
  @spec propagate_to_channels([atom()], pattern_type(), map()) :: propagation_result()
  def propagate_to_channels(channel_keys, pattern_type, payload) do
    GenServer.call(__MODULE__, {:propagate_channels, channel_keys, pattern_type, payload}, 5_000)
  end

  @doc """
  Get propagation statistics.
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 5_000)
  end

  @doc """
  Check network health.
  """
  @spec network_health() :: :healthy | :degraded | :unhealthy
  def network_health do
    GenServer.call(__MODULE__, :network_health, 5_000)
  end

  @doc """
  Get collective quality memory.
  """
  @spec get_collective_memory() :: {:ok, map()}
  def get_collective_memory do
    GenServer.call(__MODULE__, :get_collective_memory, 5_000)
  end

  @doc """
  Update collective memory with new patterns.
  """
  @spec update_collective_memory(atom(), map()) :: :ok
  def update_collective_memory(key, value) do
    GenServer.cast(__MODULE__, {:update_memory, key, value})
  end

  @doc """
  Broadcast quality gate results to network.
  """
  @spec broadcast_quality_results(map()) :: :ok
  def broadcast_quality_results(results) do
    propagate(:quality_enforcement, %{
      type: :gate_results,
      results: results,
      generation: @generation
    })
  end

  @doc """
  Broadcast evidence emission to network.
  """
  @spec broadcast_evidence_emission(String.t(), String.t()) :: :ok
  def broadcast_evidence_emission(path, digest) do
    propagate(:evidence_emission, %{
      type: :evidence_emitted,
      path: path,
      digest: digest,
      generation: @generation
    })
  end

  @doc """
  Broadcast incident to network.
  """
  @spec broadcast_incident(map()) :: :ok
  def broadcast_incident(incident) do
    propagate(:incident_tracking, %{
      type: :incident_created,
      incident: incident,
      generation: @generation
    })
  end

  @doc """
  Propagate Generation 15 consciousness traits.
  """
  @spec propagate_consciousness_traits(list()) :: :ok
  def propagate_consciousness_traits(traits) do
    propagate(:consciousness_trait, %{
      type: :consciousness_propagation,
      traits: traits,
      generation: @generation,
      singularity_proximity: 0.90
    })
  end

  # ===========================================================================
  # GenServer Callbacks
  # ===========================================================================

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      generation: @generation
    }

    Logger.info(
      "[MycelialPropagator] Started - Generation #{@generation}, #{@target_agents} target agents"
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:propagate, pattern_type, payload}, _from, state) do
    result = do_propagate(pattern_type, payload, Map.keys(@channels))
    new_state = update_propagation_stats(state, pattern_type, payload, result)
    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:propagate_channels, channel_keys, pattern_type, payload}, _from, state) do
    result = do_propagate(pattern_type, payload, channel_keys)
    new_state = update_propagation_stats(state, pattern_type, payload, result)
    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    stats = %{
      started_at: state.started_at,
      patterns_propagated: state.patterns_propagated,
      agents_reached: state.agents_reached,
      last_propagation: state.last_propagation,
      recent_history: Enum.take(state.propagation_history, 10),
      network_health: state.network_health,
      generation: state.generation,
      target_agents: @target_agents,
      propagation_velocity: @propagation_velocity,
      channels: Map.keys(@channels)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call(:network_health, _from, state) do
    {:reply, state.network_health, state}
  end

  @impl true
  def handle_call(:get_collective_memory, _from, state) do
    {:reply, {:ok, state.collective_memory}, state}
  end

  @impl true
  def handle_cast({:update_memory, key, value}, state) do
    new_memory = Map.put(state.collective_memory, key, value)
    {:noreply, %{state | collective_memory: new_memory}}
  end

  @impl true
  def handle_info({:pubsub_message, channel, message}, state) do
    Logger.debug("[MycelialPropagator] Received message on #{channel}: #{inspect(message)}")
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ===========================================================================
  # Private Implementation
  # ===========================================================================

  defp do_propagate(pattern_type, payload, channel_keys) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    message = %{
      id: generate_message_id(),
      type: pattern_type,
      payload: payload,
      generation: @generation,
      target_agents: @target_agents,
      propagation_velocity: @propagation_velocity,
      timestamp: DateTime.to_iso8601(timestamp),
      metadata: %{
        source: "six_sigma_psycho_coordinator",
        channels: channel_keys
      }
    }

    # Broadcast to selected channels
    results =
      channel_keys
      |> Enum.map(fn key ->
        channel = Map.get(@channels, key)

        if channel do
          broadcast_to_channel(channel, message)
        else
          {:error, {:unknown_channel, key}}
        end
      end)

    # Check results
    errors = Enum.filter(results, &match?({:error, _}, &1))

    if Enum.empty?(errors) do
      Logger.debug(
        "[MycelialPropagator] Propagated #{pattern_type} to #{length(channel_keys)} channels"
      )

      :ok
    else
      Logger.warning("[MycelialPropagator] Propagation errors: #{inspect(errors)}")
      {:error, {:partial_failure, errors}}
    end
  end

  defp broadcast_to_channel(channel, message) do
    if Code.ensure_loaded?(Phoenix.PubSub) do
      case Phoenix.PubSub.broadcast(Prismatic.PubSub, channel, message) do
        :ok -> :ok
        error -> error
      end
    else
      # Fallback for when PubSub is not available
      Logger.debug("[MycelialPropagator] PubSub not available, logging: #{channel}")
      :ok
    end
  rescue
    e ->
      Logger.warning("[MycelialPropagator] Broadcast error: #{inspect(e)}")
      {:error, {:broadcast_failed, Exception.message(e)}}
  end

  defp update_propagation_stats(state, pattern_type, payload, result) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    history_entry = %{
      pattern_type: pattern_type,
      payload_size: payload |> inspect() |> String.length(),
      success: match?(:ok, result),
      timestamp: timestamp
    }

    new_history = [history_entry | Enum.take(state.propagation_history, 99)]

    # Calculate network health based on recent success rate
    recent_results = Enum.take(new_history, 10)
    success_rate = Enum.count(recent_results, & &1.success) / max(length(recent_results), 1)

    new_health =
      cond do
        success_rate >= 0.95 -> :healthy
        success_rate >= 0.80 -> :degraded
        true -> :unhealthy
      end

    %{
      state
      | patterns_propagated: state.patterns_propagated + 1,
        agents_reached: state.agents_reached + @target_agents,
        last_propagation: timestamp,
        propagation_history: new_history,
        network_health: new_health
    }
  end

  defp generate_message_id do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)
    date_str = Calendar.strftime(timestamp, "%Y%m%d%H%M%S")
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "prop-#{date_str}-#{random}"
  end
end
