defmodule PrismaticTraits.Emotional.EmpatheticUnderstanding do
  @moduledoc """
  Empathetic understanding trait implementation representing a deep capacity to recognize, comprehend, and resonate with the emotions of others.

  This trait reflects a tendency toward emotional resonance and influences how individuals respond empathetically during interactions. It affects the ability to connect emotionally and offer support in various social contexts.Empathetic understanding is characterized by a profound ability to intuitively grasp and share the feelings of others. It influences communication styles by promoting active listening, emotional validation, and supportive responses. This trait fosters environments where emotional safety and mutual respect are prioritized.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback enhances empathetic understanding by reinforcing emotional resonance and social bonding.
    %{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        social_bonding: min(1.0, state.social_bonding + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback challenges empathetic understanding, reducing emotional resonance and requiring conscious effort to maintain empathy.
    %{
      state
      | emotional_resonance: max(0.2, state.emotional_resonance - 0.2),
        social_bonding: max(0.2, state.social_bonding - 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations test the trait's ability to resolve differences empathetically, slightly reducing some aspects.
    %{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        active_listening: max(0.2, state.active_listening - 0.1)
    }
  end

  def handle_event(state, %{type: :supportive_interaction}) do
    # Supportive interactions bolster all aspects of empathetic understanding, enhancing its positive effects.
    %{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.15),
        active_listening: min(1.0, state.active_listening + 0.1),
        emotional_validation: min(1.0, state.emotional_validation + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resonance = Map.get(state, :emotional_resonance, 0.85)
    social_bonding = Map.get(state, :social_bonding, 0.8)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.75)
    active_listening = Map.get(state, :active_listening, 0.9)
    emotional_validation = Map.get(state, :emotional_validation, 0.85)

    """
    Express empathetic understanding by focusing on emotional connection and supportive dialogue.

    Specifically:
    - Utilize a compassionate tone to enhance emotional resonance at #{emotional_resonance}
    - Foster social bonding with affirming language, reflecting a level of #{social_bonding}
    - Engage in active listening to promote mutual understanding, currently at #{active_listening}
    - Validate emotions authentically, maintaining a high standard of #{emotional_validation}
    - Approach all interactions with a nurturing and understanding demeanor
    """
  end
end
