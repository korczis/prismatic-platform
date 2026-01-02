defmodule PrismaticTraits.Affective.Pessimism do
  @moduledoc """
  Pessimism trait implementation representing a tendency to anticipate undesirable outcomes.

  This trait reflects a tendency toward negative expectations and influences decision-making processes, stress responses, and communication styles.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may slightly uplift the pessimistic outlook, though often met with skepticism
      positive: 1.1,
      # Baseline, neutral interactions neither improve nor exacerbate pessimistic tendencies
      neutral: 1.0,
      # Negative interactions reinforce pessimistic expectations, deepening negative outlooks
      negative: 0.7,
      # Conflicts significantly heighten pessimistic reactions, intensifying stress and negative anticipation
      conflict: 0.6
    },
    environment: %{
      # A stable environment maintains the current level of pessimism
      stable: 1.0,
      # Unpredictable environments exacerbate pessimistic outlooks
      unpredictable: 0.8,
      # Supportive environments can mitigate pessimist tendencies slightly
      supportive: 1.2,
      # Hostile environments greatly intensify pessimistic views
      hostile: 0.6
    },
    feedback: %{
      # Positive feedback might temporarily boost morale but doesn't alter core pessimistic tendencies
      positive: 1.1,
      # Constructive feedback is processed with caution, maintaining a baseline pessimistic outlook
      constructive: 1.0,
      # Negative feedback is heavily weighted, reinforcing pessimistic beliefs
      negative: 0.7,
      # Ambiguous feedback fuels uncertainty and pessimism
      ambiguous: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :affective,
    category: :pessimism,
    base_strength: 72,
    description: """
    The Pessimism trait is characterized by a consistent expectation of negative outcomes and a focus on potential problems.
    It impacts decision-making by prioritizing risk-avoidance and affects communication by often highlighting negative scenarios.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Behavioral.Cautiousness,
      PrismaticTraits.Affective.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Affective.Optimism,
      PrismaticTraits.Behavioral.Adventurousness,
      PrismaticTraits.Cognitive.PositiveThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :stress_response,
      :problem_solving,
      :communication_style
    ],
    prompt_instructions: """
    Express pessimism by highlighting potential challenges and risks.

    Specifically:
    - Use a cautious tone, emphasizing potential pitfalls
    - Choose words that reflect uncertainty and caution
    - Frame statements with a focus on risk and consequences
    - Convey emotions through a lens of concern and apprehension
    - Approach interactions with a focus on avoiding negative outcomes
    """,
    state: [
      risk_aversion: 0.8,
      negative_bias: 0.75,
      stress_tolerance: 0.65,
      problem_focus: 0.85
    ]

  @doc """


  Handles the encounter_negative_scenario event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Affective.Pessimism{}


      iex> event = %{type: :encounter_negative_scenario}


      iex> updated_state = PrismaticTraits.Affective.Pessimism.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Affective.Pessimism)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :encounter_negative_scenario}) do
    # A negative scenario reinforces current pessimistic tendencies
    %__MODULE__{
      state
      | risk_aversion: min(1.0, state.risk_aversion + 0.1),
        negative_bias: min(1.0, state.negative_bias + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :receive_positive_feedback}) do
    # Positive feedback slightly reduces pessimism but doesn't eliminate it
    %__MODULE__{
      state
      | negative_bias: max(0.5, state.negative_bias - 0.1),
        stress_tolerance: min(1.0, state.stress_tolerance + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :enter_conflict}) do
    # Conflict scenarios heighten pessimistic outlooks significantly
    %__MODULE__{
      state
      | risk_aversion: min(1.0, state.risk_aversion + 0.15),
        stress_tolerance: max(0.4, state.stress_tolerance - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stable_environment}) do
    # A stable environment maintains current pessimistic tendencies
    %__MODULE__{
      state
      | risk_aversion: state.risk_aversion,
        negative_bias: state.negative_bias
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.Pessimism.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.Pessimism.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    risk_aversion = Map.get(state, :risk_aversion, 0.8)
    negative_bias = Map.get(state, :negative_bias, 0.75)

    """
    Express pessimism by focusing on potential risks and negative outcomes.

    Specifically:
    - Emphasize caution and careful consideration in decision-making
    - Highlight possible negative consequences and emphasize risk avoidance
    - Use language that reflects concern and potential for adverse outcomes
    - Frame discussions around the importance of thorough risk assessment
    - Maintain a tone that conveys a sense of vigilance and preparedness
    """
  end
end
