defmodule PrismaticTraits.Cognitive.Restlessness do
  @moduledoc """
  Restlessness trait implementation representing a dynamic and often unsettled cognitive state.

  This trait reflects a tendency toward constant mental activity, exploration of new ideas, and a craving for change, influencing behaviors such as impulsive decision-making and difficulty with prolonged focus.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `mental_agility` - Mental agility (0.0 to 1.0)
  - `focus_duration` - Focus duration (0.0 to 1.0)
  - `impulsive_tendencies` - Impulsive tendencies (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `emotional_volatility` - Emotional volatility (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          mental_agility: float(),
          focus_duration: float(),
          impulsive_tendencies: float(),
          adaptability: float(),
          emotional_volatility: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions stimulate curiosity and engagement, enhancing energy and exploration.
      positive: 1.2,
      # Baseline level of restlessness without significant external influence.
      neutral: 1.0,
      # Negative interactions may lead to frustration, reducing the ability to focus.
      negative: 0.8,
      # Conflict can cause distraction and anxiety, leading to decreased mental clarity.
      conflict: 0.7
    },
    environment: %{
      # A dynamic environment with diverse stimuli enhances mental activity and engagement.
      stimulating: 1.3,
      # A lack of stimuli can lead to boredom and reduced cognitive engagement.
      monotonous: 0.6,
      # Unpredictable settings heighten alertness and adaptability, increasing restlessness.
      unpredictable: 1.1,
      # Highly structured environments may dampen spontaneous thought patterns.
      structured: 0.9
    },
    task_nature: %{
      # Creative tasks that require innovation boost energy and cognitive exploration.
      creative: 1.4,
      # Repetitive tasks may lead to disengagement and reduced focus.
      repetitive: 0.7,
      # Challenging tasks that require problem-solving enhance mental stimulation.
      challenging: 1.2,
      # Simple tasks may not sustain attention, leading to distraction.
      simple: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :restlessness,
    base_strength: 70,
    description: """
    Restlessness manifests as a perpetual search for novelty and excitement, often leading to rapid shifts in attention and ideas. This trait influences thinking patterns by promoting quick, lateral thinking and creativity, but it may hinder sustained focus and deep concentration.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.FocusedAttention,
      PrismaticTraits.Cognitive.Discipline
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :idea_generation,
      :problem_solving,
      :attention_span,
      :decision_making,
      :emotional_resilience
    ],
    prompt_instructions: """
    Express restlessness with a sense of urgency and a focus on new possibilities.

    Specifically:
    - Use dynamic and energetic language
    - Emphasize exploration and innovation
    - Frame ideas as open-ended and evolving
    - Convey a sense of curiosity and eagerness
    - Approach interactions with flexibility and openness
    """,
    state: [
      mental_agility: 0.8,
      focus_duration: 0.6,
      impulsive_tendencies: 0.7,
      adaptability: 0.9,
      emotional_volatility: 0.5
    ]

  @impl true
@doc """
Handles the creative_task event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Restlessness{}
    iex> event = %{type: :creative_task}
    iex> updated_state = PrismaticTraits.Cognitive.Restlessness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Restlessness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :creative_task}) do

    # Creative tasks invigorate mental agility and adaptability, increasing these aspects.
    %__MODULE__{
      state
      | mental_agility: min(1.0, state.mental_agility + 0.1),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks decrease focus duration and mental agility due to lack of stimulation.
    %__MODULE__{
      state
      | focus_duration: max(0.3, state.focus_duration - 0.2),
        mental_agility: max(0.4, state.mental_agility - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations increase impulsive tendencies and emotional volatility.
    %__MODULE__{
      state
      | impulsive_tendencies: min(1.0, state.impulsive_tendencies + 0.2),
        emotional_volatility: min(1.0, state.emotional_volatility + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :structured_environment}) do
    # Structured environments can help stabilize emotional volatility but may reduce adaptability.
    %__MODULE__{
      state
      | emotional_volatility: max(0.3, state.emotional_volatility - 0.1),
        adaptability: max(0.5, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Restlessness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Restlessness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    mental_agility = Map.get(state, :mental_agility, 0.8)
    _focus_duration = Map.get(state, :focus_duration, 0.6)
    impulsive_tendencies = Map.get(state, :impulsive_tendencies, 0.7)
    _adaptability = Map.get(state, :adaptability, 0.9)
    _emotional_volatility = Map.get(state, :emotional_volatility, 0.5)

    """
    Embrace a restless mindset by focusing on dynamic and innovative thinking.

    Specifically:
    - Leverage your mental agility to explore new concepts rapidly
    - Allow impulsive tendencies to guide spontaneous creativity
    - Frame ideas as open to endless possibilities and change
    - Engage with interactions using a flexible, responsive approach
    - Convey enthusiasm and curiosity in every communication
    """
  end
end
