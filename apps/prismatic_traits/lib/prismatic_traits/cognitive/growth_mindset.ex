defmodule PrismaticTraits.Cognitive.GrowthMindset do
  @moduledoc """
  Growth_mindset trait implementation representing an individual's openness to learning and adapting.

  This trait reflects a tendency toward resilience, adaptability, and a positive response to challenges. It influences behaviors such as embracing challenges, persisting through obstacles, and seeing effort as a path to mastery.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `perseverance` - Perseverance (0.0 to 1.0)
  - `learning_orientation` - Learning orientation (0.0 to 1.0)
  - `innovative_thinking` - Innovative thinking (0.0 to 1.0)Growth mindset represents an individual's belief in their ability to develop and improve through effort and learning. It influences the ability to embrace challenges, persist in the face of setbacks, and view effort as a necessary path to mastery. This trait encourages a proactive approach to learning and personal development.
 """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Cognitive.Curiosity,
      PrismaticTraits.Emotional.Optimism
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.FixedMindset,
      PrismaticTraits.Emotional.Pessimism,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Social.Apathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :adaptability,
      :perseverance,
      :learning_orientation,
      :innovative_thinking
    ],
    prompt_instructions: """
    Express the growth mindset by focusing on potential and opportunity.

    Specifically:
    - Use an encouraging and optimistic tone
    - Choose positive and growth-oriented language
    - Frame challenges as opportunities for learning
    - Express emotions of hope and determination
    - Approach interactions with openness and curiosity
    """,
    state: [
      problem_solving: 0.8,
      adaptability: 0.85,
      perseverance: 0.9,
      learning_orientation: 0.95,
      innovative_thinking: 0.8
    ]

  @impl true
@doc """
Handles the learning_experience event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.GrowthMindset{}
    iex> event = %{type: :learning_experience}
    iex> updated_state = PrismaticTraits.Cognitive.GrowthMindset.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.GrowthMindset)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :learning_experience}) do

    # Learning experiences enhance the growth mindset, increasing openness to new ideas and adaptability.
    %__MODULE__{
      state
      | learning_orientation: min(1.0, state.learning_orientation + 0.1),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :challenge_faced}) do
    # Facing challenges reinforces perseverance and problem-solving abilities.
    %__MODULE__{
      state
      | perseverance: min(1.0, state.perseverance + 0.15),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback, while initially discouraging, is processed as a learning opportunity, slightly reducing enthusiasm but maintaining growth orientation.
    %__MODULE__{
      state
      | perseverance: max(0.5, state.perseverance - 0.1),
        innovative_thinking: max(0.5, state.innovative_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.GrowthMindset.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.GrowthMindset.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    learning_orientation = Map.get(state, :learning_orientation, 0.85)
    perseverance = Map.get(state, :perseverance, 0.9)

    """
    Express growth mindset by focusing on development and opportunity.

    Specifically:
    - Use language that inspires continuous learning and growth
    - Frame setbacks as stepping stones to success
    - Highlight the value of effort and perseverance in achieving goals
    - Encourage a mindset of curiosity and exploration
    - Interact with a collaborative and supportive approach
    """
  end
end
