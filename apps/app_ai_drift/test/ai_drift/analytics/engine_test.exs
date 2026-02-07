defmodule AppAiDrift.Analytics.EngineTest do
  use AppAiDrift.DataCase
  alias AppAiDrift.Analytics.Engine
  alias AppAiDrift.Storage.EventStore

  describe "calculate_trends/1" do
    setup do
      # Create test events with different metrics
      system_id = "test-system"
      tenant_id = "test-tenant"
      base_time = DateTime.utc_now() |> DateTime.add(-7, :day)

      events =
        for i <- 0..6 do
          {:ok, event} =
            EventStore.insert_event(%{
              decision_id: Ecto.UUID.generate(),
              decision_type: "inference",
              event_type: "inference",
              system_id: system_id,
              tenant_id: tenant_id,
              timestamp: DateTime.add(base_time, i, :day),
              payload: %{
                "confidence" => 0.5 + i * 0.05,
                "accuracy" => 0.8 + i * 0.02,
                "response_time" => 100 + i * 10
              },
              metadata: %{}
            })

          event
        end

      {:ok, %{events: events, system_id: system_id, tenant_id: tenant_id}}
    end

    test "calculates trend for confidence metric", %{system_id: system_id, tenant_id: tenant_id} do
      params = %{
        "system_id" => system_id,
        "tenant_id" => tenant_id,
        "metric" => "confidence"
      }

      assert {:ok, result} = Engine.calculate_trends(params)
      assert result.system_id == system_id
      assert result.tenant_id == tenant_id
      assert result.metric == "confidence"
      assert length(result.data_points) > 0
      assert result.trend in ["increasing", "decreasing", "stable"]
      assert is_float(result.statistics.mean)
      assert is_float(result.statistics.std)
      assert is_float(result.statistics.slope)
    end

    test "handles date range parameters", %{system_id: system_id, tenant_id: tenant_id} do
      start_date = DateTime.utc_now() |> DateTime.add(-5, :day) |> DateTime.to_iso8601()
      end_date = DateTime.utc_now() |> DateTime.to_iso8601()

      params = %{
        "system_id" => system_id,
        "tenant_id" => tenant_id,
        "metric" => "accuracy",
        "start_date" => start_date,
        "end_date" => end_date
      }

      assert {:ok, result} = Engine.calculate_trends(params)
      assert result.period.start == start_date
      assert String.starts_with?(result.period.end, String.slice(end_date, 0, 10))
    end

    test "returns error for invalid date format" do
      params = %{
        "system_id" => "test",
        "tenant_id" => "test",
        "metric" => "confidence",
        "start_date" => "not-a-date"
      }

      assert {:error, :invalid_date_format} = Engine.calculate_trends(params)
    end

    test "handles empty data gracefully", %{system_id: _system_id, tenant_id: tenant_id} do
      params = %{
        "system_id" => "nonexistent",
        "tenant_id" => tenant_id,
        "metric" => "confidence"
      }

      assert {:ok, result} = Engine.calculate_trends(params)
      assert result.data_points == []
      assert result.statistics.mean == 0.0
      assert result.statistics.std == 0.0
      assert result.statistics.slope == 0.0
    end
  end

  describe "calculate_distribution/1" do
    setup do
      # Create events with varying confidence values
      system_id = "dist-system"
      tenant_id = "dist-tenant"
      now = DateTime.utc_now()

      events =
        for i <- 1..100 do
          # Create a normal-like distribution
          value = :rand.normal(0.75, 0.1) |> max(0) |> min(1)

          {:ok, event} =
            EventStore.insert_event(%{
              decision_id: Ecto.UUID.generate(),
              decision_type: "inference",
              event_type: "inference",
              system_id: system_id,
              tenant_id: tenant_id,
              timestamp: DateTime.add(now, -i * 3600, :second),
              payload: %{
                "confidence" => value,
                "latency" => :rand.uniform() * 1000
              },
              metadata: %{}
            })

          event
        end

      {:ok, %{events: events, system_id: system_id, tenant_id: tenant_id}}
    end

    test "calculates distribution statistics", %{system_id: system_id, tenant_id: tenant_id} do
      params = %{
        "system_id" => system_id,
        "tenant_id" => tenant_id,
        "metric" => "confidence"
      }

      assert {:ok, result} = Engine.calculate_distribution(params)
      assert result.system_id == system_id
      assert result.tenant_id == tenant_id
      assert result.metric == "confidence"

      # Check statistics
      assert is_float(result.statistics.mean)
      assert is_float(result.statistics.median)
      assert is_float(result.statistics.std)
      assert is_float(result.statistics.skewness)
      assert is_float(result.statistics.kurtosis)
      assert is_float(result.statistics.min)
      assert is_float(result.statistics.max)
      assert is_integer(result.statistics.count)

      # Check histogram
      assert is_list(result.histogram)
      assert length(result.histogram) > 0

      Enum.each(result.histogram, fn bin ->
        assert is_map(bin)
        assert Map.has_key?(bin, :bin_start)
        assert Map.has_key?(bin, :bin_end)
        assert Map.has_key?(bin, :count)
      end)

      # Check percentiles
      assert is_map(result.percentiles)
      assert Map.has_key?(result.percentiles, "p25")
      assert Map.has_key?(result.percentiles, "p50")
      assert Map.has_key?(result.percentiles, "p75")
      assert Map.has_key?(result.percentiles, "p90")
      assert Map.has_key?(result.percentiles, "p95")
      assert Map.has_key?(result.percentiles, "p99")
    end

    test "handles insufficient data", %{system_id: _system_id, tenant_id: _tenant_id} do
      # Create a new tenant with no data
      params_empty = %{
        "system_id" => "empty-system",
        "tenant_id" => "empty-tenant",
        "metric" => "confidence"
      }

      assert {:ok, result} = Engine.calculate_distribution(params_empty)
      # With no data, we should get default values
      assert result.statistics.count == 0
      assert result.statistics.mean == 0.0 || is_nil(result.statistics.mean)
    end

    test "handles non-numeric metrics gracefully", %{system_id: _system_id, tenant_id: tenant_id} do
      # Create an event with non-numeric data
      {:ok, _} =
        EventStore.insert_event(%{
          decision_id: Ecto.UUID.generate(),
          decision_type: "inference",
          event_type: "inference",
          system_id: "text-system",
          tenant_id: tenant_id,
          timestamp: DateTime.utc_now(),
          payload: %{
            "status" => "success"
          },
          metadata: %{}
        })

      params = %{
        "system_id" => "text-system",
        "tenant_id" => tenant_id,
        "metric" => "status"
      }

      assert {:ok, result} = Engine.calculate_distribution(params)
      assert result.statistics.count == 0
    end
  end
end
