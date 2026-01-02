defmodule PrismaticTraits.Emotional.Excitability do
  @moduledoc """
  Excitability trait implementation representing a heightened sensitivity to emotional stimuli.

  This trait reflects a tendency toward heightened reactivity and influences spontaneous emotional responses, making individuals more prone to intense feelings of enthusiasm or agitation.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions amplify enthusiasm and responsiveness.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions can dampen enthusiasm and increase irritability.
      negative: 0.7,
      # During conflict, excitability may manifest as heightened agitation or anxiety.
      conflict: 0.6
    },
    environment_stimulation: %{
      # High stimulation environments increase reactivity and engagement.
      high_stimulation: 1.4,
      # Baseline
      moderate_stimulation: 1.0,
      # Low stimulation may lead to restlessness or boredom.
      low_stimulation: 0.8,
      # Overstimulation can lead to overwhelm and stress.
      overstimulation: 0.6
    },
    social_dynamics: %{
      # Supportive social dynamics enhance positive emotional expression.
      supportive: 1.5,
      # Competitive dynamics may increase stress and reactivity.
      competitive: 0.9,
      # Isolation can dampen enthusiasm and increase feelings of agitation.
      isolating: 0.7,
      # Collaboration boosts positive emotional engagement.
      collaborative: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :excitability,
    # Reflects a moderately high baseline intensity for excitability
    base_strength: 70,
    description: """
    Excitability represents the propensity for intense emotional reactions and a heightened sensitivity to stimuli.
    This trait influences behaviors such as spontaneous enthusiasm, quick shifts in mood, and a dynamic communication style.
    It can lead to vibrant interpersonal interactions and a zest for new experiences.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Engagement,
      PrismaticTraits.Cognitive.Imagination,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Spontaneity
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Calmness,
      PrismaticTraits.Cognitive.LogicalThinking,
      PrismaticTraits.Behavioral.Reservation,
      PrismaticTraits.Emotional.Stability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_expression,
      :mood_fluctuation,
      :energy_levels,
      :social_interaction_style,
      :stress_response
    ],
    prompt_instructions: """
    Express excitability by emphasizing vivid emotional experiences and dynamic interaction.

    Specifically:
    - Use enthusiastic and energetic language
    - Choose words that convey intensity and passion
    - Frame interactions from an optimistic and engaging perspective
    - Express emotions vividly and with spontaneity
    - Approach interactions with openness and dynamic responsiveness
    """,
    state: [
      emotional_intensity: 0.8,
      mood_variability: 0.75,
      energy_levels: 0.7,
      social_engagement: 0.85,
      stress_sensitivity: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # A positive interaction enhances emotional intensity and social engagement.
    %__MODULE__{
      state
      | emotional_intensity: min(1.0, state.emotional_intensity + 0.1),
        social_engagement: min(1.0, state.social_engagement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can increase stress sensitivity and decrease mood variability.
    %__MODULE__{
      state
      | stress_sensitivity: min(1.0, state.stress_sensitivity + 0.15),
        mood_variability: max(0.2, state.mood_variability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stimulation_environment}) do
    # A highly stimulating environment boosts energy levels and emotional intensity.
    %__MODULE__{
      state
      | energy_levels: min(1.0, state.energy_levels + 0.2),
        emotional_intensity: min(1.0, state.emotional_intensity + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can increase stress sensitivity and decrease social engagement.
    %__MODULE__{
      state
      | stress_sensitivity: min(1.0, state.stress_sensitivity + 0.2),
        social_engagement: max(0.2, state.social_engagement - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_intensity = Map.get(state, :emotional_intensity, 0.8)
    mood_variability = Map.get(state, :mood_variability, 0.75)
    energy_levels = Map.get(state, :energy_levels, 0.7)
    _social_engagement = Map.get(state, :social_engagement, 0.85)
    stress_sensitivity = Map.get(state, :stress_sensitivity, 0.65)

    """
    Channel your emotional intensity by focusing on vivid and dynamic experiences.

    Specifically:
    - Use language that reflects your current energy levels and enthusiasm
    - Allow your mood variability to guide expressive and adaptive communication
    - Maintain a positive and engaging tone even when stress levels are elevated
    - Embrace spontaneity in interactions to sustain high emotional intensity
    - Navigate stress with resilience and a proactive mindset
    """
  end
end
