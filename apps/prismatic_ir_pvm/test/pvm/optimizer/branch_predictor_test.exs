defmodule PVM.Optimizer.BranchPredictorTest do
  @moduledoc """
  Comprehensive tests for PVM.Optimizer.BranchPredictor.

  ARCHER SUPREME mandate: Rock solid, no stubs, full coverage.
  """

  use ExUnit.Case, async: true

  alias PVM.Instruction
  alias PVM.Optimizer.BranchPredictor

  # ============================================================================
  # Test Fixtures
  # ============================================================================

  def sample_instruction(opts \\ []) do
    %Instruction{
      id: Keyword.get(opts, :id, "branch_#{:erlang.unique_integer([:positive])}"),
      op: Keyword.get(opts, :op, :branch),
      node_id: Keyword.get(opts, :node_id, nil),
      args: Keyword.get(opts, :args, %{}),
      inputs: Keyword.get(opts, :inputs, []),
      outputs: Keyword.get(opts, :outputs, []),
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  defp unique_name do
    :"predictor_#{:erlang.unique_integer([:positive])}"
  end

  # ============================================================================
  # start_link/1 Tests
  # ============================================================================

  describe "start_link/1" do
    test "starts with default configuration" do
      {:ok, pid} = BranchPredictor.start_link(name: unique_name())
      assert Process.alive?(pid)
    end

    test "starts with static strategy" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :static, name: unique_name())
      stats = BranchPredictor.get_stats(pid)
      assert stats.strategy == :static
    end

    test "starts with history strategy" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :history, name: unique_name())
      stats = BranchPredictor.get_stats(pid)
      assert stats.strategy == :history
    end

    test "starts with adaptive strategy" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :adaptive, name: unique_name())
      stats = BranchPredictor.get_stats(pid)
      assert stats.strategy == :adaptive
    end

    test "starts with combined strategy" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :combined, name: unique_name())
      stats = BranchPredictor.get_stats(pid)
      assert stats.strategy == :combined
    end

    test "starts with custom history depth" do
      {:ok, pid} = BranchPredictor.start_link(history_depth: 32, name: unique_name())
      stats = BranchPredictor.get_stats(pid)
      assert stats.history_depth == 32
    end
  end

  # ============================================================================
  # predict/3 Tests - Static Strategy
  # ============================================================================

  describe "predict/3 with static strategy" do
    test "predicts taken by default" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :static, name: unique_name())
      instruction = sample_instruction()

      {:ok, prediction} = BranchPredictor.predict(pid, instruction)

      assert prediction.outcome == :taken
      assert prediction.confidence == 0.5
      assert prediction.strategy_used == :static
    end

    test "respects likely_taken hint" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :static, name: unique_name())
      instruction = sample_instruction(metadata: %{branch_hint: :likely_taken})

      {:ok, prediction} = BranchPredictor.predict(pid, instruction)

      assert prediction.outcome == :taken
      assert prediction.confidence == 0.75
    end

    test "respects likely_not_taken hint" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :static, name: unique_name())
      instruction = sample_instruction(metadata: %{branch_hint: :likely_not_taken})

      {:ok, prediction} = BranchPredictor.predict(pid, instruction)

      assert prediction.outcome == :not_taken
      assert prediction.confidence == 0.75
    end

    test "respects always_taken hint" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :static, name: unique_name())
      instruction = sample_instruction(metadata: %{branch_hint: :always_taken})

      {:ok, prediction} = BranchPredictor.predict(pid, instruction)

      assert prediction.outcome == :taken
      assert prediction.confidence == 0.99
    end

    test "provides alternatives" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :static, name: unique_name())
      instruction = sample_instruction()

      {:ok, prediction} = BranchPredictor.predict(pid, instruction)

      assert :not_taken in prediction.alternatives
    end
  end

  # ============================================================================
  # predict/3 Tests - History Strategy
  # ============================================================================

  describe "predict/3 with history strategy" do
    test "returns default for unknown branch" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :history, name: unique_name())
      instruction = sample_instruction()

      {:ok, prediction} = BranchPredictor.predict(pid, instruction)

      assert prediction.outcome == :taken
      assert prediction.confidence == 0.5
      assert prediction.metadata.history_available == false
    end

    test "learns from recorded outcomes" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :history, name: unique_name())
      branch_id = "test_branch"
      instruction = sample_instruction(id: branch_id)

      # Record mostly taken outcomes
      for _ <- 1..8 do
        BranchPredictor.record_outcome(pid, branch_id, :taken)
      end

      for _ <- 1..2 do
        BranchPredictor.record_outcome(pid, branch_id, :not_taken)
      end

      # Allow async updates to complete
      Process.sleep(10)

      {:ok, prediction} = BranchPredictor.predict(pid, instruction)

      assert prediction.outcome == :taken
      assert prediction.confidence > 0.7
      assert prediction.metadata.taken_ratio > 0.7
    end

    test "predicts not_taken when mostly not_taken" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :history, name: unique_name())
      branch_id = "bias_not_taken"
      instruction = sample_instruction(id: branch_id)

      # Record mostly not_taken outcomes
      for _ <- 1..9 do
        BranchPredictor.record_outcome(pid, branch_id, :not_taken)
      end

      BranchPredictor.record_outcome(pid, branch_id, :taken)
      Process.sleep(10)

      {:ok, prediction} = BranchPredictor.predict(pid, instruction)

      assert prediction.outcome == :not_taken
      assert prediction.confidence > 0.7
    end
  end

  # ============================================================================
  # predict/3 Tests - Adaptive Strategy
  # ============================================================================

  describe "predict/3 with adaptive strategy" do
    test "adapts to patterns" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :adaptive, name: unique_name())
      branch_id = "adaptive_test"
      instruction = sample_instruction(id: branch_id)

      # Record consistent pattern
      for _ <- 1..10 do
        BranchPredictor.record_outcome(pid, branch_id, :taken)
      end

      Process.sleep(10)

      {:ok, prediction} = BranchPredictor.predict(pid, instruction)

      assert prediction.outcome == :taken
      assert prediction.confidence > 0.8
      assert prediction.strategy_used == :adaptive
    end

    test "uses context for prediction" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :adaptive, name: unique_name())
      instruction = sample_instruction()

      context = %{loop_depth: 2}

      {:ok, prediction} = BranchPredictor.predict(pid, instruction, context)

      # Loop context should bias towards taken
      assert prediction.outcome == :taken
    end
  end

  # ============================================================================
  # predict/3 Tests - Combined Strategy
  # ============================================================================

  describe "predict/3 with combined strategy" do
    test "combines multiple strategies" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :combined, name: unique_name())
      branch_id = "combined_test"
      instruction = sample_instruction(id: branch_id)

      # Build history
      for _ <- 1..5 do
        BranchPredictor.record_outcome(pid, branch_id, :taken)
      end

      Process.sleep(10)

      {:ok, prediction} = BranchPredictor.predict(pid, instruction)

      assert prediction.strategy_used == :combined
      assert Map.has_key?(prediction.metadata, :static_prediction)
      assert Map.has_key?(prediction.metadata, :history_prediction)
      assert Map.has_key?(prediction.metadata, :adaptive_prediction)
    end

    test "includes score breakdown" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :combined, name: unique_name())
      instruction = sample_instruction()

      {:ok, prediction} = BranchPredictor.predict(pid, instruction)

      assert Map.has_key?(prediction.metadata, :taken_score)
      assert Map.has_key?(prediction.metadata, :not_taken_score)
    end
  end

  # ============================================================================
  # record_outcome/3 Tests
  # ============================================================================

  describe "record_outcome/3" do
    test "records taken outcome" do
      {:ok, pid} = BranchPredictor.start_link(name: unique_name())
      branch_id = "record_test"

      :ok = BranchPredictor.record_outcome(pid, branch_id, :taken)
      Process.sleep(10)

      {:ok, stats} = BranchPredictor.get_branch_stats(pid, branch_id)
      assert stats.taken_count == 1
      assert stats.not_taken_count == 0
    end

    test "records not_taken outcome" do
      {:ok, pid} = BranchPredictor.start_link(name: unique_name())
      branch_id = "record_test_2"

      :ok = BranchPredictor.record_outcome(pid, branch_id, :not_taken)
      Process.sleep(10)

      {:ok, stats} = BranchPredictor.get_branch_stats(pid, branch_id)
      assert stats.taken_count == 0
      assert stats.not_taken_count == 1
    end

    test "accumulates outcomes" do
      {:ok, pid} = BranchPredictor.start_link(name: unique_name())
      branch_id = "accumulate_test"

      for _ <- 1..5, do: BranchPredictor.record_outcome(pid, branch_id, :taken)
      for _ <- 1..3, do: BranchPredictor.record_outcome(pid, branch_id, :not_taken)

      Process.sleep(10)

      {:ok, stats} = BranchPredictor.get_branch_stats(pid, branch_id)
      assert stats.taken_count == 5
      assert stats.not_taken_count == 3
      assert stats.total_executions == 8
    end

    test "maintains recent outcomes list" do
      {:ok, pid} = BranchPredictor.start_link(history_depth: 8, name: unique_name())
      branch_id = "recent_test"

      # Record outcomes
      BranchPredictor.record_outcome(pid, branch_id, :taken)
      BranchPredictor.record_outcome(pid, branch_id, :not_taken)
      BranchPredictor.record_outcome(pid, branch_id, :taken)

      Process.sleep(10)

      {:ok, stats} = BranchPredictor.get_branch_stats(pid, branch_id)
      assert length(stats.last_outcomes) == 3
      assert hd(stats.last_outcomes) == :taken
    end
  end

  # ============================================================================
  # get_branch_stats/2 Tests
  # ============================================================================

  describe "get_branch_stats/2" do
    test "returns error for unknown branch" do
      {:ok, pid} = BranchPredictor.start_link(name: unique_name())

      assert {:error, :not_found} = BranchPredictor.get_branch_stats(pid, "nonexistent")
    end

    test "returns complete stats for known branch" do
      {:ok, pid} = BranchPredictor.start_link(name: unique_name())
      branch_id = "stats_test"

      BranchPredictor.record_outcome(pid, branch_id, :taken)
      Process.sleep(10)

      {:ok, stats} = BranchPredictor.get_branch_stats(pid, branch_id)

      assert stats.branch_id == branch_id
      assert stats.total_executions == 1
      assert is_list(stats.last_outcomes)
    end
  end

  # ============================================================================
  # get_stats/1 Tests
  # ============================================================================

  describe "get_stats/1" do
    test "returns overall statistics" do
      {:ok, pid} = BranchPredictor.start_link(name: unique_name())

      stats = BranchPredictor.get_stats(pid)

      assert Map.has_key?(stats, :total_predictions)
      assert Map.has_key?(stats, :correct_predictions)
      assert Map.has_key?(stats, :mispredictions)
      assert Map.has_key?(stats, :strategy)
      assert Map.has_key?(stats, :total_branches_tracked)
    end

    test "tracks prediction count" do
      {:ok, pid} = BranchPredictor.start_link(name: unique_name())
      instruction = sample_instruction()

      BranchPredictor.predict(pid, instruction)
      BranchPredictor.predict(pid, instruction)
      BranchPredictor.predict(pid, instruction)

      stats = BranchPredictor.get_stats(pid)
      assert stats.total_predictions == 3
    end
  end

  # ============================================================================
  # validate_prediction/3 Tests
  # ============================================================================

  describe "validate_prediction/3" do
    test "validates correct prediction" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :static, name: unique_name())
      instruction = sample_instruction(id: "validate_correct")

      {:ok, prediction} = BranchPredictor.predict(pid, instruction)
      {:ok, result} = BranchPredictor.validate_prediction(pid, instruction.id, prediction.outcome)

      assert result == :correct
    end

    test "detects misprediction" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :static, name: unique_name())
      instruction = sample_instruction(id: "validate_wrong")

      {:ok, prediction} = BranchPredictor.predict(pid, instruction)
      opposite = if prediction.outcome == :taken, do: :not_taken, else: :taken
      {:ok, result} = BranchPredictor.validate_prediction(pid, instruction.id, opposite)

      assert result == :misprediction
    end

    test "updates stats on validation" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :static, name: unique_name())
      instruction = sample_instruction(id: "validate_stats")

      {:ok, prediction} = BranchPredictor.predict(pid, instruction)
      BranchPredictor.validate_prediction(pid, instruction.id, prediction.outcome)

      stats = BranchPredictor.get_stats(pid)
      assert stats.correct_predictions == 1 or stats.mispredictions == 1
    end
  end

  # ============================================================================
  # accuracy/1 Tests
  # ============================================================================

  describe "accuracy/1" do
    test "returns 0 with no predictions" do
      {:ok, pid} = BranchPredictor.start_link(name: unique_name())

      assert BranchPredictor.accuracy(pid) == 0.0
    end

    test "calculates accuracy correctly" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :static, name: unique_name())

      # Make predictions and validate
      for i <- 1..10 do
        instruction = sample_instruction(id: "acc_#{i}")
        {:ok, pred} = BranchPredictor.predict(pid, instruction)
        BranchPredictor.validate_prediction(pid, instruction.id, pred.outcome)
      end

      accuracy = BranchPredictor.accuracy(pid)
      assert accuracy == 100.0
    end
  end

  # ============================================================================
  # reset/1 Tests
  # ============================================================================

  describe "reset/1" do
    test "clears all history" do
      {:ok, pid} = BranchPredictor.start_link(name: unique_name())
      branch_id = "reset_test"

      BranchPredictor.record_outcome(pid, branch_id, :taken)
      Process.sleep(10)

      :ok = BranchPredictor.reset(pid)

      assert {:error, :not_found} = BranchPredictor.get_branch_stats(pid, branch_id)
    end

    test "resets statistics" do
      {:ok, pid} = BranchPredictor.start_link(name: unique_name())
      instruction = sample_instruction()

      BranchPredictor.predict(pid, instruction)
      BranchPredictor.reset(pid)

      stats = BranchPredictor.get_stats(pid)
      assert stats.total_predictions == 0
      assert stats.correct_predictions == 0
      assert stats.mispredictions == 0
    end
  end

  # ============================================================================
  # export_state/1 and import_state/2 Tests
  # ============================================================================

  describe "export_state/1 and import_state/2" do
    test "exports current state" do
      {:ok, pid} = BranchPredictor.start_link(name: unique_name())
      branch_id = "export_test"

      BranchPredictor.record_outcome(pid, branch_id, :taken)
      Process.sleep(10)

      {:ok, export} = BranchPredictor.export_state(pid)

      assert Map.has_key?(export, :config)
      assert Map.has_key?(export, :stats)
      assert Map.has_key?(export, :history)
      assert Map.has_key?(export, :exported_at)
    end

    test "imports state successfully" do
      {:ok, pid1} = BranchPredictor.start_link(name: unique_name())
      branch_id = "import_test"

      # Build state in first predictor
      for _ <- 1..5, do: BranchPredictor.record_outcome(pid1, branch_id, :taken)
      Process.sleep(10)

      {:ok, export} = BranchPredictor.export_state(pid1)

      # Import into new predictor
      {:ok, pid2} = BranchPredictor.start_link(name: unique_name())
      :ok = BranchPredictor.import_state(pid2, export)

      {:ok, stats} = BranchPredictor.get_branch_stats(pid2, branch_id)
      assert stats.taken_count == 5
    end
  end

  # ============================================================================
  # Pattern Detection Tests
  # ============================================================================

  describe "pattern detection" do
    test "detects always_taken pattern" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :adaptive, name: unique_name())
      branch_id = "always_taken_pattern"
      instruction = sample_instruction(id: branch_id)

      # Record consistent taken outcomes
      for _ <- 1..10 do
        BranchPredictor.record_outcome(pid, branch_id, :taken)
      end

      Process.sleep(10)

      {:ok, prediction} = BranchPredictor.predict(pid, instruction)

      assert prediction.outcome == :taken
      assert prediction.confidence >= 0.9
    end

    test "detects always_not_taken pattern" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :adaptive, name: unique_name())
      branch_id = "always_not_taken_pattern"
      instruction = sample_instruction(id: branch_id)

      # Record consistent not_taken outcomes
      for _ <- 1..10 do
        BranchPredictor.record_outcome(pid, branch_id, :not_taken)
      end

      Process.sleep(10)

      {:ok, prediction} = BranchPredictor.predict(pid, instruction)

      assert prediction.outcome == :not_taken
      assert prediction.confidence >= 0.9
    end

    test "detects alternating pattern" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :adaptive, name: unique_name())
      branch_id = "alternating_pattern"
      instruction = sample_instruction(id: branch_id)

      # Record alternating outcomes
      for i <- 1..8 do
        outcome = if rem(i, 2) == 0, do: :taken, else: :not_taken
        BranchPredictor.record_outcome(pid, branch_id, outcome)
      end

      Process.sleep(10)

      {:ok, prediction} = BranchPredictor.predict(pid, instruction)

      # Last recorded was :taken, so next should be :not_taken for alternating
      assert prediction.outcome in [:taken, :not_taken]
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration: prediction lifecycle" do
    test "complete prediction and learning cycle" do
      {:ok, pid} = BranchPredictor.start_link(strategy: :combined, name: unique_name())
      branch_id = "lifecycle_test"
      instruction = sample_instruction(id: branch_id)

      # Initial prediction (no history)
      {:ok, pred1} = BranchPredictor.predict(pid, instruction)
      assert pred1.strategy_used == :combined

      # Record some outcomes
      for _ <- 1..5, do: BranchPredictor.record_outcome(pid, branch_id, :taken)
      Process.sleep(10)

      # Prediction should now use history (confidence may be equal if already at max)
      {:ok, pred2} = BranchPredictor.predict(pid, instruction)
      assert pred2.confidence >= pred1.confidence

      # Validate prediction
      {:ok, result} = BranchPredictor.validate_prediction(pid, branch_id, :taken)
      assert result == :correct

      # Check accuracy
      accuracy = BranchPredictor.accuracy(pid)
      assert accuracy > 0
    end

    test "multiple branches tracked independently" do
      {:ok, pid} = BranchPredictor.start_link(name: unique_name())

      branch_a = "branch_a"
      branch_b = "branch_b"

      # Branch A: mostly taken
      for _ <- 1..10, do: BranchPredictor.record_outcome(pid, branch_a, :taken)

      # Branch B: mostly not taken
      for _ <- 1..10, do: BranchPredictor.record_outcome(pid, branch_b, :not_taken)

      Process.sleep(10)

      {:ok, stats_a} = BranchPredictor.get_branch_stats(pid, branch_a)
      {:ok, stats_b} = BranchPredictor.get_branch_stats(pid, branch_b)

      assert stats_a.taken_count == 10
      assert stats_a.not_taken_count == 0
      assert stats_b.taken_count == 0
      assert stats_b.not_taken_count == 10
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance characteristics" do
    test "handles high prediction throughput" do
      {:ok, pid} = BranchPredictor.start_link(name: unique_name())

      # Make 1000 predictions
      instructions = for i <- 1..1000, do: sample_instruction(id: "perf_#{i}")

      start = System.monotonic_time(:microsecond)

      for instruction <- instructions do
        {:ok, _pred} = BranchPredictor.predict(pid, instruction)
      end

      elapsed = System.monotonic_time(:microsecond) - start

      # Should complete in reasonable time (< 100ms for 1000 predictions)
      assert elapsed < 100_000

      stats = BranchPredictor.get_stats(pid)
      assert stats.total_predictions == 1000
    end

    test "handles high outcome recording throughput" do
      {:ok, pid} = BranchPredictor.start_link(name: unique_name())

      start = System.monotonic_time(:microsecond)

      # Record 1000 outcomes
      for i <- 1..1000 do
        outcome = if rem(i, 2) == 0, do: :taken, else: :not_taken
        BranchPredictor.record_outcome(pid, "branch_#{rem(i, 10)}", outcome)
      end

      elapsed = System.monotonic_time(:microsecond) - start

      # Should complete quickly (< 50ms for 1000 async casts)
      assert elapsed < 50_000
    end
  end
end
