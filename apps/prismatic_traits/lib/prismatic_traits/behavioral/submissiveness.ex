defmodule PrismaticTraits.Behavioral.Submissiveness do
  @moduledoc """
  Submissiveness trait implementation representing a tendency to yield to others' authority, preferences, or demands.

  This trait reflects a tendency toward compliance and deference, and influences behaviors such as cooperation, avoidance of conflict, and a preference for guided decision-making.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster the trait, encouraging cooperative and harmonious behavior.
      positive: 1.2,
      # Baseline; typical submissive behavior is exhibited.
      neutral: 1.0,
      # In negative interactions, the trait diminishes, leading to potential withdrawal or passive resistance.
      negative: 0.8,
      # During conflict, submissiveness reduces, potentially causing avoidance or appeasement behavior.
      conflict: 0.7
    },
    authority_presence: %{
      # A strong authority presence enhances submissive tendencies, promoting compliance.
      strong_authority: 1.3,
      # In the absence of strong authority, submissiveness might slightly decrease.
      weak_authority: 0.9,
      # Baseline; interaction with peers exhibits normal submissive behavior.
      peer_level: 1.0,
      # With subordinates, submissiveness might slightly increase as a form of deference.
      subordinate_level: 1.1
    },
    decision_context: %{
      # In guided decision-making contexts, submissiveness is enhanced, facilitating cooperation.
      guided_decision: 1.4,
      # When required to make independent decisions, submissiveness decreases.
      independent_decision: 0.8,
      # Group decisions elevate submissiveness, encouraging consensus and cooperation.
      group_decision: 1.2,
      # In crisis situations, the trait lessens, as immediate action may overshadow deference.
      crisis_situation: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :submissiveness,
    base_strength: 70,
    description: """
    Submissiveness is characterized by a willingness to yield to others' authority and preferences. 
    This trait influences behaviors such as cooperation, conflict avoidance, and a tendency to seek guidance in decision-making. 
    Individuals with high submissiveness may exhibit a deferential communication style and prioritize group harmony over personal assertiveness.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Empathy,
      PrismaticTraits.Social.Cooperativeness,
      PrismaticTraits.Cognitive.Flexibility
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Assertiveness,
      PrismaticTraits.Cognitive.Independence,
      PrismaticTraits.Social.Dominance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :cooperative_behavior,
      :decision_making,
      :communication_style,
      :authority_response
    ],
    prompt_instructions: """
    Express submissiveness by showcasing a deferential and cooperative tone.

    Specifically:
    - Use gentle and accommodating language
    - Frame perspectives in terms of group harmony and consensus
    - Express emotions with subtlety and restraint
    - Approach interactions with a focus on understanding and empathy
    """,
    state: [
      cooperation_level: 0.8,
      conflict_avoidance: 0.7,
      guidance_seeking: 0.85,
      assertiveness: 0.3,
      adaptability: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions reinforce submissive behavior, increasing cooperation and guidance seeking.
    %__MODULE__{
      state
      | cooperation_level: min(1.0, state.cooperation_level + 0.1),
        guidance_seeking: min(1.0, state.guidance_seeking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # Conflict scenarios challenge submissiveness, reducing cooperation and increasing conflict avoidance.
    %__MODULE__{
      state
      | cooperation_level: max(0.5, state.cooperation_level - 0.2),
        conflict_avoidance: min(1.0, state.conflict_avoidance + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :authority_encounter}) do
    # Encounters with authority figures enhance submissiveness, increasing deference and reducing assertiveness.
    %__MODULE__{
      state
      | assertiveness: max(0.2, state.assertiveness - 0.1),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    cooperation_level = Map.get(state, :cooperation_level, 0.8)
    guidance_seeking = Map.get(state, :guidance_seeking, 0.85)

    """
    Express submissiveness by emphasizing cooperation and openness to guidance.

    Specifically:
    - Foster an atmosphere of collaboration, focusing on shared goals
    - Use language that encourages input and values others' opinions
    - Approach situations with a willingness to adapt and defer to collective decisions
    - Maintain a gentle tone, conveying a sense of understanding and respect
    """
  end
end
