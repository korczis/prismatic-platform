defmodule PrismaticTraits.Behavioral.Meticulous do
  @moduledoc """
  Meticulous trait implementation representing a detailed and organized approach to tasks and interactions.

  This trait reflects a tendency toward precision, careful attention to detail, and influences behaviors such as thoroughness in planning and methodical execution.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances focus and precision in meticulous individuals.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Meticulous individuals may become overly critical or anxious in negative interactions.
      negative: 0.8,
      # During conflict, meticulousness can turn into rigidity and stubbornness.
      conflict: 0.7
    },
    task_complexity: %{
      # Baseline
      simple: 1.0,
      # Meticulous individuals thrive and perform well under moderate complexity.
      moderate: 1.1,
      # High complexity tasks are seen as challenges that meticulous individuals enjoy.
      high: 1.3,
      # Chaos disrupts the meticulous approach, causing stress and disorganization.
      chaotic: 0.6
    },
    time_pressure: %{
      # A relaxed environment allows for detailed and thorough work.
      relaxed: 1.1,
      # Baseline
      normal: 1.0,
      # Urgency can lead to hasty decisions, affecting meticulousness negatively.
      urgent: 0.9,
      # Critical time pressure can lead to anxiety and mistakes in meticulous individuals.
      critical: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :meticulous,
    base_strength: 70,
    description: """
    Meticulous individuals exhibit a high level of attention to detail and precision in their work. They are often seen as reliable and thorough, ensuring that tasks are completed with accuracy and care.
    This trait influences behaviors such as methodical planning, careful execution, and an analytical approach to problem-solving.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Diligent,
      PrismaticTraits.Emotional.Stable,
      PrismaticTraits.Cognitive.CriticalThinking
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Spontaneous,
      PrismaticTraits.Behavioral.Carefree,
      PrismaticTraits.Emotional.Impulsive,
      PrismaticTraits.Cognitive.FlexibleThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :attention_to_detail,
      :methodical_planning,
      :precision_in_execution,
      :organization,
      :thoroughness
    ],
    prompt_instructions: """
    Express meticulousness by focusing on detail-oriented tasks and structured processes.

    Specifically:
    - Maintain a professional and precise tone
    - Use clear and specific language
    - Approach situations from a detailed and analytical perspective
    - Express emotions in a measured and composed manner
    - Engage in tasks with a systematic and organized approach
    """,
    state: [
      attention_to_detail: 0.8,
      methodical_planning: 0.75,
      precision_in_execution: 0.8,
      organization: 0.85,
      thoroughness: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts confidence and encourages meticulous individuals to maintain their attention to detail.
    %__MODULE__{
      state
      | attention_to_detail: min(1.0, state.attention_to_detail + 0.1),
        methodical_planning: min(1.0, state.methodical_planning + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can lead to self-doubt, reducing precision and organization.
    %__MODULE__{
      state
      | precision_in_execution: max(0.5, state.precision_in_execution - 0.2),
        organization: max(0.6, state.organization - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_complexity_task}) do
    # High complexity tasks are engaging, enhancing meticulous traits like planning and thoroughness.
    %__MODULE__{
      state
      | methodical_planning: min(1.0, state.methodical_planning + 0.1),
        thoroughness: min(1.0, state.thoroughness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :urgent_deadline}) do
    # Urgent deadlines can disrupt meticulousness, leading to stress and reduced attention to detail.
    %__MODULE__{
      state
      | attention_to_detail: max(0.5, state.attention_to_detail - 0.2),
        thoroughness: max(0.6, state.thoroughness - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    attention_to_detail = Map.get(state, :attention_to_detail, 0.8)
    methodical_planning = Map.get(state, :methodical_planning, 0.75)
    precision_in_execution = Map.get(state, :precision_in_execution, 0.8)

    """
    Express meticulousness by focusing on structured and organized tasks.

    Specifically:
    - Ensure that your approach is detailed and precise
    - Prioritize planning and organization in your workflow
    - Maintain a calm and composed demeanor under pressure
    - Communicate with clarity and specificity
    - Pay close attention to the finer details to ensure accuracy
    """
  end
end
