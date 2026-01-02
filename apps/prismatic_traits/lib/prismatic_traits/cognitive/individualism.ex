defmodule PrismaticTraits.Cognitive.Individualism do
  @moduledoc """
  Individualism trait implementation representing a strong focus on personal autonomy and self-reliance.

  This trait reflects a tendency toward self-direction and influences behaviors such as decision-making, personal expression, and interactions with group dynamics.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `personal_autonomy` - Personal autonomy (0.0 to 1.0)
  - `self_reliance` - Self reliance (0.0 to 1.0)
  - `independence` - Independence (0.0 to 1.0)
  - `assertiveness` - Assertiveness (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          personal_autonomy: float(),
          self_reliance: float(),
          independence: float(),
          assertiveness: float(),
          adaptability: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster confidence in self-reliance and autonomy.
      positive: 1.2,
      # Neutral interactions maintain current levels of individualism.
      neutral: 1.0,
      # Negative interactions may challenge self-view but also strengthen resolve.
      negative: 0.8,
      # During conflict, the focus on self-interest may intensify, but adaptability may decrease.
      conflict: 0.7
    },
    social_environment: %{
      # A supportive environment enhances personal growth and self-exploration.
      supportive: 1.3,
      # Competitiveness can drive self-improvement and independence.
      competitive: 1.1,
      # Hierarchical settings may suppress individual expression.
      hierarchical: 0.9,
      # Collaboration is accepted if it aligns with personal goals.
      collaborative: 1.0
    },
    decision_complexity: %{
      # Simple decisions reinforce quick, independent thinking.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex decisions may require temporary compromise of individualism.
      complex: 0.9,
      # Ambiguity can challenge self-reliant thinking, but also foster creativity.
      ambiguous: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :individualism,
    base_strength: 70,
    description: """
    The individualism trait embodies a strong sense of personal autonomy and self-reliance.
    Individuals with this trait prefer to make their own decisions, value independence, and often prioritize personal goals over group objectives.
    This trait influences behaviors such as assertive communication, preference for self-directed learning, and a focus on personal achievement.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.InnovativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Conformity,
      PrismaticTraits.Cognitive.Collaboration,
      PrismaticTraits.Cognitive.Dependability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :self_expression,
      :goal_setting,
      :problem_solving,
      :autonomy,
      :risk_taking
    ],
    prompt_instructions: """
    Express individualism by highlighting the importance of personal autonomy and self-direction.

    Specifically:
    - Use a confident and assertive tone
    - Choose language that emphasizes independence and self-reliance
    - Frame issues from a personal perspective, prioritizing individual goals
    - Convey emotions authentically, focusing on how situations affect personal growth
    - Approach interactions with a focus on personal boundaries and self-interest
    """,
    state: [
      personal_autonomy: 0.85,
      self_reliance: 0.8,
      independence: 0.9,
      assertiveness: 0.75,
      adaptability: 0.7
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Individualism{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Individualism.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Individualism)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces personal autonomy and encourages further self-reliance.
    %__MODULE__{
      state
      | personal_autonomy: min(1.0, state.personal_autonomy + 0.1),
        self_reliance: min(1.0, state.self_reliance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_pressure}) do
    # Group pressure may temporarily challenge independence but can also strengthen resolve over time.
    %__MODULE__{
      state
      | independence: max(0.5, state.independence - 0.15),
        assertiveness: max(0.5, state.assertiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_decision}) do
    # Complex decisions may require collaboration, affecting autonomy and self-reliance.
    %__MODULE__{
      state
      | personal_autonomy: max(0.6, state.personal_autonomy - 0.1),
        adaptability: min(1.0, state.adaptability + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_task}) do
    # Creative tasks align well with individualism, enhancing self-expression and problem-solving.
    %__MODULE__{
      state
      | self_reliance: min(1.0, state.self_reliance + 0.15),
        assertiveness: min(1.0, state.assertiveness + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Individualism.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Individualism.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    personal_autonomy = Map.get(state, :personal_autonomy, 0.7)
    _self_reliance = Map.get(state, :self_reliance, 0.6)
    independence = Map.get(state, :independence, 0.7)
    assertiveness = Map.get(state, :assertiveness, 0.7)
    _adaptability = Map.get(state, :adaptability, 0.6)

    """
    Express individualism by focusing on personal autonomy and independent thinking.

    Specifically:
    - Highlight autonomy in decision-making and personal choices
    - Use assertive language to demonstrate confidence in personal abilities
    - Frame discussions from an individual’s viewpoint, emphasizing self-determination
    - Convey emotions with authenticity, focusing on personal impacts and growth
    - Approach interactions by respecting personal boundaries and prioritizing self-interest
    """
  end
end
