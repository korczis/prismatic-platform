defmodule PrismaticTraits.Social.Diplomacy do
  @moduledoc """
  Diplomacy trait implementation representing the art of managing and navigating complex social interactions with tact and sensitivity.

  This trait reflects a tendency toward harmonious communication and influences conflict resolution, negotiation skills, and the ability to build consensus.The Diplomacy trait embodies the fine art of navigating social interactions with grace and sensitivity. It influences one's ability to mediate conflicts, negotiate agreements, and build consensus through empathetic and strategic communication. Adherents of this trait are often seen as peacemakers, skilled in fostering collaboration and understanding.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions bolster the trait's diplomatic capabilities, enhancing consensus-building and communication skills.
    %{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.1),
        empathetic_communication: min(1.0, state.empathetic_communication + 0.1)
    }
  end

  def handle_event(state, %{type: :cultural_exchange}) do
    # Cultural exchanges enrich the trait's cultural sensitivity, improving cross-cultural negotiation abilities.
    %{
      state
      | cultural_sensitivity: min(1.0, state.cultural_sensitivity + 0.15),
        negotiation_skill: min(1.0, state.negotiation_skill + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations put stress on diplomatic skills, requiring extra effort in conflict resolution and negotiation.
    %{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.1),
        negotiation_skill: max(0.6, state.negotiation_skill - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.85)
    _empathetic_communication = Map.get(state, :empathetic_communication, 0.9)

    """
    Express diplomacy by focusing on maintaining harmony and understanding in all interactions.

    Specifically:
    - Use language that promotes peace and cooperation
    - Highlight shared values and interests to foster agreement
    - Keep a steady and soothing tone to ease tensions
    - Engage in active listening to understand diverse perspectives
    - Encourage collaborative problem-solving and mutual respect
    """
  end
end
