defmodule PVM.Optimizer.EarlyTerminatorTest do
  @moduledoc """
  Comprehensive tests for PVM.Optimizer.EarlyTerminator.

  ARCHER SUPREME mandate: Rock solid, no stubs, full coverage.
  """

  use ExUnit.Case, async: true

  alias PVM.Optimizer.BranchPredictor
  alias PVM.Optimizer.EarlyTerminator
  alias PVM.Scheduler.CostBudget

  # ============================================================================
  # Test Fixtures
  # ============================================================================

  def sample_context(opts \\ []) do
    %{
      session_id: Keyword.get(opts, :session_id, "session_#{:erlang.unique_integer([:positive])}"),
      instruction_id: Keyword.get(opts, :instruction_id, nil),
      branch_id: Keyword.get(opts, :branch_id, nil),
      cost_budget: Keyword.get(opts, :cost_budget, nil),
      start_time: Keyword.get(opts, :start_time, DateTime.utc_now()),
      error_count: Keyword.get(opts, :error_count, 0),
      total_instructions: Keyword.get(opts, :total_instructions, 100)
    }
  end

  defp unique_name do
    :"terminator_#{:erlang.unique_integer([:positive])}"
  end

  defp predictor_name do
    :"predictor_#{:erlang.unique_integer([:positive])}"
  end

  # ============================================================================
  # start_link/1 Tests
  # ============================================================================

  describe "start_link/1" do
    test "starts with default configuration" do
      {:ok, pid} = EarlyTerminator.start_link(name: unique_name())
      assert Process.alive?(pid)
    end

    test "starts with strict policy" do
      {:ok, pid} = EarlyTerminator.start_link(policy: :strict, name: unique_name())
      stats = EarlyTerminator.get_stats(pid)
      assert stats.policy == :strict
    end

    test "starts with lenient policy" do
      {:ok, pid} = EarlyTerminator.start_link(policy: :lenient, name: unique_name())
      stats = EarlyTerminator.get_stats(pid)
      assert stats.policy == :lenient
    end

    test "starts with adaptive policy" do
      {:ok, pid} = EarlyTerminator.start_link(policy: :adaptive, name: unique_name())
      stats = EarlyTerminator.get_stats(pid)
      assert stats.policy == :adaptive
    end

    test "starts with manual policy" do
      {:ok, pid} = EarlyTerminator.start_link(policy: :manual, name: unique_name())
      stats = EarlyTerminator.get_stats(pid)
      assert stats.policy == :manual
    end

    test "starts with custom thresholds" do
      {:ok, pid} =
        EarlyTerminator.start_link(
          thresholds: %{min_confidence: 0.5, max_error_rate: 0.2},
          name: unique_name()
        )

      thresholds = EarlyTerminator.get_thresholds(pid)
      assert thresholds.min_confidence == 0.5
      assert thresholds.max_error_rate == 0.2
    end
  end

  # ============================================================================
  # check_continuation/2 Tests - Basic
  # ============================================================================

  describe "check_continuation/2 basic" do
    test "continues for normal context" do
      {:ok, pid} = EarlyTerminator.start_link(name: unique_name())
      context = sample_context()

      {:continue, _} = EarlyTerminator.check_continuation(pid, context)
    end

    test "increments check count" do
      {:ok, pid} = EarlyTerminator.start_link(name: unique_name())
      context = sample_context()

      EarlyTerminator.check_continuation(pid, context)
      EarlyTerminator.check_continuation(pid, context)
      EarlyTerminator.check_continuation(pid, context)

      stats = EarlyTerminator.get_stats(pid)
      assert stats.total_checks == 3
    end
  end

  # ============================================================================
  # check_continuation/2 Tests - Timeout
  # ============================================================================

  describe "check_continuation/2 timeout" do
    test "continues when within timeout" do
      {:ok, pid} =
        EarlyTerminator.start_link(
          thresholds: %{timeout_ms: 60_000},
          name: unique_name()
        )

      context = sample_context()

      {:continue, _} = EarlyTerminator.check_continuation(pid, context)
    end

    test "terminates when timeout exceeded" do
      {:ok, pid} =
        EarlyTerminator.start_link(
          policy: :strict,
          thresholds: %{timeout_ms: 1},
          name: unique_name()
        )

      # Create context with start time in the past
      past_time = DateTime.add(DateTime.utc_now(), -1, :second)
      context = sample_context(start_time: past_time)

      Process.sleep(5)

      {:terminate, :timeout, _checkpoint} = EarlyTerminator.check_continuation(pid, context)
    end

    test "unlimited timeout never terminates" do
      {:ok, pid} =
        EarlyTerminator.start_link(
          thresholds: %{timeout_ms: :unlimited},
          name: unique_name()
        )

      past_time = DateTime.add(DateTime.utc_now(), -3600, :second)
      context = sample_context(start_time: past_time)

      {:continue, _} = EarlyTerminator.check_continuation(pid, context)
    end
  end

  # ============================================================================
  # check_continuation/2 Tests - Budget
  # ============================================================================

  describe "check_continuation/2 budget" do
    test "continues when budget has remaining capacity" do
      {:ok, budget} = CostBudget.new(%{financial_usd: 10.0, time_limit_ms: 60_000})
      {:ok, pid} = EarlyTerminator.start_link(policy: :strict, name: unique_name())
      context = sample_context(cost_budget: budget)

      {:continue, _} = EarlyTerminator.check_continuation(pid, context)
    end

    test "terminates when financial budget exhausted" do
      {:ok, budget} = CostBudget.new(%{financial_usd: 10.0})

      # Spend almost all budget
      {:ok, spent_budget} = CostBudget.record_cost(budget, %{financial_usd: 9.6})

      {:ok, pid} =
        EarlyTerminator.start_link(
          policy: :strict,
          thresholds: %{budget_margin: 0.05},
          name: unique_name()
        )

      context = sample_context(cost_budget: spent_budget)

      {:terminate, :budget_exhausted, _} = EarlyTerminator.check_continuation(pid, context)
    end

    test "terminates when compute budget exhausted" do
      {:ok, budget} = CostBudget.new(%{compute_units: 100})

      # Spend almost all budget
      {:ok, spent_budget} = CostBudget.record_cost(budget, %{compute_units: 96})

      {:ok, pid} =
        EarlyTerminator.start_link(
          policy: :strict,
          thresholds: %{budget_margin: 0.05},
          name: unique_name()
        )

      context = sample_context(cost_budget: spent_budget)

      {:terminate, :budget_exhausted, _} = EarlyTerminator.check_continuation(pid, context)
    end

    test "continues when no budget set" do
      {:ok, pid} = EarlyTerminator.start_link(name: unique_name())
      context = sample_context(cost_budget: nil)

      {:continue, _} = EarlyTerminator.check_continuation(pid, context)
    end
  end

  # ============================================================================
  # check_continuation/2 Tests - Error Rate
  # ============================================================================

  describe "check_continuation/2 error rate" do
    test "continues when error rate is low" do
      {:ok, pid} =
        EarlyTerminator.start_link(
          policy: :strict,
          thresholds: %{max_error_rate: 0.1},
          name: unique_name()
        )

      context = sample_context(error_count: 5, total_instructions: 100)

      {:continue, _} = EarlyTerminator.check_continuation(pid, context)
    end

    test "terminates when error rate exceeds threshold" do
      {:ok, pid} =
        EarlyTerminator.start_link(
          policy: :strict,
          thresholds: %{max_error_rate: 0.1},
          name: unique_name()
        )

      context = sample_context(error_count: 15, total_instructions: 100)

      {:terminate, :error_threshold, _} = EarlyTerminator.check_continuation(pid, context)
    end

    test "handles zero total instructions" do
      {:ok, pid} = EarlyTerminator.start_link(name: unique_name())
      context = sample_context(error_count: 0, total_instructions: 0)

      {:continue, _} = EarlyTerminator.check_continuation(pid, context)
    end
  end

  # ============================================================================
  # check_continuation/2 Tests - Branch Confidence
  # ============================================================================

  describe "check_continuation/2 branch confidence" do
    test "continues when no predictor configured" do
      {:ok, pid} = EarlyTerminator.start_link(predictor: nil, name: unique_name())
      context = sample_context(branch_id: "test_branch")

      {:continue, _} = EarlyTerminator.check_continuation(pid, context)
    end

    test "continues when no branch_id in context" do
      {:ok, pred} = BranchPredictor.start_link(name: predictor_name())
      {:ok, pid} = EarlyTerminator.start_link(predictor: pred, name: unique_name())
      context = sample_context(branch_id: nil)

      {:continue, _} = EarlyTerminator.check_continuation(pid, context)
    end

    test "continues when branch has insufficient history" do
      {:ok, pred} = BranchPredictor.start_link(name: predictor_name())
      {:ok, pid} = EarlyTerminator.start_link(predictor: pred, name: unique_name())

      branch_id = "low_history_branch"

      # Only 2 outcomes (not enough for decision)
      BranchPredictor.record_outcome(pred, branch_id, :taken)
      BranchPredictor.record_outcome(pred, branch_id, :not_taken)

      Process.sleep(10)

      context = sample_context(branch_id: branch_id)

      {:continue, _} = EarlyTerminator.check_continuation(pid, context)
    end

    test "terminates on low confidence with strict policy" do
      {:ok, pred} = BranchPredictor.start_link(name: predictor_name())

      {:ok, pid} =
        EarlyTerminator.start_link(
          policy: :strict,
          predictor: pred,
          thresholds: %{min_confidence: 0.7},
          name: unique_name()
        )

      branch_id = "low_conf_branch"

      # Create 50/50 split (low confidence)
      for _ <- 1..5, do: BranchPredictor.record_outcome(pred, branch_id, :taken)
      for _ <- 1..5, do: BranchPredictor.record_outcome(pred, branch_id, :not_taken)

      Process.sleep(10)

      context = sample_context(branch_id: branch_id)

      {:terminate, :low_confidence, _} = EarlyTerminator.check_continuation(pid, context)
    end
  end

  # ============================================================================
  # request_termination/3 Tests
  # ============================================================================

  describe "request_termination/3" do
    test "pending termination is honored" do
      {:ok, pid} = EarlyTerminator.start_link(name: unique_name())
      session_id = "term_session"

      EarlyTerminator.request_termination(pid, session_id, :explicit_request)

      context = sample_context(session_id: session_id)

      {:terminate, :explicit_request, _} = EarlyTerminator.check_continuation(pid, context)
    end

    test "different sessions are independent" do
      {:ok, pid} = EarlyTerminator.start_link(name: unique_name())

      EarlyTerminator.request_termination(pid, "session_a", :explicit_request)

      context_a = sample_context(session_id: "session_a")
      context_b = sample_context(session_id: "session_b")

      {:terminate, _, _} = EarlyTerminator.check_continuation(pid, context_a)
      {:continue, _} = EarlyTerminator.check_continuation(pid, context_b)
    end
  end

  # ============================================================================
  # cancel_termination/2 Tests
  # ============================================================================

  describe "cancel_termination/2" do
    test "cancels pending termination" do
      {:ok, pid} = EarlyTerminator.start_link(name: unique_name())
      session_id = "cancel_session"

      EarlyTerminator.request_termination(pid, session_id, :explicit_request)
      :ok = EarlyTerminator.cancel_termination(pid, session_id)

      context = sample_context(session_id: session_id)
      {:continue, _} = EarlyTerminator.check_continuation(pid, context)
    end

    test "returns error for non-existent session" do
      {:ok, pid} = EarlyTerminator.start_link(name: unique_name())

      assert {:error, :not_found} = EarlyTerminator.cancel_termination(pid, "nonexistent")
    end
  end

  # ============================================================================
  # Policy Tests
  # ============================================================================

  describe "policy behavior" do
    test "strict policy terminates immediately" do
      {:ok, pid} =
        EarlyTerminator.start_link(
          policy: :strict,
          thresholds: %{max_error_rate: 0.1},
          name: unique_name()
        )

      context = sample_context(error_count: 20, total_instructions: 100)

      {:terminate, :error_threshold, _} = EarlyTerminator.check_continuation(pid, context)
    end

    test "lenient policy may checkpoint on soft failures" do
      {:ok, pred} = BranchPredictor.start_link(name: predictor_name())

      {:ok, pid} =
        EarlyTerminator.start_link(
          policy: :lenient,
          predictor: pred,
          thresholds: %{min_confidence: 0.7},
          name: unique_name()
        )

      branch_id = "lenient_branch"

      # Create 50/50 split
      for _ <- 1..5, do: BranchPredictor.record_outcome(pred, branch_id, :taken)
      for _ <- 1..5, do: BranchPredictor.record_outcome(pred, branch_id, :not_taken)

      Process.sleep(10)

      context = sample_context(branch_id: branch_id)
      result = EarlyTerminator.check_continuation(pid, context)

      # Lenient mode should checkpoint_and_continue for low confidence
      assert match?({:checkpoint_and_continue, _}, result)
    end

    test "manual policy only terminates on explicit request" do
      {:ok, pid} =
        EarlyTerminator.start_link(
          policy: :manual,
          thresholds: %{max_error_rate: 0.1},
          name: unique_name()
        )

      context = sample_context(error_count: 50, total_instructions: 100)
      result = EarlyTerminator.check_continuation(pid, context)

      # Manual mode should checkpoint_and_continue even for high error rate
      assert match?({:checkpoint_and_continue, _}, result)
    end
  end

  # ============================================================================
  # report_outcome/3 Tests
  # ============================================================================

  describe "report_outcome/3" do
    test "tracks correct outcomes" do
      {:ok, pid} = EarlyTerminator.start_link(name: unique_name())

      for i <- 1..5 do
        EarlyTerminator.report_outcome(pid, "session_#{i}", :correct)
      end

      stats = EarlyTerminator.get_stats(pid)
      assert stats.adaptation_accuracy == 1.0
    end

    test "tracks incorrect outcomes" do
      {:ok, pid} = EarlyTerminator.start_link(name: unique_name())

      for i <- 1..5 do
        EarlyTerminator.report_outcome(pid, "session_#{i}", :incorrect)
      end

      stats = EarlyTerminator.get_stats(pid)
      assert stats.adaptation_accuracy == 0.0
    end

    test "calculates mixed accuracy" do
      {:ok, pid} = EarlyTerminator.start_link(name: unique_name())

      for i <- 1..3 do
        EarlyTerminator.report_outcome(pid, "correct_#{i}", :correct)
      end

      for i <- 1..1 do
        EarlyTerminator.report_outcome(pid, "incorrect_#{i}", :incorrect)
      end

      stats = EarlyTerminator.get_stats(pid)
      assert stats.adaptation_accuracy == 0.75
    end
  end

  # ============================================================================
  # update_thresholds/2 Tests
  # ============================================================================

  describe "update_thresholds/2" do
    test "updates specific thresholds" do
      {:ok, pid} = EarlyTerminator.start_link(name: unique_name())

      :ok = EarlyTerminator.update_thresholds(pid, %{min_confidence: 0.8})

      thresholds = EarlyTerminator.get_thresholds(pid)
      assert thresholds.min_confidence == 0.8
    end

    test "preserves other thresholds" do
      {:ok, pid} = EarlyTerminator.start_link(name: unique_name())

      original = EarlyTerminator.get_thresholds(pid)
      :ok = EarlyTerminator.update_thresholds(pid, %{min_confidence: 0.8})

      thresholds = EarlyTerminator.get_thresholds(pid)
      assert thresholds.max_error_rate == original.max_error_rate
      assert thresholds.budget_margin == original.budget_margin
    end
  end

  # ============================================================================
  # get_stats/1 Tests
  # ============================================================================

  describe "get_stats/1" do
    test "returns complete statistics" do
      {:ok, pid} = EarlyTerminator.start_link(name: unique_name())

      stats = EarlyTerminator.get_stats(pid)

      assert Map.has_key?(stats, :total_checks)
      assert Map.has_key?(stats, :terminations)
      assert Map.has_key?(stats, :by_reason)
      assert Map.has_key?(stats, :policy)
      assert Map.has_key?(stats, :pending_count)
      assert Map.has_key?(stats, :adaptation_accuracy)
    end

    test "tracks terminations by reason" do
      {:ok, pid} =
        EarlyTerminator.start_link(
          policy: :strict,
          thresholds: %{timeout_ms: 1},
          name: unique_name()
        )

      past_time = DateTime.add(DateTime.utc_now(), -1, :second)
      context = sample_context(start_time: past_time)

      Process.sleep(5)
      EarlyTerminator.check_continuation(pid, context)

      stats = EarlyTerminator.get_stats(pid)
      assert stats.by_reason[:timeout] == 1
    end
  end

  # ============================================================================
  # reset/1 Tests
  # ============================================================================

  describe "reset/1" do
    test "clears all statistics" do
      {:ok, pid} =
        EarlyTerminator.start_link(
          policy: :strict,
          thresholds: %{max_error_rate: 0.05},
          name: unique_name()
        )

      context = sample_context(error_count: 10, total_instructions: 100)
      EarlyTerminator.check_continuation(pid, context)

      :ok = EarlyTerminator.reset(pid)

      stats = EarlyTerminator.get_stats(pid)
      assert stats.total_checks == 0
      assert stats.terminations == 0
    end

    test "clears pending terminations" do
      {:ok, pid} = EarlyTerminator.start_link(name: unique_name())

      EarlyTerminator.request_termination(pid, "session_1", :explicit_request)
      :ok = EarlyTerminator.reset(pid)

      stats = EarlyTerminator.get_stats(pid)
      assert stats.pending_count == 0
    end
  end

  # ============================================================================
  # Checkpoint Tests
  # ============================================================================

  describe "checkpoint generation" do
    test "generates checkpoint on termination when enabled" do
      {:ok, pid} =
        EarlyTerminator.start_link(
          policy: :strict,
          checkpoint_on_terminate: true,
          thresholds: %{max_error_rate: 0.05},
          name: unique_name()
        )

      context = sample_context(error_count: 10, total_instructions: 100)

      {:terminate, _, checkpoint_id} = EarlyTerminator.check_continuation(pid, context)

      assert is_binary(checkpoint_id)
      assert String.starts_with?(checkpoint_id, "checkpoint_")
    end

    test "returns nil checkpoint when disabled" do
      {:ok, pid} =
        EarlyTerminator.start_link(
          policy: :strict,
          checkpoint_on_terminate: false,
          thresholds: %{max_error_rate: 0.05},
          name: unique_name()
        )

      context = sample_context(error_count: 10, total_instructions: 100)

      {:terminate, _, checkpoint_id} = EarlyTerminator.check_continuation(pid, context)

      assert is_nil(checkpoint_id)
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration: full termination workflow" do
    test "complete termination lifecycle" do
      {:ok, pred} = BranchPredictor.start_link(name: predictor_name())

      {:ok, pid} =
        EarlyTerminator.start_link(
          policy: :adaptive,
          predictor: pred,
          thresholds: %{
            timeout_ms: 60_000,
            max_error_rate: 0.1,
            min_confidence: 0.6
          },
          name: unique_name()
        )

      session_id = "lifecycle_session"

      # Initial check - should continue
      context1 = sample_context(session_id: session_id, error_count: 0)
      {:continue, _} = EarlyTerminator.check_continuation(pid, context1)

      # Check with some errors - should continue
      context2 = sample_context(session_id: session_id, error_count: 5)
      {:continue, _} = EarlyTerminator.check_continuation(pid, context2)

      # Check with high errors - should terminate
      context3 = sample_context(session_id: session_id, error_count: 15)
      {:terminate, :error_threshold, checkpoint} =
        EarlyTerminator.check_continuation(pid, context3)

      assert is_binary(checkpoint)

      # Report outcome
      EarlyTerminator.report_outcome(pid, session_id, :correct)

      # Verify stats
      stats = EarlyTerminator.get_stats(pid)
      assert stats.total_checks == 3
      assert stats.terminations == 1
      assert stats.by_reason[:error_threshold] == 1
    end

    test "adaptive threshold adjustment" do
      {:ok, pid} =
        EarlyTerminator.start_link(
          policy: :adaptive,
          thresholds: %{min_confidence: 0.3, max_error_rate: 0.1},
          name: unique_name()
        )

      original_thresholds = EarlyTerminator.get_thresholds(pid)

      # Report many incorrect outcomes
      for i <- 1..15 do
        EarlyTerminator.report_outcome(pid, "session_#{i}", :incorrect)
      end

      new_thresholds = EarlyTerminator.get_thresholds(pid)

      # Thresholds should relax due to false positives
      assert new_thresholds.min_confidence <= original_thresholds.min_confidence
      assert new_thresholds.max_error_rate >= original_thresholds.max_error_rate
    end
  end
end
