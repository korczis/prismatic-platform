defmodule PrismaticStorage.FallbackCoordinatorTest do
  use ExUnit.Case, async: false
  doctest PrismaticStorage.FallbackCoordinator

  alias PrismaticStorage.FallbackCoordinator

  setup do
    # Start the FallbackCoordinator if not already running
    case Process.whereis(FallbackCoordinator) do
      nil ->
        {:ok, pid} = start_supervised(FallbackCoordinator)
        {:ok, coordinator: pid}

      pid ->
        {:ok, coordinator: pid}
    end
  end

  describe "adapter_available?/1" do
    test "returns true for healthy adapters" do
      FallbackCoordinator.report_health(:meilisearch, :healthy)
      Process.sleep(50)
      assert FallbackCoordinator.adapter_available?(:meilisearch)
    end

    test "returns false for unavailable adapters" do
      FallbackCoordinator.report_health(:kuzudb, :unavailable)
      Process.sleep(50)
      refute FallbackCoordinator.adapter_available?(:kuzudb)
    end

    test "returns false for degraded adapters" do
      FallbackCoordinator.report_health(:redis, :degraded)
      Process.sleep(50)
      refute FallbackCoordinator.adapter_available?(:redis)
    end
  end

  describe "get_fallback_adapter/1" do
    test "returns :ets for meilisearch" do
      assert FallbackCoordinator.get_fallback_adapter(:meilisearch) == :ets
    end

    test "returns :ets for kuzudb" do
      assert FallbackCoordinator.get_fallback_adapter(:kuzudb) == :ets
    end

    test "returns :ets for redis" do
      assert FallbackCoordinator.get_fallback_adapter(:redis) == :ets
    end

    test "returns :ets for ecto" do
      assert FallbackCoordinator.get_fallback_adapter(:ecto) == :ets
    end

    test "returns nil for ets (no fallback)" do
      assert FallbackCoordinator.get_fallback_adapter(:ets) == nil
    end
  end

  describe "route_operation/2" do
    test "routes to primary adapter when healthy" do
      FallbackCoordinator.report_health(:meilisearch, :healthy)
      Process.sleep(50)

      assert {:ok, :meilisearch} =
               FallbackCoordinator.route_operation(:search, :meilisearch)
    end

    test "routes to fallback when adapter unavailable" do
      FallbackCoordinator.report_health(:meilisearch, :unavailable)
      Process.sleep(50)

      assert {:fallback, :ets, _reason} =
               FallbackCoordinator.route_operation(:search, :meilisearch)
    end

    test "routes to fallback when adapter degraded" do
      FallbackCoordinator.report_health(:kuzudb, :degraded)
      Process.sleep(50)

      assert {:fallback, :ets, _reason} =
               FallbackCoordinator.route_operation(:graph_query, :kuzudb)
    end

    test "emits telemetry event on fallback" do
      # Attach telemetry handler
      test_pid = self()

      :telemetry.attach(
        "test-fallback-handler",
        [:storage, :adapter, :fallback],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, measurements, metadata})
        end,
        nil
      )

      FallbackCoordinator.report_health(:redis, :unavailable)
      Process.sleep(50)

      FallbackCoordinator.route_operation(:cache, :redis)

      assert_receive {:telemetry, measurements, metadata}, 1000

      assert measurements.count == 1
      assert metadata.original_adapter == :redis
      assert metadata.fallback_adapter == :ets
      assert metadata.operation == :cache

      :telemetry.detach("test-fallback-handler")
    end

    test "returns error when no fallback available" do
      FallbackCoordinator.report_health(:ets, :unavailable)
      Process.sleep(50)

      assert {:error, :no_fallback_available} =
               FallbackCoordinator.route_operation(:read, :ets)
    end
  end

  describe "report_health/2" do
    test "updates adapter status" do
      FallbackCoordinator.report_health(:meilisearch, :degraded)
      Process.sleep(50)

      health = FallbackCoordinator.get_health_status()
      assert health[:meilisearch] == :degraded
    end

    test "emits telemetry event on status change" do
      test_pid = self()

      :telemetry.attach(
        "test-status-change-handler",
        [:storage, :adapter, :status_change],
        fn _event, _measurements, metadata, _config ->
          send(test_pid, {:status_change, metadata})
        end,
        nil
      )

      FallbackCoordinator.report_health(:meilisearch, :healthy)
      Process.sleep(50)
      FallbackCoordinator.report_health(:meilisearch, :unavailable)
      Process.sleep(50)

      assert_receive {:status_change, metadata}, 1000
      assert metadata.adapter == :meilisearch
      assert metadata.old_status == :healthy
      assert metadata.new_status == :unavailable

      :telemetry.detach("test-status-change-handler")
    end

    test "handles multiple rapid health updates" do
      for i <- 1..10 do
        status = if rem(i, 2) == 0, do: :healthy, else: :degraded
        FallbackCoordinator.report_health(:kuzudb, status)
      end

      Process.sleep(100)

      # Should have the last status
      health = FallbackCoordinator.get_health_status()
      assert health[:kuzudb] == :degraded
    end
  end

  describe "get_health_status/0" do
    test "returns status of all adapters" do
      health = FallbackCoordinator.get_health_status()

      assert is_map(health)
      assert Map.has_key?(health, :ets)
      assert Map.has_key?(health, :ecto)
      assert Map.has_key?(health, :meilisearch)
      assert Map.has_key?(health, :kuzudb)
      assert Map.has_key?(health, :redis)
    end

    test "returns updated statuses" do
      FallbackCoordinator.report_health(:meilisearch, :unavailable)
      FallbackCoordinator.report_health(:kuzudb, :healthy)
      Process.sleep(50)

      health = FallbackCoordinator.get_health_status()

      assert health[:meilisearch] == :unavailable
      assert health[:kuzudb] == :healthy
    end
  end

  describe "integration with CircuitBreaker" do
    test "updates status based on circuit breaker state" do
      # This test verifies the periodic health check integration
      # The FallbackCoordinator checks circuit breaker status every 30 seconds

      # Manually trigger a health check by sending the message
      send(Process.whereis(FallbackCoordinator), :health_check)
      Process.sleep(100)

      health = FallbackCoordinator.get_health_status()

      # All adapters should have some status
      assert is_map(health)

      Enum.each([:meilisearch, :kuzudb, :redis, :ecto], fn adapter ->
        assert Map.has_key?(health, adapter)
        assert health[adapter] in [:healthy, :degraded, :unavailable]
      end)
    end
  end

  describe "fallback scenario: Meilisearch down" do
    test "routes search operations to ETS when Meilisearch unavailable" do
      # Simulate Meilisearch being down
      FallbackCoordinator.report_health(:meilisearch, :unavailable)
      Process.sleep(50)

      # Attempt search operation
      result = FallbackCoordinator.route_operation(:search, :meilisearch)

      assert {:fallback, :ets, _reason} = result
      {_, fallback_adapter, _} = result
      assert fallback_adapter == :ets
    end
  end

  describe "fallback scenario: KuzuDB down" do
    test "routes graph queries to ETS when KuzuDB unavailable" do
      # Simulate KuzuDB being down
      FallbackCoordinator.report_health(:kuzudb, :unavailable)
      Process.sleep(50)

      # Attempt graph query
      result = FallbackCoordinator.route_operation(:graph_query, :kuzudb)

      assert {:fallback, :ets, _reason} = result
    end
  end

  describe "fallback scenario: Redis down" do
    test "routes cache operations to ETS when Redis unavailable" do
      # Simulate Redis being down
      FallbackCoordinator.report_health(:redis, :unavailable)
      Process.sleep(50)

      # Attempt cache operation
      result = FallbackCoordinator.route_operation(:cache, :redis)

      assert {:fallback, :ets, _reason} = result
    end
  end

  describe "error handling" do
    test "handles concurrent health reports gracefully" do
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            adapter = Enum.random([:meilisearch, :kuzudb, :redis])
            status = Enum.random([:healthy, :degraded, :unavailable])
            FallbackCoordinator.report_health(adapter, status)
          end)
        end

      Task.await_many(tasks)
      Process.sleep(100)

      # Should still be able to get health status
      health = FallbackCoordinator.get_health_status()
      assert is_map(health)
    end

    test "handles concurrent route operations gracefully" do
      tasks =
        for _i <- 1..50 do
          Task.async(fn ->
            adapter = Enum.random([:meilisearch, :kuzudb, :redis])
            operation = Enum.random([:read, :write, :search])
            FallbackCoordinator.route_operation(operation, adapter)
          end)
        end

      results = Task.await_many(tasks)

      # All operations should return valid results
      Enum.each(results, fn result ->
        assert match?({:ok, _}, result) or match?({:fallback, _, _}, result) or
                 match?({:error, _}, result)
      end)
    end
  end
end
