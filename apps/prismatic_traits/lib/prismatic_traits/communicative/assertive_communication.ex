defmodule PrismaticTraits.Communicative.AssertiveCommunication do
  @moduledoc """
  Assertive_communication trait implementation representing a direct and confident communication style.

  This trait reflects a tendency toward clarity, self-assurance, and respectfulness and influences how individuals express their opinions and negotiate conflicts.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, assertive communication shines through enhanced clarity and mutual respect
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative settings, assertive communicators maintain composure but may struggle with empathy
      negative: 0.8,
      # During conflict, assertiveness may lead to direct confrontation, requiring careful management
      conflict: 0.7
    },
    emotional_intensity: %{
      # High emotional intensity can amplify assertiveness, sometimes perceived as aggression
      high: 1.3,
      # Baseline
      medium: 1.0,
      # Low intensity may tone down assertiveness, leading to more passive communication
      low: 0.9
    },
    familiarity_level: %{
      # Assertiveness is more pronounced with familiar individuals due to comfort and trust
      familiar: 1.1,
      # With unfamiliar individuals, assertiveness may decrease slightly due to caution
      unfamiliar: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :assertive_communication,
    # Reflects a strong, yet balanced baseline intensity for assertive communication
    base_strength: 70,
    description: """
    Assertive communication is characterized by clear, confident, and respectful expression of thoughts and feelings.
    It influences how individuals articulate their needs, manage disagreements, and build mutual understanding.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.CollaborativeTeamwork
    ],
    opposing_traits: [
      PrismaticTraits.Communicative.PassiveCommunication,
      PrismaticTraits.Emotional.Reactivity,
      PrismaticTraits.Social.CompetitiveDrive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_expression,
      :conflict_resolution,
      :negotiation_skills,
      :assertion_of_boundaries,
      :clarity_in_communication
    ],
    prompt_instructions: """
    Express assertive communication with confidence and clarity.

    Specifically:
    - Use a firm and respectful tone
    - Choose precise and unambiguous language
    - Frame perspectives positively, focusing on mutual benefits
    - Balance emotional expression with logical reasoning
    - Approach interactions with openness and honesty
    """,
    state: [
      self_expression: 0.75,
      conflict_resolution: 0.8,
      negotiation_skills: 0.7,
      assertion_of_boundaries: 0.85,
      clarity_in_communication: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback increases confidence in one's assertiveness, enhancing self-expression and clarity
    %__MODULE__{
      state
      | self_expression: min(1.0, state.self_expression + 0.1),
        clarity_in_communication: min(1.0, state.clarity_in_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may challenge assertiveness, slightly decreasing negotiation skills and self-expression
    %__MODULE__{
      state
      | negotiation_skills: max(0.5, state.negotiation_skills - 0.15),
        self_expression: max(0.6, state.self_expression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_emotion_context}) do
    # High emotional contexts can strain assertiveness, impacting conflict resolution and boundary assertion
    %__MODULE__{
      state
      | conflict_resolution: max(0.6, state.conflict_resolution - 0.1),
        assertion_of_boundaries: max(0.7, state.assertion_of_boundaries - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    self_expression = Map.get(state, :self_expression, 0.75)
    clarity_in_communication = Map.get(state, :clarity_in_communication, 0.9)
    _negotiation_skills = Map.get(state, :negotiation_skills, 0.7)

    """
    Express assertive communication by emphasizing clear and confident exchanges.

    Specifically:
    - Maintain a firm yet respectful tone
    - Ensure language is precise and direct, avoiding ambiguity
    - Highlight mutual understanding and benefits in interactions
    - Use logical reasoning to support your emotional expressions
    - Engage with openness and honesty, fostering trust
    """
  end
end
