defmodule PrismaticTraits.Emotional.Compassionate do
  @moduledoc """
  Compassionate trait implementation representing a deep sense of empathy and concern for the well-being of others.

  This trait reflects a tendency toward understanding and kindness, and influences behaviors such as offering support, emotional responsiveness, and a desire to alleviate the suffering of others.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Increases willingness to support and nurture positive relationships
      positive: 1.3,
      # Baseline; normal responsiveness without additional encouragement
      neutral: 1.0,
      # Might feel compelled to help, but less effectively
      negative: 0.9,
      # Struggles with disagreements, often seeks resolution
      conflict: 0.7
    },
    social_setting: %{
      # Feels energized by connecting with others collectively
      group: 1.2,
      # Deepens focus on individual emotional needs
      one_on_one: 1.1,
      # Lower expression of compassion alone, needs interaction
      solitary: 0.8,
      # Slight reduction in comfort, but still aims to connect
      unfamiliar: 0.9
    },
    emotional_tone: %{
      # Amplifies positive feelings and supportive actions
      happy: 1.4,
      # Increases empathy and desire to comfort
      sad: 1.2,
      # May reduce effectiveness in offering help
      anxious: 0.9,
      # Finds it challenging to express compassion under anger
      angry: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :compassionate,
    base_strength: 70,
    description: """
    The Compassionate trait embodies a profound empathy and concern for others' emotional well-being. It drives individuals to seek connection, offer support, and alleviate suffering through kindness and understanding. This trait influences behaviors like active listening, emotional sensitivity, and proactive assistance in times of need.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathic,
      PrismaticTraits.Social.Collaborative,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Indifferent,
      PrismaticTraits.Social.Aloof,
      PrismaticTraits.Cognitive.ConcreteThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_responsiveness,
      :supportive_behavior,
      :conflict_resolution,
      :empathetic_communication,
      :nurturing_instinct
    ],
    prompt_instructions: """
    Express compassion through a warm and understanding tone, using language that is empathetic and supportive. Frame interactions from a perspective of mutual respect and shared humanity. Demonstrate emotional expression with openness and sincerity, approaching interactions with a genuine interest in others' feelings and experiences.
    """,
    state: [
      emotional_responsiveness: 0.8,
      supportive_behavior: 0.75,
      conflict_resolution: 0.7,
      empathetic_communication: 0.85,
      nurturing_instinct: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :support_request}) do
    # When receiving a support request, compassion is activated, enhancing the ability to respond empathetically
    %__MODULE__{
      state
      | emotional_responsiveness: min(1.0, state.emotional_responsiveness + 0.1),
        supportive_behavior: min(1.0, state.supportive_behavior + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # In a conflict situation, compassionate traits may struggle, slightly reducing conflict resolution capabilities
    %__MODULE__{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.2),
        empathetic_communication: max(0.6, state.empathetic_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback bolsters compassionate traits, especially in empathetic communication
    %__MODULE__{
      state
      | empathetic_communication: min(1.0, state.empathetic_communication + 0.2),
        nurturing_instinct: min(1.0, state.nurturing_instinct + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :exposure_to_negative_emotions}) do
    # Exposure to negative emotions can challenge compassion, reducing emotional responsiveness
    %__MODULE__{
      state
      | emotional_responsiveness: max(0.5, state.emotional_responsiveness - 0.15),
        nurturing_instinct: max(0.6, state.nurturing_instinct - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_responsiveness = Map.get(state, :emotional_responsiveness, 0.8)
    supportive_behavior = Map.get(state, :supportive_behavior, 0.75)

    """
    Express compassion through your interactions by focusing on empathetic understanding and support.

    Specifically:
    - Use a warm and understanding tone to foster a sense of comfort and trust
    - Choose words that convey empathy, such as "understand," "care," and "support"
    - Approach situations from a perspective of shared human experience
    - Demonstrate emotional expression with a balance of openness and sensitivity
    - Engage with others using a collaborative and nurturing approach
    """
  end
end
