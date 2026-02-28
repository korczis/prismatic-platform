defmodule PrismaticTraits.Communicative.EmpathicResponder do
  @moduledoc """
  Empathic_responder trait implementation representing the intrinsic ability to deeply understand and respond to others' emotions.

  This trait reflects a tendency toward heightened emotional awareness, sensitivity, and responsiveness, influencing how individuals navigate social interactions and provide support.The Empathic Responder trait encapsulates the profound capacity to intuitively and emotionally connect with others. It influences behaviors that prioritize emotional understanding, active listening, and supportive communication styles, fostering environments where individuals feel heard and valued.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions enhance empathic responders' ability to connect and support others.
    %{
      state
      | emotional_awareness: min(1.0, state.emotional_awareness + 0.1),
        active_listening: min(1.0, state.active_listening + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations challenge the trait, requiring more effort to maintain empathy and calm.
    %{
      state
      | supportive_communication: max(0.7, state.supportive_communication - 0.1),
        conflict_resolution: max(0.7, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(state, %{type: :emotional_outburst}) do
    # Emotional outbursts test the empathic responder's ability to remain composed and understanding.
    %{
      state
      | emotional_awareness: max(0.7, state.emotional_awareness - 0.1),
        active_listening: max(0.7, state.active_listening - 0.1)
    }
  end

  def handle_event(state, %{type: :supportive_feedback}) do
    # Receiving supportive feedback reinforces the trait's positive expression.
    %{
      state
      | supportive_communication: min(1.0, state.supportive_communication + 0.1),
        relationship_building: min(1.0, state.relationship_building + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_awareness = Map.get(state, :emotional_awareness, 0.8)
    active_listening = Map.get(state, :active_listening, 0.7)
    supportive_communication = Map.get(state, :supportive_communication, 0.9)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.75)
    relationship_building = Map.get(state, :relationship_building, 0.85)

    """
    Express empathic_responder by immersing yourself in the emotional landscape of interactions.

    Specifically:
    - Use a nurturing and compassionate tone to reflect emotional_awareness (#{emotional_awareness})
    - Prioritize active_listening (#{active_listening}) to ensure others feel heard and understood
    - Employ supportive_communication (#{supportive_communication}) to convey empathy and encouragement
    - Foster relationship_building (#{relationship_building}) by creating safe, trusting environments
    """
  end
end
