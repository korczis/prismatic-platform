defmodule Prismatic.SessionContext.IRBridgeTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.SessionContext
  alias Prismatic.SessionContext.IRBridge

  describe "save_reasoning_state/2" do
    test "saves IR context to session_context.ir_state" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      ir_context = %{
        graph: %{"nodes" => [%{"id" => "n1"}], "edges" => []},
        runtime: %{"registers" => %{"r1" => "data"}, "instruction_pointer" => 5},
        execution_depth: 3,
        metadata: %{"started_at" => DateTime.utc_now() |> DateTime.to_iso8601()}
      }

      {:ok, updated_ctx} = IRBridge.save_reasoning_state(ctx, ir_context)

      assert updated_ctx.ir_state["current_state"]["graph"] == ir_context.graph
      assert updated_ctx.ir_state["current_state"]["runtime"] == ir_context.runtime
      assert updated_ctx.ir_state["current_state"]["execution_depth"] == 3
      assert updated_ctx.ir_state["last_updated_at"] != nil
    end

    test "merges with existing ir_state without overwriting" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      # Start reasoning to populate ir_state
      {:ok, ctx} = SessionContext.start_reasoning(ctx)

      ir_context = %{
        graph: %{"nodes" => [%{"id" => "n1"}]},
        runtime: %{"registers" => %{}},
        execution_depth: 1,
        metadata: %{}
      }

      {:ok, updated_ctx} = IRBridge.save_reasoning_state(ctx, ir_context)

      # Original ir_state should still exist
      assert updated_ctx.ir_state["status"] == "initialized"
      assert updated_ctx.ir_state["reasoning_phase"] == "startup"
      # New current_state should be added
      assert updated_ctx.ir_state["current_state"] != nil
    end
  end

  describe "restore_reasoning_state/1" do
    test "restores IR context from session_context.ir_state" do
      {:ok, ctx} = SessionContext.create(:url, "https://example.com")

      ir_context = %{
        graph: %{"nodes" => [%{"id" => "n1", "type" => "fetch"}], "edges" => []},
        runtime: %{
          "registers" => %{"r1" => %{"data" => "osint_result"}},
          "instruction_pointer" => 10
        },
        execution_depth: 5,
        metadata: %{"phase" => "execution"}
      }

      {:ok, ctx_with_state} = IRBridge.save_reasoning_state(ctx, ir_context)

      {:ok, restored_context} = IRBridge.restore_reasoning_state(ctx_with_state)

      assert restored_context.graph == ir_context.graph
      assert restored_context.runtime == ir_context.runtime
      assert restored_context.execution_depth == 5
      assert restored_context.metadata == ir_context.metadata
    end

    test "returns error when no IR state exists" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      assert {:error, :no_state} = IRBridge.restore_reasoning_state(ctx)
    end

    test "returns error when IR state is corrupted" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      # Manually corrupt ir_state
      {:ok, corrupted_ctx} =
        SessionContext.update(ctx, %{ir_state: %{"current_state" => "invalid"}})

      assert {:error, :invalid_state} = IRBridge.restore_reasoning_state(corrupted_ctx)
    end
  end

  describe "update_reasoning_progress/2" do
    test "updates progress without replacing entire IR state" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      ir_context = %{
        graph: %{"nodes" => []},
        runtime: %{"registers" => %{}},
        execution_depth: 1,
        metadata: %{}
      }

      {:ok, ctx_with_state} = IRBridge.save_reasoning_state(ctx, ir_context)

      progress = %{"execution_depth" => 3, "current_phase" => "graph_expansion"}

      {:ok, updated_ctx} = IRBridge.update_reasoning_progress(ctx_with_state, progress)

      assert get_in(updated_ctx.ir_state, ["current_state", "progress"]) == progress
      assert get_in(updated_ctx.ir_state, ["current_state", "progress_updated_at"]) != nil
      # Original state should be preserved
      assert get_in(updated_ctx.ir_state, ["current_state", "graph"]) == %{"nodes" => []}
    end
  end

  describe "snapshot_graph/3" do
    test "creates graph snapshot with metadata" do
      {:ok, ctx} = SessionContext.create(:domain, "example.com")

      graph = %{
        "nodes" => [%{"id" => "n1"}, %{"id" => "n2"}],
        "edges" => [%{"from" => "n1", "to" => "n2"}]
      }

      {:ok, updated_ctx} = IRBridge.snapshot_graph(ctx, graph, "initial_discovery")

      snapshots = IRBridge.list_snapshots(updated_ctx)

      assert length(snapshots) == 1
      snapshot = hd(snapshots)

      assert snapshot["id"] != nil
      assert snapshot["label"] == "initial_discovery"
      assert snapshot["graph"] == graph
      assert snapshot["metadata"]["node_count"] == 2
      assert snapshot["metadata"]["edge_count"] == 1
      assert snapshot["timestamp"] != nil
    end

    test "maintains multiple snapshots in chronological order" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      graph1 = %{"nodes" => [%{"id" => "n1"}], "edges" => []}
      graph2 = %{"nodes" => [%{"id" => "n1"}, %{"id" => "n2"}], "edges" => []}
      graph3 = %{"nodes" => [%{"id" => "n1"}, %{"id" => "n2"}, %{"id" => "n3"}], "edges" => []}

      {:ok, ctx} = IRBridge.snapshot_graph(ctx, graph1, "phase_1")
      {:ok, ctx} = IRBridge.snapshot_graph(ctx, graph2, "phase_2")
      {:ok, ctx} = IRBridge.snapshot_graph(ctx, graph3, "phase_3")

      snapshots = IRBridge.list_snapshots(ctx)

      assert length(snapshots) == 3
      # Newest first
      assert hd(snapshots)["label"] == "phase_3"
      assert Enum.at(snapshots, 1)["label"] == "phase_2"
      assert Enum.at(snapshots, 2)["label"] == "phase_1"
    end
  end

  describe "list_snapshots/1" do
    test "returns empty list when no snapshots exist" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      assert IRBridge.list_snapshots(ctx) == []
    end

    test "returns all snapshots for session" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      {:ok, ctx} = IRBridge.snapshot_graph(ctx, %{"nodes" => []}, "s1")
      {:ok, ctx} = IRBridge.snapshot_graph(ctx, %{"nodes" => []}, "s2")

      snapshots = IRBridge.list_snapshots(ctx)

      assert length(snapshots) == 2
    end
  end

  describe "restore_snapshot/2" do
    test "restores IR context from specific snapshot" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      graph = %{"nodes" => [%{"id" => "n1", "data" => "important"}], "edges" => []}

      {:ok, ctx_with_snapshot} = IRBridge.snapshot_graph(ctx, graph, "checkpoint_1")

      snapshots = IRBridge.list_snapshots(ctx_with_snapshot)
      snapshot_id = hd(snapshots)["id"]

      {:ok, restored_context} = IRBridge.restore_snapshot(ctx_with_snapshot, snapshot_id)

      assert restored_context.graph == graph
      assert restored_context.metadata.restored_from_snapshot == snapshot_id
      assert restored_context.metadata.snapshot_timestamp != nil
    end

    test "returns error when snapshot not found" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      assert {:error, :snapshot_not_found} =
               IRBridge.restore_snapshot(ctx, "nonexistent_snapshot")
    end
  end

  describe "add_execution_trace/2" do
    test "adds trace event to execution timeline" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      step = %{"instruction_id" => "fetch_osint", "duration_ms" => 120, "status" => "completed"}

      {:ok, updated_ctx} = IRBridge.add_execution_trace(ctx, step)

      traces = get_in(updated_ctx.ir_state, ["execution_traces"])

      assert length(traces) == 1
      trace = hd(traces)

      assert trace["instruction_id"] == "fetch_osint"
      assert trace["duration_ms"] == 120
      assert trace["status"] == "completed"
      assert trace["timestamp"] != nil
      assert trace["trace_id"] != nil
    end

    test "maintains multiple traces in order" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      {:ok, ctx} = IRBridge.add_execution_trace(ctx, %{"instruction_id" => "i1"})
      {:ok, ctx} = IRBridge.add_execution_trace(ctx, %{"instruction_id" => "i2"})
      {:ok, ctx} = IRBridge.add_execution_trace(ctx, %{"instruction_id" => "i3"})

      traces = get_in(ctx.ir_state, ["execution_traces"])

      assert length(traces) == 3
      # Latest first in raw list
      assert hd(traces)["instruction_id"] == "i3"
    end
  end

  describe "get_execution_timeline/1" do
    test "returns traces in chronological order" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      {:ok, ctx} = IRBridge.add_execution_trace(ctx, %{"instruction_id" => "i1", "seq" => 1})
      {:ok, ctx} = IRBridge.add_execution_trace(ctx, %{"instruction_id" => "i2", "seq" => 2})
      {:ok, ctx} = IRBridge.add_execution_trace(ctx, %{"instruction_id" => "i3", "seq" => 3})

      timeline = IRBridge.get_execution_timeline(ctx)

      assert length(timeline) == 3
      # Chronological order (oldest first)
      assert hd(timeline)["instruction_id"] == "i1"
      assert Enum.at(timeline, 1)["instruction_id"] == "i2"
      assert Enum.at(timeline, 2)["instruction_id"] == "i3"
    end

    test "returns empty list when no traces exist" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      assert IRBridge.get_execution_timeline(ctx) == []
    end
  end

  describe "export_reasoning_audit/1" do
    test "exports complete audit trail with all components" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com", tags: ["osint"])

      # Add IR state
      ir_context = %{graph: %{}, runtime: %{}, execution_depth: 5, metadata: %{}}
      {:ok, ctx} = IRBridge.save_reasoning_state(ctx, ir_context)

      # Add snapshots
      {:ok, ctx} = IRBridge.snapshot_graph(ctx, %{"nodes" => []}, "s1")
      {:ok, ctx} = IRBridge.snapshot_graph(ctx, %{"nodes" => []}, "s2")

      # Add traces
      {:ok, ctx} = IRBridge.add_execution_trace(ctx, %{"instruction_id" => "i1"})
      {:ok, ctx} = IRBridge.add_execution_trace(ctx, %{"instruction_id" => "i2"})

      audit = IRBridge.export_reasoning_audit(ctx)

      assert audit.session_id == ctx.id
      assert audit.investigation_type == :email
      assert audit.identifier == "test@example.com"
      assert audit.snapshot_count == 2
      assert audit.trace_count == 2
      assert length(audit.snapshots) == 2
      assert length(audit.execution_timeline) == 2
      assert audit.current_state != nil
      assert audit.metadata.status == :created
      assert audit.metadata.exported_at != nil
    end
  end

  describe "validate_serialization/1" do
    test "validates round-trip integrity for simple IR context" do
      ir_context = %{
        graph: %{"nodes" => [], "edges" => []},
        runtime: %{"registers" => %{}, "instruction_pointer" => 0},
        execution_depth: 0,
        metadata: %{}
      }

      assert {:ok, :identical} = IRBridge.validate_serialization(ir_context)
    end

    test "validates round-trip integrity for complex IR context" do
      ir_context = %{
        graph: %{
          "nodes" => [
            %{"id" => "n1", "type" => "fetch", "metadata" => %{"source" => "osint"}},
            %{"id" => "n2", "type" => "analyze"}
          ],
          "edges" => [%{"from" => "n1", "to" => "n2", "type" => "data_flow"}]
        },
        runtime: %{
          "registers" => %{"r1" => %{"data" => [1, 2, 3]}, "r2" => "string_value"},
          "instruction_pointer" => 15
        },
        execution_depth: 10,
        metadata: %{
          "started_at" => "2025-11-18T10:00:00Z",
          "phase" => "execution",
          "metrics" => %{"duration_ms" => 1234}
        }
      }

      assert {:ok, :identical} = IRBridge.validate_serialization(ir_context)
    end
  end

  describe "benchmark_performance/1" do
    test "benchmarks serialization performance" do
      ir_context = %{
        graph: %{
          "nodes" => Enum.map(1..100, fn i -> %{"id" => "n#{i}", "data" => "node_#{i}"} end),
          "edges" => []
        },
        runtime: %{
          "registers" => Map.new(1..50, fn i -> {"r#{i}", "data_#{i}"} end),
          "instruction_pointer" => 50
        },
        execution_depth: 25,
        metadata: %{"large_data" => List.duplicate("test", 100)}
      }

      {:ok, metrics} = IRBridge.benchmark_performance(ir_context)

      assert metrics.serialize_ms >= 0
      assert metrics.deserialize_ms >= 0
      assert metrics.round_trip_ms >= 0
      assert metrics.serialized_size_bytes > 0

      # Performance target: <50ms round-trip
      assert metrics.round_trip_ms < 50,
             "Round-trip took #{metrics.round_trip_ms}ms, expected <50ms"
    end
  end

  describe "E2E integration" do
    test "complete workflow: save, restore, snapshot, trace" do
      # Step 1: Create investigation
      {:ok, ctx} = SessionContext.create(:email, "target@example.com", tags: ["phishing"])

      # Step 2: Save initial IR state
      ir_context = %{
        graph: %{"nodes" => [%{"id" => "n1"}], "edges" => []},
        runtime: %{"registers" => %{}, "instruction_pointer" => 0},
        execution_depth: 0,
        metadata: %{"phase" => "initialization"}
      }

      {:ok, ctx} = IRBridge.save_reasoning_state(ctx, ir_context)

      # Step 3: Create snapshot
      {:ok, ctx} = IRBridge.snapshot_graph(ctx, ir_context.graph, "init_snapshot")

      # Step 4: Add execution trace
      {:ok, ctx} =
        IRBridge.add_execution_trace(ctx, %{"instruction_id" => "init", "status" => "completed"})

      # Step 5: Update progress
      {:ok, ctx} = IRBridge.update_reasoning_progress(ctx, %{"depth" => 1})

      # Step 6: Restore and verify
      {:ok, restored} = IRBridge.restore_reasoning_state(ctx)

      assert restored.graph == ir_context.graph
      assert restored.execution_depth == 0

      # Step 7: Verify snapshots and traces
      snapshots = IRBridge.list_snapshots(ctx)
      timeline = IRBridge.get_execution_timeline(ctx)

      assert length(snapshots) == 1
      assert length(timeline) == 1

      # Step 8: Export audit
      audit = IRBridge.export_reasoning_audit(ctx)

      assert audit.snapshot_count == 1
      assert audit.trace_count == 1
    end

    test "round-trip with real-world IR context" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      # Realistic IR context from OSINT investigation
      ir_context = %{
        graph: %{
          "nodes" => [
            %{"id" => "fetch_breach", "type" => "osint_fetch", "target" => "email"},
            %{"id" => "analyze_risk", "type" => "ir_analysis", "depends_on" => ["fetch_breach"]}
          ],
          "edges" => [
            %{"from" => "fetch_breach", "to" => "analyze_risk", "type" => "data_flow"}
          ]
        },
        runtime: %{
          "registers" => %{
            "r1" => %{"breaches" => ["LinkedIn 2021", "Adobe 2013"]},
            "r2" => %{"risk_score" => 0.72}
          },
          "instruction_pointer" => 2
        },
        execution_depth: 2,
        metadata: %{
          "started_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
          "model" => "claude-3-5-sonnet-20241022",
          "investigation_type" => "email"
        }
      }

      # Save
      {:ok, ctx_with_state} = IRBridge.save_reasoning_state(ctx, ir_context)

      # Restore
      {:ok, restored} = IRBridge.restore_reasoning_state(ctx_with_state)

      # Verify integrity
      assert restored.graph == ir_context.graph
      assert restored.runtime == ir_context.runtime
      assert restored.execution_depth == 2
    end
  end
end
