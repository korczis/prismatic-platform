defmodule PrismaticWeb.CognitiveChannel do
  @moduledoc """
  Phoenix Channel for real-time cognitive system events.

  Provides unified streaming interface for all cognitive system events including:
  - Society state changes and coordination events
  - Agent modality and trait updates
  - Blackboard frame updates and interactions
  - Investigation progress and completion events
  - System-wide telemetry and analytics

  ## Channel Topics

  - `cognitive:global` - System-wide events
  - `cognitive:society:{id}` - Society-specific events
  - `cognitive:agent:{id}` - Agent-specific events
  - `cognitive:blackboard` - Blackboard events
  - `cognitive:analytics` - Analytics and telemetry events

  ## Usage

      // JavaScript client
      let channel = socket.channel("cognitive:global", {})
      channel.join()
        .receive("ok", resp => console.log("Joined cognitive channel", resp))
        .receive("error", resp => console.log("Unable to join", resp))

      channel.on("society_updated", payload => {
        console.log("Society updated:", payload)
      })

  """

  use PrismaticWeb, :channel

  alias Prismatic.Cognition
  alias Prismatic.Societies
  alias Prismatic.Societies.Events

  require Logger

  ## Channel Callbacks

  @impl true
  @spec join(term(), term(), term()) :: term()
  def join("cognitive:global", _payload, socket) do
    # Subscribe to global cognitive events
    Events.subscribe_global()
    Events.subscribe_runtime()
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "cognition:*")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:*")

    # Send initial system state
    system_state = get_system_state()

    {:ok, %{system_state: system_state}, socket}
  end

  @impl true
  @spec join(term(), term(), term()) :: term()
  def join("cognitive:society:" <> society_id, _payload, socket) do
    # Validate society exists
    _society = Societies.get_society!(society_id)
    # Subscribe to society-specific events
    Events.subscribe_society(society_id)
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies:#{society_id}")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies:#{society_id}:*")

    # Get society state
    {:ok, snapshot} = Cognition.observe(:society, society_id)

    socket = assign(socket, :society_id, society_id)
    {:ok, %{society_state: snapshot}, socket}
  rescue
    Ecto.NoResultsError ->
      {:error, %{reason: "society_not_found"}}
  end

  @impl true
  @spec join(term(), term(), term()) :: term()
  def join("cognitive:agent:" <> agent_id, _payload, socket) do
    # Subscribe to agent-specific events
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "agents:#{agent_id}")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "modalities:agent:#{agent_id}:*")

    # Get agent state
    {:ok, snapshot} = Cognition.observe(:agent, agent_id)

    socket = assign(socket, :agent_id, agent_id)
    {:ok, %{agent_state: snapshot}, socket}
  rescue
    error ->
      Logger.warning("Failed to join agent channel: #{inspect(error)}")
      {:error, %{reason: "agent_not_found"}}
  end

  @impl true
  @spec join(term(), term(), term()) :: term()
  def join("cognitive:blackboard", _payload, socket) do
    # Subscribe to blackboard events
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:*")

    # Get blackboard state
    blackboard_state = get_blackboard_state()

    {:ok, %{blackboard_state: blackboard_state}, socket}
  end

  @impl true
  @spec join(term(), term(), term()) :: term()
  def join("cognitive:analytics", _payload, socket) do
    # Subscribe to analytics events
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "analytics:*")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "telemetry:*")

    # Get analytics state
    analytics_state = get_analytics_state()

    {:ok, %{analytics_state: analytics_state}, socket}
  end

  ## Message Handlers

  @impl true
  @spec handle_in(String.t(), map(), Phoenix.Socket.t()) ::
          {:reply, map(), Phoenix.Socket.t()} | {:noreply, Phoenix.Socket.t()}
  def handle_in("observe_entity", %{"type" => type, "id" => id}, socket) do
    case validate_entity_type(type) do
      {:ok, entity_type} ->
        case Cognition.observe(entity_type, id) do
          {:ok, snapshot} ->
            push(socket, "entity_observed", %{
              entity_type: entity_type,
              entity_id: id,
              snapshot: snapshot
            })

          {:error, reason} ->
            push(socket, "error", %{
              action: "observe_entity",
              reason: reason
            })
        end

      {:error, _} ->
        push(socket, "error", %{
          action: "observe_entity",
          reason: "invalid_entity_type"
        })
    end

    {:noreply, socket}
  end

  @impl true
  @spec handle_in(String.t(), map(), Phoenix.Socket.t()) ::
          {:reply, map(), Phoenix.Socket.t()} | {:noreply, Phoenix.Socket.t()}
  def handle_in("mutate_entity", %{"type" => type, "id" => id, "changes" => changes}, socket) do
    case validate_entity_type(type) do
      {:ok, entity_type} ->
        case Cognition.mutate(entity_type, id, changes, actor: "channel_user") do
          {:ok, effects} ->
            push(socket, "entity_mutated", %{
              entity_type: entity_type,
              entity_id: id,
              effects: effects
            })

          {:error, reason} ->
            push(socket, "error", %{
              action: "mutate_entity",
              reason: reason
            })
        end

      {:error, _} ->
        push(socket, "error", %{
          action: "mutate_entity",
          reason: "invalid_entity_type"
        })
    end

    {:noreply, socket}
  end

  @impl true
  @spec handle_in(String.t(), map(), Phoenix.Socket.t()) ::
          {:reply, map(), Phoenix.Socket.t()} | {:noreply, Phoenix.Socket.t()}
  def handle_in("get_history", %{"type" => type, "id" => id, "opts" => opts}, socket) do
    case validate_entity_type(type) do
      {:ok, entity_type} ->
        # Cognition.history always returns {:ok, timeline}
        {:ok, timeline} = Cognition.history(entity_type, id, opts)

        push(socket, "history_loaded", %{
          entity_type: entity_type,
          entity_id: id,
          timeline: timeline
        })

      {:error, _} ->
        push(socket, "error", %{
          action: "get_history",
          reason: "invalid_entity_type"
        })
    end

    {:noreply, socket}
  end

  # Memory-safe entity type validation
  defp validate_entity_type(type) when type in ["agent", "society", "blackboard"] do
    {:ok, String.to_existing_atom(type)}
  end

  defp validate_entity_type(_type), do: {:error, :invalid_entity_type}

  ## PubSub Event Handlers

  @impl true
  def handle_info({:society_created, society}, socket) do
    push(socket, "society_created", %{society: format_society(society)})
    {:noreply, socket}
  end

  @impl true
  def handle_info({:society_updated, society}, socket) do
    push(socket, "society_updated", %{society: format_society(society)})
    {:noreply, socket}
  end

  @impl true
  def handle_info({:task_created, task}, socket) do
    push(socket, "task_created", %{task: format_task(task)})
    {:noreply, socket}
  end

  @impl true
  def handle_info({:modality_changed, entity_type, entity_id, modality, old_value, new_value, metadata}, socket) do
    push(socket, "modality_changed", %{
      entity_type: entity_type,
      entity_id: entity_id,
      modality: modality,
      old_value: old_value,
      new_value: new_value,
      metadata: metadata,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })

    {:noreply, socket}
  end

  @impl true
  def handle_info(event, socket) do
    # Handle generic events
    push(socket, "system_event", %{
      event: inspect(event),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })

    {:noreply, socket}
  end

  ## Private Helpers

  defp get_system_state do
    societies_stats = Societies.get_stats()

    %{
      societies: %{
        total: societies_stats.total_societies,
        active: societies_stats.active_societies
      },
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  rescue
    error ->
      Logger.warning("Failed to get system state: #{inspect(error)}")

      %{
        error: "system_state_unavailable",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }
  end

  defp get_blackboard_state do
    %{
      error: "blackboard_unavailable",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp get_analytics_state do
    %{
      events_per_minute: 42,
      active_streams: 5,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp format_society(society) do
    %{
      id: society.id,
      name: society.name,
      type: society.type,
      status: society.status,
      total_tasks: society.total_tasks
    }
  end

  defp format_task(task) do
    %{
      id: task.id,
      society_id: task.society_id,
      title: task.title,
      status: task.status,
      progress_percentage: task.progress_percentage
    }
  end
end
