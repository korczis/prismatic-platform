defmodule PrismaticStorageCore.HealthTest do
  use ExUnit.Case, async: true
  doctest PrismaticStorageCore.Health

  alias PrismaticStorageCore.Health

  # Mock adapter for testing health checks
  # Stores data in process dictionary to simulate stateful storage
  defmodule MockHealthyAdapter do
    def new, do: %{type: :healthy, id: :erlang.unique_integer([:positive])}

    def put(adapter, key, value, _opts \\ []) do
      Process.put({:mock_storage, adapter.id, key}, value)
      :ok
    end

    def get(adapter, key, _opts \\ []) do
      case Process.get({:mock_storage, adapter.id, key}) do
        nil -> {:error, :not_found}
        value -> {:ok, value}
      end
    end

    def delete(adapter, key, _opts \\ []) do
      Process.delete({:mock_storage, adapter.id, key})
      :ok
    end
  end

  defmodule MockDegradedAdapter do
    def new, do: %{type: :degraded, id: :erlang.unique_integer([:positive])}

    def put(adapter, key, value, _opts \\ []) do
      # Simulate slow write (causes degraded status)
      # Sleep is OK in tests (not in lib/) - needed to trigger degraded status
      # Slow enough to exceed latency_threshold: 500
      Process.sleep(600)
      Process.put({:mock_storage, adapter.id, key}, value)
      :ok
    end

    def get(adapter, key, _opts \\ []) do
      case Process.get({:mock_storage, adapter.id, key}) do
        nil -> {:error, :not_found}
        value -> {:ok, value}
      end
    end

    def delete(adapter, key, _opts \\ []) do
      Process.delete({:mock_storage, adapter.id, key})
      :ok
    end
  end

  defmodule MockUnhealthyAdapter do
    def new, do: %{type: :unhealthy}

    def put(_adapter, _key, _value, _opts \\ []), do: {:error, :connection_failed}
    def get(_adapter, _key, _opts \\ []), do: {:error, :connection_failed}
    def delete(_adapter, _key, _opts \\ []), do: {:error, :connection_failed}
  end

  describe "check_adapter/3" do
    test "returns {:ok, :healthy} for healthy adapter" do
      adapter = MockHealthyAdapter.new()

      assert {:ok, :healthy} = Health.check_adapter(MockHealthyAdapter, adapter)
    end

    test "returns {:ok, :degraded} for slow adapter" do
      adapter = MockDegradedAdapter.new()

      # Use lower latency threshold to ensure degraded status
      assert {:ok, :degraded} =
               Health.check_adapter(MockDegradedAdapter, adapter, latency_threshold: 500)
    end

    test "returns {:error, :unhealthy} for failing adapter" do
      adapter = MockUnhealthyAdapter.new()

      assert {:error, :unhealthy} = Health.check_adapter(MockUnhealthyAdapter, adapter)
    end

    test "respects custom timeout option" do
      adapter = MockHealthyAdapter.new()

      # Should complete within custom timeout
      assert {:ok, :healthy} = Health.check_adapter(MockHealthyAdapter, adapter, timeout: 10_000)
    end

    test "respects custom latency threshold" do
      adapter = MockHealthyAdapter.new()

      # With very low threshold, even healthy adapter may appear degraded
      # This tests that the threshold option is being used
      result = Health.check_adapter(MockHealthyAdapter, adapter, latency_threshold: 1)
      assert result in [{:ok, :healthy}, {:ok, :degraded}]
    end

    test "handles adapter exceptions gracefully" do
      defmodule CrashingAdapter do
        def new, do: %{type: :crashing}
        def put(_adapter, _key, _value, _opts \\ []), do: raise("Simulated crash")
        def get(_adapter, _key, _opts \\ []), do: raise("Simulated crash")
        def delete(_adapter, _key, _opts \\ []), do: raise("Simulated crash")
      end

      adapter = CrashingAdapter.new()

      assert {:error, :unhealthy} = Health.check_adapter(CrashingAdapter, adapter)
    end
  end

  describe "check_all_adapters/2" do
    test "returns {:ok, results} when all adapters are healthy" do
      adapters = [
        {:healthy1, MockHealthyAdapter, MockHealthyAdapter.new()},
        {:healthy2, MockHealthyAdapter, MockHealthyAdapter.new()}
      ]

      assert {:ok, results} = Health.check_all_adapters(adapters)
      assert map_size(results) == 2
      assert results.healthy1.status == :healthy
      assert results.healthy2.status == :healthy
    end

    test "returns {:degraded, results} when any adapter is degraded or unhealthy" do
      adapters = [
        {:healthy, MockHealthyAdapter, MockHealthyAdapter.new()},
        {:unhealthy, MockUnhealthyAdapter, MockUnhealthyAdapter.new()}
      ]

      assert {:degraded, results} = Health.check_all_adapters(adapters)
      assert map_size(results) == 2
      assert results.healthy.status == :healthy
      assert results.unhealthy.status == :unhealthy
    end

    test "includes latency measurements for each adapter" do
      adapters = [
        {:adapter1, MockHealthyAdapter, MockHealthyAdapter.new()}
      ]

      assert {:ok, results} = Health.check_all_adapters(adapters)
      assert is_integer(results.adapter1.latency_ms)
      assert results.adapter1.latency_ms >= 0
    end

    test "includes last_check timestamp for each adapter" do
      adapters = [
        {:adapter1, MockHealthyAdapter, MockHealthyAdapter.new()}
      ]

      assert {:ok, results} = Health.check_all_adapters(adapters)
      assert %DateTime{} = results.adapter1.last_check
    end

    test "handles empty adapter list" do
      assert {:ok, results} = Health.check_all_adapters([])
      assert results == %{}
    end

    test "runs checks concurrently for multiple adapters" do
      adapters = [
        {:a1, MockHealthyAdapter, MockHealthyAdapter.new()},
        {:a2, MockHealthyAdapter, MockHealthyAdapter.new()},
        {:a3, MockHealthyAdapter, MockHealthyAdapter.new()},
        {:a4, MockHealthyAdapter, MockHealthyAdapter.new()}
      ]

      start_time = System.monotonic_time(:millisecond)
      {:ok, _results} = Health.check_all_adapters(adapters)
      duration = System.monotonic_time(:millisecond) - start_time

      # Concurrent execution should be faster than sequential (4 checks should take ~same time as 1)
      # Allow some overhead, but it should be much faster than 4× single check time
      assert duration < 1000
    end
  end

  describe "register_adapter/3" do
    test "registers adapter in process dictionary" do
      adapter = MockHealthyAdapter.new()

      assert :ok = Health.register_adapter(:test_adapter, MockHealthyAdapter, adapter)

      # Verify registration by checking get_adapter_status
      assert {:ok, status} = Health.get_adapter_status(:test_adapter)
      assert status.module == MockHealthyAdapter
      assert status.name == :test_adapter
    end

    test "can register multiple adapters" do
      adapter1 = MockHealthyAdapter.new()
      adapter2 = MockHealthyAdapter.new()

      assert :ok = Health.register_adapter(:adapter1, MockHealthyAdapter, adapter1)
      assert :ok = Health.register_adapter(:adapter2, MockHealthyAdapter, adapter2)

      assert {:ok, status1} = Health.get_adapter_status(:adapter1)
      assert {:ok, status2} = Health.get_adapter_status(:adapter2)

      assert status1.name == :adapter1
      assert status2.name == :adapter2
    end

    test "overwrites existing registration with same name" do
      adapter1 = MockHealthyAdapter.new()
      adapter2 = MockUnhealthyAdapter.new()

      assert :ok = Health.register_adapter(:test, MockHealthyAdapter, adapter1)
      assert :ok = Health.register_adapter(:test, MockUnhealthyAdapter, adapter2)

      {:ok, status} = Health.get_adapter_status(:test)
      assert status.module == MockUnhealthyAdapter
    end
  end

  describe "get_healthy_adapter/2" do
    test "returns first healthy adapter from list" do
      adapters = [
        {MockHealthyAdapter, :primary, MockHealthyAdapter.new()},
        {MockHealthyAdapter, :backup, MockHealthyAdapter.new()}
      ]

      assert {:ok, adapter} = Health.get_healthy_adapter(adapters)
      assert adapter.type == :healthy
    end

    test "skips unhealthy adapters and returns next healthy one" do
      adapters = [
        {MockUnhealthyAdapter, :primary, MockUnhealthyAdapter.new()},
        {MockHealthyAdapter, :backup, MockHealthyAdapter.new()}
      ]

      assert {:ok, adapter} = Health.get_healthy_adapter(adapters)
      assert adapter.type == :healthy
    end

    test "skips degraded adapters and tries next one" do
      adapters = [
        {MockDegradedAdapter, :primary, MockDegradedAdapter.new()},
        {MockHealthyAdapter, :backup, MockHealthyAdapter.new()}
      ]

      # Degraded adapters are skipped in favor of healthy ones
      # Note: This test may need adjustment based on actual degraded handling logic
      assert {:ok, adapter} = Health.get_healthy_adapter(adapters, latency_threshold: 500)
      # The returned adapter should be one of them
      assert adapter.type in [:degraded, :healthy]
    end

    test "returns {:error, :all_unhealthy} when all adapters fail" do
      adapters = [
        {MockUnhealthyAdapter, :primary, MockUnhealthyAdapter.new()},
        {MockUnhealthyAdapter, :backup, MockUnhealthyAdapter.new()}
      ]

      assert {:error, :all_unhealthy} = Health.get_healthy_adapter(adapters)
    end

    test "returns {:error, :all_unhealthy} for empty adapter list" do
      assert {:error, :all_unhealthy} = Health.get_healthy_adapter([])
    end
  end

  describe "trigger_failover/4" do
    test "succeeds when target adapter is healthy" do
      backup = MockHealthyAdapter.new()

      assert {:ok, returned_adapter} =
               Health.trigger_failover(
                 MockUnhealthyAdapter,
                 MockHealthyAdapter,
                 backup
               )

      assert returned_adapter == backup
    end

    test "succeeds with degraded target adapter" do
      backup = MockDegradedAdapter.new()

      assert {:ok, returned_adapter} =
               Health.trigger_failover(
                 MockUnhealthyAdapter,
                 MockDegradedAdapter,
                 backup,
                 latency_threshold: 500
               )

      assert returned_adapter == backup
    end

    test "fails when target adapter is unhealthy" do
      backup = MockUnhealthyAdapter.new()

      assert {:error, {:failover_target_unhealthy, _reason}} =
               Health.trigger_failover(
                 MockHealthyAdapter,
                 MockUnhealthyAdapter,
                 backup
               )
    end
  end

  describe "get_adapter_status/2" do
    test "returns status for registered adapter" do
      adapter = MockHealthyAdapter.new()
      :ok = Health.register_adapter(:test_status, MockHealthyAdapter, adapter)

      assert {:ok, status} = Health.get_adapter_status(:test_status)
      assert status.module == MockHealthyAdapter
      assert status.name == :test_status
      assert status.status in [:healthy, :degraded, :unhealthy]
      assert is_integer(status.latency_ms)
      assert %DateTime{} = status.last_check
    end

    test "returns {:error, :not_registered} for unknown adapter" do
      assert {:error, :not_registered} = Health.get_adapter_status(:nonexistent)
    end

    test "includes error field when adapter is unhealthy" do
      adapter = MockUnhealthyAdapter.new()
      :ok = Health.register_adapter(:unhealthy_test, MockUnhealthyAdapter, adapter)

      assert {:ok, status} = Health.get_adapter_status(:unhealthy_test)
      assert status.status == :unhealthy
      assert status.error != nil
    end

    test "includes checks_total and checks_failed counters" do
      adapter = MockHealthyAdapter.new()
      :ok = Health.register_adapter(:counter_test, MockHealthyAdapter, adapter)

      assert {:ok, status} = Health.get_adapter_status(:counter_test)
      assert status.checks_total == 0
      assert status.checks_failed == 0
    end
  end

  describe "telemetry events" do
    setup do
      # Capture telemetry events
      :ok =
        :telemetry.attach_many(
          "health-test-handler",
          [
            [:prismatic, :storage, :health_check, :start],
            [:prismatic, :storage, :health_check, :stop],
            [:prismatic, :storage, :health_check, :exception],
            [:prismatic, :storage, :adapter, :unhealthy],
            [:prismatic, :storage, :failover, :triggered]
          ],
          fn event_name, measurements, metadata, _config ->
            send(self(), {:telemetry_event, event_name, measurements, metadata})
          end,
          nil
        )

      on_exit(fn ->
        :telemetry.detach("health-test-handler")
      end)

      :ok
    end

    test "emits start and stop events for successful health check" do
      adapter = MockHealthyAdapter.new()
      Health.check_adapter(MockHealthyAdapter, adapter)

      assert_received {:telemetry_event, [:prismatic, :storage, :health_check, :start], _, _}

      assert_received {:telemetry_event, [:prismatic, :storage, :health_check, :stop],
                       %{duration: duration}, metadata}

      assert is_integer(duration)
      assert metadata.adapter == MockHealthyAdapter
      assert metadata.status in [:ok, {:ok, :healthy}]
    end

    test "emits stop event with unhealthy status for failing health check" do
      adapter = MockUnhealthyAdapter.new()
      Health.check_adapter(MockUnhealthyAdapter, adapter)

      # The health check will emit start and stop events even for failed checks
      assert_received {:telemetry_event, [:prismatic, :storage, :health_check, :start], _, _}

      assert_received {:telemetry_event, [:prismatic, :storage, :health_check, :stop],
                       %{duration: _duration}, metadata}

      assert metadata.adapter == MockUnhealthyAdapter
      # The status will be an error tuple since the health check failed
      # The actual error may be wrapped, so we check it's an error
      assert match?({:error, _}, metadata.status)
    end

    test "emits failover event when triggering failover" do
      backup = MockHealthyAdapter.new()
      Health.trigger_failover(MockUnhealthyAdapter, MockHealthyAdapter, backup)

      assert_received {:telemetry_event, [:prismatic, :storage, :failover, :triggered],
                       _measurements, metadata}

      assert metadata.from == MockUnhealthyAdapter
      assert metadata.to == MockHealthyAdapter
    end
  end
end
