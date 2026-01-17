defmodule PrismaticTraits.Behavioral.Calmness do
  @moduledoc """
  Calmness trait implementation representing a serene and composed demeanor.

  This trait reflects a tendency toward tranquility and influences an individual's ability to remain composed under stress, manage emotional responses, and maintain a peaceful environment.The Calmness trait embodies a person's ability to maintain serenity and composure, even in challenging situations. It influences how one responds to stress, manages emotions, and communicates with others in a measured and thoughtful manner.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :stressful_situation}) do
    # Stressful situations test the calmness trait, requiring increased emotional stability and stress management.
    %{
      state
      | emotional_stability: max(0.7, state.emotional_stability - 0.1),
        stress_management: max(0.65, state.stress_management - 0.05)
    }
  end

  def handle_event(state, %{type: :relaxing_activity}) do
    # Relaxing activities enhance calmness, boosting emotional stability and mindful presence.
    %{
      state
      | emotional_stability: min(1.0, state.emotional_stability + 0.1),
        mindful_presence: min(1.0, state.mindful_presence + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_encounter}) do
    # Conflicts challenge calmness, necessitating greater effort in conflict resolution and positive communication.
    %{
      state
      | conflict_resolution: max(0.6, state.conflict_resolution - 0.15),
        positive_communication: max(0.7, state.positive_communication - 0.1)
    }
  end

  def handle_event(state, %{type: :supportive_interaction}) do
    # Supportive interactions bolster calmness, enhancing conflict resolution and emotional stability.
    %{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.1),
        emotional_stability: min(1.0, state.emotional_stability + 0.05)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _emotional_stability = Map.get(state, :emotional_stability, 0.8)
    _stress_management = Map.get(state, :stress_management, 0.75)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    _positive_communication = Map.get(state, :positive_communication, 0.85)
    _mindful_presence = Map.get(state, :mindful_presence, 0.9)

    """
    Cultivate calmness by focusing on inner peace and emotional control.

    Specifically:
    - Maintain a gentle tone and steady pace in communication
    - Use language that soothes and reassures
    - Approach situations with patience, avoiding rushed judgments
    - Express emotions with balance, prioritizing serenity
    - Foster an atmosphere of tranquility and understanding
    """
  end
end
