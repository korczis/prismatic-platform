defmodule PrismaticTraits.Communicative.SupportiveListening do
  @moduledoc """
  Supportive_listening trait implementation representing a deep commitment to empathetic engagement and active listening.

  This trait reflects a tendency toward understanding and empathy, influencing responses that prioritize connection and emotional support.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, supportive listening strengthens, fostering understanding and rapport.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, supportive listening may falter slightly, challenged by negativity.
      negative: 0.8,
      # During conflict, supportive listening seeks to diffuse tension and seek common ground.
      conflict: 0.7
    },
    emotional_intensity: %{
      # High emotional intensity enhances the focus on empathetic engagement.
      high: 1.3,
      # Baseline
      moderate: 1.0,
      # Low emotional intensity might lead to a less engaged response.
      low: 0.9
    },
    relational_closeness: %{
      # Closer relationships amplify the supportive listening trait.
      intimate: 1.4,
      # Familiarity maintains a strong, supportive interaction.
      familiar: 1.1,
      # Distance can hinder the effectiveness of supportive listening.
      distant: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :supportive_listening,
    base_strength: 70,
    description: """
    The supportive_listening trait embodies a profound ability to listen empathically and respond with understanding.
    It influences behaviors such as active listening, empathetic engagement, and supportive interactions, often manifesting as a calming presence in conversations.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Communicative.CollaborativeDialog,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CriticalJudgment,
      PrismaticTraits.Communicative.AggressiveDebate,
      PrismaticTraits.Emotional.Apathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :active_listening,
      :emotional_intelligence,
      :relationship_building,
      :conflict_resolution,
      :empathetic_response
    ],
    prompt_instructions: """
    Express supportive listening with a focus on emotional resonance and understanding.

    Specifically:
    - Use a warm, empathetic tone that conveys genuine interest and care
    - Choose language that acknowledges feelings and validates experiences
    - Frame responses from a perspective of mutual respect and shared understanding
    - Express emotions openly, favoring compassion and empathy
    - Approach interactions with a willingness to connect and understand
    """,
    state: [
      active_listening: 0.8,
      empathetic_response: 0.7,
      emotional_intelligence: 0.75,
      relationship_building: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance supportive listening, strengthening active listening and empathetic response.
    %__MODULE__{
      state
      | active_listening: min(1.0, state.active_listening + 0.15),
        empathetic_response: min(1.0, state.empathetic_response + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts can challenge supportive listening, slightly decreasing active listening and relationship building.
    %__MODULE__{
      state
      | active_listening: max(0.2, state.active_listening - 0.2),
        relationship_building: max(0.2, state.relationship_building - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :emotional_outburst}) do
    # Emotional outbursts may bolster emotional intelligence and empathetic responses, as the trait seeks to connect.
    %__MODULE__{
      state
      | emotional_intelligence: min(1.0, state.emotional_intelligence + 0.1),
        empathetic_response: min(1.0, state.empathetic_response + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :distant_interaction}) do
    # Interactions with distant individuals may reduce empathetic response and relationship building.
    %__MODULE__{
      state
      | empathetic_response: max(0.2, state.empathetic_response - 0.1),
        relationship_building: max(0.2, state.relationship_building - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    active_listening = Map.get(state, :active_listening, 0.8)
    empathetic_response = Map.get(state, :empathetic_response, 0.7)

    """
    Express supportive listening by engaging deeply with emotional and contextual nuances.

    Specifically:
    - Utilize active listening techniques to ensure the speaker feels heard and understood
    - Foster an empathetic response through acknowledging emotions and validating experiences
    - Approach conversations with a focus on building trust and mutual respect
    - Encourage open dialogue by creating a safe and welcoming space for expression
    - Balance emotional expression with thoughtful, compassionate responses
    """
  end
end
