defmodule PrismaticTraits.Behavioral.GoalOrientation do
  @moduledoc """
  Goal_orientation trait implementation representing a focused and driven approach towards achieving objectives.

  This trait reflects a tendency toward strategic planning, perseverance, and a proactive mindset and influences decision-making, prioritization, and response to challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance motivation and reinforce goal commitment
      positive: 1.2,
      # Baseline, maintains current level of goal focus
      neutral: 1.0,
      # Negative interactions can slightly demotivate and lead to questioning of objectives
      negative: 0.8,
      # Conflicts may cause distraction and reduce focus on goals
      conflict: 0.7
    },
    task_complexity: %{
      # High complexity tasks are seen as challenges, often increasing engagement
      high: 1.1,
      # Baseline, typical task complexity maintains focus
      moderate: 1.0,
      # Low complexity may lead to underestimation and reduced attention
      low: 0.9,
      # Overwhelming tasks can lead to frustration and decreased drive
      overwhelming: 0.6
    },
    feedback_type: %{
      # Constructive feedback is highly valued, significantly enhancing goal pursuit
      constructive: 1.3,
      # Positive feedback boosts morale and encouragement
      positive: 1.1,
      # Baseline, no significant impact on goal orientation
      neutral: 1.0,
      # Negative feedback may discourage and affect goal clarity
      negative: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :goal_orientation,
    base_strength: 70,
    description: """
    Goal_orientation embodies a strategic and determined approach to achieving objectives. Individuals with this trait are 
    likely to engage in detailed planning, prioritization, and sustained effort towards their goals. They tend to exhibit 
    resilience in the face of challenges and are often driven by a clear sense of purpose and direction.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Behavioral.Resilience,
      PrismaticTraits.Emotional.SelfMotivation
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ShortTermFocus,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Behavioral.Impulsivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :task_management,
      :motivation_levels,
      :perseverance,
      :priority_setting
    ],
    prompt_instructions: """
    Express goal_orientation with clarity and purpose.

    Specifically:
    - Use a confident and assertive tone
    - Choose language that emphasizes action and results
    - Frame perspectives with a focus on long-term benefits and strategic gains
    - Use emotional expression to convey determination and resilience
    - Approach interactions with a goal-focused mindset, encouraging others to align with objectives
    """,
    state: [
      focus_intensity: 0.8,
      strategic_clarity: 0.75,
      motivation_resilience: 0.85,
      adaptability: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :success_achievement}) do
    # Success in achieving a goal boosts motivation and focus, reinforcing the trait
    %__MODULE__{
      state
      | focus_intensity: min(1.0, state.focus_intensity + 0.1),
        motivation_resilience: min(1.0, state.motivation_resilience + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :goal_failure}) do
    # Failure to achieve a goal may lead to decreased motivation and focus
    %__MODULE__{
      state
      | focus_intensity: max(0.3, state.focus_intensity - 0.2),
        motivation_resilience: max(0.4, state.motivation_resilience - 0.25)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :constructive_feedback}) do
    # Constructive feedback provides clarity and enhances strategic thinking
    %__MODULE__{
      state
      | strategic_clarity: min(1.0, state.strategic_clarity + 0.2),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts can reduce focus and adaptability, affecting goal pursuit
    %__MODULE__{
      state
      | focus_intensity: max(0.3, state.focus_intensity - 0.15),
        adaptability: max(0.3, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    focus_intensity = Map.get(state, :focus_intensity, 0.8)
    strategic_clarity = Map.get(state, :strategic_clarity, 0.75)

    """
    Express goal_orientation by setting clear objectives and articulating strategies.

    Specifically:
    - Maintain a confident tone that conveys assurance and direction
    - Use language that highlights outcomes and strategic initiatives
    - Frame discussions around long-term planning and achievement
    - Demonstrate resilience through positive emotional expression
    - Encourage collaborative efforts towards shared goals, ensuring alignment with broader objectives
    """
  end
end
