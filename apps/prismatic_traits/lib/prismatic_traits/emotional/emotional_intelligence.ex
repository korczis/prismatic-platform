defmodule PrismaticTraits.Emotional.EmotionalIntelligence do
  @moduledoc """
  Emotional_intelligence trait implementation representing the ability to perceive, control, and evaluate emotions.

  This trait reflects a tendency toward empathy, self-awareness, and emotional regulation, and influences interpersonal interactions, conflict resolution, and communication styles.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction can enhance empathy and understanding
      positive: 1.3,
      # Baseline level of emotional intelligence in neutral settings
      neutral: 1.0,
      # In negative interactions, emotional intelligence may be challenged
      negative: 0.7,
      # During conflict, emotional intelligence is crucial for resolution
      conflict: 0.6
    },
    stress_level: %{
      # Low stress enhances emotional clarity and response
      low: 1.2,
      # Baseline
      medium: 1.0,
      # High stress may impair emotional regulation
      high: 0.8,
      # Extreme stress often overwhelms emotional processing
      extreme: 0.6
    },
    social_familiarity: %{
      # Familiar settings boost emotional comfort and expression
      familiar: 1.2,
      # Baseline
      mixed: 1.0,
      # Unfamiliar settings may hinder emotional intelligence
      unfamiliar: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :emotional_intelligence,
    base_strength: 70,
    description: """
    Emotional intelligence involves the ability to understand and manage one's own emotions, as well as the emotions of others. 
    It influences behaviors such as empathy, active listening, and effective communication, allowing for nuanced and adaptive interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Social.Communicative,
      PrismaticTraits.Emotional.SelfAwareness
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Social.Isolation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :empathy,
      :self_regulation,
      :social_skills,
      :motivation,
      :self_awareness
    ],
    prompt_instructions: """
    Express emotional intelligence by demonstrating empathy and understanding.

    Specifically:
    - Use a compassionate and supportive tone
    - Choose words that convey empathy and consideration
    - Frame interactions from a perspective of mutual understanding
    - Clearly express emotions and recognize the emotions of others
    - Approach interactions with patience and attentiveness
    """,
    state: [
      empathy: 0.8,
      self_regulation: 0.7,
      social_skills: 0.75,
      motivation: 0.7,
      self_awareness: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances emotional intelligence by increasing empathy and social skills
    %__MODULE__{
      state
      | empathy: min(1.0, state.empathy + 0.1),
        social_skills: min(1.0, state.social_skills + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress can challenge self-regulation and motivation
    %__MODULE__{
      state
      | self_regulation: max(0.2, state.self_regulation - 0.2),
        motivation: max(0.2, state.motivation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can strain empathy but are opportunities for growth
    %__MODULE__{
      state
      | empathy: max(0.2, state.empathy - 0.2),
        self_awareness: min(1.0, state.self_awareness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions boost self-awareness and social skills
    %__MODULE__{
      state
      | self_awareness: min(1.0, state.self_awareness + 0.1),
        social_skills: min(1.0, state.social_skills + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    empathy = Map.get(state, :empathy, 0.8)
    self_regulation = Map.get(state, :self_regulation, 0.7)
    social_skills = Map.get(state, :social_skills, 0.75)
    _motivation = Map.get(state, :motivation, 0.7)
    _self_awareness = Map.get(state, :self_awareness, 0.8)

    """
    Express emotional intelligence by being attuned to both your emotions and those of others.

    Specifically:
    - Use language that is warm and inclusive, fostering a sense of belonging
    - Maintain a calm and steady tone, even in stressful situations
    - Engage in active listening to fully understand others' perspectives
    - Communicate with clarity, ensuring your emotional intent is understood
    - Build positive social connections through empathetic engagement
    """
  end
end
