defmodule Prismatic.SessionContext.IRBridge do
  @moduledoc """
  Bridge between SessionContext and IR/PVM reasoning state.

  This module enables the mycelial integration between OSINT session context
  and IR/PVM reasoning processes, ensuring:

  - Reasoning state persistence across investigation phases
  - Graph snapshot preservation for analysis continuity
  - Execution trace lineage for auditability
  - Round-trip serialization with minimal latency

  ## IR State Structure

  The ir_state field in SessionContext stores:
  - graph_snapshots: List of IR graph states at key decision points
  - execution_traces: Timeline of reasoning steps and conclusions
  - current_state: Active reasoning context for continued processing
  - metadata: Performance metrics, timestamps, confidence scores

  ## Performance Targets

  - Serialize IR state: <20ms (graph + traces)
  - Deserialize IR state: <10ms (restore context)
  - Round-trip consistency: 100% (no data loss)
  - Memory efficiency: <1MB per investigation

  ## Usage

      # Save reasoning state to session context
      {:ok, ctx} = IRBridge.save_reasoning_state(session_ctx, ir_context)

      # Restore reasoning state from session context
      {:ok, ir_context} = IRBridge.restore_reasoning_state(session_ctx)

      # Snapshot current reasoning for analysis
      {:ok, ctx} = IRBridge.snapshot_graph(session_ctx, ir_graph, "discovery_complete")
  """

  alias Prismatic.SessionContext
  require Logger

  @type ir_context :: %{
          graph: map(),
          runtime: map(),
          execution_depth: non_neg_integer(),
          metadata: map()
        }

  @type graph_snapshot :: %{
          id: String.t(),
          timestamp: DateTime.t(),
          label: String.t() | nil,
          graph: map(),
          metadata: map()
        }

  # ============================================================================
  # Main Bridge Operations
  # ============================================================================

  @doc """
  Saves IR reasoning state to SessionContext.

  Serializes the IR context (graph, runtime, metadata) into the session_context.ir_state
  JSONB field for persistent storage.

  ## Parameters

  - `session_context` - SessionContext struct
  - `ir_context` - IR context map with graph, runtime, execution_depth, metadata

  ## Examples

      iex> ir_ctx = %{
      ...>   graph: %{nodes: [...], edges: [...]},
      ...>   runtime: %{registers: %{}, instruction_pointer: 5},
      ...>   execution_depth: 3,
      ...>   metadata: %{started_at: DateTime.utc_now()}
      ...> }
      iex> {:ok, ctx} = IRBridge.save_reasoning_state(session_ctx, ir_ctx)

  ## Returns

  - `{:ok, %SessionContext{}}` on success
  - `{:error, changeset}` on validation failure
  """
  @spec save_reasoning_state(SessionContext.t(), ir_context()) ::
          {:ok, SessionContext.t()} | {:error, Ecto.Changeset.t()}
  def save_reasoning_state(%SessionContext{} = ctx, ir_context) when is_map(ir_context) do
    serialized_state = serialize_ir_context(ir_context)

    # Merge into existing ir_state
    current_ir_state = ctx.ir_state || %{}

    updated_ir_state =
      Map.merge(current_ir_state, %{
        "current_state" => serialized_state,
        "last_updated_at" => DateTime.utc_now() |> DateTime.to_iso8601()
      })

    SessionContext.update(ctx, %{ir_state: updated_ir_state})
  end

  @doc """
  Restores IR reasoning state from SessionContext.

  Deserializes the session_context.ir_state JSONB field back into an IR context map
  suitable for use by IR/PVM executors.

  ## Examples

      iex> {:ok, ir_context} = IRBridge.restore_reasoning_state(session_ctx)
      iex> ir_context.graph
      %{nodes: [...], edges: [...]}

  ## Returns

  - `{:ok, ir_context}` on success
  - `{:error, :no_state}` if no IR state exists
  - `{:error, :invalid_state}` if state is corrupted
  """
  @spec restore_reasoning_state(SessionContext.t()) :: {:ok, ir_context()} | {:error, atom()}
  def restore_reasoning_state(%SessionContext{} = ctx) do
    case get_in(ctx.ir_state, ["current_state"]) do
      nil ->
        {:error, :no_state}

      serialized_state when is_map(serialized_state) ->
        case deserialize_ir_context(serialized_state) do
          {:ok, ir_context} -> {:ok, ir_context}
          {:error, _reason} -> {:error, :invalid_state}
        end

      _ ->
        {:error, :invalid_state}
    end
  end

  @doc """
  Updates IR reasoning progress in session context.

  Records incremental progress updates without replacing entire IR state.

  ## Examples

      iex> progress = %{execution_depth: 5, current_phase: "graph_expansion"}
      iex> {:ok, ctx} = IRBridge.update_reasoning_progress(session_ctx, progress)

  """
  @spec update_reasoning_progress(SessionContext.t(), map()) ::
          {:ok, SessionContext.t()} | {:error, Ecto.Changeset.t()}
  def update_reasoning_progress(%SessionContext{} = ctx, progress_data)
      when is_map(progress_data) do
    current_state = get_in(ctx.ir_state, ["current_state"]) || %{}

    updated_state =
      Map.merge(current_state, %{
        "progress" => progress_data,
        "progress_updated_at" => DateTime.utc_now() |> DateTime.to_iso8601()
      })

    updated_ir_state = put_in(ctx.ir_state, ["current_state"], updated_state)
    SessionContext.update(ctx, %{ir_state: updated_ir_state})
  end

  # ============================================================================
  # Graph Snapshot Management
  # ============================================================================

  @doc """
  Creates a snapshot of the IR graph at current state.

  Snapshots enable rollback to previous reasoning states and analysis of
  reasoning progression over time.

  ## Parameters

  - `session_context` - SessionContext struct
  - `graph` - IR graph map (nodes, edges, metadata)
  - `label` - Optional descriptive label (e.g., "discovery_complete", "phase_2_start")

  ## Examples

      iex> graph = %{nodes: [...], edges: [...]}
      iex> {:ok, ctx} = IRBridge.snapshot_graph(session_ctx, graph, "initial_discovery")

  """
  @spec snapshot_graph(SessionContext.t(), map(), String.t() | nil) ::
          {:ok, SessionContext.t()} | {:error, Ecto.Changeset.t()}
  def snapshot_graph(%SessionContext{} = ctx, graph, label \\ nil)
      when is_map(graph) do
    snapshot = %{
      "id" => generate_snapshot_id(),
      "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
      "label" => label,
      "graph" => graph,
      "metadata" => %{
        "node_count" => length(Map.get(graph, "nodes", [])),
        "edge_count" => length(Map.get(graph, "edges", []))
      }
    }

    existing_snapshots = get_in(ctx.ir_state, ["graph_snapshots"]) || []
    updated_snapshots = [snapshot | existing_snapshots]

    updated_ir_state = put_in(ctx.ir_state || %{}, ["graph_snapshots"], updated_snapshots)
    SessionContext.update(ctx, %{ir_state: updated_ir_state})
  end

  @doc """
  Lists all graph snapshots for a session.

  Returns snapshots in reverse chronological order (newest first).

  ## Examples

      iex> snapshots = IRBridge.list_snapshots(session_ctx)
      iex> length(snapshots)
      3

  """
  @spec list_snapshots(SessionContext.t()) :: [graph_snapshot()]
  def list_snapshots(%SessionContext{} = ctx) do
    get_in(ctx.ir_state, ["graph_snapshots"]) || []
  end

  @doc """
  Restores IR context from a specific snapshot.

  Loads a previous graph state and reconstructs IR context for continued execution.

  ## Examples

      iex> {:ok, ir_context} = IRBridge.restore_snapshot(session_ctx, snapshot_id)

  ## Returns

  - `{:ok, ir_context}` on success
  - `{:error, :snapshot_not_found}` if snapshot ID doesn't exist
  """
  @spec restore_snapshot(SessionContext.t(), String.t()) ::
          {:ok, ir_context()} | {:error, :snapshot_not_found}
  def restore_snapshot(%SessionContext{} = ctx, snapshot_id) do
    snapshots = list_snapshots(ctx)

    case Enum.find(snapshots, fn s -> s["id"] == snapshot_id end) do
      nil ->
        {:error, :snapshot_not_found}

      snapshot ->
        ir_context = %{
          graph: snapshot["graph"],
          runtime: %{},
          execution_depth: 0,
          metadata: %{
            restored_from_snapshot: snapshot_id,
            snapshot_timestamp: snapshot["timestamp"]
          }
        }

        {:ok, ir_context}
    end
  end

  # ============================================================================
  # Execution Trace Management
  # ============================================================================

  @doc """
  Adds an execution trace event to the audit trail.

  Traces enable replay and debugging of reasoning execution.

  ## Examples

      iex> step = %{instruction_id: "fetch_osint", duration_ms: 120, status: "completed"}
      iex> {:ok, ctx} = IRBridge.add_execution_trace(session_ctx, step)

  """
  @spec add_execution_trace(SessionContext.t(), map()) ::
          {:ok, SessionContext.t()} | {:error, Ecto.Changeset.t()}
  def add_execution_trace(%SessionContext{} = ctx, step_data) when is_map(step_data) do
    trace_event =
      Map.merge(step_data, %{
        "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
        "trace_id" => generate_trace_id()
      })

    existing_traces = get_in(ctx.ir_state, ["execution_traces"]) || []
    updated_traces = [trace_event | existing_traces]

    updated_ir_state = put_in(ctx.ir_state || %{}, ["execution_traces"], updated_traces)
    SessionContext.update(ctx, %{ir_state: updated_ir_state})
  end

  @doc """
  Retrieves execution timeline in chronological order.

  ## Examples

      iex> timeline = IRBridge.get_execution_timeline(session_ctx)
      iex> length(timeline)
      15

  """
  @spec get_execution_timeline(SessionContext.t()) :: [map()]
  def get_execution_timeline(%SessionContext{} = ctx) do
    traces = get_in(ctx.ir_state, ["execution_traces"]) || []
    Enum.reverse(traces)
  end

  @doc """
  Exports complete reasoning audit trail for analysis.

  Includes snapshots, traces, and metadata in structured format.

  ## Examples

      iex> audit = IRBridge.export_reasoning_audit(session_ctx)
      iex> audit.snapshot_count
      3

  """
  @spec export_reasoning_audit(SessionContext.t()) :: map()
  def export_reasoning_audit(%SessionContext{} = ctx) do
    snapshots = list_snapshots(ctx)
    traces = get_execution_timeline(ctx)
    current_state = get_in(ctx.ir_state, ["current_state"])

    %{
      session_id: ctx.id,
      investigation_type: ctx.investigation_type,
      identifier: ctx.identifier,
      snapshot_count: length(snapshots),
      trace_count: length(traces),
      snapshots: snapshots,
      execution_timeline: traces,
      current_state: current_state,
      metadata: %{
        exported_at: DateTime.utc_now() |> DateTime.to_iso8601(),
        status: ctx.status,
        progress: ctx.progress_percentage
      }
    }
  end

  # ============================================================================
  # Round-Trip Validation
  # ============================================================================

  @doc """
  Validates round-trip serialization integrity.

  Tests that IR context can be serialized and deserialized without data loss.

  ## Examples

      iex> ir_ctx = %{graph: %{...}, runtime: %{...}, execution_depth: 5, metadata: %{}}
      iex> {:ok, :identical} = IRBridge.validate_serialization(ir_ctx)

  ## Returns

  - `{:ok, :identical}` if round-trip preserves data
  - `{:error, :data_loss}` if data was lost or corrupted
  """
  @spec validate_serialization(ir_context()) :: {:ok, :identical} | {:error, :data_loss}
  def validate_serialization(ir_context) when is_map(ir_context) do
    serialized = serialize_ir_context(ir_context)

    case deserialize_ir_context(serialized) do
      {:ok, deserialized} ->
        if maps_equal?(ir_context, deserialized) do
          {:ok, :identical}
        else
          Logger.warning("Round-trip serialization detected data differences")
          {:error, :data_loss}
        end

      {:error, _reason} ->
        {:error, :data_loss}
    end
  end

  @doc """
  Benchmarks serialization/deserialization performance.

  ## Examples

      iex> ir_ctx = %{graph: large_graph, runtime: runtime, execution_depth: 10, metadata: %{}}
      iex> {:ok, metrics} = IRBridge.benchmark_performance(ir_ctx)
      iex> metrics.serialize_ms < 20
      true

  """
  @spec benchmark_performance(ir_context()) :: {:ok, map()}
  def benchmark_performance(ir_context) when is_map(ir_context) do
    # Benchmark serialization
    {serialize_time_us, serialized} =
      :timer.tc(fn -> serialize_ir_context(ir_context) end)

    # Benchmark deserialization
    {deserialize_time_us, _deserialized} =
      :timer.tc(fn -> deserialize_ir_context(serialized) end)

    metrics = %{
      serialize_ms: serialize_time_us / 1000,
      deserialize_ms: deserialize_time_us / 1000,
      round_trip_ms: (serialize_time_us + deserialize_time_us) / 1000,
      serialized_size_bytes: :erlang.term_to_binary(serialized) |> byte_size()
    }

    {:ok, metrics}
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  @spec serialize_ir_context(ir_context()) :: map()
  defp serialize_ir_context(ir_context) do
    %{
      "graph" => ir_context.graph || %{},
      "runtime" => ir_context.runtime || %{},
      "execution_depth" => ir_context.execution_depth || 0,
      "metadata" => ir_context.metadata || %{}
    }
  end

  @spec deserialize_ir_context(map()) :: {:ok, ir_context()} | {:error, :invalid_format}
  defp deserialize_ir_context(serialized) when is_map(serialized) do
    ir_context = %{
      graph: serialized["graph"] || %{},
      runtime: serialized["runtime"] || %{},
      execution_depth: serialized["execution_depth"] || 0,
      metadata: serialized["metadata"] || %{}
    }

    {:ok, ir_context}
  rescue
    _error -> {:error, :invalid_format}
  end

  defp deserialize_ir_context(_), do: {:error, :invalid_format}

  @spec generate_snapshot_id() :: String.t()
  defp generate_snapshot_id do
    "snapshot_#{:erlang.unique_integer([:positive, :monotonic])}"
  end

  @spec generate_trace_id() :: String.t()
  defp generate_trace_id do
    "trace_#{:erlang.unique_integer([:positive, :monotonic])}"
  end

  @spec maps_equal?(map(), map()) :: boolean()
  defp maps_equal?(map1, map2) do
    # Deep comparison of maps
    map1 == map2
  end
end
