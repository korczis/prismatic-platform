defmodule PrismaticCore.SessionContext.IRBridge do
  @moduledoc """
  Session Context IR Bridge - delegating to canonical implementation.

  This module delegates to `Prismatic.SessionContext.IRBridge` for all
  IR/PVM integration functionality. It exists in prismatic_core to provide
  a stable API for the IR/PVM pipeline without depending on the full
  prismatic application.

  ## Canonical Implementation

  All functionality is implemented in `Prismatic.SessionContext.IRBridge`.
  This module provides compatible signatures for cross-app usage.

  ## Purpose

  Acts as the integration point between:
  - `Prismatic.SessionContext` (OSINT investigation state)
  - `IR/PVM` execution pipeline (reasoning and analysis)
  - Agent coordination and orchestration

  ## Features

  - Reasoning state persistence and restoration (database-backed)
  - IR execution progress tracking with telemetry
  - Execution trace management with chronological timeline
  - Graph snapshots and checkpoints with rollback capability
  - Audit export and serialization validation

  ## Usage

  For most use cases, use `Prismatic.SessionContext.IRBridge` directly.
  This module is provided for IR/PVM pipeline code that cannot depend
  on the full prismatic application.
  """

  require Logger

  @type session_context :: map()
  @type ir_context :: map()
  @type reasoning_state :: map()
  @type trace_data :: map()
  @type graph_data :: map()
  @type restored_context :: %{
          graph: map(),
          runtime: map(),
          execution_depth: non_neg_integer(),
          metadata: map()
        }

  @doc """
  Restores reasoning state from session context.

  Delegates to `Prismatic.SessionContext.IRBridge.restore_reasoning_state/1`.

  ## Parameters

  - `ctx` - Session context struct or map containing ir_state field

  ## Returns

  - `{:ok, restored_context}` with graph, runtime, execution_depth, metadata
  - `{:error, :no_state}` if no current_state exists
  - `{:error, :invalid_state}` if current_state is malformed

  ## Examples

      iex> {:ok, restored} = PrismaticCore.SessionContext.IRBridge.restore_reasoning_state(ctx)
      iex> restored.graph
      %{"nodes" => [...], "edges" => [...]}
  """
  @spec restore_reasoning_state(session_context()) ::
          {:ok, restored_context()} | {:error, term()}
  def restore_reasoning_state(ctx) when is_map(ctx) do
    Prismatic.SessionContext.IRBridge.restore_reasoning_state(ctx)
  end

  @doc """
  Updates reasoning progress in session context.

  Delegates to `Prismatic.SessionContext.IRBridge.update_reasoning_progress/2`.

  ## Parameters

  - `ctx` - Session context struct or map
  - `reasoning_step` - Progress data map with phase, depth, node_count, etc.

  ## Returns

  - `{:ok, updated_ctx}` with progress updated
  - `{:error, reason}` on failure

  ## Examples

      iex> progress = %{"execution_depth" => 3, "current_phase" => "graph_expansion"}
      iex> {:ok, ctx} = PrismaticCore.SessionContext.IRBridge.update_reasoning_progress(ctx, progress)
  """
  @spec update_reasoning_progress(session_context(), map()) ::
          {:ok, session_context()} | {:error, term()}
  def update_reasoning_progress(ctx, reasoning_step)
      when is_map(ctx) and is_map(reasoning_step) do
    Prismatic.SessionContext.IRBridge.update_reasoning_progress(ctx, reasoning_step)
  end

  @doc """
  Saves reasoning state to session context.

  Delegates to `Prismatic.SessionContext.IRBridge.save_reasoning_state/2`.

  ## Parameters

  - `ctx` - Session context struct or map
  - `ir_context` - IR context map with reasoning state

  ## Returns

  - `{:ok, updated_ctx}` with ir_state populated and persisted
  - `{:error, reason}` on failure

  ## Examples

      iex> ir_context = %{graph: %{"nodes" => []}, runtime: %{}, execution_depth: 0, metadata: %{}}
      iex> {:ok, ctx} = PrismaticCore.SessionContext.IRBridge.save_reasoning_state(ctx, ir_context)
  """
  @spec save_reasoning_state(session_context(), ir_context()) ::
          {:ok, session_context()} | {:error, term()}
  def save_reasoning_state(ctx, ir_context) when is_map(ctx) and is_map(ir_context) do
    Prismatic.SessionContext.IRBridge.save_reasoning_state(ctx, ir_context)
  end

  @doc """
  Adds execution trace to session context.

  Delegates to `Prismatic.SessionContext.IRBridge.add_execution_trace/2`.

  ## Parameters

  - `ctx` - Session context struct or map
  - `trace_data` - Trace entry map with instruction_id, duration_ms, status, etc.

  ## Returns

  - `{:ok, updated_ctx}` with trace appended
  - `{:error, reason}` on failure

  ## Examples

      iex> trace = %{"instruction_id" => "fetch_osint", "duration_ms" => 120, "status" => "completed"}
      iex> {:ok, ctx} = PrismaticCore.SessionContext.IRBridge.add_execution_trace(ctx, trace)
  """
  @spec add_execution_trace(session_context(), trace_data()) ::
          {:ok, session_context()} | {:error, term()}
  def add_execution_trace(ctx, trace_data) when is_map(ctx) and is_map(trace_data) do
    Prismatic.SessionContext.IRBridge.add_execution_trace(ctx, trace_data)
  end

  @doc """
  Creates graph snapshot for checkpoint and rollback.

  Delegates to `Prismatic.SessionContext.IRBridge.snapshot_graph/3`.

  ## Parameters

  - `ctx` - Session context struct or map
  - `graph_data` - Graph map with nodes, edges, metadata
  - `label` - Descriptive label for snapshot (optional)

  ## Returns

  - `{:ok, updated_ctx}` with snapshot added
  - `{:error, reason}` on failure

  ## Examples

      iex> graph = %{"nodes" => [%{"id" => "n1"}], "edges" => []}
      iex> {:ok, ctx} = PrismaticCore.SessionContext.IRBridge.snapshot_graph(ctx, graph, "checkpoint_1")
  """
  @spec snapshot_graph(session_context(), graph_data(), String.t() | nil) ::
          {:ok, session_context()} | {:error, term()}
  def snapshot_graph(ctx, graph_data, label \\ nil)
      when is_map(ctx) and is_map(graph_data) do
    Prismatic.SessionContext.IRBridge.snapshot_graph(ctx, graph_data, label)
  end

  @doc """
  Lists all graph snapshots.

  Delegates to `Prismatic.SessionContext.IRBridge.list_snapshots/1`.

  ## Parameters

  - `ctx` - Session context struct or map

  ## Returns

  - List of snapshot maps with id, graph, label, timestamp, metadata
  """
  @spec list_snapshots(session_context()) :: [map()]
  def list_snapshots(ctx) when is_map(ctx) do
    Prismatic.SessionContext.IRBridge.list_snapshots(ctx)
  end

  @doc """
  Restores IR context from a specific snapshot.

  Delegates to `Prismatic.SessionContext.IRBridge.restore_snapshot/2`.

  ## Parameters

  - `ctx` - Session context struct or map
  - `snapshot_id` - Unique snapshot identifier

  ## Returns

  - `{:ok, restored_context}` with graph and metadata from snapshot
  - `{:error, :snapshot_not_found}` if snapshot doesn't exist
  """
  @spec restore_snapshot(session_context(), String.t()) ::
          {:ok, restored_context()} | {:error, :snapshot_not_found}
  def restore_snapshot(ctx, snapshot_id) when is_map(ctx) and is_binary(snapshot_id) do
    Prismatic.SessionContext.IRBridge.restore_snapshot(ctx, snapshot_id)
  end

  @doc """
  Gets execution timeline in chronological order (oldest first).

  Delegates to `Prismatic.SessionContext.IRBridge.get_execution_timeline/1`.

  ## Parameters

  - `ctx` - Session context struct or map

  ## Returns

  - List of trace maps in chronological order
  """
  @spec get_execution_timeline(session_context()) :: [map()]
  def get_execution_timeline(ctx) when is_map(ctx) do
    Prismatic.SessionContext.IRBridge.get_execution_timeline(ctx)
  end

  @doc """
  Exports complete reasoning audit trail.

  Delegates to `Prismatic.SessionContext.IRBridge.export_reasoning_audit/1`.

  ## Parameters

  - `ctx` - Session context struct or map

  ## Returns

  - Audit export map with session data, snapshots, traces, and metadata
  """
  @spec export_reasoning_audit(session_context()) :: map()
  def export_reasoning_audit(ctx) when is_map(ctx) do
    Prismatic.SessionContext.IRBridge.export_reasoning_audit(ctx)
  end

  @doc """
  Validates round-trip serialization integrity.

  Delegates to `Prismatic.SessionContext.IRBridge.validate_serialization/1`.

  ## Parameters

  - `ir_context` - IR context map to validate

  ## Returns

  - `{:ok, :identical}` if round-trip produces identical data
  - `{:error, :mismatch}` if data differs after round-trip
  """
  @spec validate_serialization(ir_context()) :: {:ok, :identical} | {:error, :mismatch}
  def validate_serialization(ir_context) when is_map(ir_context) do
    Prismatic.SessionContext.IRBridge.validate_serialization(ir_context)
  end

  @doc """
  Benchmarks serialization performance.

  Delegates to `Prismatic.SessionContext.IRBridge.benchmark_performance/1`.

  ## Parameters

  - `ir_context` - IR context map to benchmark

  ## Returns

  - `{:ok, metrics}` with timing and size metrics
  """
  @spec benchmark_performance(ir_context()) :: {:ok, map()}
  def benchmark_performance(ir_context) when is_map(ir_context) do
    Prismatic.SessionContext.IRBridge.benchmark_performance(ir_context)
  end
end
