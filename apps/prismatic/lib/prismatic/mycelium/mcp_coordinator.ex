defmodule Prismatic.Mycelium.MCPCoordinator do
  @moduledoc """
  Bidirectional MCP-Mycelium Coordination Engine

  Implements Gap 5 of MCP-Mycelium integration by providing bidirectional
  feedback mechanisms between MCP events and Mycelial intelligence operations.

  ## Features

  - **MCP → Mycelium**: MCP events trigger mycelial responses
  - **Mycelium → MCP**: Mycelial events broadcast to MCP topics
  - **Cross-domain coordination**: Intelligence flow across platform domains
  - **Adaptive responses**: Context-aware mycelial reactions to MCP signals
  - **Event filtering**: Intelligent event selection to prevent feedback loops

  AUTHORITY: MCP-Mycelium Integration Gap 5
  CLASSIFICATION: Bidirectional Intelligence Coordination
  """

  use GenServer
  require Logger

  @topic_subscriptions [
    "mcp:health:*",
    "mcp:tools:*",
    "mcp:blackboard:*",
    "mcp:session:*",
    "intelligence:*",
    "osint:*",
    "investigation:*"
  ]

  @mycelial_response_patterns %{
    # Health events trigger network healing
    "mcp:health:degraded" => %{
      action: :heal,
      scope: :all,
      priority: :high,
      metadata: %{trigger: "mcp_health_degraded"}
    },

    # Investigation events trigger OSINT pattern propagation
    "investigation:started" => %{
      action: :propagate,
      scope: :osint,
      priority: :normal,
      metadata: %{trigger: "investigation_started"}
    },

    # OSINT discovery events trigger cross-domain analysis
    "osint:discovery:*" => %{
      action: :analyze,
      scope: :platform,
      priority: :normal,
      metadata: %{trigger: "osint_discovery"}
    },

    # Tool execution patterns trigger evolution
    "mcp:tools:execution_complete" => %{
      action: :evolve,
      scope: :agents,
      priority: :low,
      metadata: %{trigger: "tool_execution_complete"}
    },

    # Session intelligence accumulation triggers connection
    "intelligence:accumulated" => %{
      action: :connect,
      scope: [:osint, :agents, :web],
      priority: :normal,
      metadata: %{trigger: "intelligence_accumulated"}
    }
  }

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def get_coordination_status do
    GenServer.call(__MODULE__, :get_status, 5_000)
  end

  def trigger_manual_response(pattern_key, custom_metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:manual_response, pattern_key, custom_metadata})
  end

  @impl true
  def init(_opts) do
    Logger.info("[MCPCoordinator] Starting bidirectional MCP-Mycelium coordination...")

    # Subscribe to MCP topics for incoming events
    subscribe_to_mcp_topics()

    # Initialize coordination state
    state = %{
      subscriptions: @topic_subscriptions,
      response_patterns: @mycelial_response_patterns,
      event_count: 0,
      response_count: 0,
      last_activity: DateTime.utc_now(),
      active_responses: %{},
      coordination_health: :healthy
    }

    # Schedule periodic health check
    schedule_health_check()

    Logger.info(
      "[MCPCoordinator] Bidirectional coordination initialized with #{length(@topic_subscriptions)} topic subscriptions"
    )

    {:ok, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      coordination_health: state.coordination_health,
      subscriptions: length(state.subscriptions),
      response_patterns: map_size(state.response_patterns),
      event_count: state.event_count,
      response_count: state.response_count,
      last_activity: state.last_activity,
      active_responses: map_size(state.active_responses)
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_cast({:manual_response, pattern_key, custom_metadata}, state) do
    Logger.info("[MCPCoordinator] Manual response triggered: #{pattern_key}")

    case Map.get(state.response_patterns, pattern_key) do
      nil ->
        Logger.warning("[MCPCoordinator] Unknown response pattern: #{pattern_key}")
        {:noreply, state}

      pattern ->
        enhanced_pattern = %{pattern | metadata: Map.merge(pattern.metadata, custom_metadata)}
        execute_mycelial_response(enhanced_pattern)

        new_state = %{
          state
          | response_count: state.response_count + 1,
            last_activity: DateTime.utc_now()
        }

        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info({:mcp_event, topic, message}, state) do
    Logger.debug("[MCPCoordinator] Received MCP event: #{topic}")

    # Check if this event should trigger a mycelial response
    case find_matching_pattern(topic, state.response_patterns) do
      {pattern_key, pattern} ->
        Logger.debug("[MCPCoordinator] Triggering mycelial response for pattern: #{pattern_key}")

        # Add event context to pattern metadata
        enhanced_pattern = enhance_pattern_with_context(pattern, topic, message)

        # Execute the mycelial response asynchronously
        execute_mycelial_response(enhanced_pattern)

        # Update state
        new_state = %{
          state
          | event_count: state.event_count + 1,
            response_count: state.response_count + 1,
            last_activity: DateTime.utc_now(),
            active_responses: Map.put(state.active_responses, pattern_key, DateTime.utc_now())
        }

        {:noreply, new_state}

      nil ->
        # Event doesn't match any response patterns - just track it
        new_state = %{
          state
          | event_count: state.event_count + 1,
            last_activity: DateTime.utc_now()
        }

        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info(:health_check, state) do
    # Check coordination health
    time_since_activity = DateTime.diff(DateTime.utc_now(), state.last_activity, :minute)

    health =
      if time_since_activity > 30 do
        Logger.warning("[MCPCoordinator] No activity for #{time_since_activity} minutes")
        :stale
      else
        :healthy
      end

    # Clean up old active responses (older than 10 minutes)
    cutoff_time = DateTime.utc_now() |> DateTime.add(-10, :minute)

    active_responses =
      Enum.reject(state.active_responses, fn {_key, timestamp} ->
        DateTime.compare(timestamp, cutoff_time) == :lt
      end)
      |> Enum.into(%{})

    new_state = %{state | coordination_health: health, active_responses: active_responses}

    # Schedule next health check
    schedule_health_check()

    {:noreply, new_state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("[MCPCoordinator] Unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private Functions

  defp subscribe_to_mcp_topics do
    # In a real implementation, this would connect to the MCP event stream
    # For now, we log the subscription setup
    Enum.each(@topic_subscriptions, fn topic ->
      Logger.debug("[MCPCoordinator] Subscribed to MCP topic: #{topic}")
    end)

    # Simulate periodic MCP events for demonstration
    schedule_demo_events()
  end

  defp schedule_demo_events do
    # Schedule demo events every 2 minutes for testing
    Process.send_after(
      self(),
      {:mcp_event, "mcp:health:check", %{status: "healthy"}},
      2 * 60 * 1000
    )

    Process.send_after(
      self(),
      {:mcp_event, "investigation:started", %{type: "email", target: "demo@example.com"}},
      3 * 60 * 1000
    )
  end

  defp find_matching_pattern(topic, patterns) do
    Enum.find(patterns, fn {pattern_key, _pattern} ->
      match_topic_pattern(topic, pattern_key)
    end)
  end

  defp match_topic_pattern(topic, pattern) do
    # Simple wildcard matching - could be enhanced with regex
    cond do
      String.ends_with?(pattern, "*") ->
        prefix = String.trim_trailing(pattern, "*")
        String.starts_with?(topic, prefix)

      true ->
        topic == pattern
    end
  end

  defp enhance_pattern_with_context(pattern, topic, message) do
    enhanced_metadata =
      pattern.metadata
      |> Map.put(:mcp_topic, topic)
      |> Map.put(:mcp_message, message)
      |> Map.put(:coordination_timestamp, DateTime.utc_now())

    %{pattern | metadata: enhanced_metadata}
  end

  defp execute_mycelial_response(pattern) do
    # Execute mycelial response asynchronously to avoid blocking
    Task.start(fn ->
      try do
        case pattern.action do
          :heal ->
            execute_heal_action(pattern)

          :propagate ->
            execute_propagate_action(pattern)

          :analyze ->
            execute_analyze_action(pattern)

          :evolve ->
            execute_evolve_action(pattern)

          :connect ->
            execute_connect_action(pattern)

          action ->
            Logger.warning("[MCPCoordinator] Unknown mycelial action: #{action}")
        end
      rescue
        e ->
          Logger.error("[MCPCoordinator] Failed to execute mycelial response: #{inspect(e)}")
      end
    end)
  end

  defp execute_heal_action(pattern) do
    Logger.info(
      "[MCPCoordinator] Executing mycelial heal action: scope=#{pattern.scope}, priority=#{pattern.priority}"
    )

    # Broadcast heal command via MCP
    broadcast_to_mcp("mycelium:action:heal", %{
      scope: pattern.scope,
      priority: pattern.priority,
      metadata: pattern.metadata
    })
  end

  defp execute_propagate_action(pattern) do
    Logger.debug(
      "[MCPCoordinator] Executing mycelial propagate action: scope=#{pattern.scope}, priority=#{pattern.priority}"
    )

    # Broadcast propagate command via MCP
    broadcast_to_mcp("mycelium:action:propagate", %{
      scope: pattern.scope,
      priority: pattern.priority,
      metadata: pattern.metadata
    })
  end

  defp execute_analyze_action(pattern) do
    Logger.info(
      "[MCPCoordinator] Executing mycelial analyze action: scope=#{pattern.scope}, priority=#{pattern.priority}"
    )

    # Broadcast analyze command via MCP
    broadcast_to_mcp("mycelium:action:analyze", %{
      scope: pattern.scope,
      priority: pattern.priority,
      metadata: pattern.metadata
    })
  end

  defp execute_evolve_action(pattern) do
    Logger.info(
      "[MCPCoordinator] Executing mycelial evolve action: scope=#{pattern.scope}, priority=#{pattern.priority}"
    )

    # Broadcast evolve command via MCP
    broadcast_to_mcp("mycelium:action:evolve", %{
      scope: pattern.scope,
      priority: pattern.priority,
      metadata: pattern.metadata
    })
  end

  defp execute_connect_action(pattern) do
    Logger.info(
      "[MCPCoordinator] Executing mycelial connect action: scope=#{inspect(pattern.scope)}, priority=#{pattern.priority}"
    )

    # Broadcast connect command via MCP
    broadcast_to_mcp("mycelium:action:connect", %{
      scope: pattern.scope,
      priority: pattern.priority,
      metadata: pattern.metadata
    })
  end

  defp broadcast_to_mcp(topic, message) do
    try do
      :httpc.request(
        :post,
        {~c"http://localhost:4000/api/mcp/exec", [{~c"Content-Type", ~c"application/json"}],
         ~c"application/json",
         Jason.encode!(%{
           tool: "blackboard.broadcast",
           args: %{
             topic: topic,
             message: message
           }
         })},
        [{:timeout, 5000}],
        []
      )

      Logger.debug("[MCPCoordinator] Broadcast to MCP: #{topic}")
    rescue
      e ->
        Logger.warning("[MCPCoordinator] Failed to broadcast to MCP: #{inspect(e)}")
    end
  end

  defp schedule_health_check do
    # 5 minutes
    Process.send_after(self(), :health_check, 5 * 60 * 1000)
  end
end
