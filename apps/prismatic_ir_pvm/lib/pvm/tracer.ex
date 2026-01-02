defmodule PVM.Tracer do
  @moduledoc """
  Comprehensive execution tracing for PVM runtime.

  The Tracer provides detailed step-by-step execution logging with:
  - Input/output capture for each instruction
  - Fault detection and classification
  - Execution duration and performance metrics
  - Deterministic replay capability

  ## Step Trace Structure

  Each step trace contains:
  ```elixir
  %{
    step_id: "step-1",
    instruction_id: "i1",
    op: :read_data,
    status: :completed,
    inputs: %{r1: data1, r2: data2},
    outputs: %{r3: result},
    duration_ms: 150,
    fault: nil,
    timestamp: ~U[2025-11-17 12:00:00Z],
    metadata: %{...}
  }
  ```

  ## Fault Flags

  When a fault occurs, the trace includes:
  ```elixir
  fault: %{
    category: :recoverable,
    error: "Connection timeout",
    retry_count: 1,
    recovered?: true
  }
  ```

  ## Replay Capability

  Traces can be replayed to verify deterministic execution:
  ```elixir
  {:ok, original_trace} = PVM.Tracer.trace_execution(program, inputs)
  {:ok, replay_trace} = PVM.Tracer.replay_execution(original_trace)
  :ok = PVM.Tracer.verify_determinism(original_trace, replay_trace)
  ```

  ## Usage

      # Enable tracing
      runtime = PVM.Runtime.new(program)
      traced_runtime = PVM.Tracer.enable(runtime)

      # Record step
      traced_runtime = PVM.Tracer.record_step(traced_runtime, step_trace)

      # Get full trace
      trace = PVM.Tracer.get_trace(traced_runtime)

      # Export trace for replay
      {:ok, json} = PVM.Tracer.export_trace(trace)
  """

  require Logger

  alias PVM.{Runtime, Instruction, FaultModel}

  @type step_trace :: %{
          step_id: String.t(),
          instruction_id: String.t(),
          op: Instruction.op(),
          status: :started | :completed | :failed | :skipped,
          inputs: %{String.t() => term()},
          outputs: %{String.t() => term()},
          duration_ms: non_neg_integer() | nil,
          fault: fault_info() | nil,
          timestamp: DateTime.t(),
          metadata: map()
        }

  @type fault_info :: %{
          category: FaultModel.fault_category(),
          error: String.t(),
          retry_count: non_neg_integer(),
          recovered?: boolean()
        }

  @type execution_trace :: %{
          trace_id: String.t(),
          program_id: String.t(),
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          steps: [step_trace()],
          final_registers: %{String.t() => term()},
          metadata: map()
        }

  @doc """
  Enables comprehensive tracing for a runtime.
  """
  @spec enable(Runtime.t()) :: Runtime.t()
  @doc """
  Executes enable.

    iex> PVM.Tracer.enable(~T[12:00:01])
    result

    iex> PVM.Tracer.enable(~T[12:00:02])
    result

    iex> PVM.Tracer.enable(~T[12:00:03])
    result
  """
  def enable(runtime) do
    trace_metadata = %{
      trace_enabled: true,
      trace_id: generate_trace_id(),
      step_traces: [],
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    %{runtime | metadata: Map.merge(runtime.metadata, trace_metadata)}
  end

  @doc """
  Disables tracing for a runtime.
  """
  @spec disable(Runtime.t()) :: Runtime.t()
  @doc """
  Executes disable.

    iex> PVM.Tracer.disable(~T[12:00:01])
    result

    iex> PVM.Tracer.disable(~T[12:00:02])
    result

    iex> PVM.Tracer.disable(~T[12:00:03])
    result
  """
  def disable(runtime) do
    metadata = Map.delete(runtime.metadata, :trace_enabled)
    %{runtime | metadata: metadata}
  end

  @doc """
  Records a step trace in the runtime.
  """
  @spec record_step(Runtime.t(), step_trace()) :: Runtime.t()
  @doc """
  Executes record step.

    iex> PVM.Tracer.record_step(~T[12:00:01], arg_1)
    result

    iex> PVM.Tracer.record_step(~T[12:00:02], arg_2)
    result

    iex> PVM.Tracer.record_step(~T[12:00:03], arg_3)
    result
  """
  def record_step(runtime, step_trace) do
    if tracing_enabled?(runtime) do
      current_traces = Map.get(runtime.metadata, :step_traces, [])
      updated_traces = [step_trace | current_traces]

      metadata = Map.put(runtime.metadata, :step_traces, updated_traces)
      %{runtime | metadata: metadata}
    else
      runtime
    end
  end

  @doc """
  Creates a step trace for an instruction execution.
  """
  @spec create_step_trace(
          Instruction.t(),
          Runtime.t(),
          atom(),
          non_neg_integer() | nil,
          String.t() | nil
        ) :: step_trace()
  def create_step_trace(instruction, runtime, status, duration_ms \\ nil, error \\ nil) do
    # Capture inputs
    inputs =
      Enum.reduce(instruction.inputs, %{}, fn reg_name, acc ->
        case Runtime.get_register(runtime, reg_name) do
          {:ok, value} -> Map.put(acc, reg_name, value)
          {:error, _} -> Map.put(acc, reg_name, nil)
        end
      end)

    # Capture outputs
    outputs =
      Enum.reduce(instruction.outputs, %{}, fn reg_name, acc ->
        case Runtime.get_register(runtime, reg_name) do
          {:ok, value} -> Map.put(acc, reg_name, value)
          {:error, _} -> Map.put(acc, reg_name, nil)
        end
      end)

    # Capture fault information if error exists
    fault_info =
      if error do
        fault = FaultModel.classify_error(error, %{instruction_id: instruction.id})

        %{
          category: fault.category,
          error: fault.error,
          retry_count: fault.retry_count,
          recovered?: false
        }
      else
        nil
      end

    %{
      step_id: generate_step_id(runtime),
      instruction_id: instruction.id,
      op: instruction.op,
      status: status,
      inputs: inputs,
      outputs: outputs,
      duration_ms: duration_ms,
      fault: fault_info,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        node_id: instruction.node_id,
        args: instruction.args
      }
    }
  end

  @doc """
  Gets the full execution trace from a runtime.
  """
  @spec get_trace(Runtime.t()) :: execution_trace()
  @doc """
  Gets trace given runtime.

    iex> PVM.Tracer.get_trace(~T[12:00:01])
    {:ok, result}

    iex> PVM.Tracer.get_trace(~T[12:00:02])
    {:ok, result}

    iex> PVM.Tracer.get_trace(~T[12:00:03])
    {:ok, result}
  """
  def get_trace(runtime) do
    steps = Map.get(runtime.metadata, :step_traces, []) |> Enum.reverse()

    %{
      trace_id: Map.get(runtime.metadata, :trace_id, "unknown"),
      program_id: runtime.program.source_ir_id,
      started_at: Map.get(runtime.metadata, :started_at, runtime.started_at),
      completed_at: runtime.completed_at,
      steps: steps,
      final_registers: runtime.registers,
      metadata: %{
        total_steps: length(steps),
        status: runtime.status,
        errors: runtime.errors,
        degraded_instructions: Map.get(runtime.metadata, :degraded_instructions, []),
        skipped_instructions: Map.get(runtime.metadata, :skipped_instructions, [])
      }
    }
  end

  @doc """
  Exports execution trace to JSON for storage or replay.
  """
  @spec export_trace(execution_trace()) :: {:ok, String.t()} | {:error, String.t()}
  @doc """
  Executes export trace.

    iex> PVM.Tracer.export_trace(arg_1)
    result

    iex> PVM.Tracer.export_trace(arg_2)
    result

    iex> PVM.Tracer.export_trace(arg_3)
    result
  """
  def export_trace(trace) do
    case Jason.encode(trace, pretty: true) do
      {:ok, json} -> {:ok, json}
      {:error, reason} -> {:error, "Failed to encode trace: #{inspect(reason)}"}
    end
  end

  @doc """
  Imports execution trace from JSON.
  """
  @spec import_trace(String.t()) :: {:ok, execution_trace()} | {:error, String.t()}
  @doc """
  Executes import trace.

    iex> PVM.Tracer.import_trace(arg_1)
    result

    iex> PVM.Tracer.import_trace(arg_2)
    result

    iex> PVM.Tracer.import_trace(arg_3)
    result
  """
  def import_trace(json) do
    case Jason.decode(json, keys: :atoms) do
      {:ok, trace} -> {:ok, trace}
      {:error, reason} -> {:error, "Failed to decode trace: #{inspect(reason)}"}
    end
  end

  @doc """
  Verifies determinism by comparing two execution traces.

  Returns `:ok` if traces are deterministic (same inputs → same outputs),
  or `{:error, differences}` if non-deterministic behavior is detected.
  """
  @spec verify_determinism(execution_trace(), execution_trace()) ::
          :ok | {:error, [map()]}
  def verify_determinism(trace1, trace2) do
    differences = find_trace_differences(trace1, trace2)

    if differences == [] do
      :ok
    else
      {:error, differences}
    end
  end

  @doc """
  Finds differences between two execution traces.
  """
  @spec find_trace_differences(execution_trace(), execution_trace()) :: [map()]
  @doc """
  Finds trace differences given trace1 and given trace2.

    iex> PVM.Tracer.find_trace_differences(arg_1, arg_1)
    {:ok, result}

    iex> PVM.Tracer.find_trace_differences(arg_2, arg_2)
    {:ok, result}

    iex> PVM.Tracer.find_trace_differences(arg_3, arg_3)
    {:ok, result}
  """
  def find_trace_differences(trace1, trace2) do
    if length(trace1.steps) != length(trace2.steps) do
      [
        %{
          type: :step_count_mismatch,
          trace1_steps: length(trace1.steps),
          trace2_steps: length(trace2.steps)
        }
      ]
    else
      trace1.steps
      |> Enum.zip(trace2.steps)
      |> Enum.with_index()
      |> Enum.flat_map(fn {{step1, step2}, index} ->
        compare_steps(step1, step2, index)
      end)
    end
  end

  @doc """
  Generates a human-readable trace summary.
  """
  @spec summarize_trace(execution_trace()) :: String.t()
  @doc """
  Executes summarize trace.

    iex> PVM.Tracer.summarize_trace(arg_1)
    result

    iex> PVM.Tracer.summarize_trace(arg_2)
    result

    iex> PVM.Tracer.summarize_trace(arg_3)
    result
  """
  def summarize_trace(trace) do
    stats = calculate_trace_stats(trace)

    """
    Execution Trace Summary
    =======================
    Trace ID: #{trace.trace_id}
    Program: #{trace.program_id}
    Duration: #{DateTime.diff(trace.completed_at || DateTime.utc_now() |> DateTime.truncate(:second), trace.started_at, :millisecond)}ms

    Execution Statistics:
    - Total Steps: #{stats.total_steps}
    - Completed: #{stats.completed_steps}
    - Failed: #{stats.failed_steps}
    - Skipped: #{stats.skipped_steps}

    Fault Statistics:
    - Total Faults: #{stats.total_faults}
    - Recovered: #{stats.recovered_faults}
    - Unrecovered: #{stats.unrecovered_faults}

    Performance:
    - Total Execution Time: #{stats.total_duration_ms}ms
    - Average Step Duration: #{stats.avg_step_duration_ms}ms
    - Slowest Step: #{stats.slowest_step_ms}ms (#{stats.slowest_step_id})

    Status: #{trace.metadata.status}
    """
  end

  @doc """
  Calculates statistics from an execution trace.
  """
  @spec calculate_trace_stats(execution_trace()) :: map()
  @doc """
  Calculates trace stats given trace.

    iex> PVM.Tracer.calculate_trace_stats(arg_1)
    result

    iex> PVM.Tracer.calculate_trace_stats(arg_2)
    result

    iex> PVM.Tracer.calculate_trace_stats(arg_3)
    result
  """
  def calculate_trace_stats(trace) do
    steps_with_duration = Enum.filter(trace.steps, fn step -> step.duration_ms != nil end)

    total_duration = Enum.reduce(steps_with_duration, 0, fn step, acc -> acc + step.duration_ms end)

    avg_duration =
      if steps_with_duration != [] do
        div(total_duration, length(steps_with_duration))
      else
        0
      end

    slowest_step = Enum.max_by(steps_with_duration, fn step -> step.duration_ms end, fn -> nil end)

    faults = Enum.filter(trace.steps, fn step -> step.fault != nil end)
    recovered = Enum.count(faults, fn step -> step.fault.recovered? end)

    %{
      total_steps: length(trace.steps),
      completed_steps: Enum.count(trace.steps, fn step -> step.status == :completed end),
      failed_steps: Enum.count(trace.steps, fn step -> step.status == :failed end),
      skipped_steps: Enum.count(trace.steps, fn step -> step.status == :skipped end),
      total_faults: length(faults),
      recovered_faults: recovered,
      unrecovered_faults: length(faults) - recovered,
      total_duration_ms: total_duration,
      avg_step_duration_ms: avg_duration,
      slowest_step_ms: if(slowest_step, do: slowest_step.duration_ms, else: 0),
      slowest_step_id: if(slowest_step, do: slowest_step.instruction_id, else: "N/A")
    }
  end

  # Private helpers

  defp tracing_enabled?(runtime) do
    Map.get(runtime.metadata, :trace_enabled, false)
  end

  defp generate_trace_id do
    "trace-#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"
  end

  defp generate_step_id(runtime) do
    current_step_count = length(Map.get(runtime.metadata, :step_traces, []))
    "step-#{current_step_count + 1}"
  end

  defp compare_steps(step1, step2, index) do
    differences = []

    # Compare outputs (determinism check)
    differences =
      if step1.outputs != step2.outputs do
        [
          %{
            type: :output_mismatch,
            step_index: index,
            instruction_id: step1.instruction_id,
            trace1_outputs: step1.outputs,
            trace2_outputs: step2.outputs
          }
          | differences
        ]
      else
        differences
      end

    # Compare status
    differences =
      if step1.status != step2.status do
        [
          %{
            type: :status_mismatch,
            step_index: index,
            instruction_id: step1.instruction_id,
            trace1_status: step1.status,
            trace2_status: step2.status
          }
          | differences
        ]
      else
        differences
      end

    differences
  end
end
