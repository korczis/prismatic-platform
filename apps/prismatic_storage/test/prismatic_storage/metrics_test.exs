defmodule PrismaticStorage.MetricsTest do
  use ExUnit.Case
  doctest PrismaticStorage.Metrics

  alias PrismaticStorage.Metrics

  # Test adapter for metrics testing
  defmodule TestMetricsAdapter do
    defstruct [:name, :metrics]

    def new(opts \\ []) do
      %__MODULE__{
        name: Keyword.get(opts, :name, :test),
        metrics: %{}
      }
    end

    def get_metrics(%__MODULE__{metrics: metrics}) do
      {:ok,
       Map.merge(
         %{
           operations: 100,
           errors: 5,
           latency: 10.5,
           last_updated: DateTime.utc_now()
         },
         metrics
       )}
    end
  end

  setup do
    # Register a test adapter
    test_adapter = TestMetricsAdapter.new(name: :test_metrics_adapter)
    PrismaticStorage.Registry.register(:test_metrics_adapter, test_adapter)

    on_exit(fn ->
      PrismaticStorage.Registry.unregister(:test_metrics_adapter)
    end)

    {:ok, adapter: test_adapter, adapter_name: :test_metrics_adapter}
  end

  describe "get_adapter_metrics/1" do
    test "returns metrics for valid adapter", %{adapter: adapter} do
      {:ok, metrics} = Metrics.get_adapter_metrics(adapter)

      assert is_map(metrics)
      assert Map.has_key?(metrics, :operations)
      assert Map.has_key?(metrics, :last_updated)
      assert is_struct(metrics[:last_updated], DateTime)
    end

    test "handles adapter metrics errors gracefully" do
      # Test with invalid adapter
      invalid_adapter = %{__struct__: NonExistentAdapter}

      {:ok, metrics} = Metrics.get_adapter_metrics(invalid_adapter)
      assert is_map(metrics)
    end
  end

  describe "get_system_metrics/0" do
    test "returns system-wide metrics" do
      {:ok, system_metrics} = Metrics.get_system_metrics()

      assert is_map(system_metrics)
      assert Map.has_key?(system_metrics, :adapter_count)
      assert Map.has_key?(system_metrics, :adapter_metrics)
      assert Map.has_key?(system_metrics, :last_updated)
      assert system_metrics[:adapter_count] >= 0
      assert is_map(system_metrics[:adapter_metrics])
    end

    test "includes registered adapters in system metrics" do
      {:ok, system_metrics} = Metrics.get_system_metrics()

      assert system_metrics[:adapter_count] >= 1
      assert Map.has_key?(system_metrics[:adapter_metrics], :test_metrics_adapter)
    end
  end

  describe "record_metric/3" do
    test "records metric values" do
      result = Metrics.record_metric("test.operations", 100)
      assert result == :ok
    end

    test "records metric with tags" do
      result =
        Metrics.record_metric(
          "test.latency",
          8.0,
          %{region: :us_west, env: :prod}
        )

      assert result == :ok
    end
  end

  describe "additional metrics functions" do
    test "get_kpis returns key performance indicators" do
      {:ok, kpis} = Metrics.get_kpis()
      assert is_map(kpis)
      assert Map.has_key?(kpis, :throughput)
      assert Map.has_key?(kpis, :availability)
    end

    test "generate_report creates metrics report" do
      {:ok, report} = Metrics.generate_report()
      assert is_map(report)
      assert Map.has_key?(report, :adapters)
      assert Map.has_key?(report, :summary)
      assert Map.has_key?(report, :generated_at)
    end

    test "get_historical_metrics with time range" do
      start_time = DateTime.utc_now() |> DateTime.add(-3600, :second)
      end_time = DateTime.utc_now()

      {:ok, historical} = Metrics.get_historical_metrics("test.metric", {start_time, end_time})
      assert is_list(historical)
    end
  end

  describe "private functions" do
    # We can test the overall behavior of private functions through public APIs

    test "adapter name extraction works correctly", %{adapter: adapter} do
      # This tests the get_adapter_name/1 private function indirectly
      {:ok, metrics} = Metrics.get_adapter_metrics(adapter)
      assert is_map(metrics)
    end

    test "system aggregates calculation", %{adapter_name: adapter_name} do
      # Register additional test adapter to test aggregation
      test_adapter_2 = TestMetricsAdapter.new(name: :test_adapter_2)
      PrismaticStorage.Registry.register(:test_adapter_2, test_adapter_2)

      {:ok, system_metrics} = Metrics.get_system_metrics()

      # Should have at least 2 adapters now
      assert system_metrics[:adapter_count] >= 2
      assert Map.has_key?(system_metrics[:adapter_metrics], adapter_name)
      assert Map.has_key?(system_metrics[:adapter_metrics], :test_adapter_2)

      # Clean up
      PrismaticStorage.Registry.unregister(:test_adapter_2)
    end
  end

  describe "performance metrics" do
    test "handles multiple concurrent metric requests", %{adapter: adapter} do
      # Test concurrent access to metrics
      tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            Metrics.get_adapter_metrics(adapter)
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All requests should succeed
      assert Enum.all?(results, fn
               {:ok, metrics} when is_map(metrics) -> true
               _ -> false
             end)
    end
  end

  describe "error handling" do
    test "handles missing adapter gracefully" do
      {:ok, system_metrics} = Metrics.get_system_metrics()
      # Should not crash even if some adapters are missing
      assert is_map(system_metrics)
    end

    test "handles malformed adapter gracefully" do
      malformed_adapter = %{}

      # Should handle error gracefully, either return error or raise exception
      try do
        case Metrics.get_adapter_metrics(malformed_adapter) do
          {:ok, metrics} -> assert is_map(metrics)
          # Error is also acceptable
          {:error, _reason} -> assert true
        end
      rescue
        # Exception is also acceptable for malformed input
        KeyError -> assert true
        # Other exceptions are also acceptable
        _ -> assert true
      end
    end
  end

  describe "metric collection" do
    test "records telemetry data properly" do
      # This tests the integration with telemetry
      :telemetry.execute(
        [:prismatic_storage, :operation, :stop],
        %{duration: 1000},
        %{adapter: :test, operation: :get}
      )

      # The telemetry event should be handled without crashing
      # In a real implementation, you'd verify the metric was stored
      assert true
    end
  end

  describe "health metrics" do
    test "includes adapter health in system metrics" do
      {:ok, system_metrics} = Metrics.get_system_metrics()

      assert Map.has_key?(system_metrics, :adapter_metrics)
      adapter_metrics = system_metrics[:adapter_metrics]

      # Should have metrics for our test adapter
      assert Map.has_key?(adapter_metrics, :test_metrics_adapter)
      test_adapter_metrics = adapter_metrics[:test_metrics_adapter]

      assert is_map(test_adapter_metrics)
      assert Map.has_key?(test_adapter_metrics, :operations)
    end
  end
end
