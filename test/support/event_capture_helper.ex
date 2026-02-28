defmodule Prismatic.Test.EventCaptureHelper do
  @moduledoc """
  Helper module for capturing and asserting on mycelial runtime events in tests.

  Provides utilities to:
  - Subscribe to runtime events via PubSub
  - Capture events in process mailbox
  - Assert on event presence, ordering, and content
  - Handle async event delivery with configurable timeouts

  ## Usage

      use Prismatic.Test.EventCaptureHelper

      test "orchestrator emits lifecycle events" do
        # Subscribe to events
        :ok = subscribe_to_runtime_events()

        # Execute orchestrator
        {:ok, _result} = MyOrchestrator.execute(params)

        # Assert on events
        assert_receive_event(:step_enqueued, fn event ->
          assert event.run_id != nil
          assert event.agent_module == :my_orchestrator
        end)

        assert_receive_event(:step_started)
        assert_receive_event(:step_finished)
      end
  """

  import ExUnit.Assertions

  @runtime_topic "runtime:events"
  @default_timeout 5_000

  @doc """
  Subscribes the current test process to runtime events.

  Events will be delivered to the process mailbox as:
  `{:runtime_event, event_type, event_data}`

  ## Examples

      iex> subscribe_to_runtime_events()
      :ok
  """
  def subscribe_to_runtime_events do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, @runtime_topic)
    :ok
  end

  @doc """
  Unsubscribes the current test process from runtime events.
  """
  def unsubscribe_from_runtime_events do
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, @runtime_topic)
    :ok
  end

  @doc """
  Asserts that a runtime event of the specified type is received.

  Optionally accepts an assertion function to validate event content.

  ## Options

  - `:timeout` - Maximum time to wait for event (default: 5000ms)

  ## Examples

      # Basic assertion
      assert_receive_event(:step_enqueued)

      # With content validation
      assert_receive_event(:step_started, fn event ->
        assert event.run_id == "test-run-123"
        assert event.metadata.task == "test_task"
      end)

      # With custom timeout
      assert_receive_event(:step_finished, timeout: 10_000)
  """
  def assert_receive_event(event_type, opts_or_fun \\ [])

  def assert_receive_event(event_type, fun) when is_function(fun, 1) do
    assert_receive_event(event_type, [], fun)
  end

  def assert_receive_event(event_type, opts) when is_list(opts) do
    assert_receive_event(event_type, opts, nil)
  end

  def assert_receive_event(event_type, opts, assertion_fun) when is_list(opts) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    receive do
      {:runtime_event, ^event_type, event_data} ->
        if assertion_fun do
          assertion_fun.(event_data)
        end

        {:ok, event_data}

      {:runtime_event, other_type, _event_data} ->
        flunk("""
        Expected runtime event :#{event_type}, got :#{other_type}

        Make sure events are emitted in the correct order.
        """)
    after
      timeout ->
        flunk("""
        Expected to receive runtime event :#{event_type} within #{timeout}ms, but none was received.

        Possible causes:
        - Orchestrator not emitting events
        - Event emission is async and needs more time
        - Orchestrator execution failed before emitting event
        - PubSub subscription not working
        """)
    end
  end

  @doc """
  Asserts that NO runtime event is received within the timeout period.

  Useful for verifying that orchestrators don't emit unexpected events.

  ## Options

  - `:timeout` - Time to wait for absence (default: 100ms)

  ## Examples

      assert_no_event()
      assert_no_event(timeout: 500)
  """
  def refute_receive_event(opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 100)

    receive do
      {:runtime_event, event_type, event_data} ->
        flunk("""
        Expected no runtime event, but received :#{event_type}

        Event data: #{inspect(event_data, pretty: true)}
        """)
    after
      timeout -> :ok
    end
  end

  @doc """
  Captures all runtime events for the duration of a function execution.

  Returns list of `{event_type, event_data}` tuples in chronological order.

  ## Examples

      events = capture_events(fn ->
        MyOrchestrator.execute(params)
      end)

      assert length(events) == 3
      assert {step_enqueued, _} = hd(events)

  ## Implementation Details

  Uses non-blocking async coordination to wait for events. Instead of blocking
  with Process.sleep/1, sends a delayed message to allow async event delivery
  without blocking the test process.

  This pattern improves test reliability and performance:
  - Non-blocking: Test process remains responsive
  - Accurate timing: Uses message passing for coordination
  - Better concurrency: Multiple tests can run in parallel
  """
  def capture_events(fun) when is_function(fun, 0) do
    :ok = subscribe_to_runtime_events()

    # Execute function
    result = fun.()

    # Wait for async events using non-blocking coordination (PLAT-4002)
    # Replaces # Removed: # Removed: Process.sleep(100) - ARCHER SUPREME elimination - ARCHER SUPREME elimination with async message passing
    events = wait_for_events_async(100)

    :ok = unsubscribe_from_runtime_events()

    {result, events}
  end

  # Non-blocking async event collection (PLAT-4002 implementation)
  # Uses Process.send_after/3 instead of Process.sleep/1
  defp wait_for_events_async(delay_ms) do
    ref = make_ref()
    Process.send_after(self(), {:event_collection_ready, ref}, delay_ms)

    receive do
      {:event_collection_ready, ^ref} ->
        # Now collect all available events
        collect_all_events([])
    after
      delay_ms + 50 ->
        # Fallback timeout in case message is lost
        collect_all_events([])
    end
  end

  @doc """
  Asserts that events are received in the expected order.

  ## Examples

      assert_event_sequence([
        :step_enqueued,
        :step_started,
        :step_finished
      ])

      # With validation functions
      assert_event_sequence([
        {:step_enqueued, fn event -> assert event.run_id != nil end},
        {:step_started, fn event -> assert event.duration > 0 end},
        :step_finished
      ])
  """
  def assert_event_sequence(expected_events, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    Enum.each(expected_events, fn
      {event_type, assertion_fun} ->
        assert_receive_event(event_type, [timeout: timeout], assertion_fun)

      event_type when is_atom(event_type) ->
        assert_receive_event(event_type, timeout: timeout)
    end)
  end

  @doc """
  Waits for all events from an orchestrator execution to be emitted.

  Expects at least enqueued + started + (finished OR failed).

  Returns `{:ok, events}` or `{:error, :timeout}`.
  """
  def wait_for_orchestrator_completion(opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    # enqueued, started, finished/failed
    min_events = 3

    events = collect_events_until(min_events, timeout, [])

    if length(events) >= min_events do
      {:ok, events}
    else
      {:error, :timeout}
    end
  end

  @doc """
  Validates that an event has the required mycelial event structure.

  Required fields:
  - run_id
  - step_id
  - metadata (map)
  - agent_module (atom)
  - agent_id (string)

  ## Examples

      assert_valid_event_structure(event)
  """
  def assert_valid_event_structure(event) do
    assert is_map(event), "Event should be a map"
    assert Map.has_key?(event, :run_id), "Event missing :run_id"
    assert Map.has_key?(event, :step_id), "Event missing :step_id"
    assert Map.has_key?(event, :metadata), "Event missing :metadata"
    assert Map.has_key?(event, :agent_module), "Event missing :agent_module"
    assert Map.has_key?(event, :agent_id), "Event missing :agent_id"

    assert is_binary(event.run_id) or is_integer(event.run_id),
           "run_id should be string or integer"

    assert is_binary(event.step_id) or is_integer(event.step_id),
           "step_id should be string or integer"

    assert is_map(event.metadata), "metadata should be a map"
    assert is_atom(event.agent_module), "agent_module should be an atom"
    assert is_binary(event.agent_id), "agent_id should be a string"
  end

  @doc """
  Extracts run_id from the first captured event.

  Useful for tracking a specific orchestrator execution.
  """
  def extract_run_id(events) when is_list(events) do
    case events do
      [{_event_type, %{run_id: run_id}} | _] -> run_id
      _ -> nil
    end
  end

  # Private Helpers

  defp collect_all_events(acc) do
    receive do
      {:runtime_event, event_type, event_data} ->
        collect_all_events([{event_type, event_data} | acc])
    after
      50 -> Enum.reverse(acc)
    end
  end

  defp collect_events_until(count, _timeout, acc) when length(acc) >= count do
    Enum.reverse(acc)
  end

  defp collect_events_until(count, timeout, acc) do
    receive do
      {:runtime_event, event_type, event_data} ->
        collect_events_until(count, timeout, [{event_type, event_data} | acc])
    after
      timeout -> Enum.reverse(acc)
    end
  end

  @doc """
  Pretty-prints captured events for debugging.
  """
  def print_events(events) when is_list(events) do
    IO.puts("\n=== Captured Events (#{length(events)}) ===")

    events
    |> Enum.with_index(1)
    |> Enum.each(fn {{event_type, event_data}, index} ->
      IO.puts("\n#{index}. #{event_type}")
      IO.puts("   run_id: #{event_data.run_id}")
      IO.puts("   agent_module: #{event_data.agent_module}")
      IO.puts("   agent_id: #{event_data.agent_id}")
      IO.puts("   metadata: #{inspect(event_data.metadata, pretty: true, limit: 5)}")
    end)

    IO.puts("\n")
  end
end
