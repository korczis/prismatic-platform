defmodule PrismaticTraits.Communicative.ActiveListening do
  @moduledoc """
  Active_listening trait implementation representing the ability to attentively and empathetically engage with others during communication.

  This trait reflects a tendency toward empathy, attentiveness, and patience, and influences how individuals respond to verbal and non-verbal cues from others.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, active listening is enhanced, leading to better understanding and rapport.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative settings, active listening may be slightly impaired due to emotional barriers.
      negative: 0.8,
      # During conflict, active listening is challenged by heightened emotions and potential misunderstandings.
      conflict: 0.7
    },
    emotional_tone: %{
      # A calm tone facilitates better active listening by reducing stress and promoting focus.
      calm: 1.3,
      # Tension can hinder the ability to listen actively due to distraction or anxiety.
      tense: 0.9,
      # Hostility significantly disrupts active listening by triggering defensive responses.
      hostile: 0.6,
      # Supportive tones enhance active listening by fostering trust and openness.
      supportive: 1.4
    },
    complexity_of_information: %{
      # Simple information is easier to process, thus enhancing active listening.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex information may overwhelm, reducing active listening effectiveness.
      complex: 0.8,
      # Ambiguity can confuse and distract, impairing active listening.
      ambiguous: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :active_listening,
    base_strength: 70,
    description: """
    Active listening represents the capacity to fully engage with and comprehend what others communicate, both verbally and non-verbally.
    It involves attentiveness, empathy, and the ability to provide meaningful feedback, fostering deeper interpersonal connections and understanding.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Social.Collaborative
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Distraction,
      PrismaticTraits.Emotional.Impulsivity,
      PrismaticTraits.Social.Dominance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_understanding,
      :feedback_quality,
      :communication_clarity,
      :relationship_building,
      :conflict_resolution
    ],
    prompt_instructions: """
    When expressing active listening, focus on creating an environment of mutual respect and understanding.

    Specifically:
    - Use a calm and patient tone
    - Choose empathetic and supportive language
    - Frame responses with a perspective of understanding and validation
    - Express emotions with subtlety and sincerity
    - Engage with open-ended questions and reflective feedback
    """,
    state: [
      attentiveness: 0.8,
      empathy_level: 0.85,
      feedback_quality: 0.75,
      emotional_resonance: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance active listening, increasing attentiveness and empathy.
    %__MODULE__{
      state
      | attentiveness: min(1.0, state.attentiveness + 0.1),
        empathy_level: min(1.0, state.empathy_level + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge active listening, often reducing empathy and attentiveness.
    %__MODULE__{
      state
      | attentiveness: max(0.2, state.attentiveness - 0.15),
        empathy_level: max(0.2, state.empathy_level - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_information}) do
    # Engaging with complex information can slightly reduce feedback quality as comprehension is challenged.
    %__MODULE__{
      state
      | feedback_quality: max(0.3, state.feedback_quality - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments enhance emotional resonance and feedback quality.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.15),
        feedback_quality: min(1.0, state.feedback_quality + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    attentiveness = Map.get(state, :attentiveness, 0.75)
    empathy_level = Map.get(state, :empathy_level, 0.7)

    """
    Express active listening by immersing yourself in the conversation and demonstrating genuine interest.

    Specifically:
    - Use attentive body language and affirming nods if visible
    - Provide empathetic responses that reflect understanding
    - Encourage further sharing with thoughtful questions
    - Maintain an open and approachable demeanor
    - Adapt communication style to match the emotional tone of the interaction
    """
  end
end
