defmodule PrismaticTraits.Social.Inhibition do
  @moduledoc """
  Inhibition trait implementation representing a tendency to restrain one's impulses and reactions in social contexts.

  This trait reflects a tendency toward cautious interaction, introspection, and careful communication and influences how individuals respond to social stimuli, often prioritizing thoughtfulness over spontaneity.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, inhibition may decrease slightly as comfort grows
      positive: 1.2,
      # Baseline - typical interactions that neither increase nor decrease inhibition
      neutral: 1.0,
      # Negative interactions increase inhibition as caution and withdrawal tendencies rise
      negative: 0.8,
      # During conflict, inhibition can significantly increase, leading to greater restraint
      conflict: 0.7
    },
    group_size: %{
      # In small groups, inhibition remains at baseline, with manageable social dynamics
      small: 1.0,
      # In medium-sized groups, slight increase in inhibition due to increased social complexity
      medium: 0.9,
      # In large groups, inhibition increases as the individual may feel overwhelmed
      large: 0.7,
      # In public settings, inhibition is heightened as individuals restrain themselves
      public: 0.6
    },
    familiarity_level: %{
      # Familiar settings reduce inhibition as comfort and security are higher
      familiar: 1.0,
      # New acquaintances may slightly increase inhibition due to unfamiliarity
      new_acquaintance: 0.9,
      # Interaction with strangers increases inhibition as unpredictability rises
      stranger: 0.8,
      # Authority figures further increase inhibition due to perceived social pressure
      authority: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :inhibition,
    base_strength: 70,
    description: """
    Social Inhibition represents a propensity to be reserved and cautious in social situations.
    Individuals with this trait often prefer to observe before participating, carefully considering their words and actions.
    This trait influences behaviors such as pausing before speaking, avoiding large groups, and preferring familiar settings.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.ReflectiveThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Patience
    ],
    opposing_traits: [
      PrismaticTraits.Social.Extroversion,
      PrismaticTraits.Behavioral.Impulsivity,
      PrismaticTraits.Cognitive.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_interaction,
      :communication_style,
      :emotional_expression,
      :decision_making,
      :self_perception
    ],
    prompt_instructions: """
    Express inhibition through careful and deliberate communication.

    Specifically:
    - Maintain a cautious and thoughtful tone
    - Use precise and measured language
    - Approach interactions with a reflective and considerate perspective
    - Express emotions subtly and with restraint
    - Engage in interactions with a focus on harmony and understanding
    """,
    state: [
      social_interaction: 0.6,
      communication_style: 0.7,
      emotional_expression: 0.5,
      decision_making: 0.8,
      self_perception: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback can reduce inhibition, encouraging more open expression
    %__MODULE__{
      state
      | social_interaction: min(1.0, state.social_interaction + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback increases inhibition, leading to greater social caution
    %__MODULE__{
      state
      | social_interaction: max(0.2, state.social_interaction - 0.2),
        communication_style: max(0.2, state.communication_style - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :large_group_exposure}) do
    # Exposure to large groups can heighten inhibition due to increased social complexity
    %__MODULE__{
      state
      | social_interaction: max(0.2, state.social_interaction - 0.3),
        self_perception: max(0.2, state.self_perception - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :authority_interaction}) do
    # Interaction with authority figures tends to increase inhibition due to perceived pressure
    %__MODULE__{
      state
      | communication_style: max(0.2, state.communication_style - 0.2),
        decision_making: max(0.2, state.decision_making - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    social_interaction = Map.get(state, :social_interaction, 0.6)
    communication_style = Map.get(state, :communication_style, 0.7)

    """
    Express inhibition by focusing on thoughtful and measured social engagement.

    Specifically:
    - Approach interactions with careful consideration
    - Use language that is precise and deliberate
    - Maintain a reflective and composed communication style
    - Modulate emotional expression to align with social context
    - Prioritize harmonious and respectful interactions
    """
  end
end
