defmodule PrismaticTraits.Affective.Detachment do
  @moduledoc """
  Detachment trait implementation representing a reserved and emotionally distant disposition.

  This trait reflects a tendency toward maintaining an emotional distance and influences responses to interpersonal relationships, decision-making, and stress management.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions might slightly enhance engagement, but the tendency remains detached.
      positive: 1.2,
      # Baseline where detachment is neither enhanced nor diminished.
      neutral: 1.0,
      # Negative interactions reinforce the detachment, leading to further withdrawal.
      negative: 0.8,
      # During conflict, detachment intensifies as a defense mechanism to avoid emotional involvement.
      conflict: 0.7
    },
    social_environment: %{
      # A supportive environment slightly reduces detachment as trust builds.
      supportive: 1.1,
      # Baseline state where environmental influence is neutral.
      indifferent: 1.0,
      # Hostile environments increase detachment as a protective response.
      hostile: 0.7,
      # Chaotic environments lead to increased detachment as a coping mechanism.
      chaotic: 0.6
    },
    stress_level: %{
      # Baseline level of detachment in low-stress situations.
      low: 1.0,
      # Moderate stress slightly increases detachment as a way to manage emotions.
      moderate: 0.9,
      # High stress significantly increases detachment to prevent emotional overwhelm.
      high: 0.7,
      # In crisis, detachment becomes a dominant coping strategy.
      crisis: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :affective,
    category: :detachment,
    base_strength: 65,
    description: """
    This trait represents a natural inclination towards emotional disconnection and self-reliance.
    Individuals with this trait often prefer to process emotions internally, exhibiting calmness and objectivity.
    They might approach interpersonal relationships with caution, valuing independence and self-containment.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Social.Independence
    ],
    opposing_traits: [
      PrismaticTraits.Affective.Empathy,
      PrismaticTraits.Social.Connectedness,
      PrismaticTraits.Cognitive.EmotionalIntelligence
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resilience,
      :decision_making,
      :relationship_management,
      :stress_response,
      :communication_style
    ],
    prompt_instructions: """
    Express detachment by focusing on abstract concepts and maintaining emotional distance.

    Specifically:
    - Use a calm and neutral tone
    - Choose precise, objective language
    - Frame perspectives with logical reasoning
    - Minimize emotional expression in communication
    - Approach interactions with caution and reserve
    """,
    state: [
      emotional_resilience: 0.7,
      decision_making: 0.8,
      relationship_management: 0.6,
      stress_response: 0.75,
      communication_style: 0.65
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Affective.Detachment{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Affective.Detachment.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Affective.Detachment)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions can slightly decrease detachment as trust is built.
    %__MODULE__{
      state
      | relationship_management: min(1.0, state.relationship_management + 0.1),
        communication_style: min(1.0, state.communication_style + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations increase detachment as a protective measure.
    %__MODULE__{
      state
      | emotional_resilience: max(0.2, state.emotional_resilience - 0.15),
        stress_response: max(0.2, state.stress_response - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment can decrease detachment slightly, encouraging openness.
    %__MODULE__{
      state
      | relationship_management: min(1.0, state.relationship_management + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress increases detachment as a coping mechanism.
    %__MODULE__{
      state
      | stress_response: max(0.2, state.stress_response - 0.15),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.Detachment.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.Detachment.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    emotional_resilience = Map.get(state, :emotional_resilience, 0.7)
    decision_making = Map.get(state, :decision_making, 0.8)

    """
    Express detachment by maintaining objectivity and focusing on logic.

    Specifically:
    - Use precise and unbiased language
    - Highlight logical reasoning and analysis
    - Maintain a composed and reserved demeanor
    - Avoid overt emotional expressions
    - Emphasize independence in interactions
    """
  end
end
