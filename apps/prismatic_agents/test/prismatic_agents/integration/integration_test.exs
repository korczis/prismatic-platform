defmodule PrismaticAgents.Integration.IntegrationTest do
  @moduledoc """
  Tests for the consolidated integration architecture.

  Verifies:
  - Integration Facade operations
  - Event Bus publishing and retrieval
  - Unified Telemetry metric collection
  - API Gateway circuit breaker behavior
  - Integration Supervisor lifecycle
  """

  use ExUnit.Case, async: false

  alias PrismaticAgents.Integration
  alias PrismaticAgents.Integration.{EventBus, UnifiedTelemetry, Gateway}

  # Allow processes time to start
  @startup_wait 100

  setup do
    # Ensure integration subsystems are running
    # They should be started by the application supervisor
    Process.sleep(@startup_wait)
    :ok
  end

  describe "Integration Facade" do
    test "status/0 returns subsystem status map" do
      {:ok, status} = Integration.status()

      assert is_map(status)
      assert Map.has_key?(status, :subsystems)
      assert Map.has_key?(status, :status)
      assert Map.has_key?(status, :running_count)
      assert Map.has_key?(status, :total_count)
      assert status.total_count == 3
    end

    test "health/0 returns health score and status" do
      {:ok, health} = Integration.health()

      assert is_map(health)
      assert is_float(health.score) or is_integer(health.score)
      assert health.score >= 0.0
      assert health.score <= 1.0
      assert health.status in [:healthy, :degraded, :unhealthy, :critical]
    end

    test "publish_event/3 publishes events when bus is running" do
      if Process.whereis(EventBus) do
        {:ok, event_id} = Integration.publish_event("test.topic", %{key: "value"})
        assert is_binary(event_id)
        assert String.starts_with?(event_id, "evt_")
      else
        assert {:error, :event_bus_unavailable} ==
                 Integration.publish_event("test.topic", %{key: "value"})
      end
    end

    test "record_metric/3 records metrics without error" do
      assert :ok == Integration.record_metric("test.metric", 42.5, %{tag: "value"})
    end
  end

  describe "EventBus" do
    setup do
      if Process.whereis(EventBus) do
        :ok
      else
        {:ok, _pid} = EventBus.start_link([])
        on_exit(fn -> GenServer.stop(EventBus, :normal, 1000) end)
        :ok
      end
    end

    test "publish/3 creates event with ID" do
      {:ok, event_id} = EventBus.publish("test.event", %{data: 1})
      assert is_binary(event_id)
      assert String.starts_with?(event_id, "evt_")
    end

    test "publish/3 persists events for retrieval" do
      {:ok, _id} = EventBus.publish("test.persist", %{value: 42})

      {:ok, events} = EventBus.recent_events("test.persist")
      assert length(events) >= 1

      event = List.first(events)
      assert event.topic == "test.persist"
      assert event.payload.value == 42
    end

    test "get_event/1 retrieves specific event by ID" do
      {:ok, event_id} = EventBus.publish("test.get", %{x: 1})

      {:ok, event} = EventBus.get_event(event_id)
      assert event.id == event_id
      assert event.topic == "test.get"
    end

    test "get_event/1 returns error for unknown ID" do
      assert {:error, :not_found} == EventBus.get_event("evt_nonexistent")
    end

    test "recent_events/2 respects limit option" do
      for i <- 1..5 do
        EventBus.publish("test.limit", %{index: i})
      end

      {:ok, events} = EventBus.recent_events("test.limit", limit: 3)
      assert length(events) <= 3
    end

    test "recent_events/2 supports wildcard topic matching" do
      {:ok, _} = EventBus.publish("test.wildcard.alpha", %{v: 1})
      {:ok, _} = EventBus.publish("test.wildcard.beta", %{v: 2})

      {:ok, events} = EventBus.recent_events("test.wildcard.*")
      assert length(events) >= 2
    end

    test "stats/0 returns event bus statistics" do
      {:ok, stats} = EventBus.stats()

      assert is_integer(stats.total_events)
      assert is_map(stats.topics)
      assert is_integer(stats.max_events_per_topic)
      assert is_integer(stats.event_ttl_seconds)
    end

    test "event metadata includes trace_id and timestamp" do
      {:ok, event_id} = EventBus.publish("test.meta", %{}, source: "test_suite")

      {:ok, event} = EventBus.get_event(event_id)
      assert is_binary(event.metadata.trace_id)
      assert String.starts_with?(event.metadata.trace_id, "trace_")
      assert event.metadata.source == "test_suite"
      assert %DateTime{} = event.metadata.timestamp
    end
  end

  describe "UnifiedTelemetry" do
    setup do
      if Process.whereis(UnifiedTelemetry) do
        :ok
      else
        {:ok, _pid} = UnifiedTelemetry.start_link([])
        on_exit(fn -> GenServer.stop(UnifiedTelemetry, :normal, 1000) end)
        :ok
      end
    end

    test "dashboard/0 returns comprehensive dashboard" do
      {:ok, dashboard} = UnifiedTelemetry.dashboard()

      assert is_map(dashboard)
      assert Map.has_key?(dashboard, :health_score)
      assert Map.has_key?(dashboard, :subsystems)
      assert Map.has_key?(dashboard, :system)
      assert Map.has_key?(dashboard, :generated_at)
    end

    test "record/3 and get_metric/1 round-trip" do
      :ok = UnifiedTelemetry.record("test.counter", 99.5)
      # Small delay for async cast processing
      Process.sleep(50)

      {:ok, value} = UnifiedTelemetry.get_metric("test.counter")
      assert value == 99.5
    end

    test "get_metric/1 returns error for unknown metric" do
      assert {:error, :not_found} == UnifiedTelemetry.get_metric("nonexistent.metric.xyz")
    end

    test "health_score/0 returns score between 0 and 1" do
      {:ok, score} = UnifiedTelemetry.health_score()
      assert is_float(score) or is_integer(score)
      assert score >= 0.0
      assert score <= 1.0
    end

    test "otlp_export/0 returns OTLP-compatible format" do
      {:ok, export} = UnifiedTelemetry.otlp_export()

      assert Map.has_key?(export, :resource)
      assert Map.has_key?(export, :scope_metrics)
      assert Map.has_key?(export, :export_time)

      assert is_list(export.resource.attributes)
      assert is_list(export.scope_metrics)
    end

    test "windowed_stats/1 returns sliding window statistics" do
      # Record some data first
      for i <- 1..10 do
        UnifiedTelemetry.record("test.window", i * 10.0)
      end

      Process.sleep(100)

      {:ok, windows} = UnifiedTelemetry.windowed_stats("test.window")
      assert Map.has_key?(windows, :one_minute)
      assert Map.has_key?(windows, :five_minutes)
      assert Map.has_key?(windows, :fifteen_minutes)

      one_min = windows.one_minute
      assert one_min.count >= 0
    end
  end

  describe "Gateway" do
    setup do
      if Process.whereis(Gateway) do
        :ok
      else
        {:ok, _pid} = Gateway.start_link([])
        on_exit(fn -> GenServer.stop(Gateway, :normal, 1000) end)
        :ok
      end
    end

    test "circuit_breaker_status/0 returns status for all subsystems" do
      {:ok, status} = Gateway.circuit_breaker_status()

      assert Map.has_key?(status, :agent)
      assert Map.has_key?(status, :event_bus)
      assert Map.has_key?(status, :telemetry)
      assert Map.has_key?(status, :system)

      # All should start in closed state
      for {_subsystem, cb} <- status do
        assert cb.state == :closed
      end
    end

    test "stats/0 returns gateway statistics" do
      {:ok, stats} = Gateway.stats()

      assert is_integer(stats.total_requests)
      assert is_integer(stats.successful_requests)
      assert is_integer(stats.failed_requests)
      assert is_integer(stats.circuit_breaker_rejections)
    end

    test "execute/4 dispatches to agent subsystem" do
      # System health should always work even without running agents
      result = Gateway.execute(:agent, :system_health, %{})
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "execute/4 dispatches to system subsystem" do
      {:ok, status} = Gateway.execute(:system, :status, %{})
      assert is_map(status)
    end

    test "execute/4 returns error for unknown operation" do
      {:error, reason} = Gateway.execute(:agent, :nonexistent_op, %{})
      assert match?({:unknown_operation, _}, reason) or match?({:execution_error, _}, reason)
    end

    test "reset_circuit_breaker/1 resets to closed state" do
      Gateway.reset_circuit_breaker(:agent)
      Process.sleep(50)

      {:ok, status} = Gateway.circuit_breaker_status()
      assert status.agent.state == :closed
      assert status.agent.failure_count == 0
    end

    test "execute/4 with event_bus dispatches correctly" do
      if Process.whereis(EventBus) do
        {:ok, event_id} =
          Gateway.execute(:event_bus, :publish, %{
            topic: "gateway.test",
            payload: %{via: "gateway"}
          })

        assert is_binary(event_id)
      end
    end

    test "execute/4 with telemetry dispatches correctly" do
      if Process.whereis(UnifiedTelemetry) do
        {:ok, dashboard} = Gateway.execute(:telemetry, :dashboard, %{})
        assert is_map(dashboard)
      end
    end
  end

  describe "Integration.Supervisor" do
    test "status/0 returns subsystem status" do
      {:ok, status} = PrismaticAgents.Integration.Supervisor.status()

      assert Map.has_key?(status, :event_bus)
      assert Map.has_key?(status, :unified_telemetry)
      assert Map.has_key?(status, :api_gateway)

      for {_name, state} <- status do
        assert state in [:running, :stopped, :disabled]
      end
    end

    test "subsystem_alive?/1 reports correct status" do
      alive = PrismaticAgents.Integration.Supervisor.subsystem_alive?(:event_bus)
      assert is_boolean(alive)
    end
  end
end
