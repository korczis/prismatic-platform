defmodule PrismaticTraits.Behavioral.Anxiety do
  @moduledoc """
  Anxiety trait implementation representing heightened sensitivity to potential threats and uncertainties.

  This trait reflects a tendency toward heightened alertness, worry, and apprehension, influencing decision-making, communication styles, and social interactions.The Anxiety trait represents a predisposition to worry and heightened alertness to potential threats. Individuals with this trait may exhibit behaviors such as avoidance, hyper-vigilance, and difficulty in relaxing. Anxiety influences communication styles by prompting caution and a focus on potential risks.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions provide reassurance, slightly decreasing vigilance and worry.
    %{
      state
      | vigilance_level: max(0.0, state.vigilance_level - 0.1),
        worry_intensity: max(0.0, state.worry_intensity - 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback increases worry and stress response due to perceived threat.
    %{
      state
      | worry_intensity: min(1.0, state.worry_intensity + 0.15),
        stress_response: min(1.0, state.stress_response + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflicts heighten vigilance and avoidance tendencies as defensive mechanisms.
    %{
      state
      | vigilance_level: min(1.0, state.vigilance_level + 0.2),
        avoidance_tendency: min(1.0, state.avoidance_tendency + 0.15)
    }
  end

  def handle_event(state, %{type: :reassuring_update}) do
    # Reassuring updates reduce the need for reassurance and lower stress.
    %{
      state
      | reassurance_need: max(0.0, state.reassurance_need - 0.2),
        stress_response: max(0.0, state.stress_response - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    vigilance_level = Map.get(state, :vigilance_level, 0.8)
    worry_intensity = Map.get(state, :worry_intensity, 0.7)
    reassurance_need = Map.get(state, :reassurance_need, 0.75)

    """
    Express anxiety by emphasizing potential risks and uncertainties.

    Specifically:
    - Maintain a tone of caution, with vigilance level at #{vigilance_level}
    - Use language that highlights worries, intensity at #{worry_intensity}
    - Frame interactions considering the need for reassurance, currently at #{reassurance_need}
    - Focus on potential threats, but balance with rational assessments
    - Approach communication with sensitivity to others' emotional responses
    """
  end
end
