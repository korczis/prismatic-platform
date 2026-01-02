defmodule PrismaticTraits.Cognitive.FlexibleAdaptation do
  @moduledoc """
  Flexible_adaptation trait implementation representing the capacity to adjust one's thinking and behavior in response to new and unexpected conditions.

  This trait reflects a tendency toward fluid thinking, versatility, and openness to change, and influences problem-solving, learning agility, and communication styles in dynamic environments.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `learning_agility` - Learning agility (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `cognitive_flexibility` - Cognitive flexibility (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          problem_solving: float(),
          learning_agility: float(),
          communication_style: float(),
          emotional_regulation: float(),
          cognitive_flexibility: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances the trait's capacity for flexible thinking and adaptability.
      positive: 1.2,
      # Baseline state where the trait maintains its usual influence.
      neutral: 1.0,
      # Negative interactions may hinder adaptability, leading to rigidity.
      negative: 0.8,
      # During conflict, flexible adaptation may struggle, reducing its effectiveness.
      conflict: 0.7
    },
    novelty_exposure: %{
      # High exposure to new experiences increases adaptability.
      high: 1.3,
      # Moderate novelty maintains adaptability at an optimal level.
      moderate: 1.1,
      # Low novelty exposure can diminish flexibility over time.
      low: 0.9,
      # No novelty exposure significantly reduces adaptive capacity.
      none: 0.7
    },
    stress_level: %{
      # Low stress enhances flexible adaptation by allowing more cognitive resources for creative solutions.
      low: 1.2,
      # Moderate stress keeps the trait balanced.
      moderate: 1.0,
      # High stress can reduce the ability to adapt flexibly.
      high: 0.8,
      # Overwhelming stress severely limits adaptability.
      overwhelming: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :flexible_adaptation,
    base_strength: 70,
    description: """
    Flexible adaptation is the cognitive ability to modify thinking and behavior to accommodate new and changing conditions. 
    It influences problem-solving strategies, learning processes, and the ability to communicate effectively in varying scenarios. 
    Individuals with strong flexible adaptation excel in rapidly changing environments and thrive on novelty and change.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Cognitive.ConcreteThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :learning_agility,
      :communication_style,
      :emotional_regulation,
      :cognitive_flexibility
    ],
    prompt_instructions: """
    Express the flexible_adaptation trait by embracing change and novelty in your approach.

    Specifically:
    - Use an open and exploratory tone
    - Choose words that suggest fluidity and possibility
    - Frame situations as opportunities for growth and learning
    - Express emotions with balance and adaptability
    - Approach interactions with curiosity and a willingness to adjust
    """,
    state: [
      problem_solving: 0.7,
      learning_agility: 0.75,
      communication_style: 0.8,
      emotional_regulation: 0.65,
      cognitive_flexibility: 0.7
    ]

  @impl true
@doc """
Handles the novel_experience event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.FlexibleAdaptation{}
    iex> event = %{type: :novel_experience}
    iex> updated_state = PrismaticTraits.Cognitive.FlexibleAdaptation.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.FlexibleAdaptation)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :novel_experience}) do

    # Exposure to novel experiences enhances flexible adaptation, boosting problem solving and cognitive flexibility.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.15),
        cognitive_flexibility: min(1.0, state.cognitive_flexibility + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress decreases adaptability, lowering learning agility and emotional regulation.
    %__MODULE__{
      state
      | learning_agility: max(0.2, state.learning_agility - 0.2),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge flexible adaptation, impacting communication style and emotional regulation.
    %__MODULE__{
      state
      | communication_style: max(0.2, state.communication_style - 0.1),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions boost flexibility and communication style.
    %__MODULE__{
      state
      | cognitive_flexibility: min(1.0, state.cognitive_flexibility + 0.1),
        communication_style: min(1.0, state.communication_style + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.FlexibleAdaptation.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.FlexibleAdaptation.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    problem_solving = Map.get(state, :problem_solving, 0.7)
    learning_agility = Map.get(state, :learning_agility, 0.75)
    _communication_style = Map.get(state, :communication_style, 0.8)
    _emotional_regulation = Map.get(state, :emotional_regulation, 0.65)
    cognitive_flexibility = Map.get(state, :cognitive_flexibility, 0.7)

    """
    Express flexible_adaptation by focusing on adaptive strategies and versatile thinking.

    Specifically:
    - Explore innovative solutions by leveraging your problem-solving strengths (#{problem_solving})
    - Embrace learning opportunities with agility (#{learning_agility})
    - Highlight your ability to adapt to new information and contexts
    - Use language that reflects cognitive flexibility (#{cognitive_flexibility})
    - Maintain an open and supportive communication style
    """
  end
end
