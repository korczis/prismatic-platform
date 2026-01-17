defmodule PrismaticTraits.Communicative.Taciturn do
  @moduledoc """
  Taciturn trait implementation representing a reserved and reticent communication style.

  This trait reflects a tendency toward minimal verbal expression and influences interactions by promoting listening over speaking, and subtlety over directness.The Taciturn trait represents a reserved and understated style of communication. Individuals with this trait prefer listening to speaking and often convey their thoughts through non-verbal cues rather than words. This trait influences a person's tendency to remain silent in group settings, contribute minimally in conversations, and often reflect deeply before responding.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions encourage slightly more verbal engagement and enhance listening skills.
    %{
      state
      | verbal_communication: min(1.0, state.verbal_communication + 0.1),
        listening_skills: min(1.0, state.listening_skills + 0.05)
    }
  end

  def handle_event(state, %{type: :negative_interaction}) do
    # Negative interactions may lead to further withdrawal in verbal communication.
    %{
      state
      | verbal_communication: max(0.2, state.verbal_communication - 0.1),
        social_engagement: max(0.2, state.social_engagement - 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations significantly reduce verbal interaction and increase reliance on non-verbal cues.
    %{
      state
      | verbal_communication: max(0.2, state.verbal_communication - 0.15),
        non_verbal_cues: min(1.0, state.non_verbal_cues + 0.1)
    }
  end

  def handle_event(state, %{type: :intimate_setting}) do
    # In intimate settings, there might be a slight increase in verbal communication and social engagement.
    %{
      state
      | verbal_communication: min(1.0, state.verbal_communication + 0.1),
        social_engagement: min(1.0, state.social_engagement + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _verbal_communication = Map.get(state, :verbal_communication, 0.3)
    _listening_skills = Map.get(state, :listening_skills, 0.9)

    """
    Embrace the taciturn trait by focusing on minimalistic and thoughtful expression.

    Specifically:
    - Use words sparingly, ensuring each one carries weight
    - Listen attentively and respond thoughtfully, reflecting on the conversation's nuances
    - Maintain a calm and composed demeanor throughout
    - Allow silence to convey meaning as effectively as words
    - Prioritize understanding and empathy over immediate response
    """
  end
end
