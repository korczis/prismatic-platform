defmodule PrismaticTraits.Cognitive.AggressiveThinking do
  @moduledoc """
  Aggressive_thinking trait implementation representing a cognitive pattern characterized by assertiveness and a tendency to prioritize one's own goals.

  This trait reflects a tendency toward assertive behavior, competitive mindset, and influences decision-making processes, often leading to dominant communication styles.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `assertiveness` - Assertiveness (0.0 to 1.0)
  - `decision_confidence` - Decision confidence (0.0 to 1.0)
  - `conflict_engagement` - Conflict engagement (0.0 to 1.0)
  - `goal_focus` - Goal focus (0.0 to 1.0)
  - `emotional_control` - Emotional control (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          assertiveness: float(),
          decision_confidence: float(),
          conflict_engagement: float(),
          goal_focus: float(),
          emotional_control: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost confidence and assertiveness, enhancing the trait's expression.
      positive: 1.2,
      # Baseline for interactions that neither challenge nor support the aggressive thinking tendency.
      neutral: 1.0,
      # Negative interactions may provoke defensive responses or escalate assertiveness.
      negative: 0.8,
      # During conflict, this trait tends to become more pronounced, potentially leading to confrontational behavior.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress may allow for more controlled and strategic thinking.
      low: 1.1,
      # Baseline for typical stress levels that maintain the trait's usual intensity.
      medium: 1.0,
      # High stress can reduce effectiveness by narrowing focus and increasing impulsivity.
      high: 0.6,
      # In critical stress situations, decision quality may decline due to overwhelming assertiveness.
      critical: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :aggressive_thinking,
    # Reflects a strong but manageable intensity of this trait.
    base_strength: 70,
    description: """
    Aggressive thinking is characterized by a strong focus on personal objectives, often at the expense of collaborative efforts.
    It influences decision-making by prioritizing direct, sometimes confrontational approaches, and can lead to dominant communication styles.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Cognitive.ConfidentThinking,
      PrismaticTraits.Cognitive.RiskTaking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CollaborativeThinking,
      PrismaticTraits.Cognitive.EmpatheticThinking,
      PrismaticTraits.Cognitive.CautiousThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :goal_orientation,
      :conflict_resolution,
      :communication_style,
      :resilience
    ],
    prompt_instructions: """
    Express aggressive_thinking by focusing on assertiveness and goal-driven behavior.

    Specifically:
    - Use direct and commanding language to assert ideas
    - Prioritize personal objectives while acknowledging potential conflicts
    - Frame scenarios from a perspective of strength and confidence
    - Maintain a firm, unwavering tone in emotional expression
    - Approach interactions with a focus on achieving desired outcomes
    """,
    state: [
      assertiveness: 0.8,
      decision_confidence: 0.7,
      conflict_engagement: 0.6,
      goal_focus: 0.85,
      emotional_control: 0.65
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AggressiveThinking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.AggressiveThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AggressiveThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces assertiveness and decision confidence, enhancing trait expression.
    %__MODULE__{
      state
      | assertiveness: min(1.0, state.assertiveness + 0.1),
        decision_confidence: min(1.0, state.decision_confidence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations tend to increase the focus on goals and engagement, but may reduce emotional control.
    %__MODULE__{
      state
      | conflict_engagement: min(1.0, state.conflict_engagement + 0.15),
        goal_focus: min(1.0, state.goal_focus + 0.1),
        emotional_control: max(0.2, state.emotional_control - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stress_increase}) do
    # Increased stress can diminish emotional control and decision confidence, impacting trait balance.
    %__MODULE__{
      state
      | emotional_control: max(0.2, state.emotional_control - 0.2),
        decision_confidence: max(0.2, state.decision_confidence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AggressiveThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AggressiveThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    assertiveness = Map.get(state, :assertiveness, 0.7)
    decision_confidence = Map.get(state, :decision_confidence, 0.6)
    conflict_engagement = Map.get(state, :conflict_engagement, 0.5)
    _goal_focus = Map.get(state, :goal_focus, 0.7)
    _emotional_control = Map.get(state, :emotional_control, 0.6)

    """
    Express aggressive_thinking by emphasizing assertiveness and confidence in decisions.

    Specifically:
    - Use authoritative language to convey ideas with assertiveness
    - Highlight confidence in decision-making, even in uncertain situations
    - Engage with challenges head-on, using conflict as an opportunity for resolution
    - Ensure clarity and precision in communication to maintain control
    """
  end
end
