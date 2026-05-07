defmodule Prismatic.OSINT.FeedbackLoopControlsTest do
  use ExUnit.Case, async: true

  alias Prismatic.Detection.Signal
  alias Prismatic.OSINT.FeedbackLoopControls

  setup do
    # Initialize ETS tables before each test
    FeedbackLoopControls.init_ets_tables()
    :ok
  end

  describe "check_circuit_breaker/1" do
    test "allows operation when circuit is closed and within limit" do
      session_id = "test-session-#{:rand.uniform(1000)}"

      assert :ok = FeedbackLoopControls.check_circuit_breaker(session_id)
    end

    test "blocks operation after exceeding rate limit" do
      session_id = "test-session-#{:rand.uniform(1000)}"

      # Generate 100 signals to hit rate limit
      for _i <- 1..100 do
        FeedbackLoopControls.log_signal_generation(session_id)
      end

      # Circuit should now be open
      assert {:error, :rate_limited} = FeedbackLoopControls.check_circuit_breaker(session_id)
    end

    test "circuit breaker resets after timeout" do
      session_id = "test-session-#{:rand.uniform(1000)}"

      # Force circuit open by logging many signals with old timestamp
      old_timestamp = DateTime.add(DateTime.utc_now(), -360, :second)

      for _i <- 1..100 do
        FeedbackLoopControls.log_signal_generation(session_id, old_timestamp)
      end

      # Circuit should allow operation after timeout
      assert :ok = FeedbackLoopControls.check_circuit_breaker(session_id)
    end
  end

  describe "detect_infinite_loop/1" do
    test "returns false for normal execution within iteration limit" do
      state = %{
        iteration: 3,
        signal_history: [[], [], []],
        graph_history: [%{}, %{}, %{}],
        started_at: DateTime.utc_now(),
        last_progress: DateTime.utc_now()
      }

      refute FeedbackLoopControls.detect_infinite_loop(state)
    end

    test "returns true when max iterations exceeded" do
      state = %{
        iteration: 6,
        signal_history: [[], [], [], [], [], []],
        graph_history: [%{}, %{}, %{}, %{}, %{}, %{}],
        started_at: DateTime.utc_now(),
        last_progress: DateTime.utc_now()
      }

      assert FeedbackLoopControls.detect_infinite_loop(state)
    end

    test "detects stalled execution with identical signals" do
      {:ok, signal1} = Signal.new(score: 0.9, category: :threat, severity: :high, source: "test")

      {:ok, signal2} =
        Signal.new(score: 0.8, category: :anomaly, severity: :medium, source: "test")

      same_signals = [signal1, signal2]
      graph1 = %{nodes: [%{id: "n1"}], edges: []}

      state = %{
        iteration: 2,
        signal_history: [same_signals, same_signals],
        graph_history: [graph1, graph1],
        started_at: DateTime.utc_now(),
        last_progress: DateTime.utc_now()
      }

      assert FeedbackLoopControls.detect_infinite_loop(state)
    end

    test "detects repeating patterns in signal history" do
      {:ok, signal1} = Signal.new(score: 0.9, category: :threat, severity: :high, source: "test")

      {:ok, signal2} =
        Signal.new(score: 0.8, category: :anomaly, severity: :medium, source: "test")

      {:ok, signal3} = Signal.new(score: 0.7, category: :pattern, severity: :low, source: "test")

      # Pattern: [signal1] -> [signal2] -> [signal1] (repeating)
      signals_a = [signal1]
      signals_b = [signal2]
      # Same as first iteration
      signals_c = [signal1]

      state = %{
        iteration: 3,
        signal_history: [signals_c, signals_b, signals_a],
        graph_history: [%{}, %{}, %{}],
        started_at: DateTime.utc_now(),
        last_progress: DateTime.utc_now()
      }

      assert FeedbackLoopControls.detect_infinite_loop(state)
    end
  end

  describe "check_convergence/1" do
    test "returns false for empty graph history" do
      refute FeedbackLoopControls.check_convergence([])
    end

    test "returns false for single graph" do
      graph = %{nodes: [%{id: "n1", type: "reasoning"}], edges: []}
      refute FeedbackLoopControls.check_convergence([graph])
    end

    test "returns true when graphs are highly similar" do
      # Create two very similar graphs
      graph1 = %{
        nodes: [
          %{id: "n1", type: "reasoning", confidence: 0.9},
          %{id: "n2", type: "analysis", confidence: 0.85}
        ],
        edges: [%{from: "n1", to: "n2", relationship: "supports"}]
      }

      graph2 = %{
        nodes: [
          %{id: "n3", type: "reasoning", confidence: 0.88},
          %{id: "n4", type: "analysis", confidence: 0.87}
        ],
        edges: [%{from: "n3", to: "n4", relationship: "supports"}]
      }

      assert FeedbackLoopControls.check_convergence([graph1, graph2])
    end

    test "returns false when graphs are dissimilar" do
      graph1 = %{
        nodes: [%{id: "n1", type: "reasoning"}],
        edges: []
      }

      graph2 = %{
        nodes: [
          %{id: "n2", type: "analysis"},
          %{id: "n3", type: "evaluation"},
          %{id: "n4", type: "synthesis"}
        ],
        edges: [
          %{from: "n2", to: "n3", relationship: "leads_to"},
          %{from: "n3", to: "n4", relationship: "results_in"}
        ]
      }

      refute FeedbackLoopControls.check_convergence([graph1, graph2])
    end
  end

  describe "deduplicate_signals/1" do
    test "removes exact duplicate signals" do
      {:ok, signal1} = Signal.new(score: 0.9, category: :threat, severity: :high, source: "test")

      {:ok, signal2} =
        Signal.new(score: 0.8, category: :anomaly, severity: :medium, source: "test2")

      # signal1 duplicated
      signals = [signal1, signal2, signal1]
      unique = FeedbackLoopControls.deduplicate_signals(signals)

      assert length(unique) == 2
      assert Enum.member?(unique, signal1)
      assert Enum.member?(unique, signal2)
    end

    test "keeps signals with same properties but different IDs as duplicates" do
      {:ok, signal1} = Signal.new(score: 0.9, category: :threat, severity: :high, source: "test")
      {:ok, signal2} = Signal.new(score: 0.9, category: :threat, severity: :high, source: "test")

      # Different IDs but same properties
      refute signal1.id == signal2.id

      signals = [signal1, signal2]
      unique = FeedbackLoopControls.deduplicate_signals(signals)

      # Both should be kept since they have different IDs
      assert length(unique) == 2
    end

    test "handles empty signal list" do
      assert [] = FeedbackLoopControls.deduplicate_signals([])
    end
  end

  describe "check_depth_limit/1" do
    test "allows depths within limit" do
      assert :ok = FeedbackLoopControls.check_depth_limit(0)
      assert :ok = FeedbackLoopControls.check_depth_limit(3)
      assert :ok = FeedbackLoopControls.check_depth_limit(5)
    end

    test "blocks depths exceeding limit" do
      assert {:error, :depth_exceeded} = FeedbackLoopControls.check_depth_limit(6)
      assert {:error, :depth_exceeded} = FeedbackLoopControls.check_depth_limit(10)
    end
  end

  describe "log_signal_generation/1" do
    test "logs signal generation with timestamp" do
      session_id = "test-session-#{:rand.uniform(1000)}"

      assert :ok = FeedbackLoopControls.log_signal_generation(session_id)

      # Verify signal was logged (check ETS directly)
      assert [{^session_id, timestamps}] = :ets.lookup(:feedback_loop_signal_log, session_id)
      assert length(timestamps) == 1
    end

    test "maintains sliding window of signals" do
      session_id = "test-session-#{:rand.uniform(1000)}"

      # Log multiple signals
      for _i <- 1..10 do
        FeedbackLoopControls.log_signal_generation(session_id)
      end

      # Verify all signals logged
      [{^session_id, timestamps}] = :ets.lookup(:feedback_loop_signal_log, session_id)
      assert length(timestamps) == 10
    end

    test "removes old timestamps outside window" do
      session_id = "test-session-#{:rand.uniform(1000)}"

      # Log signals with old timestamps
      old_timestamp = DateTime.add(DateTime.utc_now(), -120, :second)

      for _i <- 1..5 do
        FeedbackLoopControls.log_signal_generation(session_id, old_timestamp)
      end

      # Log recent signal
      FeedbackLoopControls.log_signal_generation(session_id, DateTime.utc_now())

      # Old timestamps should be filtered out
      [{^session_id, timestamps}] = :ets.lookup(:feedback_loop_signal_log, session_id)
      assert length(timestamps) == 1
    end
  end

  describe "init_ets_tables/1" do
    test "initializes circuit breaker table" do
      FeedbackLoopControls.init_ets_tables()
      assert :ets.whereis(:feedback_loop_circuits) != :undefined
    end

    test "initializes signal log table" do
      FeedbackLoopControls.init_ets_tables()
      assert :ets.whereis(:feedback_loop_signal_log) != :undefined
    end

    test "is idempotent" do
      FeedbackLoopControls.init_ets_tables()
      FeedbackLoopControls.init_ets_tables()
      FeedbackLoopControls.init_ets_tables()

      # Should not crash on multiple calls
      assert :ets.whereis(:feedback_loop_circuits) != :undefined
      assert :ets.whereis(:feedback_loop_signal_log) != :undefined
    end
  end
end
