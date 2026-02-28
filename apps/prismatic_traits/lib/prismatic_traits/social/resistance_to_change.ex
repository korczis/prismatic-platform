defmodule PrismaticTraits.Social.ResistanceToChange do
  @moduledoc """
  Resistance_to_change trait implementation representing a reluctance to adapt to new situations or ideas.

  This trait reflects a tendency toward maintaining the status quo and influences how individuals respond to novel circumstances, often preferring familiarity over innovation.This trait represents a strong preference for maintaining existing routines and methods. It influences decision-making patterns, often leading to cautious and conservative approaches. Individuals with this trait may struggle with flexibility and adaptability, preferring tried-and-true methods over experimentation.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_change_experience}) do
    # Positive change experiences slightly reduce resistance by increasing openness
    %{
      state
      | innovation_openness: min(1.0, state.innovation_openness + 0.1),
        adaptation_ability: min(1.0, state.adaptation_ability + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_change_experience}) do
    # Negative change experiences reinforce resistance, decreasing openness and adaptability
    %{
      state
      | innovation_openness: max(0.3, state.innovation_openness - 0.2),
        adaptation_ability: max(0.3, state.adaptation_ability - 0.2)
    }
  end

  def handle_event(state, %{type: :stable_period}) do
    # Stable periods increase routine preference, reinforcing resistance to change
    %{
      state
      | routine_preference: min(1.0, state.routine_preference + 0.1)
    }
  end

  def handle_event(state, %{type: :dynamic_period}) do
    # Dynamic periods challenge resistance, encouraging adaptability
    %{
      state
      | adaptation_ability: min(1.0, state.adaptation_ability + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _decision_making = Map.get(state, :decision_making, 0.75)
    _risk_assessment = Map.get(state, :risk_assessment, 0.8)
    _innovation_openness = Map.get(state, :innovation_openness, 0.5)
    _routine_preference = Map.get(state, :routine_preference, 0.85)
    _adaptation_ability = Map.get(state, :adaptation_ability, 0.6)

    """
    Express resistance_to_change by focusing on decision-making and innovation openness.

    Specifically:
    - Use a balanced approach in decision-making, weighing options carefully
    - Highlight a moderate openness to new ideas, while preferring proven methods
    - Emphasize the importance of stability and predictability in solutions
    - Communicate with caution, ensuring clarity and reliability
    - Approach novel situations with a deliberate and thoughtful demeanor
    """
  end
end
