defmodule PrismaticCore.SessionContext.IRBridge do
  @moduledoc """
  Session Context IR Bridge - standalone implementation for IR/PVM integration.

  This module provides a self-contained implementation for IR/PVM integration
  that operates on plain maps. It is designed to work without database
  dependencies, making it suitable for use in the IR/PVM pipeline.

  ## Purpose

  Acts as the integration point between:
  - Session context state (map-based)
  - IR/PVM execution pipeline (reasoning and analysis)
  - Agent coordination and orchestration

  ## Features

  - Reasoning state persistence and restoration (map-based)
  - IR execution progress tracking with telemetry
  - Execution trace management with chronological timeline
  - Graph snapshots and checkpoints with rollback capability
  - Audit export and serialization validation

  ## State Structure

  The ir_state field uses the following structure:

  ```elixir
  %{
    "status" => "initialized" | "running" | "completed" | "failed",
    "reasoning_phase" => "startup" | "ir_construction" | "pvm_execution" | ...,
    "current_state" => %{
      "graph" => %{"nodes" => [...], "edges" => [...]},
      "runtime" => %{"registers" => %{}, "instruction_pointer" => 0},
      "execution_depth" => 0,
      "metadata" => %{...}
    },
    "execution_traces" => [...],
    "graph_snapshots" => [...]
  }
  ```

  ## Note

  This is a standalone implementation for prismatic_core. For full database
  integration, use `Prismatic.SessionContext.IRBridge` in the prismatic app.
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

  # ============================================================================
  # Core State Management
  # ============================================================================

  @doc """
  Saves reasoning state to session context.

  Persists IR/PVM reasoning state to the context's ir_state field.
  Merges with existing state to preserve history, snapshots, and traces.

  ## Parameters

  - `ctx` - Session context map
  - `ir_context` - IR context map with graph, runtime, execution_depth, metadata

  ## Returns

  - `{:ok, updated_ctx}` with ir_state populated
  - `{:error, reason}` on failure

  ## Examples

      iex> ir_context = %{graph: %{"nodes" => []}, runtime: %{}, execution_depth: 0, metadata: %{}}
      iex> {:ok, ctx} = PrismaticCore.SessionContext.IRBridge.save_reasoning_state(%{}, ir_context)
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
      |> Map.put("last_updated_at", DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601())
      |> Map.put_new("status", "running")
      |> Map.put_new("reasoning_phase", "active")
      |> Map.put_new("execution_traces", [])
      |> Map.put_new("graph_snapshots", [])

    duration_ms = System.monotonic_time(:millisecond) - start_time
    emit_telemetry(:save_state, %{duration_ms: duration_ms, keys_saved: map_size(ir_context)}, %{
      session_id: get_session_id(ctx),
      execution_depth: current_state["execution_depth"]
    })

    Logger.debug(
      "[IRBridge] Saved reasoning state (#{map_size(ir_context)} keys, #{duration_ms}ms)"
    )

    {:ok, Map.put(ctx, :ir_state, updated_ir_state)}
  end

  @doc """
  Restores reasoning state from session context.

  Extracts IR/PVM reasoning state from the context's ir_state field.

  ## Parameters

  - `ctx` - Session context map containing ir_state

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

  ## Parameters

  - `ctx` - Session context map
  - `reasoning_step` - Progress data map

  ## Returns

  - `{:ok, updated_ctx}` with progress updated
  - `{:error, reason}` on failure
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
    {:ok, Map.put(ctx, :ir_state, updated_ir_state)}
  end

  # ============================================================================
  # Graph Snapshots
  # ============================================================================

  @doc """
  Creates graph snapshot for checkpoint and rollback.

  ## Parameters

  - `ctx` - Session context map
  - `graph_data` - Graph map with nodes, edges, metadata
  - `label` - Descriptive label for snapshot (optional)

  ## Returns

  - `{:ok, updated_ctx}` with snapshot added
  - `{:error, reason}` on failure
  """
  @spec snapshot_graph(session_context(), graph_data(), String.t() | nil) ::
          {:ok, session_context()} | {:error, term()}
  def snapshot_graph(ctx, graph_data, label \\ nil)
      when is_map(ctx) and is_map(graph_data) do
    snapshot_id = "snapshot_#{:erlang.system_time(:millisecond)}_#{:erlang.unique_integer([:positive])}"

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

    {:ok, Map.put(ctx, :ir_state, updated_ir_state)}
  end

  @doc """
  Lists all graph snapshots (newest first).
  """
  @spec list_snapshots(session_context()) :: [map()]
  @doc """
  Lists snapshots given ctx.

    iex> PrismaticCore.SessionContext.IRBridge.list_snapshots(arg_1)
    [...]

    iex> PrismaticCore.SessionContext.IRBridge.list_snapshots(arg_2)
    [...]

    iex> PrismaticCore.SessionContext.IRBridge.list_snapshots(arg_3)
    [...]
  """
  def list_snapshots(ctx) when is_map(ctx) do
    ir_state = get_ir_state_map(ctx)
    Map.get(ir_state, "graph_snapshots", [])
  end

  @doc """
  Restores IR context from a specific snapshot.

  ## Returns

  - `{:ok, restored_context}` with graph and metadata from snapshot
  - `{:error, :snapshot_not_found}` if snapshot doesn't exist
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

  ## Parameters

  - `ctx` - Session context map
  - `trace_data` - Trace entry map

  ## Returns

  - `{:ok, updated_ctx}` with trace appended
  - `{:error, reason}` on failure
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
    updated_traces = [enriched_trace | existing_traces]
    updated_ir_state = Map.put(ir_state, "execution_traces", updated_traces)

    emit_telemetry(:trace, %{trace_count: length(updated_traces)}, %{
      session_id: get_session_id(ctx),
      instruction_id: Map.get(trace_data, "instruction_id", "unknown"),
      status: Map.get(trace_data, "status", "unknown")
    })

    Logger.debug("[IRBridge] Added trace #{trace_id} (total: #{length(updated_traces)})")
    {:ok, Map.put(ctx, :ir_state, updated_ir_state)}
  end

  @doc """
  Gets execution timeline in chronological order (oldest first).
  """
  @spec get_execution_timeline(session_context()) :: [map()]
  @doc """
  Gets execution timeline given ctx.

    iex> PrismaticCore.SessionContext.IRBridge.get_execution_timeline(arg_1)
    {:ok, result}

    iex> PrismaticCore.SessionContext.IRBridge.get_execution_timeline(arg_2)
    {:ok, result}

    iex> PrismaticCore.SessionContext.IRBridge.get_execution_timeline(arg_3)
    {:ok, result}
  """
  def get_execution_timeline(ctx) when is_map(ctx) do
    ir_state = get_ir_state_map(ctx)
    traces = Map.get(ir_state, "execution_traces", [])
    Enum.reverse(traces)
  end

  # ============================================================================
  # Audit and Export
  # ============================================================================

  @doc """
  Exports complete reasoning audit trail.

  ## Returns

  - Audit export map with session data, snapshots, traces, and metadata
  """
  @spec export_reasoning_audit(session_context()) :: map()
  @doc """
  Executes export reasoning audit.

    iex> PrismaticCore.SessionContext.IRBridge.export_reasoning_audit(arg_1)
    result

    iex> PrismaticCore.SessionContext.IRBridge.export_reasoning_audit(arg_2)
    result

    iex> PrismaticCore.SessionContext.IRBridge.export_reasoning_audit(arg_3)
    result
  """
  def export_reasoning_audit(ctx) when is_map(ctx) do
    ir_state = get_ir_state_map(ctx)
    snapshots = list_snapshots(ctx)
    timeline = get_execution_timeline(ctx)

    %{
      session_id: get_session_id(ctx),
      investigation_type: Map.get(ctx, :investigation_type, :unknown),
      identifier: Map.get(ctx, :identifier, ""),
      snapshot_count: length(snapshots),
      trace_count: length(timeline),
      snapshots: snapshots,
      execution_timeline: timeline,
      current_state: Map.get(ir_state, "current_state"),
      metadata: %{
        status: Map.get(ctx, :status, :unknown),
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

  ## Returns

  - `{:ok, :identical}` if round-trip produces identical data
  - `{:error, :mismatch}` if data differs after round-trip
  """
  @spec validate_serialization(ir_context()) :: {:ok, :identical} | {:error, :mismatch}
  @doc """
  Validates serialization given ir context.

    iex> PrismaticCore.SessionContext.IRBridge.validate_serialization(arg_1)
    {:ok, validated}

    iex> PrismaticCore.SessionContext.IRBridge.validate_serialization(arg_2)
    {:ok, validated}

    iex> PrismaticCore.SessionContext.IRBridge.validate_serialization(arg_3)
    {:ok, validated}
  """
  def validate_serialization(ir_context) when is_map(ir_context) do
    {:ok, json} = Jason.encode(ir_context)
    {:ok, decoded} = Jason.decode(json)
    original_normalized = normalize_keys(ir_context)

    if original_normalized == decoded do
      {:ok, :identical}
    else
      {:error, :mismatch}
    end
  end

  @doc """
  Benchmarks serialization performance.

  ## Returns

  - `{:ok, metrics}` with timing and size metrics
  """
  @spec benchmark_performance(ir_context()) :: {:ok, map()}
  @doc """
  Executes benchmark performance.

    iex> PrismaticCore.SessionContext.IRBridge.benchmark_performance(arg_1)
    result

    iex> PrismaticCore.SessionContext.IRBridge.benchmark_performance(arg_2)
    result

    iex> PrismaticCore.SessionContext.IRBridge.benchmark_performance(arg_3)
    result
  """
  def benchmark_performance(ir_context) when is_map(ir_context) do
    serialize_start = System.monotonic_time(:microsecond)
    {:ok, json} = Jason.encode(ir_context)
    serialize_us = System.monotonic_time(:microsecond) - serialize_start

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
  defp get_ir_state_map(%{ir_state: ir_state}) when is_map(ir_state), do: ir_state
  defp get_ir_state_map(_), do: %{}

  @spec get_session_id(session_context()) :: binary()
  defp get_session_id(%{id: id}) when is_binary(id), do: id
  defp get_session_id(_), do: "unknown"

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
    event = [:prismatic_core, :ir_bridge, event_type]

    enriched_metadata =
      Map.merge(metadata, %{
        timestamp: System.system_time(:nanosecond),
        node: Node.self()
      })

    :telemetry.execute(event, measurements, enriched_metadata)
  end
end
