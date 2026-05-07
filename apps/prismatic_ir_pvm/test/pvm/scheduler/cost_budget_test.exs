defmodule PVM.Scheduler.CostBudgetTest do
  @moduledoc """
  Comprehensive tests for PVM.Scheduler.CostBudget.

  ARCHER SUPREME mandate: Rock solid, no stubs, full coverage.
  """

  use ExUnit.Case, async: true

  alias PVM.CostModel.Estimate
  alias PVM.Scheduler.CostBudget

  # ============================================================================
  # Test Fixtures
  # ============================================================================

  def sample_estimate(opts \\ []) do
    %Estimate{
      financial_usd: Keyword.get(opts, :financial_usd, 1.0),
      time_ms: Keyword.get(opts, :time_ms, 100),
      confidence: Keyword.get(opts, :confidence, 0.9),
      llm_tokens: %{input: 0, output: 0},
      api_calls: 0,
      memory_bytes: 0,
      network_bytes: 0,
      breakdown: nil
    }
  end

  # ============================================================================
  # new/1 Tests
  # ============================================================================

  describe "new/1" do
    test "creates budget with default unlimited limits" do
      {:ok, budget} = CostBudget.new()

      assert budget.financial_limit == :unlimited
      assert budget.compute_limit == :unlimited
      assert budget.time_limit_ms == :unlimited
      assert budget.financial_spent == 0.0
      assert budget.compute_spent == 0
      assert budget.time_spent_ms == 0
      assert budget.instructions_executed == 0
      assert budget.priority_weight == 1.0
    end

    test "creates budget with financial limit" do
      {:ok, budget} = CostBudget.new(%{financial_usd: 10.0})

      assert budget.financial_limit == 10.0
      assert budget.compute_limit == :unlimited
    end

    test "creates budget with time limit" do
      {:ok, budget} = CostBudget.new(%{time_limit_ms: 60_000})

      assert budget.time_limit_ms == 60_000
    end

    test "creates budget with compute limit" do
      {:ok, budget} = CostBudget.new(%{compute_units: 1000})

      assert budget.compute_limit == 1000
    end

    test "creates budget with all limits" do
      {:ok, budget} = CostBudget.new(%{
        financial_usd: 5.0,
        compute_units: 500,
        time_limit_ms: 30_000,
        priority_weight: 1.5
      })

      assert budget.financial_limit == 5.0
      assert budget.compute_limit == 500
      assert budget.time_limit_ms == 30_000
      assert budget.priority_weight == 1.5
    end

    test "sets created_at and last_updated_at timestamps" do
      {:ok, budget} = CostBudget.new()

      assert %DateTime{} = budget.created_at
      assert %DateTime{} = budget.last_updated_at
      assert budget.created_at == budget.last_updated_at
    end

    test "returns error for negative financial limit" do
      assert {:error, {:invalid_financial_limit, _}} = CostBudget.new(%{financial_usd: -1.0})
    end

    test "returns error for non-numeric financial limit" do
      assert {:error, {:invalid_financial_limit, _}} = CostBudget.new(%{financial_usd: "not a number"})
    end

    test "returns error for negative compute limit" do
      assert {:error, {:invalid_compute_limit, _}} = CostBudget.new(%{compute_units: -100})
    end

    test "returns error for non-integer compute limit" do
      assert {:error, {:invalid_compute_limit, _}} = CostBudget.new(%{compute_units: 1.5})
    end

    test "returns error for negative time limit" do
      assert {:error, {:invalid_time_limit, _}} = CostBudget.new(%{time_limit_ms: -1000})
    end

    test "returns error for non-integer time limit" do
      assert {:error, {:invalid_time_limit, _}} = CostBudget.new(%{time_limit_ms: 1000.5})
    end

    test "returns error for zero priority weight" do
      assert {:error, {:invalid_priority_weight, _}} = CostBudget.new(%{priority_weight: 0})
    end

    test "returns error for negative priority weight" do
      assert {:error, {:invalid_priority_weight, _}} = CostBudget.new(%{priority_weight: -1.0})
    end

    test "returns error for non-map config" do
      assert {:error, :invalid_config_type} = CostBudget.new("not a map")
      assert {:error, :invalid_config_type} = CostBudget.new([financial_usd: 10.0])
    end

    test "accepts zero as valid limit" do
      {:ok, budget} = CostBudget.new(%{financial_usd: 0, compute_units: 0, time_limit_ms: 0})

      assert budget.financial_limit == 0
      assert budget.compute_limit == 0
      assert budget.time_limit_ms == 0
    end
  end

  # ============================================================================
  # check_instruction/2 Tests
  # ============================================================================

  describe "check_instruction/2" do
    test "returns :within_budget for instruction under limit" do
      {:ok, budget} = CostBudget.new(%{financial_usd: 10.0, time_limit_ms: 60_000})
      estimate = sample_estimate(financial_usd: 2.0, time_ms: 500)

      assert {:ok, :within_budget} = CostBudget.check_instruction(budget, estimate)
    end

    test "returns :approaching_limit when using > 80% of budget" do
      {:ok, budget} = CostBudget.new(%{financial_usd: 10.0})
      estimate = sample_estimate(financial_usd: 9.0)

      assert {:ok, :approaching_limit} = CostBudget.check_instruction(budget, estimate)
    end

    test "returns :exceeds_financial_budget when over limit" do
      {:ok, budget} = CostBudget.new(%{financial_usd: 5.0})
      estimate = sample_estimate(financial_usd: 6.0)

      assert {:error, :exceeds_financial_budget} = CostBudget.check_instruction(budget, estimate)
    end

    test "returns :exceeds_time_budget when over time limit" do
      {:ok, budget} = CostBudget.new(%{time_limit_ms: 1000})
      estimate = sample_estimate(time_ms: 1500)

      assert {:error, :exceeds_time_budget} = CostBudget.check_instruction(budget, estimate)
    end

    test "considers already spent budget" do
      {:ok, budget} = CostBudget.new(%{financial_usd: 10.0})

      # Record some spent
      {:ok, budget} = CostBudget.record_cost(budget, %{financial_usd: 8.0})

      # Now only 2.0 remaining
      estimate = sample_estimate(financial_usd: 3.0)

      assert {:error, :exceeds_financial_budget} = CostBudget.check_instruction(budget, estimate)
    end

    test "allows unlimited budgets" do
      {:ok, budget} = CostBudget.new()
      estimate = sample_estimate(financial_usd: 1000.0, time_ms: 1_000_000)

      assert {:ok, :within_budget} = CostBudget.check_instruction(budget, estimate)
    end
  end

  # ============================================================================
  # record_cost/2 Tests
  # ============================================================================

  describe "record_cost/2" do
    test "records financial cost" do
      {:ok, budget} = CostBudget.new()
      {:ok, updated} = CostBudget.record_cost(budget, %{financial_usd: 2.5})

      assert updated.financial_spent == 2.5
    end

    test "records time cost" do
      {:ok, budget} = CostBudget.new()
      {:ok, updated} = CostBudget.record_cost(budget, %{time_ms: 500})

      assert updated.time_spent_ms == 500
    end

    test "records compute cost" do
      {:ok, budget} = CostBudget.new()
      {:ok, updated} = CostBudget.record_cost(budget, %{compute_units: 100})

      assert updated.compute_spent == 100
    end

    test "accumulates costs across multiple recordings" do
      {:ok, budget} = CostBudget.new()

      {:ok, b1} = CostBudget.record_cost(budget, %{financial_usd: 1.0, time_ms: 100})
      {:ok, b2} = CostBudget.record_cost(b1, %{financial_usd: 2.0, time_ms: 200})
      {:ok, b3} = CostBudget.record_cost(b2, %{financial_usd: 0.5, time_ms: 50})

      assert b3.financial_spent == 3.5
      assert b3.time_spent_ms == 350
      assert b3.instructions_executed == 3
    end

    test "updates last_updated_at timestamp" do
      {:ok, budget} = CostBudget.new()
      old_time = budget.last_updated_at

      # Small delay to ensure timestamp difference
      Process.sleep(10)

      {:ok, updated} = CostBudget.record_cost(budget, %{financial_usd: 1.0})

      # The timestamp should be >= old time (truncated to second precision)
      assert DateTime.compare(updated.last_updated_at, old_time) in [:eq, :gt]
    end

    test "handles missing cost keys gracefully" do
      {:ok, budget} = CostBudget.new()
      {:ok, updated} = CostBudget.record_cost(budget, %{})

      assert updated.financial_spent == 0.0
      assert updated.time_spent_ms == 0
      assert updated.instructions_executed == 1
    end
  end

  # ============================================================================
  # remaining_percentage/1 Tests
  # ============================================================================

  describe "remaining_percentage/1" do
    test "returns 100% for fresh budget" do
      {:ok, budget} = CostBudget.new(%{financial_usd: 10.0, time_limit_ms: 1000})
      remaining = CostBudget.remaining_percentage(budget)

      assert remaining.financial == 1.0
      assert remaining.time == 1.0
    end

    test "returns 50% after spending half" do
      {:ok, budget} = CostBudget.new(%{financial_usd: 10.0})
      {:ok, budget} = CostBudget.record_cost(budget, %{financial_usd: 5.0})
      remaining = CostBudget.remaining_percentage(budget)

      assert remaining.financial == 0.5
    end

    test "returns 0% when budget exhausted" do
      {:ok, budget} = CostBudget.new(%{financial_usd: 10.0})
      {:ok, budget} = CostBudget.record_cost(budget, %{financial_usd: 10.0})
      remaining = CostBudget.remaining_percentage(budget)

      assert remaining.financial == 0.0
    end

    test "returns 1.0 for unlimited budgets" do
      {:ok, budget} = CostBudget.new()
      {:ok, budget} = CostBudget.record_cost(budget, %{financial_usd: 1000.0})
      remaining = CostBudget.remaining_percentage(budget)

      assert remaining.financial == 1.0
      assert remaining.compute == 1.0
      assert remaining.time == 1.0
    end
  end

  # ============================================================================
  # calculate_priority_modifier/2 Tests
  # ============================================================================

  describe "calculate_priority_modifier/2" do
    test "returns high modifier for cheap instruction" do
      {:ok, budget} = CostBudget.new(%{financial_usd: 100.0})
      estimate = sample_estimate(financial_usd: 0.1, time_ms: 10)

      modifier = CostBudget.calculate_priority_modifier(budget, estimate)

      assert modifier >= 1.5
    end

    test "returns low modifier for expensive instruction" do
      {:ok, budget} = CostBudget.new(%{financial_usd: 10.0})
      # Spend most of budget first
      {:ok, budget} = CostBudget.record_cost(budget, %{financial_usd: 9.0})
      estimate = sample_estimate(financial_usd: 0.9, time_ms: 500)

      modifier = CostBudget.calculate_priority_modifier(budget, estimate)

      assert modifier <= 1.0
    end

    test "respects priority_weight" do
      {:ok, budget} = CostBudget.new(%{financial_usd: 100.0, priority_weight: 2.0})
      estimate = sample_estimate(financial_usd: 1.0)

      modifier = CostBudget.calculate_priority_modifier(budget, estimate)

      # Should be higher due to weight
      assert modifier >= 2.0
    end

    test "returns reasonable modifier for unlimited budget" do
      {:ok, budget} = CostBudget.new()
      estimate = sample_estimate(financial_usd: 5.0)

      modifier = CostBudget.calculate_priority_modifier(budget, estimate)

      # Should be high since no budget pressure
      assert modifier >= 1.0
    end
  end

  # ============================================================================
  # reorder_by_cost_efficiency/2 Tests
  # ============================================================================

  describe "reorder_by_cost_efficiency/2" do
    test "orders by efficiency (cheap first)" do
      {:ok, budget} = CostBudget.new(%{financial_usd: 100.0})

      instructions = [
        {:expensive, sample_estimate(financial_usd: 10.0, time_ms: 1000)},
        {:cheap, sample_estimate(financial_usd: 0.5, time_ms: 50)},
        {:medium, sample_estimate(financial_usd: 3.0, time_ms: 300)}
      ]

      reordered = CostBudget.reorder_by_cost_efficiency(budget, instructions)

      # Cheap should come first
      [{first, _} | _] = reordered
      assert first == :cheap
    end

    test "handles empty list" do
      {:ok, budget} = CostBudget.new()

      result = CostBudget.reorder_by_cost_efficiency(budget, [])

      assert result == []
    end

    test "handles single item" do
      {:ok, budget} = CostBudget.new()
      instructions = [{:only, sample_estimate()}]

      result = CostBudget.reorder_by_cost_efficiency(budget, instructions)

      assert length(result) == 1
    end
  end

  # ============================================================================
  # status/1 Tests
  # ============================================================================

  describe "status/1" do
    test "returns complete status for fresh budget" do
      {:ok, budget} = CostBudget.new(%{financial_usd: 10.0, time_limit_ms: 5000})
      status = CostBudget.status(budget)

      assert status.financial.limit == 10.0
      assert status.financial.spent == 0.0
      assert status.financial.remaining_pct == 1.0

      assert status.time.limit == 5000
      assert status.time.spent == 0
      assert status.time.remaining_pct == 1.0

      assert status.instructions_executed == 0
      assert is_integer(status.elapsed_ms)
    end

    test "reflects spent costs in status" do
      {:ok, budget} = CostBudget.new(%{financial_usd: 10.0})
      {:ok, budget} = CostBudget.record_cost(budget, %{financial_usd: 3.0})
      {:ok, budget} = CostBudget.record_cost(budget, %{financial_usd: 2.0})

      status = CostBudget.status(budget)

      assert status.financial.spent == 5.0
      assert status.financial.remaining_pct == 0.5
      assert status.instructions_executed == 2
    end

    test "calculates efficiency metric" do
      {:ok, budget} = CostBudget.new()
      {:ok, budget} = CostBudget.record_cost(budget, %{financial_usd: 1.0})

      Process.sleep(10)

      status = CostBudget.status(budget)

      assert is_float(status.efficiency)
    end
  end

  # ============================================================================
  # Edge Cases
  # ============================================================================

  describe "edge cases" do
    test "handles zero limits gracefully" do
      {:ok, budget} = CostBudget.new(%{financial_usd: 0.0})
      estimate = sample_estimate(financial_usd: 0.0)

      # Zero limit with zero cost should still work
      result = CostBudget.check_instruction(budget, estimate)
      assert {:ok, _} = result
    end

    test "handles very small costs" do
      {:ok, budget} = CostBudget.new(%{financial_usd: 1.0})
      estimate = sample_estimate(financial_usd: 0.0001, time_ms: 1)

      assert {:ok, :within_budget} = CostBudget.check_instruction(budget, estimate)
    end

    test "handles very large budgets" do
      {:ok, budget} = CostBudget.new(%{financial_usd: 1_000_000.0, time_limit_ms: 86_400_000})
      estimate = sample_estimate(financial_usd: 10.0, time_ms: 1000)

      assert {:ok, :within_budget} = CostBudget.check_instruction(budget, estimate)
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration: budget lifecycle" do
    test "tracks complete budget lifecycle" do
      # 1. Create budget
      {:ok, budget} = CostBudget.new(%{
        financial_usd: 10.0,
        time_limit_ms: 10_000
      })

      # 2. Check multiple instructions
      cheap = sample_estimate(financial_usd: 1.0, time_ms: 500)
      # Use > 80% (8.1/10.0 = 81%) to trigger :approaching_limit
      expensive = sample_estimate(financial_usd: 8.5, time_ms: 9000)

      assert {:ok, :within_budget} = CostBudget.check_instruction(budget, cheap)
      assert {:ok, :approaching_limit} = CostBudget.check_instruction(budget, expensive)

      # 3. Execute cheap instruction
      {:ok, budget} = CostBudget.record_cost(budget, %{financial_usd: 1.2, time_ms: 550})

      # 4. Check remaining
      remaining = CostBudget.remaining_percentage(budget)
      assert remaining.financial == 0.88  # 8.8 / 10.0

      # 5. Execute more
      {:ok, budget} = CostBudget.record_cost(budget, %{financial_usd: 2.0, time_ms: 1000})
      {:ok, budget} = CostBudget.record_cost(budget, %{financial_usd: 3.0, time_ms: 2000})

      # 6. Check final status
      status = CostBudget.status(budget)
      assert status.instructions_executed == 3
      assert status.financial.spent == 6.2
      assert status.time.spent == 3550
    end
  end
end
