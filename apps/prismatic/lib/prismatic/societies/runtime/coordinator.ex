defmodule Prismatic.Societies.Runtime.Coordinator do
  @moduledoc """
  GenServer coordinator for individual society operations.

  The Coordinator manages a single society's runtime activities including:
  - IRC channel connections and message routing
  - Blackboard integration for shared knowledge
  - Investigation lifecycle management
  - Event routing between chat, blackboard, and orchestration
  - Telemetry emission for monitoring

  ## Architecture

  Each society gets its own Coordinator process that:
  1. Connects to IRC channels for the society
  2. Subscribes to relevant Blackboard topics
  3. Routes events between different subsystems
  4. Manages investigation workflows
  5. Emits telemetry for monitoring

  ## Usage

      # Start coordinator for a society
      {:ok, pid} = GenServer.start_link(Coordinator, society: society)

      # Dispatch event to coordinator
      GenServer.cast(pid, {:dispatch_event, event})

  """

  use GenServer
  require Logger
  import Ecto.Query

  alias Prismatic.Repo
  alias Prismatic.Societies.Schema.{Society, SocietyTask, SocietyRun}
  alias Prismatic.Blackboard

  @type state :: %{
          society: Society.t(),
          channels: [map()],
          blackboard_subscriptions: [reference()],
          active_investigations: MapSet.t(),
          event_log: [map()],
          stats: map()
        }

  ## Client API

  @doc """
  Starts the coordinator for a society.

  ## Options

  - `:society` - Society struct (required)
  - `:name` - Optional registered name

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    society = Keyword.fetch!(opts, :society)
    name = Keyword.get(opts, :name)

    if name do
      GenServer.start_link(__MODULE__, society, name: name)
    else
      GenServer.start_link(__MODULE__, society)
    end
  end

  ## GenServer Callbacks

  @impl GenServer
  def init(%Society{} = society) do
    Logger.info("Starting coordinator for society: #{society.name} (#{society.id})")

    # Subscribe to society-specific PubSub topics
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies:#{society.id}")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:tasks")

    # Initialize IRC channels for the society
    channels = initialize_channels(society)

    # Subscribe to relevant Blackboard topics
    blackboard_subscriptions = setup_blackboard_subscriptions(society)

    state = %{
      society: society,
      channels: channels,
      blackboard_subscriptions: blackboard_subscriptions,
      active_investigations: MapSet.new(),
      event_log: [],
      stats: %{
        events_processed: 0,
        investigations_started: 0,
        investigations_completed: 0,
        messages_routed: 0,
        blackboard_interactions: 0
      }
    }

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :societies, :coordinator, :started],
      %{count: 1},
      %{society_id: society.id, society_type: society.type}
    )

    # Schedule periodic health check
    schedule_health_check()

    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:dispatch_event, event}, state) do
    Logger.debug("Coordinator processing event: #{inspect(event)}")

    new_state =
      state
      |> process_event(event)
      |> log_event(event)
      |> update_stats(:events_processed)

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast({:irc_message, channel, author, message}, state) do
    # Route IRC message to appropriate handler
    new_state =
      state
      |> route_irc_message(channel, author, message)
      |> update_stats(:messages_routed)

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info({:blackboard_update, frame_type, frame}, state) do
    # Handle Blackboard updates
    new_state =
      state
      |> process_blackboard_update(frame_type, frame)
      |> update_stats(:blackboard_interactions)

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:health_check, state) do
    # Perform periodic health check
    new_state = perform_health_check(state)
    schedule_health_check()

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info({:investigation_completed, investigation_id, result}, state) do
    # Handle completed investigation
    new_state =
      state
      |> handle_investigation_completion(investigation_id, result)
      |> update_stats(:investigations_completed)

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    enhanced_stats =
      Map.merge(state.stats, %{
        active_investigations: MapSet.size(state.active_investigations),
        channels_count: length(state.channels),
        blackboard_subscriptions: length(state.blackboard_subscriptions),
        uptime_seconds: calculate_uptime(state)
      })

    {:reply, enhanced_stats, state}
  end

  @impl GenServer
  @spec terminate(term(), term()) :: term()
  @impl true
  def terminate(reason, state) do
    Logger.info("Coordinator terminating for society #{state.society.id}: #{inspect(reason)}")

    # Clean up subscriptions
    Enum.each(state.blackboard_subscriptions, &Blackboard.unsubscribe/1)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :societies, :coordinator, :terminated],
      %{count: 1},
      %{society_id: state.society.id, reason: reason}
    )

    :ok
  end

  ## Private Implementation

  defp process_event(state, %{type: :start_investigation} = event) do
    Logger.info("Starting investigation for task: #{event.task_id}")

    # Create investigation run
    case create_investigation_run(event.task_id, state.society) do
      {:ok, run} ->
        # Add to active investigations
        new_investigations = MapSet.put(state.active_investigations, event.task_id)

        # Post investigation goal to Blackboard
        post_investigation_to_blackboard(event, run)

        # Update state
        %{state | active_investigations: new_investigations}
        |> update_stats(:investigations_started)

      {:error, reason} ->
        Logger.error("Failed to start investigation: #{inspect(reason)}")
        state
    end
  end

  defp process_event(state, event) do
    Logger.debug("Processing generic event: #{inspect(event)}")
    state
  end

  defp route_irc_message(state, channel, author, message) do
    Logger.debug("Routing IRC message from #{author} in #{channel}: #{message}")

    # Check for slash commands
    case parse_slash_command(message) do
      {:ok, command} ->
        handle_slash_command(state, command, author, channel)

      :no_command ->
        # Regular message - route to appropriate channel handler
        route_regular_message(state, channel, author, message)
    end
  end

  defp process_blackboard_update(state, frame_type, frame) do
    Logger.debug("Processing Blackboard update: #{frame_type} - #{frame.id}")

    # Route Blackboard updates to society members
    case frame_type do
      :task ->
        handle_blackboard_task(state, frame)

      :result ->
        handle_blackboard_result(state, frame)

      _ ->
        state
    end
  end

  defp initialize_channels(%Society{} = society) do
    # Subscribe to society IRC/InteractionLayer channel
    Prismatic.Societies.InteractionLayer.subscribe_to_society(society.id)

    # Create default channel configurations
    default_channels = [
      %{
        slug: "general",
        name: "General",
        kind: :general,
        society_id: society.id
      },
      %{
        slug: "agents",
        name: "Agents",
        kind: :agents,
        society_id: society.id
      },
      %{
        slug: "debug",
        name: "Debug",
        kind: :debug,
        society_id: society.id
      }
    ]

    Logger.info("Coordinator subscribed to society IRC channels: #{society.id}")
    default_channels
  end

  defp setup_blackboard_subscriptions(%Society{} = _society) do
    # Subscribe to relevant Blackboard frame types
    subscriptions = []

    # Subscribe to task frames
    case Blackboard.subscribe(:task) do
      {:ok, ref} -> [ref | subscriptions]
      _ -> subscriptions
    end
  rescue
    # Blackboard might not be available in test environment
    _ -> []
  end

  defp create_investigation_run(task_id, society) do
    # Get the task
    case Repo.get(SocietyTask, task_id) do
      nil ->
        {:error, :task_not_found}

      _task ->
        # Get latest run number
        query =
          from r in SocietyRun,
            where: r.task_id == ^task_id,
            select: max(r.run_number)

        run_number =
          query
          |> Repo.one()
          |> case do
            nil -> 1
            num -> num + 1
          end

        # Create new run
        %SocietyRun{}
        |> SocietyRun.changeset(%{
          society_id: society.id,
          task_id: task_id,
          run_number: run_number,
          started_at: DateTime.utc_now() |> DateTime.truncate(:second),
          execution_plan: %{
            phases: ["analysis", "data_collection", "synthesis", "reporting"],
            estimated_duration_ms: :timer.hours(2)
          }
        })
        |> Repo.insert()
    end
  end

  defp post_investigation_to_blackboard(event, run) do
    # Post investigation goal to Blackboard for agent coordination
    frame = %{
      id: "investigation_#{run.id}",
      type: :goal,
      content: %{
        investigation_id: run.task_id,
        target: Map.get(event.params, :target),
        scope: Map.get(event.params, :scope),
        priority: Map.get(event.params, :priority),
        society_id: run.society_id
      },
      source: "society_coordinator",
      metadata: %{
        run_id: run.id,
        created_by: "coordinator"
      }
    }

    case Blackboard.post_frame(frame) do
      :ok ->
        Logger.info("Posted investigation goal to Blackboard: #{frame.id}")

      {:error, reason} ->
        Logger.error("Failed to post to Blackboard: #{inspect(reason)}")
    end
  rescue
    # Blackboard might not be available
    error ->
      Logger.warning("Blackboard not available: #{inspect(error)}")
  end

  defp parse_slash_command("/" <> command) do
    # Parse slash commands like /society.status, /society.add_agent, etc.
    case String.split(command, " ", parts: 2) do
      [cmd] -> {:ok, %{command: cmd, args: []}}
      [cmd, args_str] -> {:ok, %{command: cmd, args: String.split(args_str)}}
    end
  end

  defp parse_slash_command(_message), do: :no_command

  defp handle_slash_command(state, %{command: "society.status"}, author, channel) do
    # Handle society status command
    status_message = format_society_status(state.society, state.stats)

    # Send status message back to IRC channel via InteractionLayer
    Prismatic.Societies.InteractionLayer.send_society_message(
      state.society.id,
      "coordinator",
      %{
        content: status_message,
        metadata: %{
          command: "society.status",
          requested_by: author,
          channel: channel
        }
      }
    )

    Logger.info("Society status sent to #{channel} (requested by #{author})")
    state
  end

  defp handle_slash_command(state, command, author, channel) do
    Logger.info("Unhandled slash command from #{author} in #{channel}: #{inspect(command)}")
    state
  end

  defp route_regular_message(state, channel, author, message) do
    # Route regular messages via InteractionLayer for coordination
    Prismatic.Societies.InteractionLayer.send_society_message(
      state.society.id,
      author,
      %{
        content: message,
        metadata: %{
          channel: channel,
          message_type: :regular,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      }
    )

    Logger.debug("Routed message from #{author} in #{channel} to InteractionLayer")
    state
  end

  defp handle_blackboard_task(state, frame) do
    # Handle task frames from Blackboard
    Logger.debug("Handling Blackboard task: #{frame.id}")
    state
  end

  defp handle_blackboard_result(state, frame) do
    # Handle result frames from Blackboard
    Logger.debug("Handling Blackboard result: #{frame.id}")
    state
  end

  defp handle_investigation_completion(state, investigation_id, result) do
    Logger.info("Investigation completed: #{investigation_id}")

    # Remove from active investigations
    new_investigations = MapSet.delete(state.active_investigations, investigation_id)

    # Post result to Blackboard
    post_investigation_result_to_blackboard(investigation_id, result)

    %{state | active_investigations: new_investigations}
  end

  defp post_investigation_result_to_blackboard(investigation_id, result) do
    frame = %{
      id: "investigation_result_#{investigation_id}",
      type: :result,
      content: result,
      source: "society_coordinator",
      metadata: %{
        investigation_id: investigation_id,
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }

    case Blackboard.post_frame(frame) do
      :ok ->
        Logger.info("Posted investigation result to Blackboard: #{frame.id}")

      {:error, reason} ->
        Logger.error("Failed to post result to Blackboard: #{inspect(reason)}")
    end
  rescue
    error ->
      Logger.warning("Blackboard not available for result posting: #{inspect(error)}")
  end

  defp log_event(state, event) do
    log_entry = %{
      event: event,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      processed_by: self()
    }

    # Keep last 100 events
    new_log = [log_entry | state.event_log] |> Enum.take(100)

    %{state | event_log: new_log}
  end

  defp update_stats(state, metric) do
    new_stats = Map.update(state.stats, metric, 1, &(&1 + 1))
    %{state | stats: new_stats}
  end

  defp perform_health_check(state) do
    # Perform health check on society components
    _health_status = %{
      coordinator_healthy: true,
      channels_connected: length(state.channels),
      blackboard_connected: length(state.blackboard_subscriptions) > 0,
      active_investigations: MapSet.size(state.active_investigations),
      last_health_check: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :societies, :coordinator, :health_check],
      %{
        channels: length(state.channels),
        investigations: MapSet.size(state.active_investigations)
      },
      %{society_id: state.society.id}
    )

    # Update society last_active_at
    case Repo.get(Society, state.society.id) do
      nil ->
        state

      society ->
        Repo.update(
          Society.changeset(society, %{
            last_active_at: DateTime.utc_now() |> DateTime.truncate(:second)
          })
        )

        %{
          state
          | society: %{
              state.society
              | last_active_at: DateTime.utc_now() |> DateTime.truncate(:second)
            }
        }
    end
  end

  defp schedule_health_check do
    # Schedule next health check in 30 seconds
    Process.send_after(self(), :health_check, :timer.seconds(30))
  end

  defp format_society_status(society, stats) do
    """
    Society: #{society.name} (#{society.type})
    Status: #{society.status}
    Members: #{length(society.members || [])}
    Active Investigations: #{Map.get(stats, :investigations_started, 0)}
    Events Processed: #{Map.get(stats, :events_processed, 0)}
    Last Active: #{society.last_active_at || "Never"}
    """
  end

  defp calculate_uptime(_state) do
    # Calculate uptime based on when coordinator started
    # This is a simplified implementation
    0
  end
end
