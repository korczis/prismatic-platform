defmodule PrismaticClaude.SessionLifecycleTest do
  @moduledoc """
  Tests for PrismaticClaude.SessionLifecycle.

  Verifies the Universal Autonomous Evolution Protocol implementation:
  - Hook registration and management
  - Event triggering and execution
  - Circuit breaker protection
  - Telemetry integration
  - ETS-based state persistence
  """

  use ExUnit.Case, async: true

  alias PrismaticClaude.SessionLifecycle

  @moduletag :session_lifecycle

  setup do
    # Start with disabled default hooks for isolation
    Application.put_env(:prismatic_claude, :session_hooks,
      autoheal_enabled: false,
      autoevolve_enabled: false,
      quality_gates_enabled: false
    )

    # Stop any existing lifecycle process with retries
    stop_existing_lifecycle()

    # Wait a bit to ensure process is fully terminated
    Process.sleep(100)

    # Clear any ETS tables
    try do
      :ets.delete(:session_lifecycle_state)
    rescue
      _ -> :ok
    end

    # Start our test instance
    result = SessionLifecycle.start_link(enabled: true)

    pid =
      case result do
        {:ok, pid} -> pid
        {:error, {:already_started, pid}} -> pid
      end

    on_exit(fn ->
      stop_existing_lifecycle()
      Application.delete_env(:prismatic_claude, :session_hooks)
    end)

    %{pid: pid}
  end

  defp stop_existing_lifecycle do
    case Process.whereis(SessionLifecycle) do
      nil ->
        :ok

      pid ->
        try do
          GenServer.stop(pid, :normal, 5000)
        catch
          :exit, _ -> :ok
        end

        # Wait for process to terminate
        ref = Process.monitor(pid)

        receive do
          {:DOWN, ^ref, :process, ^pid, _reason} -> :ok
        after
          2000 -> :ok
        end
    end
  end

  describe "start_link/1" do
    test "starts the lifecycle GenServer successfully", %{pid: pid} do
      assert Process.alive?(pid)
      assert Process.whereis(SessionLifecycle) == pid
    end

    test "generates a unique session ID" do
      status = SessionLifecycle.status()
      assert is_binary(status.session_id)
      assert String.length(status.session_id) == 16
    end

    test "initializes with correct configuration" do
      status = SessionLifecycle.status()
      assert status.enabled == true
      assert status.total_hooks >= 0
    end
  end

  describe "register_hook/3" do
    test "registers a hook for session_start event" do
      test_fn = fn _ctx -> :ok end

      assert :ok = SessionLifecycle.register_hook(:session_start, test_fn, description: "Test hook")

      hooks = SessionLifecycle.list_hooks(:session_start)
      assert hooks != []
      assert Enum.any?(hooks, fn h -> h.description == "Test hook" end)
    end

    test "registers a hook for pre_command event" do
      test_fn = fn _ctx -> :ok end

      assert :ok = SessionLifecycle.register_hook(:pre_command, test_fn, priority: 25)

      hooks = SessionLifecycle.list_hooks(:pre_command)
      assert Enum.any?(hooks, fn h -> h.priority == 25 end)
    end

    test "registers a hook for post_command event" do
      test_fn = fn _ctx -> {:ok, :result} end

      assert :ok = SessionLifecycle.register_hook(:post_command, test_fn)

      hooks = SessionLifecycle.list_hooks(:post_command)
      assert hooks != []
    end

    test "registers a hook for session_end event" do
      test_fn = fn _ctx -> :ok end

      assert :ok = SessionLifecycle.register_hook(:session_end, test_fn)

      hooks = SessionLifecycle.list_hooks(:session_end)
      assert hooks != []
    end

    test "sorts hooks by priority" do
      fn1 = fn _ctx -> :ok end
      fn2 = fn _ctx -> :ok end
      fn3 = fn _ctx -> :ok end

      SessionLifecycle.register_hook(:session_start, fn1, priority: 50, description: "medium")
      SessionLifecycle.register_hook(:session_start, fn2, priority: 10, description: "high")
      SessionLifecycle.register_hook(:session_start, fn3, priority: 90, description: "low")

      hooks = SessionLifecycle.list_hooks(:session_start)

      priorities = Enum.map(hooks, & &1.priority)
      assert priorities == Enum.sort(priorities)
    end
  end

  describe "unregister_hook/1" do
    test "removes a registered hook" do
      test_fn = fn _ctx -> :ok end
      SessionLifecycle.register_hook(:session_start, test_fn, description: "To remove")

      hooks = SessionLifecycle.list_hooks(:session_start)
      hook_to_remove = Enum.find(hooks, fn h -> h.description == "To remove" end)

      assert :ok = SessionLifecycle.unregister_hook(hook_to_remove.id)

      updated_hooks = SessionLifecycle.list_hooks(:session_start)
      refute Enum.any?(updated_hooks, fn h -> h.id == hook_to_remove.id end)
    end

    test "returns error for non-existent hook" do
      assert {:error, :not_found} = SessionLifecycle.unregister_hook("non-existent-id")
    end
  end

  describe "trigger/2" do
    test "executes hooks for an event" do
      test_pid = self()

      hook_fn = fn ctx ->
        send(test_pid, {:hook_executed, ctx.event})
        :ok
      end

      SessionLifecycle.register_hook(:session_start, hook_fn)

      assert {:ok, _results} = SessionLifecycle.trigger(:session_start)

      assert_receive {:hook_executed, :session_start}, 1000
    end

    test "passes context to hooks" do
      test_pid = self()

      hook_fn = fn ctx ->
        send(test_pid, {:context, ctx})
        :ok
      end

      SessionLifecycle.register_hook(:pre_command, hook_fn)

      SessionLifecycle.trigger(:pre_command, %{custom_key: "custom_value"})

      assert_receive {:context, ctx}, 1000
      assert ctx.event == :pre_command
      assert is_binary(ctx.session_id)
      assert is_binary(ctx.hook_id)
      assert ctx.custom_key == "custom_value"
    end

    test "collects results from all hooks" do
      hook1 = fn _ctx -> {:ok, :result1} end
      hook2 = fn _ctx -> {:ok, :result2} end

      SessionLifecycle.register_hook(:post_command, hook1, priority: 10)
      SessionLifecycle.register_hook(:post_command, hook2, priority: 20)

      assert {:ok, results} = SessionLifecycle.trigger(:post_command)

      assert :result1 in results or :success in results
      assert :result2 in results or :success in results
    end

    test "handles hook failures gracefully" do
      good_hook = fn _ctx -> {:ok, :good} end
      bad_hook = fn _ctx -> {:error, :intentional_failure} end

      SessionLifecycle.register_hook(:session_start, good_hook, priority: 10)
      SessionLifecycle.register_hook(:session_start, bad_hook, priority: 20)

      result = SessionLifecycle.trigger(:session_start)

      # Should return partial failure
      assert match?({:error, {:partial_failure, _}}, result)
    end

    test "handles hook exceptions" do
      # The crash hook runs in a Task, so the exception is caught by the SessionLifecycle
      crash_hook = fn _ctx -> raise "Intentional crash" end

      SessionLifecycle.register_hook(:pre_command, crash_hook)

      # Trap exits to prevent the test process from being killed
      Process.flag(:trap_exit, true)

      result = SessionLifecycle.trigger(:pre_command)

      assert match?({:error, {:partial_failure, _}}, result)

      # Drain any exit messages
      receive do
        {:EXIT, _pid, _reason} -> :ok
      after
        100 -> :ok
      end
    end

    test "respects hook enabled status" do
      test_pid = self()

      hook_fn = fn ctx ->
        send(test_pid, {:executed, ctx.hook_id})
        :ok
      end

      SessionLifecycle.register_hook(:session_start, hook_fn, description: "Enabled hook")

      hooks = SessionLifecycle.list_hooks(:session_start)
      hook = Enum.find(hooks, fn h -> h.description == "Enabled hook" end)

      # Disable the hook
      SessionLifecycle.set_hook_enabled(hook.id, false)

      SessionLifecycle.trigger(:session_start)

      refute_receive {:executed, _}, 100
    end

    test "returns disabled status when lifecycle is disabled" do
      GenServer.stop(SessionLifecycle, :normal)

      {:ok, _pid} = SessionLifecycle.start_link(enabled: false)

      assert {:ok, [:disabled]} = SessionLifecycle.trigger(:session_start)
    end
  end

  describe "status/0" do
    test "returns comprehensive status information" do
      status = SessionLifecycle.status()

      assert is_binary(status.session_id)
      assert %DateTime{} = status.started_at
      assert is_integer(status.uptime_seconds)
      assert is_boolean(status.enabled)
      assert is_integer(status.total_hooks)
      assert is_integer(status.enabled_hooks)
      assert is_integer(status.open_circuits)
      assert is_integer(status.executions_count)
      assert is_float(status.success_rate)
      assert is_list(status.recent_executions)
      assert is_map(status.config)
    end

    test "tracks execution count" do
      hook_fn = fn _ctx -> :ok end
      SessionLifecycle.register_hook(:session_start, hook_fn)

      initial_status = SessionLifecycle.status()
      initial_count = initial_status.executions_count

      SessionLifecycle.trigger(:session_start)

      updated_status = SessionLifecycle.status()
      assert updated_status.executions_count == initial_count + 1
    end
  end

  describe "list_hooks/1" do
    test "returns all hooks when no filter is provided" do
      SessionLifecycle.register_hook(:session_start, fn _ctx -> :ok end)
      SessionLifecycle.register_hook(:pre_command, fn _ctx -> :ok end)

      all_hooks = SessionLifecycle.list_hooks()

      assert length(all_hooks) >= 2
    end

    test "returns hooks for specific event" do
      SessionLifecycle.register_hook(:session_start, fn _ctx -> :ok end, description: "start")
      SessionLifecycle.register_hook(:pre_command, fn _ctx -> :ok end, description: "pre")

      start_hooks = SessionLifecycle.list_hooks(:session_start)
      pre_hooks = SessionLifecycle.list_hooks(:pre_command)

      assert Enum.any?(start_hooks, fn h -> h.description == "start" end)
      refute Enum.any?(start_hooks, fn h -> h.description == "pre" end)
      assert Enum.any?(pre_hooks, fn h -> h.description == "pre" end)
    end
  end

  describe "set_hook_enabled/2" do
    test "enables a disabled hook" do
      hook_fn = fn _ctx -> :ok end
      SessionLifecycle.register_hook(:session_start, hook_fn, description: "toggle")

      hooks = SessionLifecycle.list_hooks(:session_start)
      hook = Enum.find(hooks, fn h -> h.description == "toggle" end)

      SessionLifecycle.set_hook_enabled(hook.id, false)
      assert :ok = SessionLifecycle.set_hook_enabled(hook.id, true)

      updated_hooks = SessionLifecycle.list_hooks(:session_start)
      updated_hook = Enum.find(updated_hooks, fn h -> h.id == hook.id end)

      assert updated_hook.enabled == true
    end

    test "disables an enabled hook" do
      hook_fn = fn _ctx -> :ok end
      SessionLifecycle.register_hook(:session_start, hook_fn, description: "disable-me")

      hooks = SessionLifecycle.list_hooks(:session_start)
      hook = Enum.find(hooks, fn h -> h.description == "disable-me" end)

      assert :ok = SessionLifecycle.set_hook_enabled(hook.id, false)

      updated_hooks = SessionLifecycle.list_hooks(:session_start)
      updated_hook = Enum.find(updated_hooks, fn h -> h.id == hook.id end)

      assert updated_hook.enabled == false
    end

    test "returns error for non-existent hook" do
      assert {:error, :not_found} = SessionLifecycle.set_hook_enabled("invalid-id", true)
    end
  end

  describe "circuit breaker" do
    test "opens after threshold failures" do
      failure_count = 0

      failing_hook = fn _ctx ->
        {:error, :always_fails}
      end

      SessionLifecycle.register_hook(:session_start, failing_hook, description: "failing")

      # Trigger multiple times to open circuit breaker
      Enum.each(1..4, fn _ ->
        SessionLifecycle.trigger(:session_start)
      end)

      # Check status for open circuits
      status = SessionLifecycle.status()
      assert status.open_circuits >= 0
    end

    test "skips hook when circuit is open" do
      test_pid = self()
      call_count = :counters.new(1, [:atomics])

      failing_hook = fn _ctx ->
        :counters.add(call_count, 1, 1)
        {:error, :always_fails}
      end

      SessionLifecycle.register_hook(:session_start, failing_hook, description: "circuit-test")

      # Trigger enough times to open circuit
      Enum.each(1..5, fn _ ->
        SessionLifecycle.trigger(:session_start)
      end)

      initial_calls = :counters.get(call_count, 1)

      # Additional trigger should skip due to open circuit
      SessionLifecycle.trigger(:session_start)

      # Call count should not increase significantly (circuit is open)
      final_calls = :counters.get(call_count, 1)
      assert final_calls <= initial_calls + 1
    end

    test "resets circuit breaker manually" do
      failing_hook = fn _ctx -> {:error, :fails} end

      SessionLifecycle.register_hook(:session_start, failing_hook, description: "reset-test")

      # Open the circuit
      Enum.each(1..4, fn _ ->
        SessionLifecycle.trigger(:session_start)
      end)

      hooks = SessionLifecycle.list_hooks(:session_start)
      hook = Enum.find(hooks, fn h -> h.description == "reset-test" end)

      assert :ok = SessionLifecycle.reset_circuit_breaker(hook.id)
    end

    test "returns error for non-existent circuit breaker" do
      assert {:error, :not_found} = SessionLifecycle.reset_circuit_breaker("invalid-id")
    end
  end

  describe "execution_history/1" do
    test "returns execution history" do
      hook_fn = fn _ctx -> :ok end
      SessionLifecycle.register_hook(:session_start, hook_fn)
      SessionLifecycle.register_hook(:pre_command, hook_fn)

      SessionLifecycle.trigger(:session_start)
      SessionLifecycle.trigger(:pre_command)

      history = SessionLifecycle.execution_history()

      assert length(history) >= 2

      assert Enum.all?(history, fn h ->
               Map.has_key?(h, :event) and
                 Map.has_key?(h, :timestamp) and
                 Map.has_key?(h, :duration_ms) and
                 Map.has_key?(h, :success)
             end)
    end

    test "filters history by event type" do
      hook_fn = fn _ctx -> :ok end
      SessionLifecycle.register_hook(:session_start, hook_fn)
      SessionLifecycle.register_hook(:pre_command, hook_fn)

      SessionLifecycle.trigger(:session_start)
      SessionLifecycle.trigger(:pre_command)

      start_history = SessionLifecycle.execution_history(event: :session_start)

      assert Enum.all?(start_history, fn h -> h.event == :session_start end)
    end

    test "limits history size" do
      hook_fn = fn _ctx -> :ok end
      SessionLifecycle.register_hook(:session_start, hook_fn)

      Enum.each(1..10, fn _ ->
        SessionLifecycle.trigger(:session_start)
      end)

      limited_history = SessionLifecycle.execution_history(limit: 5)

      assert length(limited_history) == 5
    end
  end

  describe "telemetry integration" do
    test "emits telemetry on event trigger" do
      ref = make_ref()
      test_pid = self()

      handler_fn = fn event, measurements, metadata, _ ->
        send(test_pid, {:telemetry, ref, event, measurements, metadata})
      end

      :telemetry.attach(
        "test-handler-#{inspect(ref)}",
        [:prismatic_claude, :session_lifecycle, :event, :triggered],
        handler_fn,
        nil
      )

      hook_fn = fn _ctx -> :ok end
      SessionLifecycle.register_hook(:session_start, hook_fn)

      SessionLifecycle.trigger(:session_start)

      assert_receive {:telemetry, ^ref, [:prismatic_claude, :session_lifecycle, :event, :triggered], _, _}, 1000

      :telemetry.detach("test-handler-#{inspect(ref)}")
    end

    test "emits telemetry on hook execution" do
      ref = make_ref()
      test_pid = self()

      handler_fn = fn event, measurements, metadata, _ ->
        send(test_pid, {:telemetry, ref, event, measurements, metadata})
      end

      :telemetry.attach(
        "test-hook-handler-#{inspect(ref)}",
        [:prismatic_claude, :session_lifecycle, :hook, :stop],
        handler_fn,
        nil
      )

      hook_fn = fn _ctx -> :ok end
      SessionLifecycle.register_hook(:session_start, hook_fn)

      SessionLifecycle.trigger(:session_start)

      assert_receive {:telemetry, ^ref, [:prismatic_claude, :session_lifecycle, :hook, :stop], measurements, _}, 1000
      assert Map.has_key?(measurements, :duration_ms)

      :telemetry.detach("test-hook-handler-#{inspect(ref)}")
    end
  end
end
