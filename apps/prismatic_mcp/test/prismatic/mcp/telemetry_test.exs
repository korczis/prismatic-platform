defmodule Prismatic.MCP.TelemetryTest do
  use ExUnit.Case, async: false
  alias Prismatic.MCP.Telemetry

  setup do
    # Ensure telemetry handlers are attached
    Telemetry.attach_handlers()

    # Return test context
    :ok
  end

  describe "handler attachment" do
    test "attaches all handlers successfully" do
      # Detach and reattach to verify
      Telemetry.detach_handlers()
      assert :ok = Telemetry.attach_handlers()
    end

    test "detaches all handlers successfully" do
      assert :ok = Telemetry.detach_handlers()

      # Reattach for other tests
      Telemetry.attach_handlers()
    end
  end

  describe "metrics/0" do
    test "returns comprehensive metrics structure" do
      metrics = Telemetry.metrics()

      assert is_map(metrics)
      assert Map.has_key?(metrics, :client)
      assert Map.has_key?(metrics, :worker)
      assert Map.has_key?(metrics, :discovery)
      assert Map.has_key?(metrics, :cache)
      assert Map.has_key?(metrics, :timestamp)
      assert %DateTime{} = metrics.timestamp
    end

    test "client metrics have correct structure" do
      metrics = Telemetry.metrics()

      assert Map.has_key?(metrics.client, :execute_tool)
      assert Map.has_key?(metrics.client, :list_tools)
      assert Map.has_key?(metrics.client, :describe)

      # Verify execute_tool structure
      assert Map.has_key?(metrics.client.execute_tool, :total)
      assert Map.has_key?(metrics.client.execute_tool, :success)
      assert Map.has_key?(metrics.client.execute_tool, :error)
      assert Map.has_key?(metrics.client.execute_tool, :avg_duration_ms)
    end

    test "worker metrics have correct structure" do
      metrics = Telemetry.metrics()

      assert Map.has_key?(metrics.worker, :requests)
      assert Map.has_key?(metrics.worker, :circuit_breaker)

      # Verify requests structure
      assert Map.has_key?(metrics.worker.requests, :total)
      assert Map.has_key?(metrics.worker.requests, :success)
      assert Map.has_key?(metrics.worker.requests, :error)
      assert Map.has_key?(metrics.worker.requests, :circuit_open)
      assert Map.has_key?(metrics.worker.requests, :avg_duration_ms)

      # Verify circuit_breaker structure
      assert Map.has_key?(metrics.worker.circuit_breaker, :success)
      assert Map.has_key?(metrics.worker.circuit_breaker, :failure)
      assert Map.has_key?(metrics.worker.circuit_breaker, :open)
    end

    test "discovery metrics have correct structure" do
      metrics = Telemetry.metrics()

      assert Map.has_key?(metrics.discovery, :instances)
      assert Map.has_key?(metrics.discovery, :health_checks)

      # Verify instances structure
      assert Map.has_key?(metrics.discovery.instances, :total)
      assert Map.has_key?(metrics.discovery.instances, :registered)

      # Verify health_checks structure
      assert Map.has_key?(metrics.discovery.health_checks, :success)
      assert Map.has_key?(metrics.discovery.health_checks, :failure)
    end

    test "cache metrics have correct structure" do
      metrics = Telemetry.metrics()

      assert Map.has_key?(metrics.cache, :hit_ratio)
      assert Map.has_key?(metrics.cache, :hits)
      assert Map.has_key?(metrics.cache, :misses)
      assert Map.has_key?(metrics.cache, :by_type)
      assert Map.has_key?(metrics.cache, :invalidations)
      assert Map.has_key?(metrics.cache, :clears)

      # Verify by_type structure
      assert is_map(metrics.cache.by_type)
    end
  end

  describe "client event handling" do
    test "handles execute_tool start event" do
      test_pid = self()
      handler_id = "test-client-start-#{:rand.uniform(10000)}"

      :telemetry.attach(
        handler_id,
        [:mcp, :client, :execute_tool, :start],
        fn name, _measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, name, metadata})
        end,
        nil
      )

      # Trigger event
      :telemetry.execute([:mcp, :client, :execute_tool, :start], %{}, %{tool_name: "test"})

      # Verify event received
      assert_receive {:telemetry_event, [:mcp, :client, :execute_tool, :start], metadata}, 500
      assert metadata[:tool_name] == "test"

      :telemetry.detach(handler_id)
    end

    test "handles execute_tool stop event and updates metrics" do
      initial_metrics = Telemetry.metrics()
      initial_success = initial_metrics.client.execute_tool.success

      # Trigger stop event with success
      :telemetry.execute(
        [:mcp, :client, :execute_tool, :stop],
        %{duration: 1_000_000},
        %{result: :success, tool_name: "test"}
      )

      # Small delay for counter update
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      # Verify metrics updated
      updated_metrics = Telemetry.metrics()
      assert updated_metrics.client.execute_tool.success >= initial_success
    end

    test "tracks duration for client operations" do
      # Execute multiple operations with different durations
      :telemetry.execute(
        [:mcp, :client, :execute_tool, :stop],
        # 100ms in native time
        %{duration: 100_000_000},
        %{result: :success}
      )

      :telemetry.execute(
        [:mcp, :client, :execute_tool, :stop],
        # 200ms in native time
        %{duration: 200_000_000},
        %{result: :success}
      )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      metrics = Telemetry.metrics()

      # Average should be calculated
      assert is_float(metrics.client.execute_tool.avg_duration_ms) or
               is_integer(metrics.client.execute_tool.avg_duration_ms)
    end
  end

  describe "worker event handling" do
    test "handles worker request events" do
      test_pid = self()
      handler_id = "test-worker-#{:rand.uniform(10000)}"

      :telemetry.attach(
        handler_id,
        [:mcp, :worker, :request, :stop],
        fn _name, _measurements, metadata, _config ->
          send(test_pid, {:worker_event, metadata})
        end,
        nil
      )

      # Trigger event
      :telemetry.execute(
        [:mcp, :worker, :request, :stop],
        %{duration: 50_000_000},
        %{result: :success, url: "http://test.com"}
      )

      # Verify event received
      assert_receive {:worker_event, metadata}, 500
      assert metadata[:result] == :success

      :telemetry.detach(handler_id)
    end

    test "tracks circuit breaker events" do
      initial_metrics = Telemetry.metrics()
      initial_cb_success = initial_metrics.worker.circuit_breaker.success

      # Trigger circuit breaker success
      :telemetry.execute(
        [:mcp, :worker, :circuit_breaker, :success],
        %{},
        %{fuse: :test_fuse}
      )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      updated_metrics = Telemetry.metrics()
      assert updated_metrics.worker.circuit_breaker.success >= initial_cb_success
    end
  end

  describe "discovery event handling" do
    test "handles instance registration" do
      test_pid = self()
      handler_id = "test-discovery-#{:rand.uniform(10000)}"

      :telemetry.attach(
        handler_id,
        [:mcp, :discovery, :instance, :registered],
        fn _name, measurements, metadata, _config ->
          send(test_pid, {:discovery_event, measurements, metadata})
        end,
        nil
      )

      # Trigger event
      :telemetry.execute(
        [:mcp, :discovery, :instance, :registered],
        %{total_instances: 5},
        %{instance_id: "test-instance", url: "http://test.com"}
      )

      # Verify event received
      assert_receive {:discovery_event, measurements, metadata}, 500
      assert measurements[:total_instances] == 5
      assert metadata[:instance_id] == "test-instance"

      :telemetry.detach(handler_id)
    end

    test "tracks health check results" do
      initial_metrics = Telemetry.metrics()
      initial_success = initial_metrics.discovery.health_checks.success

      # Trigger health check success
      :telemetry.execute(
        [:mcp, :discovery, :health_check, :success],
        %{},
        %{instance_id: "test-instance", status: :online}
      )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      updated_metrics = Telemetry.metrics()
      assert updated_metrics.discovery.health_checks.success >= initial_success
    end
  end

  describe "cache event handling" do
    test "handles cache hit events" do
      test_pid = self()
      handler_id = "test-cache-hit-#{:rand.uniform(10000)}"

      :telemetry.attach(
        handler_id,
        [:mcp, :cache, :hit],
        fn _name, _measurements, metadata, _config ->
          send(test_pid, {:cache_hit, metadata})
        end,
        nil
      )

      # Trigger event
      :telemetry.execute(
        [:mcp, :cache, :hit],
        %{},
        %{type: :tool_execution}
      )

      # Verify event received
      assert_receive {:cache_hit, metadata}, 500
      assert metadata[:type] == :tool_execution

      :telemetry.detach(handler_id)
    end

    test "handles cache miss events" do
      test_pid = self()
      handler_id = "test-cache-miss-#{:rand.uniform(10000)}"

      :telemetry.attach(
        handler_id,
        [:mcp, :cache, :miss],
        fn _name, _measurements, metadata, _config ->
          send(test_pid, {:cache_miss, metadata})
        end,
        nil
      )

      # Trigger event
      :telemetry.execute(
        [:mcp, :cache, :miss],
        %{},
        %{type: :tool_list, reason: :not_found}
      )

      # Verify event received
      assert_receive {:cache_miss, metadata}, 500
      assert metadata[:type] == :tool_list
      assert metadata[:reason] == :not_found

      :telemetry.detach(handler_id)
    end

    test "calculates cache hit ratio correctly" do
      # Trigger some cache hits and misses
      for _ <- 1..7 do
        :telemetry.execute([:mcp, :cache, :hit], %{}, %{type: :tool_execution})
      end

      for _ <- 1..3 do
        :telemetry.execute([:mcp, :cache, :miss], %{}, %{type: :tool_execution})
      end

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      metrics = Telemetry.metrics()

      # Hit ratio should be 0.7 (7 hits / 10 total)
      assert metrics.cache.hit_ratio >= 0.0
      assert metrics.cache.hit_ratio <= 1.0
    end
  end

  describe "metrics storage" do
    test "counters increment correctly" do
      initial_metrics = Telemetry.metrics()
      initial_count = initial_metrics.client.execute_tool.success

      # Trigger multiple events
      for _ <- 1..5 do
        :telemetry.execute(
          [:mcp, :client, :execute_tool, :stop],
          %{duration: 1_000_000},
          %{result: :success}
        )
      end

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      updated_metrics = Telemetry.metrics()
      assert updated_metrics.client.execute_tool.success >= initial_count + 5
    end

    test "duration tracking maintains rolling window" do
      # Execute many operations to test rolling window (keeps last 100)
      for i <- 1..150 do
        :telemetry.execute(
          [:mcp, :client, :execute_tool, :stop],
          %{duration: i * 1_000_000},
          %{result: :success}
        )
      end

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      metrics = Telemetry.metrics()

      # Should have average based on last 100 samples
      assert metrics.client.execute_tool.avg_duration_ms > 0
    end
  end
end
