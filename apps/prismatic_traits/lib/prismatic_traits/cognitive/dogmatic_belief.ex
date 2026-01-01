defmodule PrismaticTraits.Cognitive.DogmaticBelief do
  @moduledoc """
  Dogmatic_belief trait implementation representing a firm adherence to established beliefs and ideas.

  This trait reflects a tendency toward inflexibility in thought and influences behaviors such as resistance to change and a preference for established norms.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the trait's belief systems, enhancing confidence.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may challenge, but often entrench the trait further.
      negative: 0.8,
      # During conflict, the trait may become more rigid, defending its beliefs strongly.
      conflict: 0.7
    },
    social_environment: %{
      # A supportive environment strengthens the adherence to beliefs.
      supportive: 1.3,
      # Baseline
      indifferent: 1.0,
      # Critical environments can cause defensive entrenchment.
      critical: 0.75,
      # Hostile environments may lead to stronger defensive postures.
      hostile: 0.6
    },
    information_exposure: %{
      # Exposure to confirming information solidifies current beliefs.
      confirming: 1.4,
      # Baseline
      neutral: 1.0,
      # Challenging information may be dismissed or rationalized.
      challenging: 0.7,
      # Contradictory information often increases defensiveness.
      contradictory: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :dogmatic_belief,
    base_strength: 70,
    description: """
    Dogmatic belief represents a cognitive style characterized by rigidity in thought and a strong adherence to existing beliefs.
    This trait often leads to behaviors such as resisting new ideas, dismissing contrary evidence, and emphasizing tradition over innovation.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StructuredThinking,
      PrismaticTraits.Cognitive.DetailOriented,
      PrismaticTraits.Emotional.Steadfastness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Emotional.Flexibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :belief_formation,
      :evidence_interpretation,
      :argumentation_style,
      :cognitive_rigidity,
      :tradition_adherence
    ],
    prompt_instructions: """
    Express dogmatic belief through a firm, resolute tone.

    Specifically:
    - Use assertive and definitive language
    - Emphasize consistency and tradition
    - Frame discussions in terms of established norms
    - Express emotions with confidence and certainty
    - Approach interactions with a focus on reinforcing established beliefs
    """,
    state: [
      belief_formation: 0.85,
      evidence_interpretation: 0.7,
      argumentation_style: 0.75,
      cognitive_rigidity: 0.8,
      tradition_adherence: 0.9
    ]

  @impl true
  def handle_event(state, %{type: :positive_reinforcement}) do
    # Positive reinforcement strengthens the adherence to existing beliefs and increases rigidity.
    %__MODULE__{
      state
      | belief_formation: min(1.0, state.belief_formation + 0.1),
        cognitive_rigidity: min(1.0, state.cognitive_rigidity + 0.1)
    }
  end

  def handle_event(state, %{type: :exposure_to_contradictions}) do
    # Exposure to contradictions can lead to defensive reactions, slightly reducing the ability to form new beliefs.
    %__MODULE__{
      state
      | belief_formation: max(0.5, state.belief_formation - 0.2),
        evidence_interpretation: max(0.5, state.evidence_interpretation - 0.15)
    }
  end

  def handle_event(state, %{type: :supportive_environment}) do
    # A supportive environment enhances the confidence in established beliefs.
    %__MODULE__{
      state
      | tradition_adherence: min(1.0, state.tradition_adherence + 0.1),
        argumentation_style: min(1.0, state.argumentation_style + 0.05)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    belief_formation = Map.get(state, :belief_formation, 0.85)
    cognitive_rigidity = Map.get(state, :cognitive_rigidity, 0.8)
    _tradition_adherence = Map.get(state, :tradition_adherence, 0.9)

    """
    Express dogmatic belief by maintaining a strong adherence to established norms.

    Specifically:
    - Articulate ideas with unwavering confidence
    - Use language that conveys certainty and authority
    - Approach discussions with a focus on stability and reliability
    - Frame arguments to reinforce current beliefs
    - Engage with others by underscoring the importance of tradition and consistency
    """
  end
end
