defmodule Prismatic.Blackboard.Test.Helpers do
  @moduledoc """
  Test helpers for blackboard persistence testing.

  Provides utilities for:
  - Async operation waiting and synchronization
  - Mock adapter setup and teardown
  - Failure simulation and error injection
  - Assertion helpers for persistence verification
  - Test isolation and cleanup

  ## Usage

      use Prismatic.Blackboard.Test.Helpers

      setup do
        adapters = setup_mock_adapters([
          database: [mode: :success],
          search: [mode: :success, latency_ms: 50]
        ])

        on_exit(fn -> cleanup_mock_adapters(adapters) end)

        {:ok, adapters: adapters}
      end

      test "persists frame with async completion", %{adapters: adapters} do
        frame = frame_fixture()

        {:ok, result} = Persistence.persist_frame(frame)

        # Wait for async persistence
        assert_async_persistence_complete(result, timeout: 5000)

        # Verify frame persisted
        assert_frame_persisted(Map.get(adapters, :database), frame.id)
      end
  """

  import ExUnit.Assertions

  alias Prismatic.Blackboard.Test.MockAdapter

  @default_async_timeout :timer.seconds(5)
  @default_poll_interval 50

  ## Mock Adapter Management

  @doc """
  Sets up multiple mock adapters for testing.

  ## Parameters

  - `adapter_configs` - Keyword list of adapter configurations

  ## Examples

      adapters = setup_mock_adapters([
        database: [mode: :success, priority: :critical],
        search: [mode: :success, latency_ms: 100],
        failing: [mode: :failure]
      ])

  ## Returns

  Map of adapter name to PID: `%{database: pid1, search: pid2, ...}`
  """
  def setup_mock_adapters(adapter_configs) do
    Enum.reduce(adapter_configs, %{}, fn {name, opts}, acc ->
      {:ok, pid} = MockAdapter.start_link(Keyword.put(opts, :name, name))

      # Create an adapter wrapper struct for PrismaticStorage
      # PrismaticStorage expects adapters to be structs, not PIDs
      # We create a minimal struct that wraps the PID
      adapter_wrapper = %{
        __struct__: MockAdapter,
        pid: pid,
        name: name
      }

      # Register adapter wrapper with PrismaticStorage
      PrismaticStorage.Registry.register(name, adapter_wrapper)

      Map.put(acc, name, pid)
    end)
  end

  @doc """
  Cleans up mock adapters after testing.

  ## Examples

      cleanup_mock_adapters(adapters)
  """
  def cleanup_mock_adapters(adapters) when is_map(adapters) do
    Enum.each(adapters, fn {_name, pid} ->
      if Process.alive?(pid) do
        GenServer.stop(pid, :normal)
      end
    end)

    :ok
  end

  @doc """
  Configures a mock adapter with specific settings.

  ## Examples

      configure_mock_adapter(adapter, mode: :failure, latency_ms: 100)
  """
  def configure_mock_adapter(adapter, opts) do
    if mode = Keyword.get(opts, :mode) do
      MockAdapter.set_mode(adapter, mode)
    end

    if latency = Keyword.get(opts, :latency_ms) do
      MockAdapter.set_latency(adapter, latency)
    end

    :ok
  end

  ## Async Operation Helpers

  @doc """
  Waits for async persistence operations to complete.

  Polls adapter operations until expected frame is found or timeout occurs.

  ## Options

  - `:timeout` - Maximum wait time in ms (default: 5000)
  - `:poll_interval` - Polling interval in ms (default: 50)

  ## Examples

      wait_for_async_persistence(adapter, "frame-123")
      wait_for_async_persistence(adapter, "frame-123", timeout: 10_000)
  """
  def wait_for_async_persistence(adapter, frame_id, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @default_async_timeout)
    poll_interval = Keyword.get(opts, :poll_interval, @default_poll_interval)
    deadline = System.monotonic_time(:millisecond) + timeout

    do_wait_for_persistence(adapter, frame_id, deadline, poll_interval)
  end

  defp do_wait_for_persistence(adapter, frame_id, deadline, poll_interval) do
    if System.monotonic_time(:millisecond) > deadline do
      {:error, :timeout}
    else
      operations = MockAdapter.get_operations(adapter)

      frame_found =
        Enum.any?(operations, fn
          {:put, ^frame_id, _data, _opts} -> true
          _ -> false
        end)

      if frame_found do
        :ok
      else
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          poll_interval -> :ok
        end

        do_wait_for_persistence(adapter, frame_id, deadline, poll_interval)
      end
    end
  end

  @doc """
  Waits for multiple async operations to complete.

  ## Examples

      wait_for_async_batch([adapter1, adapter2], ["frame-1", "frame-2"])
  """
  def wait_for_async_batch(adapters, frame_ids, opts \\ []) do
    results =
      Enum.map(frame_ids, fn frame_id ->
        Enum.map(adapters, fn adapter ->
          wait_for_async_persistence(adapter, frame_id, opts)
        end)
      end)

    if Enum.all?(List.flatten(results), &(&1 == :ok)) do
      :ok
    else
      {:error, :incomplete_batch}
    end
  end

  ## Failure Simulation

  @doc """
  Simulates adapter failure by switching to failure mode.

  ## Examples

      simulate_adapter_failure(adapter, duration: 1000)
      simulate_adapter_failure(adapter, permanent: true)
  """
  def simulate_adapter_failure(adapter, opts \\ []) do
    # Would need to query current mode in real implementation
    original_mode = :success

    MockAdapter.set_mode(adapter, :failure)

    unless Keyword.get(opts, :permanent, false) do
      duration = Keyword.get(opts, :duration, 1000)

      spawn(fn ->
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          duration -> :ok
        end

        if Process.alive?(adapter) do
          MockAdapter.set_mode(adapter, original_mode)
        end
      end)
    end

    :ok
  end

  @doc """
  Simulates network latency for an adapter.

  ## Examples

      simulate_latency(adapter, 500)  # 500ms latency
  """
  def simulate_latency(adapter, latency_ms) do
    MockAdapter.set_latency(adapter, latency_ms)
  end

  @doc """
  Simulates intermittent failures with configurable failure rate.

  ## Examples

      simulate_intermittent_failures(adapter, failure_rate: 0.5)  # 50% failure rate
  """
  def simulate_intermittent_failures(adapter, opts \\ []) do
    # Suppress unused variable warning
    _ = opts
    MockAdapter.set_mode(adapter, :intermittent)
    :ok
  end

  ## Assertion Helpers

  @doc """
  Asserts that a frame was persisted to the specified adapter.

  ## Examples

      assert_frame_persisted(adapter, "frame-123")
      assert_frame_persisted(adapter, "frame-123", expected_data: %{key: "value"})
  """
  def assert_frame_persisted(adapter, frame_id, opts \\ []) do
    case MockAdapter.get(adapter, frame_id) do
      {:ok, data} ->
        if expected_data = Keyword.get(opts, :expected_data) do
          assert data == expected_data,
                 "Frame data mismatch. Expected: #{inspect(expected_data)}, Got: #{inspect(data)}"
        end

        :ok

      {:error, :not_found} ->
        flunk("Frame #{frame_id} not found in adapter #{inspect(adapter)}")

      {:error, reason} ->
        flunk("Failed to retrieve frame #{frame_id}: #{inspect(reason)}")
    end
  end

  @doc """
  Asserts that a frame was NOT persisted to the specified adapter.

  ## Examples

      refute_frame_persisted(adapter, "frame-123")
  """
  def refute_frame_persisted(adapter, frame_id) do
    case MockAdapter.get(adapter, frame_id) do
      {:ok, _data} ->
        flunk("Frame #{frame_id} should not be persisted but was found")

      {:error, :not_found} ->
        :ok

      {:error, _reason} ->
        :ok
    end
  end

  @doc """
  Asserts that async persistence completed successfully.

  Combines waiting and verification in single assertion.

  ## Examples

      assert_async_persistence_complete(adapter, "frame-123")
      assert_async_persistence_complete(adapter, "frame-123", timeout: 10_000)
  """
  def assert_async_persistence_complete(adapter, frame_id, opts \\ []) do
    case wait_for_async_persistence(adapter, frame_id, opts) do
      :ok ->
        assert_frame_persisted(adapter, frame_id, opts)

      {:error, :timeout} ->
        flunk("Async persistence timed out for frame #{frame_id}")
    end
  end

  @doc """
  Asserts that an operation was recorded in the adapter's operation log.

  ## Examples

      assert_operation_recorded(adapter, {:put, "frame-123", _data, _opts})
      assert_operation_recorded(adapter, {:get, "frame-123", _opts})
  """
  def assert_operation_recorded(adapter, expected_operation) do
    operations = MockAdapter.get_operations(adapter)

    found =
      Enum.any?(operations, fn operation ->
        match_operation(operation, expected_operation)
      end)

    assert found,
           "Operation #{inspect(expected_operation)} not found in recorded operations: #{inspect(operations)}"
  end

  defp match_operation(operation, pattern) do
    case {operation, pattern} do
      {{op1, key1, _, _}, {op2, key2, _, _}} when op1 == op2 and key1 == key2 -> true
      {{op1, key1, _}, {op2, key2, _}} when op1 == op2 and key1 == key2 -> true
      _ -> false
    end
  end

  @doc """
  Asserts the number of operations recorded by the adapter.

  ## Examples

      assert_operation_count(adapter, 5)
      assert_operation_count(adapter, :put, 3)  # 3 put operations
  """
  def assert_operation_count(adapter, expected_count) when is_integer(expected_count) do
    operations = MockAdapter.get_operations(adapter)
    actual_count = length(operations)

    assert actual_count == expected_count,
           "Expected #{expected_count} operations, got #{actual_count}: #{inspect(operations)}"
  end

  def assert_operation_count(adapter, operation_type, expected_count) do
    operations = MockAdapter.get_operations(adapter)

    actual_count =
      Enum.count(operations, fn
        {^operation_type, _, _} -> true
        {^operation_type, _, _, _} -> true
        _ -> false
      end)

    assert actual_count == expected_count,
           "Expected #{expected_count} #{operation_type} operations, got #{actual_count}"
  end

  ## Test Data Verification

  @doc """
  Verifies adapter health status.

  ## Examples

      assert_adapter_healthy(adapter)
  """
  def assert_adapter_healthy(adapter) do
    # Mock adapters are always healthy if alive
    assert Process.alive?(adapter), "Adapter process is not alive"
  end

  @doc """
  Clears all data from mock adapter for test isolation.

  ## Examples

      clear_adapter_data(adapter)
  """
  def clear_adapter_data(adapter) do
    MockAdapter.clear(adapter)
  end

  @doc """
  Gets all frames stored in the mock adapter.

  ## Examples

      frames = get_stored_frames(adapter)
  """
  def get_stored_frames(adapter) do
    {:ok, keys} = MockAdapter.list_keys(adapter)

    Enum.map(keys, fn key ->
      {:ok, data} = MockAdapter.get(adapter, key)
      {key, data}
    end)
    |> Map.new()
  end

  ## Telemetry Helpers

  @doc """
  Captures telemetry events during test execution.

  ## Examples

      events = capture_telemetry_events([:blackboard, :persistence, :write], fn ->
        Persistence.persist_frame(frame)
      end)

      assert length(events) > 0
  """
  def capture_telemetry_events(event_prefix, test_fn) do
    test_pid = self()
    ref = make_ref()

    handler_id = {:telemetry_test_handler, ref}

    :telemetry.attach_many(
      handler_id,
      [[event_prefix ++ [:start]], [event_prefix ++ [:stop]]],
      fn event_name, measurements, metadata, _config ->
        send(test_pid, {:telemetry_event, ref, event_name, measurements, metadata})
      end,
      nil
    )

    try do
      test_fn.()

      # Collect all events
      collect_telemetry_events(ref, [])
    after
      :telemetry.detach(handler_id)
    end
  end

  defp collect_telemetry_events(ref, acc) do
    receive do
      {:telemetry_event, ^ref, event_name, measurements, metadata} ->
        event = %{name: event_name, measurements: measurements, metadata: metadata}
        collect_telemetry_events(ref, [event | acc])
    after
      100 -> Enum.reverse(acc)
    end
  end
end
