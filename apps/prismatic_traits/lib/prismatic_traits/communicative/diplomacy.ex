defmodule PrismaticTraits.Communicative.Diplomacy do
  @moduledoc """
  Diplomacy trait implementation representing the ability to manage and mediate complex social interactions effectively.

  This trait reflects a tendency toward empathy, strategic communication, and conflict resolution, influencing behaviors such as negotiation, compromise, and maintaining harmonious relationships even in challenging situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the trait, fostering open dialogue and cooperation.
      positive: 1.2,
      # Baseline represents standard diplomatic engagement without specific external influence.
      neutral: 1.0,
      # Negative interactions challenge diplomacy, requiring increased effort to maintain balance.
      negative: 0.8,
      # During conflict, the trait focuses on de-escalation and finding common ground.
      conflict: 0.7
    },
    cultural_context: %{
      # Multicultural settings enhance diplomatic skills due to diverse perspectives.
      multicultural: 1.3,
      # Baseline for homogeneous settings where fewer cultural differences exist.
      homogeneous: 1.0,
      # Unfamiliar cultures require adaptability and sensitivity.
      unfamiliar: 0.9,
      # Hostile environments test diplomatic resilience and strategic acumen.
      hostile: 0.6
    },
    power_dynamics: %{
      # Balanced power dynamics promote equitable dialogue and negotiation.
      balanced: 1.2,
      # Hierarchical structures require careful navigation and respect for authority.
      hierarchical: 0.9,
      # Oppressive dynamics demand strategic compromise and advocacy.
      oppressive: 0.7,
      # Collaborative settings amplify diplomatic efforts and collective problem-solving.
      collaborative: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :diplomacy,
    base_strength: 70,
    description: """
    The Diplomacy trait embodies the art of strategic communication and conflict resolution. It enables individuals to engage thoughtfully with diverse perspectives, fostering mutual understanding and cooperation. This trait influences negotiation tactics, empathetic listening, and the ability to maintain relationships even under pressure.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Collaboration,
      PrismaticTraits.Behavioral.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Aggression,
      PrismaticTraits.Social.Isolation,
      PrismaticTraits.Behavioral.Inflexibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :negotiation_skills,
      :conflict_resolution,
      :empathetic_listening,
      :strategic_communication,
      :relationship_management
    ],
    prompt_instructions: """
    Express diplomacy with a focus on achieving mutual understanding and harmony.

    Specifically:
    - Use a calm and composed tone, emphasizing clarity and respect
    - Choose words that are inclusive and considerate, avoiding inflammatory language
    - Frame discussions from a perspective of common interests and shared goals
    - Express emotions in a measured way, maintaining balance and empathy
    - Approach interactions with a mindset of cooperation and problem-solving
    """,
    state: [
      negotiation_skills: 0.8,
      conflict_resolution: 0.75,
      empathetic_listening: 0.85,
      strategic_communication: 0.8,
      relationship_management: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_negotiation}) do
    # A successful negotiation enhances diplomatic traits, boosting confidence and skills.
    %__MODULE__{
      state
      | negotiation_skills: min(1.0, state.negotiation_skills + 0.1),
        relationship_management: min(1.0, state.relationship_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :cultural_conflict}) do
    # Exposure to cultural conflict requires adaptation, testing and refining diplomatic skills.
    %__MODULE__{
      state
      | empathetic_listening: max(0.5, state.empathetic_listening - 0.1),
        strategic_communication: max(0.5, state.strategic_communication - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :power_struggle}) do
    # Power struggles challenge diplomacy, necessitating strategic thinking and resilience.
    %__MODULE__{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.2),
        strategic_communication: min(1.0, state.strategic_communication + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_project}) do
    # Collaborative projects enhance diplomacy through shared goals and mutual support.
    %__MODULE__{
      state
      | negotiation_skills: min(1.0, state.negotiation_skills + 0.1),
        empathetic_listening: min(1.0, state.empathetic_listening + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    negotiation_skills = Map.get(state, :negotiation_skills, 0.8)
    empathetic_listening = Map.get(state, :empathetic_listening, 0.85)

    """
    Cultivate diplomacy by focusing on achieving mutual understanding and cooperation.

    Specifically:
    - Employ negotiation tactics that emphasize fairness and win-win outcomes
    - Listen actively with empathy to understand diverse perspectives and concerns
    - Use strategic communication to articulate ideas clearly and build consensus
    - Maintain a balanced emotional expression, fostering trust and rapport
    - Approach conflicts with a mindset of resolution and positive engagement
    """
  end
end
