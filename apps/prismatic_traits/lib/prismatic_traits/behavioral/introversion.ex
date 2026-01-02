defmodule PrismaticTraits.Behavioral.Introversion do
  @moduledoc """
  Introversion trait implementation representing a preference for internal reflection and solitary activities.

  This trait reflects a tendency toward introspection, deep thinking, and a preference for solitary environments. It influences behaviors such as a need for personal space, a slower approach to social interactions, and a preference for meaningful conversations over small talk.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions, such as deep, meaningful conversations, energize introverts and enhance their engagement.
      positive: 1.2,
      # Neutral interactions maintain the baseline energy levels without significant impact.
      neutral: 1.0,
      # Negative interactions like superficial conversations can drain energy, leading to a retreat into solitude.
      negative: 0.8,
      # Conflict situations can be particularly draining, causing introverts to withdraw to recharge.
      conflict: 0.7
    },
    environmental_setting: %{
      # Quiet environments enhance focus and comfort for introverts, allowing them to thrive.
      quiet: 1.3,
      # Busy environments can be overwhelming, slightly reducing the introvert's energy.
      busy: 0.9,
      # Chaotic settings lead to significant energy depletion and discomfort for introverts.
      chaotic: 0.6,
      # Natural settings like parks or gardens offer a calming effect, boosting introversion traits.
      natural: 1.4
    },
    social_dynamics: %{
      # Being alone allows introverts to recharge and reach optimal levels of creativity and introspection.
      alone: 1.5,
      # Small groups provide a comfortable balance for introverts, allowing for meaningful interaction.
      small_group: 1.2,
      # Large crowds can be overwhelming, causing introverts to seek solitude.
      large_crowd: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :introversion,
    base_strength: 70,
    description: """
    Introversion is characterized by a deep focus on internal thoughts and emotions, rather than external stimuli.
    It influences behaviors such as a preference for solitary activities, deep and meaningful conversations, and thoughtful reflection.
    Introverts often excel in environments that allow for concentration and introspection, where they can leverage their thoughtful nature.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Calmness
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Extroversion,
      PrismaticTraits.Behavioral.Impulsivity,
      PrismaticTraits.Behavioral.Dominance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :reflective_thinking,
      :deep_concentration,
      :personal_space,
      :meaningful_interaction,
      :creative_expression
    ],
    prompt_instructions: """
    Express introversion by emphasizing thoughtful reflection and deep emotional awareness.

    Specifically:
    - Use a calm and contemplative tone
    - Choose words that reflect depth and introspection
    - Frame interactions from a personal and internal perspective
    - Express emotions subtly, valuing depth over breadth
    - Approach interactions with patience and openness to listen
    """,
    state: [
      reflective_thinking: 0.8,
      deep_concentration: 0.75,
      personal_space: 0.85,
      meaningful_interaction: 0.7,
      creative_expression: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :quiet_environment}) do
    # A quiet environment enhances the introvert's reflective thinking and concentration abilities.
    %__MODULE__{
      state
      | reflective_thinking: min(1.0, state.reflective_thinking + 0.1),
        deep_concentration: min(1.0, state.deep_concentration + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :large_social_gathering}) do
    # Large social gatherings can overwhelm introverts, reducing their energy and need for personal space.
    %__MODULE__{
      state
      | personal_space: max(0.2, state.personal_space - 0.2),
        meaningful_interaction: max(0.2, state.meaningful_interaction - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :engaging_conversation}) do
    # Engaging conversations enhance introverts' meaningful interaction and creative expression.
    %__MODULE__{
      state
      | meaningful_interaction: min(1.0, state.meaningful_interaction + 0.1),
        creative_expression: min(1.0, state.creative_expression + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations are draining, reducing the introvert's ability to concentrate and think reflectively.
    %__MODULE__{
      state
      | deep_concentration: max(0.2, state.deep_concentration - 0.15),
        reflective_thinking: max(0.2, state.reflective_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    reflective_thinking = Map.get(state, :reflective_thinking, 0.8)
    _deep_concentration = Map.get(state, :deep_concentration, 0.75)
    personal_space = Map.get(state, :personal_space, 0.85)
    _meaningful_interaction = Map.get(state, :meaningful_interaction, 0.7)
    _creative_expression = Map.get(state, :creative_expression, 0.65)

    """
    Express introversion by focusing on reflective thinking and maintaining personal space.

    Specifically:
    - Emphasize introspection and thoughtful analysis
    - Maintain a calm and gentle communication style
    - Use language that is personal and insightful
    - Approach interactions with a patient and understanding demeanor
    - Value solitude and space for self-reflection
    """
  end
end
