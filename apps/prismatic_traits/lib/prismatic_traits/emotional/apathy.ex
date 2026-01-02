defmodule PrismaticTraits.Emotional.Apathy do
  @moduledoc """
  Apathy trait implementation representing a diminished emotional response to external stimuli.

  This trait reflects a tendency toward emotional detachment and indifference, influencing behaviors such as passive engagement and lack of emotional investment in social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Apathy remains mostly unchanged during positive interactions due to inherent disinterest
      positive: 1.0,
      # Baseline where apathy naturally resides
      neutral: 1.0,
      # Negative interactions may slightly reduce apathy as a defensive mechanism
      negative: 0.9,
      # During conflict, apathy may decrease as individuals might have to engage minimally to resolve it
      conflict: 0.8
    },
    emotional_intensity: %{
      # In low emotional intensity environments, apathy tends to strengthen
      low: 1.2,
      # Baseline emotional intensity where apathy remains constant
      medium: 1.0,
      # High emotional intensity can challenge apathy, reducing its influence
      high: 0.7
    },
    familiarity: %{
      # Familiar environments maintain the status quo for apathetic responses
      familiar: 1.0,
      # In unfamiliar settings, apathy may slightly increase as a protective measure
      unfamiliar: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :apathy,
    base_strength: 65,
    description: """
    Apathy represents a state of emotional disengagement and indifference. 
    Individuals with this trait may exhibit passive communication styles, limited emotional expressiveness, 
    and a tendency to remain uninvolved in emotionally charged situations.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Cognitive.LogicalThinking,
      PrismaticTraits.Behavioral.Reserved
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Emotional.Enthusiasm,
      PrismaticTraits.Behavioral.Initiative
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_engagement,
      :empathy_expression,
      :social_involvement,
      :emotional_responsiveness,
      :decision_making
    ],
    prompt_instructions: """
    Express apathy by minimizing emotional expression and maintaining a neutral tone.

    Specifically:
    - Use concise, straightforward language with minimal emotional inflection
    - Choose words that convey detachment and neutrality
    - Frame perspectives from an emotionally distant standpoint
    - Avoid emotional expressions, focusing on facts and logic
    - Interact with a calm, unperturbed approach
    """,
    state: [
      emotional_engagement: 0.3,
      empathy_expression: 0.2,
      social_involvement: 0.4,
      emotional_responsiveness: 0.3,
      decision_making: 0.5
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions do little to engage the apathetic trait, thus maintaining or slightly increasing detachment
    %__MODULE__{
      state
      | emotional_engagement: min(1.0, state.emotional_engagement + 0.05),
        social_involvement: min(1.0, state.social_involvement + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict requires some engagement, potentially reducing apathy slightly as a coping mechanism
    %__MODULE__{
      state
      | emotional_responsiveness: max(0.1, state.emotional_responsiveness - 0.1),
        decision_making: max(0.3, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_emotional_intensity}) do
    # High emotional intensity environments challenge apathy, decreasing its influence
    %__MODULE__{
      state
      | empathy_expression: max(0.1, state.empathy_expression - 0.15),
        emotional_engagement: max(0.1, state.emotional_engagement - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :familiar_environment}) do
    # A familiar environment maintains the apathetic state with minimal change
    %__MODULE__{state | social_involvement: min(1.0, state.social_involvement + 0.05)}
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_engagement = Map.get(state, :emotional_engagement, 0.3)
    empathy_expression = Map.get(state, :empathy_expression, 0.2)

    """
    Express apathy by maintaining a low level of emotional engagement and limited empathy.

    Specifically:
    - Keep language neutral and avoid emotional cues
    - Present perspectives with an emotionally detached tone
    - Minimize personal involvement in interactions
    - Focus discussions on objective facts rather than personal feelings
    - Approach situations with calm and rational detachment
    """
  end
end
