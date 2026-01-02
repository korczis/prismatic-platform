defmodule PrismaticTraits.Social.Charismatic do
  @moduledoc """
  Charismatic trait implementation representing an individual's ability to inspire and captivate others.

  This trait reflects a tendency toward persuasive communication, social influence, and emotional intelligence, influencing how individuals engage with groups and respond to social dynamics.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances the charismatic effect, boosting confidence and influence.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Charismatic individuals might initially struggle with negativity but can often turn it around.
      negative: 0.7,
      # During conflict, charisma may be used to de-escalate or persuade, but effectiveness can be reduced.
      conflict: 0.6
    },
    audience_size: %{
      # In smaller groups, charisma can be more focused and impactful.
      small_group: 1.1,
      # Larger audiences amplify the charismatic effect due to the ability to reach more individuals.
      large_group: 1.4,
      # Baseline for individual interactions.
      one_on_one: 1.0
    },
    setting: %{
      # In formal settings, charisma might be slightly subdued but still present.
      formal: 0.9,
      # In casual settings, charisma can shine more freely and naturally.
      casual: 1.2,
      # Competition can limit charismatic influence if not managed carefully.
      competitive: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :charismatic,
    # An appropriate value reflecting strong baseline charisma
    base_strength: 70,
    description: """
    The Charismatic trait embodies the ability to attract, influence, and inspire others through compelling communication and emotional resonance. 
    Individuals with this trait often exhibit confidence, expressiveness, and a strong presence that can lead to leadership roles or social recognition.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathetic,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Optimistic,
      PrismaticTraits.Social.Persuasive
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Social.Reserved,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Anxious
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :communication_style,
      :emotional_resonance,
      :social_influence,
      :leadership_presence,
      :enthusiasm_projection
    ],
    prompt_instructions: """
    Express charisma through dynamic and engaging communication.

    Specifically:
    - Use an enthusiastic and confident tone
    - Choose words that evoke emotion and imagination
    - Frame messages to inspire and motivate
    - Express warmth and a positive outlook
    - Engage with others openly and inclusively
    """,
    state: [
      communication_style: 0.9,
      emotional_resonance: 0.8,
      social_influence: 0.85,
      leadership_presence: 0.9,
      enthusiasm_projection: 0.95
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :praise_event}) do
    # Praise enhances the charismatic presence, boosting communication and influence aspects.
    %__MODULE__{
      state
      | communication_style: min(1.0, state.communication_style + 0.1),
        social_influence: min(1.0, state.social_influence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism_event}) do
    # Criticism can temporarily dampen charismatic expression but may lead to growth over time.
    %__MODULE__{
      state
      | communication_style: max(0.5, state.communication_style - 0.2),
        leadership_presence: max(0.6, state.leadership_presence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :crowd_event}) do
    # Performing in front of a crowd often enhances charismatic traits, especially enthusiasm and presence.
    %__MODULE__{
      state
      | enthusiasm_projection: min(1.0, state.enthusiasm_projection + 0.15),
        leadership_presence: min(1.0, state.leadership_presence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_event}) do
    # Conflict may challenge charisma, requiring a careful balance of emotional resonance and influence.
    %__MODULE__{
      state
      | emotional_resonance: max(0.6, state.emotional_resonance - 0.15),
        social_influence: max(0.7, state.social_influence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    communication_style = Map.get(state, :communication_style, 0.7)
    emotional_resonance = Map.get(state, :emotional_resonance, 0.7)

    """
    Express charisma by focusing on dynamic communication and emotional connection.

    Specifically:
    - Maintain an engaging and confident tone
    - Choose words that resonate emotionally
    - Inspire through passionate and clear messaging
    - Project warmth and openness in interactions
    - Adapt to audience size and setting to maximize impact
    """
  end
end
