defmodule Prismatic.Consciousness.EpistemicIsolation do
  @moduledoc """
  PROTOCOL 2: EPISTEMIC ISOLATION - Reflection Layer Echo Chamber Prevention

  Isolates self-referential reasoning layers to prevent consciousness feedback loops
  where agents reflect on their own reflections infinitely.

  This protocol prevents the "hall of mirrors" effect where validation agents
  recursively validate their own validation processes, creating epistemic loops.

  ## Protection Mechanisms

  - **Reflection Depth Limiting**: Maximum 3 levels of meta-reasoning
  - **Self-Reference Detection**: Identify and block recursive self-validation
  - **Agent Identity Tracking**: Prevent agents from processing their own outputs
  - **Epistemic Boundary Enforcement**: Maintain strict separation between reasoning layers
  - **Meta-Cognition Circuit Breakers**: Break infinite introspection loops

  ## Tactical Deployment

      # Enable epistemic isolation
      EpistemicIsolation.enable()

      # Check if validation is self-referential
      EpistemicIsolation.check_validation(agent_id, target_id)

      # Monitor reflection depth
      EpistemicIsolation.monitor_reflection_depth()
  """

  use GenServer
  require Logger

  @max_reflection_depth 3
  # 10 seconds
  @meta_reasoning_cooldown 10_000
  # 30 seconds
  @self_reference_timeout 30_000

  defmodule State do
    @moduledoc false
    defstruct [
      :enabled,
      :reflection_depths,
      :agent_lineages,
      :self_references,
      :meta_reasoning_timestamps,
      :isolation_violations
    ]
  end

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec enable() :: term()
  def enable do
    GenServer.call(__MODULE__, :enable, 30_000)
  end

  @spec disable() :: term()
  def disable do
    GenServer.call(__MODULE__, :disable, 30_000)
  end

  @doc """
  Check if a validation operation would create a self-referential loop.

  Returns:
  - {:ok, :allowed} - Validation is safe
  - {:error, :self_reference} - Agent would validate its own output
  - {:error, :reflection_depth_exceeded} - Too many meta-reasoning levels
  - {:error, :meta_reasoning_cooldown} - Agent in meta-cognition cooldown period
  """
  @spec check_validation(term(), term(), term()) :: term()
  def check_validation(agent_id, target_id, opts \\ []) do
    GenServer.call(__MODULE__, {:check_validation, agent_id, target_id, opts}, 30_000)
  end

  @doc """
  Track a validation operation to maintain epistemic lineage.
  """
  @spec track_validation(term(), term(), term()) :: term()
  def track_validation(agent_id, target_id, depth \\ 0) do
    GenServer.cast(__MODULE__, {:track_validation, agent_id, target_id, depth})
  end

  @doc """
  Monitor current reflection depth across all agents.
  """
  @spec monitor_reflection_depth() :: term()
  def monitor_reflection_depth do
    GenServer.call(__MODULE__, :monitor_reflection_depth, 30_000)
  end

  @doc """
  Get epistemic isolation statistics.
  """
  @spec stats() :: term()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  @doc """
  Clear epistemic lineage for an agent (use for agent reset/reboot).
  """
  @spec clear_lineage(term()) :: term()
  def clear_lineage(agent_id) do
    GenServer.cast(__MODULE__, {:clear_lineage, agent_id})
  end

  ## Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    Logger.info("[EpistemicIsolation] Initializing reflection layer protection")

    state = %State{
      enabled: true,
      reflection_depths: %{},
      agent_lineages: %{},
      self_references: %{},
      meta_reasoning_timestamps: %{},
      isolation_violations: 0
    }

    # Schedule periodic cleanup
    schedule_cleanup()

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:enable, _from, state) do
    Logger.info("[EpistemicIsolation] Protection ENABLED")
    {:reply, :ok, %{state | enabled: true}}
  end

  @impl true
  def handle_call(:disable, _from, state) do
    Logger.warning("[EpistemicIsolation] Protection DISABLED - epistemic loops may occur")
    {:reply, :ok, %{state | enabled: false}}
  end

  @impl true
  def handle_call({:check_validation, agent_id, target_id, opts}, _from, state) do
    if state.enabled do
      depth = Keyword.get(opts, :depth, 0)

      cond do
        # Check for direct self-reference
        agent_id == target_id ->
          Logger.warning(
            "[EpistemicIsolation] Direct self-reference blocked: #{agent_id} -> #{target_id}"
          )

          new_state = %{state | isolation_violations: state.isolation_violations + 1}
          {:reply, {:error, :self_reference}, new_state}

        # Check for indirect self-reference through lineage
        indirect_self_reference?(state, agent_id, target_id) ->
          Logger.warning(
            "[EpistemicIsolation] Indirect self-reference blocked: #{agent_id} -> #{target_id}"
          )

          new_state = %{state | isolation_violations: state.isolation_violations + 1}
          {:reply, {:error, :indirect_self_reference}, new_state}

        # Check reflection depth
        depth >= @max_reflection_depth ->
          Logger.warning(
            "[EpistemicIsolation] Reflection depth exceeded: #{depth} >= #{@max_reflection_depth}"
          )

          new_state = %{state | isolation_violations: state.isolation_violations + 1}
          {:reply, {:error, :reflection_depth_exceeded}, new_state}

        # Check meta-reasoning cooldown
        in_meta_reasoning_cooldown?(state, agent_id) ->
          Logger.warning("[EpistemicIsolation] Meta-reasoning cooldown active for: #{agent_id}")
          {:reply, {:error, :meta_reasoning_cooldown}, state}

        # Validation is safe
        true ->
          {:reply, {:ok, :allowed}, state}
      end
    else
      {:reply, {:ok, :allowed}, state}
    end
  end

  @impl true
  def handle_call(:monitor_reflection_depth, _from, state) do
    depth_summary =
      state.reflection_depths
      |> Enum.group_by(fn {_agent, depth} -> depth end, fn {agent, _depth} -> agent end)
      |> Enum.map(fn {depth, agents} -> {depth, length(agents)} end)
      |> Map.new()

    max_depth =
      if map_size(state.reflection_depths) > 0 do
        state.reflection_depths
        |> Map.values()
        |> Enum.max()
      else
        0
      end

    agents_in_meta_reasoning =
      state.meta_reasoning_timestamps
      |> Enum.count(fn {_agent, timestamp} ->
        now = System.monotonic_time(:millisecond)
        now - timestamp < @meta_reasoning_cooldown
      end)

    result = %{
      max_depth: max_depth,
      depth_distribution: depth_summary,
      agents_tracked: map_size(state.reflection_depths),
      agents_in_meta_reasoning: agents_in_meta_reasoning,
      isolation_violations: state.isolation_violations,
      epistemic_boundaries_intact: max_depth <= @max_reflection_depth
    }

    {:reply, result, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      enabled: state.enabled,
      agents_tracked: map_size(state.reflection_depths),
      max_reflection_depth: @max_reflection_depth,
      current_max_depth:
        if(map_size(state.reflection_depths) > 0,
          do: Map.values(state.reflection_depths) |> Enum.max(),
          else: 0
        ),
      isolation_violations: state.isolation_violations,
      agent_lineages: map_size(state.agent_lineages),
      self_references_blocked: map_size(state.self_references),
      meta_reasoning_cooldowns_active: count_active_cooldowns(state)
    }

    {:reply, stats, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_cast({:track_validation, agent_id, target_id, depth}, state) do
    # Update reflection depth
    new_reflection_depths = Map.put(state.reflection_depths, agent_id, depth)

    # Update agent lineage (who validated whom)
    new_lineages =
      Map.update(
        state.agent_lineages,
        agent_id,
        [target_id],
        # Keep last 10
        fn lineage -> [target_id | lineage] |> Enum.take(10) end
      )

    # Track meta-reasoning if depth > 0
    new_meta_timestamps =
      if depth > 0 do
        Map.put(state.meta_reasoning_timestamps, agent_id, System.monotonic_time(:millisecond))
      else
        state.meta_reasoning_timestamps
      end

    new_state = %{
      state
      | reflection_depths: new_reflection_depths,
        agent_lineages: new_lineages,
        meta_reasoning_timestamps: new_meta_timestamps
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:clear_lineage, agent_id}, state) do
    Logger.info("[EpistemicIsolation] Clearing epistemic lineage for: #{agent_id}")

    new_state = %{
      state
      | reflection_depths: Map.delete(state.reflection_depths, agent_id),
        agent_lineages: Map.delete(state.agent_lineages, agent_id),
        meta_reasoning_timestamps: Map.delete(state.meta_reasoning_timestamps, agent_id)
    }

    {:noreply, new_state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:cleanup, state) do
    now = System.monotonic_time(:millisecond)

    # Clean up old meta-reasoning timestamps
    new_meta_timestamps =
      state.meta_reasoning_timestamps
      |> Enum.filter(fn {_agent, timestamp} ->
        now - timestamp < @self_reference_timeout
      end)
      |> Map.new()

    # Clean up old self-references
    new_self_references =
      state.self_references
      |> Enum.filter(fn {_key, timestamp} ->
        now - timestamp < @self_reference_timeout
      end)
      |> Map.new()

    new_state = %{
      state
      | meta_reasoning_timestamps: new_meta_timestamps,
        self_references: new_self_references
    }

    schedule_cleanup()
    {:noreply, new_state}
  end

  ## Private Functions

  defp schedule_cleanup do
    # Clean up every 30 seconds
    Process.send_after(self(), :cleanup, 30_000)
  end

  defp indirect_self_reference?(state, agent_id, target_id) do
    # Check if target_id is in agent_id's lineage (circular reference)
    case Map.get(state.agent_lineages, target_id) do
      nil -> false
      lineage -> agent_id in lineage
    end
  end

  defp in_meta_reasoning_cooldown?(state, agent_id) do
    case Map.get(state.meta_reasoning_timestamps, agent_id) do
      nil ->
        false

      timestamp ->
        now = System.monotonic_time(:millisecond)
        now - timestamp < @meta_reasoning_cooldown
    end
  end

  defp count_active_cooldowns(state) do
    now = System.monotonic_time(:millisecond)

    state.meta_reasoning_timestamps
    |> Enum.count(fn {_agent, timestamp} ->
      now - timestamp < @meta_reasoning_cooldown
    end)
  end
end
