defmodule PrismaticCrisisIntelligence.MetricsCollectorTest do
  use ExUnit.Case, async: true

  alias PrismaticCrisisIntelligence.MetricsCollector

  defp unique_name do
    :"test_metrics_collector_#{System.unique_integer([:positive])}"
  end

  defp start_collector(opts \\ []) do
    name = Keyword.get_lazy(opts, :name, &unique_name/0)
    {:ok, pid} = MetricsCollector.start_link(name: name)
    {pid, name}
  end

  describe "start_link/1" do
    test "starts with default options" do
      name = unique_name()
      assert {:ok, pid} = MetricsCollector.start_link(name: name)
      assert Process.alive?(pid)
    end

    test "starts with custom name and is discoverable" do
      name = unique_name()
      {:ok, pid} = MetricsCollector.start_link(name: name)
      assert Process.whereis(name) == pid
    end

    test "returns error when name is already registered" do
      name = unique_name()
      {:ok, _pid} = MetricsCollector.start_link(name: name)
      assert {:error, {:already_started, _}} = MetricsCollector.start_link(name: name)
    end
  end

  describe "record/4" do
    test "records a metric entry with value and empty tags" do
      {_pid, name} = start_collector()

      :ok = MetricsCollector.record(name, "latency_ms", 42.5)
      # Cast is async, give it a moment to process
      {:ok, entries} = MetricsCollector.get_metric(name, "latency_ms")

      assert length(entries) == 1
      [entry] = entries
      assert entry.name == "latency_ms"
      assert entry.value == 42.5
      assert entry.tags == %{}
      assert %DateTime{} = entry.timestamp
    end

    test "records a metric entry with tags" do
      {_pid, name} = start_collector()

      tags = %{source: "reuters", region: "eu-west"}
      :ok = MetricsCollector.record(name, "feed.latency", 100, tags)
      {:ok, entries} = MetricsCollector.get_metric(name, "feed.latency")

      assert length(entries) == 1
      assert hd(entries).tags == tags
    end

    test "records multiple entries for the same metric in reverse-chronological order" do
      {_pid, name} = start_collector()

      :ok = MetricsCollector.record(name, "score", 10.0)
      :ok = MetricsCollector.record(name, "score", 20.0)
      :ok = MetricsCollector.record(name, "score", 30.0)

      {:ok, entries} = MetricsCollector.get_metric(name, "score")

      assert length(entries) == 3
      values = Enum.map(entries, & &1.value)
      # Newest first (prepended)
      assert values == [30.0, 20.0, 10.0]
    end

    test "records zero value metric" do
      {_pid, name} = start_collector()

      :ok = MetricsCollector.record(name, "zero_metric", 0)
      {:ok, entries} = MetricsCollector.get_metric(name, "zero_metric")

      assert length(entries) == 1
      assert hd(entries).value == 0
    end

    test "records negative value metric" do
      {_pid, name} = start_collector()

      :ok = MetricsCollector.record(name, "temperature", -15.5)
      {:ok, entries} = MetricsCollector.get_metric(name, "temperature")

      assert length(entries) == 1
      assert hd(entries).value == -15.5
    end
  end

  describe "increment/3" do
    test "increments counter by 1 by default" do
      {_pid, name} = start_collector()

      :ok = MetricsCollector.increment(name, "alerts_dispatched")
      {:ok, summary} = MetricsCollector.get_summary(name)

      assert summary.counters["alerts_dispatched"] == 1
    end

    test "increments counter by arbitrary amount" do
      {_pid, name} = start_collector()

      :ok = MetricsCollector.increment(name, "feeds_processed", 5)
      {:ok, summary} = MetricsCollector.get_summary(name)

      assert summary.counters["feeds_processed"] == 5
    end

    test "accumulates across multiple increments" do
      {_pid, name} = start_collector()

      :ok = MetricsCollector.increment(name, "events", 3)
      :ok = MetricsCollector.increment(name, "events", 7)
      :ok = MetricsCollector.increment(name, "events", 1)

      {:ok, summary} = MetricsCollector.get_summary(name)

      assert summary.counters["events"] == 11
    end

    test "tracks multiple independent counters" do
      {_pid, name} = start_collector()

      :ok = MetricsCollector.increment(name, "counter_a", 10)
      :ok = MetricsCollector.increment(name, "counter_b", 20)
      :ok = MetricsCollector.increment(name, "counter_c", 30)

      {:ok, summary} = MetricsCollector.get_summary(name)

      assert summary.counters["counter_a"] == 10
      assert summary.counters["counter_b"] == 20
      assert summary.counters["counter_c"] == 30
    end
  end

  describe "get_metric/2" do
    test "returns entries for a known metric" do
      {_pid, name} = start_collector()

      :ok = MetricsCollector.record(name, "latency", 50.0)

      assert {:ok, [%{name: "latency", value: 50.0}]} =
               MetricsCollector.get_metric(name, "latency")
    end

    test "returns empty list for unknown metric" do
      {_pid, name} = start_collector()

      assert {:ok, []} = MetricsCollector.get_metric(name, "nonexistent.metric")
    end
  end

  describe "get_summary/1" do
    test "returns empty summary when no data recorded" do
      {_pid, name} = start_collector()

      {:ok, summary} = MetricsCollector.get_summary(name)

      assert summary.metrics == %{}
      assert summary.counters == %{}
    end

    test "returns aggregated stats for metrics" do
      {_pid, name} = start_collector()

      :ok = MetricsCollector.record(name, "latency", 10.0)
      :ok = MetricsCollector.record(name, "latency", 20.0)
      :ok = MetricsCollector.record(name, "latency", 30.0)

      {:ok, summary} = MetricsCollector.get_summary(name)

      latency_stats = summary.metrics["latency"]
      assert latency_stats.count == 3
      assert latency_stats.min == 10.0
      assert latency_stats.max == 30.0
      assert latency_stats.avg == 20.0
    end

    test "includes counters in summary" do
      {_pid, name} = start_collector()

      :ok = MetricsCollector.increment(name, "alerts", 42)

      {:ok, summary} = MetricsCollector.get_summary(name)

      assert summary.counters["alerts"] == 42
    end

    test "returns stats for multiple metrics simultaneously" do
      {_pid, name} = start_collector()

      :ok = MetricsCollector.record(name, "metric_a", 5.0)
      :ok = MetricsCollector.record(name, "metric_a", 15.0)
      :ok = MetricsCollector.record(name, "metric_b", 100.0)

      {:ok, summary} = MetricsCollector.get_summary(name)

      assert Map.has_key?(summary.metrics, "metric_a")
      assert Map.has_key?(summary.metrics, "metric_b")
      assert summary.metrics["metric_a"].count == 2
      assert summary.metrics["metric_a"].avg == 10.0
      assert summary.metrics["metric_b"].count == 1
      assert summary.metrics["metric_b"].avg == 100.0
    end

    test "computes correct avg with floating point values" do
      {_pid, name} = start_collector()

      :ok = MetricsCollector.record(name, "score", 0.1)
      :ok = MetricsCollector.record(name, "score", 0.2)
      :ok = MetricsCollector.record(name, "score", 0.3)

      {:ok, summary} = MetricsCollector.get_summary(name)

      assert summary.metrics["score"].avg == 0.2
    end
  end

  describe "get_status/1" do
    test "returns status map with correct structure" do
      {_pid, name} = start_collector()

      {:ok, status} = MetricsCollector.get_status(name)

      assert Map.has_key?(status, :metric_types)
      assert Map.has_key?(status, :total_entries)
      assert Map.has_key?(status, :counter_types)
      assert Map.has_key?(status, :uptime_seconds)
    end

    test "returns zero counts when freshly started" do
      {_pid, name} = start_collector()

      {:ok, status} = MetricsCollector.get_status(name)

      assert status.metric_types == 0
      assert status.total_entries == 0
      assert status.counter_types == 0
      assert status.uptime_seconds >= 0
    end

    test "reflects recorded metrics and counters in status" do
      {_pid, name} = start_collector()

      :ok = MetricsCollector.record(name, "metric_a", 1.0)
      :ok = MetricsCollector.record(name, "metric_a", 2.0)
      :ok = MetricsCollector.record(name, "metric_b", 3.0)
      :ok = MetricsCollector.increment(name, "counter_x")
      :ok = MetricsCollector.increment(name, "counter_y")

      {:ok, status} = MetricsCollector.get_status(name)

      assert status.metric_types == 2
      assert status.total_entries == 3
      assert status.counter_types == 2
    end
  end

  describe "entry bounding" do
    test "entries are bounded at max_entries per metric" do
      # The module uses @max_entries = 1000, so we use Enum.take behavior.
      # We record 1005 entries and verify only 1000 are kept.
      {_pid, name} = start_collector()

      for i <- 1..1005 do
        :ok = MetricsCollector.record(name, "bounded_metric", i * 1.0)
      end

      {:ok, entries} = MetricsCollector.get_metric(name, "bounded_metric")

      assert length(entries) == 1000
      # The newest entries should be kept (values 1005 down to 6)
      assert hd(entries).value == 1005.0
      assert List.last(entries).value == 6.0
    end
  end

  describe "multiple metrics tracked simultaneously" do
    test "tracks multiple independent metric streams" do
      {_pid, name} = start_collector()

      :ok = MetricsCollector.record(name, "feed.latency", 42.0, %{source: "reuters"})
      :ok = MetricsCollector.record(name, "threat.score", 0.87, %{type: "cyber"})
      :ok = MetricsCollector.record(name, "prediction.confidence", 0.95)

      {:ok, feed_entries} = MetricsCollector.get_metric(name, "feed.latency")
      {:ok, threat_entries} = MetricsCollector.get_metric(name, "threat.score")
      {:ok, pred_entries} = MetricsCollector.get_metric(name, "prediction.confidence")

      assert length(feed_entries) == 1
      assert length(threat_entries) == 1
      assert length(pred_entries) == 1

      assert hd(feed_entries).tags == %{source: "reuters"}
      assert hd(threat_entries).tags == %{type: "cyber"}
      assert hd(pred_entries).tags == %{}
    end
  end

  describe "edge cases" do
    test "handles integer and float values" do
      {_pid, name} = start_collector()

      :ok = MetricsCollector.record(name, "int_metric", 42)
      :ok = MetricsCollector.record(name, "float_metric", 3.14)

      {:ok, int_entries} = MetricsCollector.get_metric(name, "int_metric")
      {:ok, float_entries} = MetricsCollector.get_metric(name, "float_metric")

      assert hd(int_entries).value == 42
      assert hd(float_entries).value == 3.14
    end

    test "handles very large values" do
      {_pid, name} = start_collector()

      :ok = MetricsCollector.record(name, "big", 1_000_000_000.0)
      {:ok, entries} = MetricsCollector.get_metric(name, "big")

      assert hd(entries).value == 1_000_000_000.0
    end

    test "handles very small float values" do
      {_pid, name} = start_collector()

      :ok = MetricsCollector.record(name, "tiny", 0.000001)
      {:ok, entries} = MetricsCollector.get_metric(name, "tiny")

      assert hd(entries).value == 0.000001
    end

    test "record returns :ok immediately (cast)" do
      {_pid, name} = start_collector()
      assert :ok = MetricsCollector.record(name, "fast", 1.0)
    end

    test "increment returns :ok immediately (cast)" do
      {_pid, name} = start_collector()
      assert :ok = MetricsCollector.increment(name, "fast_counter")
    end
  end
end
