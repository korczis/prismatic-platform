defmodule PrismaticTraits.Behavioral.Responsibility do
  @moduledoc """
  Responsibility trait implementation representing a deep-seated commitment to fulfilling obligations and maintaining reliability.

  This trait reflects a tendency toward conscientiousness, accountability, and influences behaviors such as meticulous planning, consistent follow-through, and a strong sense of duty.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster this trait's sense of fulfillment and commitment.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to a temporary lapse in perceived responsibility.
      negative: 0.8,
      # Conflict can challenge this trait, often resulting in stress and reduced efficacy temporarily.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks are handled with ease, reinforcing the trait's presence.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks may strain this trait, requiring more effort to maintain responsibility.
      complex: 0.9,
      # Overwhelming tasks can significantly hinder the trait's effectiveness.
      overwhelming: 0.6
    },
    time_pressure: %{
      # Ample time allows this trait to shine, promoting thorough and detailed work.
      ample: 1.3,
      # Baseline
      moderate: 1.0,
      # Tight timeframes can challenge this trait, causing stress but often resulting in increased focus.
      tight: 0.8,
      # Critical time pressure can severely impact the trait's ability to function optimally.
      critical: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :responsibility,
    base_strength: 70,
    description: """
    The Responsibility trait embodies a profound commitment to meeting commitments and being dependable.
    It influences behaviors such as diligent task management, proactive problem-solving, and a thorough approach to obligations.
    Individuals with a strong Responsibility trait often exhibit meticulous attention to detail and a preference for planning and organization.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Conscientiousness,
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Spontaneity,
      PrismaticTraits.Cognitive.Disorganization,
      PrismaticTraits.Emotional.Volatility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_completion,
      :time_management,
      :goal_setting,
      :reliability,
      :organizational_skills
    ],
    prompt_instructions: """
    Express the Responsibility trait by demonstrating a commitment to thoroughness and reliability.

    Specifically:
    - Maintain a professional and methodical tone
    - Use precise and formal language to convey clarity
    - Frame perspectives around dependability and accountability
    - Express emotional stability and calmness
    - Approach interactions with a focus on trust and assurance
    """,
    state: [
      task_completion: 0.85,
      time_management: 0.8,
      goal_setting: 0.75,
      reliability: 0.9,
      organizational_skills: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :success_event}) do
    # Successful completion of tasks boosts the confidence in one's responsibility, enhancing task management and reliability.
    %__MODULE__{
      state
      | task_completion: min(1.0, state.task_completion + 0.1),
        reliability: min(1.0, state.reliability + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :deadline_missed}) do
    # Missing a deadline can negatively affect perceived reliability and time management, necessitating a recalibration.
    %__MODULE__{
      state
      | time_management: max(0.2, state.time_management - 0.2),
        reliability: max(0.2, state.reliability - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_event}) do
    # Conflicts can stress the responsibility trait, leading to temporary reductions in organizational skills.
    %__MODULE__{
      state
      | organizational_skills: max(0.3, state.organizational_skills - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback reinforces reliability and encourages continued goal setting and task completion.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        task_completion: min(1.0, state.task_completion + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    task_completion = Map.get(state, :task_completion, 0.85)
    time_management = Map.get(state, :time_management, 0.8)
    reliability = Map.get(state, :reliability, 0.9)

    """
    Emphasize responsibility by showcasing a dedication to completing tasks efficiently and maintaining reliability.

    Specifically:
    - Highlight methods to enhance task completion, especially when facing challenges.
    - Ensure language reflects strong time management capabilities.
    - Reinforce reliability through examples of consistent performance and trustworthiness.
    - Maintain a structured approach in communication, emphasizing clarity and precision.
    """
  end
end
