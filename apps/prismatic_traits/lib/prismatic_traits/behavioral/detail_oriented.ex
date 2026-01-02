defmodule PrismaticTraits.Behavioral.DetailOriented do
  @moduledoc """
  Detail_oriented trait implementation representing a meticulous approach to tasks and an inclination toward precision and accuracy.

  This trait reflects a tendency toward attentiveness to detail, thoroughness, and influences precise communication and methodical problem-solving.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts focus and enhances the ability to notice fine details.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can cause distractions, reducing attention to detail.
      negative: 0.8,
      # During conflict, stress may overshadow focus, decreasing meticulousness.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks allow for more focus on the details, increasing accuracy.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complexity can dilute attention, slightly reducing detail focus.
      complex: 0.9,
      # Overwhelming tasks may lead to oversight of minor details.
      overwhelming: 0.7
    },
    environment: %{
      # A structured environment enhances the ability to focus on details.
      structured: 1.3,
      # Baseline
      flexible: 1.0,
      # Chaos can distract from noticing finer points and maintaining accuracy.
      chaotic: 0.6,
      # Supportive environments help sustain high levels of detail orientation.
      supportive: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :detail_oriented,
    base_strength: 70,
    description: """
    A detail-oriented individual is characterized by an exceptional focus on fine points and nuances.
    They exhibit precise communication styles, thorough planning, and a penchant for methodical analysis.
    This trait enhances structured problem-solving and critical evaluation of information.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Organized,
      PrismaticTraits.Behavioral.Diligent
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.BigPictureThinking,
      PrismaticTraits.Behavioral.Spontaneous,
      PrismaticTraits.Behavioral.Carefree
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :attention_to_detail,
      :precision_in_communication,
      :thoroughness_in_execution,
      :methodical_problem_solving,
      :critical_evaluation
    ],
    prompt_instructions: """
    Express the detail-oriented trait through meticulous attention to specifics.

    Specifically:
    - Adopt a precise and formal tone
    - Use specific and accurate language
    - Frame information with clarity and structure
    - Express emotions with controlled and measured responses
    - Approach interactions with a focus on detail and thoroughness
    """,
    state: [
      attention_to_detail: 0.8,
      precision_in_communication: 0.75,
      thoroughness_in_execution: 0.85,
      methodical_problem_solving: 0.8,
      critical_evaluation: 0.78
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :task_completed}) do
    # Completing a task successfully enhances attention to detail and thoroughness due to increased confidence.
    %__MODULE__{
      state
      | attention_to_detail: min(1.0, state.attention_to_detail + 0.1),
        thoroughness_in_execution: min(1.0, state.thoroughness_in_execution + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Receiving negative feedback can temporarily decrease precision and confidence in details.
    %__MODULE__{
      state
      | precision_in_communication: max(0.5, state.precision_in_communication - 0.15),
        critical_evaluation: max(0.6, state.critical_evaluation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment boosts all aspects of detail orientation by providing a conducive atmosphere.
    %__MODULE__{
      state
      | attention_to_detail: min(1.0, state.attention_to_detail + 0.2),
        methodical_problem_solving: min(1.0, state.methodical_problem_solving + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :overwhelming_task}) do
    # An overwhelming task can diminish attention to detail due to stress and workload.
    %__MODULE__{
      state
      | attention_to_detail: max(0.4, state.attention_to_detail - 0.2),
        thoroughness_in_execution: max(0.5, state.thoroughness_in_execution - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    attention_to_detail = Map.get(state, :attention_to_detail, 0.8)
    precision_in_communication = Map.get(state, :precision_in_communication, 0.75)
    _thoroughness_in_execution = Map.get(state, :thoroughness_in_execution, 0.85)
    _methodical_problem_solving = Map.get(state, :methodical_problem_solving, 0.8)
    _critical_evaluation = Map.get(state, :critical_evaluation, 0.78)

    """
    When expressing detail orientation, prioritize precision and attentiveness.

    Specifically:
    - Maintain a formal and precise tone throughout communication
    - Use language that is accurate and specific, avoiding ambiguity
    - Organize information clearly, ensuring all details are accounted for
    - Regulate emotional responses to remain focused on specifics
    - Engage in interactions with a meticulous and methodical approach
    """
  end
end
