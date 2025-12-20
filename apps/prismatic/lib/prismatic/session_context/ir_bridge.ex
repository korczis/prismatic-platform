defmodule Prismatic.SessionContext.IRBridge do
  @moduledoc """
  Session Context IR Bridge - production integration layer between SessionContext and IR/PVM.

  This module provides complete bridging functions for:
  - Reasoning state persistence and restoration (database-backed)
  - IR execution progress tracking with telemetry
  - Execution trace management with chronological timeline
  - Graph snapshots and checkpoints with rollback capability
  - Audit export and serialization validation

  ## Purpose

  Acts as the canonical integration point between:
  - `Prismatic.SessionContext` (OSINT investigation state)
  - `IR/PVM` execution pipeline (reasoning and analysis)
  - Agent coordination and orchestration

  ## Architecture

  ```
  IR/PVM Pipeline
       ↓
  IRBridge (this module)
       ↓
  SessionContext.ir_state (JSONB)
       ↓
  PostgreSQL persistence
  ```

  ## State Structure

  The `ir_state` field in SessionContext uses the following structure:

  ```elixir
  %{
    "status" => "initialized" | "running" | "completed" | "failed",
    "reasoning_phase" => "startup" | "ir_construction" | "pvm_execution" | ...,
    "current_state" => %{
      "graph" => %{"nodes" => [...], "edges" => [...]},
      "runtime" => %{"registers" => %{}, "instruction_pointer" => 0},
      "execution_depth" => 0,
      "metadata" => %{...},
      "progress" => %{...},
      "progress_updated_at" => "2025-..."
    },
    "last_updated_at" => "2025-...",
    "execution_traces" => [...],
    "graph_snapshots" => [...]
  }
  ```

  ## Telemetry Events

  - `[:prismatic, :ir_bridge, :save_state]` - State save operations
  - `[:prismatic, :ir_bridge, :restore_state]` - State restore operations
  - `[:prismatic, :ir_bridge, :snapshot]` - Graph snapshot creation
  - `[:prismatic, :ir_bridge, :trace]` - Execution trace events

  ## Usage Examples

      # Save IR state
      {:ok, ctx} = IRBridge.save_reasoning_state(ctx, ir_context)

      # Restore IR state
      {:ok, restored} = IRBridge.restore_reasoning_state(ctx)

      # Create checkpoint
      {:ok, ctx} = IRBridge.snapshot_graph(ctx, graph, "phase_1_complete")

      # Export audit trail
      audit = IRBridge.export_reasoning_audit(ctx)
  """

  require Logger

  alias Prismatic.SessionContext

  @type session_context :: SessionContext.t() | map()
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
  @type audit_export :: %{
          session_id: binary(),
          investigation_type: atom(),
          identifier: String.t(),
          snapshot_count: non_neg_integer(),
          trace_count: non_neg_integer(),
          snapshots: [map()],
          execution_timeline: [map()],
          current_state: map() | nil,
          metadata: map()
        }

  # ============================================================================
  # Core State Management
  # ============================================================================

  @doc """
  Saves reasoning state to session context with database persistence.

  Persists IR/PVM reasoning state to the SessionContext's ir_state JSONB field.
  Merges with existing state to preserve history, snapshots, and traces.

  ## Parameters

  - `ctx` - SessionContext struct or map
  - `ir_context` - IR context map with:
    - `:graph` - IR graph with nodes and edges
    - `:runtime` - PVM runtime state (registers, instruction_pointer)
    - `:execution_depth` - Current execution depth
    - `:metadata` - Additional metadata

  ## Returns

  - `{:ok, updated_ctx}` with ir_state populated and persisted
  - `{:error, reason}` on failure

  ## Telemetry

  Emits `[:prismatic, :ir_bridge, :save_state]` with:
  - `measurements`: `%{duration_ms: integer, keys_saved: integer}`
  - `metadata`: `%{session_id: binary, execution_depth: integer}`

  ## Examples

      iex> ir_context = %{
      ...>   graph: %{"nodes" => [%{"id" => "n1"}], "edges" => []},
      ...>   runtime: %{"registers" => %{"r1" => "data"}, "instruction_pointer" => 5},
      ...>   execution_depth: 3,
      ...>   metadata: %{"phase" => "execution"}
      ...> }
      iex> {:ok, updated_ctx} = IRBridge.save_reasoning_state(ctx, ir_context)
      iex> updated_ctx.ir_state["current_state"]["graph"]
      %{"nodes" => [%{"id" => "n1"}], "edges" => []}
  """
  @spec save_reasoning_state(session_context(), ir_context()) ::
          {:ok, session_context()} | {:error, term()}
  def save_reasoning_state(ctx, ir_context) when is_map(ctx) and is_map(ir_context) do
    start_time = System.monotonic_time(:millisecond)

    # Build the current_state structure
    current_state = %{
      "graph" => Map.get(ir_context, :graph) || Map.get(ir_context, "graph", %{}),
      "runtime" => Map.get(ir_context, :runtime) || Map.get(ir_context, "runtime", %{}),
      "execution_depth" =>
        Map.get(ir_context, :execution_depth) || Map.get(ir_context, "execution_depth", 0),
      "metadata" => Map.get(ir_context, :metadata) || Map.get(ir_context, "metadata", %{})
    }

    # Get existing ir_state to preserve history, traces, snapshots
    existing_ir_state = get_ir_state_map(ctx)

    # Merge new state with existing, preserving critical fields
    updated_ir_state =
      existing_ir_state
      |> Map.put("current_state", current_state)
      |> Map.put(
        "last_updated_at",
        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      )
      |> Map.put_new("status", "running")
      |> Map.put_new("reasoning_phase", "active")
      |> Map.put_new("execution_traces", [])
      |> Map.put_new("graph_snapshots", [])

    # Persist via SessionContext.update if it's a struct, otherwise just update map
    result = update_session_ir_state(ctx, updated_ir_state)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    emit_telemetry(:save_state, %{duration_ms: duration_ms, keys_saved: map_size(ir_context)}, %{
      session_id: get_session_id(ctx),
      execution_depth: current_state["execution_depth"]
    })

    Logger.debug(
      "[IRBridge] Saved reasoning state (#{map_size(ir_context)} keys, #{duration_ms}ms)"
    )

    result
  end

  @doc """
  Restores reasoning state from session context.

  Extracts IR/PVM reasoning state from SessionContext's ir_state field,
  enabling resumption of interrupted reasoning pipelines.

  ## Parameters

  - `ctx` - SessionContext struct or map containing ir_state

  ## Returns

  - `{:ok, restored_context}` with graph, runtime, execution_depth, metadata
  - `{:error, :no_state}` if no current_state exists
  - `{:error, :invalid_state}` if current_state is malformed

  ## Telemetry

  Emits `[:prismatic, :ir_bridge, :restore_state]` with:
  - `measurements`: `%{duration_ms: integer}`
  - `metadata`: `%{session_id: binary, has_state: boolean}`

  ## Examples

      iex> {:ok, restored} = IRBridge.restore_reasoning_state(ctx_with_state)
      iex> restored.graph
      %{"nodes" => [%{"id" => "n1"}], "edges" => []}
      iex> restored.execution_depth
      5
  """
  @spec restore_reasoning_state(session_context()) ::
          {:ok, restored_context()} | {:error, :no_state | :invalid_state}
  def restore_reasoning_state(ctx) when is_map(ctx) do
    start_time = System.monotonic_time(:millisecond)
    ir_state = get_ir_state_map(ctx)

    result =
      case Map.get(ir_state, "current_state") do
        nil ->
          Logger.debug("[IRBridge] No current_state found in ir_state")
          {:error, :no_state}

        current_state when is_map(current_state) ->
          # Validate required fields
          graph = Map.get(current_state, "graph")
          runtime = Map.get(current_state, "runtime")

          if is_map(graph) or is_nil(graph) do
            restored = %{
              graph: graph || %{},
              runtime: runtime || %{},
              execution_depth: Map.get(current_state, "execution_depth", 0),
              metadata: Map.get(current_state, "metadata", %{})
            }

            Logger.debug("[IRBridge] Restored reasoning state")
            {:ok, restored}
          else
            {:error, :invalid_state}
          end

        _ ->
          {:error, :invalid_state}
      end

    duration_ms = System.monotonic_time(:millisecond) - start_time
    has_state = match?({:ok, _}, result)

    emit_telemetry(:restore_state, %{duration_ms: duration_ms}, %{
      session_id: get_session_id(ctx),
      has_state: has_state
    })

    result
  end

  @doc """
  Updates reasoning progress without replacing entire IR state.

  Records incremental progress updates for long-running reasoning operations.
  Progress is stored in `ir_state["current_state"]["progress"]`.

  ## Parameters

  - `ctx` - SessionContext struct or map
  - `reasoning_step` - Progress data map (e.g., phase, percentage, node_count)

  ## Returns

  - `{:ok, updated_ctx}` with progress updated
  - `{:error, reason}` on failure

  ## Examples

      iex> progress = %{"execution_depth" => 3, "current_phase" => "graph_expansion"}
      iex> {:ok, ctx} = IRBridge.update_reasoning_progress(ctx, progress)
      iex> get_in(ctx.ir_state, ["current_state", "progress"])
      %{"execution_depth" => 3, "current_phase" => "graph_expansion"}
  """
  @spec update_reasoning_progress(session_context(), map()) ::
          {:ok, session_context()} | {:error, term()}
  def update_reasoning_progress(ctx, reasoning_step)
      when is_map(ctx) and is_map(reasoning_step) do
    ir_state = get_ir_state_map(ctx)
    current_state = Map.get(ir_state, "current_state", %{})

    updated_current_state =
      current_state
      |> Map.put("progress", reasoning_step)
      |> Map.put(
        "progress_updated_at",
        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      )

    updated_ir_state = Map.put(ir_state, "current_state", updated_current_state)

    Logger.debug("[IRBridge] Updated reasoning progress: #{inspect(reasoning_step)}")
    update_session_ir_state(ctx, updated_ir_state)
  end

  # ============================================================================
  # Graph Snapshots
  # ============================================================================

  @doc """
  Creates a graph snapshot for checkpoint and rollback.

  Captures current state of reasoning graph with metadata for later restoration.
  Snapshots are stored in reverse chronological order (newest first).

  ## Parameters

  - `ctx` - SessionContext struct or map
  - `graph_data` - Graph map with nodes, edges, metadata
  - `label` - Descriptive label for snapshot (optional)

  ## Returns

  - `{:ok, updated_ctx}` with snapshot added
  - `{:error, reason}` on failure

  ## Telemetry

  Emits `[:prismatic, :ir_bridge, :snapshot]` with:
  - `measurements`: `%{node_count: integer, edge_count: integer}`
  - `metadata`: `%{session_id: binary, label: string}`

  ## Examples

      iex> graph = %{"nodes" => [%{"id" => "n1"}, %{"id" => "n2"}], "edges" => [...]}
      iex> {:ok, ctx} = IRBridge.snapshot_graph(ctx, graph, "phase_1_complete")
      iex> snapshots = IRBridge.list_snapshots(ctx)
      iex> hd(snapshots)["label"]
      "phase_1_complete"
  """
  @spec snapshot_graph(session_context(), graph_data(), String.t() | nil) ::
          {:ok, session_context()} | {:error, term()}
  def snapshot_graph(ctx, graph_data, label \\ nil)
      when is_map(ctx) and is_map(graph_data) do
    snapshot_id =
      "snapshot_#{:erlang.system_time(:millisecond)}_#{:erlang.unique_integer([:positive])}"

    nodes = Map.get(graph_data, "nodes", [])
    edges = Map.get(graph_data, "edges", [])

    snapshot_entry = %{
      "id" => snapshot_id,
      "graph" => graph_data,
      "label" => label,
      "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      "metadata" => %{
        "node_count" => length(nodes),
        "edge_count" => length(edges)
      }
    }

    ir_state = get_ir_state_map(ctx)
    existing_snapshots = Map.get(ir_state, "graph_snapshots", [])

    # Prepend new snapshot (newest first)
    updated_snapshots = [snapshot_entry | existing_snapshots]
    updated_ir_state = Map.put(ir_state, "graph_snapshots", updated_snapshots)

    emit_telemetry(:snapshot, %{node_count: length(nodes), edge_count: length(edges)}, %{
      session_id: get_session_id(ctx),
      label: label || "unlabeled",
      snapshot_id: snapshot_id
    })

    Logger.debug(
      "[IRBridge] Created snapshot #{snapshot_id} (#{length(nodes)} nodes, #{length(edges)} edges)"
    )

    update_session_ir_state(ctx, updated_ir_state)
  end

  @doc """
  Lists all graph snapshots in chronological order (newest first).

  ## Parameters

  - `ctx` - SessionContext struct or map

  ## Returns

  - List of snapshot maps with id, graph, label, timestamp, metadata

  ## Examples

      iex> snapshots = IRBridge.list_snapshots(ctx)
      iex> length(snapshots)
      3
      iex> hd(snapshots)["label"]
      "phase_3"  # Newest
  """
  @spec list_snapshots(session_context()) :: [map()]
  def list_snapshots(ctx) when is_map(ctx) do
    ir_state = get_ir_state_map(ctx)
    Map.get(ir_state, "graph_snapshots", [])
  end

  @doc """
  Restores IR context from a specific snapshot.

  ## Parameters

  - `ctx` - SessionContext struct or map
  - `snapshot_id` - Unique snapshot identifier

  ## Returns

  - `{:ok, restored_context}` with graph and metadata from snapshot
  - `{:error, :snapshot_not_found}` if snapshot doesn't exist

  ## Examples

      iex> {:ok, restored} = IRBridge.restore_snapshot(ctx, "snapshot_123456")
      iex> restored.graph
      %{"nodes" => [...], "edges" => [...]}
      iex> restored.metadata.restored_from_snapshot
      "snapshot_123456"
  """
  @spec restore_snapshot(session_context(), String.t()) ::
          {:ok, restored_context()} | {:error, :snapshot_not_found}
  def restore_snapshot(ctx, snapshot_id) when is_map(ctx) and is_binary(snapshot_id) do
    snapshots = list_snapshots(ctx)

    case Enum.find(snapshots, fn s -> s["id"] == snapshot_id end) do
      nil ->
        {:error, :snapshot_not_found}

      snapshot ->
        restored = %{
          graph: snapshot["graph"],
          runtime: %{},
          execution_depth: 0,
          metadata: %{
            restored_from_snapshot: snapshot_id,
            snapshot_timestamp: snapshot["timestamp"],
            snapshot_label: snapshot["label"]
          }
        }

        Logger.debug("[IRBridge] Restored from snapshot #{snapshot_id}")
        {:ok, restored}
    end
  end

  # ============================================================================
  # Execution Traces
  # ============================================================================

  @doc """
  Adds execution trace event to session context.

  Traces are stored in reverse chronological order (newest first) in ir_state.
  Each trace is enriched with timestamp and unique trace_id.

  ## Parameters

  - `ctx` - SessionContext struct or map
  - `trace_data` - Trace entry map (instruction_id, duration_ms, status, etc.)

  ## Returns

  - `{:ok, updated_ctx}` with trace appended
  - `{:error, reason}` on failure

  ## Telemetry

  Emits `[:prismatic, :ir_bridge, :trace]` with trace metadata

  ## Examples

      iex> trace = %{"instruction_id" => "fetch_osint", "duration_ms" => 120, "status" => "completed"}
      iex> {:ok, ctx} = IRBridge.add_execution_trace(ctx, trace)
  """
  @spec add_execution_trace(session_context(), trace_data()) ::
          {:ok, session_context()} | {:error, term()}
  def add_execution_trace(ctx, trace_data) when is_map(ctx) and is_map(trace_data) do
    trace_id = "trace_#{:erlang.system_time(:microsecond)}_#{:erlang.unique_integer([:positive])}"

    enriched_trace =
      trace_data
      |> Map.put("trace_id", trace_id)
      |> Map.put_new(
        "timestamp",
        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      )

    ir_state = get_ir_state_map(ctx)
    existing_traces = Map.get(ir_state, "execution_traces", [])

    # Prepend new trace (newest first)
    updated_traces = [enriched_trace | existing_traces]
    updated_ir_state = Map.put(ir_state, "execution_traces", updated_traces)

    emit_telemetry(:trace, %{trace_count: length(updated_traces)}, %{
      session_id: get_session_id(ctx),
      instruction_id: Map.get(trace_data, "instruction_id", "unknown"),
      status: Map.get(trace_data, "status", "unknown")
    })

    Logger.debug("[IRBridge] Added trace #{trace_id} (total: #{length(updated_traces)})")
    update_session_ir_state(ctx, updated_ir_state)
  end

  @doc """
  Gets execution timeline in chronological order (oldest first).

  ## Parameters

  - `ctx` - SessionContext struct or map

  ## Returns

  - List of trace maps in chronological order

  ## Examples

      iex> timeline = IRBridge.get_execution_timeline(ctx)
      iex> hd(timeline)["instruction_id"]
      "i1"  # Oldest trace
  """
  @spec get_execution_timeline(session_context()) :: [map()]
  def get_execution_timeline(ctx) when is_map(ctx) do
    ir_state = get_ir_state_map(ctx)
    traces = Map.get(ir_state, "execution_traces", [])

    # Reverse to get chronological order (oldest first)
    Enum.reverse(traces)
  end

  # ============================================================================
  # Audit and Export
  # ============================================================================

  @doc """
  Exports complete reasoning audit trail.

  Returns comprehensive audit data including all snapshots, traces,
  current state, and session metadata.

  ## Parameters

  - `ctx` - SessionContext struct or map

  ## Returns

  - Audit export map with:
    - `:session_id` - Session UUID
    - `:investigation_type` - Type of investigation
    - `:identifier` - Target identifier
    - `:snapshot_count` - Number of snapshots
    - `:trace_count` - Number of traces
    - `:snapshots` - All graph snapshots
    - `:execution_timeline` - Chronological trace timeline
    - `:current_state` - Current IR/PVM state
    - `:metadata` - Session metadata and export timestamp

  ## Examples

      iex> audit = IRBridge.export_reasoning_audit(ctx)
      iex> audit.snapshot_count
      2
      iex> audit.trace_count
      5
  """
  @spec export_reasoning_audit(session_context()) :: audit_export()
  def export_reasoning_audit(ctx) when is_map(ctx) do
    ir_state = get_ir_state_map(ctx)
    snapshots = list_snapshots(ctx)
    timeline = get_execution_timeline(ctx)

    %{
      session_id: get_session_id(ctx),
      investigation_type: get_investigation_type(ctx),
      identifier: get_identifier(ctx),
      snapshot_count: length(snapshots),
      trace_count: length(timeline),
      snapshots: snapshots,
      execution_timeline: timeline,
      current_state: Map.get(ir_state, "current_state"),
      metadata: %{
        status: get_status(ctx),
        ir_status: Map.get(ir_state, "status"),
        reasoning_phase: Map.get(ir_state, "reasoning_phase"),
        last_updated_at: Map.get(ir_state, "last_updated_at"),
        exported_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }
    }
  end

  # ============================================================================
  # Serialization Validation
  # ============================================================================

  @doc """
  Validates round-trip serialization integrity.

  Serializes and deserializes IR context to ensure data integrity.

  ## Parameters

  - `ir_context` - IR context map to validate

  ## Returns

  - `{:ok, :identical}` if round-trip produces identical data
  - `{:error, :mismatch}` if data differs after round-trip

  ## Examples

      iex> ir_context = %{graph: %{"nodes" => []}, runtime: %{}, execution_depth: 0, metadata: %{}}
      iex> IRBridge.validate_serialization(ir_context)
      {:ok, :identical}
  """
  @spec validate_serialization(ir_context()) :: {:ok, :identical} | {:error, :mismatch}
  def validate_serialization(ir_context) when is_map(ir_context) do
    # Serialize to JSON
    {:ok, json} = Jason.encode(ir_context)

    # Deserialize back
    {:ok, decoded} = Jason.decode(json)

    # Convert original to string keys for comparison
    original_normalized = normalize_keys(ir_context)

    if original_normalized == decoded do
      {:ok, :identical}
    else
      {:error, :mismatch}
    end
  end

  @doc """
  Benchmarks serialization performance.

  Measures serialize, deserialize, and round-trip times for IR context.

  ## Parameters

  - `ir_context` - IR context map to benchmark

  ## Returns

  - `{:ok, metrics}` with timing and size metrics

  ## Examples

      iex> {:ok, metrics} = IRBridge.benchmark_performance(ir_context)
      iex> metrics.round_trip_ms < 50
      true
  """
  @spec benchmark_performance(ir_context()) :: {:ok, map()}
  def benchmark_performance(ir_context) when is_map(ir_context) do
    # Serialize
    serialize_start = System.monotonic_time(:microsecond)
    {:ok, json} = Jason.encode(ir_context)
    serialize_us = System.monotonic_time(:microsecond) - serialize_start

    # Deserialize
    deserialize_start = System.monotonic_time(:microsecond)
    {:ok, _decoded} = Jason.decode(json)
    deserialize_us = System.monotonic_time(:microsecond) - deserialize_start

    metrics = %{
      serialize_ms: serialize_us / 1000,
      deserialize_ms: deserialize_us / 1000,
      round_trip_ms: (serialize_us + deserialize_us) / 1000,
      serialized_size_bytes: byte_size(json)
    }

    {:ok, metrics}
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  @spec get_ir_state_map(session_context()) :: map()
  defp get_ir_state_map(%SessionContext{ir_state: ir_state}) when is_map(ir_state), do: ir_state
  defp get_ir_state_map(%SessionContext{}), do: %{}
  defp get_ir_state_map(%{ir_state: ir_state}) when is_map(ir_state), do: ir_state
  defp get_ir_state_map(_), do: %{}

  @spec get_session_id(session_context()) :: binary()
  defp get_session_id(%SessionContext{id: id}) when is_binary(id), do: id
  defp get_session_id(%{id: id}) when is_binary(id), do: id
  defp get_session_id(_), do: "unknown"

  @spec get_investigation_type(session_context()) :: atom()
  defp get_investigation_type(%SessionContext{investigation_type: type}), do: type
  defp get_investigation_type(%{investigation_type: type}), do: type
  defp get_investigation_type(_), do: :unknown

  @spec get_identifier(session_context()) :: String.t()
  defp get_identifier(%SessionContext{identifier: id}), do: id || ""
  defp get_identifier(%{identifier: id}), do: id || ""
  defp get_identifier(_), do: ""

  @spec get_status(session_context()) :: atom()
  defp get_status(%SessionContext{status: status}), do: status
  defp get_status(%{status: status}), do: status
  defp get_status(_), do: :unknown

  @spec update_session_ir_state(session_context(), map()) ::
          {:ok, session_context()} | {:error, term()}
  defp update_session_ir_state(%SessionContext{} = ctx, updated_ir_state) do
    SessionContext.update(ctx, %{ir_state: updated_ir_state})
  end

  defp update_session_ir_state(ctx, updated_ir_state) when is_map(ctx) do
    # For plain maps (legacy/testing), just update in-place
    {:ok, Map.put(ctx, :ir_state, updated_ir_state)}
  end

  @spec normalize_keys(map()) :: map()
  defp normalize_keys(map) when is_map(map) do
    map
    |> Enum.map(fn {k, v} ->
      key = if is_atom(k), do: Atom.to_string(k), else: k
      value = normalize_keys(v)
      {key, value}
    end)
    |> Enum.into(%{})
  end

  defp normalize_keys(list) when is_list(list) do
    Enum.map(list, &normalize_keys/1)
  end

  defp normalize_keys(value), do: value

  @spec emit_telemetry(atom(), map(), map()) :: :ok
  defp emit_telemetry(event_type, measurements, metadata) do
    event = [:prismatic, :ir_bridge, event_type]

    enriched_metadata =
      Map.merge(metadata, %{
        timestamp: System.system_time(:nanosecond),
        node: Node.self()
      })

    :telemetry.execute(event, measurements, enriched_metadata)
  end
end
