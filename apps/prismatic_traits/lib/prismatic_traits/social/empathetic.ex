defmodule PrismaticTraits.Social.Empathetic do
  @moduledoc """
  Empathetic trait implementation representing deep emotional resonance and understanding.

  This trait reflects a tendency toward sensitivity to others' emotions and influences compassionate behaviors and supportive responses.The Empathetic trait embodies a profound capacity to understand and share the feelings of others. This trait facilitates compassionate communication, active listening, and emotional support. Individuals with this trait are often drawn to helping professions and are skilled in conflict resolution.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions bolster empathetic traits, enhancing emotional resonance and supportive responses
    %{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        supportive_responses: min(1.0, state.supportive_responses + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations test empathy, slightly diminishing active listening and conflict resolution
    %{
      state
      | active_listening: max(0.6, state.active_listening - 0.1),
        conflict_resolution: max(0.5, state.conflict_resolution - 0.15)
    }
  end

  def handle_event(state, %{type: :sorrowful_encounter}) do
    # Sorrowful encounters significantly engage empathy, boosting compassionate communication
    %{
      state
      | compassionate_communication: min(1.0, state.compassionate_communication + 0.15)
    }
  end

  def handle_event(state, %{type: :neutral_interaction}) do
    # Neutral interactions maintain baseline empathetic states, with no changes
    state
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _emotional_resonance = Map.get(state, :emotional_resonance, 0.9)
    _compassionate_communication = Map.get(state, :compassionate_communication, 0.8)

    """
    Emphasize empathetic engagement by fostering understanding and support.

    Specifically:
    - Maintain a warm, understanding tone throughout interactions
    - Use compassionate language to validate and support others
    - Consider others' emotional perspectives and incorporate them into responses
    - Encourage open, honest communication to build trust and rapport
    - Approach interactions with patience and genuine concern
    """
  end
end
