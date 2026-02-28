defmodule PrismaticLabs.TestHelpers do
  @moduledoc """
  Test helpers for Prismatic Labs tests.
  """

  # Simple test data structures for isolated testing
  defmodule TestLabSession,
    do:
      defstruct([
        :id,
        :user_id,
        :lab_type,
        :classification_level,
        :status,
        :config,
        :state,
        :resource_usage,
        :started_at,
        :last_activity_at,
        :expires_at
      ])

  defmodule TestLabExecution,
    do:
      defstruct([
        :id,
        :session_id,
        :execution_type,
        :input_data,
        :output_data,
        :status,
        :error_message,
        :execution_time_ms,
        :resource_usage,
        :started_at,
        :completed_at
      ])

  defmodule TestLabQuota,
    do:
      defstruct([
        :id,
        :user_id,
        :role_name,
        :lab_type,
        :max_concurrent_sessions,
        :max_memory_mb,
        :max_cpu_percent,
        :max_execution_time_ms,
        :max_daily_executions
      ])

  defmodule TestLabAudit,
    do:
      defstruct([
        :id,
        :session_id,
        :user_id,
        :action,
        :resource_type,
        :resource_id,
        :metadata,
        :ip_address,
        :user_agent,
        :classification_level
      ])

  @doc """
  Creates a test lab session with default attributes.
  """
  def create_test_session(attrs \\ %{}) do
    default_attrs = %{
      id: Ecto.UUID.generate(),
      user_id: Ecto.UUID.generate(),
      lab_type: "playbook",
      classification_level: "public",
      status: "active",
      config: %{},
      state: %{},
      resource_usage: %{},
      started_at: DateTime.utc_now(),
      last_activity_at: DateTime.utc_now(),
      expires_at: DateTime.add(DateTime.utc_now(), 3600, :second)
    }

    struct(TestLabSession, Map.merge(default_attrs, attrs))
  end

  @doc """
  Creates a test execution with default attributes.
  """
  def create_test_execution(session_id, attrs \\ %{}) do
    default_attrs = %{
      id: Ecto.UUID.generate(),
      session_id: session_id,
      execution_type: "template_render",
      input_data: %{"template" => "Hello {{name}}", "variables" => %{"name" => "World"}},
      output_data: nil,
      status: "pending",
      error_message: nil,
      execution_time_ms: nil,
      resource_usage: %{},
      started_at: DateTime.utc_now(),
      completed_at: nil
    }

    struct(TestLabExecution, Map.merge(default_attrs, attrs))
  end

  @doc """
  Creates a test quota with default attributes.
  """
  def create_test_quota(attrs \\ %{}) do
    default_attrs = %{
      id: Ecto.UUID.generate(),
      user_id: Ecto.UUID.generate(),
      role_name: nil,
      lab_type: "playbook",
      max_concurrent_sessions: 2,
      max_memory_mb: 512,
      max_cpu_percent: 50,
      max_execution_time_ms: 30_000,
      max_daily_executions: 100
    }

    struct(TestLabQuota, Map.merge(default_attrs, attrs))
  end

  @doc """
  Creates a test audit entry with default attributes.
  """
  def create_test_audit(attrs \\ %{}) do
    default_attrs = %{
      id: Ecto.UUID.generate(),
      session_id: Ecto.UUID.generate(),
      user_id: Ecto.UUID.generate(),
      action: "session_create",
      resource_type: "session",
      resource_id: Ecto.UUID.generate(),
      metadata: %{},
      ip_address: {127, 0, 0, 1},
      user_agent: "TestAgent/1.0",
      classification_level: "public"
    }

    struct(TestLabAudit, Map.merge(default_attrs, attrs))
  end

  @doc """
  Waits for a process to receive a message within timeout.
  """
  def wait_for_message(timeout \\ 1000) do
    receive do
      message -> {:ok, message}
    after
      timeout -> {:error, :timeout}
    end
  end

  @doc """
  Waits for a condition to become true.
  """
  def wait_until(fun, timeout \\ 5000) do
    deadline = System.monotonic_time(:millisecond) + timeout

    wait_until_loop(fun, deadline)
  end

  defp wait_until_loop(fun, deadline) do
    if System.monotonic_time(:millisecond) > deadline do
      {:error, :timeout}
    else
      case fun.() do
        true ->
          :ok

        false ->
          Process.sleep(10)
          wait_until_loop(fun, deadline)
      end
    end
  end

  @doc """
  Captures telemetry events for testing.

  Accepts a prefix like `[:prismatic_labs]` and attaches handlers for all
  known event names under that prefix.
  """
  def capture_telemetry_events(event_prefix, fun) do
    test_pid = self()

    handler_id = "test_telemetry_#{:erlang.unique_integer([:positive])}"

    # Attach to all known prismatic_labs events
    events_to_capture =
      for suffix <- [
            :session_created,
            :session_terminated,
            :execution_completed,
            :resource_warning,
            :resource_limit_exceeded,
            :sandbox_created,
            :sandbox_terminated,
            :system_metrics
          ] do
        event_prefix ++ [suffix]
      end

    :telemetry.attach_many(
      handler_id,
      events_to_capture,
      fn name, measurements, metadata, _ ->
        send(test_pid, {:telemetry_event, name, measurements, metadata})
      end,
      nil
    )

    result = fun.()

    # Small delay to allow async telemetry events to arrive
    Process.sleep(50)

    :telemetry.detach(handler_id)

    captured_events =
      receive_telemetry_events([])
      |> Enum.reverse()

    {result, captured_events}
  end

  defp receive_telemetry_events(acc) do
    receive do
      {:telemetry_event, name, measurements, metadata} ->
        event = %{name: name, measurements: measurements, metadata: metadata}
        receive_telemetry_events([event | acc])
    after
      100 -> acc
    end
  end

  @doc """
  Creates a mock configuration for testing.
  """
  def mock_config(overrides \\ %{}) do
    default_config = %{
      session_id: Ecto.UUID.generate(),
      lab_type: "playbook",
      classification_level: "public",
      config: %{
        timeout_ms: 30_000,
        memory_limit_mb: 512,
        cpu_limit_percent: 50
      }
    }

    Map.merge(default_config, overrides)
  end

  @doc """
  Generates test execution data for different lab types.
  """
  def execution_data(lab_type, execution_type \\ nil) do
    case {lab_type, execution_type} do
      {"playbook", "template_render"} ->
        %{
          "type" => "template_render",
          "template" => "Hello {{name}}!",
          "variables" => %{"name" => "Test"}
        }

      {"playbook", "evaluate"} ->
        %{
          "type" => "evaluate",
          "expression" => "1 + 1",
          "context" => %{}
        }

      {"blackboard", "read"} ->
        %{
          "operation" => "read",
          "key" => "test.value"
        }

      {"blackboard", "write"} ->
        %{
          "operation" => "write",
          "key" => "test.value",
          "value" => "Hello World",
          "metadata" => %{}
        }

      {"lean4", "type_check"} ->
        %{
          "operation" => "type_check",
          "expression" => "2 + 2",
          "expected_type" => "Nat"
        }

      {"lean4", "prove_theorem"} ->
        %{
          "operation" => "prove_theorem",
          "theorem" => "2 + 2 = 4",
          "proof" => "by norm_num",
          "tactics" => ["norm_num"]
        }

      {"smalltalk", "evaluate"} ->
        %{
          "operation" => "evaluate",
          "expression" => "1 + 1",
          "workspace" => %{}
        }

      {"smalltalk", "send_message"} ->
        %{
          "operation" => "send_message",
          "receiver" => [1, 2, 3],
          "message" => "size",
          "arguments" => []
        }

      _ ->
        %{
          "type" => "unknown",
          "data" => "test"
        }
    end
  end
end
