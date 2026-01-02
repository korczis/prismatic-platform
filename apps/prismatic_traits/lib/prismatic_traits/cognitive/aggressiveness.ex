defmodule PrismaticTraits.Cognitive.Aggressiveness do
  @moduledoc """
  Aggressiveness trait implementation representing a cognitive inclination towards assertiveness and confrontational behavior.

  This trait reflects a tendency toward competitive and decisive actions and influences decision-making processes, interpersonal interactions, and conflict management.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `assertiveness` - Assertiveness (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `conflict_engagement` - Conflict engagement (0.0 to 1.0)
  - `competitive_drive` - Competitive drive (0.0 to 1.0)
  - `stress_response` - Stress response (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          assertiveness: float(),
          decision_making: float(),
          conflict_engagement: float(),
          competitive_drive: float(),
          stress_response: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel confidence and decisiveness, amplifying aggressiveness.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Aggressiveness can be tempered when faced with negativity, leading to a more measured response.
      negative: 0.8,
      # During conflict, aggressiveness can manifest as either a strategic withdrawal or a calculated offensive.
      conflict: 0.7
    },
    stress_level: %{
      # Aggressiveness remains stable under low stress.
      low: 1.0,
      # Moderate stress slightly heightens aggressiveness.
      medium: 1.1,
      # High stress significantly amplifies aggressive tendencies.
      high: 1.3,
      # Extreme stress can trigger intense aggressive responses.
      extreme: 1.5
    },
    task_complexity: %{
      # Simple tasks do not significantly affect aggressiveness.
      simple: 1.0,
      # Moderate complexity can sharpen focus, slightly increasing aggressiveness.
      moderate: 1.1,
      # Complex tasks demand assertive problem-solving, boosting aggressiveness.
      complex: 1.3,
      # Chaotic tasks can lead to heightened aggressive responses.
      chaotic: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :aggressiveness,
    base_strength: 70,
    description: """
    Aggressiveness is characterized by a strong drive for achievement, assertiveness in communication, and a proactive approach to challenges.
    It influences decision-making processes, often pushing for quick resolutions and direct communication styles.
    This trait can lead to a competitive edge in leadership and negotiation scenarios, but might also result in confrontational interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Cognitive.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Patience,
      PrismaticTraits.Cognitive.Collaboration
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :conflict_resolution,
      :interpersonal_dynamics,
      :risk_assessment,
      :leadership_style,
      :communication_tone
    ],
    prompt_instructions: """
    Express aggressiveness with clarity and assertiveness.

    Specifically:
    - Use direct and confident language
    - Focus on decisive and clear instructions
    - Frame situations as challenges to overcome
    - Convey a sense of urgency and determination
    - Engage in interactions with a competitive mindset
    """,
    state: [
      assertiveness: 0.75,
      decision_making: 0.8,
      conflict_engagement: 0.7,
      competitive_drive: 0.85,
      stress_response: 0.65
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Aggressiveness{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Aggressiveness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Aggressiveness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces confidence, boosting assertiveness and decision-making.
    %__MODULE__{
      state
      | assertiveness: min(1.0, state.assertiveness + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations demand heightened assertiveness and engagement, increasing both aspects.
    %__MODULE__{
      state
      | assertiveness: min(1.0, state.assertiveness + 0.15),
        conflict_engagement: min(1.0, state.conflict_engagement + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_task}) do
    # Stressful tasks can amplify competitive drive and stress response, enhancing focus and urgency.
    %__MODULE__{
      state
      | competitive_drive: min(1.0, state.competitive_drive + 0.1),
        stress_response: min(1.0, state.stress_response + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can temper assertiveness, promoting a more cautious approach temporarily.
    %__MODULE__{
      state
      | assertiveness: max(0.5, state.assertiveness - 0.1),
        decision_making: max(0.5, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Aggressiveness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Aggressiveness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    assertiveness = Map.get(state, :assertiveness, 0.75)
    decision_making = Map.get(state, :decision_making, 0.8)

    """
    Express aggressiveness by emphasizing assertive and decisive actions.

    Specifically:
    - Maintain a direct and confident tone
    - Highlight the importance of quick decision-making
    - Frame challenges as opportunities for assertive action
    - Encourage a competitive stance in interactions
    - Balance urgency with strategic thinking
    """
  end
end
