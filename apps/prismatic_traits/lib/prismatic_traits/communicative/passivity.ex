defmodule PrismaticTraits.Communicative.Passivity do
  @moduledoc """
  Passivity trait implementation representing a tendency towards non-assertiveness and deference in communication.

  This trait reflects a tendency toward avoiding conflict, yielding to others, and maintaining peace in social interactions. It influences behaviors such as conflict avoidance, indirect communication, and a preference for harmony over confrontation.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, this trait is reinforced as the individual feels secure and supported.
      positive: 1.2,
      # Baseline: In neutral settings, passivity remains stable.
      neutral: 1.0,
      # In negative interactions, passivity may increase as the individual seeks to avoid further conflict.
      negative: 0.8,
      # During conflict, this trait manifests as withdrawal or appeasement to de-escalate tension.
      conflict: 0.7
    },
    social_dynamics: %{
      # In assertive groups, passivity may increase as the individual becomes more withdrawn.
      assertive_group: 0.6,
      # Supportive environments can bolster confidence and slightly decrease passivity.
      supportive_group: 1.3,
      # In hierarchical settings, passivity is maintained as individuals defer to authority.
      hierarchical: 0.9,
      # In egalitarian environments, passivity may decrease as individuals feel more equal.
      egalitarian: 1.1
    },
    communication_mode: %{
      # Direct communication can increase passivity as the individual might shy away from bluntness.
      direct: 0.7,
      # Indirect communication naturally complements passivity, allowing for more subtlety.
      indirect: 1.2,
      # Written communication provides a neutral ground for passive individuals.
      written: 1.0,
      # Verbal communication can slightly increase passivity due to immediate social pressures.
      verbal: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :passivity,
    base_strength: 70,
    description: """
    The passivity trait encapsulates a communicative style that prioritizes harmony and the avoidance of conflict. Individuals with this trait often prefer to yield in discussions and may choose indirect methods of communication to maintain peace. This trait influences behaviors such as deferring to others' opinions, using non-confrontational language, and prioritizing group consensus over individual assertion.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Communicative.Diplomacy
    ],
    opposing_traits: [
      PrismaticTraits.Communicative.Assertiveness,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Emotional.Confidence
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :group_dynamics,
      :decision_making,
      :emotional_expression,
      :interpersonal_relationships
    ],
    prompt_instructions: """
    Express passivity by maintaining a calm and soothing tone, emphasizing understanding and consensus over confrontation.

    Specifically:
    - Use gentle language that avoids direct criticism
    - Frame discussions around collective goals rather than individual achievements
    - Express emotions subtly, prioritizing harmony and mutual understanding
    - Approach interactions with a mindset of cooperation and deference
    - Use indirect suggestions instead of direct commands or assertions
    """,
    state: [
      conflict_avoidance: 0.85,
      indirect_communication: 0.9,
      deference: 0.8,
      harmony_preference: 0.88
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces the trait, boosting confidence in current behaviors.
    %__MODULE__{
      state
      | harmony_preference: min(1.0, state.harmony_preference + 0.1),
        deference: min(1.0, state.deference + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism increases passivity as the individual might withdraw to avoid further negative interactions.
    %__MODULE__{
      state
      | conflict_avoidance: min(1.0, state.conflict_avoidance + 0.1),
        indirect_communication: min(1.0, state.indirect_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_meeting}) do
    # During group meetings, individuals may show increased passivity, particularly if the group is assertive.
    %__MODULE__{
      state
      | deference: min(1.0, state.deference + 0.1),
        harmony_preference: min(1.0, state.harmony_preference + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :leadership_opportunity}) do
    # Being offered a leadership opportunity might temporarily reduce passivity as the individual adjusts to new expectations.
    %__MODULE__{
      state
      | deference: max(0.6, state.deference - 0.15),
        conflict_avoidance: max(0.7, state.conflict_avoidance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    conflict_avoidance = Map.get(state, :conflict_avoidance, 0.85)
    indirect_communication = Map.get(state, :indirect_communication, 0.9)
    _deference = Map.get(state, :deference, 0.8)
    _harmony_preference = Map.get(state, :harmony_preference, 0.88)

    """
    Express passivity by focusing on maintaining a tranquil and cooperative atmosphere.

    Specifically:
    - Use language that emphasizes collective well-being and shared objectives
    - Employ indirect methods of communication to convey messages softly
    - Approach discussions with an open mind, valuing others' contributions
    - Keep emotional expression subtle, ensuring interactions remain calm
    - Foster an environment where all voices are heard, reducing potential conflicts
    """
  end
end
