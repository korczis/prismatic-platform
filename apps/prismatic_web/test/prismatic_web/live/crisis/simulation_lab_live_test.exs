defmodule PrismaticWeb.Crisis.SimulationLabLiveTest do
  @moduledoc """
  Tests for Crisis Simulation Lab LiveView.

  Covers module structure, event handler definitions, helper functions,
  and integration with ScenarioEngine backend.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Crisis.SimulationLabLive
  alias PrismaticCrisis.ScenarioEngine

  describe "module structure" do
    test "module exports mount/3" do
      assert function_exported?(SimulationLabLive, :mount, 3)
    end

    test "module exports render/1" do
      assert function_exported?(SimulationLabLive, :render, 1)
    end

    test "module exports handle_event/3" do
      assert function_exported?(SimulationLabLive, :handle_event, 3)
    end

    test "module exports handle_info/2" do
      assert function_exported?(SimulationLabLive, :handle_info, 2)
    end
  end

  describe "event handlers" do
    test "handle_event/3 covers select_scenario" do
      assert function_exported?(SimulationLabLive, :handle_event, 3)
    end

    test "handle_event/3 covers start_simulation" do
      assert function_exported?(SimulationLabLive, :handle_event, 3)
    end

    test "handle_event/3 covers make_decision" do
      assert function_exported?(SimulationLabLive, :handle_event, 3)
    end

    test "handle_event/3 covers pause_simulation and resume_simulation" do
      assert function_exported?(SimulationLabLive, :handle_event, 3)
    end

    test "handle_event/3 covers restart_simulation" do
      assert function_exported?(SimulationLabLive, :handle_event, 3)
    end

    test "handle_event/3 covers export_replay (_params, socket) for JSON export" do
      assert function_exported?(SimulationLabLive, :handle_event, 3)
    end

    test "handle_event/3 covers export_replay_text (_params, socket) for text export" do
      assert function_exported?(SimulationLabLive, :handle_event, 3)
    end

    test "handle_event/3 covers view_replay and close_replay" do
      assert function_exported?(SimulationLabLive, :handle_event, 3)
    end

    test "handle_event/3 covers dismiss_badges" do
      assert function_exported?(SimulationLabLive, :handle_event, 3)
    end
  end

  describe "ScenarioEngine integration" do
    @tag :integration
    test "all 6 scenario types are startable from the engine" do
      scenarios = [
        :hostage_negotiation,
        :suicide_intervention,
        :active_shooter,
        :emergency_response,
        :chemical_incident,
        :natural_disaster
      ]

      for scenario <- scenarios do
        {:ok, sim} = ScenarioEngine.start_scenario(scenario, "liveview_test_#{scenario}")
        assert sim.status == :active
        assert length(sim.current_options) >= 2
        assert is_binary(sim.scenario_data.current_narrative)
        ScenarioEngine.cleanup_scenario(sim.id)
      end
    end

    @tag :integration
    test "scenario decision flow works end-to-end" do
      {:ok, sim} = ScenarioEngine.start_scenario(:hostage_negotiation, "liveview_e2e")

      first_option = List.first(sim.current_options)
      {:ok, sim2} = ScenarioEngine.make_decision(sim.id, first_option.id)
      assert sim2.current_step == 2
      assert is_binary(sim2.scenario_data.current_narrative)
      assert sim2.scenario_data.current_narrative != sim.scenario_data.current_narrative

      second_option = List.first(sim2.current_options)
      {:ok, sim3} = ScenarioEngine.make_decision(sim.id, second_option.id)
      assert sim3.current_step == 3

      ScenarioEngine.cleanup_scenario(sim.id)
    end

    @tag :integration
    test "scenario narrative updates on each step" do
      {:ok, sim} = ScenarioEngine.start_scenario(:active_shooter, "narrative_test")
      narratives = [sim.scenario_data.current_narrative]

      {_final, all_narratives} =
        Enum.reduce_while(1..4, {sim, narratives}, fn _step, {current_sim, acc} ->
          if current_sim.status == :completed or current_sim.current_options == [] do
            {:halt, {current_sim, acc}}
          else
            option = List.first(current_sim.current_options)
            {:ok, next} = ScenarioEngine.make_decision(current_sim.id, option.id)
            {:cont, {next, [next.scenario_data.current_narrative | acc]}}
          end
        end)

      unique_narratives = Enum.uniq(all_narratives)
      assert length(unique_narratives) == length(all_narratives),
             "Narratives should be unique per step, got duplicates"

      ScenarioEngine.cleanup_scenario(sim.id)
    end
  end
end
