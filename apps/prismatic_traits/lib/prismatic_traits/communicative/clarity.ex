defmodule PrismaticTraits.Communicative.Clarity do
  @moduledoc """
  Clarity trait implementation representing the ability to convey thoughts and ideas clearly and effectively.

  This trait reflects a tendency toward precise communication and influences the likelihood of being understood and reducing misunderstandings.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance clarity by fostering openness and receptivity.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can obscure clarity by introducing defensiveness.
      negative: 0.8,
      # During conflict, clarity may suffer due to emotional interference.
      conflict: 0.7
    },
    emotional_state: %{
      # Calmness enhances the ability to think and communicate clearly.
      calm: 1.3,
      # Stress can cloud judgment and reduce clarity.
      stressed: 0.9,
      # Anxiety often leads to hurried or unclear communication.
      anxious: 0.85,
      # Confidence boosts clarity by ensuring assertive and clear expression.
      confident: 1.4
    },
    complexity_of_topic: %{
      # Simplicity aids in maintaining clarity.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complexity requires additional effort to maintain clarity.
      complex: 0.9,
      # Abstract topics challenge clarity due to less tangible references.
      abstract: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :clarity,
    base_strength: 72,
    description: """
    The Clarity trait embodies the ability to articulate thoughts and ideas in a precise, coherent manner.
    It influences how effectively one can convey messages, ensuring they are understood as intended.
    This trait impacts communication styles, favoring directness and simplicity over ambiguity.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Communicative.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AmbiguityTolerance,
      PrismaticTraits.Emotional.Volatility,
      PrismaticTraits.Communicative.Vagueness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :message_precision,
      :thought_coherence,
      :conceptual_clarity,
      :audience_understanding,
      :feedback_reception
    ],
    prompt_instructions: """
    Express clarity by maintaining a focus on direct and simple communication.

    Specifically:
    - Use a straightforward and confident tone
    - Choose words that are precise and unambiguous
    - Frame messages from the listener's perspective
    - Keep emotional expression calm and measured
    - Approach interactions with a goal to elucidate and inform
    """,
    state: [
      message_precision: 0.8,
      thought_coherence: 0.75,
      conceptual_clarity: 0.7,
      audience_understanding: 0.85,
      feedback_reception: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces clarity by boosting confidence and precision.
    %__MODULE__{
      state
      | message_precision: min(1.0, state.message_precision + 0.1),
        feedback_reception: min(1.0, state.feedback_reception + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :misunderstanding}) do
    # Misunderstandings can challenge clarity, reducing coherence temporarily.
    %__MODULE__{
      state
      | thought_coherence: max(0.4, state.thought_coherence - 0.15),
        audience_understanding: max(0.5, state.audience_understanding - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_situation}) do
    # High-pressure situations can temporarily reduce clarity due to stress.
    %__MODULE__{
      state
      | conceptual_clarity: max(0.5, state.conceptual_clarity - 0.1),
        message_precision: max(0.6, state.message_precision - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    message_precision = Map.get(state, :message_precision, 0.8)
    thought_coherence = Map.get(state, :thought_coherence, 0.75)

    """
    Express clarity by focusing on delivering messages with precision and coherence.

    Specifically:
    - Articulate your thoughts clearly and logically
    - Choose words that convey your message with precision
    - Ensure your ideas are interconnected and coherent
    - Keep your tone calm and composed to enhance understanding
    - Aim to facilitate clear and effective communication at all times
    """
  end
end
