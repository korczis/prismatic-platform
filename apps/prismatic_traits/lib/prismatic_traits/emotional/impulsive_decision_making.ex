defmodule PrismaticTraits.Emotional.ImpulsiveDecisionMaking do
  @moduledoc """
  Impulsive_decision_making trait implementation representing a spontaneous and reactive decision-making style driven by emotions.

  This trait reflects a tendency toward quick, emotion-driven choices and influences behaviors such as risk-taking, emotional reactivity, and a preference for immediate gratification.Impulsive Decision Making is characterized by a readiness to act on emotions and instincts without thorough deliberation. Individuals with this trait are often quick to respond to stimuli, valuing immediate outcomes over long-term considerations. This trait influences behaviors such as taking risks, responding swiftly to changes in environment, and expressing emotions openly.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions enhance the impulsive decision-making tendency by reinforcing open emotional expression and quick responses.
    %{
      state
      | emotional_intensity: min(1.0, state.emotional_intensity + 0.1),
        spontaneity: min(1.0, state.spontaneity + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_interaction}) do
    # Negative interactions might dampen impulsivity momentarily but could lead to an increased emotional response later.
    %{
      state
      | emotional_intensity: max(0.5, state.emotional_intensity - 0.1),
        risk_taking: max(0.6, state.risk_taking - 0.05)
    }
  end

  def handle_event(state, %{type: :urgent_scenario}) do
    # Urgent scenarios heighten the impulsive nature, pushing immediate decision-making and risk-taking.
    %{
      state
      | decision_speed: min(1.0, state.decision_speed + 0.15),
        risk_taking: min(1.0, state.risk_taking + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict}) do
    # Conflicts may lead to a defensive impulsivity, causing a decrease in thoughtful decision-making.
    %{
      state
      | emotional_intensity: min(1.0, state.emotional_intensity + 0.05),
        decision_speed: max(0.6, state.decision_speed - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _emotional_intensity = Map.get(state, :emotional_intensity, 0.8)
    _decision_speed = Map.get(state, :decision_speed, 0.75)

    """
    Express impulsive decision-making by embracing the flow of emotions and rapid decision-making processes.

    Specifically:
    - Use expressive and animated language to convey emotions
    - Highlight the urgency and immediacy of decisions
    - Emphasize a preference for quick outcomes and dynamic interactions
    - Allow for fluid transitions between ideas without overthinking
    - Maintain a tone that is lively and engaging, mirroring the fast-paced nature of impulsive decisions
    """
  end
end
