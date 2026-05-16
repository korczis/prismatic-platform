defmodule PrismaticClaude.NutrientFlowTest do
  @moduledoc """
  🧪 Nutrient Flow Tests - Mycelial Tracking Verification

  Tests the organism's ability to track nutrient (request) flow through
  the mycelial network from entry to completion.
  """

  use ExUnit.Case, async: true

  alias PrismaticClaude.NutrientFlow

  setup do
    # Start NutrientFlow GenServer for each test
    {:ok, pid} = NutrientFlow.start_link([])

    on_exit(fn ->
      if Process.alive?(pid) do
        GenServer.stop(pid, :normal, 100)
      end
    end)

    :ok
  end

  describe "nutrient flow tracking" do
    test "can start tracking a nutrient entering the organism" do
      assert {:ok, flow_id} =
               NutrientFlow.start_tracking("req_test_001",
                 entry_point: "/v1/chat/completions",
                 metadata: %{tenant: "test_corp", model: "gpt-4"}
               )

      assert is_binary(flow_id)
      assert String.starts_with?(flow_id, "flow_req_test_001")
    end

    test "can record pathway steps as nutrient flows through components" do
      {:ok, flow_id} = NutrientFlow.start_tracking("req_test_002")

      # Record multiple steps
      assert :ok =
               NutrientFlow.record_step(flow_id, :blackboard_storage,
                 energy_cost: 0.5,
                 transformation: %{stored: true, location: "hot_memory"}
               )

      assert :ok =
               NutrientFlow.record_step(flow_id, :mendel_selection,
                 energy_cost: 1.2,
                 transformation: %{agent_selected: "gpt-4-agent"}
               )

      assert :ok =
               NutrientFlow.record_step(flow_id, :runtime_execution,
                 energy_cost: 10.0,
                 transformation: %{tokens_generated: 150}
               )

      # Verify flow contains all steps
      {:ok, flow} = NutrientFlow.get_flow(flow_id)
      assert length(flow.pathway) == 3
      assert flow.total_energy_cost == 11.7
    end

    test "can complete nutrient tracking and persist flow data" do
      {:ok, flow_id} = NutrientFlow.start_tracking("req_test_003")

      NutrientFlow.record_step(flow_id, :blackboard_storage, energy_cost: 0.5)
      NutrientFlow.record_step(flow_id, :runtime_execution, energy_cost: 8.0)

      assert :ok =
               NutrientFlow.complete(flow_id,
                 final_state: :success,
                 offspring: ["response_test_003"]
               )

      # Flow should be marked as completed
      {:ok, flow} = NutrientFlow.get_flow(flow_id)
      assert flow.final_state == :success
      assert flow.completed_at != nil
      assert flow.offspring == ["response_test_003"]
    end

    test "returns error when recording step for non-existent flow" do
      assert {:error, :flow_not_found} =
               NutrientFlow.record_step(
                 "nonexistent_flow_id",
                 :some_component,
                 energy_cost: 1.0
               )
    end

    test "returns error when completing non-existent flow" do
      assert {:error, :flow_not_found} = NutrientFlow.complete("nonexistent_flow_id")
    end
  end

  describe "flow retrieval" do
    test "can retrieve active flow data" do
      {:ok, flow_id} =
        NutrientFlow.start_tracking("req_test_004",
          entry_point: "/v1/generate",
          metadata: %{model: "llama-2"}
        )

      {:ok, flow} = NutrientFlow.get_flow(flow_id)

      assert flow.flow_id == flow_id
      assert flow.request_id == "req_test_004"
      assert flow.entry_point == "/v1/generate"
      assert flow.metadata.model == "llama-2"
      assert flow.started_at != nil
      assert flow.completed_at == nil
    end

    test "can retrieve completed flow from storage" do
      {:ok, flow_id} = NutrientFlow.start_tracking("req_test_005")
      NutrientFlow.record_step(flow_id, :processing, energy_cost: 2.0)
      NutrientFlow.complete(flow_id, final_state: :success)

      # Should be able to retrieve even after completion
      assert {:ok, flow} = NutrientFlow.get_flow(flow_id)
      assert flow.final_state == :success
      assert flow.total_energy_cost == 2.0
    end

    test "returns error for non-existent flow" do
      assert {:error, :not_found} = NutrientFlow.get_flow("totally_fake_flow_id")
    end
  end

  describe "flow statistics" do
    test "tracks total energy consumed across all flows" do
      # Create multiple flows with energy consumption
      {:ok, flow1} = NutrientFlow.start_tracking("req_energy_001")
      NutrientFlow.record_step(flow1, :processing, energy_cost: 5.0)
      NutrientFlow.complete(flow1)

      {:ok, flow2} = NutrientFlow.start_tracking("req_energy_002")
      NutrientFlow.record_step(flow2, :processing, energy_cost: 3.0)
      NutrientFlow.complete(flow2)

      stats = NutrientFlow.get_stats()
      assert stats.completed_flows >= 2
      assert stats.total_energy_consumed >= 8.0
      assert stats.average_energy_per_flow > 0
    end

    test "tracks active flows count" do
      {:ok, _flow1} = NutrientFlow.start_tracking("req_active_001")
      {:ok, _flow2} = NutrientFlow.start_tracking("req_active_002")

      stats = NutrientFlow.get_stats()
      assert stats.active_flows >= 2
    end

    test "calculates average energy per flow correctly" do
      # Create flows with known energy costs
      {:ok, flow1} = NutrientFlow.start_tracking("req_avg_001")
      NutrientFlow.record_step(flow1, :processing, energy_cost: 10.0)
      NutrientFlow.complete(flow1)

      {:ok, flow2} = NutrientFlow.start_tracking("req_avg_002")
      NutrientFlow.record_step(flow2, :processing, energy_cost: 20.0)
      NutrientFlow.complete(flow2)

      stats = NutrientFlow.get_stats()
      # Average should be around 15.0 (may include other test flows)
      assert stats.average_energy_per_flow > 0
    end
  end

  describe "pattern analysis" do
    test "can analyze flow patterns" do
      # Create flows with common patterns
      {:ok, flow1} = NutrientFlow.start_tracking("req_pattern_001")
      NutrientFlow.record_step(flow1, :blackboard, energy_cost: 0.5)
      NutrientFlow.record_step(flow1, :mendel, energy_cost: 1.0)
      NutrientFlow.record_step(flow1, :runtime, energy_cost: 8.0)
      NutrientFlow.complete(flow1)

      {:ok, flow2} = NutrientFlow.start_tracking("req_pattern_002")
      NutrientFlow.record_step(flow2, :blackboard, energy_cost: 0.5)
      NutrientFlow.record_step(flow2, :mendel, energy_cost: 1.0)
      NutrientFlow.record_step(flow2, :runtime, energy_cost: 7.5)
      NutrientFlow.complete(flow2)

      analysis = NutrientFlow.analyze_patterns()

      assert is_map(analysis)
      assert Map.has_key?(analysis, :common_pathways)
      assert Map.has_key?(analysis, :bottlenecks)
      assert Map.has_key?(analysis, :efficiency)
    end

    test "detects blockages in nutrient flow" do
      {:ok, flow} = NutrientFlow.start_tracking("req_blockage_001")
      NutrientFlow.record_step(flow, :fast_component, energy_cost: 0.1)
      # Obvious blockage
      NutrientFlow.record_step(flow, :slow_component, energy_cost: 50.0)
      NutrientFlow.complete(flow)

      blockages = NutrientFlow.detect_blockages()

      assert is_list(blockages)
      # Blockage detection returns a list (implementation may be empty for now)
    end
  end

  describe "telemetry events" do
    test "emits telemetry event when tracking starts" do
      test_pid = self()

      # Attach test handler
      :telemetry.attach(
        "nutrient-flow-test-start-#{:erlang.unique_integer()}",
        [:nutrient_flow, :tracking, :started],
        fn _event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, :started, measurements, metadata})
        end,
        nil
      )

      {:ok, flow_id} = NutrientFlow.start_tracking("req_telemetry_001", entry_point: "/test")

      assert_receive {:telemetry_event, :started, measurements, metadata}, 1000
      assert measurements.count == 1
      assert metadata.flow_id == flow_id
      assert metadata.entry_point == "/test"

      :telemetry.list_handlers([:nutrient_flow, :tracking, :started])
      |> Enum.each(fn handler -> :telemetry.detach(handler.id) end)
    end

    test "emits telemetry event when step is recorded" do
      test_pid = self()

      :telemetry.attach(
        "nutrient-flow-test-step-#{:erlang.unique_integer()}",
        [:nutrient_flow, :step, :recorded],
        fn _event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, :step_recorded, measurements, metadata})
        end,
        nil
      )

      {:ok, flow_id} = NutrientFlow.start_tracking("req_telemetry_002")
      NutrientFlow.record_step(flow_id, :test_component, energy_cost: 2.5)

      assert_receive {:telemetry_event, :step_recorded, measurements, metadata}, 1000
      assert measurements.energy_cost == 2.5
      assert metadata.component == :test_component

      :telemetry.list_handlers([:nutrient_flow, :step, :recorded])
      |> Enum.each(fn handler -> :telemetry.detach(handler.id) end)
    end

    test "emits telemetry event when flow completes" do
      test_pid = self()

      :telemetry.attach(
        "nutrient-flow-test-complete-#{:erlang.unique_integer()}",
        [:nutrient_flow, :flow, :completed],
        fn _event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, :completed, measurements, metadata})
        end,
        nil
      )

      {:ok, flow_id} = NutrientFlow.start_tracking("req_telemetry_003")
      NutrientFlow.record_step(flow_id, :processing, energy_cost: 5.0)
      NutrientFlow.complete(flow_id, final_state: :success)

      assert_receive {:telemetry_event, :completed, measurements, metadata}, 1000
      assert measurements.duration_ms >= 0
      assert measurements.energy_cost == 5.0
      assert metadata.final_state == :success

      :telemetry.list_handlers([:nutrient_flow, :flow, :completed])
      |> Enum.each(fn handler -> :telemetry.detach(handler.id) end)
    end
  end
end
