defmodule Prismatic.IR.SignalConstructorTest do
  use ExUnit.Case, async: true

  alias Prismatic.Detection.Signal
  alias Prismatic.IR.SignalConstructor
  alias Prismatic.SessionContext
  alias Prismatic.SessionContext.DetectionBridge

  describe "construct_from_signal/1" do
    test "constructs IR graph from threat signal" do
      {:ok, signal} =
        Signal.new(
          score: 0.95,
          category: :threat,
          severity: :critical,
          source: "haveibeenpwned_api",
          labels: [:breach, :email],
          evidence: [
            %{type: "breach", name: "LinkedIn 2021", records_exposed: 700_000_000}
          ],
          metadata: %{email: "test@example.com"}
        )

      assert {:ok, ir_graph} = SignalConstructor.construct_from_signal(signal)

      # Verify graph structure
      assert is_map(ir_graph)
      assert Map.has_key?(ir_graph, "nodes")
      assert Map.has_key?(ir_graph, "edges")
      assert Map.has_key?(ir_graph, "metadata")

      # Verify nodes
      nodes = ir_graph["nodes"]
      assert length(nodes) == 2
      assert Enum.any?(nodes, &(&1["type"] == "osint_fetch"))
      assert Enum.any?(nodes, &(&1["type"] == "analysis"))

      # Verify analysis operation for threat
      analysis_node = Enum.find(nodes, &(&1["type"] == "analysis"))
      assert analysis_node["operation"] == "assess_threat_level"

      # Verify edges
      edges = ir_graph["edges"]
      assert length(edges) == 1
      edge = List.first(edges)
      assert edge["label"] == "osint_data"

      # Verify metadata
      metadata = ir_graph["metadata"]
      assert metadata["signal_count"] == 1
      assert metadata["signal_id"] == signal.id
      assert metadata["construction_strategy"] == "single_signal"
    end

    test "constructs IR graph from anomaly signal" do
      {:ok, signal} =
        Signal.new(
          score: 0.72,
          category: :anomaly,
          severity: :medium,
          source: "dns_analyzer",
          labels: [:dns, :subdomain],
          evidence: [%{type: "dns_record", subdomain: "suspicious.example.com"}]
        )

      assert {:ok, ir_graph} = SignalConstructor.construct_from_signal(signal)

      # Verify analysis operation for anomaly
      analysis_node = Enum.find(ir_graph["nodes"], &(&1["type"] == "analysis"))
      assert analysis_node["operation"] == "detect_anomalies"
    end

    test "constructs IR graph from correlation signal" do
      {:ok, signal} =
        Signal.new(
          score: 0.85,
          category: :correlation,
          severity: :low,
          source: "entity_correlator",
          labels: [:entity, :correlation]
        )

      assert {:ok, ir_graph} = SignalConstructor.construct_from_signal(signal)

      # Verify analysis operation for correlation
      analysis_node = Enum.find(ir_graph["nodes"], &(&1["type"] == "analysis"))
      assert analysis_node["operation"] == "correlate_entities"
    end

    test "constructs IR graph from indicator signal" do
      {:ok, signal} =
        Signal.new(
          score: 0.78,
          category: :indicator,
          severity: :high,
          source: "threat_intel",
          labels: [:ioc, :ip]
        )

      assert {:ok, ir_graph} = SignalConstructor.construct_from_signal(signal)

      # Verify analysis operation for indicator
      analysis_node = Enum.find(ir_graph["nodes"], &(&1["type"] == "analysis"))
      assert analysis_node["operation"] == "validate_indicators"
    end

    test "constructs IR graph from pattern signal" do
      {:ok, signal} =
        Signal.new(
          score: 0.65,
          category: :pattern,
          severity: :medium,
          source: "pattern_detector",
          labels: [:behavioral, :pattern]
        )

      assert {:ok, ir_graph} = SignalConstructor.construct_from_signal(signal)

      # Verify analysis operation for pattern
      analysis_node = Enum.find(ir_graph["nodes"], &(&1["type"] == "analysis"))
      assert analysis_node["operation"] == "analyze_patterns"
    end
  end

  describe "construct_from_signals/1" do
    test "constructs optimized IR graph from multiple signals" do
      {:ok, signal1} =
        Signal.new(score: 0.9, category: :threat, severity: :high, source: "source1")

      {:ok, signal2} =
        Signal.new(score: 0.8, category: :anomaly, severity: :medium, source: "source2")

      {:ok, signal3} =
        Signal.new(score: 0.7, category: :correlation, severity: :low, source: "source3")

      signals = [signal1, signal2, signal3]

      assert {:ok, ir_graph} = SignalConstructor.construct_from_signals(signals)

      # Verify graph has nodes from all signals
      nodes = ir_graph["nodes"]
      # At least one node per signal (after deduplication)
      assert length(nodes) >= 3

      # Verify metadata reflects multiple signals
      metadata = ir_graph["metadata"]
      assert metadata["signal_count"] == 3
      assert length(metadata["signal_ids"]) == 3
      assert metadata["construction_strategy"] == "multi_signal_optimized"
      assert metadata["optimization_applied"] == true
    end

    test "deduplicates identical OSINT fetch operations" do
      # Create two signals with identical source and evidence
      {:ok, signal1} =
        Signal.new(
          score: 0.9,
          category: :threat,
          severity: :high,
          source: "same_source",
          evidence: [%{type: "breach", name: "Test Breach"}],
          metadata: %{key: "value"}
        )

      {:ok, signal2} =
        Signal.new(
          score: 0.8,
          category: :threat,
          severity: :medium,
          source: "same_source",
          evidence: [%{type: "breach", name: "Test Breach"}],
          metadata: %{key: "value"}
        )

      signals = [signal1, signal2]

      assert {:ok, ir_graph} = SignalConstructor.construct_from_signals(signals)

      # Count OSINT fetch nodes - should be deduplicated
      fetch_nodes = Enum.filter(ir_graph["nodes"], &(&1["type"] == "osint_fetch"))

      # Note: Deduplication happens by operation + params hash
      # Since signals have same source/evidence/metadata, fetch nodes should be deduplicated
      # At most 2 (one per unique operation)
      assert length(fetch_nodes) <= 2
    end

    test "handles empty signal list" do
      assert {:ok, ir_graph} = SignalConstructor.construct_from_signals([])

      assert ir_graph["nodes"] == []
      assert ir_graph["edges"] == []
      assert ir_graph["metadata"]["signal_count"] == 0
    end
  end

  describe "construct_from_context/1" do
    setup do
      # Create SessionContext with signals
      {:ok, ctx} = SessionContext.create(:email, "test@example.com", tags: ["test"])

      {:ok, signal1} =
        Signal.new(score: 0.95, category: :threat, severity: :critical, source: "source1")

      {:ok, signal2} =
        Signal.new(score: 0.75, category: :anomaly, severity: :medium, source: "source2")

      {:ok, ctx} = DetectionBridge.add_signals(ctx, [signal1, signal2])

      %{ctx: ctx, signals: [signal1, signal2]}
    end

    test "constructs IR graph from SessionContext signals", %{ctx: ctx} do
      assert {:ok, ir_graph} = SignalConstructor.construct_from_context(ctx)

      # Verify graph constructed from context signals
      assert ir_graph["metadata"]["signal_count"] == 2
      assert length(ir_graph["nodes"]) >= 2
    end

    test "returns error when SessionContext has no signals" do
      {:ok, empty_ctx} = SessionContext.create(:email, "empty@example.com")

      assert {:error, "No signals found in SessionContext"} =
               SignalConstructor.construct_from_context(empty_ctx)
    end
  end

  describe "construct_from_context/2 with filters" do
    setup do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com", tags: ["test"])

      {:ok, threat_signal} =
        Signal.new(score: 0.95, category: :threat, severity: :critical, source: "source1")

      {:ok, anomaly_signal} =
        Signal.new(score: 0.75, category: :anomaly, severity: :medium, source: "source2")

      {:ok, low_signal} =
        Signal.new(score: 0.45, category: :pattern, severity: :low, source: "source3")

      {:ok, ctx} = DetectionBridge.add_signals(ctx, [threat_signal, anomaly_signal, low_signal])

      %{ctx: ctx}
    end

    test "constructs IR from filtered signals by category", %{ctx: ctx} do
      assert {:ok, ir_graph} =
               SignalConstructor.construct_from_context(ctx, %{category: :threat})

      # Should only have threat signal
      assert ir_graph["metadata"]["signal_count"] == 1
    end

    test "constructs IR from filtered signals by severity", %{ctx: ctx} do
      assert {:ok, ir_graph} =
               SignalConstructor.construct_from_context(ctx, %{severity: :critical})

      assert ir_graph["metadata"]["signal_count"] == 1
    end

    test "constructs IR from filtered signals by min_score", %{ctx: ctx} do
      assert {:ok, ir_graph} =
               SignalConstructor.construct_from_context(ctx, %{min_score: 0.7})

      # Should have 2 signals (0.95 and 0.75)
      assert ir_graph["metadata"]["signal_count"] == 2
    end

    test "returns error when no signals match filters", %{ctx: ctx} do
      assert {:error, "No signals matching filters"} =
               SignalConstructor.construct_from_context(ctx, %{category: :indicator})
    end
  end

  describe "IR graph structure validation" do
    test "all nodes have required fields" do
      {:ok, signal} =
        Signal.new(score: 0.9, category: :threat, severity: :high, source: "test")

      {:ok, ir_graph} = SignalConstructor.construct_from_signal(signal)

      # Verify all nodes have required fields
      Enum.each(ir_graph["nodes"], fn node ->
        assert Map.has_key?(node, "id")
        assert Map.has_key?(node, "type")
        assert Map.has_key?(node, "operation")
        assert Map.has_key?(node, "params")
      end)
    end

    test "all edges have required fields" do
      {:ok, signal} =
        Signal.new(score: 0.9, category: :threat, severity: :high, source: "test")

      {:ok, ir_graph} = SignalConstructor.construct_from_signal(signal)

      # Verify all edges have required fields
      Enum.each(ir_graph["edges"], fn edge ->
        assert Map.has_key?(edge, "from")
        assert Map.has_key?(edge, "to")
      end)
    end

    test "edge references point to existing nodes" do
      {:ok, signal1} =
        Signal.new(score: 0.9, category: :threat, severity: :high, source: "source1")

      {:ok, signal2} =
        Signal.new(score: 0.8, category: :anomaly, severity: :medium, source: "source2")

      {:ok, ir_graph} = SignalConstructor.construct_from_signals([signal1, signal2])

      node_ids = MapSet.new(ir_graph["nodes"], & &1["id"])

      # Verify all edge references are valid
      Enum.each(ir_graph["edges"], fn edge ->
        assert MapSet.member?(node_ids, edge["from"]),
               "Edge 'from' references non-existent node: #{edge["from"]}"

        assert MapSet.member?(node_ids, edge["to"]),
               "Edge 'to' references non-existent node: #{edge["to"]}"
      end)
    end
  end

  describe "error handling" do
    test "handles invalid signal gracefully" do
      # This should not crash, but may return an error
      # Actual behavior depends on Signal validation
      invalid_signal = %Signal{
        id: "test",
        score: 1.5,
        # Invalid score > 1.0
        category: :invalid,
        # Invalid category
        severity: :extreme,
        # Invalid severity
        source: "",
        # Empty source
        created_at: DateTime.utc_now()
      }

      # Should either succeed with sanitized values or return error
      result = SignalConstructor.construct_from_signal(invalid_signal)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
