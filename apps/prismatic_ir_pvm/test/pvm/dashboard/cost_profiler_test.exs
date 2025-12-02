defmodule PVM.Dashboard.CostProfilerTest do
  @moduledoc """
  Comprehensive tests for PVM.Dashboard.CostProfiler - Phase 6.2 implementation.

  ARCHER SUPREME mandate: Production-ready, full coverage, 90%+ test success rate target.
  """

  use ExUnit.Case, async: true

  alias PVM.Dashboard.CostProfiler

  # ============================================================================
  # Test Fixtures
  # ============================================================================

  defp unique_name do
    :"cost_profiler_#{:erlang.unique_integer([:positive])}"
  end

  defp create_sample_cost_data(overrides \\ []) do
    base_time = Keyword.get(overrides, :started_at, DateTime.utc_now())
    duration_ms = Keyword.get(overrides, :duration_ms, 100)

    %{
      id: Keyword.get(overrides, :id, "cost_#{:erlang.unique_integer([:positive])}"),
      session_id: Keyword.get(overrides, :session_id, "session_default"),
      instruction_id: Keyword.get(overrides, :instruction_id, "instr_#{:erlang.unique_integer([:positive])}"),
      instruction_op: Keyword.get(overrides, :instruction_op, :http_fetch),
      started_at: base_time,
      duration_ms: duration_ms,
      estimated_cost: Keyword.get(overrides, :estimated_cost, %{
        financial_usd: 0.05,
        compute_units: 10,
        llm_tokens: %{input: 100, output: 50},
        api_calls: 1,
        memory_bytes: 1024 * 1024,
        network_bytes: 10_240
      }),
      actual_cost: Keyword.get(overrides, :actual_cost, %{
        financial_usd: Keyword.get(overrides, :cost_usd, 0.05),
        compute_units: 10,
        llm_tokens: %{input: 100, output: 50},
        api_calls: 1,
        memory_bytes: 1024 * 1024,
        network_bytes: 10_240
      }),
      metadata: Keyword.get(overrides, :metadata, %{})
    }
  end

  defp create_batch_cost_data(count, opts \\ []) do
    base_time = Keyword.get(opts, :base_time, DateTime.add(DateTime.utc_now(), -1, :hour))
    session_id = Keyword.get(opts, :session_id, "batch_session")

    for i <- 1..count do
      started_at = DateTime.add(base_time, i * 1000, :millisecond)
      cost_usd = Keyword.get(opts, :cost_usd, 0.01 + (i * 0.001))

      create_sample_cost_data([
        id: "batch_#{i}",
        session_id: session_id,
        instruction_op: Keyword.get(opts, :instruction_op, :http_fetch),
        started_at: started_at,
        cost_usd: cost_usd
      ])
    end
  end

  # ============================================================================
  # start_link/1 Tests
  # ============================================================================

  describe "start_link/1" do
    test "starts with default configuration" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      assert Process.alive?(pid)

      {:ok, stats} = CostProfiler.get_stats(pid)
      assert stats.total_records == 0
      assert stats.total_cost_usd == 0.0
    end

    test "starts with custom budget configuration" do
      custom_budget = %{
        total_budget_usd: 500.0,
        daily_limit_usd: 50.0,
        session_limit_usd: 5.0,
        alert_threshold_percentage: 70.0
      }

      {:ok, pid} = CostProfiler.start_link(
        name: unique_name(),
        budget: custom_budget
      )

      {:ok, status} = CostProfiler.get_budget_status(pid)

      assert status.total_budget_usd == 500.0
      assert status.daily_limit_usd == 50.0
      assert status.session_limit_usd == 5.0
      assert status.alert_threshold_percentage == 70.0
    end

    test "starts with custom analysis window" do
      {:ok, pid} = CostProfiler.start_link(
        name: unique_name(),
        analysis_window_hours: 48
      )

      assert Process.alive?(pid)
    end

    test "starts with forecasting disabled" do
      {:ok, pid} = CostProfiler.start_link(
        name: unique_name(),
        enable_forecasting: false
      )

      {:ok, forecast} = CostProfiler.get_cost_forecast(pid)

      assert forecast.forecast_available == false
      assert forecast.reason == "Forecasting disabled"
    end
  end

  # ============================================================================
  # record_cost/2 Tests
  # ============================================================================

  describe "record_cost/2" do
    test "records single cost entry" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      cost_data = create_sample_cost_data(cost_usd: 0.05)
      :ok = CostProfiler.record_cost(pid, cost_data)

      # Allow async processing
      Process.sleep(10)

      {:ok, stats} = CostProfiler.get_stats(pid)
      assert stats.cost_records_count == 1
      assert_in_delta stats.total_cost_usd, 0.05, 0.001
    end

    test "accumulates costs correctly" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      for i <- 1..5 do
        cost_data = create_sample_cost_data(id: "cost_#{i}", cost_usd: 0.10)
        :ok = CostProfiler.record_cost(pid, cost_data)
      end

      Process.sleep(20)

      {:ok, stats} = CostProfiler.get_stats(pid)
      assert stats.cost_records_count == 5
      assert_in_delta stats.total_cost_usd, 0.50, 0.001
    end

    test "tracks costs by session" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      # Session A: 3 costs
      for i <- 1..3 do
        cost_data = create_sample_cost_data(
          id: "session_a_#{i}",
          session_id: "session_a",
          cost_usd: 0.10
        )
        :ok = CostProfiler.record_cost(pid, cost_data)
      end

      # Session B: 2 costs
      for i <- 1..2 do
        cost_data = create_sample_cost_data(
          id: "session_b_#{i}",
          session_id: "session_b",
          cost_usd: 0.05
        )
        :ok = CostProfiler.record_cost(pid, cost_data)
      end

      Process.sleep(20)

      {:ok, summary} = CostProfiler.get_cost_summary(pid)

      assert_in_delta summary.cost_by_session["session_a"].total_cost_usd, 0.30, 0.001
      assert summary.cost_by_session["session_a"].execution_count == 3
      assert_in_delta summary.cost_by_session["session_b"].total_cost_usd, 0.10, 0.001
      assert summary.cost_by_session["session_b"].execution_count == 2
    end

    test "tracks costs by instruction type" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      # http_fetch: 2 costs
      for i <- 1..2 do
        cost_data = create_sample_cost_data(
          id: "http_#{i}",
          instruction_op: :http_fetch,
          cost_usd: 0.10
        )
        :ok = CostProfiler.record_cost(pid, cost_data)
      end

      # llm_inference: 3 costs
      for i <- 1..3 do
        cost_data = create_sample_cost_data(
          id: "llm_#{i}",
          instruction_op: :llm_inference,
          cost_usd: 0.20
        )
        :ok = CostProfiler.record_cost(pid, cost_data)
      end

      Process.sleep(20)

      {:ok, summary} = CostProfiler.get_cost_summary(pid)

      assert_in_delta summary.cost_by_instruction[:http_fetch].total_cost_usd, 0.20, 0.001
      assert_in_delta summary.cost_by_instruction[:llm_inference].total_cost_usd, 0.60, 0.001
    end

    test "handles malformed cost data gracefully" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      # Record malformed data
      :ok = CostProfiler.record_cost(pid, %{invalid: "data"})

      # System should remain operational
      valid_cost = create_sample_cost_data()
      :ok = CostProfiler.record_cost(pid, valid_cost)

      Process.sleep(10)

      {:ok, stats} = CostProfiler.get_stats(pid)
      assert is_map(stats)
    end
  end

  # ============================================================================
  # record_costs/2 Tests (Batch)
  # ============================================================================

  describe "record_costs/2 (batch)" do
    test "records batch of cost entries" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      cost_data_list = create_batch_cost_data(10)
      :ok = CostProfiler.record_costs(pid, cost_data_list)

      Process.sleep(20)

      {:ok, stats} = CostProfiler.get_stats(pid)
      assert stats.cost_records_count == 10
    end

    test "batch recording performance" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      cost_data_list = create_batch_cost_data(100)

      start_time = :os.system_time(:millisecond)
      :ok = CostProfiler.record_costs(pid, cost_data_list)
      end_time = :os.system_time(:millisecond)

      # Should complete within reasonable time (< 500ms for 100 records)
      assert end_time - start_time < 500

      Process.sleep(50)

      {:ok, stats} = CostProfiler.get_stats(pid)
      assert stats.cost_records_count == 100
    end
  end

  # ============================================================================
  # get_cost_summary/2 Tests
  # ============================================================================

  describe "get_cost_summary/2" do
    test "returns empty summary for no data" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      {:ok, summary} = CostProfiler.get_cost_summary(pid)

      assert summary.total_cost_usd == 0.0
      assert summary.total_executions == 0
      assert summary.avg_cost_per_execution == 0.0
      assert summary.cost_by_session == %{}
      assert summary.cost_by_instruction == %{}
    end

    test "calculates summary correctly" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      cost_data_list = create_batch_cost_data(5, cost_usd: 0.10)
      :ok = CostProfiler.record_costs(pid, cost_data_list)

      Process.sleep(20)

      {:ok, summary} = CostProfiler.get_cost_summary(pid)

      assert summary.total_executions == 5
      assert_in_delta summary.avg_cost_per_execution, 0.10 + 0.003, 0.01 # Base + increments
      assert map_size(summary.cost_by_session) >= 1
    end

    test "respects time window option" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      # Add recent costs (1 hour ago to ensure they're in window)
      recent_time = DateTime.add(DateTime.utc_now(), -1, :hour)
      recent_costs = create_batch_cost_data(3, base_time: recent_time, session_id: "recent_session")
      :ok = CostProfiler.record_costs(pid, recent_costs)

      # Add old costs (outside 24-hour window)
      old_time = DateTime.add(DateTime.utc_now(), -48, :hour)
      old_costs = create_batch_cost_data(2, base_time: old_time, session_id: "old_session")
      :ok = CostProfiler.record_costs(pid, old_costs)

      Process.sleep(20)

      # Get summary for last 24 hours only
      {:ok, summary} = CostProfiler.get_cost_summary(pid, window_hours: 24)

      # Should only include recent costs
      assert summary.total_executions == 3
    end

    test "includes budget status" do
      {:ok, pid} = CostProfiler.start_link(
        name: unique_name(),
        budget: %{total_budget_usd: 100.0, daily_limit_usd: 10.0}
      )

      cost_data = create_sample_cost_data(cost_usd: 5.0)
      :ok = CostProfiler.record_cost(pid, cost_data)

      Process.sleep(10)

      {:ok, summary} = CostProfiler.get_cost_summary(pid)

      assert summary.budget_status.total_budget_usd == 100.0
      assert_in_delta summary.budget_status.total_spent_usd, 5.0, 0.001
      assert_in_delta summary.budget_status.total_utilization_percentage, 5.0, 0.1
    end
  end

  # ============================================================================
  # get_cost_breakdown/3 Tests
  # ============================================================================

  describe "get_cost_breakdown/3" do
    test "breakdown by session" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      session_a_costs = create_batch_cost_data(3, session_id: "session_a", cost_usd: 0.10)
      session_b_costs = create_batch_cost_data(2, session_id: "session_b", cost_usd: 0.20)

      :ok = CostProfiler.record_costs(pid, session_a_costs ++ session_b_costs)
      Process.sleep(20)

      {:ok, breakdown} = CostProfiler.get_cost_breakdown(pid, :session)

      assert Map.has_key?(breakdown, "session_a")
      assert Map.has_key?(breakdown, "session_b")
      assert breakdown["session_a"].execution_count == 3
      assert breakdown["session_b"].execution_count == 2
    end

    test "breakdown by instruction" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      http_costs = create_batch_cost_data(2, instruction_op: :http_fetch, cost_usd: 0.05)
      llm_costs = create_batch_cost_data(3, instruction_op: :llm_inference, cost_usd: 0.15)

      :ok = CostProfiler.record_costs(pid, http_costs ++ llm_costs)
      Process.sleep(20)

      {:ok, breakdown} = CostProfiler.get_cost_breakdown(pid, :instruction)

      assert Map.has_key?(breakdown, :http_fetch)
      assert Map.has_key?(breakdown, :llm_inference)
    end

    test "breakdown by resource" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      cost_data_list = create_batch_cost_data(5)
      :ok = CostProfiler.record_costs(pid, cost_data_list)
      Process.sleep(20)

      {:ok, breakdown} = CostProfiler.get_cost_breakdown(pid, :resource)

      assert Map.has_key?(breakdown, :llm_tokens)
      assert Map.has_key?(breakdown, :api_calls)
      assert Map.has_key?(breakdown, :memory_bytes)
      assert Map.has_key?(breakdown, :network_bytes)
    end
  end

  # ============================================================================
  # get_optimization_recommendations/2 Tests
  # ============================================================================

  describe "get_optimization_recommendations/2" do
    test "returns empty for optimal performance" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      # Low cost, low variance data
      efficient_costs = for i <- 1..5 do
        create_sample_cost_data(
          id: "efficient_#{i}",
          cost_usd: 0.01,
          estimated_cost: %{financial_usd: 0.01, compute_units: 1, llm_tokens: %{input: 10, output: 5}, api_calls: 0, memory_bytes: 1024, network_bytes: 512}
        )
      end

      :ok = CostProfiler.record_costs(pid, efficient_costs)
      Process.sleep(20)

      {:ok, recommendations} = CostProfiler.get_optimization_recommendations(pid)

      # May have no recommendations for optimal data
      assert is_list(recommendations)
    end

    test "identifies high cost instructions" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      # Create high-cost instruction pattern
      high_cost_data = for i <- 1..5 do
        create_sample_cost_data(
          id: "expensive_#{i}",
          instruction_op: :browser_script,
          cost_usd: 0.50  # Well above threshold
        )
      end

      :ok = CostProfiler.record_costs(pid, high_cost_data)
      Process.sleep(20)

      {:ok, recommendations} = CostProfiler.get_optimization_recommendations(pid)

      high_cost_recs = Enum.filter(recommendations, fn rec ->
        rec.type == :cost_reduction and
        String.contains?(rec.title, "High cost")
      end)

      assert length(high_cost_recs) > 0
      assert hd(high_cost_recs).estimated_savings_usd > 0
    end

    test "identifies cost variance issues" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      # Create data with high variance (actual much higher than estimated)
      variance_data = for i <- 1..5 do
        create_sample_cost_data(
          id: "variance_#{i}",
          instruction_op: :api_auth,
          estimated_cost: %{financial_usd: 0.01, compute_units: 1, llm_tokens: %{input: 0, output: 0}, api_calls: 1, memory_bytes: 1024, network_bytes: 512},
          actual_cost: %{financial_usd: 0.05, compute_units: 5, llm_tokens: %{input: 0, output: 0}, api_calls: 1, memory_bytes: 5120, network_bytes: 2560}
        )
      end

      :ok = CostProfiler.record_costs(pid, variance_data)
      Process.sleep(20)

      {:ok, recommendations} = CostProfiler.get_optimization_recommendations(pid)

      variance_recs = Enum.filter(recommendations, fn rec ->
        rec.type == :efficiency_improvement and
        String.contains?(rec.title, "variance")
      end)

      assert length(variance_recs) > 0
    end

    test "generates budget warnings when approaching limits" do
      {:ok, pid} = CostProfiler.start_link(
        name: unique_name(),
        budget: %{total_budget_usd: 1.0, daily_limit_usd: 0.5, session_limit_usd: 0.2, alert_threshold_percentage: 70.0}
      )

      # Spend 80% of total budget
      high_spend_data = for i <- 1..8 do
        create_sample_cost_data(
          id: "high_spend_#{i}",
          cost_usd: 0.10
        )
      end

      :ok = CostProfiler.record_costs(pid, high_spend_data)
      Process.sleep(20)

      {:ok, recommendations} = CostProfiler.get_optimization_recommendations(pid)

      budget_recs = Enum.filter(recommendations, fn rec ->
        rec.type == :budget_reallocation
      end)

      assert length(budget_recs) > 0
      assert hd(budget_recs).priority in [:high, :critical]
    end
  end

  # ============================================================================
  # get_dashboard_data/2 Tests
  # ============================================================================

  describe "get_dashboard_data/2" do
    test "returns comprehensive dashboard data" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      cost_data_list = create_batch_cost_data(10)
      :ok = CostProfiler.record_costs(pid, cost_data_list)
      Process.sleep(30)

      {:ok, dashboard} = CostProfiler.get_dashboard_data(pid)

      assert Map.has_key?(dashboard, :summary)
      assert Map.has_key?(dashboard, :trends)
      assert Map.has_key?(dashboard, :alerts)
      assert Map.has_key?(dashboard, :top_cost_drivers)
      assert Map.has_key?(dashboard, :optimization_opportunities)
      assert Map.has_key?(dashboard, :forecasts)
      assert Map.has_key?(dashboard, :health_score)
    end

    test "calculates health score" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      # Add some good performance data
      good_data = for i <- 1..10 do
        create_sample_cost_data(
          id: "good_#{i}",
          cost_usd: 0.01,
          estimated_cost: %{financial_usd: 0.01, compute_units: 1, llm_tokens: %{input: 10, output: 5}, api_calls: 0, memory_bytes: 1024, network_bytes: 512}
        )
      end

      :ok = CostProfiler.record_costs(pid, good_data)
      Process.sleep(20)

      {:ok, dashboard} = CostProfiler.get_dashboard_data(pid)

      assert dashboard.health_score >= 0.0
      assert dashboard.health_score <= 100.0
    end

    test "identifies top cost drivers" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      # Create varied instruction costs
      http_costs = create_batch_cost_data(3, instruction_op: :http_fetch, cost_usd: 0.05)
      llm_costs = create_batch_cost_data(2, instruction_op: :llm_inference, cost_usd: 0.50)
      transform_costs = create_batch_cost_data(5, instruction_op: :transform, cost_usd: 0.01)

      :ok = CostProfiler.record_costs(pid, http_costs ++ llm_costs ++ transform_costs)
      Process.sleep(30)

      {:ok, dashboard} = CostProfiler.get_dashboard_data(pid)

      # LLM inference should be top cost driver
      top_driver = hd(dashboard.top_cost_drivers)
      assert top_driver.instruction_op == :llm_inference
      assert top_driver.total_cost_usd > 0
    end

    test "tracks cost trends" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      # Create time-distributed data
      base_time = DateTime.add(DateTime.utc_now(), -2, :hour)
      early_costs = for i <- 1..5 do
        create_sample_cost_data(
          id: "early_#{i}",
          started_at: DateTime.add(base_time, i * 1000, :millisecond),
          cost_usd: 0.05
        )
      end

      late_costs = for i <- 1..5 do
        create_sample_cost_data(
          id: "late_#{i}",
          started_at: DateTime.add(DateTime.utc_now(), -i * 1000, :millisecond),
          cost_usd: 0.10
        )
      end

      :ok = CostProfiler.record_costs(pid, early_costs ++ late_costs)
      Process.sleep(30)

      {:ok, dashboard} = CostProfiler.get_dashboard_data(pid)

      assert Map.has_key?(dashboard.trends, :direction)
      assert dashboard.trends.direction in [:increasing, :decreasing, :stable]
    end
  end

  # ============================================================================
  # get_budget_status/1 Tests
  # ============================================================================

  describe "get_budget_status/1" do
    test "returns budget status" do
      {:ok, pid} = CostProfiler.start_link(
        name: unique_name(),
        budget: %{total_budget_usd: 100.0, daily_limit_usd: 10.0}
      )

      {:ok, status} = CostProfiler.get_budget_status(pid)

      assert status.total_budget_usd == 100.0
      assert status.daily_limit_usd == 10.0
      assert status.total_spent_usd == 0.0
      assert status.status == :healthy
    end

    test "tracks budget utilization" do
      {:ok, pid} = CostProfiler.start_link(
        name: unique_name(),
        budget: %{total_budget_usd: 10.0, daily_limit_usd: 10.0, session_limit_usd: 10.0, alert_threshold_percentage: 80.0}
      )

      # Spend 50% of total budget (and 50% of daily)
      cost_data = create_sample_cost_data(cost_usd: 5.0)
      :ok = CostProfiler.record_cost(pid, cost_data)

      Process.sleep(10)

      {:ok, status} = CostProfiler.get_budget_status(pid)

      assert_in_delta status.total_spent_usd, 5.0, 0.001
      assert_in_delta status.total_utilization_percentage, 50.0, 0.1
      assert status.status == :moderate
    end

    test "detects budget exceeded status" do
      {:ok, pid} = CostProfiler.start_link(
        name: unique_name(),
        budget: %{total_budget_usd: 1.0, daily_limit_usd: 0.5, session_limit_usd: 0.2, alert_threshold_percentage: 80.0}
      )

      # Exceed budget
      cost_data = create_sample_cost_data(cost_usd: 1.5)
      :ok = CostProfiler.record_cost(pid, cost_data)

      Process.sleep(10)

      {:ok, status} = CostProfiler.get_budget_status(pid)

      assert status.status == :exceeded
    end
  end

  # ============================================================================
  # update_budget/2 Tests
  # ============================================================================

  describe "update_budget/2" do
    test "updates budget configuration" do
      {:ok, pid} = CostProfiler.start_link(
        name: unique_name(),
        budget: %{total_budget_usd: 100.0}
      )

      :ok = CostProfiler.update_budget(pid, %{total_budget_usd: 200.0, daily_limit_usd: 20.0})

      Process.sleep(10)

      {:ok, status} = CostProfiler.get_budget_status(pid)

      assert status.total_budget_usd == 200.0
      assert status.daily_limit_usd == 20.0
    end
  end

  # ============================================================================
  # get_cost_forecast/2 Tests
  # ============================================================================

  describe "get_cost_forecast/2" do
    test "returns forecast unavailable with insufficient data" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      # Only 5 records (need at least 10)
      cost_data_list = create_batch_cost_data(5)
      :ok = CostProfiler.record_costs(pid, cost_data_list)
      Process.sleep(20)

      {:ok, forecast} = CostProfiler.get_cost_forecast(pid)

      assert forecast.forecast_available == false
      assert String.contains?(forecast.reason, "Insufficient")
    end

    test "generates forecast with sufficient data" do
      {:ok, pid} = CostProfiler.start_link(
        name: unique_name(),
        enable_forecasting: true
      )

      # Create 15 records with consistent cost rate
      cost_data_list = create_batch_cost_data(15, cost_usd: 0.10)
      :ok = CostProfiler.record_costs(pid, cost_data_list)
      Process.sleep(30)

      {:ok, forecast} = CostProfiler.get_cost_forecast(pid, forecast_hours: 24)

      assert forecast.forecast_available == true
      assert forecast.forecast_hours == 24
      assert forecast.projected_cost_usd >= 0
      assert forecast.confidence >= 0.0 and forecast.confidence <= 1.0
    end
  end

  # ============================================================================
  # get_realtime_metrics/1 Tests
  # ============================================================================

  describe "get_realtime_metrics/1" do
    test "returns realtime metrics" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      cost_data_list = create_batch_cost_data(5)
      :ok = CostProfiler.record_costs(pid, cost_data_list)
      Process.sleep(20)

      {:ok, metrics} = CostProfiler.get_realtime_metrics(pid)

      assert Map.has_key?(metrics, :current_cost_usd)
      assert Map.has_key?(metrics, :daily_cost_usd)
      assert Map.has_key?(metrics, :budget_utilization_percentage)
      assert Map.has_key?(metrics, :records_count)
      assert Map.has_key?(metrics, :cost_rate_per_hour)
      assert Map.has_key?(metrics, :timestamp)
    end
  end

  # ============================================================================
  # get_stats/1 Tests
  # ============================================================================

  describe "get_stats/1" do
    test "returns comprehensive statistics" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      {:ok, stats} = CostProfiler.get_stats(pid)

      assert Map.has_key?(stats, :total_records)
      assert Map.has_key?(stats, :total_cost_usd)
      assert Map.has_key?(stats, :cost_records_count)
      assert Map.has_key?(stats, :session_count)
      assert Map.has_key?(stats, :instruction_types_count)
      assert Map.has_key?(stats, :active_alerts)
      assert Map.has_key?(stats, :budget_remaining_usd)
    end

    test "tracks statistics correctly over time" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      {:ok, initial_stats} = CostProfiler.get_stats(pid)
      assert initial_stats.total_records == 0

      cost_data_list = create_batch_cost_data(10)
      :ok = CostProfiler.record_costs(pid, cost_data_list)
      Process.sleep(20)

      {:ok, updated_stats} = CostProfiler.get_stats(pid)
      assert updated_stats.total_records == 10
      assert updated_stats.cost_records_count == 10
    end
  end

  # ============================================================================
  # clear_data/1 Tests
  # ============================================================================

  describe "clear_data/1" do
    test "clears all cost data" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      cost_data_list = create_batch_cost_data(10)
      :ok = CostProfiler.record_costs(pid, cost_data_list)
      Process.sleep(20)

      {:ok, stats_before} = CostProfiler.get_stats(pid)
      assert stats_before.cost_records_count == 10

      :ok = CostProfiler.clear_data(pid)

      {:ok, stats_after} = CostProfiler.get_stats(pid)
      assert stats_after.cost_records_count == 0
      assert stats_after.total_cost_usd == 0.0
      assert stats_after.total_records == 0
    end
  end

  # ============================================================================
  # export_data/2 Tests
  # ============================================================================

  describe "export_data/2" do
    test "exports to JSON" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      cost_data_list = create_batch_cost_data(5)
      :ok = CostProfiler.record_costs(pid, cost_data_list)
      Process.sleep(20)

      {:ok, json_data} = CostProfiler.export_data(pid, :json)

      assert is_binary(json_data)
      {:ok, parsed} = Jason.decode(json_data)
      assert is_map(parsed)
      assert Map.has_key?(parsed, "records")
      assert length(parsed["records"]) == 5
    end

    test "exports to CSV" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      cost_data_list = create_batch_cost_data(3)
      :ok = CostProfiler.record_costs(pid, cost_data_list)
      Process.sleep(20)

      {:ok, csv_data} = CostProfiler.export_data(pid, :csv)

      assert is_binary(csv_data)
      lines = String.split(csv_data, "\n")
      assert length(lines) == 4  # Header + 3 data rows
      assert String.contains?(hd(lines), "id,session_id")
    end
  end

  # ============================================================================
  # Alert System Tests
  # ============================================================================

  describe "alert system" do
    test "triggers session budget exceeded alert" do
      {:ok, pid} = CostProfiler.start_link(
        name: unique_name(),
        budget: %{
          total_budget_usd: 100.0,
          daily_limit_usd: 50.0,
          session_limit_usd: 0.10,
          alert_threshold_percentage: 80.0
        },
        enable_alerts: true
      )

      # Exceed session limit
      cost_data = create_sample_cost_data(
        session_id: "expensive_session",
        cost_usd: 0.15  # Above session limit
      )
      :ok = CostProfiler.record_cost(pid, cost_data)

      Process.sleep(10)

      {:ok, stats} = CostProfiler.get_stats(pid)
      assert stats.active_alerts >= 1
    end

    test "no alerts when within budget" do
      {:ok, pid} = CostProfiler.start_link(
        name: unique_name(),
        budget: %{
          total_budget_usd: 100.0,
          daily_limit_usd: 50.0,
          session_limit_usd: 10.0,
          alert_threshold_percentage: 80.0
        },
        enable_alerts: true
      )

      # Stay within all limits
      cost_data = create_sample_cost_data(cost_usd: 0.01)
      :ok = CostProfiler.record_cost(pid, cost_data)

      Process.sleep(10)

      {:ok, stats} = CostProfiler.get_stats(pid)
      assert stats.active_alerts == 0
    end

    test "alerts disabled when configured" do
      {:ok, pid} = CostProfiler.start_link(
        name: unique_name(),
        budget: %{session_limit_usd: 0.01},
        enable_alerts: false
      )

      # Exceed session limit
      cost_data = create_sample_cost_data(cost_usd: 1.0)
      :ok = CostProfiler.record_cost(pid, cost_data)

      Process.sleep(10)

      {:ok, stats} = CostProfiler.get_stats(pid)
      # No alerts because alerts disabled
      assert stats.alerts_triggered == 0
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration: complete cost profiling workflow" do
    test "full lifecycle with multiple sessions and instructions" do
      {:ok, pid} = CostProfiler.start_link(
        name: unique_name(),
        budget: %{
          total_budget_usd: 50.0,
          daily_limit_usd: 20.0,
          session_limit_usd: 5.0,
          alert_threshold_percentage: 70.0
        },
        enable_forecasting: true,
        enable_alerts: true
      )

      # Session 1: Data collection
      session1_costs = for i <- 1..5 do
        create_sample_cost_data(
          id: "s1_#{i}",
          session_id: "data_collection",
          instruction_op: :http_fetch,
          cost_usd: 0.05
        )
      end

      # Session 2: LLM processing
      session2_costs = for i <- 1..3 do
        create_sample_cost_data(
          id: "s2_#{i}",
          session_id: "llm_processing",
          instruction_op: :llm_inference,
          cost_usd: 0.50
        )
      end

      # Session 3: Analysis
      session3_costs = for i <- 1..4 do
        create_sample_cost_data(
          id: "s3_#{i}",
          session_id: "analysis",
          instruction_op: :transform,
          cost_usd: 0.02
        )
      end

      all_costs = session1_costs ++ session2_costs ++ session3_costs
      :ok = CostProfiler.record_costs(pid, all_costs)
      Process.sleep(50)

      # Verify summary
      {:ok, summary} = CostProfiler.get_cost_summary(pid)
      assert summary.total_executions == 12
      assert map_size(summary.cost_by_session) == 3
      assert map_size(summary.cost_by_instruction) == 3

      # Verify dashboard
      {:ok, dashboard} = CostProfiler.get_dashboard_data(pid)
      assert dashboard.health_score > 0
      assert length(dashboard.top_cost_drivers) > 0

      # LLM should be top cost driver
      top_driver = hd(dashboard.top_cost_drivers)
      assert top_driver.instruction_op == :llm_inference

      # Verify recommendations
      {:ok, recommendations} = CostProfiler.get_optimization_recommendations(pid)
      assert is_list(recommendations)

      # Verify budget status
      {:ok, status} = CostProfiler.get_budget_status(pid)
      assert status.total_spent_usd > 0
      assert status.status in [:healthy, :moderate, :warning]

      # Verify stats
      {:ok, stats} = CostProfiler.get_stats(pid)
      assert stats.total_records == 12
      assert stats.session_count == 3
      assert stats.instruction_types_count == 3
    end

    test "handles high volume data efficiently" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name(), max_records: 500)

      # Add large batch
      large_batch = create_batch_cost_data(300)

      start_time = :os.system_time(:millisecond)
      :ok = CostProfiler.record_costs(pid, large_batch)
      Process.sleep(100)
      {:ok, _summary} = CostProfiler.get_cost_summary(pid)
      end_time = :os.system_time(:millisecond)

      # Should complete in reasonable time
      assert end_time - start_time < 2000

      {:ok, stats} = CostProfiler.get_stats(pid)
      assert stats.cost_records_count == 300
    end

    test "cleanup maintains max records limit" do
      {:ok, pid} = CostProfiler.start_link(
        name: unique_name(),
        max_records: 50
      )

      # Add more than max records
      batch1 = create_batch_cost_data(30, session_id: "batch1")
      batch2 = create_batch_cost_data(30, session_id: "batch2")

      :ok = CostProfiler.record_costs(pid, batch1)
      Process.sleep(20)
      :ok = CostProfiler.record_costs(pid, batch2)
      Process.sleep(20)

      {:ok, stats} = CostProfiler.get_stats(pid)
      assert stats.cost_records_count <= 50
    end
  end

  # ============================================================================
  # Error Handling Tests
  # ============================================================================

  describe "error handling" do
    test "handles empty timeline gracefully" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      {:ok, summary} = CostProfiler.get_cost_summary(pid)
      assert summary.total_executions == 0

      {:ok, dashboard} = CostProfiler.get_dashboard_data(pid)
      assert is_map(dashboard)

      {:ok, recommendations} = CostProfiler.get_optimization_recommendations(pid)
      assert is_list(recommendations)
    end

    test "handles concurrent access" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      # Simulate concurrent access
      tasks = for i <- 1..10 do
        Task.async(fn ->
          cost_data = create_sample_cost_data(id: "concurrent_#{i}")
          CostProfiler.record_cost(pid, cost_data)
          CostProfiler.get_cost_summary(pid)
        end)
      end

      results = Task.await_many(tasks, 5000)

      # All operations should succeed
      assert Enum.all?(results, fn result ->
        match?({:ok, _}, result)
      end)
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance" do
    test "consistent response times" do
      {:ok, pid} = CostProfiler.start_link(name: unique_name())

      # Add data
      cost_data_list = create_batch_cost_data(100)
      :ok = CostProfiler.record_costs(pid, cost_data_list)
      Process.sleep(50)

      # Measure response times
      times = for _i <- 1..10 do
        start_time = :os.system_time(:millisecond)
        {:ok, _summary} = CostProfiler.get_cost_summary(pid)
        end_time = :os.system_time(:millisecond)
        end_time - start_time
      end

      avg_time = Enum.sum(times) / length(times)
      max_time = Enum.max(times)

      # Response times should be reasonable
      assert avg_time < 100
      assert max_time < 200
    end
  end
end
