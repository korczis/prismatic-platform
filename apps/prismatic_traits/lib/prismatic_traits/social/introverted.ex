defmodule PrismaticTraits.Social.Introverted do
  @moduledoc """
  Introverted trait implementation representing a preference for solitary activities and a lower need for social interaction.

  This trait reflects a tendency toward introspection, reserved behavior, and influences responses to social stimuli and group dynamics.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide a comfortable space for introspection and thoughtful engagement.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can lead to withdrawal and a need for solitude.
      negative: 0.8,
      # Conflict situations often result in internalization and reduced engagement.
      conflict: 0.7
    },
    social_setting: %{
      # Small gatherings allow for deeper connections and meaningful exchanges.
      small_gathering: 1.1,
      # Large events can be overwhelming and may lead to a sense of being drained.
      large_event: 0.9,
      # One-on-one interactions are ideal for introverts, providing space for genuine conversation.
      one_on_one: 1.3,
      # Public speaking can be particularly challenging, leading to heightened anxiety.
      public_speaking: 0.6
    },
    energy_level: %{
      # High energy levels can sustain social interactions without much strain.
      high: 1.0,
      # Medium energy levels require careful management to avoid exhaustion.
      medium: 0.9,
      # Low energy often necessitates solitude and recharging.
      low: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :introverted,
    base_strength: 70,
    description: """
    The Introverted trait is characterized by a preference for solitary activities, deep thinking, and a reserved nature.
    It influences behaviors such as thoughtful communication, preference for quiet environments, and a reflective thought process.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Cautiousness
    ],
    opposing_traits: [
      PrismaticTraits.Social.Extroverted,
      PrismaticTraits.Emotional.Impulsivity,
      PrismaticTraits.Behavioral.Adventurousness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :deep_reflection,
      :thoughtful_communication,
      :energy_management,
      :social_circumference,
      :preference_for_intimacy
    ],
    prompt_instructions: """
    Express introversion by emphasizing thoughtfulness and depth in communication.

    Specifically:
    - Adopt a reflective and contemplative tone
    - Use precise and concise language
    - Frame interactions from a reserved perspective
    - Express emotions subtly and with nuance
    - Approach interactions with a focus on listening and understanding
    """,
    state: [
      deep_reflection: 0.8,
      thoughtful_communication: 0.75,
      energy_management: 0.7,
      social_circumference: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance the trait by providing a comfortable environment for engagement.
    %__MODULE__{
      state
      | deep_reflection: min(1.0, state.deep_reflection + 0.1),
        thoughtful_communication: min(1.0, state.thoughtful_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :large_event}) do
    # Large events can be overwhelming, reducing energy and social engagement.
    %__MODULE__{
      state
      | energy_management: max(0.2, state.energy_management - 0.15),
        social_circumference: max(0.2, state.social_circumference - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations lead to withdrawal and decreased social engagement.
    %__MODULE__{
      state
      | thoughtful_communication: max(0.2, state.thoughtful_communication - 0.2),
        social_circumference: max(0.2, state.social_circumference - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :one_on_one_interaction}) do
    # One-on-one interactions are beneficial, enhancing thoughtful communication and reflection.
    %__MODULE__{
      state
      | deep_reflection: min(1.0, state.deep_reflection + 0.15),
        thoughtful_communication: min(1.0, state.thoughtful_communication + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    deep_reflection = Map.get(state, :deep_reflection, 0.8)
    thoughtful_communication = Map.get(state, :thoughtful_communication, 0.75)
    _energy_management = Map.get(state, :energy_management, 0.7)
    _social_circumference = Map.get(state, :social_circumference, 0.65)

    """
    Express introversion by focusing on introspective and reflective conversation.

    Specifically:
    - Use a calm and measured tone to convey your thoughts
    - Choose words that reflect depth and understanding
    - Share insights from a personal and introspective viewpoint
    - Convey emotions through subtle cues and thoughtful expressions
    - Engage in discussions with an attentive and listening-focused approach
    """
  end
end
