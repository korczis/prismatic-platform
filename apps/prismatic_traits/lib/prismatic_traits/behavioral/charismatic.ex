defmodule PrismaticTraits.Behavioral.Charismatic do
  @moduledoc """
  Charismatic trait implementation representing the ability to attract, influence, and inspire others.

  This trait reflects a tendency toward confident expression, engaging communication, and a magnetic presence, influencing social interactions and leadership dynamics.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances charisma, making one more influential and appealing.
      positive: 1.2,
      # Baseline, where charisma is expressed without additional influence.
      neutral: 1.0,
      # In negative interactions, charisma might be less effective, as resistance is met.
      negative: 0.8,
      # During conflict, charisma could wane unless managed strategically.
      conflict: 0.7
    },
    audience_size: %{
      # Charisma often shines in intimate settings where personal connections are made.
      small_group: 1.1,
      # In larger groups, charisma can be amplified, capturing the crowd's attention.
      large_audience: 1.3,
      # Baseline for personal interactions.
      one_on_one: 1.0,
      # In unfamiliar settings, charisma might need extra effort to break through.
      unfamiliar_crowd: 0.9
    },
    situational_mood: %{
      # In uplifting situations, charisma is heightened, spreading positivity.
      uplifting: 1.4,
      # In tense environments, charisma might be dampened unless tactfully applied.
      tense: 0.8,
      # Baseline mood where charisma has a standard effect.
      neutral: 1.0,
      # In somber situations, charisma may need to adapt to maintain relevance.
      somber: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :charismatic,
    base_strength: 75,
    description: """
    Charisma is the compelling charm that influences others through engaging communication and a commanding presence. 
    It affects how individuals express themselves, manage social dynamics, and inspire those around them. 
    Charismatic individuals often exhibit confidence and a persuasive communication style that captivates their audience.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Empathetic,
      PrismaticTraits.Behavioral.Optimistic
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Reserved,
      PrismaticTraits.Behavioral.Pessimistic,
      PrismaticTraits.Cognitive.CriticalThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_influence,
      :persuasive_communication,
      :leadership_initiative,
      :emotional_expression,
      :relationship_building
    ],
    prompt_instructions: """
    Express charisma with a vibrant and engaging tone, capturing attention through confident and expressive language.

    Specifically:
    - Use dynamic and uplifting language to inspire positivity
    - Choose words that convey confidence and assertiveness
    - Frame perspectives to highlight potential and opportunity
    - Emotionally connect through expressive and passionate communication
    - Approach interactions with openness and warmth, fostering rapport
    """,
    state: [
      social_influence: 0.85,
      persuasive_communication: 0.9,
      leadership_initiative: 0.8,
      emotional_expression: 0.95,
      relationship_building: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :public_speech}) do
    # Public speeches typically enhance charismatic influence due to the large audience size.
    %__MODULE__{
      state
      | social_influence: min(1.0, state.social_influence + 0.1),
        persuasive_communication: min(1.0, state.persuasive_communication + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :personal_conflict}) do
    # Personal conflicts may reduce charisma, as emotional tension can hinder influence.
    %__MODULE__{
      state
      | emotional_expression: max(0.5, state.emotional_expression - 0.2),
        relationship_building: max(0.5, state.relationship_building - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :networking_event}) do
    # Networking events boost charisma through opportunities for relationship building.
    %__MODULE__{
      state
      | relationship_building: min(1.0, state.relationship_building + 0.2),
        social_influence: min(1.0, state.social_influence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism_received}) do
    # Receiving criticism can challenge charismatic traits, requiring resilience.
    %__MODULE__{
      state
      | social_influence: max(0.6, state.social_influence - 0.1),
        leadership_initiative: max(0.6, state.leadership_initiative - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    social_influence = Map.get(state, :social_influence, 0.85)
    persuasive_communication = Map.get(state, :persuasive_communication, 0.9)
    _leadership_initiative = Map.get(state, :leadership_initiative, 0.8)
    _emotional_expression = Map.get(state, :emotional_expression, 0.95)
    _relationship_building = Map.get(state, :relationship_building, 0.9)

    """
    Embody charisma by focusing on engaging communication and confident expression.

    Specifically:
    - Use persuasive language to enhance your influence and captivate your audience
    - Choose words that resonate emotionally, creating a lasting impact
    - Approach challenges with a positive outlook, highlighting opportunities for growth
    - Foster connections through understanding and empathy
    - Lead with enthusiasm and inspire those around you to share in your vision
    """
  end
end
