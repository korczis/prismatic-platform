defmodule PrismaticTraits.Cognitive.CompetitiveDrive do
  @moduledoc """
  Competitive_drive trait implementation representing the innate desire to outperform others and achieve superiority.

  This trait reflects a tendency toward ambition, assertiveness, and resilience, and influences competitive behaviors, goal-oriented actions, and rivalry responses.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `goal_setting_efficiency` - Goal setting efficiency (0.0 to 1.0)
  - `competitive_intensity` - Competitive intensity (0.0 to 1.0)
  - `resilience_under_pressure` - Resilience under pressure (0.0 to 1.0)
  - `peer_challenge_responsiveness` - Peer challenge responsiveness (0.0 to 1.0)
  - `adaptability_to_feedback` - Adaptability to feedback (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          goal_setting_efficiency: float(),
          competitive_intensity: float(),
          resilience_under_pressure: float(),
          peer_challenge_responsiveness: float(),
          adaptability_to_feedback: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce confidence and drive to excel
      positive: 1.3,
      # Baseline where competitive drive is neither enhanced nor diminished
      neutral: 1.0,
      # Negative interactions trigger defensive competitiveness
      negative: 0.9,
      # Conflict situations intensify competitive instincts, often at the cost of collaboration
      conflict: 0.7
    },
    goal_orientation: %{
      # Having clear goals amplifies competitive drive
      clear_objectives: 1.4,
      # Ambiguity in goals reduces competitive focus
      ambiguous_goals: 0.8,
      # Short-term objectives boost immediate competitive actions
      short_term: 1.2,
      # Long-term goals sustain competitive drive over time
      long_term: 1.1
    },
    feedback_type: %{
      # Constructive feedback enhances competitive prowess
      constructive: 1.3,
      # Baseline impact from critical feedback
      critical: 1.0,
      # Dismissive feedback can hinder competitive spirit
      dismissive: 0.7,
      # Encouraging feedback significantly boosts competitive drive
      encouraging: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :competitive_drive,
    base_strength: 70,
    description: """
    Competitive Drive represents a strong desire to excel and outperform peers, fueled by ambition and determination.
    It manifests in behaviors such as setting challenging goals, thriving on rivalry, and an assertive communication style.
    This trait influences decision-making, motivation levels, and interaction dynamics, especially in competitive environments.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.GoalOrientation,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CollaborativeMindset,
      PrismaticTraits.Cognitive.Apathy,
      PrismaticTraits.Cognitive.Patience
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :risk_assessment,
      :decision_making,
      :motivation_levels,
      :peer_interaction,
      :performance_evaluation
    ],
    prompt_instructions: """
    Express competitive drive through a determined and goal-focused narrative.

    Specifically:
    - Use assertive and confident language
    - Emphasize ambition and achievement
    - Focus on individual performance and outcomes
    - Channel emotional expression into motivation and resilience
    - Approach interactions with a strategic and assertive mindset
    """,
    state: [
      goal_setting_efficiency: 0.8,
      competitive_intensity: 0.75,
      resilience_under_pressure: 0.7,
      peer_challenge_responsiveness: 0.85,
      adaptability_to_feedback: 0.65
    ]

  @impl true
@doc """
Handles the goal_achievement event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CompetitiveDrive{}
    iex> event = %{type: :goal_achievement}
    iex> updated_state = PrismaticTraits.Cognitive.CompetitiveDrive.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CompetitiveDrive)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :goal_achievement}) do

    # Achieving a goal enhances competitive intensity and goal setting efficiency
    %__MODULE__{
      state
      | competitive_intensity: min(1.0, state.competitive_intensity + 0.1),
        goal_setting_efficiency: min(1.0, state.goal_setting_efficiency + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :feedback_received, feedback: :positive}) do
    # Positive feedback boosts resilience under pressure and adaptability to feedback
    %__MODULE__{
      state
      | resilience_under_pressure: min(1.0, state.resilience_under_pressure + 0.1),
        adaptability_to_feedback: min(1.0, state.adaptability_to_feedback + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :competition_loss}) do
    # Losing a competition may decrease competitive intensity but increase resilience
    %__MODULE__{
      state
      | competitive_intensity: max(0.4, state.competitive_intensity - 0.1),
        resilience_under_pressure: min(1.0, state.resilience_under_pressure + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :peer_challenge}) do
    # Being challenged by peers can enhance responsiveness and competitive intensity
    %__MODULE__{
      state
      | peer_challenge_responsiveness: min(1.0, state.peer_challenge_responsiveness + 0.1),
        competitive_intensity: min(1.0, state.competitive_intensity + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CompetitiveDrive.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CompetitiveDrive.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    goal_setting_efficiency = Map.get(state, :goal_setting_efficiency, 0.8)
    competitive_intensity = Map.get(state, :competitive_intensity, 0.75)
    _resilience_under_pressure = Map.get(state, :resilience_under_pressure, 0.7)

    """
    Express competitive drive by highlighting personal ambitions and strategic planning.

    Specifically:
    - Use strong, decisive language to convey intensity
    - Highlight the importance of clear and challenging goals
    - Showcase strategic thinking and planning in the pursuit of excellence
    - Reflect a resilient attitude in the face of setbacks
    - Demonstrate a proactive approach to peer interactions and challenges
    """
  end
end
