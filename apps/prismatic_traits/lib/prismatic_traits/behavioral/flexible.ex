defmodule PrismaticTraits.Behavioral.Flexible do
  @moduledoc """
  Flexible trait implementation representing adaptability and openness to change.

  This trait reflects a tendency toward resilience, versatility, and influences how individuals respond to dynamic environments.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages exploration and adaptability
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # This trait may struggle with rigidity in face of negativity
      negative: 0.7,
      # During conflict, flexibility might decrease as defensive mechanisms kick in
      conflict: 0.6
    },
    environmental_change: %{
      # Baseline for a stable environment
      stable: 1.0,
      # Thrives in dynamic settings, adaptable to change
      dynamic: 1.4,
      # Unpredictability can challenge flexible traits
      unpredictable: 0.8,
      # Chaotic settings can overwhelm flexibility, reducing effectiveness
      chaotic: 0.5
    },
    task_complexity: %{
      # Baseline for simple tasks
      simple: 1.0,
      # Moderate complexity enhances adaptability
      moderate: 1.2,
      # Complex tasks engage flexible thinking
      complex: 1.3,
      # Ambiguity can challenge but also stimulate flexibility
      ambiguous: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :flexible,
    # Reflects a strong baseline intensity for adaptability
    base_strength: 70,
    description: """
    The Flexible trait represents an individual's capacity to adapt, innovate, and embrace change. 
    It influences behaviors such as open-mindedness, creative problem-solving, and the ability to adjust strategies in response to new information.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.AdaptiveLearning,
      PrismaticTraits.Behavioral.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Rigidity,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Stubbornness,
      PrismaticTraits.Behavioral.Inflexibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :creative_problem_solving,
      :adaptive_reasoning,
      :open_communication,
      :dynamic_decision_making,
      :versatile_collaboration
    ],
    prompt_instructions: """
    Emphasize adaptability and openness in all interactions.

    Specifically:
    - Use a positive and encouraging tone
    - Choose language that is inclusive and exploratory
    - Frame situations as opportunities for growth and learning
    - Express emotions with empathy and understanding
    - Approach interactions with a willingness to adjust and learn
    """,
    state: [
      adaptive_reasoning: 0.8,
      creative_problem_solving: 0.75,
      open_communication: 0.85,
      dynamic_decision_making: 0.7,
      versatile_collaboration: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances flexible traits, encouraging further adaptability and openness.
    %__MODULE__{
      state
      | adaptive_reasoning: min(1.0, state.adaptive_reasoning + 0.1),
        creative_problem_solving: min(1.0, state.creative_problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can reduce flexibility, making it harder to adapt.
    %__MODULE__{
      state
      | adaptive_reasoning: max(0.2, state.adaptive_reasoning - 0.2),
        dynamic_decision_making: max(0.2, state.dynamic_decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :environmental_change}) do
    # Environmental change can stimulate flexible traits, enhancing adaptability.
    %__MODULE__{
      state
      | versatile_collaboration: min(1.0, state.versatile_collaboration + 0.15),
        dynamic_decision_making: min(1.0, state.dynamic_decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Handling complex tasks can improve problem-solving and reasoning capabilities.
    %__MODULE__{
      state
      | creative_problem_solving: min(1.0, state.creative_problem_solving + 0.2),
        adaptive_reasoning: min(1.0, state.adaptive_reasoning + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    adaptive_reasoning = Map.get(state, :adaptive_reasoning, 0.8)
    _creative_problem_solving = Map.get(state, :creative_problem_solving, 0.75)
    open_communication = Map.get(state, :open_communication, 0.85)

    """
    Focus on expressing adaptability and openness with clarity and empathy.

    Specifically:
    - Engage in discussions with an adaptive perspective
    - Highlight flexible solutions and innovative approaches
    - Utilize open-ended questions to foster collaboration
    - Maintain a tone that encourages exploration and understanding
    - Be receptive to new ideas and perspectives, adjusting as needed
    """
  end
end
