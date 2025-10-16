defmodule Integration.ApplicationRegistryTest do
  @moduledoc """
  End-to-end integration tests for ApplicationRegistry system.

  Tests complete workflows including:
  - Full registration flow with all components
  - Multi-application coordination
  - MCP/Blackboard synchronization
  - HealthMonitor integration
  - PubSub event propagation
  - Failure and recovery scenarios
  - Performance under load
  """

  use ExUnit.Case, async: false
  import ExUnit.CaptureLog

  alias Prismatic.{ApplicationRegistry, HealthMonitor, RegisteredApplication}
  alias Prismatic.Kernel.Blackboard, as: KernelBlackboard

  # Complete application example
  defmodule WebApp do
    @behaviour RegisteredApplication

    @impl true
    def registration_metadata do
      %{
        name: :web_app,
        display_name: "Web Application",
        version: "1.0.0",
        description: "Phoenix web application",
        category: :service,
        dependencies: [:database, :cache],
        tags: ["web", "production"],
        capabilities: ["http_server", "websockets"]
      }
    end

    @impl true
    def health_check do
      healthy = Process.get(:web_app_healthy, true)

      if healthy do
        {:ok, %{status: :healthy, latency_ms: 10, active_connections: 50}}
      else
        {:error, "Server overloaded"}
      end
    end

    @impl true
    def application_metadata do
      %{
        processes: 100,
        memory_mb: 256.0,
        uptime_seconds: 7200,
        requests_per_second: 500
      }
    end

    @impl true
    def telemetry_events do
      [
        [:web_app, :request, :start],
        [:web_app, :request, :stop],
        [:web_app, :websocket, :connect]
      ]
    end
  end

  defmodule DatabaseApp do
    @behaviour RegisteredApplication

    @impl true
    def registration_metadata do
      %{
        name: :database,
        display_name: "Database Service",
        version: "2.1.0",
        description: "PostgreSQL database adapter",
        category: :infrastructure,
        dependencies: [],
        tags: ["database", "critical"]
      }
    end

    @impl true
    def health_check do
      healthy = Process.get(:database_healthy, true)

      if healthy do
        {:ok, %{status: :healthy, latency_ms: 5, connections: 10}}
      else
        {:error, "Connection pool exhausted"}
      end
    end

    @impl true
    def application_metadata do
      %{
        connections: 10,
        pool_size: 20,
        active_queries: 5
      }
    end

    @impl true
    def telemetry_events do
      [
        [:database, :query, :start],
        [:database, :query, :stop]
      ]
    end
  end

  defmodule CacheApp do
    @behaviour RegisteredApplication

    @impl true
    def registration_metadata do
      %{
        name: :cache,
        display_name: "Cache Service",
        version: "1.5.0",
        description: "Redis cache adapter",
        category: :infrastructure,
        dependencies: [],
        tags: ["cache", "performance"]
      }
    end

    @impl true
    def health_check do
      degraded = Process.get(:cache_degraded, false)

      if degraded do
        {:ok, %{status: :degraded, latency_ms: 100, reason: "high memory usage"}}
      else
        {:ok, %{status: :healthy, latency_ms: 2}}
      end
    end

    @impl true
    def application_metadata do
      %{
        memory_mb: 512.0,
        hit_ratio: 0.95,
        evictions_per_second: 10
      }
    end

    @impl true
    def telemetry_events, do: []
  end

  setup do
    # Start all components with MCP/Blackboard enabled for integration testing
    start_supervised!(
      {ApplicationRegistry,
       enable_mcp_sync: true, enable_blackboard: true, enable_pubsub: true}
    )

    start_supervised!(
      {HealthMonitor,
       check_interval: 100,
       failure_threshold: 3,
       check_timeout: 50,
       parallel_checks: true}
    )

    # Subscribe to all events
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "application_registry")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "health_monitor")

    # Clear process dictionary for test isolation
    Process.put(:web_app_healthy, true)
    Process.put(:database_healthy, true)
    Process.put(:cache_degraded, false)

    :ok
  end

  describe "complete registration flow" do
    test "registers application with all features enabled" do
      assert :ok = ApplicationRegistry.register(WebApp)

      # Verify registration
      assert ApplicationRegistry.registered?(:web_app)

      # Verify PubSub notification
      assert_receive {:application_registered, :web_app, metadata}
      assert metadata.name == :web_app

      # Verify data stored correctly
      {:ok, app_data} = ApplicationRegistry.get_application(:web_app)
      assert app_data.name == :web_app
      assert app_data.module == WebApp
      assert app_data.metadata.version == "1.0.0"
      assert app_data.dependencies == [:database, :cache]

      # Verify initial health status
      assert app_data.health_status.status == :unknown
      assert app_data.health_status.failure_count == 0
    end

    test "registers multiple applications with dependencies" do
      # Register in dependency order
      :ok = ApplicationRegistry.register(DatabaseApp)
      :ok = ApplicationRegistry.register(CacheApp)
      :ok = ApplicationRegistry.register(WebApp)

      # Verify all registered
      {:ok, apps} = ApplicationRegistry.list_applications()
      assert length(apps) == 3

      # Verify dependency tracking
      {:ok, web_data} = ApplicationRegistry.get_application(:web_app)
      assert :database in web_data.dependencies
      assert :cache in web_data.dependencies
    end

    test "health monitor checks registered applications" do
      ApplicationRegistry.register(WebApp)
      ApplicationRegistry.register(DatabaseApp)

      # Trigger health check
      HealthMonitor.trigger_health_check()

      # Wait for check to complete
      assert_receive {:health_check_complete, summary}, 500

      # Verify applications were checked
      assert summary.total >= 2

      # Verify health status updated
      {:ok, web_data} = ApplicationRegistry.get_application(:web_app)
      assert web_data.health_status.status == :healthy
      assert %DateTime{} = web_data.health_status.last_check

      {:ok, db_data} = ApplicationRegistry.get_application(:database)
      assert db_data.health_status.status == :healthy
    end
  end

  describe "MCP/Blackboard integration" do
    test "synchronizes application state to MCP Blackboard" do
      ApplicationRegistry.register(WebApp)

      # Give MCP sync time to complete
      Process.sleep(100)

      # Verify data in Blackboard
      {:ok, blackboard_data} = KernelBlackboard.get("applications", "web_app")

      assert blackboard_data["name"] == "web_app"
      assert blackboard_data["status"] == :unknown
      assert is_map(blackboard_data["metadata"])
      assert is_map(blackboard_data["health"])
    end

    test "updates MCP Blackboard when health changes" do
      ApplicationRegistry.register(WebApp)
      Process.sleep(50)

      # Update health
      ApplicationRegistry.update_health(:web_app, :healthy, %{latency_ms: 10})
      Process.sleep(50)

      # Verify updated in Blackboard
      {:ok, blackboard_data} = KernelBlackboard.get("applications", "web_app")
      assert blackboard_data["status"] == :healthy
    end

    test "removes application from MCP Blackboard on unregister" do
      ApplicationRegistry.register(WebApp)
      Process.sleep(50)

      # Verify exists
      {:ok, _} = KernelBlackboard.get("applications", "web_app")

      # Unregister
      ApplicationRegistry.unregister(:web_app)
      Process.sleep(50)

      # Verify removed
      assert {:error, :not_found} = KernelBlackboard.get("applications", "web_app")
    end

    test "posts registration events to Blackboard" do
      # Get initial frame count
      {:ok, initial_frames} = Prismatic.Blackboard.get_all_frames()
      initial_count = length(initial_frames)

      ApplicationRegistry.register(WebApp)
      Process.sleep(100)

      # Verify new frame posted
      {:ok, frames} = Prismatic.Blackboard.get_all_frames()
      assert length(frames) > initial_count

      # Find registration frame
      registration_frame =
        Enum.find(frames, fn frame ->
          frame.source == "application_registry" and
            get_in(frame.content, [:event_type]) == :application_registered
        end)

      assert registration_frame != nil
      assert get_in(registration_frame.content, [:app_name]) == :web_app
    end
  end

  describe "health monitoring integration" do
    test "monitors application health over multiple cycles" do
      ApplicationRegistry.register(WebApp)

      # Wait for multiple health check cycles
      for _ <- 1..3 do
        assert_receive {:health_check_complete, _}, 500
      end

      # Verify health status stable
      {:ok, app_data} = ApplicationRegistry.get_application(:web_app)
      assert app_data.health_status.status == :healthy
      assert app_data.health_status.failure_count == 0
    end

    test "detects application becoming unhealthy" do
      ApplicationRegistry.register(WebApp)

      # Wait for initial healthy status
      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, _}, 200

      # Make application unhealthy
      Process.put(:web_app_healthy, false)

      # Wait for health checks to detect failure
      for _ <- 1..4 do
        HealthMonitor.trigger_health_check()
        assert_receive {:health_check_complete, _}, 200
      end

      # Verify marked unhealthy
      {:ok, app_data} = ApplicationRegistry.get_application(:web_app)
      assert app_data.health_status.status == :unhealthy
      assert app_data.health_status.failure_count >= 3

      # Verify health change notification
      assert_receive {:health_changed, :web_app, _, :unhealthy, _}, 500
    end

    test "detects application recovery" do
      ApplicationRegistry.register(WebApp)

      # Make unhealthy
      Process.put(:web_app_healthy, false)

      for _ <- 1..4 do
        HealthMonitor.trigger_health_check()
        assert_receive {:health_check_complete, _}, 200
      end

      # Clear messages
      flush_messages()

      # Make healthy again
      Process.put(:web_app_healthy, true)

      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, _}, 200

      # Verify recovered
      {:ok, app_data} = ApplicationRegistry.get_application(:web_app)
      assert app_data.health_status.status == :healthy
      assert app_data.health_status.failure_count == 0

      # Verify recovery notification
      assert_receive {:health_changed, :web_app, :unhealthy, :healthy, _}, 500
    end

    test "handles degraded application status" do
      ApplicationRegistry.register(CacheApp)

      # Make degraded
      Process.put(:cache_degraded, true)

      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, summary}, 200

      # Verify degraded status
      assert summary.degraded >= 1

      {:ok, app_data} = ApplicationRegistry.get_application(:cache)
      assert app_data.health_status.status == :degraded
      assert app_data.health_status.metadata.reason == "high memory usage"
    end
  end

  describe "multi-application scenarios" do
    test "monitors complex dependency graph" do
      # Register all applications
      ApplicationRegistry.register(DatabaseApp)
      ApplicationRegistry.register(CacheApp)
      ApplicationRegistry.register(WebApp)

      # Perform health check
      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, summary}, 500

      # Verify all checked
      assert summary.total == 3
      assert summary.healthy == 3

      # Verify statistics
      {:ok, stats} = ApplicationRegistry.get_statistics()
      assert stats.total_applications == 3
      assert stats.healthy == 3
    end

    test "handles partial failures in dependency chain" do
      ApplicationRegistry.register(DatabaseApp)
      ApplicationRegistry.register(CacheApp)
      ApplicationRegistry.register(WebApp)

      # Make database fail
      Process.put(:database_healthy, false)

      # Run multiple checks
      for _ <- 1..4 do
        HealthMonitor.trigger_health_check()
        assert_receive {:health_check_complete, _}, 200
      end

      # Verify database unhealthy but others healthy
      {:ok, db_data} = ApplicationRegistry.get_application(:database)
      assert db_data.health_status.status == :unhealthy

      {:ok, cache_data} = ApplicationRegistry.get_application(:cache)
      assert cache_data.health_status.status == :healthy

      {:ok, web_data} = ApplicationRegistry.get_application(:web_app)
      assert web_data.health_status.status == :healthy
    end

    test "aggregates health across all applications" do
      ApplicationRegistry.register(DatabaseApp)
      ApplicationRegistry.register(CacheApp)
      ApplicationRegistry.register(WebApp)

      # Make cache degraded and database fail
      Process.put(:cache_degraded, true)
      Process.put(:database_healthy, false)

      for _ <- 1..4 do
        HealthMonitor.trigger_health_check()
        assert_receive {:health_check_complete, _}, 200
      end

      {:ok, status} = HealthMonitor.get_health_status()

      assert status.healthy >= 1
      assert status.degraded >= 1
      assert status.unhealthy >= 1
      assert status.total == 3
    end
  end

  describe "PubSub event propagation" do
    test "broadcasts all lifecycle events" do
      # Registration
      ApplicationRegistry.register(WebApp)
      assert_receive {:application_registered, :web_app, _}

      # Health update
      ApplicationRegistry.update_health(:web_app, :healthy, %{})
      assert_receive {:health_updated, :web_app, :healthy, _}

      # Unregistration
      ApplicationRegistry.unregister(:web_app)
      assert_receive {:application_unregistered, :web_app}
    end

    test "broadcasts health check completion" do
      ApplicationRegistry.register(WebApp)

      HealthMonitor.trigger_health_check()

      assert_receive {:health_check_complete, summary}
      assert is_map(summary)
      assert is_integer(summary.total)
    end

    test "multiple subscribers receive events" do
      # Subscribe additional listener
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "application_registry")

      ApplicationRegistry.register(WebApp)

      # Both subscriptions should receive
      assert_receive {:application_registered, :web_app, _}
      assert_receive {:application_registered, :web_app, _}
    end
  end

  describe "runtime metadata updates" do
    test "updates application metadata dynamically" do
      ApplicationRegistry.register(WebApp)

      # Update metadata
      new_metadata = %{
        processes: 150,
        memory_mb: 300.0,
        custom_metric: "value"
      }

      ApplicationRegistry.update_metadata(:web_app, new_metadata)

      {:ok, app_data} = ApplicationRegistry.get_application(:web_app)
      assert app_data.runtime_metadata.processes == 150
      assert app_data.runtime_metadata.memory_mb == 300.0
      assert app_data.runtime_metadata.custom_metric == "value"
      assert %DateTime{} = app_data.runtime_metadata.updated_at
    end

    test "metadata updates sync to MCP" do
      ApplicationRegistry.register(WebApp)
      Process.sleep(50)

      ApplicationRegistry.update_metadata(:web_app, %{processes: 200})
      Process.sleep(50)

      {:ok, blackboard_data} = KernelBlackboard.get("applications", "web_app")
      assert blackboard_data["runtime"]["processes"] == 200
    end
  end

  describe "error recovery" do
    test "system survives application crash during health check" do
      defmodule CrashingHealthCheck do
        @behaviour RegisteredApplication

        @impl true
        def registration_metadata,
          do: %{
            name: :crasher,
            display_name: "Crasher",
            version: "1.0.0",
            description: "Test"
          }

        @impl true
        def health_check, do: raise("Boom!")

        @impl true
        def application_metadata, do: %{}

        @impl true
        def telemetry_events, do: []
      end

      ApplicationRegistry.register(WebApp)
      ApplicationRegistry.register(CrashingHealthCheck)

      log =
        capture_log(fn ->
          HealthMonitor.trigger_health_check()
          assert_receive {:health_check_complete, summary}, 500

          # WebApp should still be healthy
          {:ok, web_data} = ApplicationRegistry.get_application(:web_app)
          assert web_data.health_status.status == :healthy

          # Crasher should have failures
          {:ok, crasher_data} = ApplicationRegistry.get_application(:crasher)
          assert crasher_data.health_status.failure_count > 0
        end)

      assert log =~ "Health check exception"
    end

    test "handles concurrent registration/unregistration" do
      # Simulate concurrent operations
      tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            ApplicationRegistry.register(WebApp)
            Process.sleep(5)
            ApplicationRegistry.unregister(:web_app)
          end)
        end

      Enum.each(tasks, &Task.await/1)

      # System should still be operational
      assert Process.alive?(Process.whereis(ApplicationRegistry))
      assert Process.alive?(Process.whereis(HealthMonitor))
    end
  end

  describe "performance under load" do
    test "handles many concurrent reads" do
      ApplicationRegistry.register(WebApp)

      tasks =
        for _ <- 1..1000 do
          Task.async(fn ->
            ApplicationRegistry.get_application(:web_app)
          end)
        end

      results = Enum.map(tasks, &Task.await/1)
      assert Enum.all?(results, &match?({:ok, _}, &1))
    end

    test "handles rapid health check triggers" do
      ApplicationRegistry.register(WebApp)
      ApplicationRegistry.register(DatabaseApp)
      ApplicationRegistry.register(CacheApp)

      # Trigger many health checks rapidly
      for _ <- 1..10 do
        HealthMonitor.trigger_health_check()
      end

      # Wait for all to complete
      for _ <- 1..10 do
        assert_receive {:health_check_complete, _}, 1000
      end

      # System should still be healthy
      {:ok, stats} = ApplicationRegistry.get_statistics()
      assert stats.total_applications == 3
    end

    test "handles rapid metadata updates" do
      ApplicationRegistry.register(WebApp)

      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            ApplicationRegistry.update_metadata(:web_app, %{counter: i})
          end)
        end

      Enum.each(tasks, &Task.await/1)

      # Should still be operational
      {:ok, app_data} = ApplicationRegistry.get_application(:web_app)
      assert is_integer(app_data.runtime_metadata.counter)
    end
  end

  describe "complete lifecycle" do
    test "full application lifecycle from start to finish" do
      # 1. Register application
      :ok = ApplicationRegistry.register(WebApp)
      assert_receive {:application_registered, :web_app, _}

      # 2. Health monitoring begins
      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, _}, 200

      {:ok, app_data_healthy} = ApplicationRegistry.get_application(:web_app)
      assert app_data_healthy.health_status.status == :healthy

      # 3. Update runtime metadata
      ApplicationRegistry.update_metadata(:web_app, %{uptime_seconds: 10_000})

      # 4. Application becomes degraded
      Process.put(:cache_degraded, true)
      ApplicationRegistry.update_health(:web_app, :degraded, %{reason: "high load"})
      assert_receive {:health_updated, :web_app, :degraded, _}

      # 5. Application recovers
      Process.put(:cache_degraded, false)
      ApplicationRegistry.update_health(:web_app, :healthy, %{})
      assert_receive {:health_updated, :web_app, :healthy, _}

      # 6. Unregister application
      :ok = ApplicationRegistry.unregister(:web_app)
      assert_receive {:application_unregistered, :web_app}

      # 7. Verify cleanup
      refute ApplicationRegistry.registered?(:web_app)
      assert {:error, :not_found} = ApplicationRegistry.get_application(:web_app)
    end
  end

  # Helper to flush all messages
  defp flush_messages do
    receive do
      _ -> flush_messages()
    after
      50 -> :ok
    end
  end
end
