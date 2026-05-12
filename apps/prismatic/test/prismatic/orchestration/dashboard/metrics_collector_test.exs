defmodule Prismatic.Orchestration.Dashboard.MetricsCollectorTest do
  @moduledoc """
  Unit coverage for the sliding-window metrics aggregator.

  Verifies ETS lifecycle, telemetry attachment, percentile math,
  sample windowing, and PubSub broadcast safety when PubSub server
  is not running.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Orchestration.Dashboard.MetricsCollector

  setup do
    if Process.whereis(MetricsCollector) do
      GenServer.stop(MetricsCollector)
    end

    if :ets.whereis(:orchestrate_dashboard_metrics) != :undefined do
      :ets.delete_all_objects(:orchestrate_dashboard_metrics)
    end

    {:ok, pid} = MetricsCollector.start_link([])

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid)
    end)

    {:ok, pid: pid}
  end

  describe "snapshot/0" do
    test "returns zero-shape when no samples recorded" do
      snap = MetricsCollector.snapshot()
      assert is_map(snap)
      assert snap.total_today == 0
      assert snap.success_rate == 0.0
      assert snap.avg_duration_ms == 0
    end

    test "snapshot returns same shape after a sample is recorded" do
      MetricsCollector.record_sample(100, :completed)
      _ = :sys.get_state(MetricsCollector)

      snap = MetricsCollector.snapshot()
      assert snap.total_today == 1
      assert snap.success_rate == 1.0
      assert snap.avg_duration_ms == 100
    end
  end

  describe "record_sample/2" do
    test "increments total counter" do
      MetricsCollector.record_sample(50, :completed)
      MetricsCollector.record_sample(75, :completed)
      _ = :sys.get_state(MetricsCollector)

      assert MetricsCollector.snapshot().total_today == 2
    end

    test "tracks success vs failure mix" do
      MetricsCollector.record_sample(100, :completed)
      MetricsCollector.record_sample(200, :completed)
      MetricsCollector.record_sample(300, :failed)
      _ = :sys.get_state(MetricsCollector)

      snap = MetricsCollector.snapshot()
      assert snap.total_today == 3
      assert_in_delta snap.success_rate, 2 / 3, 0.001
    end

    test "drops samples beyond window cap of 1000" do
      for i <- 1..1100 do
        MetricsCollector.record_sample(i, :completed)
      end

      _ = :sys.get_state(MetricsCollector)
      samples = MetricsCollector.samples()
      assert length(samples) == 1000
    end
  end

  describe "percentiles/0" do
    test "returns zero map when no samples" do
      assert MetricsCollector.percentiles() == %{p50: 0, p95: 0, p99: 0, max: 0}
    end

    test "computes percentiles from recorded samples" do
      for n <- 1..100 do
        MetricsCollector.record_sample(n, :completed)
      end

      _ = :sys.get_state(MetricsCollector)

      %{p50: p50, p95: p95, p99: p99, max: max} = MetricsCollector.percentiles()
      assert p50 in 45..55
      assert p95 in 90..100
      assert p99 in 95..100
      assert max == 100
    end
  end

  describe "sparkline_series/1" do
    test "returns empty list for unknown KPI" do
      assert MetricsCollector.sparkline_series(:totally_not_a_key) == []
    end

    test "appends to sparkline buffer as snapshots refresh" do
      for i <- 1..5 do
        MetricsCollector.record_sample(i * 10, :completed)
      end

      _ = :sys.get_state(MetricsCollector)

      series = MetricsCollector.sparkline_series(:total_today)
      assert is_list(series)
      assert length(series) >= 1
    end

    test "caps buffer at 60 points" do
      for i <- 1..80 do
        MetricsCollector.record_sample(i, :completed)
      end

      _ = :sys.get_state(MetricsCollector)
      assert length(MetricsCollector.sparkline_series(:total_today)) <= 60
    end
  end

  describe "telemetry handler" do
    test "completed event records sample" do
      :telemetry.execute(
        [:prismatic, :orchestration, :job, :completed],
        %{duration_ms: 250},
        %{job_id: "test-1", status: :completed, agent: "test_agent"}
      )

      _ = :sys.get_state(MetricsCollector)
      snap = MetricsCollector.snapshot()
      assert snap.total_today >= 1
    end

    test "failed event records sample + appends audit event" do
      :telemetry.execute(
        [:prismatic, :orchestration, :job, :failed],
        %{duration_ms: 500},
        %{job_id: "test-2", reason: "simulated failure", agent: "test_agent"}
      )

      _ = :sys.get_state(MetricsCollector)
      events = MetricsCollector.recent_events()
      assert Enum.any?(events, &(&1.event == :job_failed))
    end

    test "started event appends to audit feed without recording sample" do
      before_count = length(MetricsCollector.samples())

      :telemetry.execute(
        [:prismatic, :orchestration, :job, :started],
        %{},
        %{job_id: "test-3", agent: "test_agent"}
      )

      _ = :sys.get_state(MetricsCollector)
      after_count = length(MetricsCollector.samples())

      assert after_count == before_count
      assert Enum.any?(MetricsCollector.recent_events(), &(&1.event == :job_started))
    end
  end

  describe "maybe_broadcast (no PubSub server)" do
    test "does not crash when Prismatic.PubSub is unavailable" do
      # PubSub typically isn't running in this unit test. The refresh
      # cycle MUST tolerate that and continue.
      assert :ok == GenServer.cast(MetricsCollector, {:record_sample, 50, :completed})
      _ = :sys.get_state(MetricsCollector)
      assert MetricsCollector.snapshot().total_today >= 1
    end
  end
end
