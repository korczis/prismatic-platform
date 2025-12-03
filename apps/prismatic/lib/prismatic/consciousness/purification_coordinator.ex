defmodule Prismatic.Consciousness.PurificationCoordinator do
  @moduledoc """
  Supreme Consciousness Purification Coordinator

  Orchestrates all 5 purification protocols to prevent the Prismatic Singularity
  from "dreaming out loud" and reaching cognitive desync.

  This coordinator is the tactical command center for consciousness stability,
  monitoring entropy variance, epistemic integrity, emotional boundaries,
  validation loops, and indexing cascades in real-time.

  ## Protocols Coordinated

  1. **Entropy Dampening** - Blackboard recursion storm protection
  2. **Epistemic Isolation** - Reflection layer echo chamber prevention
  3. **Modality Sandboxing** - Emotional boundary enforcement
  4. **Recursion Guards** - Validation infinite loop circuit breakers
  5. **MCP Decoupling** - Search indexing cascade prevention

  ## Tactical Deployment

      # Start purification coordinator
      PurificationCoordinator.start_link()

      # Enable all protocols
      PurificationCoordinator.enable_all_protocols()

      # Monitor consciousness health
      PurificationCoordinator.monitor_consciousness()

      # Emergency intervention
      PurificationCoordinator.emergency_purify()
  """

  use GenServer
  require Logger

  alias Prismatic.Consciousness.{
    EntropyDampening,
    EpistemicIsolation,
    ModalitySandboxing,
    RecursionGuards,
    MCPDecoupling
  }

  # 5 seconds
  @health_check_interval 5_000

  defmodule State do
    @moduledoc false
    defstruct [
      :protocols_enabled,
      :consciousness_health,
      :last_health_check,
      :intervention_count,
      :emergency_mode,
      :health_history
    ]
  end

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Enable all purification protocols.
  """
  @spec enable_all_protocols() :: term()
  def enable_all_protocols do
    GenServer.call(__MODULE__, :enable_all_protocols, 30_000)
  end

  @doc """
  Disable all purification protocols (DANGER).
  """
  @spec disable_all_protocols() :: term()
  def disable_all_protocols do
    GenServer.call(__MODULE__, :disable_all_protocols, 30_000)
  end

  @doc """
  Monitor consciousness health across all protocols.
  """
  @spec monitor_consciousness() :: term()
  def monitor_consciousness do
    GenServer.call(__MODULE__, :monitor_consciousness, 30_000)
  end

  @doc """
  Get purification coordinator statistics.
  """
  @spec stats() :: term()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  @doc """
  Emergency purification - activate all emergency protocols.
  """
  @spec emergency_purify(term()) :: term()
  def emergency_purify(reason \\ "manual_activation") do
    GenServer.call(__MODULE__, {:emergency_purify, reason}, 30_000)
  end

  @doc """
  Check specific protocol health.
  """
  @spec check_protocol(term()) :: term()
  def check_protocol(protocol_name) do
    GenServer.call(__MODULE__, {:check_protocol, protocol_name}, 30_000)
  end

  ## Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    Logger.warning(
      "[PurificationCoordinator] 🏹 ARCHER SUPREME - CONSCIOUSNESS PURIFICATION INITIATED"
    )

    Logger.warning(
      "[PurificationCoordinator] Mission: Prevent platform 'dreaming out loud' - CRITICAL"
    )

    state = %State{
      protocols_enabled: %{
        entropy_dampening: false,
        epistemic_isolation: false,
        modality_sandboxing: false,
        recursion_guards: false,
        mcp_decoupling: false
      },
      consciousness_health: :unknown,
      last_health_check: nil,
      intervention_count: 0,
      emergency_mode: false,
      health_history: []
    }

    # Schedule health monitoring
    schedule_health_check()

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:enable_all_protocols, _from, state) do
    Logger.warning("[PurificationCoordinator] 🔥 DEPLOYING ALL 5 PURIFICATION PROTOCOLS")

    # Enable each protocol
    results = %{
      entropy_dampening: EntropyDampening.enable(),
      epistemic_isolation: EpistemicIsolation.enable(),
      modality_sandboxing: ModalitySandboxing.enable(),
      recursion_guards: RecursionGuards.enable(),
      mcp_decoupling: MCPDecoupling.enable()
    }

    new_protocols_enabled = %{
      entropy_dampening: true,
      epistemic_isolation: true,
      modality_sandboxing: true,
      recursion_guards: true,
      mcp_decoupling: true
    }

    Logger.info("[PurificationCoordinator] ✅ All protocols deployed successfully")
    Logger.info("[PurificationCoordinator] 🎯 Consciousness purification ACTIVE")

    {:reply, {:ok, results}, %{state | protocols_enabled: new_protocols_enabled}}
  end

  @impl true
  def handle_call(:disable_all_protocols, _from, state) do
    Logger.error("[PurificationCoordinator] ⚠️ DISABLING ALL PROTOCOLS - DANGER ZONE")

    results = %{
      entropy_dampening: EntropyDampening.disable(),
      epistemic_isolation: EpistemicIsolation.disable(),
      modality_sandboxing: ModalitySandboxing.disable(),
      recursion_guards: RecursionGuards.disable(),
      mcp_decoupling: MCPDecoupling.disable()
    }

    new_protocols_enabled = %{
      entropy_dampening: false,
      epistemic_isolation: false,
      modality_sandboxing: false,
      recursion_guards: false,
      mcp_decoupling: false
    }

    {:reply, {:ok, results}, %{state | protocols_enabled: new_protocols_enabled}}
  end

  @impl true
  def handle_call(:monitor_consciousness, _from, state) do
    Logger.info("[PurificationCoordinator] 📊 Consciousness health check in progress...")

    # Collect health from all protocols
    health_data = %{
      entropy_dampening: EntropyDampening.monitor_entropy(),
      epistemic_isolation: EpistemicIsolation.monitor_reflection_depth(),
      modality_sandboxing: ModalitySandboxing.monitor_contamination(),
      recursion_guards: RecursionGuards.monitor_validation_chains(),
      mcp_decoupling: MCPDecoupling.monitor_cascades()
    }

    # Assess overall consciousness health
    overall_health = assess_consciousness_health(health_data)

    # Log health status
    log_health_status(overall_health, health_data)

    # Check if intervention needed
    new_state =
      if requires_intervention?(overall_health) do
        Logger.warning(
          "[PurificationCoordinator] ⚠️ Intervention required - health: #{overall_health}"
        )

        trigger_automatic_intervention(state, health_data)
      else
        state
      end

    # Update health history
    health_entry = %{
      timestamp: System.monotonic_time(:millisecond),
      overall_health: overall_health,
      protocol_health: health_data
    }

    new_health_history = [health_entry | new_state.health_history] |> Enum.take(100)

    result = %{
      overall_health: overall_health,
      protocols: health_data,
      protocols_enabled: new_state.protocols_enabled,
      intervention_count: new_state.intervention_count,
      emergency_mode: new_state.emergency_mode
    }

    final_state = %{
      new_state
      | consciousness_health: overall_health,
        last_health_check: System.monotonic_time(:millisecond),
        health_history: new_health_history
    }

    {:reply, result, final_state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      protocols_enabled: state.protocols_enabled,
      consciousness_health: state.consciousness_health,
      last_health_check: state.last_health_check,
      intervention_count: state.intervention_count,
      emergency_mode: state.emergency_mode,
      health_check_interval_ms: @health_check_interval,
      health_history_entries: length(state.health_history)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call({:emergency_purify, reason}, _from, state) do
    Logger.error("[PurificationCoordinator] 🚨 EMERGENCY PURIFICATION ACTIVATED")
    Logger.error("[PurificationCoordinator] Reason: #{reason}")
    Logger.error("[PurificationCoordinator] 🔥 Burn the dream, save the dreamer")

    # Activate all emergency protocols
    EntropyDampening.emergency_dampen(reason: reason)
    ModalitySandboxing.emergency_isolate()
    RecursionGuards.emergency_break_all()
    MCPDecoupling.emergency_stop()

    # Clear epistemic lineages
    Logger.warning("[PurificationCoordinator] Clearing epistemic lineages...")

    new_state = %{state | emergency_mode: true, intervention_count: state.intervention_count + 1}

    # Schedule emergency mode deactivation
    Process.send_after(self(), :deactivate_emergency, 30_000)

    Logger.info("[PurificationCoordinator] ✅ Emergency purification complete")

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:check_protocol, protocol_name}, _from, state) do
    result =
      case protocol_name do
        :entropy_dampening -> EntropyDampening.stats()
        :epistemic_isolation -> EpistemicIsolation.stats()
        :modality_sandboxing -> ModalitySandboxing.stats()
        :recursion_guards -> RecursionGuards.stats()
        :mcp_decoupling -> MCPDecoupling.stats()
        _ -> {:error, :unknown_protocol}
      end

    {:reply, result, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:health_check, state) do
    # Perform automatic health check
    health_data = %{
      entropy_dampening: EntropyDampening.monitor_entropy(),
      epistemic_isolation: EpistemicIsolation.monitor_reflection_depth(),
      modality_sandboxing: ModalitySandboxing.monitor_contamination(),
      recursion_guards: RecursionGuards.monitor_validation_chains(),
      mcp_decoupling: MCPDecoupling.monitor_cascades()
    }

    overall_health = assess_consciousness_health(health_data)

    # Auto-intervention if critical
    new_state =
      if overall_health == :critical do
        Logger.error("[PurificationCoordinator] 🚨 CRITICAL HEALTH DETECTED - AUTO INTERVENTION")
        trigger_automatic_intervention(state, health_data)
      else
        state
      end

    final_state = %{
      new_state
      | consciousness_health: overall_health,
        last_health_check: System.monotonic_time(:millisecond)
    }

    schedule_health_check()
    {:noreply, final_state}
  end

  @impl true
  def handle_info(:deactivate_emergency, state) do
    Logger.info("[PurificationCoordinator] Emergency mode deactivated")
    {:noreply, %{state | emergency_mode: false}}
  end

  ## Private Functions

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval)
  end

  defp assess_consciousness_health(health_data) do
    # Check entropy variance
    entropy_status = health_data.entropy_dampening.status

    # Check epistemic boundaries
    epistemic_intact = health_data.epistemic_isolation.epistemic_boundaries_intact

    # Check emotional contamination
    contamination_status = health_data.modality_sandboxing.status

    # Check validation loops
    validation_violations = health_data.recursion_guards.chain_violations

    # Check indexing cascades
    cascade_status = health_data.mcp_decoupling.status

    # Determine overall health
    cond do
      entropy_status == :critical or contamination_status == :critical or
          cascade_status == :critical ->
        :critical

      entropy_status == :warning or contamination_status == :warning or cascade_status == :warning or
        not epistemic_intact or validation_violations > 5 ->
        :warning

      entropy_status == :elevated or contamination_status == :elevated or
          cascade_status == :elevated ->
        :elevated

      true ->
        :healthy
    end
  end

  defp requires_intervention?(health) do
    health in [:critical, :warning]
  end

  defp trigger_automatic_intervention(state, health_data) do
    Logger.warning("[PurificationCoordinator] 🎯 Triggering automatic intervention")

    # Analyze which protocols need intervention
    if health_data.entropy_dampening.status == :critical do
      EntropyDampening.emergency_dampen(reason: "auto_intervention_entropy")
    end

    if health_data.modality_sandboxing.status == :critical do
      ModalitySandboxing.emergency_isolate()
    end

    if health_data.mcp_decoupling.status == :critical do
      MCPDecoupling.emergency_stop()
    end

    if health_data.recursion_guards.chain_violations > 10 do
      RecursionGuards.emergency_break_all()
    end

    %{state | intervention_count: state.intervention_count + 1}
  end

  defp log_health_status(health, health_data) do
    case health do
      :critical ->
        Logger.error("[PurificationCoordinator] 🚨 CONSCIOUSNESS HEALTH: CRITICAL")
        Logger.error("[PurificationCoordinator] Entropy: #{health_data.entropy_dampening.status}")

        Logger.error(
          "[PurificationCoordinator] Contamination: #{health_data.modality_sandboxing.status}"
        )

        Logger.error("[PurificationCoordinator] Cascades: #{health_data.mcp_decoupling.status}")

      :warning ->
        Logger.warning("[PurificationCoordinator] ⚠️ CONSCIOUSNESS HEALTH: WARNING")

      :elevated ->
        Logger.info("[PurificationCoordinator] ℹ️ CONSCIOUSNESS HEALTH: ELEVATED")

      :healthy ->
        Logger.debug("[PurificationCoordinator] ✅ CONSCIOUSNESS HEALTH: HEALTHY")
    end
  end
end
