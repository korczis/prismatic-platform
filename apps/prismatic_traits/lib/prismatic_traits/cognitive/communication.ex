defmodule PrismaticTraits.Cognitive.Communication do
  @moduledoc """
  Communication trait implementation representing the nuanced ability to convey ideas effectively and empathetically.

  This trait reflects a tendency toward articulating thoughts clearly and influences responsiveness, adaptability in conversations, and emotional intelligence during interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `verbal_clarity` - Verbal clarity (0.0 to 1.0)
  - `emotional_intelligence` - Emotional intelligence (0.0 to 1.0)
  - `active_listening` - Active listening (0.0 to 1.0)
  - `adaptive_communication` - Adaptive communication (0.0 to 1.0)
  - `audience_engagement` - Audience engagement (0.0 to 1.0)This trait embodies the ability to convey ideas with clarity, empathy, and adaptability. It influences behaviors such as active listening, emotional intelligence, and the capacity to adjust communication styles based on the audience's needs.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the positive_feedback event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.Communication{}
      iex> event = %{type: :positive_feedback}
      iex> updated_state = PrismaticTraits.Cognitive.Communication.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.Communication)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback boosts confidence, enhancing verbal clarity and engagement.
    %{
      state
      | verbal_clarity: min(1.0, state.verbal_clarity + 0.1),
        audience_engagement: min(1.0, state.audience_engagement + 0.15)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback may cause self-doubt, reducing clarity and listening.
    %{
      state
      | verbal_clarity: max(0.2, state.verbal_clarity - 0.1),
        active_listening: max(0.2, state.active_listening - 0.15)
    }
  end

  def handle_event(state, %{type: :complex_discussion}) do
    # Complex discussions challenge adaptability and clarity.
    %{
      state
      | adaptive_communication: max(0.3, state.adaptive_communication - 0.1),
        verbal_clarity: max(0.2, state.verbal_clarity - 0.05)
    }
  end

  def handle_event(state, %{type: :supportive_environment}) do
    # A supportive environment enhances emotional intelligence and listening.
    %{
      state
      | emotional_intelligence: min(1.0, state.emotional_intelligence + 0.1),
        active_listening: min(1.0, state.active_listening + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Communication.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Communication.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    verbal_clarity = Map.get(state, :verbal_clarity, 0.7)
    emotional_intelligence = Map.get(state, :emotional_intelligence, 0.7)

    """
    Express communication by focusing on clarity and emotional resonance.

    Specifically:
    - Use clear, precise language to convey ideas effectively
    - Engage with the audience by demonstrating empathy and understanding
    - Adjust your communication style to suit the context and audience needs
    - Maintain a balanced emotional expression to foster connection
    - Approach interactions with openness and adaptability
    """
  end
end
