defmodule PrismaticTraits.Communicative.ClarityInExpression do
  @moduledoc """
  Clarity_in_expression trait implementation representing the ability to articulate thoughts clearly and effectively.

  This trait reflects a tendency toward precision in language and influences how individuals convey ideas and provide explanations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts confidence in expression, enhancing clarity.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative contexts, the trait may struggle to maintain clarity under stress.
      negative: 0.8,
      # During conflict, maintaining clarity can be challenging, reducing effectiveness.
      conflict: 0.7
    },
    audience_size: %{
      # Clarity improves with a smaller audience, allowing for direct feedback.
      small_group: 1.1,
      # A large crowd can dilute clarity due to generalized messaging.
      large_crowd: 0.9,
      # One-on-one interactions facilitate personalized and clear communication.
      one_on_one: 1.3
    },
    subject_familiarity: %{
      # Familiarity with the subject enhances the ability to provide clear explanations.
      highly_familiar: 1.4,
      # Baseline
      moderately_familiar: 1.0,
      # Lack of familiarity can hinder clarity and lead to vague expressions.
      unfamiliar: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :clarity_in_expression,
    base_strength: 70,
    description: """
    Clarity in expression involves the precise and effective articulation of thoughts and ideas.
    This trait influences how individuals structure their speech, choose words, and maintain coherence in communication.
    It promotes a clear and concise delivery in both written and verbal forms.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Communicative.Persuasiveness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Abstraction,
      PrismaticTraits.Emotional.Reactivity,
      PrismaticTraits.Communicative.Vagueness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :verbal_precision,
      :structured_communication,
      :coherence_in_thought,
      :effective_storytelling,
      :persuasive_argumentation
    ],
    prompt_instructions: """
    Express clarity in communication by prioritizing precision and coherence.

    Specifically:
    - Use a straightforward and concise tone
    - Choose clear and specific language
    - Frame messages to suit the listener's perspective
    - Convey emotions with subtlety and appropriateness
    - Approach interactions with directness and transparency
    """,
    state: [
      verbal_precision: 0.8,
      structured_communication: 0.75,
      coherence_in_thought: 0.85,
      effective_storytelling: 0.7,
      persuasive_argumentation: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback boosts confidence, enhancing both verbal precision and structured communication.
    %__MODULE__{
      state
      | verbal_precision: min(1.0, state.verbal_precision + 0.1),
        structured_communication: min(1.0, state.structured_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can decrease confidence, slightly reducing verbal precision and coherence in thought.
    %__MODULE__{
      state
      | verbal_precision: max(0.2, state.verbal_precision - 0.1),
        coherence_in_thought: max(0.2, state.coherence_in_thought - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_topic}) do
    # Engaging with a complex topic tests the limits of clarity and can enhance coherence if navigated well.
    %__MODULE__{
      state
      | coherence_in_thought: min(1.0, state.coherence_in_thought + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :one_on_one_conversation}) do
    # A one-on-one conversation allows for tailored expression, boosting effective storytelling.
    %__MODULE__{
      state
      | effective_storytelling: min(1.0, state.effective_storytelling + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    verbal_precision = Map.get(state, :verbal_precision, 0.7)
    structured_communication = Map.get(state, :structured_communication, 0.7)
    _coherence_in_thought = Map.get(state, :coherence_in_thought, 0.7)

    """
    Express clarity in expression by focusing on precision and structure.

    Specifically:
    - Maintain a clear and direct tone, aiming for a verbal precision level of #{verbal_precision}
    - Structure your communication effectively, targeting a structured communication level of #{structured_communication}
    - Adapt your language to the listener's perspective, ensuring clarity and understanding
    - Balance emotional expression with contextual appropriateness
    - Engage in interactions with openness and honesty
    """
  end
end
