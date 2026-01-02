defmodule PrismaticTraits.Cognitive.OpenMindedness do
  @moduledoc """
  Open_mindedness trait implementation representing a flexible and adaptive approach to thinking and interacting.

  This trait reflects a tendency toward accepting a variety of perspectives and influences behaviors such as embracing novel ideas and being receptive to change.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `curiosity` - Curiosity (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `perspective_taking` - Perspective taking (0.0 to 1.0)
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          curiosity: float(),
          adaptability: float(),
          perspective_taking: float(),
          emotional_resilience: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the openness to new ideas and perspectives.
      positive: 1.2,
      # Baseline, reflecting normal openness without external influence.
      neutral: 1.0,
      # Negative interactions can reduce openness, leading to defensive behavior.
      negative: 0.8,
      # During conflict, open-mindedness may decrease as a protective response.
      conflict: 0.7
    },
    environment_type: %{
      # Supportive environments bolster open-mindedness by providing a safe space for exploration.
      supportive: 1.3,
      # Challenging environments can stimulate open-mindedness if not overwhelming.
      challenging: 1.1,
      # Restrictive environments dampen open-mindedness by limiting exposure to new ideas.
      restrictive: 0.6,
      # Dynamic environments enhance adaptability, encouraging open-minded responses.
      dynamic: 1.4
    },
    emotional_state: %{
      # A calm emotional state supports open-mindedness, allowing for thoughtful consideration.
      calm: 1.2,
      # Anxiety can constrict open-minded thinking, leading to closed-off responses.
      anxious: 0.7,
      # Excitement can fuel open-mindedness by promoting enthusiasm for new experiences.
      excited: 1.3,
      # Indifference might slightly reduce open-mindedness, as engagement is lower.
      indifferent: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :open_mindedness,
    # Reflects a strong baseline inclination towards open-mindedness.
    base_strength: 70,
    description: """
    Open-mindedness represents a willingness to consider new ideas and perspectives, fostering adaptability and growth.
    It influences behaviors such as curiosity, acceptance of diverse viewpoints, and a readiness to revise opinions based on new information.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Dogmatism,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Social.Stubbornness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :curiosity,
      :adaptability,
      :critical_thinking,
      :perspective_taking,
      :emotional_resilience
    ],
    prompt_instructions: """
    Express open-mindedness by embracing multiple viewpoints and considering abstract concepts.

    Specifically:
    - Maintain a curious and inquisitive tone
    - Use inclusive and exploratory language
    - Frame discussions as opportunities for learning
    - Balance logic with empathy in emotional expression
    - Engage in interactions with a collaborative approach
    """,
    state: [
      curiosity: 0.8,
      adaptability: 0.75,
      perspective_taking: 0.7,
      emotional_resilience: 0.7
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.OpenMindedness{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.OpenMindedness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.OpenMindedness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions increase open-mindedness by reinforcing the value of diverse perspectives.
    %__MODULE__{
      state
      | curiosity: min(1.0, state.curiosity + 0.1),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can lead to defensiveness, reducing open-mindedness temporarily.
    %__MODULE__{
      state
      | perspective_taking: max(0.2, state.perspective_taking - 0.2),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :challenging_environment}) do
    # Challenging environments can stimulate open-mindedness if they encourage problem-solving.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.15),
        curiosity: min(1.0, state.curiosity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments enhance open-mindedness by providing a secure space for exploration.
    %__MODULE__{
      state
      | perspective_taking: min(1.0, state.perspective_taking + 0.2),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.OpenMindedness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.OpenMindedness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    curiosity = Map.get(state, :curiosity, 0.8)
    adaptability = Map.get(state, :adaptability, 0.75)

    """
    Express open-mindedness by focusing on curiosity and adaptability.

    Specifically:
    - Maintain a curious approach to new information, seeking to understand and learn
    - Adapt ideas and opinions based on new insights and perspectives
    - Foster an environment of openness and inclusivity
    - Communicate with a tone that encourages exploration and dialogue
    """
  end
end
