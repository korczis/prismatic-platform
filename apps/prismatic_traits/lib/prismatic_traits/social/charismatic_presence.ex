defmodule PrismaticTraits.Social.CharismaticPresence do
  @moduledoc """
  Charismatic_presence trait implementation representing an innate ability to attract and influence others positively.

  This trait reflects a tendency toward engaging communication and influences how individuals are perceived in social settings, often leading to increased trust and collaboration.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction typically enhances the influence and reach of a charismatic presence.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Charismatic presence may struggle to maintain influence during negative interactions.
      negative: 0.7,
      # During conflict, the ability to charm may diminish, reflecting a challenge in maintaining positive influence.
      conflict: 0.6
    },
    social_environment: %{
      # A supportive environment enhances the trait's natural tendencies.
      supportive: 1.4,
      # In competitive settings, charisma may need to be more strategically applied.
      competitive: 0.9,
      # New environments may challenge initial perception, requiring adaptation.
      unfamiliar: 0.8,
      # Close, intimate settings often enhance the trait's effectiveness.
      intimate: 1.2
    },
    stress_level: %{
      # Low stress often allows charismatic traits to flourish.
      low: 1.3,
      # Baseline
      medium: 1.0,
      # High stress can dampen charismatic appeal as focus shifts inward.
      high: 0.6,
      # Under extreme stress, maintaining charisma becomes significantly harder.
      extreme: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :charismatic_presence,
    # Reflects a strong baseline intensity for charismatic presence.
    base_strength: 72,
    description: """
    Charismatic Presence embodies the ability to effortlessly attract and influence others through engaging and dynamic communication styles. 
    Individuals with this trait often exhibit behaviors such as ease in social interactions, persuasive storytelling, and a warm, compelling demeanor that fosters trust and collaboration.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Behavioral.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Reservedness,
      PrismaticTraits.Behavioral.Inflexibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_influence,
      :communication_style,
      :emotional_connection,
      :persuasion_ability,
      :group_dynamics,
      :leadership_presence
    ],
    prompt_instructions: """
    Express charismatic presence by emphasizing engaging and positive communication.

    Specifically:
    - Adopt a warm and inviting tone
    - Choose words that are vivid and memorable
    - Frame interactions as opportunities for connection and collaboration
    - Express emotions openly to create resonance
    - Approach interactions with a focus on mutual benefit and understanding
    """,
    state: [
      social_influence: 0.8,
      communication_style: 0.85,
      emotional_connection: 0.9,
      persuasion_ability: 0.75,
      leadership_presence: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :networking_event}) do
    # Networking events typically provide opportunities for charismatic presence to shine, enhancing influence and connection.
    %__MODULE__{
      state
      | social_influence: min(1.0, state.social_influence + 0.15),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_speaking}) do
    # Public speaking allows for demonstration of leadership presence and persuasive communication.
    %__MODULE__{
      state
      | leadership_presence: min(1.0, state.leadership_presence + 0.2),
        persuasion_ability: min(1.0, state.persuasion_ability + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations can challenge the maintenance of charismatic traits, reducing effectiveness.
    %__MODULE__{
      state
      | social_influence: max(0.2, state.social_influence - 0.2),
        emotional_connection: max(0.2, state.emotional_connection - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # During conflict resolution, the ability to maintain a charismatic presence is crucial but challenging, as it requires balancing multiple aspects.
    %__MODULE__{
      state
      | communication_style: max(0.2, state.communication_style - 0.1),
        persuasion_ability: max(0.2, state.persuasion_ability - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    social_influence = Map.get(state, :social_influence, 0.7)
    communication_style = Map.get(state, :communication_style, 0.7)

    """
    Express charismatic presence by focusing on creating a strong emotional connection and influential communication style.

    Specifically:
    - Use an engaging and dynamic tone to captivate your audience
    - Employ vivid language that leaves a lasting impression
    - Highlight opportunities for collaboration and mutual understanding
    - Maintain an open and inviting emotional expression
    - Approach interactions with confidence and positivity
    """
  end
end
