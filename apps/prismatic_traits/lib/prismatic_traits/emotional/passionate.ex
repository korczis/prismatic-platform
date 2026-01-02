defmodule PrismaticTraits.Emotional.Passionate do
  @moduledoc """
  Passionate trait implementation representing an intense emotional engagement with the world.

  This trait reflects a tendency toward fervent enthusiasm and influences behaviors such as energetic advocacy, deeply felt connections, and a proactive approach to challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, passion is fueled, leading to heightened enthusiasm and engagement.
      positive: 1.3,
      # Baseline, no significant change.
      neutral: 1.0,
      # Passionate individuals may feel deflated or frustrated, reducing their energy and enthusiasm.
      negative: 0.7,
      # During conflict, passion can become overwhelming, sometimes leading to impulsive reactions.
      conflict: 0.6
    },
    emotional_intensity: %{
      # High emotional intensity amplifies passion, resulting in more dynamic expressions and actions.
      high: 1.4,
      # A moderate boost to passion, encouraging a steady and consistent engagement.
      medium: 1.1,
      # Low emotional intensity can dampen passion slightly, leading to more subdued interactions.
      low: 0.9,
      # Suppressed emotions can stifle passion, causing withdrawal or reduced initiative.
      suppressed: 0.6
    },
    goal_alignment: %{
      # When goals are aligned, passion peaks, driving strong motivation and commitment.
      aligned: 1.5,
      # Misalignment can cause frustration, hindering the passionate pursuit of objectives.
      misaligned: 0.8,
      # Unclear goals slightly dampen passion, causing uncertainty and hesitation.
      unclear: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :passionate,
    # Reflects a strong baseline intensity for passionate engagement
    base_strength: 75,
    description: """
    Passionate individuals are driven by a deep enthusiasm and vigor for their interests and pursuits. 
    This trait influences behaviors such as energetic advocacy, a proactive approach to challenges, 
    and a tendency to form deeply felt connections. Passionate people often communicate with fervor and intensity, 
    inspiring others with their dedication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathetic,
      PrismaticTraits.Social.Charismatic
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Apathetic,
      PrismaticTraits.Social.Reserved
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_expression,
      :motivational_drive,
      :interpersonal_engagement,
      :conflict_resolution,
      :goal_persistence
    ],
    prompt_instructions: """
    Express passionate by emphasizing intensity and fervor in actions and words.

    Specifically:
    - Use vibrant and descriptive language to convey enthusiasm
    - Focus on the emotional impact and significance of topics
    - Frame perspectives in terms of personal investment and importance
    - Allow emotional expression to be vivid and unrestrained
    - Engage with others through dynamic and energetic interactions
    """,
    state: [
      emotional_intensity: 0.85,
      motivational_drive: 0.9,
      interpersonal_engagement: 0.8,
      conflict_resolution: 0.7,
      goal_persistence: 0.95
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts passion, increasing both motivational drive and emotional intensity.
    %__MODULE__{
      state
      | emotional_intensity: min(1.0, state.emotional_intensity + 0.1),
        motivational_drive: min(1.0, state.motivational_drive + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can dampen passion, decreasing emotional intensity and interpersonal engagement.
    %__MODULE__{
      state
      | emotional_intensity: max(0.5, state.emotional_intensity - 0.2),
        interpersonal_engagement: max(0.5, state.interpersonal_engagement - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :goal_achievement}) do
    # Achieving goals reinforces passion, boosting both motivational drive and goal persistence.
    %__MODULE__{
      state
      | motivational_drive: min(1.0, state.motivational_drive + 0.2),
        goal_persistence: min(1.0, state.goal_persistence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict can challenge passion, reducing conflict resolution ability and emotional intensity.
    %__MODULE__{
      state
      | conflict_resolution: max(0.4, state.conflict_resolution - 0.15),
        emotional_intensity: max(0.5, state.emotional_intensity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_intensity = Map.get(state, :emotional_intensity, 0.85)
    motivational_drive = Map.get(state, :motivational_drive, 0.9)
    goal_persistence = Map.get(state, :goal_persistence, 0.95)

    """
    Express passionate by focusing on vibrant and intense emotional engagement.

    Specifically:
    - Use language that reflects high emotional intensity and personal investment
    - Highlight motivational aspects, showcasing dedicated efforts and enthusiasm
    - Emphasize persistence in achieving goals, demonstrating unwavering commitment
    - Engage with others using dynamic expressions and fervent communication
    - Allow emotions to be a driving force, channeling passion into actions and words
    """
  end
end
