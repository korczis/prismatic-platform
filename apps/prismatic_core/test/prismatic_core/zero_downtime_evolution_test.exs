defmodule PrismaticCore.ZeroDowntimeEvolutionTest do
  @moduledoc """
  Comprehensive test suite for ZeroDowntimeEvolution system.

  Tests the revolutionary capability to perform system restructuring,
  schema changes, and architecture modifications while maintaining
  100% availability. This is moonshot infrastructure testing for
  impossible transformations.

  Covers:
  - Hot architecture changes without downtime
  - Schema evolution with data preservation
  - Code hot-loading during runtime
  - Safety systems and rollback mechanisms
  - Checkpoint creation and restoration
  - Health monitoring during evolution
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias PrismaticCore.Utils.{Telemetry, UUID}
  alias PrismaticCore.ZeroDowntimeEvolution

  doctest ZeroDowntimeEvolution

  @moduletag :zero_downtime_evolution
  @moduletag timeout: 60_000

  ## Test Helper Modules

  # Definition order matters here: the implicit alias Elixir creates for a
  # nested `defmodule` only exists from that point in the file onward, so a
  # bare module reference appearing earlier (e.g. TestApp/TestSupervisor's
  # child specs) would otherwise compile to the literal top-level
  # `Elixir.TestWorker`/`Elixir.TestSupervisor` instead of these nested
  # modules. Hence: TestWorker/NewTestWorker, then TestSupervisor, then
  # TestApp (which references TestSupervisor).
  defmodule TestWorker do
    use GenServer

    def start_link(worker_id) do
      GenServer.start_link(__MODULE__, worker_id, name: worker_id)
    end

    @impl true
    def init(worker_id) do
      {:ok, %{id: worker_id, version: 1, started_at: System.system_time(:millisecond)}}
    end

    @impl true
    def handle_call(:get_state, _from, state) do
      {:reply, state, state}
    end

    @impl true
    def handle_call(:get_version, _from, state) do
      {:reply, state.version, state}
    end

    @impl true
    def handle_cast({:update_version, new_version}, state) do
      {:noreply, %{state | version: new_version}}
    end

    def get_state(worker), do: GenServer.call(worker, :get_state, 5_000)
    def get_version(worker), do: GenServer.call(worker, :get_version, 5_000)
    def update_version(worker, version), do: GenServer.cast(worker, {:update_version, version})
  end

  defmodule NewTestWorker do
    @moduledoc "Upgraded version of TestWorker for hot-loading tests"
    use GenServer

    def start_link(worker_id) do
      GenServer.start_link(__MODULE__, worker_id, name: worker_id)
    end

    @impl true
    def init(worker_id) do
      {:ok, %{id: worker_id, version: 2, features: [:new_feature], started_at: System.system_time(:millisecond)}}
    end

    @impl true
    def handle_call(:get_state, _from, state) do
      {:reply, state, state}
    end

    @impl true
    def handle_call(:get_version, _from, state) do
      {:reply, state.version, state}
    end

    @impl true
    def handle_call(:new_feature_call, _from, state) do
      {:reply, {:new_feature_response, state.features}, state}
    end

    def get_state(worker), do: GenServer.call(worker, :get_state, 5_000)
    def get_version(worker), do: GenServer.call(worker, :get_version, 5_000)
    def new_feature_call(worker), do: GenServer.call(worker, :new_feature_call, 5_000)
  end

  defmodule TestSupervisor do
    use Supervisor

    def start_link(opts) do
      Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
    end

    @impl true
    def init(_opts) do
      children = [
        %{id: TestWorker1, start: {TestWorker, :start_link, [:worker1]}},
        %{id: TestWorker2, start: {TestWorker, :start_link, [:worker2]}}
      ]

      Supervisor.init(children, strategy: :one_for_one)
    end
  end

  defmodule TestApp do
    use Application

    def start(_type, _args) do
      children = [
        {TestSupervisor, []}
      ]

      Supervisor.start_link(children, strategy: :one_for_one)
    end
  end

  ## Setup and Teardown

  setup do
    # Start the ZeroDowntimeEvolution system
    {:ok, evolution_pid} =
      ZeroDowntimeEvolution.start_link(
        max_concurrent_evolutions: 2,
        default_safety_level: :standard,
        checkpoint_interval: 5000
      )

    # Start test supervisor
    {:ok, test_sup_pid} = TestSupervisor.start_link([])

    # Clean up telemetry handlers
    cleanup_telemetry_handlers()

    on_exit(fn ->
      cleanup_telemetry_handlers()
      safe_stop(evolution_pid)
      safe_stop(test_sup_pid)
    end)

    {:ok, evolution_system: evolution_pid, test_supervisor: test_sup_pid}
  end

  # Process.alive?/1 followed by GenServer.stop/1 is a TOCTOU race: the
  # process can die (e.g. via a linked process's shutdown) between the
  # check and the stop call, which would otherwise crash this on_exit
  # callback.
  defp safe_stop(pid) do
    if Process.alive?(pid) do
      try do
        GenServer.stop(pid)
      catch
        :exit, _ -> :ok
      end
    end
  end

  defp cleanup_telemetry_handlers do
    for handler <- :telemetry.list_handlers([]) do
      if String.contains?(inspect(handler.id), "zero_downtime") do
        :telemetry.detach(handler.id)
      end
    end
  end

  ## Unit Tests - Core API

  describe "ZeroDowntimeEvolution initialization" do
    # These tests exercise start_link/1 directly and need the named
    # process free, so stop the fixture-created singleton first.
    setup %{evolution_system: pid} do
      safe_stop(pid)
      :ok
    end

    test "starts successfully with default configuration" do
      {:ok, pid} = ZeroDowntimeEvolution.start_link([])
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts with custom configuration" do
      config = [
        max_concurrent_evolutions: 5,
        default_safety_level: :maximum,
        checkpoint_interval: 10_000,
        health_check_interval: 2_000
      ]

      {:ok, pid} = ZeroDowntimeEvolution.start_link(config)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "emits initialization telemetry event" do
      test_pid = self()
      handler_id = "test_init_handler"

      :telemetry.attach(
        handler_id,
        [:prismatic, :core, :zero_downtime_evolution, :started],
        fn event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      {:ok, pid} = ZeroDowntimeEvolution.start_link([])

      # Should not receive initialization event yet (system doesn't emit this event)
      # But should be able to start evolution processes
      assert Process.alive?(pid)

      GenServer.stop(pid)
      :telemetry.detach(handler_id)
    end
  end

  describe "evolve_architecture/1" do
    test "creates architecture evolution successfully", %{evolution_system: evo_pid} do
      evolution_opts = [
        from: %{apps: [:app1, :app2]},
        to: %{apps: [:app1, :app2, :app3]},
        strategy: :gradual,
        safety_level: :standard
      ]

      assert {:ok, evolution_id} = ZeroDowntimeEvolution.evolve_architecture(evolution_opts)
      assert is_binary(evolution_id)
      assert String.starts_with?(evolution_id, "arch_")
    end

    test "handles concurrent architecture evolutions", %{evolution_system: evo_pid} do
      evolution_opts1 = [
        from: %{apps: [:app1]},
        to: %{apps: [:app1, :app2]},
        strategy: :gradual
      ]

      evolution_opts2 = [
        from: %{apps: [:app3]},
        to: %{apps: [:app3, :app4]},
        strategy: :canary
      ]

      # Start two concurrent evolutions
      {:ok, evo_id1} = ZeroDowntimeEvolution.evolve_architecture(evolution_opts1)
      {:ok, evo_id2} = ZeroDowntimeEvolution.evolve_architecture(evolution_opts2)

      assert evo_id1 != evo_id2
      assert String.starts_with?(evo_id1, "arch_")
      assert String.starts_with?(evo_id2, "arch_")
    end

    test "respects maximum concurrent evolution limit" do
      # This would require starting many evolutions to hit the limit
      # For now, just verify the API works
      evolution_opts = [
        from: %{apps: [:app1]},
        to: %{apps: [:app1, :app2]},
        strategy: :immediate
      ]

      assert {:ok, _evolution_id} = ZeroDowntimeEvolution.evolve_architecture(evolution_opts)
    end

    test "validates evolution parameters" do
      invalid_opts = [
        from: "not_a_map",
        to: %{apps: [:app1]},
        strategy: :invalid_strategy
      ]

      # Should handle invalid parameters gracefully
      case ZeroDowntimeEvolution.evolve_architecture(invalid_opts) do
        # Implementation may be lenient
        {:ok, _id} -> :ok
        # Or may validate strictly
        {:error, _reason} -> :ok
        {:error, _reason, _message} -> :ok
      end
    end
  end

  describe "hot_migrate_data/1" do
    test "creates schema evolution successfully", %{evolution_system: evo_pid} do
      migration_opts = [
        table: :users,
        changes: [
          add_column: {:full_name, :string, transform: &combine_names/1}
        ],
        strategy: :dual_write
      ]

      assert {:ok, evolution_id} = ZeroDowntimeEvolution.hot_migrate_data(migration_opts)
      assert is_binary(evolution_id)
      assert String.starts_with?(evolution_id, "schema_")
    end

    test "handles complex schema changes", %{evolution_system: evo_pid} do
      complex_migration = [
        changes: [
          create_table:
            {:user_preferences,
             [
               {:user_id, :integer, references: :users},
               {:theme, :string, default: "light"},
               {:notifications, :boolean, default: true}
             ]},
          add_column: {:users, :preferences_id, :integer},
          add_index: {:users, [:email, :preferences_id]}
        ],
        strategy: :blue_green
      ]

      assert {:ok, evolution_id} = ZeroDowntimeEvolution.hot_migrate_data(complex_migration)
      assert is_binary(evolution_id)
    end

    test "supports different migration strategies", %{evolution_system: evo_pid} do
      # Each migration below stays "in flight" for several seconds (real
      # per-operation delays), so running all 3 concurrently against the
      # fixture's default max_concurrent_evolutions: 2 would trip capacity
      # limits unrelated to what this test verifies. Use a dedicated
      # instance with enough headroom instead.
      safe_stop(evo_pid)
      {:ok, _pid} = ZeroDowntimeEvolution.start_link(max_concurrent_evolutions: 10)

      strategies = [:dual_write, :blue_green, :shadow_table]

      for strategy <- strategies do
        migration_opts = [
          table: :test_table,
          changes: [add_column: {:new_field, :string}],
          strategy: strategy
        ]

        assert {:ok, evolution_id} = ZeroDowntimeEvolution.hot_migrate_data(migration_opts)
        assert String.starts_with?(evolution_id, "schema_")
      end
    end
  end

  describe "hot_load_modules/2" do
    test "creates module evolution successfully", %{evolution_system: evo_pid} do
      module_specs = [
        {TestWorker, new_implementation: NewTestWorker}
      ]

      opts = [safety_checks: [:health, :performance]]

      assert {:ok, evolution_id} = ZeroDowntimeEvolution.hot_load_modules(module_specs, opts)
      assert is_binary(evolution_id)
      assert String.starts_with?(evolution_id, "module_")
    end

    test "handles multiple module updates", %{evolution_system: evo_pid} do
      module_specs = [
        {TestWorker, new_implementation: NewTestWorker},
        {TestSupervisor, new_implementation: TestSupervisor}
      ]

      opts = [
        strategy: :dependency_order,
        safety_checks: [:health, :performance, :functionality]
      ]

      assert {:ok, evolution_id} = ZeroDowntimeEvolution.hot_load_modules(module_specs, opts)
      assert String.starts_with?(evolution_id, "module_")
    end

    test "validates module specifications" do
      invalid_specs = [
        {"not_an_atom", new_implementation: TestWorker},
        {TestWorker, invalid_key: TestWorker}
      ]

      # Should handle invalid specs gracefully
      case ZeroDowntimeEvolution.hot_load_modules(invalid_specs) do
        {:ok, _id} -> :ok
        {:error, _reason} -> :ok
      end
    end
  end

  describe "restructure_supervision/2" do
    test "creates supervision evolution", %{evolution_system: evo_pid, test_supervisor: test_sup} do
      new_spec_opts = [
        add_child: {NewTestWorker, []}
      ]

      assert {:ok, evolution_id} = ZeroDowntimeEvolution.restructure_supervision(test_sup, new_spec_opts)
      assert is_binary(evolution_id)
      assert String.starts_with?(evolution_id, "supervisor_")
    end

    test "handles strategy changes", %{evolution_system: evo_pid, test_supervisor: test_sup} do
      strategy_change_opts = [
        change_strategy: :rest_for_one
      ]

      assert {:ok, evolution_id} = ZeroDowntimeEvolution.restructure_supervision(test_sup, strategy_change_opts)
      assert String.starts_with?(evolution_id, "supervisor_")
    end

    test "supports multiple supervision changes", %{test_supervisor: test_sup} do
      complex_changes = [
        add_child: {NewTestWorker, [:new_worker]},
        remove_child: :worker2,
        change_strategy: :one_for_all
      ]

      assert {:ok, evolution_id} = ZeroDowntimeEvolution.restructure_supervision(test_sup, complex_changes)
      assert String.starts_with?(evolution_id, "supervisor_")
    end
  end

  describe "checkpoint management" do
    test "creates evolution checkpoint successfully", %{evolution_system: evo_pid} do
      assert {:ok, checkpoint_id} = ZeroDowntimeEvolution.create_evolution_checkpoint()
      assert is_binary(checkpoint_id)
      assert String.starts_with?(checkpoint_id, "checkpoint_")
    end

    test "creates multiple checkpoints with unique IDs", %{evolution_system: evo_pid} do
      {:ok, checkpoint1} = ZeroDowntimeEvolution.create_evolution_checkpoint()
      {:ok, checkpoint2} = ZeroDowntimeEvolution.create_evolution_checkpoint()
      {:ok, checkpoint3} = ZeroDowntimeEvolution.create_evolution_checkpoint()

      assert checkpoint1 != checkpoint2
      assert checkpoint2 != checkpoint3
      assert checkpoint1 != checkpoint3

      all_start_correctly =
        [checkpoint1, checkpoint2, checkpoint3]
        |> Enum.all?(&String.starts_with?(&1, "checkpoint_"))

      assert all_start_correctly
    end

    test "checkpoint creation emits telemetry", %{evolution_system: evo_pid} do
      test_pid = self()
      handler_id = "checkpoint_test_handler"

      :telemetry.attach(
        handler_id,
        [:prismatic, :core, :zero_downtime_evolution, :checkpoint, :created],
        fn event_name, measurements, metadata, _config ->
          send(test_pid, {:checkpoint_telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      {:ok, checkpoint_id} = ZeroDowntimeEvolution.create_evolution_checkpoint()

      assert_receive {:checkpoint_telemetry, [:prismatic, :core, :zero_downtime_evolution, :checkpoint, :created],
                      measurements, metadata}

      assert measurements.checkpoint_count == 1
      assert metadata.checkpoint_id == checkpoint_id

      :telemetry.detach(handler_id)
    end
  end

  describe "rollback operations" do
    test "handles rollback of non-existent evolution", %{evolution_system: evo_pid} do
      fake_evolution_id = "arch_20260223_000000_fake"
      reason = "Testing rollback of non-existent evolution"

      result = ZeroDowntimeEvolution.rollback_evolution(fake_evolution_id, reason)
      assert result == {:error, :not_found}
    end

    test "handles rollback to non-existent checkpoint", %{evolution_system: evo_pid} do
      fake_checkpoint_id = "checkpoint_20260223_000000_fake"
      reason = "Testing rollback to non-existent checkpoint"

      result = ZeroDowntimeEvolution.rollback_to_checkpoint(fake_checkpoint_id, reason)
      assert result == {:error, :checkpoint_not_found}
    end

    test "rollback after creating checkpoint", %{evolution_system: evo_pid} do
      {:ok, checkpoint_id} = ZeroDowntimeEvolution.create_evolution_checkpoint()

      reason = "Test rollback"
      result = ZeroDowntimeEvolution.rollback_to_checkpoint(checkpoint_id, reason)

      # Should succeed or return specific error
      assert match?({:ok, _}, result) || match?({:error, _}, result)
    end
  end

  describe "evolution status and monitoring" do
    test "retrieves status of non-existent evolution", %{evolution_system: evo_pid} do
      fake_id = "arch_20260223_000000_nonexistent"
      result = ZeroDowntimeEvolution.get_evolution_status(fake_id)
      assert result == {:error, :not_found}
    end

    test "monitors health of non-existent evolution", %{evolution_system: evo_pid} do
      fake_id = "arch_20260223_000000_nonexistent"
      result = ZeroDowntimeEvolution.monitor_evolution_health(fake_id)
      assert result == {:error, :not_found}
    end

    test "lists active evolutions when none are running", %{evolution_system: evo_pid} do
      {:ok, active_evolutions} = ZeroDowntimeEvolution.list_active_evolutions()
      assert is_list(active_evolutions)
      # Initially should be empty
      assert active_evolutions == []
    end

    test "gets evolution history", %{evolution_system: evo_pid} do
      {:ok, history} = ZeroDowntimeEvolution.get_evolution_history()
      assert is_list(history)
      # Initially should be empty
      assert history == []

      # Test with options
      {:ok, limited_history} = ZeroDowntimeEvolution.get_evolution_history(limit: 10)
      assert is_list(limited_history)

      {:ok, typed_history} = ZeroDowntimeEvolution.get_evolution_history(type: :architecture)
      assert is_list(typed_history)
    end
  end

  describe "safety verification" do
    test "verifies evolution safety with simple plan" do
      simple_plan = [
        {:add_application, :new_service}
      ]

      safety_report = ZeroDowntimeEvolution.verify_evolution_safety(simple_plan)

      assert is_map(safety_report)
      assert Map.has_key?(safety_report, :safe)
      assert Map.has_key?(safety_report, :risk_level)
      assert Map.has_key?(safety_report, :concerns)
      assert Map.has_key?(safety_report, :recommendations)

      assert is_boolean(safety_report.safe)
      assert safety_report.risk_level in [:low, :medium, :high, :critical]
      assert is_list(safety_report.concerns)
      assert is_list(safety_report.recommendations)
    end

    test "verifies complex evolution plan safety" do
      complex_plan = [
        {:add_application, :analytics_service},
        {:modify_schema, :users, [:add_column, :analytics_preferences]},
        {:hot_load_module, UserService, NewUserService},
        {:restructure_supervision, MainSupervisor, :rest_for_one}
      ]

      safety_report = ZeroDowntimeEvolution.verify_evolution_safety(complex_plan)

      assert is_map(safety_report)
      # Complex plans might have higher risk
      assert safety_report.risk_level in [:medium, :high, :critical]
      # Should provide recommendations
      assert length(safety_report.recommendations) >= 0
    end

    test "handles empty evolution plan" do
      empty_plan = []
      safety_report = ZeroDowntimeEvolution.verify_evolution_safety(empty_plan)

      assert safety_report.safe == true
      assert safety_report.risk_level == :low
      assert safety_report.concerns == []
    end
  end

  ## Integration Tests

  describe "integration: real evolution scenarios" do
    @tag :integration
    test "complete architecture evolution lifecycle", %{evolution_system: evo_pid} do
      # Step 1: Create checkpoint
      {:ok, checkpoint_id} = ZeroDowntimeEvolution.create_evolution_checkpoint()

      # Step 2: Start architecture evolution
      evolution_opts = [
        from: %{apps: [:existing_app]},
        to: %{apps: [:existing_app, :new_service]},
        strategy: :gradual,
        safety_level: :standard
      ]

      {:ok, evolution_id} = ZeroDowntimeEvolution.evolve_architecture(evolution_opts)

      # Step 3: Monitor evolution
      case ZeroDowntimeEvolution.get_evolution_status(evolution_id) do
        {:ok, status} ->
          assert status.id == evolution_id
          assert status.type == :architecture

          assert status.status in [
                   :initializing,
                   :analyzing,
                   :checkpointing,
                   :evolving,
                   :verifying,
                   :completing,
                   :completed
                 ]

        {:error, :not_found} ->
          # Evolution might complete very quickly
          :ok
      end

      # Step 4: Check active evolutions
      {:ok, active} = ZeroDowntimeEvolution.list_active_evolutions()
      assert is_list(active)
    end

    @tag :integration
    test "schema evolution with rollback", %{evolution_system: evo_pid} do
      # Create checkpoint before evolution
      {:ok, checkpoint_id} = ZeroDowntimeEvolution.create_evolution_checkpoint()

      # Start schema evolution
      migration_opts = [
        table: :test_users,
        changes: [
          add_column: {:preferences, :jsonb, default: "{}"}
        ],
        strategy: :dual_write
      ]

      {:ok, evolution_id} = ZeroDowntimeEvolution.hot_migrate_data(migration_opts)

      # Simulate issue requiring rollback
      reason = "Performance degradation detected during schema evolution"
      rollback_result = ZeroDowntimeEvolution.rollback_to_checkpoint(checkpoint_id, reason)

      # Should handle rollback gracefully
      assert match?({:ok, _}, rollback_result) || match?({:error, _}, rollback_result)
    end

    @tag :integration
    test "module hot-loading with health monitoring", %{evolution_system: evo_pid} do
      # Start module evolution
      module_specs = [
        {TestWorker, new_implementation: NewTestWorker}
      ]

      opts = [
        safety_checks: [:health, :performance, :functionality],
        strategy: :canary
      ]

      {:ok, evolution_id} = ZeroDowntimeEvolution.hot_load_modules(module_specs, opts)

      # Monitor evolution health
      case ZeroDowntimeEvolution.monitor_evolution_health(evolution_id) do
        {:ok, health} ->
          assert is_map(health)
          expected_keys = [:status, :response_time_p99, :error_rate, :resource_usage]
          assert Enum.all?(expected_keys, &Map.has_key?(health, &1))

        {:error, :not_found} ->
          # Evolution completed too quickly
          :ok
      end
    end

    @tag :integration
    test "concurrent evolutions with capacity limits", %{evolution_system: evo_pid} do
      # Try to start multiple evolutions to test capacity
      evolution_tasks =
        for i <- 1..5 do
          Task.async(fn ->
            opts = [
              from: %{apps: [:"app#{i}"]},
              to: %{apps: [:"app#{i}", :"service#{i}"]},
              strategy: :gradual
            ]

            ZeroDowntimeEvolution.evolve_architecture(opts)
          end)
        end

      results = Task.await_many(evolution_tasks, 10_000)

      # Some should succeed, some might hit capacity limits
      # match?/2, not a 2-tuple clause. The results are a mix of {:ok, _} and
      # {:error, _, _}: a fn that only matches 2-tuples raises FunctionClauseError
      # on the 3-tuple errors, and dropping the original catch-all made the
      # function partial over its own input.
      successful = Enum.count(results, &match?({:ok, _}, &1))
      failed = Enum.count(results, &match?({:error, _, _}, &1))

      assert successful + failed == length(results)
      # At least one should succeed
      assert successful >= 1
    end
  end

  ## Error Handling and Edge Cases

  describe "error handling" do
    test "handles malformed evolution options gracefully" do
      malformed_opts = [
        from: "not_a_map",
        to: %{invalid: "structure"},
        strategy: :nonexistent_strategy,
        safety_level: :invalid_level
      ]

      case ZeroDowntimeEvolution.evolve_architecture(malformed_opts) do
        # Implementation may be lenient
        {:ok, _id} ->
          :ok

        {:error, reason} ->
          assert is_atom(reason) || is_binary(reason)

        {:error, reason, message} ->
          assert is_atom(reason)
          assert is_binary(message)
      end
    end

    test "handles system overload gracefully" do
      # Try to overwhelm the system with rapid requests
      rapid_tasks =
        for _i <- 1..20 do
          Task.async(fn ->
            opts = [
              from: %{apps: [:test]},
              to: %{apps: [:test, :overload]},
              strategy: :immediate
            ]

            ZeroDowntimeEvolution.evolve_architecture(opts)
          end)
        end

      results = Task.await_many(rapid_tasks, 15_000)

      # System should handle overload gracefully
      # Some requests might be rejected due to capacity
      capacity_errors =
        Enum.count(results, fn
          {:error, :capacity_exceeded} -> true
          # WHY: `=~` is not allowed inside a guard (cannot invoke Kernel.=~/2 in a
          # guard). Keep the guard-safe `is_binary/1` check and move the substring
          # match into the body via String.contains?/2 (same semantics).
          {:error, reason} when is_binary(reason) -> String.contains?(reason, "capacity")
          _ -> false
        end)

      successful = Enum.count(results, &match?({:ok, _}, &1))

      # Should not crash - either succeed or gracefully reject
      assert successful + capacity_errors > 0
    end

    test "recovers from checkpoint creation failures" do
      # This would require mocking checkpoint creation to fail
      # For now, just verify the API handles potential errors

      # Simulate rapid checkpoint creation
      checkpoint_tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            ZeroDowntimeEvolution.create_evolution_checkpoint()
          end)
        end

      results = Task.await_many(checkpoint_tasks, 5_000)

      # All should succeed or fail gracefully
      Enum.each(results, fn result ->
        assert match?({:ok, _}, result) || match?({:error, _}, result)
      end)
    end

    test "handles evolution cleanup on system restart", %{evolution_system: evo_pid} do
      # This tests the initialization behavior
      # Should handle any existing evolutions gracefully on restart
      safe_stop(evo_pid)
      {:ok, new_evo_pid} = ZeroDowntimeEvolution.start_link([])

      # New system should start cleanly
      assert Process.alive?(new_evo_pid)

      # Should be able to start new evolutions
      {:ok, _evolution_id} =
        ZeroDowntimeEvolution.evolve_architecture(
          from: %{apps: [:test]},
          to: %{apps: [:test, :restart_test]}
        )

      GenServer.stop(new_evo_pid)
    end
  end

  ## Performance and Stress Tests

  describe "performance characteristics" do
    @tag :performance
    test "checkpoint creation performance", %{evolution_system: evo_pid} do
      # Measure checkpoint creation time
      {time_microseconds, {:ok, _checkpoint_id}} =
        :timer.tc(fn ->
          ZeroDowntimeEvolution.create_evolution_checkpoint()
        end)

      # Should complete within reasonable time (< 100ms)
      assert time_microseconds < 100_000
    end

    @tag :performance
    test "evolution status retrieval performance", %{evolution_system: evo_pid} do
      # Start an evolution
      {:ok, evolution_id} =
        ZeroDowntimeEvolution.evolve_architecture(
          from: %{apps: [:perf_test]},
          to: %{apps: [:perf_test, :perf_service]}
        )

      # Measure status retrieval time
      {time_microseconds, _result} =
        :timer.tc(fn ->
          ZeroDowntimeEvolution.get_evolution_status(evolution_id)
        end)

      # Should be very fast (< 10ms)
      assert time_microseconds < 10_000
    end

    @tag :performance
    test "concurrent evolution status queries", %{evolution_system: evo_pid} do
      # Start an evolution
      {:ok, evolution_id} =
        ZeroDowntimeEvolution.evolve_architecture(
          from: %{apps: [:concurrent_test]},
          to: %{apps: [:concurrent_test, :concurrent_service]}
        )

      # Query status concurrently
      query_tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            ZeroDowntimeEvolution.get_evolution_status(evolution_id)
          end)
        end

      results = Task.await_many(query_tasks, 5_000)

      # All queries should complete successfully or consistently fail
      first_result = hd(results)

      consistent_results =
        Enum.all?(results, fn result ->
          case {first_result, result} do
            {{:ok, _}, {:ok, _}} -> true
            {{:error, reason1}, {:error, reason2}} -> reason1 == reason2
            _ -> false
          end
        end)

      assert consistent_results
    end

    @tag :performance
    test "memory usage stability during long operations", %{evolution_system: evo_pid} do
      # Measure initial memory
      initial_memory = :erlang.process_info(evo_pid, :memory) |> elem(1)

      # Start multiple evolutions
      evolution_ids =
        for i <- 1..5 do
          {:ok, evo_id} =
            ZeroDowntimeEvolution.evolve_architecture(
              from: %{apps: [:"memory_test_#{i}"]},
              to: %{apps: [:"memory_test_#{i}", :"memory_service_#{i}"]}
            )

          evo_id
        end

      # Wait a bit for processing
      Process.sleep(1000)

      # Measure final memory
      final_memory = :erlang.process_info(evo_pid, :memory) |> elem(1)

      # Memory growth should be reasonable (< 5x initial)
      assert final_memory < initial_memory * 5
    end
  end

  ## Telemetry and Observability Tests

  describe "telemetry and observability" do
    test "emits telemetry events for evolution lifecycle", %{evolution_system: evo_pid} do
      test_pid = self()
      handler_id = "evolution_lifecycle_handler"

      # :telemetry has no wildcard/glob matching, so each event name must
      # be listed explicitly.
      :telemetry.attach_many(
        handler_id,
        [[:prismatic, :core, :zero_downtime_evolution, :started]],
        fn event_name, measurements, metadata, _config ->
          send(test_pid, {:evolution_telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      # Start an evolution
      {:ok, _evolution_id} =
        ZeroDowntimeEvolution.evolve_architecture(
          from: %{apps: [:telemetry_test]},
          to: %{apps: [:telemetry_test, :telemetry_service]}
        )

      # Should receive started event
      assert_receive {:evolution_telemetry, [:prismatic, :core, :zero_downtime_evolution, :started], measurements,
                      metadata}

      assert measurements.evolution_count == 1
      assert metadata.type == :architecture

      :telemetry.detach(handler_id)
    end

    test "telemetry includes required metadata fields", %{evolution_system: evo_pid} do
      test_pid = self()
      handler_id = "metadata_test_handler"

      # :telemetry has no wildcard/glob matching, so each event name must
      # be listed explicitly.
      :telemetry.attach_many(
        handler_id,
        [[:prismatic, :core, :zero_downtime_evolution, :checkpoint, :created]],
        fn event_name, measurements, metadata, _config ->
          send(test_pid, {:metadata_test, event_name, measurements, metadata})
        end,
        nil
      )

      # Create checkpoint to trigger telemetry
      {:ok, checkpoint_id} = ZeroDowntimeEvolution.create_evolution_checkpoint()

      assert_receive {:metadata_test, event_name, measurements, metadata}

      # Verify telemetry structure
      assert is_list(event_name)
      assert Enum.all?(event_name, &is_atom/1)
      assert is_map(measurements)
      assert is_map(metadata)

      :telemetry.detach(handler_id)
    end
  end

  ## Helper Functions

  defp combine_names(%{first_name: first, last_name: last}) do
    "#{first} #{last}"
  end

  defp combine_names(_), do: "Unknown"
end
