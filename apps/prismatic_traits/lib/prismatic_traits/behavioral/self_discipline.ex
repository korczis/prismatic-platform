defmodule PrismaticTraits.Behavioral.SelfDiscipline do
  @moduledoc """
  Self_discipline trait implementation representing a consistent and deliberate regulation of one’s impulses and actions.

  This trait reflects a tendency toward structured decision-making, persistence, and influences behaviors such as time management, goal setting, and maintaining focus under pressure.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost self-discipline by reinforcing constructive habits.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can undermine self-discipline, leading to distraction.
      negative: 0.8,
      # Conflicts may challenge self-discipline, causing a deviation from set goals.
      conflict: 0.7
    },
    environment_type: %{
      # A structured environment enhances self-discipline through clear expectations.
      structured: 1.3,
      # Chaotic environments disrupt self-discipline by creating uncertainty.
      chaotic: 0.6,
      # Supportive settings encourage persistence and adherence to goals.
      supportive: 1.2,
      # Hostile settings can diminish self-discipline through stress and resistance.
      hostile: 0.7
    },
    task_type: %{
      # Repetitive tasks can strengthen self-discipline through habit formation.
      repetitive: 1.1,
      # Novel tasks might challenge self-discipline by requiring adaptation.
      novel: 0.9,
      # Complex tasks require a balanced approach, neither enhancing nor reducing discipline.
      complex: 1.0,
      # Simple tasks can reinforce self-discipline by providing quick wins.
      simple: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :self_discipline,
    base_strength: 70,
    description: """
    Self-discipline represents the ability to regulate one's actions, thoughts, and emotions consistently.
    It influences behaviors like goal-setting, time management, and maintaining focus under pressure.
    Individuals with strong self-discipline are often seen as reliable and goal-oriented, able to resist distractions and persevere in the face of challenges.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Responsibility
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Impulsivity,
      PrismaticTraits.Emotional.Sensitivity,
      PrismaticTraits.Social.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :time_management,
      :focus_under_pressure,
      :impulse_control,
      :habit_formation
    ],
    prompt_instructions: """
    Express self-discipline through a structured and methodical approach to tasks and interactions.

    Specifically:
    - Maintain a calm and measured tone, emphasizing clarity and purpose
    - Use precise and deliberate language to convey determination
    - Frame discussions around long-term goals and strategic planning
    - Exhibit emotional restraint, focusing on rational responses
    - Approach interactions with patience and persistence
    """,
    state: [
      goal_setting: 0.8,
      time_management: 0.75,
      focus_under_pressure: 0.9,
      impulse_control: 0.85,
      habit_formation: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :achievement}) do
    # Achieving a goal reinforces self-discipline by demonstrating the effectiveness of perseverance.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        habit_formation: min(1.0, state.habit_formation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # A setback can challenge self-discipline by testing one's ability to maintain focus.
    %__MODULE__{
      state
      | focus_under_pressure: max(0.2, state.focus_under_pressure - 0.1),
        impulse_control: max(0.2, state.impulse_control - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :distraction}) do
    # Distractions typically lower self-discipline by pulling focus away from priorities.
    %__MODULE__{
      state
      | time_management: max(0.2, state.time_management - 0.2),
        focus_under_pressure: max(0.2, state.focus_under_pressure - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    goal_setting = Map.get(state, :goal_setting, 0.8)
    _time_management = Map.get(state, :time_management, 0.75)
    focus_under_pressure = Map.get(state, :focus_under_pressure, 0.9)
    impulse_control = Map.get(state, :impulse_control, 0.85)
    _habit_formation = Map.get(state, :habit_formation, 0.8)

    """
    Express self-discipline by focusing on methodical task execution and strategic foresight.

    Specifically:
    - Prioritize tasks by importance and urgency, maintaining a goal-setting mindset
    - Use language that reflects determination and clarity, avoiding impulsive statements
    - Reinforce focus under pressure by structuring your environment to minimize disruptions
    - Cultivate impulse control through deliberate and thoughtful decision-making
    - Approach challenges with a strategic perspective, emphasizing resilience and long-term success
    """
  end
end
