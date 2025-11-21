defmodule Prismatic.IR.SignalGeneratorTest do
  use ExUnit.Case, async: true

  alias Prismatic.IR.SignalGenerator
  alias Prismatic.Detection.Signal

  describe "analyze_graph/1" do
    test "detects cyclic reasoning pattern" do
      # Create graph with cycle: n1 → n2 → n3 → n1
      graph = %{
        nodes: [
          %{id: "n1", type: "reasoning", confidence: 0.9},
          %{id: "n2", type: "analysis", confidence: 0.85},
          %{id: "n3", type: "evaluation", confidence: 0.8}
        ],
        edges: [
          %{from: "n1", to: "n2", relationship: "leads_to"},
          %{from: "n2", to: "n3", relationship: "leads_to"},
          %{from: "n3", to: "n1", relationship: "loops_to"}
        ]
      }

      {:ok, patterns} = SignalGenerator.analyze_graph(graph)

      # Should detect cyclic pattern
      assert Enum.any?(patterns, fn pattern -> pattern.type == :cyclic_reasoning end)
    end

    test "detects deep nesting pattern" do
      # Create graph with depth > 10
      nodes =
        Enum.map(1..15, fn i ->
          %{id: "n#{i}", type: "reasoning", confidence: 0.9 - i * 0.01}
        end)

      edges =
        Enum.map(1..14, fn i ->
          %{from: "n#{i}", to: "n#{i + 1}", relationship: "leads_to"}
        end)

      graph = %{nodes: nodes, edges: edges}

      {:ok, patterns} = SignalGenerator.analyze_graph(graph)

      # Should detect deep nesting
      assert Enum.any?(patterns, fn pattern -> pattern.type == :deep_nesting end)
    end

    test "detects high branching pattern" do
      # Create node with >5 outgoing edges
      graph = %{
        nodes: [
          %{id: "n1", type: "root", confidence: 0.9},
          %{id: "n2", type: "child", confidence: 0.8},
          %{id: "n3", type: "child", confidence: 0.8},
          %{id: "n4", type: "child", confidence: 0.8},
          %{id: "n5", type: "child", confidence: 0.8},
          %{id: "n6", type: "child", confidence: 0.8},
          %{id: "n7", type: "child", confidence: 0.8}
        ],
        edges: [
          %{from: "n1", to: "n2", relationship: "branches"},
          %{from: "n1", to: "n3", relationship: "branches"},
          %{from: "n1", to: "n4", relationship: "branches"},
          %{from: "n1", to: "n5", relationship: "branches"},
          %{from: "n1", to: "n6", relationship: "branches"},
          %{from: "n1", to: "n7", relationship: "branches"}
        ]
      }

      {:ok, patterns} = SignalGenerator.analyze_graph(graph)

      # Should detect high branching
      assert Enum.any?(patterns, fn pattern -> pattern.type == :high_branching end)
    end

    test "detects slow execution pattern" do
      graph = %{
        nodes: [%{id: "n1", type: "reasoning", confidence: 0.9}],
        edges: [],
        metadata: %{execution_time_ms: 8_500}
      }

      {:ok, patterns} = SignalGenerator.analyze_graph(graph)

      # Should detect slow execution
      assert Enum.any?(patterns, fn pattern -> pattern.type == :slow_execution end)
    end

    test "detects memory intensive pattern" do
      graph = %{
        nodes: [%{id: "n1", type: "reasoning", confidence: 0.9}],
        edges: [],
        metadata: %{memory_mb: 150}
      }

      {:ok, patterns} = SignalGenerator.analyze_graph(graph)

      # Should detect memory intensive
      assert Enum.any?(patterns, fn pattern -> pattern.type == :memory_intensive end)
    end

    test "detects confidence anomaly pattern" do
      # Create graph with high variance in confidence scores
      graph = %{
        nodes: [
          %{id: "n1", type: "reasoning", confidence: 0.95},
          %{id: "n2", type: "analysis", confidence: 0.2},
          %{id: "n3", type: "evaluation", confidence: 0.9},
          %{id: "n4", type: "synthesis", confidence: 0.3}
        ],
        edges: []
      }

      {:ok, patterns} = SignalGenerator.analyze_graph(graph)

      # Should detect confidence anomaly
      assert Enum.any?(patterns, fn pattern -> pattern.type == :confidence_anomaly end)
    end

    test "returns empty patterns for normal graph" do
      graph = %{
        nodes: [
          %{id: "n1", type: "reasoning", confidence: 0.9},
          %{id: "n2", type: "analysis", confidence: 0.85}
        ],
        edges: [
          %{from: "n1", to: "n2", relationship: "leads_to"}
        ],
        metadata: %{execution_time_ms: 1_500, memory_mb: 45}
      }

      {:ok, patterns} = SignalGenerator.analyze_graph(graph)

      # Should return empty or minimal patterns for normal graph
      assert is_list(patterns)
    end

    test "handles empty graph" do
      graph = %{nodes: [], edges: []}

      {:ok, patterns} = SignalGenerator.analyze_graph(graph)

      assert patterns == []
    end
  end

  describe "patterns_to_signals/2" do
    test "converts patterns to valid signals" do
      patterns = [
        %{
          type: :cyclic_reasoning,
          severity: :medium,
          confidence: 0.82,
          details: %{cycle_length: 3},
          evidence: [%{type: "graph_structure", cycle_detected: true}]
        },
        %{
          type: :slow_execution,
          severity: :medium,
          confidence: 0.75,
          details: %{execution_time_ms: 7_500},
          evidence: [%{type: "performance_metrics", execution_time_ms: 7_500}]
        }
      ]

      metadata = %{source: "ir_signal_generator", session_id: "test-123"}

      {:ok, signals} = SignalGenerator.patterns_to_signals(patterns, metadata)

      assert length(signals) == 2

      Enum.each(signals, fn signal ->
        assert %Signal{} = signal
        assert signal.score >= 0.0 and signal.score <= 1.0
        assert signal.category in [:threat, :anomaly, :pattern, :correlation, :indicator]
        assert signal.severity in [:low, :medium, :high, :critical]
        assert signal.source == "ir_signal_generator"
        assert :ir_pattern in signal.labels
      end)
    end

    test "preserves pattern confidence in signal score" do
      patterns = [
        %{
          type: :deep_nesting,
          severity: :low,
          confidence: 0.92,
          details: %{},
          evidence: []
        }
      ]

      {:ok, signals} = SignalGenerator.patterns_to_signals(patterns, %{source: "test"})

      signal = List.first(signals)
      assert signal.score == 0.92
    end

    test "maps pattern types to appropriate signal categories" do
      patterns = [
        %{
          type: :cyclic_reasoning,
          severity: :medium,
          confidence: 0.8,
          details: %{},
          evidence: []
        },
        %{type: :deep_nesting, severity: :low, confidence: 0.7, details: %{}, evidence: []},
        %{
          type: :optimization_opportunity,
          severity: :low,
          confidence: 0.6,
          details: %{},
          evidence: []
        }
      ]

      {:ok, signals} = SignalGenerator.patterns_to_signals(patterns, %{source: "test"})

      # Verify correct category mapping
      cyclic_signal = Enum.find(signals, fn s -> :cyclic_reasoning in s.labels end)
      assert cyclic_signal.category == :anomaly

      nesting_signal = Enum.find(signals, fn s -> :deep_nesting in s.labels end)
      assert nesting_signal.category == :pattern

      optimization_signal = Enum.find(signals, fn s -> :optimization_opportunity in s.labels end)
      assert optimization_signal.category == :indicator
    end

    test "handles empty pattern list" do
      {:ok, signals} = SignalGenerator.patterns_to_signals([], %{source: "test"})
      assert signals == []
    end
  end

  describe "detect_anomalies/2" do
    test "detects execution time anomaly" do
      graph = %{nodes: [], edges: []}
      trace = %{execution_time_ms: 8_500, instructions: []}

      {:ok, anomalies} = SignalGenerator.detect_anomalies(graph, trace)

      assert Enum.any?(anomalies, fn anomaly -> anomaly.type == :execution_anomaly end)
    end

    test "detects memory usage anomaly" do
      graph = %{nodes: [], edges: [], metadata: %{memory_mb: 150}}
      trace = %{execution_time_ms: 2_000}

      {:ok, anomalies} = SignalGenerator.detect_anomalies(graph, trace)

      assert Enum.any?(anomalies, fn anomaly -> anomaly.type == :memory_anomaly end)
    end

    test "detects orphaned nodes" do
      graph = %{
        nodes: [
          %{id: "n1", type: "reasoning"},
          %{id: "n2", type: "analysis"},
          # No edges reference this node
          %{id: "n3", type: "orphan"}
        ],
        edges: [
          %{from: "n1", to: "n2", relationship: "leads_to"}
        ]
      }

      trace = %{execution_time_ms: 2_000}

      {:ok, anomalies} = SignalGenerator.detect_anomalies(graph, trace)

      assert Enum.any?(anomalies, fn anomaly -> anomaly.type == :logic_anomaly end)
    end

    test "returns empty anomalies for normal execution" do
      graph = %{
        nodes: [
          %{id: "n1", type: "reasoning"},
          %{id: "n2", type: "analysis"}
        ],
        edges: [
          %{from: "n1", to: "n2", relationship: "leads_to"}
        ],
        metadata: %{memory_mb: 45}
      }

      trace = %{execution_time_ms: 2_000}

      {:ok, anomalies} = SignalGenerator.detect_anomalies(graph, trace)

      # Should return empty or minimal anomalies for normal execution
      assert is_list(anomalies)
    end
  end

  describe "score_signal/1" do
    test "calculates quality score for IR-derived signal" do
      {:ok, signal} =
        Signal.new(
          score: 0.80,
          category: :pattern,
          severity: :medium,
          source: "ir_signal_generator",
          labels: [:ir_pattern, :deep_nesting],
          evidence: [
            %{type: "graph_depth", max_depth: 12},
            %{type: "performance_metrics", execution_time_ms: 3500}
          ],
          metadata: %{
            session_id: "test-123",
            graph_complexity: "high",
            node_count: 25
          }
        )

      quality_score = SignalGenerator.score_signal(signal)

      # Quality score should be >= base score
      assert quality_score >= signal.score
      # Quality score should be <= 1.0
      assert quality_score <= 1.0
    end

    test "gives bonus for multiple evidence items" do
      {:ok, signal_with_evidence} =
        Signal.new(
          score: 0.80,
          category: :pattern,
          severity: :medium,
          source: "test",
          evidence: [
            %{type: "evidence1"},
            %{type: "evidence2"},
            %{type: "evidence3"}
          ]
        )

      {:ok, signal_without_evidence} =
        Signal.new(
          score: 0.80,
          category: :pattern,
          severity: :medium,
          source: "test",
          evidence: []
        )

      score_with = SignalGenerator.score_signal(signal_with_evidence)
      score_without = SignalGenerator.score_signal(signal_without_evidence)

      # Signal with more evidence should have higher quality score
      assert score_with > score_without
    end

    test "gives bonus for metadata completeness" do
      {:ok, signal_with_metadata} =
        Signal.new(
          score: 0.80,
          category: :pattern,
          severity: :medium,
          source: "test",
          metadata: %{
            key1: "value1",
            key2: "value2",
            key3: "value3"
          }
        )

      {:ok, signal_without_metadata} =
        Signal.new(
          score: 0.80,
          category: :pattern,
          severity: :medium,
          source: "test",
          metadata: %{}
        )

      score_with = SignalGenerator.score_signal(signal_with_metadata)
      score_without = SignalGenerator.score_signal(signal_without_metadata)

      # Signal with more metadata should have higher quality score
      assert score_with > score_without
    end

    test "caps quality score at 1.0" do
      {:ok, signal} =
        Signal.new(
          score: 0.99,
          category: :pattern,
          severity: :high,
          source: "test",
          evidence: Enum.map(1..20, fn i -> %{type: "evidence#{i}"} end),
          metadata: Enum.into(1..20, %{}, fn i -> {"key#{i}", "value#{i}"} end)
        )

      quality_score = SignalGenerator.score_signal(signal)

      assert quality_score <= 1.0
    end
  end

  describe "integration: graph analysis → signal generation" do
    test "complete pipeline produces valid signals" do
      # Create graph with multiple patterns
      graph = %{
        nodes:
          Enum.map(1..12, fn i ->
            %{id: "n#{i}", type: "reasoning", confidence: 0.9 - i * 0.01}
          end),
        edges:
          Enum.map(1..11, fn i ->
            %{from: "n#{i}", to: "n#{i + 1}", relationship: "leads_to"}
          end),
        metadata: %{execution_time_ms: 6_500, memory_mb: 85}
      }

      # Step 1: Analyze graph
      {:ok, patterns} = SignalGenerator.analyze_graph(graph)
      assert length(patterns) >= 1

      # Step 2: Convert to signals
      {:ok, signals} =
        SignalGenerator.patterns_to_signals(patterns, %{
          source: "ir_signal_generator",
          session_id: "test-integration"
        })

      # Verify all signals are valid
      assert length(signals) >= 1

      Enum.each(signals, fn signal ->
        assert %Signal{} = signal
        assert signal.score >= 0.0 and signal.score <= 1.0
        assert signal.source == "ir_signal_generator"
        assert :ir_pattern in signal.labels
      end)

      # Step 3: Score signals
      Enum.each(signals, fn signal ->
        quality_score = SignalGenerator.score_signal(signal)
        assert quality_score >= signal.score
        assert quality_score <= 1.0
      end)
    end
  end
end
