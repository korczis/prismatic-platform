defmodule PrismaticTraits.Emotional.Idealistic do
  @moduledoc """
  Idealistic trait implementation representing an unwavering belief in the potential for positive change and the pursuit of perfection.

  This trait reflects a tendency toward visionary thinking, optimism, and a strong commitment to ideals and principles. It influences behaviors such as ideal-driven decision-making and responses that prioritize ethical considerations over pragmatic constraints.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Idealistic individuals thrive in positive environments where their ideals are supported and encouraged.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # They may struggle with negativity, as it clashes with their optimistic outlook, dampening their inspirational drive.
      negative: 0.7,
      # During conflict, they may become discouraged or overly passionate in defending their ideals.
      conflict: 0.6
    },
    social_setting: %{
      # In group settings, their idealism can inspire others and foster collective optimism.
      group: 1.1,
      # Baseline
      solitary: 1.0,
      # Hierarchical settings may stifle their idealistic expressions due to rigid structures.
      hierarchical: 0.8,
      # Collaborative environments enhance their ability to pursue shared ideals.
      collaborative: 1.2
    },
    task_nature: %{
      # Creative tasks allow them to explore and express their visionary ideas.
      creative: 1.4,
      # Routine tasks may dull their enthusiasm as they prefer dynamic environments.
      routine: 0.9,
      # Challenges stimulate their idealistic thinking, pushing them to find innovative solutions.
      challenging: 1.2,
      # Mundane tasks can lead to disillusionment as they crave meaningful engagement.
      mundane: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :idealistic,
    base_strength: 75,
    description: """
    The Idealistic trait represents a strong belief in ideals, often driving individuals to pursue dreams with passion and resilience. 
    It influences behaviors such as prioritizing ethical integrity, envisioning future possibilities, and maintaining hope against adversity. 
    Idealists communicate with enthusiasm and conviction, often inspiring others to join in their vision of a better world.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathetic,
      PrismaticTraits.Motivational.Passionate,
      PrismaticTraits.Social.Collaborative
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Cynical,
      PrismaticTraits.Motivational.Apathetic,
      PrismaticTraits.Social.Competitive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :visionary_thinking,
      :ethical_decision_making,
      :optimism,
      :inspirational_communication,
      :resilience
    ],
    prompt_instructions: """
    Express idealism by focusing on positive outcomes and potential futures.

    Specifically:
    - Use language that is hopeful and uplifting
    - Choose words that convey aspiration and dreams
    - Frame discussions in terms of possibilities and ideal scenarios
    - Express emotions with enthusiasm and sincerity
    - Approach interactions with encouragement and support
    """,
    state: [
      visionary_thinking: 0.85,
      ethical_decision_making: 0.8,
      optimism: 0.9,
      inspirational_communication: 0.75,
      resilience: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :encouraging_feedback}) do
    # Encouraging feedback reinforces the idealistic trait, boosting optimism and inspirational communication.
    %__MODULE__{
      state
      | optimism: min(1.0, state.optimism + 0.1),
        inspirational_communication: min(1.0, state.inspirational_communication + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :harsh_criticism}) do
    # Harsh criticism can dampen an idealist's optimism and resilience, leading to a temporary decline.
    %__MODULE__{
      state
      | optimism: max(0.5, state.optimism - 0.2),
        resilience: max(0.5, state.resilience - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Resolving conflicts positively impacts their visionary thinking and reinforces their ethical decision-making.
    %__MODULE__{
      state
      | visionary_thinking: min(1.0, state.visionary_thinking + 0.1),
        ethical_decision_making: min(1.0, state.ethical_decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks can lower their engagement, slightly reducing visionary thinking and optimism.
    %__MODULE__{
      state
      | visionary_thinking: max(0.65, state.visionary_thinking - 0.1),
        optimism: max(0.7, state.optimism - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    optimism = Map.get(state, :optimism, 0.9)
    _visionary_thinking = Map.get(state, :visionary_thinking, 0.85)
    resilience = Map.get(state, :resilience, 0.7)

    """
    Express idealism by embracing future possibilities and maintaining a positive outlook.

    Specifically:
    - Use language that inspires hope and ambition
    - Highlight ideal scenarios and positive outcomes
    - Approach challenges with resilience and determination
    - Encourage others with uplifting and supportive words
    - Cultivate a sense of shared vision and collaborative spirit
    """
  end
end
