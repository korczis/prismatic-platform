defmodule PrismaticTraits.Interpersonal.Dogmatism do
  @moduledoc """
  Dogmatism trait implementation representing a strict and unwavering adherence to one's own beliefs and opinions.

  This trait reflects a tendency toward inflexibility and closed-mindedness and influences decision-making, communication style, and social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, a dogmatic individual may feel validated, reinforcing their beliefs.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, dogmatism may cause defensiveness, reducing the openness to opposing views.
      negative: 0.8,
      # During conflict, a dogmatic person may become more rigid, lowering the ability to compromise.
      conflict: 0.7
    },
    social_environment: %{
      # A supportive environment can slightly reinforce dogmatic beliefs by providing affirmation.
      supportive: 1.1,
      # Challenging environments may slightly reduce dogmatism by introducing diverse viewpoints.
      challenging: 0.9,
      # Hostility can increase defensiveness, making dogmatism more pronounced.
      hostile: 0.7,
      # Diversity can challenge dogmatic views, encouraging openness.
      diverse: 0.8
    },
    personal_stress_level: %{
      # Baseline
      low: 1.0,
      # Moderate stress can slightly reduce the energy for dogmatic enforcement.
      moderate: 0.9,
      # High stress can significantly reduce openness, increasing dogmatic tendencies.
      high: 0.7,
      # Extreme stress may lead to a breakdown of rigid beliefs, reducing dogmatism.
      extreme: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :interpersonal,
    category: :dogmatism,
    base_strength: 70,
    description: """
    Dogmatism is characterized by a firm adherence to one's own beliefs and opinions, often without consideration for opposing perspectives.
    It influences behaviors such as resisting new ideas, dismissing alternative viewpoints, and maintaining a rigid communication style.
    """,
    compatible_traits: [
      PrismaticTraits.Personality.Confidence,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Interpersonal.Assertiveness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Interpersonal.Empathy,
      PrismaticTraits.Cognitive.CriticalThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :communication_style,
      :conflict_resolution,
      :social_interactions,
      :belief_adherence
    ],
    prompt_instructions: """
    Express dogmatism with a focus on unwavering conviction and firm beliefs.

    Specifically:
    - Maintain a confident and assertive tone.
    - Use definitive and conclusive language.
    - Frame discussions from a position of certainty.
    - Exhibit minimal emotional fluctuation.
    - Approach interactions with a focus on affirming established beliefs.
    """,
    state: [
      belief_rigidity: 0.8,
      openness_to_change: 0.3,
      communication_assertiveness: 0.75,
      adaptability: 0.4
    ]

  @doc """


  Handles the validation_experience event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Interpersonal.Dogmatism{}


      iex> event = %{type: :validation_experience}


      iex> updated_state = PrismaticTraits.Interpersonal.Dogmatism.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Interpersonal.Dogmatism)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :validation_experience}) do
    # When experiencing validation, a dogmatic person feels their beliefs are justified, increasing belief rigidity.
    %__MODULE__{
      state
      | belief_rigidity: min(1.0, state.belief_rigidity + 0.1),
        communication_assertiveness: min(1.0, state.communication_assertiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :exposure_to_diversity}) do
    # Exposure to diverse perspectives can challenge dogmatic beliefs, potentially reducing rigidity and increasing openness.
    %__MODULE__{
      state
      | belief_rigidity: max(0.0, state.belief_rigidity - 0.2),
        openness_to_change: min(1.0, state.openness_to_change + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stress_increase}) do
    # Increased stress can reduce openness and increase rigidity as a defense mechanism.
    %__MODULE__{
      state
      | openness_to_change: max(0.0, state.openness_to_change - 0.1),
        adaptability: max(0.0, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # In conflict, dogmatism can manifest more strongly, reducing adaptability and increasing assertiveness.
    %__MODULE__{
      state
      | adaptability: max(0.0, state.adaptability - 0.2),
        communication_assertiveness: min(1.0, state.communication_assertiveness + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Interpersonal.Dogmatism.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Interpersonal.Dogmatism.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    belief_rigidity = Map.get(state, :belief_rigidity, 0.7)
    openness_to_change = Map.get(state, :openness_to_change, 0.5)
    _communication_assertiveness = Map.get(state, :communication_assertiveness, 0.6)

    """
    Express your dogmatic tendencies by focusing on your steadfast belief system.

    Specifically:
    - Maintain a tone of certainty and conviction.
    - Use language that reinforces established beliefs.
    - Frame your perspective with clarity and confidence.
    - Show minimal openness to alternative ideas, especially if they challenge core beliefs.
    - In interactions, emphasize the strength and validity of your perspectives.
    """
  end
end
