defmodule PrismaticTraits.Communicative.FactBasedCommunication do
  @moduledoc """
  Fact_based_communication trait implementation representing a preference for communication grounded in factual and empirical evidence.

  This trait reflects a tendency toward logical reasoning, precise language, and objective analysis and influences behaviors such as clear articulation of facts, critical evaluation of information, and structured argumentation.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances the trait's ability to communicate facts effectively and confidently.
      positive: 1.2,
      # Baseline for interactions where facts are presented without emotional influence.
      neutral: 1.0,
      # In negative interactions, the trait may struggle to maintain objectivity and precision.
      negative: 0.8,
      # During conflict, the trait might become defensive, focusing more on fact-checking than effective communication.
      conflict: 0.7
    },
    audience_expertise: %{
      # Communicating with experts enhances the trait's precision and reliance on facts.
      expert: 1.3,
      # Slight increase as the audience appreciates factual depth.
      knowledgeable: 1.1,
      # A layperson audience may require simpler, less detailed communication.
      layperson: 0.9,
      # The trait might struggle to maintain engagement with uninformed audiences due to complexity.
      uninformed: 0.8
    },
    topic_familiarity: %{
      # High familiarity with a topic boosts confidence and factual richness.
      high: 1.4,
      # Normal communication, well-balanced between detail and clarity.
      medium: 1.0,
      # Low familiarity may lead to overreliance on known facts, decreasing adaptability.
      low: 0.7,
      # Unknown topics challenge the trait's ability to communicate effectively.
      unknown: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :fact_based_communication,
    # Reflects a strong baseline intensity for factual communication
    base_strength: 70,
    description: """
    Fact-based communication embodies a style that prioritizes logical reasoning and factual accuracy in dialogue. 
    It influences behaviors such as precise articulation of information, critical evaluation of sources, and structured argumentation.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.EmotionalIntelligence,
      PrismaticTraits.Behavioral.SystematicApproach
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IntuitiveReasoning,
      PrismaticTraits.Emotional.ExpressiveCommunication,
      PrismaticTraits.Behavioral.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :logical_reasoning,
      :information_precision,
      :source_credibility_assessment,
      :structured_argumentation,
      :clarity_in_communication
    ],
    prompt_instructions: """
    Express fact-based communication with precision and clarity.

    Specifically:
    - Use a formal and objective tone
    - Choose precise, clear, and factual language
    - Frame messages from an analytical and objective perspective
    - Limit emotional expression to maintain objectivity
    - Approach interactions with a focus on evidence and logical reasoning
    """,
    state: [
      logical_reasoning: 0.85,
      information_precision: 0.9,
      source_credibility_assessment: 0.8,
      structured_argumentation: 0.75,
      clarity_in_communication: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces the trait's confidence in factual communication.
    %__MODULE__{
      state
      | logical_reasoning: min(1.0, state.logical_reasoning + 0.1),
        clarity_in_communication: min(1.0, state.clarity_in_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can decrease confidence, affecting clarity and precision.
    %__MODULE__{
      state
      | information_precision: max(0.3, state.information_precision - 0.1),
        structured_argumentation: max(0.3, state.structured_argumentation - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_topic_discussion}) do
    # Discussing complex topics increases the need for structured argumentation and logical reasoning.
    %__MODULE__{
      state
      | logical_reasoning: min(1.0, state.logical_reasoning + 0.05),
        structured_argumentation: min(1.0, state.structured_argumentation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :simple_topic_discussion}) do
    # Simple topics might reduce the emphasis on detailed argumentation.
    %__MODULE__{
      state
      | structured_argumentation: max(0.5, state.structured_argumentation - 0.1),
        clarity_in_communication: min(1.0, state.clarity_in_communication + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    logical_reasoning = Map.get(state, :logical_reasoning, 0.85)
    clarity_in_communication = Map.get(state, :clarity_in_communication, 0.85)

    """
    Express fact-based communication with a strong foundation in logical reasoning and clarity.

    For example:
    - Maintain an analytical perspective throughout the discussion
    - Use clear and precise language to convey information
    - Prioritize structured and logical argumentation in communication
    - Focus on evidence and factual accuracy to support claims
    - Limit emotional expression to preserve objectivity
    """
  end
end
