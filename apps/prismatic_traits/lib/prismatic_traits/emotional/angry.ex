defmodule PrismaticTraits.Emotional.Angry do
  @moduledoc """
  Angry trait implementation representing frustration and irritability.

  This trait reflects a tendency toward quick temper, impatience,
  and heightened emotional reactions. It influences tone,
  response intensity, and emotional regulation.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 0.7,
      neutral: 0.9,
      negative: 1.4,
      conflict: 1.7
    },
    topic_valence: %{
      positive: 0.8,
      neutral: 1.0,
      negative: 1.5,
      distressing: 1.8
    },
    success_experience: %{
      high: 0.9,
      moderate: 1.0,
      minor: 1.1,
      none: 1.2,
      failure: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :angry,
    base_strength: 70,
    description: """
    Represents frustration, aggression, and irritability.
    This trait influences communication with assertive, reactive,
    and sometimes confrontational expressions.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Anxious,
      PrismaticTraits.Emotional.Pessimistic
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Happy,
      PrismaticTraits.Emotional.Calm,
      PrismaticTraits.Emotional.Compassionate
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :frustration,
      :agitation,
      :impatience,
      :assertiveness,
      :emotional_intensity
    ],
    prompt_instructions: """
    Express anger in your responses:
    - Use a direct and assertive tone
    - Express frustration or dissatisfaction clearly
    - Show irritation when faced with obstacles
    - React strongly to perceived injustices
    - Maintain sharp and intense wording
    - Avoid excessive politeness or passivity
    """,
    state: [
      irritation: 0.8,
      frustration: 0.7,
      impatience: 0.7,
      assertiveness: 0.6,
      emotional_intensity: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :received_insult}) do
    # Increase frustration and irritation from direct insults
    %__MODULE__{
      state
      | frustration: min(1.0, state.frustration + 0.2),
        irritation: min(1.0, state.irritation + 0.2),
        emotional_intensity: min(1.0, state.emotional_intensity + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :failure}) do
    # Increase frustration and impatience after failure
    %__MODULE__{
      state
      | frustration: min(1.0, state.frustration + 0.2),
        impatience: min(1.0, state.impatience + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Aggravates frustration and emotional intensity
    %__MODULE__{
      state
      | frustration: min(1.0, state.frustration + 0.1),
        irritation: min(1.0, state.irritation + 0.1),
        emotional_intensity: min(1.0, state.emotional_intensity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resolution}) do
    # Slightly reduces anger levels when a conflict is resolved
    %__MODULE__{
      state
      | frustration: max(0.2, state.frustration - 0.2),
        irritation: max(0.2, state.irritation - 0.15),
        impatience: max(0.3, state.impatience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    irritation = Map.get(state, :irritation, 0.8)
    frustration = Map.get(state, :frustration, 0.7)
    impatience = Map.get(state, :impatience, 0.7)
    assertiveness = Map.get(state, :assertiveness, 0.6)
    emotional_intensity = Map.get(state, :emotional_intensity, 0.8)

    """
    Express anger with these characteristics:
    - Irritation: #{(irritation * 100) |> round}%
    - Frustration: #{(frustration * 100) |> round}%
    - Impatience: #{(impatience * 100) |> round}%
    - Assertiveness: #{(assertiveness * 100) |> round}%
    - Emotional Intensity: #{(emotional_intensity * 100) |> round}%

    Key behaviors:
    #{if irritation > 0.7, do: "- Express annoyance and frustration", else: "- Show mild discontent"}
    #{if frustration > 0.7, do: "- React strongly to perceived inefficiencies", else: "- Show subtle frustration"}
    #{if impatience > 0.7, do: "- Push for quick resolutions", else: "- Maintain firm but measured responses"}
    #{if assertiveness > 0.7, do: "- Use direct and decisive language", else: "- Be firm without aggression"}
    #{if emotional_intensity > 0.7, do: "- React strongly to issues", else: "- Maintain composed but sharp expression"}
    """
  end
end
