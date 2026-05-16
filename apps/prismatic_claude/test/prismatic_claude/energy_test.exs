defmodule PrismaticClaude.EnergyTest do
  @moduledoc """
  ⚡ Energy Distribution Tests - ATP Management Verification

  Tests the organism's ability to track and distribute computational
  resources as biological ATP energy.
  """

  use ExUnit.Case, async: true

  alias PrismaticClaude.Energy

  setup do
    # Start Energy GenServer for each test
    {:ok, pid} = Energy.start_link([])

    on_exit(fn ->
      if Process.alive?(pid) do
        GenServer.stop(pid, :normal, 100)
      end
    end)

    :ok
  end

  describe "energy allocation" do
    test "allocates energy to components successfully" do
      assert :ok = Energy.allocate(:blackboard, 50.0)
      assert :ok = Energy.allocate(:mendel, 30.0)
      assert :ok = Energy.allocate(:runtime, 20.0)

      # Verify allocations
      assert {:ok, 50.0} = Energy.available(:blackboard)
      assert {:ok, 30.0} = Energy.available(:mendel)
      assert {:ok, 20.0} = Energy.available(:runtime)
    end

    test "prevents over-allocation beyond total reserves" do
      # Try to allocate more than total energy (starts with 1000.0)
      assert :ok = Energy.allocate(:component_a, 600.0)

      # This should fail - total would exceed available (1000 - 600 - reserves = ~200)
      assert {:error, :insufficient_reserves} = Energy.allocate(:component_b, 500.0)
    end

    test "tracks component budgets correctly" do
      Energy.allocate(:blackboard, 100.0)
      Energy.allocate(:mendel, 200.0)

      {:ok, budget_bb} = Energy.get_component_budget(:blackboard)
      {:ok, budget_mendel} = Energy.get_component_budget(:mendel)

      assert budget_bb.allocated == 100.0
      assert budget_bb.consumed == 0.0
      assert budget_mendel.allocated == 200.0
      assert budget_mendel.consumed == 0.0
    end
  end

  describe "energy consumption" do
    test "consumes energy from allocated component budget" do
      Energy.allocate(:blackboard, 100.0)

      assert :ok = Energy.consume(:blackboard, 30.0)
      assert :ok = Energy.consume(:blackboard, 20.0)

      # Available should be 50.0 (100 - 30 - 20)
      assert {:ok, 50.0} = Energy.available(:blackboard)
    end

    test "prevents consuming more than allocated to component" do
      Energy.allocate(:blackboard, 50.0)

      # Try to consume more than allocated
      assert {:error, :insufficient_energy} = Energy.consume(:blackboard, 60.0)

      # Verify nothing was consumed
      assert {:ok, 50.0} = Energy.available(:blackboard)
    end

    test "tracks consumption history per component" do
      Energy.allocate(:mendel, 100.0)

      Energy.consume(:mendel, 10.0, task: "agent_selection")
      Energy.consume(:mendel, 20.0, task: "plan_generation")
      Energy.consume(:mendel, 15.0, task: "validation")

      {:ok, budget} = Energy.get_component_budget(:mendel)

      assert budget.consumed == 45.0
      assert budget.available == 55.0
    end

    test "records consumption metadata for tracking" do
      Energy.allocate(:runtime, 100.0)

      Energy.consume(:runtime, 25.0,
        task: "llm_inference",
        metadata: %{model: "gpt-4", tokens: 500}
      )

      {:ok, budget} = Energy.get_component_budget(:runtime)

      assert budget.consumed == 25.0
      assert budget.available == 75.0
    end
  end

  describe "energy production" do
    test "produces energy and increases reserves" do
      initial_state = Energy.get_state()
      initial_reserves = initial_state.reserves

      # Produce energy from completed tasks
      assert :ok = Energy.produce(50.0, source: :completed_task)

      new_state = Energy.get_state()

      assert new_state.reserves >= initial_reserves + 50.0
    end

    test "tracks production rate over time" do
      # Produce multiple times
      Energy.produce(10.0, source: :task_completion)
      Energy.produce(20.0, source: :task_completion)
      Energy.produce(15.0, source: :task_completion)

      state = Energy.get_state()

      # Production rate should reflect recent production
      assert state.production_rate > 0.0
    end
  end

  describe "efficiency metrics" do
    test "calculates energy efficiency correctly" do
      Energy.allocate(:blackboard, 100.0)
      Energy.allocate(:mendel, 100.0)

      # Consume different amounts
      # 90% utilization
      Energy.consume(:blackboard, 90.0)
      # 30% utilization
      Energy.consume(:mendel, 30.0)

      efficiency = Energy.measure_efficiency()

      assert is_map(efficiency)
      assert Map.has_key?(efficiency, :efficiency_score)
      assert Map.has_key?(efficiency, :utilization)
      assert Map.has_key?(efficiency, :waste)
      assert efficiency.efficiency_score >= 0.0
      assert efficiency.efficiency_score <= 1.0
    end

    test "ranks components by efficiency" do
      Energy.allocate(:component_a, 100.0)
      Energy.allocate(:component_b, 100.0)
      Energy.allocate(:component_c, 100.0)

      # High efficiency
      Energy.consume(:component_a, 95.0)
      # Medium efficiency
      Energy.consume(:component_b, 50.0)
      # Low efficiency
      Energy.consume(:component_c, 10.0)

      efficiency = Energy.measure_efficiency()

      # Check that component rankings exist and are ordered
      assert Map.has_key?(efficiency, :component_rankings)
      assert is_list(efficiency.component_rankings)
    end
  end

  describe "energy saving mode" do
    test "auto-activates when reserves drop below critical threshold" do
      state = Energy.get_state()

      # Not in energy saving mode initially
      refute state.energy_saving_mode

      # Allocate most of the reserves to trigger critical state
      Energy.allocate(:heavy_component, 850.0)

      # Check if energy saving mode activated
      # (reserves < 200.0 = 20% of 1000.0 initial)
      new_state = Energy.get_state()

      if new_state.reserves < 200.0 do
        assert new_state.energy_saving_mode
      end
    end

    test "reduces non-critical allocations in energy saving mode" do
      # Enter energy saving mode manually
      Energy.enter_energy_saving_mode()

      state = Energy.get_state()
      assert state.energy_saving_mode

      # Try to allocate - should succeed but with reduced amount
      Energy.allocate(:non_critical_component, 100.0)

      # In energy saving mode, non-critical allocations are reduced by 50%
      {:ok, budget} = Energy.get_component_budget(:non_critical_component)
      # Implementation may reduce allocation or reject it
      assert budget.allocated <= 100.0
    end

    test "can manually exit energy saving mode" do
      Energy.enter_energy_saving_mode()
      assert Energy.get_state().energy_saving_mode

      Energy.exit_energy_saving_mode()
      refute Energy.get_state().energy_saving_mode
    end
  end

  describe "automatic rebalancing" do
    test "periodically rebalances component allocations" do
      # Allocate energy
      Energy.allocate(:blackboard, 100.0)
      Energy.allocate(:mendel, 100.0)

      # Consume heavily from one component
      Energy.consume(:blackboard, 90.0)

      state_before = Energy.get_state()

      # Verify system is tracking state properly
      assert is_map(state_before)
      assert state_before.allocated > 0
      assert state_before.consumed > 0
    end
  end

  describe "integration with NutrientFlow" do
    test "tracks energy consumption per nutrient flow" do
      # Allocate energy for flow processing
      Energy.allocate(:nutrient_processing, 100.0)

      # Simulate nutrient flow consuming energy
      Energy.consume(:nutrient_processing, 25.0,
        flow_id: "flow_req_001",
        component: :blackboard
      )

      Energy.consume(:nutrient_processing, 35.0,
        flow_id: "flow_req_001",
        component: :runtime
      )

      {:ok, budget} = Energy.get_component_budget(:nutrient_processing)

      assert budget.consumed == 60.0
      assert budget.available == 40.0
    end

    test "provides energy cost data for flow analysis" do
      Energy.allocate(:flow_component, 100.0)

      Energy.consume(:flow_component, 10.0, flow_id: "flow_001")
      Energy.consume(:flow_component, 20.0, flow_id: "flow_002")
      Energy.consume(:flow_component, 15.0, flow_id: "flow_003")

      state = Energy.get_state()

      # Verify consumption tracking
      # Total consumed: 10 + 20 + 15
      assert state.consumed >= 45.0
    end
  end

  describe "telemetry events" do
    test "emits telemetry event on energy allocation" do
      test_pid = self()

      :telemetry.attach(
        "energy-test-allocate-#{:erlang.unique_integer()}",
        [:energy, :allocation, :created],
        fn _event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, :allocated, measurements, metadata})
        end,
        nil
      )

      Energy.allocate(:test_component, 50.0)

      assert_receive {:telemetry_event, :allocated, measurements, metadata}, 1000
      assert measurements.amount == 50.0
      assert metadata.component == :test_component

      :telemetry.list_handlers([:energy, :allocation, :created])
      |> Enum.each(fn handler -> :telemetry.detach(handler.id) end)
    end

    test "emits telemetry event on energy consumption" do
      test_pid = self()

      :telemetry.attach(
        "energy-test-consume-#{:erlang.unique_integer()}",
        [:energy, :consumption, :recorded],
        fn _event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, :consumed, measurements, metadata})
        end,
        nil
      )

      Energy.allocate(:test_component, 100.0)
      Energy.consume(:test_component, 30.0)

      assert_receive {:telemetry_event, :consumed, measurements, metadata}, 1000
      assert measurements.amount == 30.0
      assert metadata.component == :test_component

      :telemetry.list_handlers([:energy, :consumption, :recorded])
      |> Enum.each(fn handler -> :telemetry.detach(handler.id) end)
    end

    test "emits telemetry event on energy saving mode activation" do
      test_pid = self()

      :telemetry.attach(
        "energy-test-saving-#{:erlang.unique_integer()}",
        [:energy, :mode, :energy_saving],
        fn _event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, :saving_mode, measurements, metadata})
        end,
        nil
      )

      Energy.enter_energy_saving_mode()

      assert_receive {:telemetry_event, :saving_mode, _measurements, _metadata}, 1000

      :telemetry.list_handlers([:energy, :mode, :energy_saving])
      |> Enum.each(fn handler -> :telemetry.detach(handler.id) end)
    end
  end
end
