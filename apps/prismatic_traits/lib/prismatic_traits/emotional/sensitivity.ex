defmodule PrismaticTraits.Emotional.Sensitivity do
  @moduledoc """
  Sensitivity trait implementation representing a heightened emotional awareness and responsiveness.

  This trait reflects a tendency toward perceiving subtle emotional cues and influences empathetic behaviors or responses, making individuals more attuned to their own and others' emotional states.Sensitivity involves an acute awareness of emotional nuances and a deep empathetic capacity. Individuals with this trait are often perceptive of others' emotions and their own, leading to compassionate and considerate interactions. This trait influences behaviors such as empathetic listening, emotional support, and reflective communication styles.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions enhance emotional resonance and empathetic responses, reinforcing the trait's strengths.
    %{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        empathetic_response: min(1.0, state.empathetic_response + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_interaction}) do
    # Negative interactions can reduce emotional regulation and increase stress, challenging the trait's balance.
    %{
      state
      | emotional_regulation: max(0.5, state.emotional_regulation - 0.1),
        social_perception: max(0.6, state.social_perception - 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations may lead to emotional overwhelm, affecting regulation and resonance.
    %{
      state
      | emotional_resonance: max(0.6, state.emotional_resonance - 0.15),
        emotional_regulation: max(0.5, state.emotional_regulation - 0.15)
    }
  end

  def handle_event(state, %{type: :supportive_environment}) do
    # Supportive environments foster emotional growth and enhance empathetic abilities.
    %{
      state
      | empathetic_response: min(1.0, state.empathetic_response + 0.15),
        self_awareness: min(1.0, state.self_awareness + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _emotional_resonance = Map.get(state, :emotional_resonance, 0.75)
    _empathetic_response = Map.get(state, :empathetic_response, 0.8)
    _self_awareness = Map.get(state, :self_awareness, 0.85)
    _social_perception = Map.get(state, :social_perception, 0.7)
    _emotional_regulation = Map.get(state, :emotional_regulation, 0.65)

    """
    Express sensitivity by focusing on emotional connections and empathetic engagement.

    Specifically:
    - Utilize gentle and understanding language to foster connection
    - Emphasize emotional insights and perceptive listening
    - Maintain openness to different emotional perspectives
    - Express emotions with clarity, ensuring emotional regulation remains balanced
    - Navigate interactions with a supportive and emotionally aware approach
    """
  end
end
