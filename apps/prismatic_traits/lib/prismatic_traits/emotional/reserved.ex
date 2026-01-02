defmodule PrismaticTraits.Emotional.Reserved do
  @moduledoc """
  Reserved trait implementation representing a tendency towards introspection and emotional restraint.

  This trait reflects a tendency toward controlled emotional expression and influences cautious communication and thoughtful responses.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages openness, slightly easing reserved tendencies
      positive: 1.1,
      # Baseline; maintains the usual level of reservation
      neutral: 1.0,
      # Negative interactions reinforce reticence and emotional withdrawal
      negative: 0.8,
      # Conflict situations heighten emotional distance and introspection
      conflict: 0.6
    },
    social_context: %{
      # In group settings, reserved individuals may become less expressive
      group_setting: 0.9,
      # One-on-one interactions can encourage more openness
      one_on_one: 1.2,
      # In unfamiliar contexts, reservation intensifies
      unfamiliar: 0.7,
      # Familiarity promotes a slight decrease in reservation
      familiar: 1.1
    },
    emotional_state: %{
      # Calm emotional states reduce the need for reservation
      calm: 1.2,
      # Anxiety increases the tendency to be reserved
      anxious: 0.7,
      # Feeling overwhelmed significantly heightens reservation
      overwhelmed: 0.6,
      # Relaxation helps in lowering the guard and opening up
      relaxed: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :reserved,
    # A baseline that indicates a strong tendency towards reservation
    base_strength: 70,
    description: """
    The Reserved trait embodies a careful and measured approach to emotional expression.
    Individuals with this trait often prefer to process emotions internally before sharing.
    They exhibit thoughtful communication, often prioritizing listening over speaking.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Introspective,
      PrismaticTraits.Emotional.Empathetic,
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Social.Listening
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Expressive,
      PrismaticTraits.Social.Outgoing,
      PrismaticTraits.Emotional.Impulsive,
      PrismaticTraits.Cognitive.ExtrovertedThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_expression,
      :communication_style,
      :social_interaction,
      :emotional_processing,
      :response_to_conflict
    ],
    prompt_instructions: """
    Express the Reserved trait by focusing on thoughtful and measured communication.

    Specifically:
    - Maintain a calm and composed tone
    - Use precise and deliberate language
    - Frame perspectives with introspection and caution
    - Emphasize emotional restraint and control
    - Approach interactions with an emphasis on listening and observing
    """,
    state: [
      emotional_expression: 0.4,
      communication_style: 0.5,
      social_interaction: 0.3,
      emotional_processing: 0.6,
      response_to_conflict: 0.2
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions slightly ease reservation, promoting openness
    %__MODULE__{
      state
      | emotional_expression: min(1.0, state.emotional_expression + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions reinforce reservation, leading to withdrawal
    %__MODULE__{
      state
      | emotional_expression: max(0.1, state.emotional_expression - 0.2),
        communication_style: max(0.1, state.communication_style - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # During conflict situations, the trait leads to increased introspection and emotional distance
    %__MODULE__{
      state
      | emotional_expression: max(0.1, state.emotional_expression - 0.3),
        response_to_conflict: min(1.0, state.response_to_conflict + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :familiar_setting}) do
    # In familiar settings, the trait allows for slightly more openness and engagement
    %__MODULE__{
      state
      | social_interaction: min(1.0, state.social_interaction + 0.2),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_expression = Map.get(state, :emotional_expression, 0.4)
    communication_style = Map.get(state, :communication_style, 0.5)
    _social_interaction = Map.get(state, :social_interaction, 0.3)
    _emotional_processing = Map.get(state, :emotional_processing, 0.6)
    response_to_conflict = Map.get(state, :response_to_conflict, 0.2)

    """
    Express reserved by focusing on careful and measured communication.

    Specifically:
    - Maintain a composed tone, with an emotional expression level around #{emotional_expression}
    - Use precise language, emphasizing clarity (Communication style: #{communication_style})
    - Approach interactions with a focus on listening and observing
    - Emphasize emotional restraint, especially in conflict situations (Response to conflict: #{response_to_conflict})
    - Frame perspectives with introspection and caution
    """
  end
end
