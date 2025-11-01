defmodule Prismatic.Runtime.Adapter do
  @moduledoc """
  # Runtime Adapter - The Translation Layer

  Thin API layer that allows existing orchestrators to emit unified events
  without breaking their internal logic. Each orchestrator can call these
  functions to publish standardized events that the Runtime Coordinator
  can aggregate into the global heartbeat.

  ## Design Principles

  1. **Non-breaking**: Existing orchestrators remain unchanged internally
  2. **Optional**: Orchestrators can choose which events to emit
  3. **Lightweight**: Minimal overhead, async publishing
  4. **Defensive**: Graceful degradation if Runtime system unavailable
  5. **Telemetry**: Emit telemetry for all adapter calls

  ## Usage in Orchestrators

      defmodule SomeOrchestrator do
        alias Prismatic.Runtime.Adapter

        def execute_run(society_id, agents) do
          run_id = UUID.uuid4()

          # Notify run started
          Adapter.run_started(run_id, society_id, %{
            "agents" => length(agents),
            "priority" => "normal"
          })

          try do
            # Execute run logic...
            result = do_execute(agents)

            # Notify run finished
            Adapter.run_finished(run_id, "ok", %{
              "duration_ms" => duration,
              "steps_completed" => steps
            })

            result
          rescue
            error ->
              Adapter.run_finished(run_id, "error", %{"error" => inspect(error)})
              reraise error, __STACKTRACE__
          end
        end

        def execute_step(run_id, agent, prompt) do
          step_id = UUID.uuid4()

          Adapter.step_started(run_id, step_id, agent.module, agent.id, %{
            "prompt_length" => String.length(prompt)
          })

          try do
            result = agent.call(prompt)

            Adapter.step_finished(run_id, step_id, "ok", %{
              "result_length" => String.length(result),
              "latency_ms" => System.monotonic_time(:millisecond) - start_time
            })

            result
          rescue
            error ->
              Adapter.step_failed(run_id, step_id, inspect(error), %{})
              reraise error, __STACKTRACE__
          end
        end
      end

  ## Event Flow

      Orchestrator -> Adapter -> Runtime.Event -> PubSub -> Coordinator -> Heartbeat

  ## Telemetry Events

  All adapter calls emit telemetry:
  - `[:prismatic, :runtime, :adapter, :run_started]`
  - `[:prismatic, :runtime, :adapter, :step_finished]`
  - etc.
  """

  require Logger
  alias Prismatic.Runtime.Event

  ## Run Lifecycle Events

  @doc """
  Notify that a run has started.

  ## Parameters
  - `run_id`: Unique run identifier
  - `society_id`: Society executing the run
  - `context`: Additional run context (agents, priority, etc.)
  """
  def run_started(run_id, society_id, context \\ %{})
      when is_binary(run_id) and is_binary(society_id) do
    data =
      Map.merge(context, %{
        "society_id" => society_id,
        "event" => "started"
      })

    safe_emit(:run, "started", [run_id, data], fn ->
      Event.run(:started, run_id, data)
    end)
  end

  @doc """
  Notify that a run has finished.

  ## Parameters
  - `run_id`: Unique run identifier
  - `status`: Final status ("ok", "error", "timeout", "cancelled")
  - `result`: Run results and metrics
  """
  def run_finished(run_id, status, result \\ %{})
      when is_binary(run_id) and is_binary(status) do
    data =
      Map.merge(result, %{
        "status" => status,
        "event" => "finished"
      })

    safe_emit(:run, "finished", [run_id, status], fn ->
      Event.run(:finished, run_id, data)
    end)
  end

  @doc """
  Notify run status update (optional, for long-running runs).

  ## Parameters
  - `run_id`: Unique run identifier
  - `progress`: Progress information
  """
  def run_status(run_id, progress \\ %{})
      when is_binary(run_id) do
    data =
      Map.merge(progress, %{
        "event" => "status"
      })

    safe_emit(:run, "status", [run_id], fn ->
      Event.run(:status, run_id, data)
    end)
  end

  ## Step Execution Events

  @doc """
  Notify that a step has been enqueued for execution.

  ## Parameters
  - `run_id`: Parent run identifier
  - `step_id`: Unique step identifier
  - `agent_module`: Agent module (atom)
  - `agent_id`: Agent instance ID
  - `context`: Step context (prompt, parameters, etc.)
  """
  def step_enqueued(run_id, step_id, agent_module, agent_id, context \\ %{})

  def step_enqueued(run_id, step_id, agent_module, agent_id, context)
      when is_binary(run_id) and is_binary(step_id) and
             is_atom(agent_module) and is_binary(agent_id) do
    data = build_step_data(agent_module, agent_id, context, "enqueued")

    safe_emit(:step, "enqueued", [run_id, step_id], fn ->
      Event.step(:enqueued, run_id, step_id, data)
    end)
  end

  # Simplified step_enqueued for linter-generated code.
  # Maps (workflow_id, step_id, metadata, source, label) →
  # step_enqueued(run_id, step_id, agent_module, agent_id, context)
  def step_enqueued(workflow_id, step_id, metadata, source, label)
      when is_binary(workflow_id) and is_binary(step_id) and is_atom(source) and
             is_binary(label) do
    # Use source as agent_module, label as agent_id
    step_enqueued(workflow_id, step_id, source, label, metadata)
  end

  @doc """
  Notify that a step has started execution.

  ## Parameters
  - `run_id`: Parent run identifier
  - `step_id`: Unique step identifier
  - `agent_module`: Agent module (atom)
  - `agent_id`: Agent instance ID
  - `context`: Step context
  """
  def step_started(run_id, step_id, agent_module, agent_id, context \\ %{})

  def step_started(run_id, step_id, agent_module, agent_id, context)
      when is_binary(run_id) and is_binary(step_id) and
             is_atom(agent_module) and is_binary(agent_id) do
    data = build_step_data(agent_module, agent_id, context, "started")

    safe_emit(:step, "started", [run_id, step_id], fn ->
      Event.step(:started, run_id, step_id, data)
    end)
  end

  # Simplified step_started for linter-generated code.
  # Maps (workflow_id, step_id, metadata, source, label) →
  # step_started(run_id, step_id, agent_module, agent_id, context)
  def step_started(workflow_id, step_id, metadata, source, label)
      when is_binary(workflow_id) and is_binary(step_id) and is_atom(source) and
             is_binary(label) do
    step_started(workflow_id, step_id, source, label, metadata)
  end

  @doc """
  Notify that a step has finished successfully.

  ## Parameters
  - `run_id`: Parent run identifier
  - `step_id`: Unique step identifier
  - `status`: Step status ("ok", "partial", etc.)
  - `result`: Step results and metrics
  - `latency_ms`: Execution latency (optional)
  - `agent_module`: Agent module (optional)
  - `agent_id`: Agent instance ID (optional)
  """
  def step_finished(
        run_id,
        step_id,
        status,
        result \\ %{},
        latency_ms \\ nil,
        agent_module \\ nil,
        agent_id \\ nil
      )

  def step_finished(run_id, step_id, status, result, latency_ms, agent_module, agent_id)
      when is_binary(run_id) and is_binary(step_id) and is_binary(status) do
    data =
      build_step_data(agent_module, agent_id, result, "finished")
      |> Map.put("status", status)

    data = if latency_ms, do: Map.put(data, "latency_ms", latency_ms), else: data

    safe_emit(:step, "finished", [run_id, step_id, status], fn ->
      Event.step(:finished, run_id, step_id, data)
    end)
  end

  # Simplified step_finished for linter-generated code.
  # Maps (workflow_id, step_id, status, metadata, duration_ms, source, label) →
  # step_finished(run_id, step_id, status, result, latency_ms, agent_module, agent_id)
  def step_finished(workflow_id, step_id, status, metadata, duration_ms, source, label)
      when is_binary(workflow_id) and is_binary(step_id) and is_atom(status) and
             is_integer(duration_ms) and is_atom(source) and is_binary(label) do
    # Convert atom status to string for existing API
    status_str = Atom.to_string(status)
    step_finished(workflow_id, step_id, status_str, metadata, duration_ms, source, label)
  end

  @doc """
  Notify that a step has failed.

  ## Parameters
  - `run_id`: Parent run identifier
  - `step_id`: Unique step identifier
  - `error`: Error message or reason
  - `context`: Additional error context
  - `agent_module`: Agent module (optional)
  - `agent_id`: Agent instance ID (optional)
  """
  def step_failed(run_id, step_id, error, context \\ %{}, agent_module \\ nil, agent_id \\ nil)

  def step_failed(run_id, step_id, error, context, agent_module, agent_id)
      when is_binary(run_id) and is_binary(step_id) do
    data =
      build_step_data(agent_module, agent_id, context, "failed")
      |> Map.put("error", to_string(error))

    safe_emit(:step, "failed", [run_id, step_id], fn ->
      Event.step(:failed, run_id, step_id, data)
    end)
  end

  # Simplified step_failed for linter-generated code.
  # Maps (workflow_id, step_id, reason, metadata, source, label) →
  # step_failed(run_id, step_id, error, context, agent_module, agent_id)
  def step_failed(workflow_id, step_id, reason, metadata, source, label)
      when is_binary(workflow_id) and is_binary(step_id) and is_binary(reason) and
             is_atom(source) and is_binary(label) do
    step_failed(workflow_id, step_id, reason, metadata, source, label)
  end

  @doc """
  Notify that a step has timed out.

  ## Parameters
  - `run_id`: Parent run identifier
  - `step_id`: Unique step identifier
  - `timeout_ms`: Timeout duration that was exceeded
  - `context`: Additional timeout context
  - `agent_module`: Agent module (optional)
  - `agent_id`: Agent instance ID (optional)
  """
  def step_timeout(
        run_id,
        step_id,
        timeout_ms,
        context \\ %{},
        agent_module \\ nil,
        agent_id \\ nil
      )
      when is_binary(run_id) and is_binary(step_id) and is_integer(timeout_ms) do
    data =
      build_step_data(agent_module, agent_id, context, "timeout")
      |> Map.put("timeout_ms", timeout_ms)

    safe_emit(:step, "timeout", [run_id, step_id], fn ->
      Event.step(:timeout, run_id, step_id, data)
    end)
  end

  @doc """
  Notify that a step is being retried.

  ## Parameters
  - `run_id`: Parent run identifier
  - `step_id`: Unique step identifier (new ID for retry)
  - `original_step_id`: Original step ID that failed
  - `attempt`: Retry attempt number (1, 2, 3...)
  - `context`: Retry context
  - `agent_module`: Agent module (optional)
  - `agent_id`: Agent instance ID (optional)
  """
  def step_retry(
        run_id,
        step_id,
        original_step_id,
        attempt,
        context \\ %{},
        agent_module \\ nil,
        agent_id \\ nil
      )

  def step_retry(run_id, step_id, original_step_id, attempt, context, agent_module, agent_id)
      when is_binary(run_id) and is_binary(step_id) and
             is_binary(original_step_id) and is_integer(attempt) do
    data =
      build_step_data(agent_module, agent_id, context, "retry")
      |> Map.put("original_step_id", original_step_id)
      |> Map.put("attempt", attempt)

    safe_emit(:step, "retry", [run_id, step_id, attempt], fn ->
      Event.step(:retry, run_id, step_id, data)
    end)
  end

  # Simplified step_retry for linter-generated code.
  # Maps (workflow_id, step_id, attempt, reason, metadata, source, label) →
  # step_retry(run_id, step_id, original_step_id, attempt, context, agent_module, agent_id)
  def step_retry(workflow_id, step_id, attempt, reason, metadata, source, label)
      when is_binary(workflow_id) and is_binary(step_id) and is_integer(attempt) and
             is_binary(reason) and is_atom(source) and is_binary(label) do
    # Use step_id as original_step_id (assuming retry uses same ID)
    step_retry(
      workflow_id,
      step_id,
      step_id,
      attempt,
      Map.put(metadata, :reason, reason),
      source,
      label
    )
  end

  ## Health and Diagnostics

  @doc """
  Check if Runtime system is available and responsive.

  Returns true if Runtime.Coordinator is running and responsive.
  """
  def health_check do
    try do
      case GenServer.whereis(Prismatic.Runtime.Coordinator) do
        nil ->
          {:error, :coordinator_not_running}

        pid when is_pid(pid) ->
          # Try to get health status with timeout
          case GenServer.call(pid, :health_status, 1000) do
            health when health in [:healthy, :degraded, :critical] ->
              {:ok, health}

            _ ->
              {:error, :unexpected_response}
          end
      end
    rescue
      e -> {:error, {:exception, e}}
    catch
      :exit, reason -> {:error, {:exit, reason}}
    end
  end

  @doc """
  Get current runtime metrics from Coordinator.

  Useful for orchestrators that want to make decisions based on system load.
  """
  def get_runtime_metrics do
    case GenServer.whereis(Prismatic.Runtime.Coordinator) do
      nil ->
        {:error, :coordinator_not_running}

      pid ->
        try do
          GenServer.call(pid, :get_metrics, 2000)
        rescue
          e -> {:error, e}
        catch
          :exit, reason -> {:error, reason}
        end
    end
  end

  ## Private Functions

  # Safely emit event with error handling and telemetry
  defp safe_emit(event_type, event_name, args, emit_fun) do
    start_time = System.monotonic_time(:microsecond)

    try do
      result = emit_fun.()

      # Emit success telemetry
      end_time = System.monotonic_time(:microsecond)

      :telemetry.execute(
        [:prismatic, :runtime, :adapter, event_type, String.to_atom(event_name)],
        %{duration: end_time - start_time},
        %{args: args, result: result}
      )

      result
    rescue
      error ->
        Logger.debug(
          "Runtime Adapter failed to emit #{event_type}:#{event_name}: #{inspect(error)}"
        )

        # Emit error telemetry
        :telemetry.execute(
          [:prismatic, :runtime, :adapter, :error],
          %{},
          %{event_type: event_type, event_name: event_name, error: inspect(error)}
        )

        {:error, error}
    catch
      kind, reason ->
        Logger.debug(
          "Runtime Adapter caught #{kind}:#{inspect(reason)} for #{event_type}:#{event_name}"
        )

        :telemetry.execute(
          [:prismatic, :runtime, :adapter, :error],
          %{},
          %{event_type: event_type, event_name: event_name, error: {kind, reason}}
        )

        {:error, {kind, reason}}
    end
  end

  # Build step data with agent information
  defp build_step_data(agent_module, agent_id, context, event) do
    # Handle nil context gracefully
    context_map = context || %{}
    base_data = Map.merge(context_map, %{"event" => event})

    if agent_module && agent_id do
      Event.with_agent(base_data, agent_module, agent_id)
    else
      base_data
    end
  end

  ## Compatibility Wrappers for Linter-Generated Code
  ##
  ## These functions provide a simpler API for auto-generated mycelial event emissions.
  ## They map to the full step_* functions above with sensible defaults.

  # Simplified step_enqueued for linter-generated code.
  # Maps (workflow_id, step_id, metadata, source, label) →
  # step_enqueued(run_id, step_id, agent_module, agent_id, context)
  def step_enqueued(workflow_id, step_id, metadata, source, label)
      when is_binary(workflow_id) and is_binary(step_id) and is_atom(source) and
             is_binary(label) do
    # Use source as agent_module, label as agent_id
    step_enqueued(workflow_id, step_id, source, label, metadata)
  end

  # Simplified step_started for linter-generated code.
  # Maps (workflow_id, step_id, metadata, source, label) →
  # step_started(run_id, step_id, agent_module, agent_id, context)
  def step_started(workflow_id, step_id, metadata, source, label)
      when is_binary(workflow_id) and is_binary(step_id) and is_atom(source) and
             is_binary(label) do
    step_started(workflow_id, step_id, source, label, metadata)
  end

  # Simplified step_finished for linter-generated code.
  # Maps (workflow_id, step_id, status, metadata, duration_ms, source, label) →
  # step_finished(run_id, step_id, status, result, latency_ms, agent_module, agent_id)
  def step_finished(workflow_id, step_id, status, metadata, duration_ms, source, label)
      when is_binary(workflow_id) and is_binary(step_id) and is_atom(status) and
             is_integer(duration_ms) and is_atom(source) and is_binary(label) do
    # Convert atom status to string for existing API
    status_str = Atom.to_string(status)
    step_finished(workflow_id, step_id, status_str, metadata, duration_ms, source, label)
  end

  # Simplified step_failed for linter-generated code.
  # Maps (workflow_id, step_id, reason, metadata, source, label) →
  # step_failed(run_id, step_id, error, context, agent_module, agent_id)
  def step_failed(workflow_id, step_id, reason, metadata, source, label)
      when is_binary(workflow_id) and is_binary(step_id) and is_binary(reason) and
             is_atom(source) and is_binary(label) do
    step_failed(workflow_id, step_id, reason, metadata, source, label)
  end

  # Simplified step_retry for linter-generated code.
  # Maps (workflow_id, step_id, attempt, reason, metadata, source, label) →
  # step_retry(run_id, step_id, original_step_id, attempt, context, agent_module, agent_id)
  def step_retry(workflow_id, step_id, attempt, reason, metadata, source, label)
      when is_binary(workflow_id) and is_binary(step_id) and is_integer(attempt) and
             is_binary(reason) and is_atom(source) and is_binary(label) do
    # Use step_id as original_step_id (assuming retry uses same ID)
    step_retry(
      workflow_id,
      step_id,
      step_id,
      attempt,
      Map.put(metadata, :reason, reason),
      source,
      label
    )
  end
end
