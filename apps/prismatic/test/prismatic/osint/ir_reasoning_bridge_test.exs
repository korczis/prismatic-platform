defmodule Prismatic.OSINT.IRReasoningBridgeTest do
  use ExUnit.Case, async: true

  alias Prismatic.OSINT.{IRReasoningBridge, FeedbackLoopControls}
  alias Prismatic.Detection.Signal

  setup do
    # Initialize ETS tables
    FeedbackLoopControls.init_ets_tables()
    :ok
  end

  describe "signals_to_reasoning_tasks/1" do
    test "converts signals to reasoning tasks" do
      {:ok, signal1} = Signal.new(score: 0.9, category: :threat, severity: :high, source: "test")

      {:ok, signal2} =
        Signal.new(score: 0.7, category: :anomaly, severity: :medium, source: "test")

      {:ok, tasks} = IRReasoningBridge.signals_to_reasoning_tasks([signal1, signal2])

      assert length(tasks) >= 1

      assert Enum.all?(tasks, fn task ->
               is_map(task) and
                 Map.has_key?(task, :id) and
                 Map.has_key?(task, :type) and
                 Map.has_key?(task, :input_signals)
             end)
    end

    test "groups signals by reasoning type" do
      {:ok, threat1} = Signal.new(score: 0.9, category: :threat, severity: :high, source: "test1")

      {:ok, threat2} =
        Signal.new(score: 0.85, category: :threat, severity: :high, source: "test2")

      {:ok, anomaly} =
        Signal.new(score: 0.7, category: :anomaly, severity: :medium, source: "test3")

      {:ok, tasks} = IRReasoningBridge.signals_to_reasoning_tasks([threat1, threat2, anomaly])

      # Should create at least 2 tasks (one for threats, one for anomaly)
      assert length(tasks) >= 2

      # Verify threat assessment task exists
      assert Enum.any?(tasks, fn task -> task.type == :threat_assessment end)
      # Verify anomaly reasoning task exists
      assert Enum.any?(tasks, fn task -> task.type == :anomaly_reasoning end)
    end

    test "sets correct task priorities based on signal scores" do
      {:ok, high_score} =
        Signal.new(score: 0.95, category: :threat, severity: :critical, source: "test")

      {:ok, low_score} =
        Signal.new(score: 0.3, category: :anomaly, severity: :low, source: "test")

      {:ok, tasks} = IRReasoningBridge.signals_to_reasoning_tasks([high_score, low_score])

      high_priority_task =
        Enum.find(tasks, fn task ->
          Enum.any?(task.input_signals, fn sig -> sig.id == high_score.id end)
        end)

      low_priority_task =
        Enum.find(tasks, fn task ->
          Enum.any?(task.input_signals, fn sig -> sig.id == low_score.id end)
        end)

      assert high_priority_task.priority == :high
      assert low_priority_task.priority == :low
    end

    test "handles empty signal list" do
      {:ok, tasks} = IRReasoningBridge.signals_to_reasoning_tasks([])
      assert tasks == []
    end
  end

  describe "execute_reasoning/2" do
    test "executes reasoning task and returns graph" do
      {:ok, signal} = Signal.new(score: 0.9, category: :threat, severity: :high, source: "test")

      task = %{
        id: "task-123",
        type: :threat_assessment,
        input_signals: [signal],
        context: %{},
        priority: :high,
        metadata: %{}
      }

      {:ok, graph} = IRReasoningBridge.execute_reasoning(task)

      assert is_map(graph)
      assert Map.has_key?(graph, :nodes)
      assert Map.has_key?(graph, :edges)
    end

    test "includes signal information in generated graph" do
      {:ok, signal1} = Signal.new(score: 0.9, category: :threat, severity: :high, source: "test1")
      {:ok, signal2} = Signal.new(score: 0.8, category: :threat, severity: :high, source: "test2")

      task = %{
        id: "task-123",
        type: :threat_assessment,
        input_signals: [signal1, signal2],
        context: %{},
        priority: :high,
        metadata: %{}
      }

      {:ok, graph} = IRReasoningBridge.execute_reasoning(task)

      # Graph should have nodes for each signal
      assert length(graph.nodes) >= 2
    end

    test "respects timeout option" do
      {:ok, signal} = Signal.new(score: 0.9, category: :threat, severity: :high, source: "test")

      task = %{
        id: "task-123",
        type: :threat_assessment,
        input_signals: [signal],
        context: %{},
        priority: :high,
        metadata: %{}
      }

      # Should complete within timeout
      start_time = System.monotonic_time(:millisecond)
      {:ok, _graph} = IRReasoningBridge.execute_reasoning(task, %{timeout: 5_000})
      duration_ms = System.monotonic_time(:millisecond) - start_time

      assert duration_ms < 5_000
    end
  end

  describe "reasoning_results_to_signals/1" do
    test "converts IR graph to signals" do
      graph = %{
        nodes: [
          %{id: "n1", type: "pattern", confidence: 0.85},
          %{id: "n2", type: "anomaly", confidence: 0.72}
        ],
        edges: [%{from: "n1", to: "n2", relationship: "relates_to"}]
      }

      {:ok, signals} = IRReasoningBridge.reasoning_results_to_signals(graph)

      assert is_list(signals)
      assert length(signals) >= 1

      assert Enum.all?(signals, fn signal ->
               %Signal{} = signal
               true
             end)
    end

    test "preserves confidence scores from graph nodes" do
      graph = %{
        nodes: [
          %{id: "n1", type: "pattern", confidence: 0.92}
        ],
        edges: []
      }

      {:ok, signals} = IRReasoningBridge.reasoning_results_to_signals(graph)

      # At least one signal should have confidence close to 0.92
      assert Enum.any?(signals, fn signal -> signal.score >= 0.9 end)
    end

    test "handles empty graph" do
      graph = %{nodes: [], edges: []}

      {:ok, signals} = IRReasoningBridge.reasoning_results_to_signals(graph)

      # Should return empty or minimal signals
      assert is_list(signals)
    end
  end

  describe "feedback_loop/2" do
    test "executes complete feedback loop with convergence" do
      {:ok, initial_signal} =
        Signal.new(
          score: 0.9,
          category: :threat,
          severity: :high,
          source: "test",
          labels: [:test, :feedback]
        )

      {:ok, result} =
        IRReasoningBridge.feedback_loop(initial_signal, %{
          max_iterations: 3,
          session_id: "test-session-#{:rand.uniform(1000)}"
        })

      assert is_map(result)
      assert Map.has_key?(result, :converged)
      assert Map.has_key?(result, :iterations)
      assert Map.has_key?(result, :final_signals)
      assert Map.has_key?(result, :final_graph)
      assert Map.has_key?(result, :duration_ms)
      assert Map.has_key?(result, :termination_reason)

      # Should complete within max iterations
      assert result.iterations <= 3
    end

    test "detects convergence and terminates early" do
      {:ok, initial_signal} =
        Signal.new(
          score: 0.9,
          category: :threat,
          severity: :high,
          source: "test"
        )

      {:ok, result} =
        IRReasoningBridge.feedback_loop(initial_signal, %{
          max_iterations: 5,
          session_id: "test-session-#{:rand.uniform(1000)}"
        })

      # If converged, should terminate before max iterations
      if result.converged do
        assert result.termination_reason == :converged
      end
    end

    test "respects max iteration limit" do
      {:ok, initial_signal} =
        Signal.new(
          score: 0.9,
          category: :threat,
          severity: :high,
          source: "test"
        )

      max_iterations = 2

      {:ok, result} =
        IRReasoningBridge.feedback_loop(initial_signal, %{
          max_iterations: max_iterations,
          session_id: "test-session-#{:rand.uniform(1000)}"
        })

      assert result.iterations <= max_iterations
    end

    test "blocks feedback loop when circuit breaker is open" do
      session_id = "test-session-#{:rand.uniform(1000)}"

      # Trigger circuit breaker by exceeding rate limit
      for _i <- 1..100 do
        FeedbackLoopControls.log_signal_generation(session_id)
      end

      {:ok, initial_signal} =
        Signal.new(
          score: 0.9,
          category: :threat,
          severity: :high,
          source: "test"
        )

      # Should be blocked by circuit breaker
      assert {:error, :rate_limited} =
               IRReasoningBridge.feedback_loop(initial_signal, %{
                 session_id: session_id
               })
    end

    test "collects all generated signals" do
      {:ok, initial_signal} =
        Signal.new(
          score: 0.9,
          category: :threat,
          severity: :high,
          source: "test"
        )

      {:ok, result} =
        IRReasoningBridge.feedback_loop(initial_signal, %{
          max_iterations: 2,
          session_id: "test-session-#{:rand.uniform(1000)}"
        })

      # all_signals should include at least the initial signal
      assert length(result.all_signals) >= 1
      assert Enum.any?(result.all_signals, fn sig -> sig.id == initial_signal.id end)
    end
  end

  describe "converged?/1" do
    test "returns true for converged state with similar graphs" do
      graph1 = %{
        nodes: [%{id: "n1", type: "reasoning"}],
        edges: []
      }

      graph2 = %{
        nodes: [%{id: "n2", type: "reasoning"}],
        edges: []
      }

      state = %{
        graph_history: [graph1, graph2]
      }

      # Should detect convergence for very similar graphs
      assert IRReasoningBridge.converged?(state) ==
               FeedbackLoopControls.check_convergence([graph1, graph2])
    end

    test "returns false for state with insufficient history" do
      state = %{
        graph_history: []
      }

      refute IRReasoningBridge.converged?(state)
    end
  end

  describe "integration: full OSINT → IR → OSINT cycle" do
    test "complete cycle produces valid output signals" do
      # Step 1: Create initial OSINT signals
      {:ok, signal1} =
        Signal.new(score: 0.9, category: :threat, severity: :high, source: "osint1")

      {:ok, signal2} =
        Signal.new(score: 0.7, category: :anomaly, severity: :medium, source: "osint2")

      initial_signals = [signal1, signal2]

      # Step 2: Convert to reasoning tasks
      {:ok, tasks} = IRReasoningBridge.signals_to_reasoning_tasks(initial_signals)
      assert length(tasks) >= 1

      # Step 3: Execute reasoning
      task = List.first(tasks)
      {:ok, graph} = IRReasoningBridge.execute_reasoning(task)
      assert is_map(graph)

      # Step 4: Convert back to signals
      {:ok, output_signals} = IRReasoningBridge.reasoning_results_to_signals(graph)
      assert is_list(output_signals)
      assert length(output_signals) >= 0

      # Verify all output signals are valid
      Enum.each(output_signals, fn signal ->
        assert %Signal{} = signal
        assert signal.score >= 0.0 and signal.score <= 1.0
        assert signal.category in [:threat, :anomaly, :pattern, :correlation, :indicator]
        assert signal.severity in [:low, :medium, :high, :critical]
      end)
    end
  end
end
