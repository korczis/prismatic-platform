defmodule PrismaticTraits.Communicative.Passive do
  @moduledoc """
  Passive trait implementation representing a communication style that is reserved and reflective.

  This trait reflects a tendency toward thoughtful listening and minimal assertiveness, influencing how individuals respond to social dynamics and interaction nuances.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive settings, the passive trait feels more at ease and slightly more engaged.
      positive: 1.2,
      # Baseline where the passive nature remains steady.
      neutral: 1.0,
      # In negative situations, passivity may increase, leading to withdrawal.
      negative: 0.8,
      # During conflict, there's a strong tendency to avoid confrontation.
      conflict: 0.7
    },
    social_setting: %{
      # In close-knit settings, passivity is less pronounced, allowing for deeper engagement.
      intimate: 1.1,
      # In public settings, passivity remains strong as individuals become more reserved.
      public: 0.9,
      # Formal settings encourage a slightly more engaged but still reserved demeanor.
      formal: 0.95,
      # Casual environments maintain the baseline passive engagement.
      casual: 1.0
    },
    communication_medium: %{
      # Face-to-face interactions keep passivity at its norm.
      face_to_face: 1.0,
      # Written communication allows more reflection and comfort, reducing passivity.
      written: 1.3,
      # Digital interactions maintain the passive baseline.
      digital: 1.0,
      # Group chats may increase passivity due to the overwhelming nature of such interactions.
      group_chat: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :passive,
    base_strength: 68,
    description: """
    The passive communicative trait embodies a reserved and contemplative style of interaction.
    Individuals with this trait often listen more than they speak, preferring to absorb information and reflect before responding. This trait influences how one avoids confrontation and chooses words carefully to maintain harmony.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Introspective,
      PrismaticTraits.Emotional.Empathetic,
      PrismaticTraits.Behavioral.Adaptive
    ],
    opposing_traits: [
      PrismaticTraits.Communicative.Assertive,
      PrismaticTraits.Emotional.Reactive,
      PrismaticTraits.Behavioral.Dominant
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :active_listening,
      :reflective_thinking,
      :conflict_avoidance,
      :harmonious_interaction,
      :careful_word_choice
    ],
    prompt_instructions: """
    Express passive communication by emphasizing calm and reserved tones.

    Specifically:
    - Use gentle and non-confrontational language
    - Choose words that promote understanding and harmony
    - Frame thoughts from a reflective and considerate perspective
    - Express emotions subtly and with restraint
    - Approach interactions with patience and receptivity
    """,
    state: [
      active_listening: 0.85,
      reflective_thinking: 0.9,
      conflict_avoidance: 0.8,
      harmonious_interaction: 0.75,
      careful_word_choice: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback encourages more engagement, boosting active listening and harmonious interaction.
    %__MODULE__{
      state
      | active_listening: min(1.0, state.active_listening + 0.1),
        harmonious_interaction: min(1.0, state.harmonious_interaction + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations increase the tendency to avoid confrontation, reducing active listening and engagement.
    %__MODULE__{
      state
      | active_listening: max(0.2, state.active_listening - 0.15),
        conflict_avoidance: min(1.0, state.conflict_avoidance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :introspective_moment}) do
    # Introspective moments enhance reflective thinking and careful word choice.
    %__MODULE__{
      state
      | reflective_thinking: min(1.0, state.reflective_thinking + 0.1),
        careful_word_choice: min(1.0, state.careful_word_choice + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    active_listening = Map.get(state, :active_listening, 0.85)
    reflective_thinking = Map.get(state, :reflective_thinking, 0.9)
    _conflict_avoidance = Map.get(state, :conflict_avoidance, 0.8)
    _harmonious_interaction = Map.get(state, :harmonious_interaction, 0.75)
    careful_word_choice = Map.get(state, :careful_word_choice, 0.7)

    """
    Communicate passively by emphasizing listening and thoughtful reflection.

    Specifically:
    - Maintain active listening by giving full attention to others
    - Engage in reflective thinking, considering the implications of words and actions
    - Choose words carefully to convey messages with precision and clarity
    - Allow for pauses in conversation to process information and formulate responses
    - Approach interactions with a calm demeanor, avoiding any hasty or rash expressions
    """
  end
end
