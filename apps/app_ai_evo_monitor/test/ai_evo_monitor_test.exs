defmodule AiEvoMonitorTest do
  use ExUnit.Case, async: true

  @entity_prefix "test-entity-facade"

  defp unique_entity_id do
    "#{@entity_prefix}-#{System.unique_integer([:positive])}"
  end

  describe "start_monitor/1" do
    test "starts monitoring with entity_id" do
      entity_id = unique_entity_id()
      assert {:ok, status} = AppAiEvoMonitor.start_monitor(entity_id: entity_id)
      assert status.entity_id == entity_id
      assert status.status == :active
      assert %DateTime{} = status.started_at
    end

    test "starts with custom metrics" do
      entity_id = unique_entity_id()

      assert {:ok, status} =
               AppAiEvoMonitor.start_monitor(entity_id: entity_id, metrics: [:accuracy, :loss])

      assert status.metrics == [:accuracy, :loss]
    end

    test "starts with custom bifurcation detectors" do
      entity_id = unique_entity_id()

      assert {:ok, status} =
               AppAiEvoMonitor.start_monitor(entity_id: entity_id, bifurcation_detectors: [:hopf])

      assert status.bifurcation_detectors == [:hopf]
    end

    test "returns error without entity_id" do
      assert {:error, :missing_entity_id} = AppAiEvoMonitor.start_monitor([])
    end

    test "uses default detectors when not specified" do
      entity_id = unique_entity_id()
      assert {:ok, status} = AppAiEvoMonitor.start_monitor(entity_id: entity_id)
      assert status.bifurcation_detectors == [:hopf, :saddle_node]
    end
  end

  describe "record_observation/2" do
    test "records a valid observation" do
      entity_id = unique_entity_id()

      assert :ok =
               AppAiEvoMonitor.record_observation(entity_id, %{metric: :accuracy, value: 0.95})
    end

    test "records multiple observations" do
      entity_id = unique_entity_id()

      assert :ok =
               AppAiEvoMonitor.record_observation(entity_id, %{
                 metric: :accuracy,
                 value: 0.91,
                 timestamp: 1
               })

      assert :ok =
               AppAiEvoMonitor.record_observation(entity_id, %{
                 metric: :accuracy,
                 value: 0.93,
                 timestamp: 2
               })

      assert :ok =
               AppAiEvoMonitor.record_observation(entity_id, %{
                 metric: :accuracy,
                 value: 0.95,
                 timestamp: 3
               })

      assert {:ok, history} = AppAiEvoMonitor.get_history(entity_id)
      assert length(history) == 3
    end
  end

  describe "detect_bifurcation/1" do
    test "detects hopf bifurcation in volatile series" do
      series = [0.1, 0.1, 0.1, 0.1, 0.5, 0.8, 0.2, 0.9, 0.1, 0.85]

      assert {:ok, result} =
               AppAiEvoMonitor.detect_bifurcation(time_series: series, detector: :hopf)

      assert result.detected == true
      assert result.type == :hopf
    end

    test "detects saddle-node bifurcation" do
      series = [0.1, 0.1, 0.1, 0.1, 0.9, 0.9, 0.9, 0.9]

      assert {:ok, result} =
               AppAiEvoMonitor.detect_bifurcation(time_series: series, detector: :saddle_node)

      assert result.detected == true
    end

    test "defaults to hopf detector" do
      series = [0.1, 0.1, 0.1, 0.1, 0.5, 0.8, 0.2, 0.9]
      assert {:ok, result} = AppAiEvoMonitor.detect_bifurcation(time_series: series)
      assert is_boolean(result.detected)
    end

    test "returns error without time series" do
      assert {:error, :missing_time_series} = AppAiEvoMonitor.detect_bifurcation([])
    end
  end

  describe "detect_drift/1" do
    test "detects drift in observations" do
      observations = [0.1, 0.1, 0.1, 0.1, 0.9, 0.9, 0.9, 0.9]
      assert {:ok, drift} = AppAiEvoMonitor.detect_drift(observations: observations)
      assert drift.detected == true
      assert is_float(drift.magnitude)
    end

    test "uses page_hinkley by default" do
      observations = [0.1, 0.1, 0.1, 0.1, 0.9, 0.9, 0.9, 0.9]
      assert {:ok, drift} = AppAiEvoMonitor.detect_drift(observations: observations)
      assert is_boolean(drift.detected)
    end

    test "supports adwin method" do
      observations = [0.1, 0.1, 0.1, 0.1, 0.9, 0.9, 0.9, 0.9]

      assert {:ok, drift} =
               AppAiEvoMonitor.detect_drift(observations: observations, method: :adwin)

      assert is_boolean(drift.detected)
    end

    test "returns error without observations" do
      assert {:error, :missing_observations} = AppAiEvoMonitor.detect_drift([])
    end
  end

  describe "checkpoint/2 and rollback/2" do
    test "creates and retrieves a checkpoint" do
      entity_id = unique_entity_id()
      spec = %{version: "v1.0", state: %{weights: [1, 2, 3]}, metrics: %{accuracy: 0.95}}
      assert {:ok, checkpoint} = AppAiEvoMonitor.checkpoint(entity_id, spec)
      assert checkpoint.entity_id == entity_id
      assert checkpoint.version == "v1.0"
      assert checkpoint.safe == true
    end

    test "rolls back to a checkpoint" do
      entity_id = unique_entity_id()
      spec = %{version: "v1.0", state: %{}, metrics: %{}}
      assert {:ok, _cp} = AppAiEvoMonitor.checkpoint(entity_id, spec)
      assert {:ok, record} = AppAiEvoMonitor.rollback(entity_id, "v1.0")
      assert record.to_version == "v1.0"
      assert record.success == true
    end

    test "rollback fails for nonexistent checkpoint" do
      entity_id = unique_entity_id()
      assert {:error, :checkpoint_not_found} = AppAiEvoMonitor.rollback(entity_id, "v999")
    end
  end

  describe "get_history/1" do
    test "returns empty history for new entity" do
      entity_id = unique_entity_id()
      assert {:ok, []} = AppAiEvoMonitor.get_history(entity_id)
    end

    test "returns recorded observations" do
      entity_id = unique_entity_id()

      AppAiEvoMonitor.record_observation(entity_id, %{metric: :accuracy, value: 0.9, timestamp: 1})

      AppAiEvoMonitor.record_observation(entity_id, %{
        metric: :accuracy,
        value: 0.95,
        timestamp: 2
      })

      assert {:ok, history} = AppAiEvoMonitor.get_history(entity_id)
      assert length(history) == 2
    end
  end

  describe "get_status/1" do
    test "returns status for entity" do
      entity_id = unique_entity_id()
      assert {:ok, status} = AppAiEvoMonitor.get_status(entity_id)
      assert status.entity_id == entity_id
      assert status.observation_count == 0
      assert status.checkpoint_count == 0
      assert status.rollback_count == 0
      assert status.status == :active
    end

    test "reflects recorded data" do
      entity_id = unique_entity_id()

      AppAiEvoMonitor.record_observation(entity_id, %{metric: :accuracy, value: 0.9, timestamp: 1})

      AppAiEvoMonitor.checkpoint(entity_id, %{version: "v1.0", state: %{}, metrics: %{}})

      assert {:ok, status} = AppAiEvoMonitor.get_status(entity_id)
      assert status.observation_count == 1
      assert status.checkpoint_count == 1
      assert status.latest_checkpoint == "v1.0"
    end
  end

  describe "propagate/1" do
    test "propagates a valid event" do
      assert :ok = AppAiEvoMonitor.propagate(%{type: :evolution, data: %{}})
    end

    test "rejects non-map input" do
      assert {:error, :invalid_event} = AppAiEvoMonitor.propagate("not a map")
    end
  end

  describe "create_knowledge/2" do
    test "creates a knowledge state" do
      assert {:ok, knowledge} = AppAiEvoMonitor.create_knowledge(:evolution, %{generation: 5})
      assert knowledge.domain == :evolution
      assert knowledge.data == %{generation: 5}
      assert knowledge.crdt_type == :lww_register
    end

    test "rejects invalid arguments" do
      assert {:error, :invalid_args} = AppAiEvoMonitor.create_knowledge("not_atom", %{})
    end
  end
end
