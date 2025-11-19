defmodule IRPipeline.SessionContextAdapter do
  @moduledoc """
  IR/PVM adapter for SessionContext integration.

  Provides IR/PVM side integration with OSINT SessionContext,
  enabling seamless reasoning state persistence and restoration.

  This adapter bridges the gap between PVM.Runtime and Prismatic.SessionContext,
  allowing IR/PVM execution state to be persisted across investigation phases.

  ## Architecture

  ```
  PVM.Runtime (Elixir struct)
       ↓ [serialize]
  IR Context Map
       ↓ [IRBridge]
  SessionContext.ir_state (JSONB)
       ↓ [IRBridge]
  IR Context Map
       ↓ [deserialize]
  PVM.Runtime (Elixir struct)
  ```

  ## Usage

      # Persist PVM executor state to SessionContext
      {:ok, session_id} = SessionContextAdapter.persist_state(runtime, session_id)

      # Restore PVM executor state from SessionContext
      {:ok, runtime} = SessionContextAdapter.restore_state(session_id)

      # Sync reasoning progress
      :ok = SessionContextAdapter.sync_progress(session_id, reasoning_step)
  """

  alias PVM.Runtime
  require Logger

  @type session_id :: binary()

  # ============================================================================
  # PVM.Runtime Integration
  # ============================================================================

  @doc """
  Persists PVM.Runtime state to SessionContext.

  Converts PVM.Runtime struct to IR context map and saves via IRBridge.

  ## Parameters

  - `runtime` - PVM.Runtime struct with execution state
  - `session_id` - SessionContext UUID

  ## Examples

      iex> {:ok, runtime} = PVM.ExecutorEnhanced.execute(program)
      iex> {:ok, ^session_id} = SessionContextAdapter.persist_state(runtime, session_id)

  ## Returns

  - `{:ok, session_id}` on success
  - `{:error, reason}` on failure
  """
  @spec persist_state(Runtime.t(), session_id()) :: {:ok, session_id()} | {:error, term()}
  def persist_state(%Runtime{} = runtime, session_id) when is_binary(session_id) do
    # Load SessionContext
    case load_session_context(session_id) do
      {:ok, ctx} ->
        # Convert Runtime to IR context
        ir_context = runtime_to_ir_context(runtime)

        # Save via IRBridge
        case Prismatic.SessionContext.IRBridge.save_reasoning_state(ctx, ir_context) do
          {:ok, _updated_ctx} ->
            Logger.debug(
              "Persisted PVM runtime state to SessionContext #{session_id} (ip: #{runtime.instruction_pointer}, registers: #{map_size(runtime.registers)})"
            )

            {:ok, session_id}

          {:error, reason} ->
            Logger.error("Failed to persist PVM runtime: #{inspect(reason)}")
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Restores PVM.Runtime state from SessionContext.

  Loads IR context from SessionContext and reconstructs PVM.Runtime struct.

  ## Parameters

  - `session_id` - SessionContext UUID

  ## Examples

      iex> {:ok, runtime} = SessionContextAdapter.restore_state(session_id)
      iex> runtime.instruction_pointer
      5

  ## Returns

  - `{:ok, %PVM.Runtime{}}` on success
  - `{:error, :not_found}` if session doesn't exist
  - `{:error, :no_state}` if no runtime state exists
  """
  @spec restore_state(session_id()) :: {:ok, Runtime.t()} | {:error, atom()}
  def restore_state(session_id) when is_binary(session_id) do
    with {:ok, ctx} <- load_session_context(session_id),
         {:ok, ir_context} <-
           Prismatic.SessionContext.IRBridge.restore_reasoning_state(ctx),
         {:ok, runtime} <- ir_context_to_runtime(ir_context) do
      Logger.debug(
        "Restored PVM runtime from SessionContext #{session_id} (ip: #{runtime.instruction_pointer})"
      )

      {:ok, runtime}
    else
      {:error, reason} ->
        Logger.warning(
          "Failed to restore PVM runtime from SessionContext #{session_id}: #{inspect(reason)}"
        )

        {:error, reason}
    end
  end

  @doc """
  Syncs reasoning step progress to SessionContext.

  Records incremental progress updates without full state serialization.

  ## Parameters

  - `session_id` - SessionContext UUID
  - `reasoning_step` - Progress data map

  ## Examples

      iex> step = %{phase: "graph_expansion", depth: 5, node_count: 23}
      iex> :ok = SessionContextAdapter.sync_progress(session_id, step)

  """
  @spec sync_progress(session_id(), map()) :: :ok | {:error, term()}
  def sync_progress(session_id, reasoning_step) when is_binary(session_id) and is_map(reasoning_step) do
    case load_session_context(session_id) do
      {:ok, ctx} ->
        case Prismatic.SessionContext.IRBridge.update_reasoning_progress(ctx, reasoning_step) do
          {:ok, _updated_ctx} -> :ok
          {:error, reason} -> {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # Graph Management
  # ============================================================================

  @doc """
  Creates a graph checkpoint in SessionContext.

  Snapshots the current IR graph for rollback or analysis.

  ## Parameters

  - `graph` - IR graph map (nodes, edges, metadata)
  - `session_id` - SessionContext UUID
  - `label` - Optional descriptive label

  ## Examples

      iex> graph = %{nodes: [...], edges: [...]}
      iex> {:ok, snapshot_id} = SessionContextAdapter.checkpoint_graph(graph, session_id, "phase_1_complete")

  """
  @spec checkpoint_graph(map(), session_id(), String.t() | nil) ::
          {:ok, String.t()} | {:error, term()}
  def checkpoint_graph(graph, session_id, label \\ nil)
      when is_map(graph) and is_binary(session_id) do
    case load_session_context(session_id) do
      {:ok, ctx} ->
        case Prismatic.SessionContext.IRBridge.snapshot_graph(ctx, graph, label) do
          {:ok, updated_ctx} ->
            # Extract latest snapshot ID
            snapshots =
              Prismatic.SessionContext.IRBridge.list_snapshots(updated_ctx)

            snapshot_id = hd(snapshots)["id"]
            {:ok, snapshot_id}

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Rolls back IR state to a specific checkpoint.

  Restores graph and runtime state from a previous snapshot.

  ## Examples

      iex> {:ok, runtime} = SessionContextAdapter.rollback_to_checkpoint(session_id, snapshot_id)

  """
  @spec rollback_to_checkpoint(session_id(), String.t()) ::
          {:ok, Runtime.t()} | {:error, term()}
  def rollback_to_checkpoint(session_id, checkpoint_id)
      when is_binary(session_id) and is_binary(checkpoint_id) do
    with {:ok, ctx} <- load_session_context(session_id),
         {:ok, ir_context} <-
           Prismatic.SessionContext.IRBridge.restore_snapshot(ctx, checkpoint_id),
         {:ok, runtime} <- ir_context_to_runtime(ir_context) do
      Logger.info("Rolled back to checkpoint #{checkpoint_id} for session #{session_id}")
      {:ok, runtime}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  # ============================================================================
  # Performance Monitoring
  # ============================================================================

  @doc """
  Measures round-trip serialization performance.

  Benchmarks the cost of persisting and restoring runtime state.

  ## Examples

      iex> {:ok, metrics} = SessionContextAdapter.measure_serialization()
      iex> metrics.round_trip_ms < 50
      true

  """
  @spec measure_serialization() :: {:ok, map()}
  def measure_serialization do
    # Create sample runtime
    sample_runtime = create_sample_runtime()

    # Convert to IR context
    ir_context = runtime_to_ir_context(sample_runtime)

    # Benchmark round-trip
    Prismatic.SessionContext.IRBridge.benchmark_performance(ir_context)
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  @spec load_session_context(session_id()) ::
          {:ok, Prismatic.SessionContext.t()} | {:error, :not_found}
  defp load_session_context(session_id) do
    Prismatic.SessionContext.get(session_id)
  end

  @spec runtime_to_ir_context(Runtime.t()) :: map()
  defp runtime_to_ir_context(%Runtime{} = runtime) do
    %{
      graph: extract_graph_from_runtime(runtime),
      runtime: %{
        registers: runtime.registers,
        instruction_pointer: runtime.instruction_pointer,
        audit_trail: runtime.audit_trail,
        errors: runtime.errors,
        status: runtime.status
      },
      execution_depth: runtime.instruction_pointer,
      metadata: %{
        started_at: runtime.started_at && DateTime.to_iso8601(runtime.started_at),
        completed_at: runtime.completed_at && DateTime.to_iso8601(runtime.completed_at),
        program_id: runtime.program && runtime.program.source_ir_id
      }
    }
  end

  @spec ir_context_to_runtime(map()) :: {:ok, Runtime.t()} | {:error, :invalid_context}
  defp ir_context_to_runtime(ir_context) when is_map(ir_context) do
    runtime_state = ir_context.runtime || %{}

    # Reconstruct Runtime struct (requires PVM.Program - use stub for now)
    program = create_stub_program(ir_context.metadata)

    runtime = %Runtime{
      program: program,
      registers: runtime_state[:registers] || runtime_state["registers"] || %{},
      instruction_pointer: runtime_state[:instruction_pointer] || runtime_state["instruction_pointer"] || 0,
      audit_trail: runtime_state[:audit_trail] || runtime_state["audit_trail"] || [],
      errors: runtime_state[:errors] || runtime_state["errors"] || [],
      metadata: ir_context.metadata || %{},
      started_at:
        parse_datetime(
          get_in(ir_context, [:metadata, :started_at]) ||
            get_in(ir_context, [:metadata, "started_at"])
        ),
      completed_at:
        parse_datetime(
          get_in(ir_context, [:metadata, :completed_at]) ||
            get_in(ir_context, [:metadata, "completed_at"])
        ),
      status: parse_status(runtime_state[:status] || runtime_state["status"])
    }

    {:ok, runtime}
  rescue
    _error -> {:error, :invalid_context}
  end

  @spec extract_graph_from_runtime(Runtime.t()) :: map()
  defp extract_graph_from_runtime(%Runtime{} = runtime) do
    # Extract graph from program metadata or return empty
    program_metadata = (runtime.program && runtime.program.metadata) || %{}
    program_metadata[:source_graph] || program_metadata["source_graph"] || %{nodes: [], edges: []}
  end

  @spec create_stub_program(map()) :: PVM.Program.t()
  defp create_stub_program(metadata) do
    # Create minimal program stub for runtime reconstruction
    %PVM.Program{
      source_ir_id: metadata[:program_id] || metadata["program_id"] || "unknown",
      instructions: [],
      metadata: metadata
    }
  end

  @spec create_sample_runtime() :: Runtime.t()
  defp create_sample_runtime do
    program = %PVM.Program{
      source_ir_id: "sample_program",
      instructions: [],
      metadata: %{}
    }

    %Runtime{
      program: program,
      registers: %{"r1" => "sample_data", "r2" => %{key: "value"}},
      instruction_pointer: 5,
      audit_trail: [
        %{instruction_id: "i1", timestamp: DateTime.utc_now(), status: :completed}
      ],
      errors: [],
      metadata: %{},
      started_at: DateTime.utc_now(),
      completed_at: nil,
      status: :running
    }
  end

  @spec parse_datetime(String.t() | nil) :: DateTime.t() | nil
  defp parse_datetime(nil), do: nil

  defp parse_datetime(iso8601_string) when is_binary(iso8601_string) do
    case DateTime.from_iso8601(iso8601_string) do
      {:ok, datetime, _offset} -> datetime
      {:error, _reason} -> nil
    end
  end

  defp parse_datetime(_), do: nil

  @spec parse_status(String.t() | atom() | nil) :: Runtime.status()
  defp parse_status(nil), do: :initialized
  defp parse_status(status) when is_atom(status), do: status

  defp parse_status(status) when is_binary(status) do
    case status do
      "initialized" -> :initialized
      "running" -> :running
      "completed" -> :completed
      "failed" -> :failed
      "paused" -> :paused
      _ -> :initialized
    end
  end

  defp parse_status(_), do: :initialized
end
