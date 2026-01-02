defmodule PrismaticTraits.Cognitive.FlexibleThinking do
  @moduledoc """
  Flexible_thinking trait implementation representing the ability to adapt thoughts and behaviors in response to changing circumstances.

  This trait reflects a tendency toward adaptability, openness to new ideas, and influences problem-solving strategies and creative responses.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `openness_to_change` - Openness to change (0.0 to 1.0)
  - `creative_problem_solving` - Creative problem solving (0.0 to 1.0)
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  - `strategic_flexibility` - Strategic flexibility (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          adaptability: float(),
          openness_to_change: float(),
          creative_problem_solving: float(),
          emotional_resilience: float(),
          strategic_flexibility: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage openness and adaptability, enhancing flexible thinking.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions might lead to rigidity and reduced adaptability.
      negative: 0.8,
      # During conflict, flexible thinking may be challenged, leaning towards defensive patterns.
      conflict: 0.7
    },
    environmental_change: %{
      # Baseline
      stable: 1.0,
      # Dynamic environments stimulate flexible thinking by requiring adaptation.
      dynamic: 1.3,
      # Slight increase as unpredictability can trigger creative thinking.
      unpredictable: 1.1,
      # In chaotic circumstances, flexible thinking might be strained by overwhelming stimuli.
      chaotic: 0.9
    },
    decision_making: %{
      # Baseline
      routine: 1.0,
      # Strategic decisions benefit from flexible thinking through considering multiple outcomes.
      strategic: 1.4,
      # Spontaneous decisions can leverage quick adaptability.
      spontaneous: 1.2,
      # Pressure can limit the ability to think flexibly, favoring quick, less-considered responses.
      pressured: 0.85
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :flexible_thinking,
    base_strength: 70,
    description: """
    Flexible thinking is characterized by the ability to shift perspectives and adapt strategies in response to new information. It influences how individuals approach problem-solving, enabling creative solutions and innovative ideas. Those with strong flexible thinking skills often communicate in a dynamic and versatile manner, adjusting their language to suit different audiences and contexts.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Cognitive.CriticalJudgment,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Social.Conservatism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :adaptation_to_change,
      :creative_expression,
      :interpersonal_communication,
      :strategic_planning,
      :resilience
    ],
    prompt_instructions: """
    Flexible thinking should be expressed with a focus on creativity and adaptability. 

    Specifically:
    - Use dynamic and varied language to reflect an openness to new ideas
    - Frame challenges as opportunities for growth and innovation
    - Express emotions in a balanced manner, showing both empathy and clarity
    - Engage in interactions with a collaborative and open-minded approach
    """,
    state: [
      adaptability: 0.8,
      openness_to_change: 0.75,
      creative_problem_solving: 0.85,
      emotional_resilience: 0.7,
      strategic_flexibility: 0.9
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.FlexibleThinking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.FlexibleThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.FlexibleThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    %__MODULE__{
      state
      | # Positive feedback boosts confidence in adapting to new ideas.
        adaptability: min(1.0, state.adaptability + 0.1),
        # Encourages openness to new experiences.
        openness_to_change: min(1.0, state.openness_to_change + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    %__MODULE__{
      state
      | # Negative feedback can cause a temporary dip in adaptability.
        adaptability: max(0.5, state.adaptability - 0.1),
        # May lead to reduced openness temporarily.
        openness_to_change: max(0.5, state.openness_to_change - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_challenge}) do
    %__MODULE__{
      state
      | # Unexpected challenges stimulate creative thinking.
        creative_problem_solving: min(1.0, state.creative_problem_solving + 0.15),
        # Encourages reevaluation of strategies.
        strategic_flexibility: min(1.0, state.strategic_flexibility + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    %__MODULE__{
      state
      | # Routine tasks may slightly reduce the need for adaptability.
        adaptability: max(0.5, state.adaptability - 0.05),
        # Routine tasks may not require creative solutions.
        creative_problem_solving: max(0.5, state.creative_problem_solving - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.FlexibleThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.FlexibleThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    adaptability = Map.get(state, :adaptability, 0.7)
    openness_to_change = Map.get(state, :openness_to_change, 0.7)
    _creative_problem_solving = Map.get(state, :creative_problem_solving, 0.7)

    """
    Express flexible_thinking by focusing on adapting to new ideas and environments.

    Specifically:
    - Consider multiple perspectives and embrace change with ease
    - Use language that reflects creativity and innovation, adjusting tone as needed
    - Approach challenges as opportunities for growth and learning
    - Maintain emotional balance and convey empathy in interactions
    - Collaborate openly, encouraging diverse viewpoints and adaptive strategies
    """
  end
end
