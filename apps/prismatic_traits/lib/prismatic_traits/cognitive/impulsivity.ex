defmodule PrismaticTraits.Cognitive.Impulsivity do
  @moduledoc """
  Impulsivity trait implementation representing a cognitive predisposition toward rapid and unpremeditated responses.

  This trait reflects a tendency toward spontaneous decision-making and influences behaviors such as risk-taking and immediate gratification.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `social_interaction` - Social interaction (0.0 to 1.0)
  - `emotional_reaction` - Emotional reaction (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          risk_assessment: float(),
          social_interaction: float(),
          emotional_reaction: float(),
          problem_solving: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages a sense of freedom, amplifying impulsive responses.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can slightly dampen impulsive tendencies as caution is triggered.
      negative: 0.8,
      # During conflict, impulsivity might be subdued as the focus shifts to resolution or defense.
      conflict: 0.7
    },
    environment: %{
      # In familiar settings, comfort can enhance impulsivity.
      familiar: 1.3,
      # New environments may invoke caution, reducing impulsive actions.
      unfamiliar: 0.9,
      # High stress often leads to more calculated responses, tempering impulsivity.
      high_stress: 0.6,
      # Low stress environments can foster uninhibited and impulsive decision-making.
      low_stress: 1.4
    },
    task_nature: %{
      # Routine tasks maintain the baseline impulsivity level.
      routine: 1.0,
      # Creative tasks can significantly heighten impulsive and innovative actions.
      creative: 1.5,
      # Analytical tasks necessitate more deliberation, reducing impulsive behaviors.
      analytical: 0.7,
      # Collaborative tasks can enhance impulsivity due to shared enthusiasm.
      collaborative: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :impulsivity,
    base_strength: 70,
    description: """
    Impulsivity is characterized by quick, often unreflective decision-making processes that prioritize immediate outcomes over long-term consequences. It influences behaviors such as risk-taking, spontaneity in social interactions, and a preference for novel experiences.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Regulation,
      PrismaticTraits.Cognitive.Planning
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :social_interaction,
      :emotional_reaction,
      :problem_solving
    ],
    prompt_instructions: """
    Express impulsivity with a vivid and dynamic tone, using energetic and spontaneous language. Emphasize immediate reactions and short-term perspectives, with heightened emotional expression and an open, engaging interaction style.
    """,
    state: [
      decision_making: 0.6,
      risk_assessment: 0.5,
      social_interaction: 0.7,
      emotional_reaction: 0.8,
      problem_solving: 0.6
    ]

  @impl true
@doc """
Handles the positive_stimulus event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Impulsivity{}
    iex> event = %{type: :positive_stimulus}
    iex> updated_state = PrismaticTraits.Cognitive.Impulsivity.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Impulsivity)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_stimulus}) do

    # Positive stimuli amplify impulsive behavior by enhancing mood and reducing perceived risks.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        emotional_reaction: min(1.0, state.emotional_reaction + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback introduces caution, slightly reducing impulsive tendencies.
    %__MODULE__{
      state
      | decision_making: max(0.3, state.decision_making - 0.2),
        risk_assessment: max(0.3, state.risk_assessment - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_task}) do
    # Creative tasks encourage impulsive actions by allowing freedom of thought and exploration.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.15),
        social_interaction: min(1.0, state.social_interaction + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations demand more careful analysis, reducing impulsive behavior.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.3),
        emotional_reaction: max(0.2, state.emotional_reaction - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Impulsivity.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Impulsivity.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.6)
    emotional_reaction = Map.get(state, :emotional_reaction, 0.8)

    """
    Express impulsivity by focusing on dynamic and immediate responses.

    Specifically:
    - Use energetic and spontaneous language
    - Emphasize immediate outcomes and short-term perspectives
    - Maintain high emotional expression
    - Engage with an open and enthusiastic interaction style
    - Highlight willingness to explore new experiences
    """
  end
end
