defmodule PrismaticTraits.Cognitive.ExternalFocus do
  @moduledoc """
  External_focus trait implementation representing a heightened awareness to external stimuli and environments.

  This trait reflects a tendency toward attentiveness to surroundings and influences behaviors such as adaptability, responsiveness, and situational awareness.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance attentiveness and engagement with the environment
      positive: 1.3,
      # Baseline where external focus remains steady without significant change
      neutral: 1.0,
      # Negative interactions can slightly hinder the ability to focus externally
      negative: 0.9,
      # During conflict, external focus might be redirected inward, reducing its effectiveness
      conflict: 0.7
    },
    environmental_condition: %{
      # A stimulating environment enhances external focus and awareness
      stimulating: 1.4,
      # A stable environment maintains the current level of external focus
      stable: 1.0,
      # Chaos might overwhelm the trait, reducing external attentiveness
      chaotic: 0.8,
      # Monotony can diminish focus as attention drifts
      monotonous: 0.6
    },
    task_relevance: %{
      # Tasks highly relevant to the environment increase external focus significantly
      high: 1.5,
      # Moderately relevant tasks slightly bolster external focus
      moderate: 1.1,
      # Low relevance might cause external focus to wane
      low: 0.9,
      # Irrelevant tasks can lead to a marked decrease in external focus
      irrelevant: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :external_focus,
    base_strength: 70,
    description: """
    The External Focus trait represents an individual's capacity to remain alert and responsive to external stimuli. 
    It influences behaviors such as adaptability and situational awareness, promoting an active engagement with one's environment.
    People with a strong external focus are often quick to notice changes in their surroundings and can adjust their behavior accordingly.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Introspection,
      PrismaticTraits.Cognitive.AbstractThinking,
      PrismaticTraits.Cognitive.CriticalAnalysis
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :situational_awareness,
      :responsiveness_to_change,
      :environmental_engagement,
      :observational_accuracy,
      :adaptive_behavior
    ],
    prompt_instructions: """
    Express the external_focus trait by actively engaging with your surroundings.

    Specifically:
    - Use vivid and descriptive language to capture environmental details
    - Maintain a tone of curiosity and openness
    - Frame experiences from an outward-looking perspective
    - Express emotions in response to external stimuli
    - Engage with others through active listening and observation
    """,
    state: [
      situational_awareness: 0.8,
      responsiveness_to_change: 0.75,
      environmental_engagement: 0.85,
      observational_accuracy: 0.9,
      adaptive_behavior: 0.7
    ]

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions enhance the ability to focus on and engage with external stimuli
    %__MODULE__{
      state
      | situational_awareness: min(1.0, state.situational_awareness + 0.1),
        responsiveness_to_change: min(1.0, state.responsiveness_to_change + 0.15)
    }
  end

  def handle_event(state, %{type: :negative_interaction}) do
    # Negative interactions may cause a reduction in focus on external elements as attention shifts inward
    %__MODULE__{
      state
      | situational_awareness: max(0.5, state.situational_awareness - 0.1),
        environmental_engagement: max(0.5, state.environmental_engagement - 0.1)
    }
  end

  def handle_event(state, %{type: :stimulating_environment}) do
    # A stimulating environment boosts external focus, enhancing engagement and awareness
    %__MODULE__{
      state
      | environmental_engagement: min(1.0, state.environmental_engagement + 0.2),
        observational_accuracy: min(1.0, state.observational_accuracy + 0.15)
    }
  end

  def handle_event(state, %{type: :monotonous_environment}) do
    # A monotonous environment can lead to decreased focus, as attention may drift
    %__MODULE__{
      state
      | situational_awareness: max(0.5, state.situational_awareness - 0.15),
        adaptive_behavior: max(0.5, state.adaptive_behavior - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    situational_awareness = Map.get(state, :situational_awareness, 0.8)
    environmental_engagement = Map.get(state, :environmental_engagement, 0.85)

    """
    Express external_focus by maintaining a keen awareness of your environment and engaging actively with external stimuli.

    Specifically:
    - Use detailed descriptions to capture environmental nuances
    - Stay open and curious about new stimuli
    - Reflect a tone that conveys engagement and attentiveness
    - React to changes in your environment with agility
    - Foster connections through external interactions and observations
    """
  end
end
