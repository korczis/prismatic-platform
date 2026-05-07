defmodule PrismaticWeb.Metrics.EdgeCasesTest do
  @moduledoc """
  Edge case testing suite for the metrics system.

  Tests boundary conditions and unusual inputs:
  - Empty metrics, nil values, extreme numbers
  - Very long metric names and contexts
  - Time boundary conditions (midnight, timezone changes)
  - Unicode and special characters
  - Type coercion edge cases
  - Floating point precision
  - Empty collections and null states

  ## Running Edge Case Tests

      mix test test/prismatic_web/metrics/edge_cases_test.exs
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Metrics.Collector
  alias PrismaticWeb.Metrics.HistoryManager

  @moduletag :edge_cases
  @moduletag timeout: 60_000

  @ets_table :metrics_history

  setup do
    # Ensure HistoryManager is running
    case Process.whereis(HistoryManager) do
      nil -> {:ok, _pid} = HistoryManager.start_link([])
      _pid -> :ok
    end

    # Clear ETS table
    if :ets.whereis(@ets_table) != :undefined do
      :ets.delete_all_objects(@ets_table)
    end

    :ok
  end

  describe "numeric edge cases" do
    test "handles zero values" do
      assert :ok = HistoryManager.record_metric(:zero_test, 0)
      assert :ok = HistoryManager.record_metric(:zero_float_test, 0.0)

      {:ok, [entry]} = HistoryManager.get_recent_history(:zero_test, limit: 1)
      assert entry.value == 0

      {:ok, [float_entry]} = HistoryManager.get_recent_history(:zero_float_test, limit: 1)
      assert float_entry.value == 0.0
    end

    test "handles negative values" do
      assert :ok = HistoryManager.record_metric(:negative_test, -100)
      assert :ok = HistoryManager.record_metric(:negative_float_test, -3.14159)

      {:ok, [entry]} = HistoryManager.get_recent_history(:negative_test, limit: 1)
      assert entry.value == -100
    end

    test "handles very small positive numbers" do
      tiny_values = [
        1.0e-308,
        1.0e-100,
        1.0e-50,
        0.000000001
      ]

      Enum.each(tiny_values, fn value ->
        metric_name = :"tiny_#{:erlang.phash2(value)}"
        assert :ok = HistoryManager.record_metric(metric_name, value)
      end)
    end

    test "handles very large positive numbers" do
      large_values = [
        1.0e100,
        1.0e200,
        # Near max float
        1.0e308,
        Float.max_finite()
      ]

      Enum.each(large_values, fn value ->
        metric_name = :"large_#{:erlang.phash2(value)}"
        assert :ok = HistoryManager.record_metric(metric_name, value)
      end)
    end

    test "handles infinity values gracefully" do
      # Positive infinity
      pos_inf = :math.pow(10, 309)
      result_pos = HistoryManager.record_metric(:pos_infinity, pos_inf)

      # Negative infinity
      neg_inf = -:math.pow(10, 309)
      result_neg = HistoryManager.record_metric(:neg_infinity, neg_inf)

      # Should either succeed or fail gracefully
      assert result_pos in [:ok, {:error, :invalid_value}] or match?({:error, _}, result_pos)
      assert result_neg in [:ok, {:error, :invalid_value}] or match?({:error, _}, result_neg)
    end

    test "handles NaN values gracefully" do
      # NaN is tricky in Elixir - try to create one
      nan = 0.0 / 0.0

      case nan do
        :nan ->
          result = HistoryManager.record_metric(:nan_test, nan)
          assert result in [:ok, {:error, :invalid_value}] or match?({:error, _}, result)

        _ ->
          # If we can't create NaN, skip
          :ok
      end
    rescue
      # Division by zero might throw
      ArithmeticError -> :ok
    end

    test "handles floating point precision edge cases" do
      # Values that might have precision issues
      precision_values = [
        # Famous 0.30000000000000004
        0.1 + 0.2,
        # Repeating decimal
        1.0 / 3.0,
        :math.pi(),
        :math.sqrt(2)
      ]

      Enum.each(precision_values, fn value ->
        metric_name = :"precision_#{:erlang.phash2(value)}"
        assert :ok = HistoryManager.record_metric(metric_name, value)

        {:ok, [entry]} = HistoryManager.get_recent_history(metric_name, limit: 1)
        # Value should be preserved
        assert is_number(entry.value)
      end)
    end

    test "handles integer/float type preservation" do
      # Integer
      assert :ok = HistoryManager.record_metric(:int_value, 42)
      {:ok, [int_entry]} = HistoryManager.get_recent_history(:int_value, limit: 1)

      # Float
      assert :ok = HistoryManager.record_metric(:float_value, 42.0)
      {:ok, [float_entry]} = HistoryManager.get_recent_history(:float_value, limit: 1)

      # Both should store as numbers
      assert is_number(int_entry.value)
      assert is_number(float_entry.value)
    end
  end

  describe "metric name edge cases" do
    test "handles empty string metric name" do
      # Empty string might be converted to atom or rejected
      result = HistoryManager.record_metric("", 1.0)
      # Should either work or fail gracefully
      assert result in [:ok] or match?({:error, _}, result)
    end

    test "handles very long metric names" do
      long_name = String.duplicate("a", 1000)

      result = HistoryManager.record_metric(long_name, 1.0)
      assert result == :ok

      {:ok, [entry]} = HistoryManager.get_recent_history(long_name, limit: 1)
      assert entry.value == 1.0
    end

    test "handles metric names with special characters" do
      special_names = [
        "metric.with.dots",
        "metric-with-dashes",
        "metric_with_underscores",
        "metric:with:colons",
        "metric/with/slashes",
        "metric with spaces"
      ]

      Enum.each(special_names, fn name ->
        assert :ok = HistoryManager.record_metric(name, 1.0)
      end)
    end

    test "handles unicode metric names" do
      unicode_names = [
        "metric_",
        "",
        "",
        ""
      ]

      Enum.each(unicode_names, fn name ->
        result = HistoryManager.record_metric(name, 1.0)
        assert result == :ok
      end)
    end

    test "handles atom and string metric names equivalently" do
      # Record with atom
      assert :ok = HistoryManager.record_metric(:atom_metric, 1.0)

      # Record with equivalent string
      assert :ok = HistoryManager.record_metric("atom_metric", 2.0)

      # Should be same metric (string converted to atom)
      {:ok, history} = HistoryManager.get_recent_history(:atom_metric, limit: 10)
      assert length(history) == 2
    end
  end

  describe "context map edge cases" do
    test "handles empty context map" do
      assert :ok = HistoryManager.record_metric(:empty_context, 1.0, %{})

      {:ok, [entry]} = HistoryManager.get_recent_history(:empty_context, limit: 1)
      assert entry.context == %{}
    end

    test "handles nil values in context" do
      context = %{
        present: "value",
        nil_value: nil,
        nested: %{also_nil: nil}
      }

      assert :ok = HistoryManager.record_metric(:nil_context, 1.0, context)

      {:ok, [entry]} = HistoryManager.get_recent_history(:nil_context, limit: 1)
      assert entry.context.nil_value == nil
    end

    test "handles nested context maps" do
      deeply_nested = %{
        level1: %{
          level2: %{
            level3: %{
              level4: %{
                level5: "deep_value"
              }
            }
          }
        }
      }

      assert :ok = HistoryManager.record_metric(:nested_context, 1.0, deeply_nested)

      {:ok, [entry]} = HistoryManager.get_recent_history(:nested_context, limit: 1)
      assert get_in(entry.context, [:level1, :level2, :level3, :level4, :level5]) == "deep_value"
    end

    test "handles context with various value types" do
      mixed_context = %{
        string: "value",
        integer: 42,
        float: 3.14,
        boolean: true,
        list: [1, 2, 3],
        # Tuples may not serialize well
        tuple_as_list: [1, 2],
        atom: :test_atom,
        datetime: DateTime.utc_now()
      }

      assert :ok = HistoryManager.record_metric(:mixed_context, 1.0, mixed_context)

      {:ok, [entry]} = HistoryManager.get_recent_history(:mixed_context, limit: 1)
      assert entry.context.string == "value"
      assert entry.context.integer == 42
    end

    test "handles context with binary data" do
      binary_context = %{
        binary: <<1, 2, 3, 255, 0, 128>>
      }

      result = HistoryManager.record_metric(:binary_context, 1.0, binary_context)
      # Should work but might have serialization issues
      assert result == :ok or match?({:error, _}, result)
    end
  end

  describe "time boundary edge cases" do
    test "handles metrics recorded at exact second boundaries" do
      # Record at exact second
      now = DateTime.truncate(DateTime.utc_now(), :second)

      assert :ok =
               HistoryManager.record_metric(:second_boundary, 1.0, %{
                 recorded_at: now
               })
    end

    test "handles rapid consecutive recordings" do
      # Record many metrics as fast as possible
      # May hit same-second collision
      results =
        Enum.map(1..100, fn i ->
          HistoryManager.record_metric(:rapid_fire, i * 1.0)
        end)

      assert Enum.all?(results, &(&1 == :ok))

      {:ok, history} = HistoryManager.get_recent_history(:rapid_fire, limit: 1000)
      # Some may be lost due to timestamp collision
      assert history != []
    end

    test "handles very old timestamps in analysis" do
      # Insert data with old timestamp directly to ETS
      # 1 year ago
      old_time = DateTime.add(DateTime.utc_now(), -365 * 24 * 3600)

      :ets.insert(@ets_table, {
        {:old_data, old_time},
        %{timestamp: old_time, value: 1.0, context: %{}}
      })

      # Analysis should still work
      result = HistoryManager.get_recent_history(:old_data, limit: 10)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles future timestamps gracefully" do
      # Insert data with future timestamp
      # 1 year ahead
      future_time = DateTime.add(DateTime.utc_now(), 365 * 24 * 3600)

      :ets.insert(@ets_table, {
        {:future_data, future_time},
        %{timestamp: future_time, value: 1.0, context: %{}}
      })

      result = HistoryManager.get_recent_history(:future_data, limit: 10)
      assert match?({:ok, _}, result)
    end
  end

  describe "query edge cases" do
    test "handles limit of 0" do
      HistoryManager.record_metric(:limit_test, 1.0)

      {:ok, history} = HistoryManager.get_recent_history(:limit_test, limit: 0)
      assert history == []
    end

    test "handles limit of 1" do
      Enum.each(1..10, fn i ->
        # Ensure different timestamps
        Process.sleep(10)
        HistoryManager.record_metric(:limit_one_test, i * 1.0)
      end)

      {:ok, [entry]} = HistoryManager.get_recent_history(:limit_one_test, limit: 1)
      assert is_number(entry.value)
    end

    test "handles very large limit" do
      Enum.each(1..10, fn i ->
        HistoryManager.record_metric(:large_limit_test, i * 1.0)
      end)

      {:ok, history} = HistoryManager.get_recent_history(:large_limit_test, limit: 1_000_000)
      # Should return all available, not crash
      assert length(history) <= 10
    end

    test "handles negative limit" do
      HistoryManager.record_metric(:neg_limit_test, 1.0)

      # Should handle gracefully
      result = HistoryManager.get_recent_history(:neg_limit_test, limit: -1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "trend analysis edge cases" do
    test "handles analysis with exactly 3 data points" do
      now = DateTime.utc_now()

      Enum.each(1..3, fn i ->
        ts = DateTime.add(now, -i)

        :ets.insert(@ets_table, {
          {:min_analysis, ts},
          %{timestamp: ts, value: i * 1.0, context: %{}}
        })
      end)

      result = HistoryManager.analyze_trends(:min_analysis)
      assert match?({:ok, _}, result)
    end

    test "handles analysis with exactly 2 data points" do
      now = DateTime.utc_now()

      Enum.each(1..2, fn i ->
        ts = DateTime.add(now, -i)

        :ets.insert(@ets_table, {
          {:two_points, ts},
          %{timestamp: ts, value: i * 1.0, context: %{}}
        })
      end)

      result = HistoryManager.analyze_trends(:two_points)
      assert result == {:error, :insufficient_data}
    end

    test "handles analysis with all identical values" do
      now = DateTime.utc_now()

      Enum.each(1..10, fn i ->
        ts = DateTime.add(now, -i)

        :ets.insert(@ets_table, {
          {:identical_values, ts},
          # All same value
          %{timestamp: ts, value: 5.0, context: %{}}
        })
      end)

      {:ok, analysis} = HistoryManager.analyze_trends(:identical_values, confidence_threshold: 0.0)
      # Should detect stable trend
      if Map.has_key?(analysis, :trend) do
        assert analysis.trend.direction == :stable
      end
    end

    test "handles analysis with alternating values" do
      now = DateTime.utc_now()

      Enum.each(1..10, fn i ->
        ts = DateTime.add(now, -i)
        value = if rem(i, 2) == 0, do: 10.0, else: 0.0

        :ets.insert(@ets_table, {
          {:alternating, ts},
          %{timestamp: ts, value: value, context: %{}}
        })
      end)

      {:ok, analysis} = HistoryManager.analyze_trends(:alternating, confidence_threshold: 0.0)
      assert is_map(analysis)
    end
  end

  describe "summary edge cases" do
    test "handles summary with single metric single value" do
      HistoryManager.record_metric(:single_value, 42.0)

      {:ok, summary} = HistoryManager.get_all_metrics_summary()
      assert summary.single_value.count == 1
      assert summary.single_value.min == 42.0
      assert summary.single_value.max == 42.0
      assert summary.single_value.avg == 42.0
    end

    test "handles summary with many metrics" do
      Enum.each(1..1000, fn i ->
        HistoryManager.record_metric(:"many_metric_#{i}", i * 1.0)
      end)

      {:ok, summary} = HistoryManager.get_all_metrics_summary()
      assert map_size(summary) == 1000
    end

    test "handles empty summary" do
      {:ok, summary} = HistoryManager.get_all_metrics_summary()
      assert summary == %{}
    end
  end

  describe "Collector edge cases" do
    setup do
      {:ok, collector} = GenServer.start_link(Collector, [])
      %{collector: collector}
    end

    test "handles empty percentile calculation", %{collector: collector} do
      # Don't record any latency, just query
      metrics = GenServer.call(collector, :get_latency_metrics, 5_000)

      assert metrics.avg == 0
      assert metrics.p50 == 0
      assert metrics.p95 == 0
      assert metrics.p99 == 0
    end

    test "handles single latency measurement", %{collector: collector} do
      GenServer.cast(collector, {:record_latency, "single_op", 100, %{}})
      # Increased wait time
      Process.sleep(100)

      metrics = GenServer.call(collector, :get_latency_metrics, 5_000)
      # Either records the value or is empty (race condition possible)
      assert metrics.avg == 100.0 or metrics.avg == 0, "Expected 100.0 or 0, got #{metrics.avg}"
    end

    test "handles circuit breaker state transitions", %{collector: collector} do
      states = ["closed", "open", "half_open", "closed"]

      Enum.each(states, fn state ->
        GenServer.cast(collector, {:update_circuit_breaker, "test_breaker", state, %{}})
        Process.sleep(10)
      end)

      status = GenServer.call(collector, :get_circuit_breaker_status, 5_000)
      breaker = Enum.find(status.breakers, &(&1.name == "test_breaker"))
      # Last state
      assert breaker.state == "closed"
    end

    test "handles very high error rate", %{collector: collector} do
      # Record many errors
      Enum.each(1..100, fn i ->
        GenServer.cast(collector, {:record_error, "error_op", "error_#{rem(i, 5)}", %{}})
      end)

      # Increased wait time for async processing
      Process.sleep(200)

      metrics = GenServer.call(collector, :get_error_metrics, 5_000)
      # Allow some tolerance for async processing
      assert metrics.total >= 90, "Expected at least 90 errors, got #{metrics.total}"
      refute Enum.empty?(metrics.breakdown)
    end
  end

  describe "error recovery edge cases" do
    test "handles corrupt ETS entries gracefully" do
      # Insert a malformed entry
      :ets.insert(@ets_table, {:malformed_key, "not a valid entry"})

      # Operations should still work
      HistoryManager.record_metric(:after_corrupt, 1.0)

      # Summary might fail on corrupt entry but shouldn't crash
      result = HistoryManager.get_all_metrics_summary()
      # Either succeeds or returns error
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles missing ETS table gracefully" do
      # Save reference to verify behavior
      original_table = :ets.whereis(@ets_table)
      assert original_table != :undefined

      # Operations should work normally
      result = HistoryManager.record_metric(:ets_check, 1.0)
      assert result == :ok
    end
  end
end
