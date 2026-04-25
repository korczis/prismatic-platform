defmodule PrismaticClaude.SessionHooksTest do
  @moduledoc """
  Tests for PrismaticClaude.SessionHooks.

  Verifies the default hook implementations for the Universal Autonomous Evolution Protocol:
  - Session start hooks (autoheal.baseline, autoevolve.status)
  - Pre-command hooks (quality.gates.check --fast)
  - Post-command hooks (autoevolve.scan --quick)
  - Session end hooks (autoheal.cycle, autoevolve.mega)
  - Utility hooks (logging, telemetry, session context)
  - Custom hook builders (mix_task_hook, shell_command_hook, conditional_hook, with_retry)
  """

  use ExUnit.Case, async: true

  alias PrismaticClaude.SessionHooks

  @moduletag :session_hooks

  describe "default_hooks/0" do
    test "returns list of hook definitions" do
      Application.put_env(:prismatic_claude, :session_hooks,
        autoheal_enabled: true,
        autoevolve_enabled: true,
        quality_gates_enabled: true
      )

      hooks = SessionHooks.default_hooks()

      assert is_list(hooks)
      assert hooks != []

      # Each hook should be a tuple of {event, callback, options}
      assert Enum.all?(hooks, fn hook ->
               case hook do
                 {event, callback, opts} when is_atom(event) and is_function(callback, 1) and is_list(opts) -> true
                 _ -> false
               end
             end)

      Application.delete_env(:prismatic_claude, :session_hooks)
    end

    test "respects autoheal_enabled configuration" do
      Application.put_env(:prismatic_claude, :session_hooks,
        autoheal_enabled: false,
        autoevolve_enabled: true,
        quality_gates_enabled: true
      )

      hooks = SessionHooks.default_hooks()

      # Should not have autoheal hooks
      descriptions = Enum.map(hooks, fn {_, _, opts} -> Keyword.get(opts, :description) end)
      refute Enum.any?(descriptions, fn d -> d && String.contains?(d, "Autoheal") end)

      Application.delete_env(:prismatic_claude, :session_hooks)
    end

    test "respects autoevolve_enabled configuration" do
      Application.put_env(:prismatic_claude, :session_hooks,
        autoheal_enabled: true,
        autoevolve_enabled: false,
        quality_gates_enabled: true
      )

      hooks = SessionHooks.default_hooks()

      # Should not have autoevolve hooks
      descriptions = Enum.map(hooks, fn {_, _, opts} -> Keyword.get(opts, :description) end)
      refute Enum.any?(descriptions, fn d -> d && String.contains?(d, "Autoevolve") end)

      Application.delete_env(:prismatic_claude, :session_hooks)
    end

    test "respects quality_gates_enabled configuration" do
      Application.put_env(:prismatic_claude, :session_hooks,
        autoheal_enabled: true,
        autoevolve_enabled: true,
        quality_gates_enabled: false
      )

      hooks = SessionHooks.default_hooks()

      # Should not have quality gates hooks
      descriptions = Enum.map(hooks, fn {_, _, opts} -> Keyword.get(opts, :description) end)
      refute Enum.any?(descriptions, fn d -> d && String.contains?(d, "quality gates") end)

      Application.delete_env(:prismatic_claude, :session_hooks)
    end

    test "returns empty list when all hooks disabled" do
      Application.put_env(:prismatic_claude, :session_hooks,
        autoheal_enabled: false,
        autoevolve_enabled: false,
        quality_gates_enabled: false
      )

      hooks = SessionHooks.default_hooks()

      assert hooks == []

      Application.delete_env(:prismatic_claude, :session_hooks)
    end
  end

  describe "log_event/1" do
    test "logs event and returns :ok" do
      context = %{
        session_id: "test-session-123",
        event: :session_start,
        hook_id: "hook-456"
      }

      assert :ok = SessionHooks.log_event(context)
    end
  end

  describe "emit_telemetry/1" do
    test "emits telemetry event and returns :ok" do
      ref = make_ref()
      test_pid = self()

      handler_fn = fn event, measurements, metadata, _ ->
        send(test_pid, {:telemetry, ref, event, measurements, metadata})
      end

      :telemetry.attach(
        "test-emit-handler-#{inspect(ref)}",
        [:prismatic_claude, :session_hooks, :session_start],
        handler_fn,
        nil
      )

      context = %{
        session_id: "test-session-789",
        event: :session_start,
        hook_id: "hook-abc"
      }

      assert :ok = SessionHooks.emit_telemetry(context)

      assert_receive {:telemetry, ^ref, [:prismatic_claude, :session_hooks, :session_start], measurements, metadata},
                     1000

      assert Map.has_key?(measurements, :timestamp)
      assert metadata.session_id == "test-session-789"
      assert metadata.hook_id == "hook-abc"

      :telemetry.detach("test-emit-handler-#{inspect(ref)}")
    end
  end

  describe "mix_task_hook/3" do
    test "creates a hook function that executes a mix task" do
      hook_fn = SessionHooks.mix_task_hook("help", [], timeout: 5000)

      assert is_function(hook_fn, 1)

      context = %{
        session_id: "test",
        event: :session_start,
        hook_id: "test-hook"
      }

      result = hook_fn.(context)

      assert match?({:ok, %{task: "help"}}, result) or
               match?({:ok, %{task: "help", status: :skipped}}, result)
    end

    test "returns error for required failing task" do
      hook_fn = SessionHooks.mix_task_hook("nonexistent.task.12345", [], required: true, timeout: 1000)

      context = %{
        session_id: "test",
        event: :session_start,
        hook_id: "test-hook"
      }

      result = hook_fn.(context)

      assert match?({:error, {:mix_task_failed, "nonexistent.task.12345", _}}, result)
    end

    test "skips non-required failing task" do
      hook_fn = SessionHooks.mix_task_hook("nonexistent.task.67890", [], required: false, timeout: 1000)

      context = %{
        session_id: "test",
        event: :session_start,
        hook_id: "test-hook"
      }

      result = hook_fn.(context)

      assert match?({:ok, %{task: "nonexistent.task.67890", status: :skipped}}, result)
    end
  end

  describe "shell_command_hook/3" do
    test "creates a hook function that executes a shell command" do
      hook_fn = SessionHooks.shell_command_hook("echo", ["hello"])

      assert is_function(hook_fn, 1)

      context = %{
        session_id: "test",
        event: :session_start,
        hook_id: "test-hook"
      }

      result = hook_fn.(context)

      assert {:ok, %{command: "echo", output: output}} = result
      assert String.contains?(output, "hello")
    end

    test "handles command with non-zero exit code" do
      hook_fn = SessionHooks.shell_command_hook("sh", ["-c", "exit 42"], required: false)

      context = %{
        session_id: "test",
        event: :session_start,
        hook_id: "test-hook"
      }

      result = hook_fn.(context)

      assert {:ok, %{command: "sh", exit_code: 42}} = result
    end

    test "returns error for required command failure" do
      hook_fn = SessionHooks.shell_command_hook("sh", ["-c", "exit 1"], required: true)

      context = %{
        session_id: "test",
        event: :session_start,
        hook_id: "test-hook"
      }

      result = hook_fn.(context)

      assert match?({:error, {:command_failed, "sh", 1, _}}, result)
    end

    test "handles missing command gracefully" do
      hook_fn = SessionHooks.shell_command_hook("nonexistent_command_xyz_123", [], required: false)

      context = %{
        session_id: "test",
        event: :session_start,
        hook_id: "test-hook"
      }

      result = hook_fn.(context)

      assert match?({:ok, %{command: "nonexistent_command_xyz_123", status: :exception}}, result)
    end
  end

  describe "conditional_hook/2" do
    test "executes hook when condition is true" do
      condition_fn = fn _ctx -> true end
      inner_hook = fn _ctx -> {:ok, :executed} end

      hook_fn = SessionHooks.conditional_hook(condition_fn, inner_hook)

      context = %{
        session_id: "test",
        event: :session_start,
        hook_id: "test-hook"
      }

      assert {:ok, :executed} = hook_fn.(context)
    end

    test "skips hook when condition is false" do
      condition_fn = fn _ctx -> false end
      inner_hook = fn _ctx -> {:ok, :should_not_execute} end

      hook_fn = SessionHooks.conditional_hook(condition_fn, inner_hook)

      context = %{
        session_id: "test",
        event: :session_start,
        hook_id: "test-hook"
      }

      assert {:ok, :condition_not_met} = hook_fn.(context)
    end

    test "passes context to condition function" do
      test_pid = self()

      condition_fn = fn ctx ->
        send(test_pid, {:condition_context, ctx})
        true
      end

      inner_hook = fn _ctx -> :ok end

      hook_fn = SessionHooks.conditional_hook(condition_fn, inner_hook)

      context = %{
        session_id: "test-123",
        event: :session_start,
        hook_id: "test-hook",
        custom: "value"
      }

      hook_fn.(context)

      assert_receive {:condition_context, received_ctx}, 1000
      assert received_ctx.session_id == "test-123"
      assert received_ctx.custom == "value"
    end
  end

  describe "with_retry/2" do
    test "succeeds on first attempt without retry" do
      call_count = :counters.new(1, [:atomics])

      inner_hook = fn _ctx ->
        :counters.add(call_count, 1, 1)
        :ok
      end

      hook_fn = SessionHooks.with_retry(inner_hook, max_attempts: 3, delay_ms: 10)

      context = %{
        session_id: "test",
        event: :session_start,
        hook_id: "test-hook"
      }

      assert :ok = hook_fn.(context)
      assert :counters.get(call_count, 1) == 1
    end

    test "retries on failure until success" do
      attempt_count = :counters.new(1, [:atomics])

      inner_hook = fn _ctx ->
        count = :counters.add(attempt_count, 1, 1)
        current = :counters.get(attempt_count, 1)

        if current < 3 do
          {:error, :temporary_failure}
        else
          {:ok, :success}
        end
      end

      hook_fn = SessionHooks.with_retry(inner_hook, max_attempts: 5, delay_ms: 10)

      context = %{
        session_id: "test",
        event: :session_start,
        hook_id: "test-hook"
      }

      assert {:ok, :success} = hook_fn.(context)
      assert :counters.get(attempt_count, 1) == 3
    end

    test "returns error after max attempts" do
      call_count = :counters.new(1, [:atomics])

      inner_hook = fn _ctx ->
        :counters.add(call_count, 1, 1)
        {:error, :always_fails}
      end

      hook_fn = SessionHooks.with_retry(inner_hook, max_attempts: 3, delay_ms: 10)

      context = %{
        session_id: "test",
        event: :session_start,
        hook_id: "test-hook"
      }

      result = hook_fn.(context)

      assert match?({:error, {:max_retries_exceeded, :always_fails, attempts: 3}}, result)
      assert :counters.get(call_count, 1) == 3
    end

    test "applies exponential backoff" do
      timestamps = :counters.new(4, [:atomics])
      attempt_idx = :counters.new(1, [:atomics])

      inner_hook = fn _ctx ->
        idx = :counters.add(attempt_idx, 1, 1)
        current_idx = :counters.get(attempt_idx, 1)

        # Store timestamp for each attempt
        if current_idx <= 4 do
          :counters.put(timestamps, current_idx, System.monotonic_time(:millisecond))
        end

        if current_idx < 4 do
          {:error, :fail}
        else
          {:ok, :success}
        end
      end

      hook_fn =
        SessionHooks.with_retry(inner_hook,
          max_attempts: 5,
          delay_ms: 50,
          backoff_multiplier: 2
        )

      context = %{
        session_id: "test",
        event: :session_start,
        hook_id: "test-hook"
      }

      hook_fn.(context)

      # Verify delays increase
      t1 = :counters.get(timestamps, 1)
      t2 = :counters.get(timestamps, 2)
      t3 = :counters.get(timestamps, 3)
      t4 = :counters.get(timestamps, 4)

      delay1 = t2 - t1
      delay2 = t3 - t2
      delay3 = t4 - t3

      # Each delay should be roughly 2x the previous (with some tolerance)
      assert delay2 >= delay1
      assert delay3 >= delay2
    end
  end

  describe "session_start hooks" do
    test "session_start_autoheal_baseline returns result structure" do
      context = %{
        session_id: "test-session",
        event: :session_start,
        hook_id: "test-hook"
      }

      # This will fail in isolation but should return proper structure
      result = SessionHooks.session_start_autoheal_baseline(context)

      assert match?({:ok, %{task: "autoheal.baseline"}}, result) or
               match?({:error, {:autoheal_baseline_failed, _}}, result)
    end

    test "session_start_autoevolve_status returns result structure" do
      context = %{
        session_id: "test-session",
        event: :session_start,
        hook_id: "test-hook"
      }

      result = SessionHooks.session_start_autoevolve_status(context)

      assert match?({:ok, %{task: "autoevolve.status"}}, result) or
               match?({:error, {:autoevolve_status_failed, _}}, result)
    end
  end

  describe "pre_command hooks" do
    test "pre_command_quality_gates returns result structure" do
      context = %{
        session_id: "test-session",
        event: :pre_command,
        hook_id: "test-hook"
      }

      result = SessionHooks.pre_command_quality_gates(context)

      # Should always return {:ok, _} with status field (advisory, not blocking)
      assert match?({:ok, %{task: "quality.gates"}}, result)
    end
  end

  describe "post_command hooks" do
    test "post_command_autoevolve_scan returns result structure" do
      context = %{
        session_id: "test-session",
        event: :post_command,
        hook_id: "test-hook"
      }

      result = SessionHooks.post_command_autoevolve_scan(context)

      # Should always return {:ok, _} (non-blocking)
      assert match?({:ok, %{task: "autoevolve.scan"}}, result)
    end
  end

  describe "session_end hooks" do
    test "session_end_autoheal_cycle returns result structure" do
      context = %{
        session_id: "test-session",
        event: :session_end,
        hook_id: "test-hook"
      }

      result = SessionHooks.session_end_autoheal_cycle(context)

      assert match?({:ok, %{task: "autoheal.cycle"}}, result) or
               match?({:error, {:autoheal_cycle_failed, _}}, result)
    end

    test "session_end_autoevolve_mega returns result structure" do
      context = %{
        session_id: "test-session",
        event: :session_end,
        hook_id: "test-hook"
      }

      result = SessionHooks.session_end_autoevolve_mega(context)

      assert match?({:ok, %{task: "autoevolve.mega"}}, result) or
               match?({:error, {:autoevolve_mega_failed, _}}, result)
    end
  end

  describe "record_session_context/1" do
    test "returns ok when SessionSync is not running" do
      context = %{
        session_id: "test-session",
        event: :session_start,
        hook_id: "test-hook"
      }

      result = SessionHooks.record_session_context(context)

      assert match?({:ok, :session_sync_not_running}, result)
    end
  end
end
