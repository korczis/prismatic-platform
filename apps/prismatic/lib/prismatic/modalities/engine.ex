defmodule Prismatic.Modalities.Engine do
  @moduledoc """
  Modalities Engine for managing agent psychological and cognitive states.

  The Modalities Engine tracks dynamic state variables (modalities) that represent
  an agent's current cognitive, emotional, and operational state. Unlike static
  traits, modalities change over time and influence agent behavior.

  ## Architecture

  - **GenServer process** - Maintains real-time modality state
  - **ETS storage** - Fast concurrent access to modality values
  - **PubSub events** - Real-time updates via `modalities:*` topics
  - **Blackboard integration** - Shared modality state across agents
  - **Decay system** - Automatic value decay over time

  ## Modality Types

  - **Scalar** - Single numeric values (0.0-1.0 or custom ranges)
  - **Vector** - Multi-dimensional arrays [x, y, z]
  - **Enum** - Discrete categorical values
  - **Boolean** - True/false states

  ## Common Agent Modalities

  - `focus` (scalar 0.0-1.0) - Current attention level
  - `energy` (scalar 0.0-1.0) - Available energy for tasks
  - `stress` (scalar 0.0-1.0) - Current stress level
  - `confidence` (scalar 0.0-1.0) - Confidence in abilities
  - `mood` (enum) - Current emotional state
  - `clarity` (scalar 0.0-1.0) - Clarity of thought

  ## Usage

      # Start the engine
      {:ok, _pid} = Modalities.Engine.start_link([])

      # Register agent modalities
      Modalities.Engine.register_agent("agent-001", [
        %{id: :focus, value: 0.8, decay_rate: 0.01},
        %{id: :energy, value: 1.0, decay_rate: 0.02},
        %{id: :stress, value: 0.3, decay_rate: -0.01}
      ])

      # Update modality
      Modalities.Engine.update_modality("agent-001", :focus, 0.9, %{reason: "task_started"})

      # Get current state
      {:ok, modalities} = Modalities.Engine.get_agent_modalities("agent-001")

      # Subscribe to changes
      Modalities.Engine.subscribe("agent-001", [:focus, :stress])

  ## PubSub Topics

  - `modalities:agent:{agent_id}` - All modality changes for agent
  - `modalities:agent:{agent_id}:{modality}` - Specific modality changes
  - `modalities:system` - System-wide modality events
  """

  use GenServer
  require Logger

  alias Prismatic.Modalities.AgentModality

  @ets_table :modalities_state
  @decay_interval :timer.seconds(5)

  # Client API

  @doc """
  Starts the Modalities Engine GenServer.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Registers modalities for an agent.
  """
  @spec register_agent(String.t(), [AgentModality.t()]) :: :ok
  def register_agent(agent_id, modalities) when is_binary(agent_id) and is_list(modalities) do
    GenServer.call(__MODULE__, {:register_agent, agent_id, modalities}, 30_000)
  end

  @doc """
  Updates a specific modality value for an agent.
  """
  @spec update_modality(String.t(), atom(), number() | any(), map()) :: :ok | {:error, term()}
  def update_modality(agent_id, modality_id, new_value, metadata \\ %{}) do
    GenServer.call(
      __MODULE__,
      {:update_modality, agent_id, modality_id, new_value, metadata},
      30_000
    )
  end

  @doc """
  Gets all modalities for an agent.
  """
  @spec get_agent_modalities(String.t()) :: {:ok, [AgentModality.t()]} | {:error, :not_found}
  def get_agent_modalities(agent_id) do
    case :ets.lookup(@ets_table, {:agent, agent_id}) do
      [{_key, modalities}] -> {:ok, modalities}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Gets a specific modality value for an agent.
  """
  @spec get_modality(String.t(), atom()) :: {:ok, number() | any()} | {:error, :not_found}
  def get_modality(agent_id, modality_id) do
    case get_agent_modalities(agent_id) do
      {:ok, modalities} ->
        case Enum.find(modalities, &(&1.id == modality_id)) do
          nil -> {:error, :not_found}
          modality -> {:ok, modality.value}
        end

      error ->
        error
    end
  end

  @doc """
  Subscribes to modality changes for an agent.
  """
  @spec subscribe(String.t(), [atom()] | :all) :: :ok
  def subscribe(agent_id, modality_ids \\ :all) do
    case modality_ids do
      :all ->
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "modalities:agent:#{agent_id}")

      ids when is_list(ids) ->
        Enum.each(ids, fn modality_id ->
          Phoenix.PubSub.subscribe(
            Prismatic.PubSub,
            "modalities:agent:#{agent_id}:#{modality_id}"
          )
        end)
    end

    :ok
  end

  @doc """
  Unsubscribes from modality changes.
  """
  @spec unsubscribe(String.t(), [atom()] | :all) :: :ok
  def unsubscribe(agent_id, modality_ids \\ :all) do
    case modality_ids do
      :all ->
        Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "modalities:agent:#{agent_id}")

      ids when is_list(ids) ->
        Enum.each(ids, fn modality_id ->
          Phoenix.PubSub.unsubscribe(
            Prismatic.PubSub,
            "modalities:agent:#{agent_id}:#{modality_id}"
          )
        end)
    end

    :ok
  end

  # Server Callbacks

  @impl GenServer
  def init(_opts) do
    # Create ETS table for fast modality access
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    # Schedule periodic decay
    schedule_decay()

    Logger.info("Modalities.Engine started")

    {:ok, %{agents: MapSet.new(), last_decay: DateTime.utc_now() |> DateTime.truncate(:second)}}
  end

  @impl GenServer
  def handle_call({:register_agent, agent_id, modalities}, _from, state) do
    # Validate and normalize modalities
    normalized = Enum.map(modalities, &normalize_modality/1)

    # Store in ETS
    :ets.insert(@ets_table, {{:agent, agent_id}, normalized})

    # Broadcast registration
    broadcast_agent_event(agent_id, :registered, %{modalities: normalized})

    # Update state
    new_state = %{state | agents: MapSet.put(state.agents, agent_id)}

    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call({:update_modality, agent_id, modality_id, new_value, metadata}, _from, state) do
    case :ets.lookup(@ets_table, {:agent, agent_id}) do
      [{_key, modalities}] ->
        # Find and update the modality
        case Enum.find_index(modalities, &(&1.id == modality_id)) do
          nil ->
            {:reply, {:error, :modality_not_found}, state}

          index ->
            old_modality = Enum.at(modalities, index)
            old_value = old_modality.value

            # Update value
            updated_modality = %{
              old_modality
              | value: new_value,
                last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
            }

            updated_modalities = List.replace_at(modalities, index, updated_modality)

            # Store updated modalities
            :ets.insert(@ets_table, {{:agent, agent_id}, updated_modalities})

            # Broadcast change
            broadcast_modality_change(agent_id, modality_id, old_value, new_value, metadata)

            # Update Blackboard
            update_blackboard(agent_id, modality_id, new_value, metadata)

            {:reply, :ok, state}
        end

      [] ->
        {:reply, {:error, :agent_not_found}, state}
    end
  end

  @impl GenServer
  def handle_info(:apply_decay, state) do
    # Apply decay to all agent modalities
    agents = MapSet.to_list(state.agents)

    Enum.each(agents, fn agent_id ->
      apply_agent_decay(agent_id)
    end)

    # Schedule next decay
    schedule_decay()

    {:noreply, %{state | last_decay: DateTime.utc_now() |> DateTime.truncate(:second)}}
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("Modalities.Engine received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private Functions

  defp normalize_modality(modality) when is_map(modality) do
    id = Map.get(modality, :id) || modality["id"]
    value = Map.get(modality, :value) || modality["value"] || 0.0

    %AgentModality{
      id: id,
      value: value,
      decay_rate: Map.get(modality, :decay_rate) || modality["decay_rate"] || 0.0,
      min_value: Map.get(modality, :min_value) || modality["min_value"] || 0.0,
      max_value: Map.get(modality, :max_value) || modality["max_value"] || 1.0,
      layer: Map.get(modality, :layer) || modality["layer"] || :cognitive,
      correlations: Map.get(modality, :correlations) || modality["correlations"] || [],
      allowed_values: Map.get(modality, :allowed_values) || modality["allowed_values"] || nil,
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp apply_agent_decay(agent_id) do
    case :ets.lookup(@ets_table, {:agent, agent_id}) do
      [{_key, modalities}] ->
        updated_modalities =
          Enum.map(modalities, fn modality ->
            apply_decay_to_modality(modality)
          end)

        :ets.insert(@ets_table, {{:agent, agent_id}, updated_modalities})

      [] ->
        :ok
    end
  end

  defp apply_decay_to_modality(%AgentModality{decay_rate: +0.0} = modality), do: modality

  defp apply_decay_to_modality(%AgentModality{} = modality) do
    new_value = modality.value + modality.decay_rate
    clamped_value = clamp(new_value, modality.min_value, modality.max_value)

    %{
      modality
      | value: clamped_value,
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp clamp(value, min, max) do
    value
    |> max(min)
    |> min(max)
  end

  defp broadcast_agent_event(agent_id, event_type, payload) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "modalities:agent:#{agent_id}",
      {:modality_event, event_type, payload}
    )
  end

  defp broadcast_modality_change(agent_id, modality_id, old_value, new_value, metadata) do
    event = %{
      agent_id: agent_id,
      modality_id: modality_id,
      old_value: old_value,
      new_value: new_value,
      metadata: metadata,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Broadcast to agent-specific topic
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "modalities:agent:#{agent_id}",
      {:modality_changed, event}
    )

    # Broadcast to modality-specific topic
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "modalities:agent:#{agent_id}:#{modality_id}",
      {:modality_changed, event}
    )

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :modalities, :changed],
      %{old_value: old_value, new_value: new_value},
      %{agent_id: agent_id, modality_id: modality_id}
    )
  end

  defp update_blackboard(agent_id, modality_id, value, metadata) do
    # Update Blackboard with current modality state
    Prismatic.Blackboard.post_frame(%{
      id: "modality:#{agent_id}:#{modality_id}:#{System.unique_integer([:positive])}",
      type: :event,
      content: %{
        agent_id: agent_id,
        modality_id: modality_id,
        value: value,
        metadata: metadata
      },
      source: "modalities_engine",
      priority: 5
    })
  rescue
    # Blackboard may not be available
    _ -> :ok
  end

  defp schedule_decay do
    Process.send_after(self(), :apply_decay, @decay_interval)
  end
end
