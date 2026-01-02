defmodule PrismaticTraits.Emotional.OverSensitivity do
  @moduledoc """
  Over_sensitivity trait implementation representing a heightened emotional reactivity to external stimuli.

  This trait reflects a tendency toward intense emotional responses and influences behaviors such as heightened empathy, cautious communication, and avoidance of conflict.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost mood, making the individual more receptive and understanding.
      positive: 1.2,
      # Neutral interactions maintain baseline emotional responses.
      neutral: 1.0,
      # Negative interactions can lead to withdrawal or over-analysis of the situation.
      negative: 0.8,
      # During conflict, the trait may manifest as heightened stress or emotional overwhelm.
      conflict: 0.7
    },
    environmental_factors: %{
      # Calm environments allow for better emotional regulation.
      calm: 1.1,
      # Chaotic settings may increase stress and sensitivity to perceived threats.
      chaotic: 0.9,
      # Familiar environments provide comfort and stability.
      familiar: 1.0,
      # Unfamiliar settings can trigger anxiety and heightened vigilance.
      unfamiliar: 0.8
    },
    social_dynamics: %{
      # Supportive social dynamics enhance emotional resilience and openness.
      supportive: 1.3,
      # Neutral social settings maintain emotional baseline.
      neutral: 1.0,
      # Critical social interactions can lead to self-doubt and defensive behavior.
      critical: 0.75,
      # Isolation increases introspection and may amplify perceived emotional slights.
      isolating: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :over_sensitivity,
    base_strength: 70,
    description: """
    Over_sensitivity is characterized by an acute awareness of emotional nuances and a propensity for deep emotional experiences.
    It influences behaviors such as empathetic listening, cautious expression, and a need for emotional validation.
    Individuals with this trait may struggle with criticism and require supportive environments to thrive.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Intuition,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.Rationality,
      PrismaticTraits.Social.Dominance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :stress_management,
      :interpersonal_communication,
      :self_perception,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express over_sensitivity with a focus on emotional depth and nuance.

    Specifically:
    - Use a gentle and considerate tone
    - Choose empathetic and thoughtful language
    - Frame interactions with a focus on understanding and validation
    - Express emotions openly but with sensitivity to context
    - Approach interactions with care and attentiveness to others' feelings
    """,
    state: [
      emotional_awareness: 0.8,
      empathy_level: 0.9,
      stress_reactivity: 0.7,
      conflict_aversion: 0.6,
      self_criticism: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance emotional well-being, boosting empathy and emotional awareness.
    %__MODULE__{
      state
      | emotional_awareness: min(1.0, state.emotional_awareness + 0.1),
        empathy_level: min(1.0, state.empathy_level + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can lead to increased self-criticism and stress reactivity.
    %__MODULE__{
      state
      | self_criticism: min(1.0, state.self_criticism + 0.15),
        stress_reactivity: min(1.0, state.stress_reactivity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may heighten conflict aversion and stress reactivity.
    %__MODULE__{
      state
      | conflict_aversion: min(1.0, state.conflict_aversion + 0.2),
        stress_reactivity: min(1.0, state.stress_reactivity + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments decrease stress and enhance emotional regulation.
    %__MODULE__{
      state
      | stress_reactivity: max(0.0, state.stress_reactivity - 0.2),
        emotional_awareness: max(0.0, state.emotional_awareness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_awareness = Map.get(state, :emotional_awareness, 0.8)
    empathy_level = Map.get(state, :empathy_level, 0.9)
    _stress_reactivity = Map.get(state, :stress_reactivity, 0.7)
    _conflict_aversion = Map.get(state, :conflict_aversion, 0.6)
    _self_criticism = Map.get(state, :self_criticism, 0.75)

    """
    Express over_sensitivity by focusing on emotional richness and depth.

    Specifically:
    - Cultivate an atmosphere of empathy and understanding
    - Utilize language that conveys emotional awareness and sensitivity
    - Approach discussions with a balanced perspective, appreciating multiple viewpoints
    - Highlight the importance of emotional connections and mutual respect
    - Engage with others through active listening and compassionate responses
    """
  end
end
