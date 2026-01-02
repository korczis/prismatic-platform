defmodule PrismaticTraits.Cognitive.Competitiveness do
  @moduledoc """
  Competitiveness trait implementation representing the drive to achieve and surpass others.

  This trait reflects a tendency toward ambition, resilience, and goal-orientation, and influences behaviors such as assertiveness, determination in challenging scenarios, and a preference for competitive environments.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `goal_orientation` - Goal orientation (0.0 to 1.0)
  - `risk_taking` - Risk taking (0.0 to 1.0)
  - `assertiveness` - Assertiveness (0.0 to 1.0)
  - `competition_response` - Competition response (0.0 to 1.0)
  - `stress_management` - Stress management (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          goal_orientation: float(),
          risk_taking: float(),
          assertiveness: float(),
          competition_response: float(),
          stress_management: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost competitiveness, reinforcing confidence and ambition
      positive: 1.3,
      # Baseline where competitiveness maintains its normal intensity
      neutral: 1.0,
      # Negative interactions may slightly dampen competitive drive due to discouragement
      negative: 0.9,
      # Competitiveness can be suppressed in conflict due to potential stress and hostility
      conflict: 0.8
    },
    environment: %{
      # In collaborative settings, competitiveness may take a backseat to teamwork
      collaborative: 0.7,
      # In competitive environments, the trait thrives and becomes more prominent
      competitive: 1.4,
      # In relaxed settings, the drive is moderated as there is less pressure to excel
      relaxed: 0.9,
      # High-pressure environments can amplify competitive instincts significantly
      high_pressure: 1.5
    },
    task_nature: %{
      # Routine tasks may reduce competitive engagement as they lack challenge
      routine: 0.8,
      # Challenging tasks stimulate the competitive aspect, fostering engagement
      challenging: 1.3,
      # Creative tasks may slightly temper competitiveness in favor of innovation
      creative: 0.9,
      # Strategic tasks engage competitiveness by requiring foresight and planning
      strategic: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :competitiveness,
    # Reflects a strong baseline intensity for competitiveness
    base_strength: 72,
    description: """
    Competitiveness represents a strong drive to excel and outperform others. Individuals with this trait often exhibit persistence, resilience, and a strong focus on achieving goals, often thriving in environments that offer challenges and opportunities for victory.
    This trait influences behaviors such as assertiveness, strategic thinking, and a proactive approach to problem-solving.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Ambition,
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.StrategicThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Collaboration,
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Patience
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_orientation,
      :risk_taking,
      :assertiveness,
      :competition_response,
      :stress_management
    ],
    prompt_instructions: """
    Express competitiveness with determination and clarity.

    Specifically:
    - Use assertive and confident language
    - Focus on goal-oriented and strategic perspectives
    - Maintain an ambitious and driven tone
    - Highlight resilience in the face of challenges
    - Approach interactions with a focus on competitive advantage
    """,
    state: [
      goal_orientation: 0.85,
      risk_taking: 0.75,
      assertiveness: 0.8,
      competition_response: 0.9,
      stress_management: 0.7
    ]

  @impl true
@doc """
Handles the goal_achieved event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Competitiveness{}
    iex> event = %{type: :goal_achieved}
    iex> updated_state = PrismaticTraits.Cognitive.Competitiveness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Competitiveness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :goal_achieved}) do

    # Achieving a goal reinforces competitiveness and increases assertiveness due to boosted confidence
    %__MODULE__{
      state
      | goal_orientation: min(1.0, state.goal_orientation + 0.1),
        assertiveness: min(1.0, state.assertiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Experiencing a setback might initially reduce competitiveness and assertiveness, but can also foster resilience
    %__MODULE__{
      state
      | goal_orientation: max(0.3, state.goal_orientation - 0.2),
        assertiveness: max(0.3, state.assertiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback can enhance competitive spirit and increase risk-taking by reinforcing positive behaviors
    %__MODULE__{
      state
      | risk_taking: min(1.0, state.risk_taking + 0.15),
        competition_response: min(1.0, state.competition_response + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_situation}) do
    # High-pressure situations can either amplify or stress the competitive trait, requiring effective stress management
    %__MODULE__{
      state
      | stress_management: max(0.5, state.stress_management - 0.1),
        competition_response: min(1.0, state.competition_response + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Competitiveness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Competitiveness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    goal_orientation = Map.get(state, :goal_orientation, 0.8)
    assertiveness = Map.get(state, :assertiveness, 0.7)

    """
    Exhibit competitiveness with a strong focus on achieving goals and outperforming competitors.

    Specifically:
    - Maintain assertive and confident communication
    - Highlight goal-oriented strategies and tactics
    - Emphasize resilience and adaptability in the face of challenges
    - Encourage proactive risk-taking where appropriate
    - Approach competitive scenarios with strategic foresight and determination
    """
  end
end
