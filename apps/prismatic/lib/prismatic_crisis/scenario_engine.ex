defmodule PrismaticCrisis.ScenarioEngine do
  def start_scenario(scenario_type, _user_id) do
    simulation = %{
      id: Ecto.UUID.generate(),
      scenario_type: scenario_type,
      scenario_data: get_scenario_data(scenario_type),
      current_options: get_options(scenario_type, 1),
      time_limit: 60,
      total_steps: 3,
      status: :active,
      last_consequence: %{text: "Scenario started.", type: :info}
    }
    {:ok, simulation}
  end

  def make_decision(simulation_id, option_id) do
    # Just mock advancing the state
    step = 
      case option_id do
        "opt_1_" <> _ -> 2
        "opt_2_" <> _ -> 3
        "opt_3_" <> _ -> 4
        _ -> 2
      end

    status = if step > 3, do: :completed, else: :active

    simulation = %{
      id: simulation_id,
      status: status,
      current_options: get_options(:any, step),
      last_consequence: %{
        text: "Your decision had a positive impact.",
        type: :success,
        score_impact: 10
      }
    }
    {:ok, simulation}
  end

  def cleanup_scenario(_id), do: :ok

  defp get_scenario_data(type) do
    %{
      briefing: "This is a simulated briefing for #{type}. Please evaluate the situation and prepare to make decisions under time pressure.",
      objectives: ["Keep everyone safe", "De-escalate the situation"],
      rules: ["Every decision affects the outcome", "Time is limited"]
    }
  end

  defp get_options(_type, step) do
    if step > 3 do
      []
    else
      [
        %{id: "opt_#{step}_1", text: "Attempt direct communication with a calm approach.", risk_level: :low},
        %{id: "opt_#{step}_2", text: "Wait for additional support to arrive.", risk_level: :medium},
        %{id: "opt_#{step}_3", text: "Take immediate decisive action to secure the area.", risk_level: :high}
      ]
    end
  end
end
