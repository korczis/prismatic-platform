defmodule PrismaticTraits.Behavioral.Assertive do
  @moduledoc """
  Assertive trait implementation representing a strong, direct communication style and decisive action.

  This trait reflects a tendency toward confidence, decisiveness, and clear expression, influencing behaviors such as leadership, negotiation, and conflict resolution.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts assertiveness by reinforcing direct expression and confidence.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may dampen assertiveness to avoid confrontation.
      negative: 0.8,
      # During conflict, assertiveness may be tempered to consider alternative views and mediate effectively.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress supports assertive behavior through calm and composed communication.
      low: 1.1,
      # Baseline
      medium: 1.0,
      # High stress may reduce assertiveness as the individual prioritizes caution over directness.
      high: 0.9
    },
    familiarity: %{
      # Familiar contexts enhance assertiveness through comfort and prior experience.
      known: 1.3,
      # In unfamiliar settings, assertiveness might decrease due to uncertainty.
      unknown: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :assertive,
    base_strength: 70,
    description: """
    The assertive trait is characterized by a confident and direct communication style.
    Individuals with this trait are typically decisive, clear in expressing their needs, and capable of handling conflicts constructively.
    They often display leadership qualities and are adept in negotiations and decision-making processes.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Confident,
      PrismaticTraits.Communicative.Eloquent,
      PrismaticTraits.Social.Leadership
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Passive,
      PrismaticTraits.Emotional.Anxious,
      PrismaticTraits.Social.Avoidant
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :conflict_resolution,
      :negotiation_skill,
      :leadership_ability,
      :self_expression
    ],
    prompt_instructions: """
    Express assertiveness with clarity and confidence.

    Specifically:
    - Maintain a direct and clear tone in communication
    - Use decisive and precise language
    - Frame perspectives from a position of confidence and clarity
    - Convey emotions with control and assertiveness
    - Approach interactions with a focus on resolution and clarity
    """,
    state: [
      decision_making: 0.8,
      conflict_resolution: 0.7,
      negotiation_skill: 0.75,
      leadership_ability: 0.85,
      self_expression: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces assertiveness, boosting self-expression and confidence in decision-making.
    %__MODULE__{
      state
      | self_expression: min(1.0, state.self_expression + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism may reduce assertiveness temporarily, impacting self-expression and confidence.
    %__MODULE__{
      state
      | self_expression: max(0.3, state.self_expression - 0.2),
        decision_making: max(0.4, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # In a conflict situation, assertiveness might be tempered to ensure effective resolution.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.2),
        leadership_ability: max(0.5, state.leadership_ability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :leadership_opportunity}) do
    # A leadership opportunity enhances assertiveness, boosting leadership ability and self-expression.
    %__MODULE__{
      state
      | leadership_ability: min(1.0, state.leadership_ability + 0.15),
        self_expression: min(1.0, state.self_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.7)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.6)

    """
    Express assertiveness by focusing on confident interaction and decision-making.

    Specifically:
    - Maintain a clear and direct tone in communication
    - Use decisive and precise language
    - Frame perspectives from a position of confidence and clarity
    - Convey emotions with control and assertiveness
    - Approach interactions with a focus on resolution and clarity
    """
  end
end
