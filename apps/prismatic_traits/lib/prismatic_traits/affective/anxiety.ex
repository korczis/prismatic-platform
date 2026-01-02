defmodule PrismaticTraits.Affective.Anxiety do
  @moduledoc """
  Anxiety trait implementation representing a heightened sensitivity to potential threats and uncertainties.

  This trait reflects a tendency toward heightened vigilance and apprehension and influences cautious decision-making and avoidance behaviors.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can provide temporary relief and reassurance, slightly alleviating anxiety.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions can exacerbate feelings of unease and worry, intensifying anxiety.
      negative: 0.8,
      # Conflict often triggers heightened anxiety, leading to withdrawal or defensiveness.
      conflict: 0.7
    },
    environmental_stimuli: %{
      # A calm environment maintains baseline anxiety levels.
      calm: 1.0,
      # Chaotic surroundings can significantly increase anxiety, leading to hyper-vigilance.
      chaotic: 0.6,
      # Predictable environments offer reassurance, slightly reducing anxiety.
      predictable: 1.1,
      # Unpredictability heightens anxiety, prompting caution and avoidance.
      unpredictable: 0.7
    },
    social_dynamics: %{
      # Supportive social dynamics can help mitigate anxiety, providing comfort and security.
      supportive: 1.2,
      # Baseline
      indifferent: 1.0,
      # Critical social dynamics can heighten anxiety, leading to self-doubt and withdrawal.
      critical: 0.8,
      # Inclusive environments can ease anxiety by fostering a sense of belonging.
      inclusive: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :affective,
    category: :anxiety,
    base_strength: 70,
    description: """
    Anxiety represents a state of heightened alertness and sensitivity to perceived threats or uncertainties. 
    It influences behaviors such as avoidance, excessive worrying, and a tendency to overthink potential outcomes.
    Those with this trait may exhibit cautious decision-making and a preference for familiar and predictable environments.
    """,
    compatible_traits: [
      PrismaticTraits.Affective.Empathy,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Cautiousness
    ],
    opposing_traits: [
      PrismaticTraits.Affective.Calmness,
      PrismaticTraits.Behavioral.Spontaneity,
      PrismaticTraits.Cognitive.Optimism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :social_interaction,
      :emotional_regulation,
      :problem_solving
    ],
    prompt_instructions: """
    Express anxiety with a focus on detail-oriented and cautious communication.

    Specifically:
    - Use a tone that reflects vigilance and concern
    - Choose words that imply caution and careful consideration
    - Frame discussions from a risk-aware perspective
    - Express emotional states with a sense of urgency and apprehension
    - Approach interactions with a preference for predictability and structure
    """,
    state: [
      vigilance_level: 0.7,
      avoidance_tendency: 0.8,
      worry_intensity: 0.75,
      reassurance_need: 0.85
    ]

  @doc """


  Handles the external_threat event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Affective.Anxiety{}


      iex> event = %{type: :external_threat}


      iex> updated_state = PrismaticTraits.Affective.Anxiety.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Affective.Anxiety)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :external_threat}) do
    # An external threat increases vigilance and worry, reflecting heightened anxiety.
    %__MODULE__{
      state
      | vigilance_level: min(1.0, state.vigilance_level + 0.2),
        worry_intensity: min(1.0, state.worry_intensity + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :social_support}) do
    # Receiving social support can decrease worry intensity and reassurance need, providing comfort.
    %__MODULE__{
      state
      | worry_intensity: max(0.2, state.worry_intensity - 0.1),
        reassurance_need: max(0.2, state.reassurance_need - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes can heighten avoidance tendencies and vigilance due to unpredictability.
    %__MODULE__{
      state
      | avoidance_tendency: min(1.0, state.avoidance_tendency + 0.2),
        vigilance_level: min(1.0, state.vigilance_level + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_stability}) do
    # Stability in routines can lower vigilance and avoidance tendencies, offering predictability.
    %__MODULE__{
      state
      | vigilance_level: max(0.2, state.vigilance_level - 0.1),
        avoidance_tendency: max(0.2, state.avoidance_tendency - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.Anxiety.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.Anxiety.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    vigilance_level = Map.get(state, :vigilance_level, 0.7)
    worry_intensity = Map.get(state, :worry_intensity, 0.75)

    """
    Express anxiety by emphasizing careful consideration and potential risks.

    Specifically:
    - Highlight detailed analysis and cautious planning
    - Discuss scenarios with a focus on potential pitfalls and safety
    - Convey a sense of urgency in addressing concerns
    - Use language that reflects a heightened sensitivity to changes
    - Favor structured and predictable approaches in interactions
    """
  end
end
