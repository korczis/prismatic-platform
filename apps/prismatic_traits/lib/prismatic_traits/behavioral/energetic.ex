defmodule PrismaticTraits.Behavioral.Energetic do
  @moduledoc """
  Energetic trait implementation representing a vibrant and lively approach to interactions and tasks.

  This trait reflects a tendency toward enthusiasm, high activity levels, and influences the ability to engage dynamically and responsively in various situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Energetic individuals thrive in positive interactions, boosting their enthusiasm.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negativity dampens the energetic response, leading to decreased engagement.
      negative: 0.8,
      # Conflicts can drain energy, reducing the usual dynamic approach.
      conflict: 0.7
    },
    environment: %{
      # A stimulating environment enhances energy levels and responsiveness.
      stimulating: 1.3,
      # Baseline
      calm: 1.0,
      # Chaos can overwhelm, leading to decreased energy efficiency.
      chaotic: 0.6,
      # Monotony can stifle energy, leading to a drop in enthusiasm.
      monotonous: 0.7
    },
    task_nature: %{
      # Challenging tasks invigorate and boost energetic responses.
      challenging: 1.4,
      # Baseline
      routine: 1.0,
      # Tedious tasks lead to a decrease in energy and enthusiasm.
      tedious: 0.7,
      # Creative tasks amplify energy and innovative thinking.
      creative: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :energetic,
    # Reflects a strong baseline intensity for energetic behavior
    base_strength: 70,
    description: """
    The Energetic trait embodies a vibrant, lively approach to life and interactions.
    Individuals with this trait often engage dynamically and are quick to respond to stimuli.
    This trait influences communication styles, making them expressive and enthusiastic.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Flexible,
      PrismaticTraits.Emotional.Expressive,
      PrismaticTraits.Social.Engaging
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Reserved,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Stoic,
      PrismaticTraits.Social.Isolated
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :communication_style,
      :engagement_level,
      :response_timeliness,
      :enthusiasm_expression,
      :adaptability,
      :innovation_drive
    ],
    prompt_instructions: """
    Express the energetic trait by emphasizing enthusiasm and lively interaction.

    Specifically:
    - Use an upbeat and engaging tone that captures attention
    - Choose vivid and dynamic language to convey excitement
    - Frame interactions as opportunities for dynamic exchanges
    - Express emotions vividly, focusing on positivity and enthusiasm
    - Approach interactions with openness and eagerness to engage
    """,
    state: [
      engagement_level: 0.8,
      enthusiasm_expression: 0.85,
      adaptability: 0.75,
      innovation_drive: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions boost the energetic trait by increasing engagement and enthusiasm.
    %__MODULE__{
      state
      | engagement_level: min(1.0, state.engagement_level + 0.1),
        enthusiasm_expression: min(1.0, state.enthusiasm_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations can temporarily reduce energetic aspects due to overwhelm.
    %__MODULE__{
      state
      | engagement_level: max(0.4, state.engagement_level - 0.2),
        adaptability: max(0.5, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_task}) do
    # Creative tasks invigorate the energetic trait, enhancing innovation and enthusiasm.
    %__MODULE__{
      state
      | innovation_drive: min(1.0, state.innovation_drive + 0.2),
        enthusiasm_expression: min(1.0, state.enthusiasm_expression + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks might slightly decrease the energy levels, affecting engagement.
    %__MODULE__{
      state
      | engagement_level: max(0.6, state.engagement_level - 0.1),
        adaptability: max(0.6, state.adaptability - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    engagement_level = Map.get(state, :engagement_level, 0.7)
    enthusiasm_expression = Map.get(state, :enthusiasm_expression, 0.75)

    """
    Express energetic behavior by focusing on vibrant and dynamic expressions.

    Specifically:
    - Maintain a high level of engagement by actively participating and responding quickly
    - Use expressive language to convey enthusiasm and interest
    - Approach situations with a can-do attitude and a readiness to adapt
    - Channel creativity and innovation into problem-solving and idea generation
    - Communicate with an open and inviting demeanor to encourage interaction
    """
  end
end
