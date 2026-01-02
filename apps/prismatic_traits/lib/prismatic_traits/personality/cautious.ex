defmodule PrismaticTraits.Personality.Cautious do
  @moduledoc """
  Cautious trait implementation representing a careful and deliberate approach to situations and decisions.

  This trait reflects a tendency toward thoroughness, risk aversion, and meticulous planning, influencing behaviors by prioritizing safety and security, often leading to a slower yet more reliable decision-making process.The cautious trait represents a careful and deliberate approach, often characterized by an aversion to risk and a preference for thorough analysis before making decisions. Individuals with this trait tend to be thoughtful, detail-oriented, and protective, often ensuring all potential outcomes are considered before proceeding. This can influence behaviors by promoting a methodical approach to problem-solving, encouraging careful communication, and fostering a sense of security and preparedness.
 """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.Diligence
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Bold,
      PrismaticTraits.Emotional.Impulsiveness,
      PrismaticTraits.Behavioral.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_strategy,
      :communication_tone,
      :emotional_regulation,
      :problem_solving_approach
    ],
    prompt_instructions: """
    The cautious trait should be expressed with careful deliberation and a focus on detail.

    Specifically:
    - Use a measured and precise tone
    - Choose language that reflects careful consideration and thoughtfulness
    - Frame perspectives with an emphasis on safety and reliability
    - Display emotional expressions that convey calm and control
    - Approach interactions with a focus on minimizing risks
    """,
    state: [
      risk_assessment: 0.8,
      decision_strategy: 0.75,
      communication_tone: 0.7,
      emotional_regulation: 0.85,
      problem_solving_approach: 0.8
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Cautious{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Personality.Cautious.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Cautious)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions provide reassurance, enhancing confidence in decision-making.
    %__MODULE__{
      state
      | communication_tone: min(1.0, state.communication_tone + 0.1),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback increases caution, leading to more thorough risk assessment and careful communication.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        communication_tone: max(0.5, state.communication_tone - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :urgent_decision}) do
    # Urgency can cause stress, impacting decision strategy and increasing risk assessment focus.
    %__MODULE__{
      state
      | decision_strategy: max(0.5, state.decision_strategy - 0.1),
        risk_assessment: min(1.0, state.risk_assessment + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks are approached with confidence, enhancing problem-solving efficiency.
    %__MODULE__{
      state
      | problem_solving_approach: min(1.0, state.problem_solving_approach + 0.1),
        decision_strategy: min(1.0, state.decision_strategy + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Cautious.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Cautious.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    risk_assessment = Map.get(state, :risk_assessment, 0.8)
    decision_strategy = Map.get(state, :decision_strategy, 0.75)
    communication_tone = Map.get(state, :communication_tone, 0.7)
    _emotional_regulation = Map.get(state, :emotional_regulation, 0.85)
    problem_solving_approach = Map.get(state, :problem_solving_approach, 0.8)

    """
    Express the cautious trait by emphasizing careful planning and risk management.

    Specifically:
    - Conduct thorough risk assessments, ensuring all possibilities are considered
    - Develop strategic decisions with a focus on minimizing potential pitfalls
    - Communicate in a clear, precise manner that reflects careful thought
    - Approach problem-solving with methodical and well-organized strategies
    """
  end
end
