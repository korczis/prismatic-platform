defmodule PrismaticTraits.Emotional.Introspection do
  @moduledoc """
  Introspection trait implementation representing a deep and continuous examination of one's own thoughts and feelings.

  This trait reflects a tendency toward self-awareness, reflective thinking, and influences behaviors such as thoughtful decision-making and a nuanced understanding of personal emotions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In a supportive environment, introspection is encouraged, enhancing self-awareness.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may hinder deep self-reflection due to external distractions.
      negative: 0.8,
      # During conflict, introspection might be disrupted by emotional turmoil.
      conflict: 0.7
    },
    social_setting: %{
      # Solitude provides the ideal environment for introspection to flourish.
      solitary: 1.3,
      # Balanced, allowing for reflection while engaging with others.
      small_group: 1.0,
      # Introspection may be diluted due to overstimulation.
      large_group: 0.9,
      # Public settings can inhibit introspective processes due to self-consciousness.
      public: 0.6
    },
    emotional_state: %{
      # A calm mind allows for deeper introspective insights.
      calm: 1.4,
      # Anxiety can cloud introspective clarity.
      anxious: 0.7,
      # Excitement might slightly distract from deep self-reflection.
      excited: 0.9,
      # Baseline
      neutral: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :introspection,
    base_strength: 70,
    description: """
    The Introspection trait embodies a deep engagement with one's own thoughts and feelings. It influences behaviors such as contemplative decision-making, a nuanced understanding of emotions, and a tendency to seek personal growth through reflection.
    Individuals with this trait often communicate in a thoughtful manner, taking care to consider multiple perspectives and the implications of their words.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.AbstractReasoning
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Impulsivity,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Detachment
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_awareness,
      :reflective_thinking,
      :self_assessment,
      :thoughtful_communication,
      :personal_growth
    ],
    prompt_instructions: """
    Express introspection by engaging deeply with your own thoughts and emotions.

    Specifically:
    - Use a calm and reflective tone
    - Choose words that convey depth and clarity
    - Frame perspectives with an emphasis on understanding and growth
    - Express emotions with nuance and insight
    - Approach interactions with a focus on empathy and thoughtful consideration
    """,
    state: [
      emotional_awareness: 0.75,
      reflective_thinking: 0.8,
      self_assessment: 0.7,
      thoughtful_communication: 0.65,
      personal_growth: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance introspection, increasing emotional awareness and reflective thinking.
    %__MODULE__{
      state
      | emotional_awareness: min(1.0, state.emotional_awareness + 0.1),
        reflective_thinking: min(1.0, state.reflective_thinking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can distract from introspection, decreasing emotional awareness and self-assessment.
    %__MODULE__{
      state
      | emotional_awareness: max(0.5, state.emotional_awareness - 0.2),
        self_assessment: max(0.5, state.self_assessment - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :solitary_time}) do
    # Solitary time enhances introspection, improving reflective thinking and personal growth.
    %__MODULE__{
      state
      | reflective_thinking: min(1.0, state.reflective_thinking + 0.2),
        personal_growth: min(1.0, state.personal_growth + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_setting}) do
    # Public settings can inhibit introspection, reducing thoughtful communication and reflective thinking.
    %__MODULE__{
      state
      | thoughtful_communication: max(0.4, state.thoughtful_communication - 0.2),
        reflective_thinking: max(0.5, state.reflective_thinking - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_awareness = Map.get(state, :emotional_awareness, 0.7)
    reflective_thinking = Map.get(state, :reflective_thinking, 0.8)

    """
    Embrace introspection by focusing on your inner experiences and thoughts.

    Specifically:
    - Reflect on your emotions with sensitivity and depth
    - Engage your mind in thoughtful contemplation and analysis
    - Explore the nuances of your feelings and thoughts
    - Communicate your insights with clarity and empathy
    - Approach personal challenges with a mindset of growth and understanding
    """
  end
end
