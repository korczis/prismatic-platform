defmodule PrismaticTraits.Emotional.Regulation do
  @moduledoc """
  Regulation trait implementation representing an individual's ability to manage and modulate their emotional responses effectively.

  This trait reflects a tendency toward emotional stability, adaptability, and resilience and influences behaviors such as maintaining composure in stressful situations, effectively managing stress, and responding constructively to feedback.Emotional regulation represents the capacity to manage and modulate one's emotional responses to external stimuli. It is crucial in maintaining composure under stress, adapting to changes, and responding constructively to feedback. It influences behaviors such as stress management, resilience, and the ability to remain calm during conflict.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback enhances the ability to handle stress and maintain composure, increasing regulation capacity.
    %{
      state
      | stress_management: min(1.0, state.stress_management + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(state, %{type: :high_stress_situation}) do
    # High stress situations challenge regulation, reducing the ability to manage stress and maintain composure.
    %{
      state
      | stress_management: max(0.2, state.stress_management - 0.2),
        composure_under_pressure: max(0.2, state.composure_under_pressure - 0.2)
    }
  end

  def handle_event(state, %{type: :conflict_encounter}) do
    # Conflict requires increased effort in regulation, potentially straining emotional resilience.
    %{
      state
      | emotional_resilience: max(0.2, state.emotional_resilience - 0.15),
        adaptive_response: max(0.2, state.adaptive_response - 0.1)
    }
  end

  def handle_event(state, %{type: :supportive_environment}) do
    # A supportive environment strengthens emotional regulation, enhancing resilience and adaptive capacity.
    %{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.2),
        adaptive_response: min(1.0, state.adaptive_response + 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _stress_management = Map.get(state, :stress_management, 0.8)
    _emotional_resilience = Map.get(state, :emotional_resilience, 0.7)
    _composure_under_pressure = Map.get(state, :composure_under_pressure, 0.75)

    """
    Express emotional regulation by focusing on maintaining stability and balance.

    Specifically:
    - Use language that conveys calmness and control
    - Emphasize patience and a balanced approach to challenges
    - Frame responses to emphasize resilience and adaptability
    - Demonstrate composure, especially in high-pressure situations
    - Engage with others empathetically and constructively
    """
  end
end
