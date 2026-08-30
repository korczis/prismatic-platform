defmodule Prismatic.Production.APMTest do
  # async: false — APM is a singleton registered as `name: __MODULE__` and started
  # by Prismatic.Production.Supervisor, and these tests mutate the shared
  # :apm_metrics / :apm_alerts ETS tables. Running them concurrently with anything
  # else that touches APM would interleave.
  use ExUnit.Case, async: false

  alias Prismatic.Production.APM

  setup do
    # APM is already running under the application's supervision tree, so
    # start_supervised/1 answers {:error, {:already_started, pid}}. The previous
    # `{:ok, pid} = ...` match therefore raised in setup and failed all 16 tests —
    # invisibly, because a doctest defect kept this module from compiling at all.
    pid =
      case start_supervised({APM, enabled: true}) do
        {:ok, pid} -> pid
        {:error, {:already_started, pid}} -> pid
      end

    # Clear BEFORE each test, not only after. APM is a process-global singleton and
    # the application itself records into these tables, so a test that asserts an
    # exact count (count == 3) saw everything accumulated by the app and by earlier
    # tests — 483 samples in one observed run. Clearing on_exit alone cannot fix
    # that, because it does not control what ran before this file.
    :ets.delete_all_objects(:apm_metrics)
    :ets.delete_all_objects(:apm_alerts)

    on_exit(fn ->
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
      # This test used to start a SECOND APM with a low threshold via
      # `start_supervised(..., id: :apm_with_low_threshold)`. That can never work:
      # APM registers as `name: __MODULE__`, so a distinct child id does not give a
      # distinct process — the call returns {:error, {:already_started, _}}. The
      # assertion that followed accepted BOTH values health_check/0 can return
      # (:ok and {:degraded, _}), so it could not have failed either way.
      #
      # Drive the real threshold instead. get_metric_value/2 maps
      # :http_duration_p95_ms to the MAX recorded :http_request latency, and the
      # default threshold is 500ms, so one high sample breaches it deterministically.
      APM.record_latency(:http_request, 5_000)

      # record_latency/2 casts; wait for the write to land before asserting.
      _ = APM.get_metrics()

      assert {:degraded, violations} = APM.health_check()

      assert Enum.any?(violations, &String.contains?(&1, "http_duration_p95_ms")),
             "expected an http_duration_p95_ms violation, got: #{inspect(violations)}"
    end
  end
end
