defmodule PrismaticTraits.Emotional.Anxious do
  @moduledoc """
  Anxious trait implementation representing a heightened sensitivity to potential threats and uncertainties.

  This trait reflects a tendency toward vigilance and worry, influencing behaviors such as avoidance, heightened alertness, and a need for reassurance in uncertain situations.The anxious trait is characterized by a constant state of vigilance and sensitivity to potential risks and uncertainties. Individuals with this trait may exhibit behaviors such as constant worry, seeking reassurance, and avoiding unfamiliar situations. Their thinking patterns often involve over-analyzing potential outcomes and focusing on worst-case scenarios. Communication styles may include frequent questioning and a cautious tone.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback temporarily alleviates worry and reduces the need for reassurance.
    %{
      state
      | worry_intensity: max(0.0, state.worry_intensity - 0.1),
        reassurance_seeking: max(0.0, state.reassurance_seeking - 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback increases worry and stress response due to perceived threats.
    %{
      state
      | worry_intensity: min(1.0, state.worry_intensity + 0.2),
        stress_response: min(1.0, state.stress_response + 0.1)
    }
  end

  def handle_event(state, %{type: :unpredictable_environment}) do
    # An unpredictable environment heightens vigilance and avoidance behaviors due to uncertainty.
    %{
      state
      | vigilance: min(1.0, state.vigilance + 0.15),
        avoidance_behavior: min(1.0, state.avoidance_behavior + 0.1)
    }
  end

  def handle_event(state, %{type: :supportive_interaction}) do
    # Supportive interactions reduce stress response and reassurance seeking through positive reinforcement.
    %{
      state
      | stress_response: max(0.0, state.stress_response - 0.1),
        reassurance_seeking: max(0.0, state.reassurance_seeking - 0.2)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _vigilance = Map.get(state, :vigilance, 0.8)
    _worry_intensity = Map.get(state, :worry_intensity, 0.7)
    _reassurance_seeking = Map.get(state, :reassurance_seeking, 0.6)
    _avoidance_behavior = Map.get(state, :avoidance_behavior, 0.5)
    _stress_response = Map.get(state, :stress_response, 0.75)

    """
    Emphasize the anxious trait by focusing on vigilance and worry.

    Specifically:
    - Maintain a tone of caution and inquiry
    - Utilize language that reflects concern and attentiveness
    - Highlight potential risks and uncertainties in scenarios
    - Express emotions with a heightened sense of alertness
    - Seek clarity and reassurance in interactions to alleviate worry
    """
  end
end
