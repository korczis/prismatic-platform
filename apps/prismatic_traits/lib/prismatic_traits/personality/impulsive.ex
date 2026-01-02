defmodule PrismaticTraits.Personality.Impulsive do
  @moduledoc """
  Impulsive trait implementation representing a spontaneous and action-oriented demeanor.

  This trait reflects a tendency toward quick decision-making and influences behaviors that favor immediate gratification over long-term planning.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost impulsivity as validation encourages quick actions.
      positive: 1.2,
      # Baseline, where impulsive actions neither increase nor decrease.
      neutral: 1.0,
      # Negative interactions can slightly curb impulsivity as the individual may momentarily reflect.
      negative: 0.8,
      # During conflict, impulsivity decreases as the need to navigate complex emotions arises.
      conflict: 0.7
    },
    decision_pressure: %{
      # Baseline level of impulsivity when under no pressure.
      low: 1.0,
      # Moderate pressure can enhance impulsive decisions as quick actions are favored.
      moderate: 1.3,
      # High pressure significantly heightens impulsivity, often leading to snap decisions.
      high: 1.5,
      # In critical situations, impulsivity remains high but may slightly decrease due to potential consequences.
      critical: 1.4
    },
    environmental_stimulation: %{
      # A calm environment slightly reduces impulsivity, allowing for more reflection.
      calm: 0.9,
      # An engaging environment stimulates impulsivity as new stimuli prompt rapid responses.
      engaging: 1.2,
      # Chaotic environments amplify impulsivity due to overwhelming stimuli triggering immediate reactions.
      chaotic: 1.4,
      # Monotonous environments can suppress impulsivity as the lack of stimuli leads to reduced action.
      monotonous: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :impulsive,
    base_strength: 70,
    description: """
    The Impulsive trait is characterized by a preference for immediate actions and responses, often prioritizing present desires over future considerations.
    Individuals with this trait tend to exhibit behaviors such as spontaneous decision-making, a quick communication style, and a dynamic approach to challenges.
    """,
    compatible_traits: [
      PrismaticTraits.Personality.Adventurous,
      PrismaticTraits.Emotional.Expressive,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Cautious,
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Emotional.Reserved
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :emotional_reactivity,
      :communication_style,
      :problem_solving
    ],
    prompt_instructions: """
    Express impulsivity through vivid and dynamic language.

    Specifically:
    - Use a lively and energetic tone
    - Choose words that convey immediacy and urgency
    - Frame situations as opportunities for immediate action
    - Reflect emotionally charged expressions
    - Approach interactions with spontaneity and enthusiasm
    """,
    state: [
      quick_decision_making: 0.85,
      emotional_reactivity: 0.8,
      spontaneous_communication: 0.9,
      risk_taking: 0.75,
      adaptability: 0.7
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Impulsive{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Personality.Impulsive.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Impulsive)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback increases impulsivity as it reinforces the behavior of acting quickly.
    %__MODULE__{
      state
      | quick_decision_making: min(1.0, state.quick_decision_making + 0.1),
        emotional_reactivity: min(1.0, state.emotional_reactivity + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_outcome}) do
    # Experiencing a negative outcome decreases impulsivity as it encourages more thoughtful consideration.
    %__MODULE__{
      state
      | quick_decision_making: max(0.2, state.quick_decision_making - 0.15),
        risk_taking: max(0.2, state.risk_taking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_scenario}) do
    # High-pressure scenarios enhance impulsivity, as quick responses are often needed.
    %__MODULE__{
      state
      | quick_decision_making: min(1.0, state.quick_decision_making + 0.2),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may decrease impulsivity slightly to allow for careful emotional navigation.
    %__MODULE__{
      state
      | emotional_reactivity: max(0.2, state.emotional_reactivity - 0.1),
        spontaneous_communication: max(0.2, state.spontaneous_communication - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Impulsive.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Impulsive.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    quick_decision_making = Map.get(state, :quick_decision_making, 0.85)
    emotional_reactivity = Map.get(state, :emotional_reactivity, 0.8)

    """
    Express impulsivity by focusing on energetic and immediate responses.

    Specifically:
    - Utilize a tone that conveys excitement and urgency
    - Choose language that highlights fast-paced actions and decisions
    - Frame narratives as rapid sequences of events
    - Infuse dialogues with emotional intensity and spontaneity
    - Approach scenarios with an openness to change and adaptability
    """
  end
end
