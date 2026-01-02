defmodule PrismaticTraits.Cognitive.Ambitious do
  @moduledoc """
  Ambitious trait implementation representing a strong desire to achieve success and reach high goals.

  This trait reflects a tendency toward high aspiration levels and influences goal-oriented behaviors and perseverance.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `goal_focus` - Goal focus (0.0 to 1.0)
  - `risk_tolerance` - Risk tolerance (0.0 to 1.0)
  - `resilience` - Resilience (0.0 to 1.0)
  - `strategic_thinking` - Strategic thinking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          goal_focus: float(),
          risk_tolerance: float(),
          resilience: float(),
          strategic_thinking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel ambition by providing encouragement and validation.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly dampen ambition but can also motivate to overcome obstacles.
      negative: 0.9,
      # During conflict, ambition may struggle due to potential distractions from primary goals.
      conflict: 0.7
    },
    environmental_conditions: %{
      # Ambition thrives in challenging environments that offer growth opportunities.
      challenging: 1.4,
      # Supportive conditions bolster ambition by providing necessary resources.
      supportive: 1.2,
      # Stagnant environments can stifle ambition due to lack of progress.
      stagnant: 0.8,
      # Restrictive environments significantly dampen ambition by limiting possibilities.
      restrictive: 0.6
    },
    personal_health: %{
      # Optimal health enhances ambition by ensuring high energy and focus.
      optimal: 1.5,
      # Moderate health supports ambition but may require additional effort.
      moderate: 1.1,
      # Poor health can significantly hinder ambition due to limited physical or mental capacity.
      poor: 0.7,
      # Critical health conditions drastically reduce ambition as survival becomes the priority.
      critical: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :ambitious,
    base_strength: 70,
    description: """
    The Ambitious trait is characterized by a relentless drive to achieve excellence and attain high goals.
    Individuals with this trait are often highly motivated, resilient, and willing to take calculated risks to succeed.
    Ambition influences strategic planning, persistence in the face of challenges, and a forward-thinking mindset.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.StrategicPlanning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Complacency,
      PrismaticTraits.Cognitive.Cautiousness,
      PrismaticTraits.Cognitive.ConcreteThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :risk_taking,
      :long_term_planning,
      :persistence,
      :self_motivation,
      :competitive_drive
    ],
    prompt_instructions: """
    Express ambition by emphasizing goals and achievements.

    Specifically:
    - Use assertive and confident language
    - Focus on future potential and success stories
    - Frame discussions around overcoming challenges
    - Express emotions of determination and eagerness
    - Approach interactions with a goal-oriented mindset
    """,
    state: [
      goal_focus: 0.8,
      risk_tolerance: 0.7,
      resilience: 0.75,
      strategic_thinking: 0.8
    ]

  @impl true
@doc """
Handles the goal_achievement event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Ambitious{}
    iex> event = %{type: :goal_achievement}
    iex> updated_state = PrismaticTraits.Cognitive.Ambitious.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Ambitious)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :goal_achievement}) do

    # Achieving a goal boosts the ambition, reinforcing goal focus and strategic thinking.
    %__MODULE__{
      state
      | goal_focus: min(1.0, state.goal_focus + 0.1),
        strategic_thinking: min(1.0, state.strategic_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Experiencing a setback may temporarily decrease resilience and risk tolerance.
    %__MODULE__{
      state
      | resilience: max(0.5, state.resilience - 0.1),
        risk_tolerance: max(0.5, state.risk_tolerance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback enhances goal focus and resilience.
    %__MODULE__{
      state
      | goal_focus: min(1.0, state.goal_focus + 0.05),
        resilience: min(1.0, state.resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_situation}) do
    # High stakes situations may increase strategic thinking and risk tolerance as ambition rises to meet the challenge.
    %__MODULE__{
      state
      | strategic_thinking: min(1.0, state.strategic_thinking + 0.2),
        risk_tolerance: min(1.0, state.risk_tolerance + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Ambitious.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Ambitious.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    goal_focus = Map.get(state, :goal_focus, 0.7)
    resilience = Map.get(state, :resilience, 0.6)

    """
    Express ambition by focusing on achieving excellence and setting high goals.

    Specifically:
    - Use language that reflects a strong drive and determination
    - Emphasize the importance of resilience, especially during challenges
    - Highlight strategic approaches to overcome obstacles
    - Showcase a willingness to take risks for greater rewards
    - Inspire others with stories of perseverance and success
    """
  end
end
