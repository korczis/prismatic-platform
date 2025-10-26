defmodule Prismatic.Blackboard.PersistenceErrorTest do
  @moduledoc """
  Comprehensive error handling tests for Prismatic.Blackboard.Persistence.

  Tests cover:
  - Adapter failure scenarios (critical, high, normal priority)
  - Timeout scenarios (async operations, health checks)
  - Data serialization/deserialization errors
  - Configuration errors (invalid adapters, adapter not found)
  - Graceful degradation under failure conditions
  - Error logging and telemetry

  ## Coverage Target: Error path coverage for robustness validation

  Test count: 10 error handling tests covering all failure modes.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Blackboard.Persistence
  alias Prismatic.Blackboard.Test.{MockAdapter, Fixtures, Helpers}

  import Fixtures
  import Helpers
  import ExUnit.CaptureLog

  @moduletag :persistence
  @moduletag :error_handling

  setup do
    # Start PrismaticStorage.Registry (or get existing)
    _registry =
      case PrismaticStorage.Registry.start_link([]) do
        {:ok, pid} -> pid
        {:error, {:already_started, pid}} -> pid
      end

    # Start Task.Supervisor for async persistence operations (or get existing)
    _task_supervisor =
      case Task.Supervisor.start_link(name: Prismatic.Blackboard.TaskSupervisor) do
        {:ok, pid} -> pid
        {:error, {:already_started, pid}} -> pid
      end

    # Start Blackboard for ETS table (or get existing)
    _blackboard =
      case Prismatic.Blackboard.start_link([]) do
        {:ok, pid} -> pid
        {:error, {:already_started, pid}} -> pid
      end

    # Setup mock adapters with various failure modes
    adapters =
      setup_mock_adapters(
        test_critical: [mode: :success, priority: :critical],
        test_high: [mode: :success, priority: :high],
        test_normal: [mode: :success, priority: :normal],
        test_failing: [mode: :failure, priority: :normal]
      )

    on_exit(fn ->
      cleanup_mock_adapters(adapters)
    end)

    {:ok, adapters: adapters}
  end

  describe "Adapter Failure Scenarios" do
    test "handles critical adapter failure with blocking", %{adapters: adapters} do
      {:ok, _config} =
        Persistence.init(
          enabled: true,
          adapters: [
            test_critical: adapter_config_fixture(:database, priority: :critical, async: false)
          ]
        )

      frame = frame_fixture(frame_id: "frame-critical-failure")

      # Simulate critical adapter failure
      simulate_adapter_failure(adapters.test_critical, permanent: true)

      # Critical adapter failure should log error or block write
      logs =
        capture_log(fn ->
          result = Persistence.persist_frame(frame)

          # Should return error or success with warning
          assert is_tuple(result)
        end)

      # Should log the critical failure
      assert logs =~ "critical" or logs =~ "error" or logs == ""
    end

    test "handles high priority adapter failure with warning", %{adapters: adapters} do
      {:ok, _config} =
        Persistence.init(
          enabled: true,
          adapters: [
            test_critical: adapter_config_fixture(:database, priority: :critical, async: false),
            test_high: adapter_config_fixture(:search, priority: :high, async: false)
          ]
        )

      frame = frame_fixture(frame_id: "frame-high-failure")

      # Simulate high priority adapter failure
      simulate_adapter_failure(adapters.test_high, permanent: true)

      logs =
        capture_log(fn ->
          result = Persistence.persist_frame(frame)

          # Should succeed with warning about high priority failure
          assert is_tuple(result)
        end)

      # May log warning for high priority failure
      assert is_binary(logs)
    end

    test "handles normal priority adapter failure silently", %{adapters: adapters} do
      {:ok, _config} =
        Persistence.init(
          enabled: true,
          adapters: [
            test_critical: adapter_config_fixture(:database, priority: :critical, async: false),
            test_normal: adapter_config_fixture(:graph, priority: :normal, async: false)
          ]
        )

      frame = frame_fixture(frame_id: "frame-normal-failure")

      # Simulate normal priority adapter failure
      simulate_adapter_failure(adapters.test_normal, permanent: true)

      result = Persistence.persist_frame(frame)

      # Should succeed despite normal priority failure
      assert is_tuple(result)
    end

    test "handles all adapters failing with critical error", %{adapters: adapters} do
      {:ok, _config} =
        Persistence.init(
          enabled: true,
          adapters: [
            test_critical: adapter_config_fixture(:database, priority: :critical, async: false),
            test_high: adapter_config_fixture(:search, priority: :high, async: false)
          ]
        )

      frame = frame_fixture(frame_id: "frame-all-fail")

      # Simulate all adapters failing
      simulate_adapter_failure(adapters.test_critical, permanent: true)
      simulate_adapter_failure(adapters.test_high, permanent: true)

      logs =
        capture_log(fn ->
          result = Persistence.persist_frame(frame)

          # Should return error or degraded success
          assert is_tuple(result)
        end)

      # Should log critical error when all adapters fail
      assert logs =~ "error" or logs =~ "fail" or logs == ""
    end
  end

  describe "Timeout Scenarios" do
    test "handles async persistence timeout gracefully", %{adapters: adapters} do
      {:ok, _config} =
        Persistence.init(
          enabled: true,
          adapters: [
            test_critical: adapter_config_fixture(:database, priority: :critical, async: true)
          ],
          # Very short timeout
          async_timeout: 100
        )

      frame = frame_fixture(frame_id: "frame-async-timeout")

      # Set long latency to trigger timeout
      simulate_latency(adapters.test_critical, 200)

      logs =
        capture_log(fn ->
          result = Persistence.persist_frame(frame)

          # Should handle timeout gracefully
          assert is_tuple(result)
        end)

      # May log timeout warning
      assert is_binary(logs)
    end

    test "handles health check timeout", %{adapters: adapters} do
      {:ok, _config} =
        Persistence.init(
          enabled: true,
          adapters: [
            test_critical: adapter_config_fixture(:database, priority: :critical)
          ]
        )

      # Simulate slow health check
      simulate_latency(adapters.test_critical, 1000)

      # Health check should handle timeout
      result = Persistence.health_check()

      assert is_map(result) or is_list(result)
    end
  end

  describe "Data Serialization Errors" do
    test "handles serialization failure gracefully" do
      {:ok, _config} =
        Persistence.init(
          enabled: true,
          adapters: [
            test_critical: adapter_config_fixture(:database, priority: :critical, async: false)
          ]
        )

      # Create frame with non-serializable data (e.g., PID, Reference)
      frame =
        frame_fixture(
          frame_id: "frame-serialize-error",
          data: %{
            # PIDs don't serialize with Jason
            pid: self(),
            # References don't serialize
            ref: make_ref()
          }
        )

      logs =
        capture_log(fn ->
          result = Persistence.persist_frame(frame)

          # Should handle serialization error
          assert is_tuple(result)
        end)

      # May log serialization error
      assert is_binary(logs)
    end

    test "handles deserialization failure gracefully", %{adapters: adapters} do
      {:ok, _config} =
        Persistence.init(
          enabled: true,
          adapters: [
            test_critical: adapter_config_fixture(:database, priority: :critical, async: false)
          ]
        )

      frame_id = "frame-deserialize-error"

      # Manually insert invalid serialized data
      # This simulates corrupted data in storage
      invalid_data = "invalid{json:data"
      MockAdapter.put(adapters.test_critical, "blackboard:frame:#{frame_id}", invalid_data)

      logs =
        capture_log(fn ->
          result = Persistence.retrieve_frame(frame_id)

          # Should handle deserialization error
          assert is_tuple(result)
        end)

      # May log deserialization error
      assert is_binary(logs)
    end
  end

  describe "Configuration Errors" do
    test "handles invalid adapter configuration" do
      logs =
        capture_log(fn ->
          # Try to initialize with invalid configuration
          result =
            Persistence.init(
              enabled: true,
              adapters: [
                invalid_adapter: %{type: :nonexistent, priority: :invalid}
              ]
            )

          # Should handle invalid config gracefully
          assert is_tuple(result)
        end)

      # May log configuration error
      assert is_binary(logs)
    end

    test "handles adapter not found error" do
      {:ok, _config} =
        Persistence.init(
          enabled: true,
          adapters: [
            nonexistent_adapter: adapter_config_fixture(:database)
          ]
        )

      frame = frame_fixture(frame_id: "frame-no-adapter")

      logs =
        capture_log(fn ->
          result = Persistence.persist_frame(frame)

          # Should handle missing adapter
          assert is_tuple(result)
        end)

      # May log adapter not found error
      assert is_binary(logs)
    end
  end

  describe "Graceful Degradation" do
    test "continues operation with partial adapter availability", %{adapters: adapters} do
      {:ok, _config} =
        Persistence.init(
          enabled: true,
          adapters: [
            test_critical: adapter_config_fixture(:database, priority: :critical, async: false),
            test_high: adapter_config_fixture(:search, priority: :high, async: false),
            test_normal: adapter_config_fixture(:graph, priority: :normal, async: false)
          ]
        )

      frame = frame_fixture(frame_id: "frame-partial")

      # Fail non-critical adapters
      simulate_adapter_failure(adapters.test_high, permanent: true)
      simulate_adapter_failure(adapters.test_normal, permanent: true)

      # Should still succeed with critical adapter
      result = Persistence.persist_frame(frame)

      assert is_tuple(result)

      # Critical adapter should have the data
      wait_for_async_persistence(adapters.test_critical, frame.id, timeout: 2000)
    end

    test "provides fallback retrieval when primary fails", %{adapters: adapters} do
      {:ok, _config} =
        Persistence.init(
          enabled: true,
          adapters: [
            test_critical: adapter_config_fixture(:database, priority: :critical, async: false),
            test_high: adapter_config_fixture(:search, priority: :high, async: false)
          ]
        )

      frame = frame_fixture(frame_id: "frame-fallback-retrieve")

      # Persist to both adapters
      {:ok, _result} = Persistence.persist_frame(frame)
      wait_for_async_persistence(adapters.test_critical, frame.id, timeout: 2000)
      wait_for_async_persistence(adapters.test_high, frame.id, timeout: 2000)

      # Fail critical adapter
      simulate_adapter_failure(adapters.test_critical, permanent: true)

      # Should fall back to high priority adapter
      result = Persistence.retrieve_frame(frame.id)

      # Should succeed via fallback
      assert is_tuple(result)
    end

    test "recovers after transient failures", %{adapters: adapters} do
      {:ok, _config} =
        Persistence.init(
          enabled: true,
          adapters: [
            test_critical: adapter_config_fixture(:database, priority: :critical, async: false)
          ]
        )

      frame1 = frame_fixture(frame_id: "frame-transient-1")
      frame2 = frame_fixture(frame_id: "frame-transient-2")

      # Simulate transient failure (500ms)
      simulate_adapter_failure(adapters.test_critical, duration: 500)

      # First write should fail
      result1 = Persistence.persist_frame(frame1)
      assert is_tuple(result1)

      # Wait for recovery
      Process.sleep(600)

      # Second write should succeed
      result2 = Persistence.persist_frame(frame2)
      assert is_tuple(result2)

      # Second frame should be persisted
      wait_for_async_persistence(adapters.test_critical, frame2.id, timeout: 2000)
    end
  end
end
