defmodule PrismaticTraits.Social.Diplomatic do
  @moduledoc """
  Diplomatic trait implementation representing a tendency to foster harmonious relationships and resolve conflicts through negotiation and tactful communication.

  This trait reflects a tendency toward collaboration and empathy and influences behaviors such as mediation, compromise, and relationship-building.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction means the diplomat is in their element, enhancing their ability to manage relationships.
      positive: 1.2,
      # Baseline interaction where the diplomat maintains stability without additional influence.
      neutral: 1.0,
      # In negative interactions, the diplomat may struggle to maintain their usual level of poise and tact.
      negative: 0.8,
      # During conflict, the diplomatic trait is heavily tested, potentially leading to reduced effectiveness.
      conflict: 0.7
    },
    social_environment: %{
      # A collaborative environment enhances the diplomat's ability to facilitate cooperation.
      collaborative: 1.3,
      # In competitive settings, the diplomat may find it challenging to balance interests.
      competitive: 0.9,
      # Hostile environments are detrimental to the diplomat's capacity to mediate and may reduce their influence.
      hostile: 0.6,
      # Supportive environments allow diplomats to thrive and amplify their positive influence.
      supportive: 1.4
    },
    communication_clarity: %{
      # Clear communication enhances the diplomat's ability to convey ideas and resolve misunderstandings.
      clear: 1.5,
      # Ambiguity is challenging but manageable, maintaining baseline effectiveness.
      ambiguous: 1.0,
      # Misleading communication can severely hamper diplomatic efforts, as it leads to distrust.
      misleading: 0.7,
      # Transparency boosts the diplomat's credibility and ability to negotiate successfully.
      transparent: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :diplomatic,
    # Reflects a strong baseline intensity for diplomatic skills
    base_strength: 70,
    description: """
    The diplomatic trait embodies the ability to mediate and resolve conflicts through empathy and effective communication.
    Individuals with this trait are skilled negotiators, often seeking common ground and fostering collaboration.
    This trait influences behaviors such as active listening, tactful persuasion, and the ability to maintain composure in tense situations.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.EmpatheticThinking,
      PrismaticTraits.Social.Collaborative,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Social.Aggressive,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Emotional.Volatile
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :relationship_building,
      :negotiation_skill,
      :tactful_communication,
      :empathy
    ],
    prompt_instructions: """
    Express the diplomatic trait by prioritizing harmony and understanding in interactions.

    Specifically:
    - Use a calm and composed tone, avoiding confrontational language
    - Choose words that emphasize common goals and mutual benefits
    - Frame discussions from a perspective of collaboration and shared interests
    - Express emotions with control, focusing on empathy and understanding
    - Approach interactions with a mindset of mediation and compromise
    """,
    state: [
      conflict_resolution: 0.75,
      relationship_building: 0.8,
      negotiation_skill: 0.7,
      tactful_communication: 0.85,
      empathy: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_negotiation}) do
    # A successful negotiation enhances the diplomat's skills, boosting their confidence and effectiveness
    %__MODULE__{
      state
      | negotiation_skill: min(1.0, state.negotiation_skill + 0.1),
        relationship_building: min(1.0, state.relationship_building + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_escalation}) do
    # Conflict escalation challenges the diplomat, potentially reducing their effectiveness in resolving issues
    %__MODULE__{
      state
      | conflict_resolution: max(0.3, state.conflict_resolution - 0.2),
        tactful_communication: max(0.4, state.tactful_communication - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback bolsters the diplomat's confidence and motivation to maintain harmonious interactions
    %__MODULE__{
      state
      | empathy: min(1.0, state.empathy + 0.1),
        tactful_communication: min(1.0, state.tactful_communication + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :miscommunication}) do
    # Miscommunication can hinder the diplomat's ability to convey ideas effectively, leading to potential setbacks
    %__MODULE__{
      state
      | tactful_communication: max(0.5, state.tactful_communication - 0.1),
        negotiation_skill: max(0.6, state.negotiation_skill - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    conflict_resolution = Map.get(state, :conflict_resolution, 0.75)
    relationship_building = Map.get(state, :relationship_building, 0.8)
    _negotiation_skill = Map.get(state, :negotiation_skill, 0.7)
    _tactful_communication = Map.get(state, :tactful_communication, 0.85)
    empathy = Map.get(state, :empathy, 0.9)

    """
    Express diplomatic qualities by focusing on empathy and collaborative solutions.

    Specifically:
    - Maintain a calm demeanor and seek to understand others' perspectives
    - Highlight shared goals and mutual benefits in discussions
    - Foster an environment of trust and openness to facilitate relationship building
    - Use empathetic language to connect with others and diffuse tensions
    - Approach every interaction as an opportunity to mediate and harmonize differing views
    """
  end
end
