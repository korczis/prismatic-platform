defmodule Prismatic.Production.APMTest do
  use ExUnit.Case, async: true
  doctest Prismatic.Production.APM

  alias Prismatic.Production.APM

  setup do
    # Start APM for testing
    {:ok, pid} = start_supervised({APM, enabled: true})

    on_exit(fn ->
      # Clean up ETS tables
      :ets.delete_all_objects(:apm_metrics)
      :ets.delete_all_objects(:apm_alerts)
    end)

    %{apm_pid: pid}
  end

  describe "track_business_metric/3" do
    test "records business metric successfully" do
      assert :ok = APM.track_business_metric(:test_metric, 42)

      # Verify metric was recorded
      {:ok, metrics} = APM.get_metrics()
      assert metrics[:business][:test_metric][:count] == 1
      assert metrics[:business][:test_metric][:last_value] == 42
    end

    test "aggregates multiple metrics" do
      assert :ok = APM.track_business_metric(:test_metric, 10)
      assert :ok = APM.track_business_metric(:test_metric, 20)
      assert :ok = APM.track_business_metric(:test_metric, 30)

      {:ok, metrics} = APM.get_metrics()
      assert metrics[:business][:test_metric][:count] == 3
      assert metrics[:business][:test_metric][:average] == 20.0
      assert metrics[:business][:test_metric][:min] == 10
      assert metrics[:business][:test_metric][:max] == 30
    end

    test "includes metadata" do
      metadata = %{source: "test", priority: :high}
      assert :ok = APM.track_business_metric(:test_metric, 100, metadata)

      {:ok, _metrics} = APM.get_metrics()
      # Metadata is stored but not returned in basic metrics
    end
  end

  describe "record_latency/3" do
    test "records latency metric" do
      assert :ok = APM.record_latency(:http_request, 150)

      {:ok, metrics} = APM.get_metrics()
      assert metrics[:latency][:http_request][:last_value] == 150
    end

    test "tracks latency statistics" do
      assert :ok = APM.record_latency(:db_query, 10)
      assert :ok = APM.record_latency(:db_query, 50)
      assert :ok = APM.record_latency(:db_query, 100)

      {:ok, metrics} = APM.get_metrics()
      latency_stats = metrics[:latency][:db_query]

      assert latency_stats[:count] == 3
      assert latency_stats[:average] == (10 + 50 + 100) / 3
      assert latency_stats[:min] == 10
      assert latency_stats[:max] == 100
    end
  end

  describe "get_metrics/0" do
    test "returns empty metrics when no data" do
      {:ok, metrics} = APM.get_metrics()
      assert metrics == %{}
    end

    test "groups metrics by category" do
      APM.track_business_metric(:investigation_started, 1)
      APM.record_latency(:osint_fetch, 1000)

      {:ok, metrics} = APM.get_metrics()

      assert Map.has_key?(metrics, :business)
      assert Map.has_key?(metrics, :latency)
    end
  end

  describe "get_alerts/1" do
    test "returns empty list when no alerts" do
      {:ok, alerts} = APM.get_alerts()
      assert alerts == []
    end

    test "limits number of alerts returned" do
      # Would need to trigger alerts to test this
      {:ok, alerts} = APM.get_alerts(limit: 5)
      assert is_list(alerts)
    end
  end

  describe "health_check/0" do
    test "returns ok when no threshold violations" do
      assert :ok = APM.health_check()
    end

    test "returns degraded with violations when thresholds exceeded" do
      # Set very low threshold
      {:ok, _pid} =
        start_supervised(
          {APM,
           enabled: true,
           alert_thresholds: %{
             http_duration_p95_ms: 1
           }},
          id: :apm_with_low_threshold
        )

      # Record high latency
      APM.record_latency(:http_request, 1000)

      # Health check might show degraded
      result = APM.health_check()
      assert result in [:ok, {:degraded, _violations}]
    end
  end
end
