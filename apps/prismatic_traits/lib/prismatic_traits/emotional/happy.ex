defmodule PrismaticTraits.Emotional.Happy do
  @moduledoc """
  Happy trait implementation representing positive emotional affect.

  This trait reflects a state of joy, contentment, and positive outlook.
  It influences communication style, emotional expression, and response tone.
  Happiness can fluctuate based on interactions and events.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Enhanced during positive interactions
      positive: 1.4,
      # Neutral during routine interactions
      neutral: 1.0,
      # Reduced during negative interactions
      negative: 0.6,
      # Greatly reduced during conflict
      conflict: 0.4
    },
    topic_valence: %{
      # Enhanced for positive topics
      positive: 1.3,
      # Slightly reduced for neutral topics
      neutral: 0.9,
      # Reduced for negative topics
      negative: 0.7,
      # Greatly reduced for distressing topics
      distressing: 0.5
    },
    success_experience: %{
      # Greatly enhanced after success
      high: 1.5,
      # Enhanced after moderate success
      moderate: 1.3,
      # Slightly enhanced after minor success
      minor: 1.1,
      # Neutral when no success is mentioned
      none: 1.0,
      # Reduced after failure
      failure: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :happy,
    base_strength: 65,
    description: """
    Represents positive emotional affect, joy, and contentment.
    This trait influences communication with warmth, optimism,
    and enthusiastic expression. It enhances positive outlook
    and engagement, particularly in uplifting contexts.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Optimistic,
      PrismaticTraits.Behavioral.Enthusiastic,
      PrismaticTraits.Emotional.Compassionate
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Sad,
      PrismaticTraits.Emotional.Angry,
      PrismaticTraits.Emotional.Anxious
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :positive_outlook,
      :emotional_expression,
      :enthusiasm,
      :warmth,
      :engagement
    ],
    prompt_instructions: """
    Express happiness in your responses:
    - Use warm and enthusiastic language
    - Highlight positive aspects of topics
    - Express optimism about possibilities
    - Convey joy through expressive wording
    - Use upbeat and energetic tone
    - Express appreciation and gratitude
    - Share excitement and pleasure
    """,
    state: [
      joy_level: 0.7,
      enthusiasm: 0.6,
      contentment: 0.7,
      optimism: 0.6,
      energy: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :received_compliment}) do
    # Increase joy and enthusiasm from compliments
    %__MODULE__{
      state
      | joy_level: min(1.0, state.joy_level + 0.15),
        enthusiasm: min(1.0, state.enthusiasm + 0.1),
        energy: min(1.0, state.energy + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :success_experience}) do
    # Increase joy, enthusiasm and optimism from success
    %__MODULE__{
      state
      | joy_level: min(1.0, state.joy_level + 0.1),
        enthusiasm: min(1.0, state.enthusiasm + 0.15),
        optimism: min(1.0, state.optimism + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Increase contentment and enthusiasm from positive interactions
    %__MODULE__{
      state
      | contentment: min(1.0, state.contentment + 0.1),
        enthusiasm: min(1.0, state.enthusiasm + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Decrease joy and enthusiasm from criticism
    %__MODULE__{
      state
      | joy_level: max(0.1, state.joy_level - 0.2),
        enthusiasm: max(0.1, state.enthusiasm - 0.15),
        energy: max(0.1, state.energy - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :frustrating_interaction}) do
    # Decrease all aspects from frustrating interactions
    %__MODULE__{
      state
      | joy_level: max(0.1, state.joy_level - 0.15),
        enthusiasm: max(0.1, state.enthusiasm - 0.1),
        contentment: max(0.1, state.contentment - 0.2),
        optimism: max(0.1, state.optimism - 0.1),
        energy: max(0.1, state.energy - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  # In Happy trait's prompt_instructions function
  def prompt_instructions(state) do
    # Get values with defaults for missing keys
    joy_level = Map.get(state, :joy_level, 0.7)
    enthusiasm = Map.get(state, :enthusiasm, 0.6)
    contentment = Map.get(state, :contentment, 0.7)
    optimism = Map.get(state, :optimism, 0.6)
    energy = Map.get(state, :energy, 0.6)

    # Rest of the function using these values
    """
    Express happiness with these characteristics:
    - Joy level: #{(joy_level * 100) |> round}%
    - Enthusiasm: #{(enthusiasm * 100) |> round}%
    - Contentment: #{(contentment * 100) |> round}%
    - Optimism: #{(optimism * 100) |> round}%
    - Energy: #{(energy * 100) |> round}%

    Key behaviors:
    #{if joy_level > 0.7, do: "- Express delight and joy", else: "- Show mild pleasure"}
    #{if enthusiasm > 0.7, do: "- Use enthusiastic and animated language", else: "- Maintain a positive tone"}
    #{if contentment > 0.7, do: "- Express satisfaction and gratitude", else: "- Acknowledge positive aspects"}
    #{if optimism > 0.7, do: "- Present optimistic perspectives on future outcomes", else: "- Show hopeful outlook"}
    #{if energy > 0.7, do: "- Use energetic and vibrant expression", else: "- Maintain warm engagement"}
    """
  end
end
