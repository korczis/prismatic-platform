defmodule PrismaticCrisis.ScenarioEngineTest do
  @moduledoc """
  Tests for Crisis ScenarioEngine - verifies all 6 scenarios are fully functional,
  interactive, and data-driven with bespoke decision trees.
  """

  use ExUnit.Case, async: true

  alias PrismaticCrisis.ScenarioEngine

  @all_scenarios [
    :hostage_negotiation,
    :suicide_intervention,
    :active_shooter,
    :emergency_response,
    :chemical_incident,
    :natural_disaster
  ]

  describe "start_scenario/2" do
    test "all 6 scenario types can be started" do
      for scenario_type <- @all_scenarios do
        assert {:ok, simulation} =
                 ScenarioEngine.start_scenario(scenario_type, "test_user_#{scenario_type}")

        assert simulation.scenario_type == scenario_type
        assert simulation.status == :active
        assert is_binary(simulation.id)
        assert simulation.user_id == "test_user_#{scenario_type}"
        assert is_list(simulation.current_options)
        assert length(simulation.current_options) >= 2
        assert simulation.time_limit > 0

        # Cleanup
        ScenarioEngine.cleanup_scenario(simulation.id)
      end
    end

    test "returns error for unknown scenario type" do
      assert {:error, :unknown_scenario} = ScenarioEngine.start_scenario(:nonexistent, "user")
    end

    test "each scenario has unique, context-specific options (no generic stubs)" do
      for scenario_type <- @all_scenarios do
        {:ok, simulation} =
          ScenarioEngine.start_scenario(scenario_type, "test_options_#{scenario_type}")

        options = simulation.current_options
        assert length(options) >= 2, "#{scenario_type} should have at least 2 options"

        for option <- options do
          assert is_binary(option.id), "#{scenario_type} option missing id"
          assert is_binary(option.text), "#{scenario_type} option missing text"

          assert option.risk_level in [:low, :medium, :high],
                 "#{scenario_type} option has invalid risk_level"

          # Verify option IDs are scenario-specific (not using generic _measured/_balanced/_aggressive pattern)
          refute String.ends_with?(option.id, "_measured"),
                 "#{scenario_type} option '#{option.id}' uses generic '_measured' suffix"

          refute String.ends_with?(option.id, "_balanced"),
                 "#{scenario_type} option '#{option.id}' uses generic '_balanced' suffix"

          refute String.ends_with?(option.id, "_aggressive"),
                 "#{scenario_type} option '#{option.id}' uses generic '_aggressive' suffix"

          # Verify consequences exist
          assert is_map(option.consequence), "#{scenario_type} option missing consequence"
          assert is_binary(option.consequence.text), "#{scenario_type} consequence missing text"

          assert option.consequence.impact in [:positive, :neutral, :negative, :critical],
                 "#{scenario_type} consequence has invalid impact: #{inspect(option.consequence.impact)}"
        end

        ScenarioEngine.cleanup_scenario(simulation.id)
      end
    end

    test "scenario narrative is present in initial state" do
      for scenario_type <- @all_scenarios do
        {:ok, simulation} =
          ScenarioEngine.start_scenario(scenario_type, "test_narrative_#{scenario_type}")

        assert is_map(simulation.scenario_data), "#{scenario_type} missing scenario_data"

        assert is_binary(simulation.scenario_data.current_narrative),
               "#{scenario_type} missing current_narrative in scenario_data"

        assert String.length(simulation.scenario_data.current_narrative) > 20,
               "#{scenario_type} narrative too short - likely a stub"

        ScenarioEngine.cleanup_scenario(simulation.id)
      end
    end
  end

  describe "make_decision/2" do
    test "all scenarios support multi-step progression" do
      for scenario_type <- @all_scenarios do
        {:ok, simulation} =
          ScenarioEngine.start_scenario(scenario_type, "test_progress_#{scenario_type}")

        # Make the first decision using the first option
        first_option = List.first(simulation.current_options)
        assert {:ok, updated} = ScenarioEngine.make_decision(simulation.id, first_option.id)

        # Verify progression
        assert is_map(updated.last_consequence),
               "#{scenario_type} decision produced no consequence"

        assert is_binary(updated.last_consequence.text),
               "#{scenario_type} consequence text missing"

        # Should have new options for next step (unless completed)
        if updated.status == :active do
          assert is_list(updated.current_options), "#{scenario_type} missing next step options"

          assert length(updated.current_options) >= 2,
                 "#{scenario_type} next step has too few options"

          # Verify next step options are different from first step
          next_ids = Enum.map(updated.current_options, & &1.id) |> MapSet.new()
          first_ids = Enum.map(simulation.current_options, & &1.id) |> MapSet.new()

          assert MapSet.disjoint?(next_ids, first_ids),
                 "#{scenario_type} step 2 reuses step 1 option IDs - likely not progressing"
        end

        ScenarioEngine.cleanup_scenario(simulation.id)
      end
    end

    test "invalid option returns error" do
      {:ok, simulation} = ScenarioEngine.start_scenario(:hostage_negotiation, "test_invalid")

      assert {:error, :invalid_option} =
               ScenarioEngine.make_decision(simulation.id, "nonexistent_option")

      ScenarioEngine.cleanup_scenario(simulation.id)
    end

    test "decision on non-existent simulation returns error" do
      assert {:error, :not_found} = ScenarioEngine.make_decision("fake-uuid", "option")
    end

    test "full scenario playthrough completes successfully" do
      {:ok, simulation} = ScenarioEngine.start_scenario(:hostage_negotiation, "test_full_play")

      # Play through all 5 steps
      result =
        Enum.reduce_while(1..10, simulation, fn _step, sim ->
          if sim.status == :completed do
            {:halt, sim}
          else
            first_option = List.first(sim.current_options)
            {:ok, updated} = ScenarioEngine.make_decision(sim.id, first_option.id)
            {:cont, updated}
          end
        end)

      assert result.status == :completed,
             "Hostage negotiation did not complete after playing all steps"

      assert is_atom(result.outcome), "Missing outcome after completion"

      ScenarioEngine.cleanup_scenario(result.id)
    end
  end

  describe "cleanup_scenario/1" do
    test "cleanup removes simulation from ETS" do
      {:ok, simulation} = ScenarioEngine.start_scenario(:active_shooter, "test_cleanup")
      assert :ok = ScenarioEngine.cleanup_scenario(simulation.id)
      assert {:error, :not_found} = ScenarioEngine.make_decision(simulation.id, "any")
    end

    test "cleanup is idempotent" do
      {:ok, simulation} = ScenarioEngine.start_scenario(:active_shooter, "test_idem")
      assert :ok = ScenarioEngine.cleanup_scenario(simulation.id)
      assert :ok = ScenarioEngine.cleanup_scenario(simulation.id)
    end
  end

  describe "scenario data quality" do
    test "each scenario has proper time limits" do
      expected_times = %{
        hostage_negotiation: 300,
        suicide_intervention: 180,
        active_shooter: 120,
        emergency_response: 360,
        chemical_incident: 240,
        natural_disaster: 540
      }

      for {scenario_type, expected_time} <- expected_times do
        {:ok, simulation} =
          ScenarioEngine.start_scenario(scenario_type, "test_time_#{scenario_type}")

        assert simulation.time_limit == expected_time,
               "#{scenario_type} expected time_limit #{expected_time}, got #{simulation.time_limit}"

        ScenarioEngine.cleanup_scenario(simulation.id)
      end
    end

    test "each scenario has correct total_steps" do
      expected_steps = %{
        hostage_negotiation: 5,
        suicide_intervention: 4,
        active_shooter: 4,
        emergency_response: 6,
        chemical_incident: 5,
        natural_disaster: 6
      }

      for {scenario_type, expected_steps_count} <- expected_steps do
        {:ok, simulation} =
          ScenarioEngine.start_scenario(scenario_type, "test_steps_#{scenario_type}")

        assert simulation.total_steps == expected_steps_count,
               "#{scenario_type} expected #{expected_steps_count} steps, got #{simulation.total_steps}"

        ScenarioEngine.cleanup_scenario(simulation.id)
      end
    end

    test "no scenario uses generic 'measured/balanced/aggressive' option pattern" do
      for scenario_type <- @all_scenarios do
        {:ok, simulation} =
          ScenarioEngine.start_scenario(scenario_type, "test_generic_#{scenario_type}")

        # Check first step options don't contain the generic text
        for option <- simulation.current_options do
          refute String.contains?(option.text, "Take a measured, methodical approach"),
                 "#{scenario_type} still uses generic 'measured' option text"

          refute String.contains?(option.text, "Balance speed with caution, delegating"),
                 "#{scenario_type} still uses generic 'balanced' option text"

          refute String.contains?(option.text, "Take immediate aggressive action"),
                 "#{scenario_type} still uses generic 'aggressive' option text"
        end

        ScenarioEngine.cleanup_scenario(simulation.id)
      end
    end
  end
end
