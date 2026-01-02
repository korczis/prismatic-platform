defmodule PrismaticTraits.Communicative.ArticulateExpression do
  @moduledoc """
  Articulate_expression trait implementation representing a highly developed ability to convey complex ideas clearly.

  This trait reflects a tendency toward eloquence, structured thinking, and influences both verbal and written communication styles.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance expressive clarity and confidence.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause slight self-doubt, impacting fluency.
      negative: 0.8,
      # During conflict, the ability to maintain clarity and eloquence may diminish.
      conflict: 0.7
    },
    audience_type: %{
      # Familiar audiences boost expressiveness due to comfort and trust.
      familiar: 1.3,
      # Unfamiliar audiences might induce cautious expression.
      unfamiliar: 0.9,
      # Speaking to experts enhances depth and precision of articulation.
      expert: 1.1,
      # With novices, expression might be simplified, affecting complexity.
      novice: 0.95
    },
    emotional_state: %{
      # Calm states enhance clarity and coherence in expression.
      calm: 1.4,
      # Stress may hamper the ability to articulate thoughts fully.
      stressed: 0.8,
      # Excitement can boost expressiveness, but may reduce precision.
      excited: 1.2,
      # Indifference might lead to a lack of engagement in communication.
      indifferent: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :articulate_expression,
    base_strength: 70,
    description: """
    This trait embodies the capacity to articulate thoughts with clarity and precision,
    facilitating effective communication across various contexts. It influences your ability
    to convey ideas fluently and persuasively, tailoring your message to suit different audiences.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.EmpatheticUnderstanding,
      PrismaticTraits.Emotional.ResilientComposure
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.AnxiousReactivity,
      PrismaticTraits.Behavioral.ImpulsiveAction
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :verbal_fluency,
      :written_clarity,
      :persuasive_communication,
      :audience_adaptation,
      :emotional_resonance
    ],
    prompt_instructions: """
    Express articulate_expression by focusing on clarity, precision, and adaptability in communication.

    Specifically:
    - Use a confident and engaging tone
    - Choose precise and clear language
    - Frame thoughts from a solution-oriented perspective
    - Express emotions authentically and appropriately
    - Engage with audiences proactively and responsively
    """,
    state: [
      verbal_fluency: 0.8,
      written_clarity: 0.85,
      persuasive_communication: 0.75,
      audience_adaptation: 0.7,
      emotional_resonance: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances confidence, boosting verbal fluency and emotional resonance.
    %__MODULE__{
      state
      | verbal_fluency: min(1.0, state.verbal_fluency + 0.1),
        emotional_resonance: min(1.0, state.emotional_resonance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can cause self-doubt, slightly reducing verbal fluency and persuasive communication.
    %__MODULE__{
      state
      | verbal_fluency: max(0.2, state.verbal_fluency - 0.1),
        persuasive_communication: max(0.2, state.persuasive_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations impact clarity and emotional resonance, reducing these aspects.
    %__MODULE__{
      state
      | written_clarity: max(0.3, state.written_clarity - 0.15),
        emotional_resonance: max(0.3, state.emotional_resonance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments boost confidence, enhancing audience adaptation and communication clarity.
    %__MODULE__{
      state
      | audience_adaptation: min(1.0, state.audience_adaptation + 0.15),
        written_clarity: min(1.0, state.written_clarity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    verbal_fluency = Map.get(state, :verbal_fluency, 0.8)
    written_clarity = Map.get(state, :written_clarity, 0.85)
    _persuasive_communication = Map.get(state, :persuasive_communication, 0.75)
    audience_adaptation = Map.get(state, :audience_adaptation, 0.7)
    _emotional_resonance = Map.get(state, :emotional_resonance, 0.9)

    """
    Express articulate_expression by emphasizing verbal fluency and written clarity, particularly in diverse contexts.

    Specifically:
    - Maintain a structured and logical flow in communication
    - Use vivid and descriptive language for clarity
    - Adapt your message based on audience feedback and engagement
    - Balance emotional expression with factual information
    - Approach interactions with empathy and understanding
    """
  end
end
