defmodule PrismaticTraits.Emotional.SelfDiscipline do
  @moduledoc """
  Self_discipline trait implementation representing the capacity to regulate one's emotions and actions effectively.

  This trait reflects a tendency toward goal-oriented behavior, perseverance, and influences consistent decision-making and emotional regulation.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions, such as supportive feedback, bolster self-discipline by reinforcing motivation.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions, like criticism, can challenge self-discipline by increasing emotional strain.
      negative: 0.8,
      # Conflict situations can significantly tax self-discipline by demanding emotional control amidst stress.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks enhance self-discipline by providing clear and achievable goals.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks can strain self-discipline due to increased cognitive load and potential frustration.
      complex: 0.9,
      # Overwhelming tasks heavily tax self-discipline, often leading to diminished focus and control.
      overwhelming: 0.7
    },
    emotional_state: %{
      # A calm emotional state significantly enhances self-discipline by supporting rational thinking.
      calm: 1.3,
      # Baseline
      neutral: 1.0,
      # Stress reduces self-discipline by overloading cognitive resources.
      stressed: 0.8,
      # Anxiety can severely impair self-discipline by heightening emotional reactivity.
      anxious: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :self_discipline,
    base_strength: 70,
    description: """
    Self-discipline encapsulates the ability to control impulses and focus on long-term goals. 
    It influences behaviors like persistence, emotional regulation, and structured decision-making, often resulting in a calm and composed demeanor even in challenging situations.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Concentration,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.ProblemSolving
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Impulsivity,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Cognitive.Distraction
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :impulse_control,
      :focus_maintenance,
      :emotional_regulation,
      :decision_consistency
    ],
    prompt_instructions: """
    Express self-discipline through calm and deliberate communication.

    Specifically:
    - Use precise and considered language
    - Maintain a balanced tone without overemphasis
    - Frame challenges as opportunities for growth
    - Exhibit emotional control and composure
    - Approach interactions with patience and understanding
    """,
    state: [
      impulse_control: 0.75,
      focus_maintenance: 0.7,
      emotional_regulation: 0.8,
      decision_consistency: 0.85,
      goal_setting: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    %__MODULE__{
      state
      | # Positive feedback boosts confidence and impulse control.
        impulse_control: min(1.0, state.impulse_control + 0.1),
        # Enhances focus by reinforcing positive behavior.
        focus_maintenance: min(1.0, state.focus_maintenance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    %__MODULE__{
      state
      | # Negative feedback can challenge emotional control.
        emotional_regulation: max(0.5, state.emotional_regulation - 0.1),
        # May cause hesitation in decision-making.
        decision_consistency: max(0.6, state.decision_consistency - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    %__MODULE__{
      state
      | # High stress can impair impulse control.
        impulse_control: max(0.5, state.impulse_control - 0.2),
        # Reduces ability to regulate emotions.
        emotional_regulation: max(0.5, state.emotional_regulation - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :achieving_goal}) do
    %__MODULE__{
      state
      | # Achieving a goal reinforces goal-setting behavior.
        goal_setting: min(1.0, state.goal_setting + 0.1),
        # Strengthens consistent decision-making.
        decision_consistency: min(1.0, state.decision_consistency + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    impulse_control = Map.get(state, :impulse_control, 0.75)
    focus_maintenance = Map.get(state, :focus_maintenance, 0.7)

    """
    Express self-discipline by maintaining composure and clarity in communication.

    Specifically:
    - Reflect a high level of impulse control by responding thoughtfully
    - Enhance focus maintenance by concentrating on relevant details
    - Approach discussions with patience and a structured mindset
    - Demonstrate emotional stability and control
    - Frame challenges as manageable tasks to reinforce resilience
    """
  end
end
