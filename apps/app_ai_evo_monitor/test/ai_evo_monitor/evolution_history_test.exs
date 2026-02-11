defmodule AppAiEvoMonitor.EvolutionHistoryTest do
  use ExUnit.Case, async: true

  alias AppAiEvoMonitor.EvolutionHistory

  @entity_prefix "test-history"

  defp unique_entity_id do
    "#{@entity_prefix}-#{System.unique_integer([:positive])}"
  end

  describe "record/2" do
    test "records a valid observation" do
      entity_id = unique_entity_id()

      assert :ok =
               EvolutionHistory.record(entity_id, %{metric: :accuracy, value: 0.95, timestamp: 1})
    end

    test "records multiple observations" do
      entity_id = unique_entity_id()

      assert :ok =
               EvolutionHistory.record(entity_id, %{metric: :accuracy, value: 0.91, timestamp: 1})

      assert :ok =
               EvolutionHistory.record(entity_id, %{metric: :accuracy, value: 0.93, timestamp: 2})

      assert {:ok, history} = EvolutionHistory.get_history(entity_id)
      assert length(history) == 2
    end

    test "auto-assigns timestamp when not provided" do
      entity_id = unique_entity_id()
      assert :ok = EvolutionHistory.record(entity_id, %{metric: :loss, value: 0.1})

      assert {:ok, [obs]} = EvolutionHistory.get_history(entity_id)
      assert is_integer(obs.timestamp)
    end

    test "rejects invalid entity_id" do
      assert {:error, :invalid_args} = EvolutionHistory.record(123, %{metric: :x, value: 1})
    end

    test "rejects non-map observation" do
      assert {:error, :invalid_args} = EvolutionHistory.record("entity", "not a map")
    end
  end

  describe "get_history/1" do
    test "returns empty history for new entity" do
      entity_id = unique_entity_id()
      assert {:ok, []} = EvolutionHistory.get_history(entity_id)
    end

    test "returns observations ordered by timestamp" do
      entity_id = unique_entity_id()
      EvolutionHistory.record(entity_id, %{metric: :accuracy, value: 0.9, timestamp: 3})
      EvolutionHistory.record(entity_id, %{metric: :accuracy, value: 0.8, timestamp: 1})
      EvolutionHistory.record(entity_id, %{metric: :accuracy, value: 0.85, timestamp: 2})

      assert {:ok, history} = EvolutionHistory.get_history(entity_id)
      timestamps = Enum.map(history, & &1.timestamp)
      assert timestamps == Enum.sort(timestamps)
    end
  end

  describe "get_series/2" do
    test "extracts time series for specific metric" do
      entity_id = unique_entity_id()
      EvolutionHistory.record(entity_id, %{metric: :accuracy, value: 0.91, timestamp: 1})
      EvolutionHistory.record(entity_id, %{metric: :loss, value: 0.2, timestamp: 2})
      EvolutionHistory.record(entity_id, %{metric: :accuracy, value: 0.93, timestamp: 3})

      assert {:ok, series} = EvolutionHistory.get_series(entity_id, :accuracy)
      assert series == [0.91, 0.93]
    end

    test "returns empty series for nonexistent metric" do
      entity_id = unique_entity_id()
      EvolutionHistory.record(entity_id, %{metric: :accuracy, value: 0.9, timestamp: 1})

      assert {:ok, []} = EvolutionHistory.get_series(entity_id, :nonexistent)
    end

    test "returns empty series for entity with no history" do
      entity_id = unique_entity_id()
      assert {:ok, []} = EvolutionHistory.get_series(entity_id, :accuracy)
    end
  end

  describe "summary/1" do
    test "returns summary statistics" do
      entity_id = unique_entity_id()
      EvolutionHistory.record(entity_id, %{metric: :accuracy, value: 0.9, timestamp: 1})
      EvolutionHistory.record(entity_id, %{metric: :accuracy, value: 0.95, timestamp: 2})
      EvolutionHistory.record(entity_id, %{metric: :loss, value: 0.1, timestamp: 3})

      assert {:ok, summary} = EvolutionHistory.summary(entity_id)
      assert summary.entity_id == entity_id
      assert summary.total_observations == 3
      assert :accuracy in summary.metrics
      assert :loss in summary.metrics
      assert is_float(summary.value_stats.min)
      assert is_float(summary.value_stats.max)
      assert is_float(summary.value_stats.mean)
      assert is_tuple(summary.time_range)
    end

    test "returns empty summary for entity with no history" do
      entity_id = unique_entity_id()
      assert {:ok, summary} = EvolutionHistory.summary(entity_id)
      assert summary.total_observations == 0
      assert summary.metrics == []
      assert summary.value_stats == %{min: nil, max: nil, mean: nil}
      assert summary.time_range == nil
    end
  end

  describe "window/3" do
    test "returns observations within time window" do
      entity_id = unique_entity_id()
      EvolutionHistory.record(entity_id, %{metric: :accuracy, value: 0.9, timestamp: 100})
      EvolutionHistory.record(entity_id, %{metric: :accuracy, value: 0.91, timestamp: 200})
      EvolutionHistory.record(entity_id, %{metric: :accuracy, value: 0.92, timestamp: 300})
      EvolutionHistory.record(entity_id, %{metric: :accuracy, value: 0.93, timestamp: 400})

      assert {:ok, windowed} = EvolutionHistory.window(entity_id, 150, 350)
      assert length(windowed) == 2
      assert Enum.all?(windowed, fn obs -> obs.timestamp >= 150 and obs.timestamp <= 350 end)
    end

    test "returns empty list for window with no observations" do
      entity_id = unique_entity_id()
      EvolutionHistory.record(entity_id, %{metric: :accuracy, value: 0.9, timestamp: 100})

      assert {:ok, []} = EvolutionHistory.window(entity_id, 200, 300)
    end

    test "includes boundary timestamps" do
      entity_id = unique_entity_id()
      EvolutionHistory.record(entity_id, %{metric: :accuracy, value: 0.9, timestamp: 100})
      EvolutionHistory.record(entity_id, %{metric: :accuracy, value: 0.95, timestamp: 200})

      assert {:ok, windowed} = EvolutionHistory.window(entity_id, 100, 200)
      assert length(windowed) == 2
    end
  end
end
