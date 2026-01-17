defmodule PrismaticTraits.Behavioral.Passivity do
  @moduledoc """
  Passivity trait implementation representing a tendency to remain inactive or inert.

  This trait reflects a tendency toward avoidance of conflict and influences a person's overall engagement with their environment, often exhibiting a preference for indirect communication and non-confrontational behavior.Passivity represents a behavioral tendency towards non-aggression and minimal engagement in contentious situations. Individuals with this trait often show a preference for indirect communication, finding comfort in routines and avoiding overt conflicts.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions encourage passivity, leading to enhanced comfort and reduced defensiveness.
    %{
      state
      | interpersonal_communication: min(1.0, state.interpersonal_communication + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.05)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations reduce passivity as the individual may need to engage more actively.
    %{
      state
      | conflict_avoidance: max(0.3, state.conflict_avoidance - 0.2),
        stress_management: max(0.4, state.stress_management - 0.15)
    }
  end

  def handle_event(state, %{type: :familiar_environment}) do
    # Familiar environments increase passivity as individuals feel more secure and less threatened.
    %{
      state
      | interpersonal_communication: min(1.0, state.interpersonal_communication + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(state, %{type: :unfamiliar_environment}) do
    # Unfamiliar environments decrease passivity due to uncertainty and the need for active adaptation.
    %{
      state
      | interpersonal_communication: max(0.5, state.interpersonal_communication - 0.1),
        emotional_resilience: max(0.5, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _interpersonal_communication = Map.get(state, :interpersonal_communication, 0.8)
    _conflict_avoidance = Map.get(state, :conflict_avoidance, 0.9)
    _decision_making = Map.get(state, :decision_making, 0.6)
    _emotional_resilience = Map.get(state, :emotional_resilience, 0.7)
    _stress_management = Map.get(state, :stress_management, 0.75)

    """
    Emphasize a passive approach by highlighting calmness and non-reactivity.

    Specifically:
    - Maintain a soft and reassuring tone in communication
    - Prioritize peace and understanding over confrontation
    - Present viewpoints neutrally, avoiding strong biases
    - Express emotions in a balanced, controlled manner
    - Engage with others to foster harmony and reduce tension
    """
  end
end
