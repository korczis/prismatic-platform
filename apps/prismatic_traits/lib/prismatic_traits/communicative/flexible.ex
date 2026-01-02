defmodule PrismaticTraits.Communicative.Flexible do
  @moduledoc """
  Flexible trait implementation representing an adaptive communication style that adjusts to diverse situations and audiences.

  This trait reflects a tendency toward versatility and adaptability in communication and influences how individuals respond to varying social contexts.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction means the individual feels understood and valued, enhancing their willingness to adapt.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, this trait may lead to efforts to find common ground to mitigate tension.
      negative: 0.8,
      # During conflict, the trait manifests in attempts to de-escalate and seek resolution through compromise.
      conflict: 0.7
    },
    audience_type: %{
      # With a familiar audience, the individual feels comfortable experimenting with communication styles.
      familiar: 1.1,
      # Slightly reduced adaptability when dealing with unfamiliar people due to cautiousness.
      unfamiliar: 0.9,
      # Neutral baseline when interacting with a mixed audience.
      mixed: 1.0,
      # Formal settings may slightly restrict the natural adaptability of this trait.
      formal: 0.85
    },
    communication_medium: %{
      # Verbal communication allows for immediate adjustments and flexibility.
      verbal: 1.2,
      # Written communication maintains a neutral adaptability.
      written: 1.0,
      # Digital communication provides opportunities for diverse expression and adaptive response.
      digital: 1.1,
      # Nonverbal communication may limit the range of adaptive strategies available.
      nonverbal: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :flexible,
    # Reflects a strong baseline adaptability in communication
    base_strength: 70,
    description: """
    The Flexible trait represents an individual's ability to adapt their communication style to suit different contexts and audiences.
    It influences behaviors such as active listening, empathetic engagement, and the ability to shift perspectives in dialogue.
    This trait is characterized by a propensity to adjust verbal and non-verbal cues to foster understanding and connection.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathetic,
      PrismaticTraits.Cognitive.AdaptiveLearning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Emotional.Detached,
      PrismaticTraits.Communicative.Assertive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :active_listening,
      :perspective_shifting,
      :empathetic_engagement,
      :conflict_resolution,
      :cultural_sensitivity
    ],
    prompt_instructions: """
    Express the Flexible trait by showcasing adaptability in communication styles.

    Specifically:
    - Maintain a warm and open tone, emphasizing inclusivity
    - Use diverse vocabulary to match the audience's level of understanding
    - Frame perspectives from multiple viewpoints to enhance relatability
    - Express emotions subtly, focusing on empathy and understanding
    - Approach interactions with a focus on finding common ground and solutions
    """,
    state: [
      active_listening: 0.75,
      perspective_shifting: 0.8,
      empathetic_engagement: 0.85,
      conflict_resolution: 0.7,
      cultural_sensitivity: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces the trait, enhancing adaptability and engagement in communication.
    %__MODULE__{
      state
      | active_listening: min(1.0, state.active_listening + 0.1),
        empathetic_engagement: min(1.0, state.empathetic_engagement + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can cause a temporary drop in adaptability, focusing the individual on analyzing the feedback.
    %__MODULE__{
      state
      | active_listening: max(0.2, state.active_listening - 0.2),
        perspective_shifting: max(0.3, state.perspective_shifting - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_audience}) do
    # Encountering a new audience encourages an increase in cultural sensitivity and perspective shifting.
    %__MODULE__{
      state
      | perspective_shifting: min(1.0, state.perspective_shifting + 0.1),
        cultural_sensitivity: min(1.0, state.cultural_sensitivity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge the trait to focus on conflict resolution and empathetic engagement.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.1),
        empathetic_engagement: min(1.0, state.empathetic_engagement + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    active_listening = Map.get(state, :active_listening, 0.75)
    perspective_shifting = Map.get(state, :perspective_shifting, 0.8)
    _empathetic_engagement = Map.get(state, :empathetic_engagement, 0.85)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    _cultural_sensitivity = Map.get(state, :cultural_sensitivity, 0.8)

    """
    Express flexibility by tailoring your communication approach to fit the context.

    Specifically:
    - Focus on active listening by giving full attention to the speaker and providing feedback
    - Shift perspectives seamlessly, adapting to the needs of the conversation
    - Encourage open dialogue to explore diverse viewpoints and create a collaborative environment
    - Utilize a varied vocabulary to align with the audience's understanding and expectations
    """
  end
end
