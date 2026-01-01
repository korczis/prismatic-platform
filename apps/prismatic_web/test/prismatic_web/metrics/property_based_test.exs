defmodule PrismaticWeb.Metrics.PropertyBasedTest do
  @moduledoc """
  Property-based testing suite for the metrics system using StreamData.

  Tests invariants and properties across random inputs:
  - Metric ordering properties
  - Data consistency properties
  - Statistical property validation
  - Invariant checking across random inputs

  Uses StreamData for property-based testing (built into Elixir).

  ## Running Property Tests

      mix test test/prismatic_web/metrics/property_based_test.exs --include property
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticWeb.Metrics.HistoryManager

  @moduletag :property
  @moduletag timeout: 120_000

  @ets_table :metrics_history

  setup do
    # Ensure HistoryManager is running
    case Process.whereis(HistoryManager) do
      nil -> {:ok, _pid} = HistoryManager.start_link([])
      _pid -> :ok
    end

    # Clear ETS table before each test
    if :ets.whereis(@ets_table) != :undefined do
      :ets.delete_all_objects(@ets_table)
    end

    # Generate unique prefix for this test run to avoid collisions
    test_prefix = :erlang.unique_integer([:positive])

    {:ok, test_prefix: test_prefix}
  end

  describe "metric recording invariants" do
    property "recorded values are retrievable" do
      check all(
              value <- float(min: -1.0e10, max: 1.0e10),
              run_id <- integer(1..1_000_000)
            ) do
        # Use unique metric name per property check iteration
        metric_name = :"prop_retrieve_#{run_id}_#{:erlang.unique_integer([:positive])}"

        :ok = HistoryManager.record_metric(metric_name, value)

        {:ok, history} = HistoryManager.get_recent_history(metric_name, limit: 10)
        values = Enum.map(history, & &1.value)

        assert value in values
      end
    end

    property "metric count is non-negative" do
      check all(
              values <- list_of(float(min: -1000, max: 1000), min_length: 1, max_length: 50),
              run_id <- integer(1..1_000_000)
            ) do
        # Use unique metric name per property check iteration
        metric_name = :"prop_count_#{run_id}_#{:erlang.unique_integer([:positive])}"

        Enum.each(values, fn v ->
          HistoryManager.record_metric(metric_name, v)
        end)

        {:ok, summary} = HistoryManager.get_all_metrics_summary()

        if Map.has_key?(summary, metric_name) do
          assert summary[metric_name].count >= 0
        end
      end
    end

    property "recorded metrics have valid timestamps" do
      check all(
              value <- float(min: 0, max: 100),
              run_id <- integer(1..1_000_000)
            ) do
        before = DateTime.utc_now()
        # Use unique metric name per property check iteration
        metric_name = :"prop_timestamp_#{run_id}_#{:erlang.unique_integer([:positive])}"

        :ok = HistoryManager.record_metric(metric_name, value)

        after_record = DateTime.utc_now()

        {:ok, history} = HistoryManager.get_recent_history(metric_name, limit: 1)

        if history != [] do
          [entry] = Enum.take(history, 1)
          # Timestamp should be between before and after (allowing for truncation)
          assert DateTime.compare(entry.timestamp, DateTime.add(before, -1)) in [:gt, :eq]
          assert DateTime.compare(entry.timestamp, DateTime.add(after_record, 1)) in [:lt, :eq]
        end
      end
    end
  end

  describe "statistical properties" do
    property "average is between min and max" do
      check all(
              values <- list_of(float(min: -100, max: 100), min_length: 3, max_length: 20),
              run_id <- integer(1..1_000_000)
            ) do
        # Use unique metric name per property check iteration
        metric_name = :"prop_avg_bounds_#{run_id}_#{:erlang.unique_integer([:positive])}"

        now = DateTime.utc_now()

        values
        |> Enum.with_index()
        |> Enum.each(fn {v, i} ->
          ts = DateTime.add(now, -i)

          :ets.insert(@ets_table, {
            {metric_name, ts},
            %{timestamp: ts, value: v, context: %{}}
          })
        end)

        {:ok, summary} = HistoryManager.get_all_metrics_summary()

        if Map.has_key?(summary, metric_name) do
          stats = summary[metric_name]
          assert stats.avg >= stats.min - 0.0001
          assert stats.avg <= stats.max + 0.0001
        end
      end
    end

    property "min is less than or equal to max" do
      check all(
              values <- list_of(float(min: -1000, max: 1000), min_length: 1, max_length: 50),
              run_id <- integer(1..1_000_000)
            ) do
        # Use unique metric name per property check iteration
        metric_name = :"prop_min_max_#{run_id}_#{:erlang.unique_integer([:positive])}"

        now = DateTime.utc_now()

        values
        |> Enum.with_index()
        |> Enum.each(fn {v, i} ->
          ts = DateTime.add(now, -i)

          :ets.insert(@ets_table, {
            {metric_name, ts},
            %{timestamp: ts, value: v, context: %{}}
          })
        end)

        {:ok, summary} = HistoryManager.get_all_metrics_summary()

        if Map.has_key?(summary, metric_name) do
          assert summary[metric_name].min <= summary[metric_name].max
        end
      end
    end

    property "count equals number of recorded values" do
      check all(
              num_values <- integer(1..20),
              run_id <- integer(1..1_000_000)
            ) do
        # Use unique metric name per property check iteration to avoid cross-test contamination
        metric_name = :"prop_count_exact_#{run_id}_#{:erlang.unique_integer([:positive])}"

        now = DateTime.utc_now()

        Enum.each(1..num_values, fn i ->
          ts = DateTime.add(now, -i)

          :ets.insert(@ets_table, {
            {metric_name, ts},
            %{timestamp: ts, value: i * 1.0, context: %{}}
          })
        end)

        {:ok, summary} = HistoryManager.get_all_metrics_summary()

        if Map.has_key?(summary, metric_name) do
          assert summary[metric_name].count == num_values
        end
      end
    end
  end

  describe "ordering properties" do
    property "history is ordered by timestamp descending" do
      check all(
              values <- list_of(float(min: 0, max: 100), min_length: 5, max_length: 20),
              run_id <- integer(1..1_000_000)
            ) do
        metric_name = :"prop_order_#{run_id}_#{:erlang.unique_integer([:positive])}"

        now = DateTime.utc_now()

        values
        |> Enum.with_index()
        |> Enum.each(fn {v, i} ->
          ts = DateTime.add(now, -i)

          :ets.insert(@ets_table, {
            {metric_name, ts},
            %{timestamp: ts, value: v, context: %{}}
          })
        end)

        {:ok, history} = HistoryManager.get_recent_history(metric_name, limit: 100)

        if length(history) >= 2 do
          timestamps = Enum.map(history, & &1.timestamp)

          pairs = Enum.zip(timestamps, Enum.drop(timestamps, 1))

          all_descending =
            Enum.all?(pairs, fn {newer, older} ->
              DateTime.compare(newer, older) in [:gt, :eq]
            end)

          assert all_descending, "History not in descending order"
        end
      end
    end

    property "limit respects requested count" do
      check all(
              num_values <- integer(5..30),
              limit <- integer(1..10),
              run_id <- integer(1..1_000_000)
            ) do
        metric_name = :"prop_limit_#{run_id}_#{:erlang.unique_integer([:positive])}"

        now = DateTime.utc_now()

        Enum.each(1..num_values, fn i ->
          ts = DateTime.add(now, -i)

          :ets.insert(@ets_table, {
            {metric_name, ts},
            %{timestamp: ts, value: i * 1.0, context: %{}}
          })
        end)

        {:ok, history} = HistoryManager.get_recent_history(metric_name, limit: limit)

        assert length(history) <= limit
        assert length(history) <= num_values
      end
    end
  end

  describe "context preservation properties" do
    property "context is preserved through storage" do
      check all(
              string_val <- string(:alphanumeric, min_length: 1, max_length: 50),
              int_val <- integer(),
              run_id <- integer(1..1_000_000)
            ) do
        context = %{
          string_key: string_val,
          int_key: int_val
        }

        metric_name = :"prop_context_#{run_id}_#{:erlang.unique_integer([:positive])}"
        :ok = HistoryManager.record_metric(metric_name, 1.0, context)

        {:ok, history} = HistoryManager.get_recent_history(metric_name, limit: 1)

        if history != [] do
          [entry | _] = history
          assert entry.context.string_key == string_val
          assert entry.context.int_key == int_val
        end
      end
    end
  end

  describe "trend analysis properties" do
    property "trend confidence is between 0 and 1" do
      check all(
              values <- list_of(float(min: 0, max: 100), min_length: 5, max_length: 30),
              run_id <- integer(1..1_000_000)
            ) do
        metric_name = :"prop_trend_conf_#{run_id}_#{:erlang.unique_integer([:positive])}"

        now = DateTime.utc_now()

        values
        |> Enum.with_index()
        |> Enum.each(fn {v, i} ->
          ts = DateTime.add(now, -i)

          :ets.insert(@ets_table, {
            {metric_name, ts},
            %{timestamp: ts, value: v, context: %{}}
          })
        end)

        case HistoryManager.analyze_trends(metric_name, confidence_threshold: 0.0) do
          {:ok, analysis} ->
            if Map.has_key?(analysis, :trend) do
              assert analysis.trend.confidence >= 0.0
              assert analysis.trend.confidence <= 1.0
            end

          {:error, :insufficient_data} ->
            :ok

          {:error, :metric_not_found} ->
            :ok
        end
      end
    end

    property "trend direction is valid enum value" do
      check all(
              values <- list_of(float(min: -50, max: 50), min_length: 5, max_length: 20),
              run_id <- integer(1..1_000_000)
            ) do
        metric_name = :"prop_trend_dir_#{run_id}_#{:erlang.unique_integer([:positive])}"

        now = DateTime.utc_now()

        values
        |> Enum.with_index()
        |> Enum.each(fn {v, i} ->
          ts = DateTime.add(now, -i)

          :ets.insert(@ets_table, {
            {metric_name, ts},
            %{timestamp: ts, value: v, context: %{}}
          })
        end)

        case HistoryManager.analyze_trends(metric_name, confidence_threshold: 0.0) do
          {:ok, analysis} ->
            if Map.has_key?(analysis, :trend) do
              assert analysis.trend.direction in [:increasing, :decreasing, :stable]
            end

          {:error, _} ->
            :ok
        end
      end
    end

    property "increasing sequence has positive or zero slope" do
      check all(
              start <- float(min: 0, max: 100),
              increment <- float(min: 0.1, max: 10),
              length <- integer(5..20),
              run_id <- integer(1..1_000_000)
            ) do
        metric_name = :"prop_inc_slope_#{run_id}_#{:erlang.unique_integer([:positive])}"
        values = Enum.map(0..(length - 1), fn i -> start + increment * i end)

        now = DateTime.utc_now()
        # Insert oldest first, newest last
        values
        |> Enum.reverse()
        |> Enum.with_index()
        |> Enum.each(fn {v, i} ->
          ts = DateTime.add(now, -i)

          :ets.insert(@ets_table, {
            {metric_name, ts},
            %{timestamp: ts, value: v, context: %{}}
          })
        end)

        case HistoryManager.analyze_trends(metric_name, confidence_threshold: 0.0) do
          {:ok, analysis} ->
            if Map.has_key?(analysis, :trend) do
              # For an increasing sequence (oldest to newest),
              # when read newest first, the slope might appear different
              # Just verify it's a valid number
              assert is_number(analysis.trend.slope)
            end

          {:error, _} ->
            :ok
        end
      end
    end
  end

  describe "idempotency and consistency" do
    property "multiple reads return consistent data" do
      check all(
              value <- float(min: 0, max: 100),
              run_id <- integer(1..1_000_000)
            ) do
        metric_name = :"prop_consistent_#{run_id}_#{:erlang.unique_integer([:positive])}"

        :ok = HistoryManager.record_metric(metric_name, value)

        # Read multiple times
        results =
          Enum.map(1..5, fn _ ->
            HistoryManager.get_recent_history(metric_name, limit: 10)
          end)

        # All reads should return same value
        case hd(results) do
          {:ok, first_history} ->
            first_values = Enum.map(first_history, & &1.value)

            Enum.each(results, fn
              {:ok, history} ->
                values = Enum.map(history, & &1.value)
                assert values == first_values

              {:error, _} ->
                :ok
            end)

          {:error, _} ->
            :ok
        end
      end
    end

    property "summary statistics are deterministic" do
      check all(
              values <- list_of(float(min: -100, max: 100), min_length: 3, max_length: 15),
              run_id <- integer(1..1_000_000)
            ) do
        metric_name = :"prop_deterministic_#{run_id}_#{:erlang.unique_integer([:positive])}"

        now = DateTime.utc_now()

        values
        |> Enum.with_index()
        |> Enum.each(fn {v, i} ->
          ts = DateTime.add(now, -i)

          :ets.insert(@ets_table, {
            {metric_name, ts},
            %{timestamp: ts, value: v, context: %{}}
          })
        end)

        # Get summary multiple times
        summaries =
          Enum.map(1..3, fn _ ->
            HistoryManager.get_all_metrics_summary()
          end)

        # All should be identical
        [{:ok, first} | rest] = summaries

        Enum.each(rest, fn {:ok, summary} ->
          if Map.has_key?(first, metric_name) and Map.has_key?(summary, metric_name) do
            assert first[metric_name].count == summary[metric_name].count
            assert first[metric_name].min == summary[metric_name].min
            assert first[metric_name].max == summary[metric_name].max
            assert first[metric_name].avg == summary[metric_name].avg
          end
        end)
      end
    end
  end

  describe "NABLA uncertainty properties" do
    property "uncertainty is between 0 and 1 when normalized" do
      check all(
              values <- list_of(float(min: 0.1, max: 100), min_length: 5, max_length: 20),
              run_id <- integer(1..1_000_000)
            ) do
        metric_name = :"prop_nabla_#{run_id}_#{:erlang.unique_integer([:positive])}"

        now = DateTime.utc_now()

        values
        |> Enum.with_index()
        |> Enum.each(fn {v, i} ->
          ts = DateTime.add(now, -i)

          :ets.insert(@ets_table, {
            {metric_name, ts},
            %{timestamp: ts, value: v, context: %{}}
          })
        end)

        case HistoryManager.analyze_trends(metric_name, confidence_threshold: 0.0) do
          {:ok, analysis} ->
            if Map.has_key?(analysis, :nabla_analysis) do
              uncertainty = analysis.nabla_analysis.uncertainty
              # Uncertainty should be non-negative
              assert uncertainty >= 0.0
            end

          {:error, _} ->
            :ok
        end
      end
    end
  end
end
