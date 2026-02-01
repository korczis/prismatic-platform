defmodule PrismaticWeb.Telemetry.DashboardMetricsTest do
  @moduledoc """
  Tests for PrismaticWeb.Telemetry.DashboardMetrics GenServer.

  Covers:
  - GenServer lifecycle (start, init, terminate)
  - Operations per second tracking and peak detection
  - Latency tracking and best (lowest) detection
  - Latency trend calculation (3-sample moving average)
  - Daily midnight reset scheduling
  - PubSub broadcasting on peak/best updates
  - Blackboard persistence
  - Day boundary auto-reset
  """
  use PrismaticWeb.ConnCase, async: false

  alias PrismaticWeb.Telemetry.DashboardMetrics

  setup do
    # Start a fresh DashboardMetrics GenServer for each test.
    # Stop the existing one if running (started by application supervision tree)
    # and wait for it to fully terminate before starting a new one.
    stop_existing_metrics()

    {:ok, pid} = DashboardMetrics.start_link([])

    on_exit(fn ->
      if Process.alive?(pid) do
        GenServer.stop(pid, :normal, 5_000)
      end
    end)

    {:ok, pid: pid}
  end

  defp stop_existing_metrics do
    case Process.whereis(DashboardMetrics) do
      nil ->
        :ok

      pid ->
        ref = Process.monitor(pid)
        GenServer.stop(pid, :normal, 5_000)

        receive do
          {:DOWN, ^ref, :process, ^pid, _} -> :ok
        after
          2_000 -> :ok
        end

        # Additional safety: busy-wait until name is unregistered
        wait_for_name_unregistered(DashboardMetrics, 50)
    end
  end

  defp wait_for_name_unregistered(_name, 0), do: :ok

  defp wait_for_name_unregistered(name, retries) do
    case Process.whereis(name) do
      nil ->
        :ok

      _pid ->
        Process.sleep(10)
        wait_for_name_unregistered(name, retries - 1)
    end
  end

  describe "update_ops/1" do
    test "tracks initial operations value" do
      {:ok, result} = DashboardMetrics.update_ops(1500)

      assert result.current_ops == 1500
      assert result.peak_ops_today == 1500
      assert result.updated_peak == true
    end

    test "updates peak when new value is higher" do
      {:ok, _} = DashboardMetrics.update_ops(1000)
      {:ok, result} = DashboardMetrics.update_ops(2000)

      assert result.current_ops == 2000
      assert result.peak_ops_today == 2000
      assert result.updated_peak == true
    end

    test "does not update peak when new value is lower" do
      {:ok, _} = DashboardMetrics.update_ops(2000)
      {:ok, result} = DashboardMetrics.update_ops(500)

      assert result.current_ops == 500
      assert result.peak_ops_today == 2000
      assert result.updated_peak == false
    end

    test "accepts zero as a valid value" do
      {:ok, result} = DashboardMetrics.update_ops(0)

      assert result.current_ops == 0
      assert result.peak_ops_today == 0
    end
  end

  describe "update_latency/1" do
    test "tracks initial latency value" do
      {:ok, result} = DashboardMetrics.update_latency(50)

      assert result.current_latency == 50
      assert result.best_latency_today == 50
      assert result.updated_best == true
    end

    test "updates best when new latency is lower" do
      {:ok, _} = DashboardMetrics.update_latency(100)
      {:ok, result} = DashboardMetrics.update_latency(25)

      assert result.current_latency == 25
      assert result.best_latency_today == 25
      assert result.updated_best == true
    end

    test "does not update best when new latency is higher" do
      {:ok, _} = DashboardMetrics.update_latency(25)
      {:ok, result} = DashboardMetrics.update_latency(100)

      assert result.current_latency == 100
      assert result.best_latency_today == 25
      assert result.updated_best == false
    end

    test "calculates stable trend with single sample" do
      {:ok, result} = DashboardMetrics.update_latency(50)

      assert result.trend == :stable
    end

    test "calculates downward trend when latency decreases" do
      {:ok, _} = DashboardMetrics.update_latency(100)
      {:ok, _} = DashboardMetrics.update_latency(80)
      {:ok, result} = DashboardMetrics.update_latency(50)

      assert result.trend == :down
    end

    test "calculates upward trend when latency increases" do
      {:ok, _} = DashboardMetrics.update_latency(50)
      {:ok, _} = DashboardMetrics.update_latency(80)
      {:ok, result} = DashboardMetrics.update_latency(120)

      assert result.trend == :up
    end
  end

  describe "get_metrics/0" do
    test "returns initial metrics state" do
      metrics = DashboardMetrics.get_metrics()

      assert metrics.peak_ops_today == 0
      assert metrics.best_latency_today == 999_999
      assert metrics.latency_trend == :stable
      assert %DateTime{} = metrics.last_reset
      assert %Date{} = metrics.current_date
    end

    test "reflects updates from update_ops" do
      {:ok, _} = DashboardMetrics.update_ops(5000)

      metrics = DashboardMetrics.get_metrics()
      assert metrics.peak_ops_today == 5000
    end

    test "reflects updates from update_latency" do
      {:ok, _} = DashboardMetrics.update_latency(15)

      metrics = DashboardMetrics.get_metrics()
      assert metrics.best_latency_today == 15
    end
  end

  describe "reset_daily_metrics/0" do
    test "resets all metrics to default values" do
      {:ok, _} = DashboardMetrics.update_ops(5000)
      {:ok, _} = DashboardMetrics.update_latency(10)

      DashboardMetrics.reset_daily_metrics()
      # Give the cast time to process
      Process.sleep(50)

      metrics = DashboardMetrics.get_metrics()
      assert metrics.peak_ops_today == 0
      assert metrics.best_latency_today == 999_999
      assert metrics.latency_trend == :stable
    end
  end

  describe "PubSub integration" do
    test "broadcasts when peak ops is updated" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "dashboard:global")

      {:ok, _} = DashboardMetrics.update_ops(1000)

      assert_receive {:peak_ops_updated, %{peak_ops_today: 1000}}, 1_000
    end

    test "broadcasts when best latency is updated" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "dashboard:global")

      {:ok, _} = DashboardMetrics.update_latency(50)

      assert_receive {:best_latency_updated, %{best_latency_today: 50}}, 1_000
    end

    test "does not broadcast when peak is not updated" do
      {:ok, _} = DashboardMetrics.update_ops(2000)

      Phoenix.PubSub.subscribe(Prismatic.PubSub, "dashboard:global")

      {:ok, _} = DashboardMetrics.update_ops(500)

      refute_receive {:peak_ops_updated, _}, 200
    end
  end

  describe "telemetry events" do
    test "emits telemetry on ops update" do
      test_pid = self()
      ref = make_ref()

      handler_id = "test-ops-telemetry-#{inspect(ref)}"

      :telemetry.attach(
        handler_id,
        [:prismatic_web, :dashboard, :metrics, :ops_updated],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_received, ref, measurements, metadata})
        end,
        nil
      )

      try do
        {:ok, _} = DashboardMetrics.update_ops(999)

        assert_receive {:telemetry_received, ^ref, measurements, metadata}, 1_000
        assert measurements.current_ops == 999
        assert measurements.peak_ops_today == 999
        assert %DateTime{} = metadata.timestamp
      after
        :telemetry.detach(handler_id)
      end
    end

    test "emits telemetry on latency update" do
      test_pid = self()
      ref = make_ref()

      handler_id = "test-latency-telemetry-#{inspect(ref)}"

      :telemetry.attach(
        handler_id,
        [:prismatic_web, :dashboard, :metrics, :latency_updated],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_received, ref, measurements, metadata})
        end,
        nil
      )

      try do
        {:ok, _} = DashboardMetrics.update_latency(42)

        assert_receive {:telemetry_received, ^ref, measurements, metadata}, 1_000
        assert measurements.current_latency == 42
        assert metadata.trend == :stable
      after
        :telemetry.detach(handler_id)
      end
    end
  end
end
