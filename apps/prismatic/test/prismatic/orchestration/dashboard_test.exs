defmodule Prismatic.Orchestration.DashboardTest do
  @moduledoc """
  Coverage for `Prismatic.Orchestration.Dashboard` context module.

  Verifies the query API returns safe shapes whether MetricsCollector is
  started or not (D7 — backend partial-data display).
  """

  use ExUnit.Case, async: false

  alias Prismatic.Orchestration.Dashboard
  alias Prismatic.Orchestration.Dashboard.MetricsCollector

  setup do
    # Ensure ETS table exists, but clear samples between tests
    if :ets.whereis(:orchestrate_dashboard_metrics) != :undefined do
      :ets.delete_all_objects(:orchestrate_dashboard_metrics)
    end

    :ok
  end

  describe "kpis/0" do
    test "returns zero-valued map when no samples recorded" do
      kpis = Dashboard.kpis()

      assert is_map(kpis)
      assert kpis.total_today == 0
      assert kpis.success_rate == 0.0
      assert kpis.avg_duration_ms == 0
    end

    test "returned map has all required keys" do
      kpis = Dashboard.kpis()

      for key <- [
            :total_today,
            :success_rate,
            :avg_duration_ms,
            :active_agents,
            :time_saved_pct,
            :convergence
          ] do
        assert Map.has_key?(kpis, key), "kpis missing #{inspect(key)}"
      end
    end
  end

  describe "latency_distribution/0" do
    test "returns p50/p95/p99/max shape with zeros when no samples" do
      result = Dashboard.latency_distribution()

      assert result == %{p50: 0, p95: 0, p99: 0, max: 0}
    end
  end

  describe "pipeline_state/0" do
    test "returns map with :steps list" do
      state = Dashboard.pipeline_state()
      assert is_map(state)
      assert is_list(state.steps)
    end

    test "default pipeline has 5 steps in pending state" do
      %{steps: steps} = Dashboard.pipeline_state()
      assert length(steps) == 5

      for step <- steps do
        assert step.status == :pending
        assert is_binary(step.label)
      end
    end
  end

  describe "active_missions/1" do
    test "returns empty list when no active missions" do
      assert Dashboard.active_missions() == []
    end

    test "respects :limit option" do
      assert Dashboard.active_missions(limit: 5) == []
    end
  end

  describe "audit_trail/1" do
    test "returns empty list when no events recorded" do
      assert Dashboard.audit_trail() == []
    end
  end

  describe "sparkline/1" do
    test "returns empty list for unknown KPI" do
      assert Dashboard.sparkline(:nonexistent) == []
    end
  end

  describe "topic_*/0" do
    test "topic_global/0 returns string" do
      assert Dashboard.topic_global() == "dashboards:orchestrate:global"
    end

    test "topic_metrics/0 returns string" do
      assert Dashboard.topic_metrics() == "dashboards:orchestrate:metrics"
    end

    test "topic_audit/0 returns string" do
      assert Dashboard.topic_audit() == "dashboards:orchestrate:audit"
    end
  end

  describe "with MetricsCollector started" do
    setup do
      {:ok, _pid} = MetricsCollector.start_link([])

      on_exit(fn ->
        if :ets.whereis(:orchestrate_dashboard_metrics) != :undefined do
          :ets.delete_all_objects(:orchestrate_dashboard_metrics)
        end
      end)

      :ok
    end

    test "kpis reflects recorded samples" do
      for {duration, status} <- [{100, :completed}, {200, :completed}, {300, :failed}] do
        MetricsCollector.record_sample(duration, status)
      end

      # Allow cast to be processed
      _ = :sys.get_state(MetricsCollector)

      kpis = Dashboard.kpis()
      assert kpis.total_today == 3
      assert kpis.success_rate == 2 / 3
      assert kpis.avg_duration_ms == 200
    end

    test "latency_distribution computes correct percentiles" do
      for duration <- 1..100 do
        MetricsCollector.record_sample(duration, :completed)
      end

      _ = :sys.get_state(MetricsCollector)

      %{p50: p50, p95: p95, p99: p99, max: max} = Dashboard.latency_distribution()
      assert p50 in 45..55
      assert p95 in 90..100
      assert p99 in 95..100
      assert max == 100
    end
  end
end
