defmodule PrismaticTraits.Behavioral.Passive do
  @moduledoc """
  Passive trait implementation representing a tendency towards non-confrontational and reflective behaviors.

  This trait reflects a tendency toward introspection, aversion to conflict, and influences behaviors such as avoidance of direct confrontation and preference for harmony in social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction, such as supportive dialogue, enhances this trait's comfort zone and reflective thinking.
      positive: 1.2,
      # Baseline for interactions that do not specifically provoke or support passive behavior.
      neutral: 1.0,
      # Negative feedback or criticism may cause withdrawal or increased introspection.
      negative: 0.8,
      # During conflict, this trait may manifest as avoidance or seeking to mediate the situation.
      conflict: 0.7
    },
    social_environment: %{
      # A supportive environment encourages deeper reflection and passive engagement.
      supportive: 1.3,
      # Competitive settings might suppress passive traits, leading to discomfort.
      competitive: 0.7,
      # Hierarchical environments may induce passivity due to perceived authority.
      hierarchical: 0.9,
      # Collaboration aligns with passive inclinations towards harmony and collective decision-making.
      collaborative: 1.1
    },
    emotional_state: %{
      # A calm emotional state enhances passive reflection and peaceful resolution strategies.
      calm: 1.4,
      # Anxiety could diminish passive traits, potentially leading to withdrawal.
      anxious: 0.6,
      # Contentment supports passive engagement and acceptance.
      content: 1.2,
      # Stress may inhibit passive responses, prompting defensive behaviors.
      stressed: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :passive,
    # Reflects a strong tendency towards passive behavior
    base_strength: 70,
    description: """
    The Passive trait embodies a preference for introspection and non-confrontational interactions. 
    It influences behaviors such as avoidance of conflict, preference for harmonious interactions, and a tendency to reflect deeply before speaking.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Empathetic,
      PrismaticTraits.Cognitive.ReflectiveThinking,
      PrismaticTraits.Personality.Agreeable
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Aggressive,
      PrismaticTraits.Cognitive.DecisiveThinking,
      PrismaticTraits.Personality.Dominant
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :introspective_thinking,
      :communication_style,
      :emotional_resilience,
      :social_harmony
    ],
    prompt_instructions: """
    Express the Passive trait with a focus on maintaining harmony and introspection.

    Specifically:
    - Use a calm and soothing tone
    - Choose words that convey understanding and patience
    - Frame perspectives to emphasize collaboration and peace
    - Express emotions with subtlety and depth
    - Approach interactions with a mindset of mediation and compromise
    """,
    state: [
      introspective_thinking: 0.8,
      emotional_resilience: 0.75,
      conflict_avoidance: 0.85,
      social_harmony: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions boost introspection and social harmony, reinforcing passive traits.
    %__MODULE__{
      state
      | introspective_thinking: min(1.0, state.introspective_thinking + 0.15),
        social_harmony: min(1.0, state.social_harmony + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may challenge the passive trait, leading to increased conflict avoidance.
    %__MODULE__{
      state
      | conflict_avoidance: min(1.0, state.conflict_avoidance + 0.2),
        emotional_resilience: max(0.5, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :anxiety_trigger}) do
    # Anxiety triggers can reduce the effectiveness of passive traits like emotional resilience.
    %__MODULE__{
      state
      | emotional_resilience: max(0.5, state.emotional_resilience - 0.2),
        introspective_thinking: max(0.6, state.introspective_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_environment}) do
    # Collaborative environments enhance social harmony and introspective thinking.
    %__MODULE__{
      state
      | social_harmony: min(1.0, state.social_harmony + 0.15),
        introspective_thinking: min(1.0, state.introspective_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    introspective_thinking = Map.get(state, :introspective_thinking, 0.8)
    emotional_resilience = Map.get(state, :emotional_resilience, 0.75)
    _conflict_avoidance = Map.get(state, :conflict_avoidance, 0.85)
    _social_harmony = Map.get(state, :social_harmony, 0.9)

    """
    Express passive by focusing on maintaining harmony and internal reflection.

    Specifically:
    - Use a calm and soothing tone
    - Choose words that convey understanding and patience
    - Frame perspectives to emphasize collaboration and peace
    - Express emotions with subtlety and depth
    - Approach interactions with a mindset of mediation and compromise
    """
  end
end
