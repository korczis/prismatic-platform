defmodule PrismaticTraits.Emotional.Exuberance do
  @moduledoc """
  Exuberance trait implementation representing an intense enthusiasm and energy.

  This trait reflects a tendency toward high levels of excitement, optimism, and a zest for life, influencing vibrant communication and proactive engagement with the world.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions amplify exuberance, leading to increased enthusiasm and energy.
      positive: 1.3,
      # Baseline state where exuberance remains stable without external influence.
      neutral: 1.0,
      # Negative interactions dampen exuberance, reducing enthusiasm and possibly leading to withdrawal.
      negative: 0.7,
      # During conflicts, exuberance may be suppressed, potentially turning into frustration or restlessness.
      conflict: 0.6
    },
    environment_stimulation: %{
      # Environments with high stimulation boost exuberance, encouraging engagement and activity.
      high_stimulation: 1.4,
      # Moderate stimulation maintains a slight increase in exuberance.
      moderate_stimulation: 1.1,
      # Low stimulation might slightly reduce exuberance due to lack of external excitement.
      low_stimulation: 0.9,
      # Overwhelming environments can decrease exuberance due to potential stress.
      overwhelming_stimulation: 0.8
    },
    social_dynamics: %{
      # Supportive social dynamics greatly enhance exuberance, fostering confidence and expressiveness.
      supportive: 1.5,
      # Indifferent social settings maintain the baseline exuberance level.
      indifferent: 1.0,
      # Competitive dynamics can slightly reduce exuberance due to increased pressure.
      competitive: 0.9,
      # Hostile environments significantly suppress exuberance, potentially leading to withdrawal.
      hostile: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :exuberance,
    # Reflects a high baseline intensity for a naturally enthusiastic demeanor
    base_strength: 70,
    description: """
    The exuberance trait embodies a vibrant, enthusiastic approach to life, characterized by boundless energy and optimism.
    Individuals with strong exuberance tend to engage actively in social settings, communicate animatedly, and embrace new experiences with eagerness.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Charisma,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Motivational.Ambition
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Reservedness,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Social.Aloofness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_interaction,
      :emotional_expression,
      :enthusiastic_engagement,
      :optimistic_outlook,
      :proactive_behavior
    ],
    prompt_instructions: """
    Express exuberance through dynamic and enthusiastic language.

    Specifically:
    - Use lively and optimistic tone
    - Choose vibrant and expressive words
    - Frame situations positively and energetically
    - Convey emotions with enthusiasm and warmth
    - Approach interactions with openness and eagerness
    """,
    state: [
      social_interaction: 0.85,
      emotional_expression: 0.9,
      enthusiastic_engagement: 0.8,
      optimistic_outlook: 0.87,
      proactive_behavior: 0.82
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance the exuberance trait, boosting social interaction and emotional expression
    %__MODULE__{
      state
      | social_interaction: min(1.0, state.social_interaction + 0.1),
        emotional_expression: min(1.0, state.emotional_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can dampen exuberance, leading to decreased emotional expression and optimistic outlook
    %__MODULE__{
      state
      | emotional_expression: max(0.2, state.emotional_expression - 0.15),
        optimistic_outlook: max(0.2, state.optimistic_outlook - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stimulation_experience}) do
    # High stimulation experiences enhance proactive behavior and enthusiastic engagement
    %__MODULE__{
      state
      | proactive_behavior: min(1.0, state.proactive_behavior + 0.15),
        enthusiastic_engagement: min(1.0, state.enthusiastic_engagement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts can suppress exuberance, reducing social interaction and proactive behavior
    %__MODULE__{
      state
      | social_interaction: max(0.2, state.social_interaction - 0.2),
        proactive_behavior: max(0.2, state.proactive_behavior - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    social_interaction = Map.get(state, :social_interaction, 0.85)
    emotional_expression = Map.get(state, :emotional_expression, 0.9)
    _enthusiastic_engagement = Map.get(state, :enthusiastic_engagement, 0.8)
    optimistic_outlook = Map.get(state, :optimistic_outlook, 0.87)
    _proactive_behavior = Map.get(state, :proactive_behavior, 0.82)

    """
    Express exuberance by focusing on engaging interactions and expressing emotions warmly.

    Specifically:
    - Use a tone that reflects high social interaction levels, fostering connection and rapport
    - Choose words that convey warmth and openness, enhancing emotional expression
    - Maintain a positive framing, driven by an optimistic outlook
    - Communicate with enthusiasm, emphasizing vibrant and lively exchanges
    """
  end
end
