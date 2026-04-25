defmodule PrismaticIntelligenceFusion.PubSubHelpers do
  @moduledoc """
  Helper functions for testing PubSub event handling in Intelligence Fusion.

  Provides utilities for subscribing to topics, asserting events,
  and simulating cross-system event publication.
  """

  @doc """
  Subscribe to all Intelligence Fusion topics for comprehensive event monitoring.

  ## Parameters
  * `session_id` - Optional specific session ID to monitor

  ## Examples

      subscribe_to_fusion_events()
      subscribe_to_fusion_events("specific-session-id")
  """
  def subscribe_to_fusion_events(session_id \\ nil) do
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "intelligence:fusion:global")

    if session_id do
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "intelligence:fusion:#{session_id}")
    end

    :ok
  end

  @doc """
  Simulate OSINT tool completion event.

  ## Parameters
  * `run_id` - OSINT run identifier
  * `result` - Tool execution result
  * `opts` - Additional options

  ## Options
  * `:session_id` - Associate with specific session
  * `:tool` - Tool name
  * `:success` - Whether execution was successful (default: true)

  ## Examples

      simulate_osint_completion("run-123", %{findings: []})
      simulate_osint_completion("run-456", %{error: "timeout"}, success: false)
  """
  def simulate_osint_completion(run_id, result, opts \\ []) do
    session_id = Keyword.get(opts, :session_id)
    tool = Keyword.get(opts, :tool, "test-tool")
    success = Keyword.get(opts, :success, true)

    # Add session metadata if provided
    result = if session_id do
      Map.put(result, :metadata, %{session_id: session_id})
    else
      result
    end

    event = if success do
      {:osint_run_completed, run_id, result}
    else
      {:osint_run_failed, run_id, result}
    end

    Phoenix.PubSub.broadcast(PrismaticWeb.PubSub, "osint:run:#{run_id}", event)
    Phoenix.PubSub.broadcast(PrismaticWeb.PubSub, "osint:tool:#{tool}", event)

    :ok
  end

  @doc """
  Simulate DD entity creation event.

  ## Parameters
  * `entity_id` - DD entity identifier
  * `metadata` - Entity metadata

  ## Options
  * `:session_id` - Associate with specific session

  ## Examples

      simulate_dd_entity_creation("entity-123", %{type: :company})
      simulate_dd_entity_creation("entity-456", %{}, session_id: "session-789")
  """
  def simulate_dd_entity_creation(entity_id, metadata, opts \\ []) do
    session_id = Keyword.get(opts, :session_id)

    # Add session metadata if provided
    metadata = if session_id do
      metadata
      |> Map.put(:created_via, "intelligence_fusion")
      |> Map.put(:session_id, session_id)
    else
      metadata
    end

    event = {:dd_entity_created, entity_id, metadata}

    Phoenix.PubSub.broadcast(PrismaticWeb.PubSub, "dd:entity:#{entity_id}", event)
    Phoenix.PubSub.broadcast(PrismaticWeb.PubSub, "dd:pipeline", event)

    :ok
  end

  @doc """
  Simulate Academy case generation event.

  ## Parameters
  * `case_id` - Academy case identifier
  * `session_metadata` - Case metadata

  ## Options
  * `:session_id` - Associate with specific session

  ## Examples

      simulate_academy_case_generation("case-123", %{type: :investigation})
      simulate_academy_case_generation("case-456", %{}, session_id: "session-789")
  """
  def simulate_academy_case_generation(case_id, session_metadata, opts \\ []) do
    session_id = Keyword.get(opts, :session_id)

    # Add session metadata if provided
    session_metadata = if session_id do
      Map.put(session_metadata, :intelligence_session_id, session_id)
    else
      session_metadata
    end

    event = {:academy_case_generated, case_id, session_metadata}

    Phoenix.PubSub.broadcast(PrismaticWeb.PubSub, "academy:case:#{case_id}", event)

    :ok
  end

  @doc """
  Wait for and collect multiple PubSub events from a topic.

  ## Parameters
  * `topic` - PubSub topic to monitor
  * `count` - Number of events to collect
  * `timeout` - Total timeout in milliseconds

  ## Returns
  * `{:ok, events}` - List of collected events
  * `{:error, :timeout}` - Timeout waiting for events

  ## Examples

      {:ok, events} = collect_events("intelligence:fusion:global", 3, 5000)
  """
  def collect_events(topic, count, timeout) do
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, topic)

    collect_events_loop([], count, timeout, System.monotonic_time(:millisecond) + timeout)
  end

  defp collect_events_loop(events, 0, _timeout, _end_time) do
    {:ok, Enum.reverse(events)}
  end

  defp collect_events_loop(events, remaining, timeout, end_time) do
    if System.monotonic_time(:millisecond) >= end_time do
      {:error, :timeout}
    else
      receive do
        event ->
          collect_events_loop([event | events], remaining - 1, timeout, end_time)
      after
        100 ->
          collect_events_loop(events, remaining, timeout, end_time)
      end
    end
  end

  @doc """
  Assert that specific events are received in order.

  ## Parameters
  * `expected_events` - List of expected event patterns
  * `timeout` - Timeout per event in milliseconds

  ## Examples

      assert_events_in_order([
        {:phase_started, _, :osint_running, _},
        {:phase_completed, _, :osint_running, _},
        {:phase_started, _, :dd_processing, _}
      ])
  """
  defmacro assert_events_in_order(expected_events, timeout \\ 1000) do
    quote do
      expected_events = unquote(expected_events)
      timeout = unquote(timeout)

      for expected_event <- expected_events do
        assert_receive(^expected_event, timeout)
      end
    end
  end

  @doc """
  Create a test event for the given phase and data.

  ## Parameters
  * `phase` - Workflow phase
  * `action` - Action type
  * `data` - Event data

  ## Examples

      event = create_test_event(:osint_running, :tool_completed, %{tool: "ares"})
  """
  def create_test_event(phase, action, data) do
    %{
      timestamp: DateTime.utc_now(),
      phase: phase,
      action: action,
      data: data
    }
  end

  @doc """
  Flush all pending messages from the test process mailbox.

  Useful for cleaning up between tests.

  ## Examples

      flush_messages()
  """
  def flush_messages do
    receive do
      _ -> flush_messages()
    after
      0 -> :ok
    end
  end
end
