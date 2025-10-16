defmodule Prismatic.ApplicationRegistryTest do
  @moduledoc """
  Comprehensive unit tests for ApplicationRegistry GenServer.

  Tests cover:
  - GenServer lifecycle management
  - Application registration/unregistration
  - Health status tracking
  - ETS operations and concurrency
  - MCP/Blackboard synchronization
  - PubSub event notifications
  - Telemetry instrumentation
  - Error handling and edge cases
  """

  use ExUnit.Case, async: false
  import ExUnit.CaptureLog

  alias Prismatic.ApplicationRegistry
  alias Prismatic.RegisteredApplication

  # Test application implementing RegisteredApplication behaviour
  defmodule TestApp do
    @behaviour Prismatic.RegisteredApplication

    @impl true
    def registration_metadata do
      %{
        name: :test_app,
        display_name: "Test Application",
        version: "1.0.0",
        description: "Test application for registry testing",
        category: :test,
        dependencies: [],
        tags: ["test"],
        capabilities: ["testing"]
      }
    end

    @impl true
    def health_check do
      case Process.get(:health_status, :healthy) do
        :healthy -> {:ok, %{status: :healthy, latency_ms: 5}}
        :degraded -> {:ok, %{status: :degraded, latency_ms: 150}}
        :unhealthy -> {:error, "Service unavailable"}
        :timeout -> Process.sleep(:infinity)
      end
    end

    @impl true
    def application_metadata do
      %{
        processes: 10,
        memory_mb: 50.5,
        uptime_seconds: 3600
      }
    end

    @impl true
    def telemetry_events do
      [
        [:test_app, :request, :start],
        [:test_app, :request, :stop],
        [:test_app, :worker, :processing]
      ]
    end
  end

  defmodule TestAppWithDependencies do
    @behaviour Prismatic.RegisteredApplication

    @impl true
    def registration_metadata do
      %{
        name: :dependent_app,
        display_name: "Dependent Application",
        version: "1.0.0",
        description: "Application with dependencies",
        category: :test,
        dependencies: [:test_app, :database]
      }
    end

    @impl true
    def health_check do
      {:ok, %{status: :healthy, latency_ms: 10}}
    end

    @impl true
    def application_metadata do
      %{processes: 5, memory_mb: 25.0}
    end

    @impl true
    def telemetry_events, do: []
  end

  defmodule InvalidApp do
    @behaviour Prismatic.RegisteredApplication

    @impl true
    def registration_metadata do
      %{
        name: :invalid_app
        # Missing required fields
      }
    end

    @impl true
    def health_check, do: {:ok, %{status: :healthy}}

    @impl true
    def application_metadata, do: %{}

    @impl true
    def telemetry_events, do: []
  end

  setup do
    # Start a fresh ApplicationRegistry for each test
    start_supervised!({ApplicationRegistry, enable_mcp_sync: false, enable_blackboard: false})

    # Subscribe to PubSub events
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "application_registry")

    # Setup telemetry handler for testing
    telemetry_events = []
    handler_id = :test_telemetry_handler

    :telemetry.attach_many(
      handler_id,
      [
        [:prismatic, :application_registry, :registered],
        [:prismatic, :application_registry, :unregistered],
        [:prismatic, :application_registry, :health_updated]
      ],
      fn event, measurements, metadata, _config ->
        send(self(), {:telemetry_event, event, measurements, metadata})
      end,
      nil
    )

    on_exit(fn ->
      :telemetry.detach(handler_id)
    end)

    {:ok, telemetry_events: telemetry_events}
  end

  describe "start_link/1" do
    test "starts GenServer successfully with default options" do
      # Already started in setup
      assert Process.whereis(ApplicationRegistry) != nil
      assert Process.alive?(Process.whereis(ApplicationRegistry))
    end

    test "creates ETS table with correct options" do
      assert :ets.info(:application_registry) != :undefined
      info = :ets.info(:application_registry)

      assert info[:type] == :set
      assert info[:protection] == :public
      assert info[:named_table] == true
      assert info[:read_concurrency] == true
      assert info[:write_concurrency] == true
    end

    test "initializes state with configuration options" do
      # Verify through API that registry is operational
      {:ok, stats} = ApplicationRegistry.get_statistics()
      assert stats.total_applications == 0
    end
  end

  describe "register/1" do
    test "successfully registers application with valid metadata" do
      assert :ok = ApplicationRegistry.register(TestApp)

      # Verify application is registered
      assert ApplicationRegistry.registered?(:test_app)

      # Verify application data
      {:ok, app_data} = ApplicationRegistry.get_application(:test_app)
      assert app_data.name == :test_app
      assert app_data.module == TestApp
      assert app_data.metadata.version == "1.0.0"
      assert app_data.metadata.display_name == "Test Application"
    end

    test "emits telemetry event on successful registration" do
      ApplicationRegistry.register(TestApp)

      assert_receive {:telemetry_event, [:prismatic, :application_registry, :registered],
                      %{system_time: _}, metadata}

      assert metadata.app == :test_app
      assert metadata.module == TestApp
      assert metadata.metadata.version == "1.0.0"
    end

    test "broadcasts PubSub event on registration" do
      ApplicationRegistry.register(TestApp)

      assert_receive {:application_registered, :test_app, metadata}
      assert metadata.name == :test_app
      assert metadata.version == "1.0.0"
    end

    test "rejects registration with invalid metadata" do
      log =
        capture_log(fn ->
          {:error, reason} = ApplicationRegistry.register(InvalidApp)
          assert reason == {:invalid_metadata, "Missing required field: display_name"}
        end)

      assert log =~ "Invalid registration metadata"
    end

    test "allows re-registration of same application (update)" do
      assert :ok = ApplicationRegistry.register(TestApp)
      assert :ok = ApplicationRegistry.register(TestApp)

      # Should still be registered once
      {:ok, apps} = ApplicationRegistry.list_applications()
      assert length(apps) == 1
    end

    test "handles registration with dependencies" do
      # Register dependency first
      :ok = ApplicationRegistry.register(TestApp)

      # Register dependent app
      assert :ok = ApplicationRegistry.register(TestAppWithDependencies)

      {:ok, app_data} = ApplicationRegistry.get_application(:dependent_app)
      assert :test_app in app_data.dependencies
      assert :database in app_data.dependencies
    end

    test "increments registered_count in state" do
      {:ok, stats_before} = ApplicationRegistry.get_statistics()

      ApplicationRegistry.register(TestApp)

      {:ok, stats_after} = ApplicationRegistry.get_statistics()
      assert stats_after.total_applications == stats_before.total_applications + 1
    end

    test "handles application module that raises exception" do
      defmodule CrashingApp do
        @behaviour Prismatic.RegisteredApplication

        @impl true
        def registration_metadata, do: raise("Boom!")

        @impl true
        def health_check, do: {:ok, %{status: :healthy}}

        @impl true
        def application_metadata, do: %{}

        @impl true
        def telemetry_events, do: []
      end

      log =
        capture_log(fn ->
          {:error, reason} = ApplicationRegistry.register(CrashingApp)
          assert {:registration_failed, _} = reason
        end)

      assert log =~ "Registration failed"
    end
  end

  describe "unregister/1" do
    setup do
      :ok = ApplicationRegistry.register(TestApp)
      :ok
    end

    test "successfully unregisters application" do
      assert :ok = ApplicationRegistry.unregister(:test_app)
      refute ApplicationRegistry.registered?(:test_app)
    end

    test "returns error when unregistering non-existent application" do
      assert {:error, :not_found} = ApplicationRegistry.unregister(:nonexistent)
    end

    test "emits telemetry event on unregistration" do
      ApplicationRegistry.unregister(:test_app)

      assert_receive {:telemetry_event, [:prismatic, :application_registry, :unregistered],
                      %{system_time: _}, metadata}

      assert metadata.app == :test_app
    end

    test "broadcasts PubSub event on unregistration" do
      ApplicationRegistry.unregister(:test_app)

      assert_receive {:application_unregistered, :test_app}
    end

    test "removes application from ETS table" do
      ApplicationRegistry.unregister(:test_app)

      assert :ets.lookup(:application_registry, {:app, :test_app}) == []
    end

    test "decrements registered_count in state" do
      {:ok, stats_before} = ApplicationRegistry.get_statistics()

      ApplicationRegistry.unregister(:test_app)

      {:ok, stats_after} = ApplicationRegistry.get_statistics()
      assert stats_after.total_applications == stats_before.total_applications - 1
    end
  end

  describe "get_application/1" do
    test "returns application data for registered application" do
      ApplicationRegistry.register(TestApp)

      {:ok, app_data} = ApplicationRegistry.get_application(:test_app)

      assert app_data.name == :test_app
      assert app_data.module == TestApp
      assert is_map(app_data.metadata)
      assert is_map(app_data.health_status)
      assert is_list(app_data.dependencies)
      assert %DateTime{} = app_data.registered_at
    end

    test "returns error for non-existent application" do
      assert {:error, :not_found} = ApplicationRegistry.get_application(:nonexistent)
    end

    test "includes initial health status" do
      ApplicationRegistry.register(TestApp)

      {:ok, app_data} = ApplicationRegistry.get_application(:test_app)

      assert app_data.health_status.status == :unknown
      assert app_data.health_status.failure_count == 0
      assert app_data.health_status.last_check == nil
    end
  end

  describe "list_applications/0" do
    test "returns empty list when no applications registered" do
      assert {:ok, []} = ApplicationRegistry.list_applications()
    end

    test "returns all registered applications" do
      ApplicationRegistry.register(TestApp)
      ApplicationRegistry.register(TestAppWithDependencies)

      {:ok, apps} = ApplicationRegistry.list_applications()

      assert length(apps) == 2
      assert {:test_app, TestApp} in apps
      assert {:dependent_app, TestAppWithDependencies} in apps
    end
  end

  describe "registered?/1" do
    test "returns true for registered application" do
      ApplicationRegistry.register(TestApp)
      assert ApplicationRegistry.registered?(:test_app) == true
    end

    test "returns false for non-registered application" do
      assert ApplicationRegistry.registered?(:nonexistent) == false
    end
  end

  describe "update_health/3" do
    setup do
      ApplicationRegistry.register(TestApp)
      :ok
    end

    test "updates health status successfully" do
      metadata = %{latency_ms: 100, details: "slow"}

      assert :ok =
               ApplicationRegistry.update_health(:test_app, :degraded, metadata)

      {:ok, app_data} = ApplicationRegistry.get_application(:test_app)

      assert app_data.health_status.status == :degraded
      assert app_data.health_status.metadata.latency_ms == 100
      assert %DateTime{} = app_data.health_status.last_check
    end

    test "returns error for non-existent application" do
      assert {:error, :not_found} =
               ApplicationRegistry.update_health(:nonexistent, :healthy, %{})
    end

    test "emits telemetry event when status changes" do
      ApplicationRegistry.update_health(:test_app, :degraded, %{})

      assert_receive {:telemetry_event, [:prismatic, :application_registry, :health_updated],
                      %{system_time: _}, metadata}

      assert metadata.app == :test_app
      assert metadata.status == :degraded
      assert metadata.previous_status == :unknown
    end

    test "broadcasts PubSub event when status changes" do
      ApplicationRegistry.update_health(:test_app, :degraded, %{reason: "slow"})

      assert_receive {:health_updated, :test_app, :degraded, %{reason: "slow"}}
    end

    test "does not emit events when status unchanged" do
      ApplicationRegistry.update_health(:test_app, :healthy, %{})
      # Clear messages
      receive do
        _ -> :ok
      after
        100 -> :ok
      end

      # Update to same status
      ApplicationRegistry.update_health(:test_app, :healthy, %{})

      refute_receive {:health_updated, _, _, _}, 100
    end
  end

  describe "increment_failure_count/1" do
    setup do
      ApplicationRegistry.register(TestApp)
      :ok
    end

    test "increments failure count from zero" do
      {:ok, count} = ApplicationRegistry.increment_failure_count(:test_app)
      assert count == 1

      {:ok, app_data} = ApplicationRegistry.get_application(:test_app)
      assert app_data.health_status.failure_count == 1
    end

    test "increments failure count multiple times" do
      ApplicationRegistry.increment_failure_count(:test_app)
      ApplicationRegistry.increment_failure_count(:test_app)
      {:ok, count} = ApplicationRegistry.increment_failure_count(:test_app)

      assert count == 3
    end

    test "records last failure timestamp" do
      ApplicationRegistry.increment_failure_count(:test_app)

      {:ok, app_data} = ApplicationRegistry.get_application(:test_app)
      assert %DateTime{} = app_data.health_status.last_failure
    end

    test "returns error for non-existent application" do
      assert {:error, :not_found} =
               ApplicationRegistry.increment_failure_count(:nonexistent)
    end
  end

  describe "reset_failure_count/1" do
    setup do
      ApplicationRegistry.register(TestApp)
      # Set some failures
      ApplicationRegistry.increment_failure_count(:test_app)
      ApplicationRegistry.increment_failure_count(:test_app)
      :ok
    end

    test "resets failure count to zero" do
      assert :ok = ApplicationRegistry.reset_failure_count(:test_app)

      {:ok, app_data} = ApplicationRegistry.get_application(:test_app)
      assert app_data.health_status.failure_count == 0
    end

    test "records last success timestamp" do
      ApplicationRegistry.reset_failure_count(:test_app)

      {:ok, app_data} = ApplicationRegistry.get_application(:test_app)
      assert %DateTime{} = app_data.health_status.last_success
    end

    test "returns error for non-existent application" do
      assert {:error, :not_found} =
               ApplicationRegistry.reset_failure_count(:nonexistent)
    end
  end

  describe "update_metadata/2" do
    setup do
      ApplicationRegistry.register(TestApp)
      :ok
    end

    test "updates runtime metadata successfully" do
      metadata = %{processes: 20, memory_mb: 100.5, custom: "value"}

      assert :ok = ApplicationRegistry.update_metadata(:test_app, metadata)

      {:ok, app_data} = ApplicationRegistry.get_application(:test_app)
      assert app_data.runtime_metadata.processes == 20
      assert app_data.runtime_metadata.memory_mb == 100.5
      assert app_data.runtime_metadata.custom == "value"
    end

    test "merges metadata with existing values" do
      ApplicationRegistry.update_metadata(:test_app, %{field1: "a"})
      ApplicationRegistry.update_metadata(:test_app, %{field2: "b"})

      {:ok, app_data} = ApplicationRegistry.get_application(:test_app)
      assert app_data.runtime_metadata.field1 == "a"
      assert app_data.runtime_metadata.field2 == "b"
    end

    test "includes updated_at timestamp" do
      ApplicationRegistry.update_metadata(:test_app, %{})

      {:ok, app_data} = ApplicationRegistry.get_application(:test_app)
      assert %DateTime{} = app_data.runtime_metadata.updated_at
    end

    test "returns error for non-existent application" do
      assert {:error, :not_found} =
               ApplicationRegistry.update_metadata(:nonexistent, %{})
    end
  end

  describe "get_statistics/0" do
    test "returns statistics for empty registry" do
      {:ok, stats} = ApplicationRegistry.get_statistics()

      assert stats.total_applications == 0
      assert stats.healthy == 0
      assert stats.degraded == 0
      assert stats.unhealthy == 0
      assert stats.unknown == 0
    end

    test "aggregates health statistics correctly" do
      ApplicationRegistry.register(TestApp)
      ApplicationRegistry.register(TestAppWithDependencies)

      ApplicationRegistry.update_health(:test_app, :healthy, %{})

      ApplicationRegistry.update_health(:dependent_app, :degraded, %{})

      {:ok, stats} = ApplicationRegistry.get_statistics()

      assert stats.total_applications == 2
      assert stats.healthy == 1
      assert stats.degraded == 1
      assert stats.unhealthy == 0
    end
  end

  describe "ETS operations" do
    test "concurrent reads work correctly" do
      ApplicationRegistry.register(TestApp)

      # Spawn multiple readers
      tasks =
        for _ <- 1..100 do
          Task.async(fn ->
            ApplicationRegistry.get_application(:test_app)
          end)
        end

      # All should succeed
      results = Enum.map(tasks, &Task.await/1)
      assert Enum.all?(results, &match?({:ok, _}, &1))
    end

    test "concurrent writes maintain consistency" do
      ApplicationRegistry.register(TestApp)

      # Spawn multiple updaters
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            ApplicationRegistry.update_metadata(:test_app, %{counter: i})
            ApplicationRegistry.increment_failure_count(:test_app)
          end)
        end

      Enum.each(tasks, &Task.await/1)

      {:ok, app_data} = ApplicationRegistry.get_application(:test_app)
      # Failure count should be exactly 50
      assert app_data.health_status.failure_count == 50
    end
  end

  describe "PubSub integration" do
    test "subscriber receives all registration events" do
      ApplicationRegistry.register(TestApp)
      assert_receive {:application_registered, :test_app, _}

      ApplicationRegistry.update_health(:test_app, :healthy, %{})
      assert_receive {:health_updated, :test_app, :healthy, _}

      ApplicationRegistry.unregister(:test_app)
      assert_receive {:application_unregistered, :test_app}
    end
  end

  describe "telemetry integration" do
    test "emits all expected telemetry events" do
      ApplicationRegistry.register(TestApp)

      assert_receive {:telemetry_event, [:prismatic, :application_registry, :registered], _, _}

      ApplicationRegistry.update_health(:test_app, :healthy, %{})

      assert_receive {:telemetry_event, [:prismatic, :application_registry, :health_updated], _,
                      _}

      ApplicationRegistry.unregister(:test_app)

      assert_receive {:telemetry_event, [:prismatic, :application_registry, :unregistered], _, _}
    end
  end

  describe "error handling" do
    test "gracefully handles invalid application name types" do
      assert_raise FunctionClauseError, fn ->
        ApplicationRegistry.register("not_a_module")
      end
    end

    test "handles ETS table race conditions gracefully" do
      ApplicationRegistry.register(TestApp)

      # Simulate concurrent unregister
      Task.async(fn -> ApplicationRegistry.unregister(:test_app) end)
      Task.async(fn -> ApplicationRegistry.unregister(:test_app) end)

      Process.sleep(10)

      # Should not crash
      refute ApplicationRegistry.registered?(:test_app)
    end
  end

  describe "GenServer lifecycle" do
    test "survives application unregister during heavy load" do
      ApplicationRegistry.register(TestApp)

      # Create heavy load
      tasks =
        for _ <- 1..1000 do
          Task.async(fn ->
            ApplicationRegistry.get_application(:test_app)
          end)
        end

      # Unregister during load
      ApplicationRegistry.unregister(:test_app)

      # All tasks should complete without crash
      Enum.each(tasks, fn task ->
        result = Task.await(task)
        assert match?({:ok, _} | {:error, :not_found}, result)
      end)

      # GenServer should still be alive
      assert Process.alive?(Process.whereis(ApplicationRegistry))
    end
  end
end
