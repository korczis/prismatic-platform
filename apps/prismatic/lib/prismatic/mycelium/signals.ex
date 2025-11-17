defmodule Prismatic.Mycelium.Signals do
  @moduledoc """
  Mycelial Chemical Signaling System - Digital implementation of biological signal propagation.

  Provides sophisticated chemical-inspired messaging for coordination across the network,
  implementing biological principles like:
  - Signal amplification and decay
  - Multi-hop propagation with diffusion
  - Signal interference and reinforcement patterns
  - Concentration gradients and pressure-based routing
  - Adaptive signal pathways with learning

  ## Signal Types

  ### Resource Signals
  - `nutrient_abundant`: High MCP throughput, low agent load
  - `nutrient_scarce`: Resource contention, high demand
  - `nutrient_flow`: Data actively moving through network

  ### Coordination Signals
  - `assembly_call`: Multi-agent coordination needed
  - `dispersal_signal`: Reduce clustering, spread load
  - `priority_boost`: Critical task requires immediate attention

  ### Health Signals
  - `pathway_blocked`: MCP channel or blackboard issue
  - `growth_opportunity`: New problem domain detected
  - `network_stress`: System approaching limits

  ### Investigation Coordination Signals (NEW)
  - `investigation_init`: New investigation started (run_id, case_id, priority)
  - `agent_required`: Specific agent capability needed (capability, case_id, priority)
  - `data_discovered`: New intelligence found (artifact_type, run_id, agent_id)
  - `correlation_found`: Cross-entity relationship discovered (entities, confidence, run_id)
  - `investigation_complete`: Investigation finished (run_id, case_id, report_id)

  ## Usage

      # Emit high-priority assembly signal
      Signals.emit(:assembly_call, :critical, %{
        task: "complex_osint_investigation",
        required_agents: ["osint_specialist", "graph_analyst"],
        deadline: DateTime.add(DateTime.utc_now(), 300, :second)
      })

      # Check signal concentration at location
      {:ok, concentration} = Signals.get_concentration(:nutrient_flow, "mcp_channel_1")

      # Get signal gradients for routing decisions
      {:ok, gradients} = Signals.get_gradients(:assembly_call, current_location)
  """

  use GenServer
  require Logger

  @signal_types %{
    # Resource availability (Green spectrum)
    nutrient_abundant: %{color: :green, decay_rate: 0.1, propagation_speed: 1.0},
    nutrient_scarce: %{color: :red, decay_rate: 0.05, propagation_speed: 0.8},
    nutrient_flow: %{color: :blue, decay_rate: 0.2, propagation_speed: 1.2},

    # Coordination signals (Yellow/Purple spectrum)
    assembly_call: %{color: :yellow, decay_rate: 0.3, propagation_speed: 0.9},
    dispersal_signal: %{color: :purple, decay_rate: 0.15, propagation_speed: 1.0},
    priority_boost: %{color: :orange, decay_rate: 0.4, propagation_speed: 1.5},

    # Network health (Brown/Cyan/Magenta)
    pathway_blocked: %{color: :brown, decay_rate: 0.05, propagation_speed: 0.7},
    growth_opportunity: %{color: :cyan, decay_rate: 0.25, propagation_speed: 1.1},
    network_stress: %{color: :magenta, decay_rate: 0.1, propagation_speed: 1.3},

    # Investigation coordination signals (NEW - Violet/Teal/Gold spectrum)
    investigation_init: %{color: :violet, decay_rate: 0.2, propagation_speed: 1.4},
    agent_required: %{color: :teal, decay_rate: 0.35, propagation_speed: 1.6},
    data_discovered: %{color: :gold, decay_rate: 0.25, propagation_speed: 1.3},
    correlation_found: %{color: :amber, decay_rate: 0.3, propagation_speed: 1.5},
    investigation_complete: %{color: :silver, decay_rate: 0.15, propagation_speed: 1.0}
  }

  @strength_levels %{
    subtle: 0.1,
    moderate: 0.5,
    strong: 0.8,
    critical: 1.0
  }

  @propagation_matrix %{
    # Network topology for signal propagation
    # Each node can propagate to connected nodes with different efficiencies
    mcp_channels: [
      "context7", "filesystem", "github", "postgres", "memory", "prismatic-mcp"
    ],
    blackboard_frames: [
      "agents", "tasks", "workflows", "coordination", "mycelium_signals",
      "investigations", "epistemic_runs", "ir_results"
    ],
    agent_clusters: [
      "intelligence_agents", "development_agents", "coordination_agents",
      "osint_agents", "analysis_agents", "report_agents"
    ]
  }

  ## Client API

  @doc "Start the signal propagation system"
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Emit a chemical signal into the network"
  @spec emit(atom(), atom(), map()) :: :ok | {:error, term()}
  def emit(signal_type, strength, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:emit_signal, signal_type, strength, metadata})
  end

  @doc "Get signal concentration at a specific location"
  @spec get_concentration(atom(), String.t()) :: {:ok, float()} | {:error, term()}
  def get_concentration(signal_type, location) do
    GenServer.call(__MODULE__, {:get_concentration, signal_type, location})
  end

  @doc "Get signal gradients for routing decisions"
  @spec get_gradients(atom(), String.t()) :: {:ok, map()} | {:error, term()}
  def get_gradients(signal_type, location) do
    GenServer.call(__MODULE__, {:get_gradients, signal_type, location})
  end

  @doc "Get all active signals in the network"
  @spec get_active_signals() :: {:ok, [map()]} | {:error, term()}
  def get_active_signals do
    GenServer.call(__MODULE__, :get_active_signals)
  end

  @doc "Clear expired or weak signals"
  @spec cleanup_signals() :: :ok
  def cleanup_signals do
    GenServer.cast(__MODULE__, :cleanup_signals)
  end

  ## GenServer Implementation

  @impl true
  def init(opts) do
    signal_network_id = "signals_#{:rand.uniform(100_000)}"

    state = %{
      network_id: signal_network_id,
      active_signals: %{},
      signal_concentrations: initialize_concentration_map(),
      propagation_paths: initialize_propagation_paths(),
      signal_history: [],
      decay_scheduler: nil,
      propagation_scheduler: nil,
      metrics: %{
        signals_emitted: 0,
        signals_propagated: 0,
        signals_decayed: 0,
        average_propagation_time: 0.0
      }
    }

    # Start periodic signal processing
    {:ok, decay_timer} = :timer.send_interval(1_000, self(), :decay_signals)
    {:ok, propagation_timer} = :timer.send_interval(500, self(), :propagate_signals)

    Logger.info("🔬 Chemical Signal Network initialized: #{signal_network_id}")

    {:ok, %{state |
      decay_scheduler: decay_timer,
      propagation_scheduler: propagation_timer
    }}
  end

  @impl true
  def handle_cast({:emit_signal, signal_type, strength, metadata}, state) do
    if valid_signal?(signal_type, strength) do
      signal = create_signal(signal_type, strength, metadata, state.network_id)
      new_state = add_signal_to_network(state, signal)

      Logger.debug("🔬 Signal emitted: #{signal_type} (strength: #{strength})")

      {:noreply, new_state}
    else
      Logger.warning("🔬 Invalid signal parameters: #{signal_type}, #{strength}")
      {:noreply, state}
    end
  end

  @impl true
  def handle_cast(:cleanup_signals, state) do
    new_state = perform_signal_cleanup(state)
    Logger.debug("🔬 Signal cleanup performed")
    {:noreply, new_state}
  end

  @impl true
  def handle_call({:get_concentration, signal_type, location}, _from, state) do
    concentration = calculate_signal_concentration(state, signal_type, location)
    {:reply, {:ok, concentration}, state}
  end

  @impl true
  def handle_call({:get_gradients, signal_type, location}, _from, state) do
    gradients = calculate_signal_gradients(state, signal_type, location)
    {:reply, {:ok, gradients}, state}
  end

  @impl true
  def handle_call(:get_active_signals, _from, state) do
    signals = format_active_signals(state.active_signals)
    {:reply, {:ok, signals}, state}
  end

  @impl true
  def handle_info(:decay_signals, state) do
    new_state = apply_signal_decay(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:propagate_signals, state) do
    new_state = propagate_all_signals(state)
    {:noreply, new_state}
  end

  @impl true
  def terminate(_reason, state) do
    if state.decay_scheduler do
      :timer.cancel(state.decay_scheduler)
    end
    if state.propagation_scheduler do
      :timer.cancel(state.propagation_scheduler)
    end
    :ok
  end

  ## Signal Processing Functions

  defp create_signal(signal_type, strength_level, metadata, network_id) do
    signal_config = @signal_types[signal_type]
    strength_value = @strength_levels[strength_level]

    %{
      id: generate_signal_id(),
      type: signal_type,
      color: signal_config.color,
      strength: strength_value,
      initial_strength: strength_value,
      decay_rate: signal_config.decay_rate,
      propagation_speed: signal_config.propagation_speed,
      metadata: metadata,
      origin: determine_signal_origin(metadata),
      created_at: DateTime.utc_now(),
      last_propagation: DateTime.utc_now(),
      propagation_count: 0,
      network_id: network_id,
      concentrations: %{}  # Location -> concentration mapping
    }
  end

  defp add_signal_to_network(state, signal) do
    # Add signal to active signals
    new_active_signals = Map.put(state.active_signals, signal.id, signal)

    # Initialize signal concentration at origin
    origin_concentration = signal.strength
    new_concentrations = put_in(
      state.signal_concentrations,
      [signal.type, signal.origin],
      origin_concentration
    )

    # Update metrics
    new_metrics = Map.update!(state.metrics, :signals_emitted, &(&1 + 1))

    %{state |
      active_signals: new_active_signals,
      signal_concentrations: new_concentrations,
      metrics: new_metrics
    }
  end

  defp apply_signal_decay(state) do
    {updated_signals, decayed_count} =
      state.active_signals
      |> Enum.reduce({%{}, 0}, fn {signal_id, signal}, {acc_signals, decay_count} ->
        updated_signal = decay_signal(signal)

        if updated_signal.strength > 0.01 do
          {Map.put(acc_signals, signal_id, updated_signal), decay_count}
        else
          {acc_signals, decay_count + 1}
        end
      end)

    # Update concentration map based on decayed signals
    new_concentrations = update_concentrations_from_signals(
      state.signal_concentrations,
      updated_signals
    )

    # Update metrics
    new_metrics = Map.update!(state.metrics, :signals_decayed, &(&1 + decayed_count))

    %{state |
      active_signals: updated_signals,
      signal_concentrations: new_concentrations,
      metrics: new_metrics
    }
  end

  defp decay_signal(signal) do
    time_elapsed = DateTime.diff(DateTime.utc_now(), signal.last_propagation, :millisecond) / 1000.0
    decay_factor = :math.exp(-signal.decay_rate * time_elapsed)
    new_strength = signal.strength * decay_factor

    %{signal | strength: new_strength}
  end

  defp propagate_all_signals(state) do
    {updated_signals, propagation_count} =
      state.active_signals
      |> Enum.reduce({%{}, 0}, fn {signal_id, signal}, {acc_signals, prop_count} ->
        if should_propagate?(signal) do
          updated_signal = propagate_signal(signal, state.propagation_paths)
          {Map.put(acc_signals, signal_id, updated_signal), prop_count + 1}
        else
          {Map.put(acc_signals, signal_id, signal), prop_count}
        end
      end)

    # Update concentration map based on propagated signals
    new_concentrations = update_concentrations_from_signals(
      state.signal_concentrations,
      updated_signals
    )

    # Update metrics
    new_metrics = Map.update!(state.metrics, :signals_propagated, &(&1 + propagation_count))

    %{state |
      active_signals: updated_signals,
      signal_concentrations: new_concentrations,
      metrics: new_metrics
    }
  end

  defp should_propagate?(signal) do
    time_since_last = DateTime.diff(DateTime.utc_now(), signal.last_propagation, :millisecond)
    propagation_interval = 1000 / signal.propagation_speed  # milliseconds

    time_since_last >= propagation_interval and signal.strength > 0.1
  end

  defp propagate_signal(signal, propagation_paths) do
    current_locations = Map.keys(signal.concentrations)

    new_concentrations =
      current_locations
      |> Enum.reduce(signal.concentrations, fn location, acc_concentrations ->
        propagate_from_location(signal, location, acc_concentrations, propagation_paths)
      end)

    %{signal |
      concentrations: new_concentrations,
      last_propagation: DateTime.utc_now(),
      propagation_count: signal.propagation_count + 1
    }
  end

  defp propagate_from_location(signal, location, concentrations, propagation_paths) do
    current_concentration = Map.get(concentrations, location, 0.0)
    connected_locations = get_connected_locations(location, propagation_paths)

    connected_locations
    |> Enum.reduce(concentrations, fn target_location, acc_concentrations ->
      # Calculate concentration transfer based on gradient and distance
      transfer_efficiency = calculate_transfer_efficiency(location, target_location)
      transferred_concentration = current_concentration * transfer_efficiency * 0.1  # 10% transfer rate

      Map.update(acc_concentrations, target_location, transferred_concentration, fn existing ->
        existing + transferred_concentration
      end)
    end)
  end

  ## Helper Functions

  defp initialize_concentration_map do
    @signal_types
    |> Map.keys()
    |> Enum.reduce(%{}, fn signal_type, acc ->
      Map.put(acc, signal_type, %{})
    end)
  end

  defp initialize_propagation_paths do
    %{
      # MCP server connections
      "context7" => ["filesystem", "github", "prismatic-mcp"],
      "filesystem" => ["context7", "github", "memory"],
      "github" => ["context7", "filesystem", "postgres"],
      "postgres" => ["github", "memory", "prismatic-mcp"],
      "memory" => ["filesystem", "postgres", "prismatic-mcp"],
      "prismatic-mcp" => ["context7", "postgres", "memory"],

      # Blackboard frame connections
      "agents" => ["tasks", "coordination", "mycelium_signals"],
      "tasks" => ["agents", "workflows", "coordination"],
      "workflows" => ["tasks", "coordination", "mycelium_signals"],
      "coordination" => ["agents", "tasks", "workflows", "mycelium_signals"],
      "mycelium_signals" => ["agents", "workflows", "coordination"],

      # Investigation blackboard frames (NEW)
      "investigations" => ["epistemic_runs", "agents", "coordination"],
      "epistemic_runs" => ["investigations", "ir_results", "agents"],
      "ir_results" => ["epistemic_runs", "agents", "mycelium_signals"],

      # Agent cluster connections
      "intelligence_agents" => ["development_agents", "coordination_agents"],
      "development_agents" => ["intelligence_agents", "coordination_agents"],
      "coordination_agents" => ["intelligence_agents", "development_agents"],

      # Investigation agent clusters (NEW)
      "osint_agents" => ["analysis_agents", "coordination_agents", "intelligence_agents"],
      "analysis_agents" => ["osint_agents", "report_agents", "intelligence_agents"],
      "report_agents" => ["analysis_agents", "coordination_agents"]
    }
  end

  defp valid_signal?(signal_type, strength) do
    Map.has_key?(@signal_types, signal_type) and Map.has_key?(@strength_levels, strength)
  end

  defp generate_signal_id do
    "signal_#{:rand.uniform(1_000_000)}_#{DateTime.utc_now() |> DateTime.to_unix(:millisecond)}"
  end

  defp determine_signal_origin(metadata) do
    cond do
      Map.has_key?(metadata, :mcp_server) -> metadata.mcp_server
      Map.has_key?(metadata, :agent_id) -> "agent_cluster_#{metadata.agent_id}"
      Map.has_key?(metadata, :frame) -> metadata.frame
      true -> "network_general"
    end
  end

  defp calculate_signal_concentration(state, signal_type, location) do
    state.signal_concentrations
    |> Map.get(signal_type, %{})
    |> Map.get(location, 0.0)
  end

  defp calculate_signal_gradients(state, signal_type, location) do
    concentrations = Map.get(state.signal_concentrations, signal_type, %{})
    current_concentration = Map.get(concentrations, location, 0.0)

    connected_locations = get_connected_locations(location, state.propagation_paths)

    gradients =
      connected_locations
      |> Enum.reduce(%{}, fn target_location, acc ->
        target_concentration = Map.get(concentrations, target_location, 0.0)
        gradient = target_concentration - current_concentration
        Map.put(acc, target_location, gradient)
      end)

    %{
      current_location: location,
      current_concentration: current_concentration,
      gradients: gradients,
      strongest_gradient: find_strongest_gradient(gradients)
    }
  end

  defp get_connected_locations(location, propagation_paths) do
    Map.get(propagation_paths, location, [])
  end

  defp calculate_transfer_efficiency(_source, _target) do
    # Simplified efficiency calculation
    # In reality, this could consider distance, pathway quality, etc.
    0.7
  end

  defp find_strongest_gradient(gradients) do
    case Enum.max_by(gradients, fn {_location, gradient} -> abs(gradient) end, fn -> nil end) do
      nil -> nil
      {location, gradient} -> %{location: location, gradient: gradient}
    end
  end

  defp format_active_signals(active_signals) do
    active_signals
    |> Map.values()
    |> Enum.map(fn signal ->
      %{
        id: signal.id,
        type: signal.type,
        color: signal.color,
        strength: signal.strength,
        initial_strength: signal.initial_strength,
        age_seconds: DateTime.diff(DateTime.utc_now(), signal.created_at, :second),
        propagation_count: signal.propagation_count,
        concentration_locations: Map.keys(signal.concentrations),
        metadata: signal.metadata
      }
    end)
  end

  defp update_concentrations_from_signals(concentration_map, signals) do
    signals
    |> Map.values()
    |> Enum.reduce(concentration_map, fn signal, acc_map ->
      put_in(acc_map, [signal.type], signal.concentrations)
    end)
  end

  defp perform_signal_cleanup(state) do
    # Remove very weak signals and old concentrations
    {clean_signals, removed_count} =
      state.active_signals
      |> Enum.reduce({%{}, 0}, fn {signal_id, signal}, {acc_signals, removed} ->
        if signal.strength > 0.01 and
           DateTime.diff(DateTime.utc_now(), signal.created_at, :second) < 300 do
          {Map.put(acc_signals, signal_id, signal), removed}
        else
          {acc_signals, removed + 1}
        end
      end)

    Logger.debug("🔬 Cleaned up #{removed_count} expired/weak signals")

    %{state | active_signals: clean_signals}
  end
end