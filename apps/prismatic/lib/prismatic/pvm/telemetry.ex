defmodule Prismatic.PVM.Telemetry do
  @moduledoc """
  Advanced telemetry and observability for the PVM execution pipeline.

  This module provides enhanced monitoring, tracing, and metrics collection
  for the IR→PVM execution pathway. It extends the basic telemetry with:

  - **Memory Usage Tracking**: Per-step heap and process memory measurement
  - **Register Access Tracking**: Read/write patterns for optimization insights
  - **Execution Trace Export**: Complete execution traces for debugging
  - **Pipeline Metrics**: End-to-end metrics for the IR→Compile→Execute flow
  - **Performance Baselines**: Comparative metrics for regression detection

  ## Architecture

  ```
  IR.normalize → IR.validate → PVM.compile → PVM.Engine.run
      ↓              ↓              ↓              ↓
  Telemetry     Telemetry      Telemetry      Telemetry
      ↓              ↓              ↓              ↓
                 Aggregator ← ← ← ← ← ← ← ← ←
                      ↓
                ExecutionTrace
                      ↓
                  Metrics
  ```

  ## Telemetry Events (Extended)

  ### Pipeline Events
  - `[:prismatic, :pvm, :pipeline, :start]` - Full pipeline initiated
  - `[:prismatic, :pvm, :pipeline, :stop]` - Full pipeline completed
  - `[:prismatic, :pvm, :pipeline, :exception]` - Pipeline error

  ### Memory Events
  - `[:prismatic, :pvm, :memory, :snapshot]` - Memory snapshot per step

  ### Register Events
  - `[:prismatic, :pvm, :register, :read]` - Register read access
  - `[:prismatic, :pvm, :register, :write]` - Register write access

  ### Trace Events
  - `[:prismatic, :pvm, :trace, :start]` - Trace recording started
  - `[:prismatic, :pvm, :trace, :stop]` - Trace recording completed
  - `[:prismatic, :pvm, :trace, :export]` - Trace exported

  ## Usage Examples

      # Start execution with enhanced telemetry
      {:ok, trace} = Telemetry.start_trace(session_id)
      {:ok, engine} = Engine.run(engine)
      {:ok, trace} = Telemetry.stop_trace(session_id)

      # Export trace to JSON
      json = Telemetry.export_trace(trace, :json)

      # Get pipeline metrics
      metrics = Telemetry.get_pipeline_metrics(session_id)

  ## Metrics Collected

  | Metric | Unit | Description |
  |--------|------|-------------|
  | `normalize_duration_ms` | ms | IR normalization time |
  | `validate_duration_ms` | ms | IR validation time |
  | `compile_duration_ms` | ms | PVM compilation time |
  | `execute_duration_ms` | ms | Total execution time |
  | `step_count` | count | Number of instructions executed |
  | `memory_peak_bytes` | bytes | Peak memory during execution |
  | `register_reads` | count | Total register read operations |
  | `register_writes` | count | Total register write operations |

  """

  require Logger

  alias Prismatic.PVM.Engine

  # Types

  @typedoc "Execution trace containing all telemetry data"
  @type execution_trace :: %{
          trace_id: String.t(),
          session_id: String.t(),
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          status: :recording | :completed | :error,
          phases: [phase_trace()],
          memory_snapshots: [memory_snapshot()],
          register_accesses: [register_access()],
          summary: trace_summary()
        }

  @typedoc "Phase trace for a single pipeline phase"
  @type phase_trace :: %{
          phase: atom(),
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          duration_ms: non_neg_integer() | nil,
          status: :ok | :error,
          error: term() | nil,
          metadata: map()
        }

  @typedoc "Memory snapshot at a point in execution"
  @type memory_snapshot :: %{
          step: non_neg_integer(),
          timestamp: DateTime.t(),
          heap_size: non_neg_integer(),
          stack_size: non_neg_integer(),
          total_memory: non_neg_integer(),
          reductions: non_neg_integer()
        }

  @typedoc "Register access record"
  @type register_access :: %{
          step: non_neg_integer(),
          register: String.t(),
          operation: :read | :write,
          value_size: non_neg_integer(),
          timestamp: DateTime.t()
        }

  @typedoc "Summary of execution trace"
  @type trace_summary :: %{
          total_duration_ms: non_neg_integer(),
          step_count: non_neg_integer(),
          memory_peak_bytes: non_neg_integer(),
          memory_avg_bytes: non_neg_integer(),
          register_reads: non_neg_integer(),
          register_writes: non_neg_integer(),
          error_count: non_neg_integer()
        }

  @typedoc "Pipeline metrics for the complete IR→PVM flow"
  @type pipeline_metrics :: %{
          session_id: String.t(),
          normalize_duration_ms: non_neg_integer(),
          validate_duration_ms: non_neg_integer(),
          compile_duration_ms: non_neg_integer(),
          execute_duration_ms: non_neg_integer(),
          total_duration_ms: non_neg_integer(),
          step_count: non_neg_integer(),
          instruction_count: non_neg_integer(),
          memory_peak_bytes: non_neg_integer(),
          status: :ok | :error,
          timestamp: DateTime.t()
        }

  # ETS table for active traces
  @traces_table :pvm_telemetry_traces
  @metrics_table :pvm_telemetry_metrics

  # Public API

  @doc """
  Initialize telemetry tables.

  Must be called on application startup to create ETS tables for trace storage.

  ## Examples

      Telemetry.init()
      # => :ok

  """
  @spec init() :: :ok
  def init do
    # Create traces table if not exists
    case :ets.whereis(@traces_table) do
      :undefined ->
        :ets.new(@traces_table, [:set, :public, :named_table, read_concurrency: true])

      _ ->
        :ok
    end

    # Create metrics table if not exists
    case :ets.whereis(@metrics_table) do
      :undefined ->
        :ets.new(@metrics_table, [:set, :public, :named_table, read_concurrency: true])

      _ ->
        :ok
    end

    :ok
  end

  @doc """
  Start recording an execution trace.

  Creates a new trace for the given session and begins recording telemetry events.

  ## Parameters

  - `session_id` - Session identifier for the trace

  ## Returns

  - `{:ok, trace_id}` - Trace started successfully
  - `{:error, reason}` - Failed to start trace

  ## Examples

      {:ok, trace_id} = Telemetry.start_trace("session-123")

  """
  @spec start_trace(String.t()) :: {:ok, String.t()} | {:error, term()}
  def start_trace(session_id) when is_binary(session_id) do
    ensure_tables_exist()

    trace_id = generate_trace_id(session_id)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    trace = %{
      trace_id: trace_id,
      session_id: session_id,
      started_at: now,
      completed_at: nil,
      status: :recording,
      phases: [],
      memory_snapshots: [],
      register_accesses: [],
      summary: %{
        total_duration_ms: 0,
        step_count: 0,
        memory_peak_bytes: 0,
        memory_avg_bytes: 0,
        register_reads: 0,
        register_writes: 0,
        error_count: 0
      }
    }

    :ets.insert(@traces_table, {session_id, trace})

    emit_telemetry(:trace_start, %{}, %{trace_id: trace_id, session_id: session_id})

    {:ok, trace_id}
  end

  @doc """
  Stop recording an execution trace.

  Finalizes the trace and calculates summary statistics.

  ## Parameters

  - `session_id` - Session identifier for the trace

  ## Returns

  - `{:ok, execution_trace()}` - Completed trace with summary
  - `{:error, :not_found}` - No active trace for session

  ## Examples

      {:ok, trace} = Telemetry.stop_trace("session-123")
      trace.summary.total_duration_ms
      # => 150

  """
  @spec stop_trace(String.t()) :: {:ok, execution_trace()} | {:error, :not_found}
  def stop_trace(session_id) when is_binary(session_id) do
    ensure_tables_exist()

    case :ets.lookup(@traces_table, session_id) do
      [{^session_id, trace}] ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)
        duration_ms = DateTime.diff(now, trace.started_at, :millisecond)

        summary = calculate_summary(trace, duration_ms)

        completed_trace = %{
          trace
          | completed_at: now,
            status: :completed,
            summary: summary
        }

        :ets.insert(@traces_table, {session_id, completed_trace})

        emit_telemetry(:trace_stop, %{duration_ms: duration_ms}, %{
          trace_id: trace.trace_id,
          session_id: session_id
        })

        {:ok, completed_trace}

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Record a phase in the execution pipeline.

  Adds a phase record to the active trace.

  ## Parameters

  - `session_id` - Session identifier
  - `phase` - Phase name (:normalize, :validate, :compile, :execute)
  - `status` - Phase status (:ok or :error)
  - `duration_ms` - Phase duration in milliseconds
  - `metadata` - Additional phase metadata

  ## Examples

      Telemetry.record_phase("session-123", :compile, :ok, 5, %{instruction_count: 10})

  """
  @spec record_phase(String.t(), atom(), :ok | :error, non_neg_integer(), map()) :: :ok
  def record_phase(session_id, phase, status, duration_ms, metadata \\ %{}) do
    ensure_tables_exist()

    case :ets.lookup(@traces_table, session_id) do
      [{^session_id, trace}] ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        phase_record = %{
          phase: phase,
          started_at: DateTime.add(now, -duration_ms, :millisecond),
          completed_at: now,
          duration_ms: duration_ms,
          status: status,
          error: nil,
          metadata: metadata
        }

        updated_trace = %{trace | phases: trace.phases ++ [phase_record]}
        :ets.insert(@traces_table, {session_id, updated_trace})

      [] ->
        Logger.debug("No active trace for session #{session_id}")
    end

    :ok
  end

  @doc """
  Record a memory snapshot.

  Captures current memory state of the execution process.

  ## Parameters

  - `session_id` - Session identifier
  - `step` - Current execution step

  ## Examples

      Telemetry.record_memory_snapshot("session-123", 5)

  """
  @spec record_memory_snapshot(String.t(), non_neg_integer()) :: :ok
  def record_memory_snapshot(session_id, step) do
    ensure_tables_exist()

    # Get process memory info
    memory_info = :erlang.process_info(self(), [:heap_size, :stack_size, :reductions])

    snapshot = %{
      step: step,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      heap_size: Map.get(memory_info, :heap_size) * 8,
      stack_size: Map.get(memory_info, :stack_size) * 8,
      total_memory:
        (Keyword.get(memory_info, :heap_size, 0) + Keyword.get(memory_info, :stack_size, 0)) * 8,
      reductions: Map.get(memory_info, :reductions)
    }

    case :ets.lookup(@traces_table, session_id) do
      [{^session_id, trace}] ->
        updated_trace = %{trace | memory_snapshots: trace.memory_snapshots ++ [snapshot]}
        :ets.insert(@traces_table, {session_id, updated_trace})

        emit_telemetry(
          :memory_snapshot,
          %{
            heap_size: snapshot.heap_size,
            total_memory: snapshot.total_memory,
            reductions: snapshot.reductions
          },
          %{
            session_id: session_id,
            step: step
          }
        )

      [] ->
        :ok
    end

    :ok
  end

  @doc """
  Record a register access.

  Tracks read or write operations on registers.

  ## Parameters

  - `session_id` - Session identifier
  - `step` - Current execution step
  - `register` - Register name
  - `operation` - :read or :write
  - `value` - Value being read/written (for size calculation)

  ## Examples

      Telemetry.record_register_access("session-123", 3, "r0", :write, %{data: "test"})

  """
  @spec record_register_access(String.t(), non_neg_integer(), String.t(), :read | :write, term()) ::
          :ok
  def record_register_access(session_id, step, register, operation, value) do
    ensure_tables_exist()

    value_size = :erlang.external_size(value)

    access = %{
      step: step,
      register: register,
      operation: operation,
      value_size: value_size,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    case :ets.lookup(@traces_table, session_id) do
      [{^session_id, trace}] ->
        updated_trace = %{trace | register_accesses: trace.register_accesses ++ [access]}
        :ets.insert(@traces_table, {session_id, updated_trace})

        emit_telemetry(:register_access, %{value_size: value_size}, %{
          session_id: session_id,
          step: step,
          register: register,
          operation: operation
        })

      [] ->
        :ok
    end

    :ok
  end

  @doc """
  Get the active trace for a session.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  - `{:ok, execution_trace()}` - Active or completed trace
  - `{:error, :not_found}` - No trace for session

  """
  @spec get_trace(String.t()) :: {:ok, execution_trace()} | {:error, :not_found}
  def get_trace(session_id) do
    ensure_tables_exist()

    case :ets.lookup(@traces_table, session_id) do
      [{^session_id, trace}] -> {:ok, trace}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Export trace to specified format.

  ## Parameters

  - `trace` - Execution trace to export
  - `format` - Export format (:json, :map, :summary)

  ## Returns

  Formatted trace data

  ## Examples

      json = Telemetry.export_trace(trace, :json)
      # => "{\"trace_id\": \"trace-...\", ...}"

  """
  @spec export_trace(execution_trace(), :json | :map | :summary) :: String.t() | map()
  def export_trace(trace, :json) do
    export_data = prepare_export_data(trace)
    Jason.encode!(export_data, pretty: true)
  end

  def export_trace(trace, :map) do
    prepare_export_data(trace)
  end

  def export_trace(trace, :summary) do
    %{
      trace_id: trace.trace_id,
      session_id: trace.session_id,
      status: trace.status,
      duration_ms: trace.summary.total_duration_ms,
      step_count: trace.summary.step_count,
      memory_peak_bytes: trace.summary.memory_peak_bytes,
      register_reads: trace.summary.register_reads,
      register_writes: trace.summary.register_writes,
      error_count: trace.summary.error_count
    }
  end

  @doc """
  Record complete pipeline metrics.

  Stores aggregated metrics for the full IR→PVM pipeline execution.

  ## Parameters

  - `session_id` - Session identifier
  - `metrics` - Pipeline metrics map

  ## Examples

      Telemetry.record_pipeline_metrics("session-123", %{
        normalize_duration_ms: 2,
        validate_duration_ms: 1,
        compile_duration_ms: 5,
        execute_duration_ms: 100
      })

  """
  @spec record_pipeline_metrics(String.t(), map()) :: :ok
  def record_pipeline_metrics(session_id, metrics) do
    ensure_tables_exist()

    pipeline_metrics = %{
      session_id: session_id,
      normalize_duration_ms: Map.get(metrics, :normalize_duration_ms, 0),
      validate_duration_ms: Map.get(metrics, :validate_duration_ms, 0),
      compile_duration_ms: Map.get(metrics, :compile_duration_ms, 0),
      execute_duration_ms: Map.get(metrics, :execute_duration_ms, 0),
      total_duration_ms:
        Map.get(metrics, :normalize_duration_ms, 0) +
          Map.get(metrics, :validate_duration_ms, 0) +
          Map.get(metrics, :compile_duration_ms, 0) +
          Map.get(metrics, :execute_duration_ms, 0),
      step_count: Map.get(metrics, :step_count, 0),
      instruction_count: Map.get(metrics, :instruction_count, 0),
      memory_peak_bytes: Map.get(metrics, :memory_peak_bytes, 0),
      status: Map.get(metrics, :status, :ok),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    :ets.insert(@metrics_table, {session_id, pipeline_metrics})

    emit_telemetry(
      :pipeline_complete,
      %{
        total_duration_ms: pipeline_metrics.total_duration_ms,
        step_count: pipeline_metrics.step_count
      },
      %{
        session_id: session_id,
        status: pipeline_metrics.status
      }
    )

    :ok
  end

  @doc """
  Get pipeline metrics for a session.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  - `{:ok, pipeline_metrics()}` - Metrics for the session
  - `{:error, :not_found}` - No metrics for session

  """
  @spec get_pipeline_metrics(String.t()) :: {:ok, pipeline_metrics()} | {:error, :not_found}
  def get_pipeline_metrics(session_id) do
    ensure_tables_exist()

    case :ets.lookup(@metrics_table, session_id) do
      [{^session_id, metrics}] -> {:ok, metrics}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Get all pipeline metrics.

  Returns metrics for all recorded sessions.

  ## Returns

  List of pipeline metrics

  """
  @spec list_pipeline_metrics() :: [pipeline_metrics()]
  def list_pipeline_metrics do
    ensure_tables_exist()

    :ets.tab2list(@metrics_table)
    |> Enum.map(fn {_session_id, metrics} -> metrics end)
    |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
  end

  @doc """
  Execute IR→PVM pipeline with full telemetry.

  Runs the complete pipeline (normalize → validate → compile → execute)
  with comprehensive telemetry collection.

  ## Parameters

  - `ir` - IR input (map or IRCase)
  - `session_id` - Session identifier
  - `opts` - Execution options

  ## Returns

  - `{:ok, result, trace}` - Successful execution with trace
  - `{:error, reason, trace}` - Error with partial trace

  ## Examples

      {:ok, result, trace} = Telemetry.execute_with_telemetry(ir, "session-123")
      trace.summary.total_duration_ms
      # => 150

  """
  @spec execute_with_telemetry(map(), String.t(), keyword()) ::
          {:ok, term(), execution_trace()} | {:error, term(), execution_trace()}
  def execute_with_telemetry(ir, session_id, opts \\ []) do
    {:ok, _trace_id} = start_trace(session_id)

    emit_telemetry(:pipeline_start, %{system_time: System.system_time()}, %{
      session_id: session_id
    })

    result = execute_pipeline(ir, session_id, opts)

    {:ok, trace} = stop_trace(session_id)

    case result do
      {:ok, engine_result, metrics} ->
        record_pipeline_metrics(session_id, metrics)
        {:ok, engine_result, trace}

      {:error, reason, metrics} ->
        record_pipeline_metrics(session_id, Map.put(metrics, :status, :error))
        {:error, reason, trace}
    end
  end

  # Private Functions

  @spec execute_pipeline(map(), String.t(), keyword()) ::
          {:ok, term(), map()} | {:error, term(), map()}
  defp execute_pipeline(ir, session_id, _opts) do
    metrics = %{step_count: 0, instruction_count: 0, memory_peak_bytes: 0}

    # Phase 1: Normalize
    normalize_start = System.monotonic_time(:millisecond)

    case Prismatic.IR.normalize(ir) do
      {:ok, normalized} ->
        normalize_duration = System.monotonic_time(:millisecond) - normalize_start
        record_phase(session_id, :normalize, :ok, normalize_duration, %{})
        metrics = Map.put(metrics, :normalize_duration_ms, normalize_duration)

        # Phase 2: Validate
        validate_start = System.monotonic_time(:millisecond)

        case Prismatic.IR.validate(normalized) do
          {:ok, validated} ->
            validate_duration = System.monotonic_time(:millisecond) - validate_start
            record_phase(session_id, :validate, :ok, validate_duration, %{})
            metrics = Map.put(metrics, :validate_duration_ms, validate_duration)

            # Phase 3: Compile
            compile_start = System.monotonic_time(:millisecond)

            # Convert normalized IR to IRCase for compiler
            case convert_to_ir_case(validated, session_id) do
              {:ok, ir_case} ->
                case Prismatic.PVM.Compiler.compile(ir_case) do
                  {:ok, program} ->
                    compile_duration = System.monotonic_time(:millisecond) - compile_start

                    record_phase(session_id, :compile, :ok, compile_duration, %{
                      instruction_count: length(program.instructions)
                    })

                    metrics =
                      metrics
                      |> Map.put(:compile_duration_ms, compile_duration)
                      |> Map.put(:instruction_count, length(program.instructions))

                    # Phase 4: Execute
                    execute_start = System.monotonic_time(:millisecond)

                    case Engine.new(program, session_id) do
                      {:ok, engine} ->
                        # Run with memory snapshots
                        case run_with_snapshots(engine, session_id) do
                          {:ok, completed_engine} ->
                            execute_duration =
                              System.monotonic_time(:millisecond) - execute_start

                            record_phase(session_id, :execute, :ok, execute_duration, %{
                              step_count: completed_engine.step_count
                            })

                            metrics =
                              metrics
                              |> Map.put(:execute_duration_ms, execute_duration)
                              |> Map.put(:step_count, completed_engine.step_count)

                            {:ok, completed_engine, metrics}

                          {:error, reason, _engine} ->
                            execute_duration =
                              System.monotonic_time(:millisecond) - execute_start

                            record_phase(session_id, :execute, :error, execute_duration, %{
                              error: reason
                            })

                            {:error, reason,
                             Map.put(metrics, :execute_duration_ms, execute_duration)}
                        end

                      {:error, reason} ->
                        {:error, reason, metrics}
                    end

                  {:error, reason} ->
                    compile_duration = System.monotonic_time(:millisecond) - compile_start

                    record_phase(session_id, :compile, :error, compile_duration, %{
                      error: reason
                    })

                    {:error, reason, Map.put(metrics, :compile_duration_ms, compile_duration)}
                end

              {:error, reason} ->
                {:error, reason, metrics}
            end

          {:error, errors} ->
            validate_duration = System.monotonic_time(:millisecond) - validate_start

            record_phase(session_id, :validate, :error, validate_duration, %{
              error_count: length(errors)
            })

            {:error, {:validation_failed, errors},
             Map.put(metrics, :validate_duration_ms, validate_duration)}
        end

      {:error, reason} ->
        normalize_duration = System.monotonic_time(:millisecond) - normalize_start

        record_phase(session_id, :normalize, :error, normalize_duration, %{error: reason})
        {:error, reason, Map.put(metrics, :normalize_duration_ms, normalize_duration)}
    end
  end

  @spec run_with_snapshots(Engine.t(), String.t()) ::
          {:ok, Engine.t()} | {:error, term(), Engine.t()}
  defp run_with_snapshots(%Engine{status: :ready} = engine, session_id) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    engine = %{engine | status: :running, started_at: now}
    run_loop_with_snapshots(engine, session_id)
  end

  defp run_with_snapshots(%Engine{status: :running} = engine, session_id) do
    run_loop_with_snapshots(engine, session_id)
  end

  defp run_with_snapshots(%Engine{status: :completed} = engine, _session_id) do
    {:ok, engine}
  end

  defp run_with_snapshots(%Engine{status: :error} = engine, _session_id) do
    {:error, engine.error, engine}
  end

  defp run_with_snapshots(%Engine{} = engine, _session_id) do
    {:error, :invalid_engine_status, engine}
  end

  @spec run_loop_with_snapshots(Engine.t(), String.t()) ::
          {:ok, Engine.t()} | {:error, term(), Engine.t()}
  defp run_loop_with_snapshots(engine, session_id) do
    # Record memory before step
    record_memory_snapshot(session_id, engine.step_count)

    case Engine.step(engine) do
      {:ok, %Engine{status: :completed} = completed_engine} ->
        {:ok, completed_engine}

      {:ok, updated_engine} ->
        # Record register accesses for this step
        if length(updated_engine.artifacts) > 0 do
          latest_artifact = List.last(updated_engine.artifacts)

          if latest_artifact.output_register do
            record_register_access(
              session_id,
              updated_engine.step_count,
              latest_artifact.output_register,
              :write,
              latest_artifact.result
            )
          end
        end

        run_loop_with_snapshots(updated_engine, session_id)

      {:error, reason, error_engine} ->
        {:error, reason, error_engine}
    end
  end

  @spec convert_to_ir_case(map(), String.t()) :: {:ok, struct()} | {:error, term()}
  defp convert_to_ir_case(normalized_ir, session_id) do
    alias Prismatic.Orchestration.Canonical.IRCase

    # Build IRCase from normalized IR
    case IRCase.from_input(normalized_ir, session_id) do
      {:ok, ir_case} -> {:ok, ir_case}
      {:error, reason} -> {:error, {:ir_case_conversion_failed, reason}}
    end
  rescue
    e -> {:error, {:ir_case_conversion_exception, Exception.message(e)}}
  end

  @spec calculate_summary(execution_trace(), non_neg_integer()) :: trace_summary()
  defp calculate_summary(trace, total_duration_ms) do
    memory_snapshots = trace.memory_snapshots

    memory_peak =
      case memory_snapshots do
        [] -> 0
        snapshots -> Enum.max_by(snapshots, & &1.total_memory).total_memory
      end

    memory_avg =
      case memory_snapshots do
        [] ->
          0

        snapshots ->
          total = Enum.sum(Enum.map(snapshots, & &1.total_memory))
          div(total, length(snapshots))
      end

    register_reads =
      trace.register_accesses
      |> Enum.filter(&(&1.operation == :read))
      |> length()

    register_writes =
      trace.register_accesses
      |> Enum.filter(&(&1.operation == :write))
      |> length()

    error_phases =
      trace.phases
      |> Enum.filter(&(&1.status == :error))
      |> length()

    %{
      total_duration_ms: total_duration_ms,
      step_count: length(memory_snapshots),
      memory_peak_bytes: memory_peak,
      memory_avg_bytes: memory_avg,
      register_reads: register_reads,
      register_writes: register_writes,
      error_count: error_phases
    }
  end

  @spec prepare_export_data(execution_trace()) :: map()
  defp prepare_export_data(trace) do
    %{
      trace_id: trace.trace_id,
      session_id: trace.session_id,
      started_at: DateTime.to_iso8601(trace.started_at),
      completed_at: trace.completed_at && DateTime.to_iso8601(trace.completed_at),
      status: trace.status,
      phases:
        Enum.map(trace.phases, fn phase ->
          %{
            phase: phase.phase,
            started_at: DateTime.to_iso8601(phase.started_at),
            completed_at: phase.completed_at && DateTime.to_iso8601(phase.completed_at),
            duration_ms: phase.duration_ms,
            status: phase.status,
            metadata: phase.metadata
          }
        end),
      memory_snapshots:
        Enum.map(trace.memory_snapshots, fn snapshot ->
          %{
            step: snapshot.step,
            timestamp: DateTime.to_iso8601(snapshot.timestamp),
            heap_size: snapshot.heap_size,
            stack_size: snapshot.stack_size,
            total_memory: snapshot.total_memory,
            reductions: snapshot.reductions
          }
        end),
      register_accesses:
        Enum.map(trace.register_accesses, fn access ->
          %{
            step: access.step,
            register: access.register,
            operation: access.operation,
            value_size: access.value_size,
            timestamp: DateTime.to_iso8601(access.timestamp)
          }
        end),
      summary: trace.summary
    }
  end

  @spec generate_trace_id(String.t()) :: String.t()
  defp generate_trace_id(session_id) do
    hash =
      :crypto.hash(:sha256, "#{session_id}-#{System.system_time()}")
      |> Base.encode16(case: :lower)
      |> String.slice(0, 16)

    "trace-#{hash}"
  end

  @spec ensure_tables_exist() :: :ok
  defp ensure_tables_exist do
    case :ets.whereis(@traces_table) do
      :undefined -> init()
      _ -> :ok
    end
  end

  @spec emit_telemetry(atom(), map(), map()) :: :ok
  defp emit_telemetry(event_name, measurements, metadata) do
    event = [:prismatic, :pvm, :telemetry, event_name]
    :telemetry.execute(event, measurements, metadata)
  end
end
