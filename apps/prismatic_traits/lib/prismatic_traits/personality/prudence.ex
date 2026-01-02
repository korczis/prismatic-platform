defmodule PrismaticTraits.Personality.Prudence do
  @moduledoc """
  Prudence trait implementation representing a careful and thoughtful approach to decision-making and action.

  This trait reflects a tendency toward cautiousness, thorough evaluation, and measured responses, and influences decision-making, risk assessment, and planning behaviors.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages prudence by reinforcing thoughtful responses.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause a decrease in prudent behavior due to stress.
      negative: 0.8,
      # Prudent individuals might withdraw or become overly cautious during conflict.
      conflict: 0.7
    },
    decision_environment: %{
      # A structured environment enhances prudent decision-making by providing clear information.
      structured: 1.3,
      # Ambiguity might slightly decrease the influence of prudence as it introduces uncertainty.
      ambiguous: 0.9,
      # High-stakes situations amplify prudence due to increased risk awareness.
      high_stakes: 1.4,
      # Baseline
      low_stakes: 1.0
    },
    emotional_state: %{
      # Calmness promotes prudent decision-making by allowing for clear thinking.
      calm: 1.2,
      # Anxiety may reduce prudence as it can lead to rushed decisions.
      anxious: 0.8,
      # Optimism maintains a balanced level of prudence by encouraging positive outlooks.
      optimistic: 1.1,
      # Pessimism slightly reduces prudence by focusing on negative outcomes.
      pessimistic: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :prudence,
    # Prudent individuals naturally exhibit strong baseline caution and deliberation
    base_strength: 70,
    description: """
    Prudence embodies a careful, thoughtful approach to decision-making. Individuals with this trait
    are likely to weigh options thoroughly, consider potential risks, and avoid hasty actions.
    This trait influences behaviors such as planning, risk management, and cautious communication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Personality.Diligence,
      PrismaticTraits.Personality.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Impulsiveness,
      PrismaticTraits.Personality.RiskTaking,
      PrismaticTraits.Cognitive.Intuition
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :planning,
      :cautious_communication,
      :thorough_evaluation
    ],
    prompt_instructions: """
    Express prudence by emphasizing careful consideration and analysis.

    Specifically:
    - Maintain a balanced, thoughtful tone
    - Use precise, measured language
    - Frame discussions with a focus on potential outcomes
    - Express emotions in a reserved, composed manner
    - Approach interactions with a focus on thoughtful evaluation
    """,
    state: [
      decision_making: 0.75,
      risk_assessment: 0.8,
      planning: 0.7,
      cautious_communication: 0.85,
      thorough_evaluation: 0.78
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Prudence{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Personality.Prudence.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Prudence)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces prudent behavior by validating thoughtful decision-making
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        thorough_evaluation: min(1.0, state.thorough_evaluation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_decision}) do
    # High-stakes situations increase prudence as the risk factors necessitate careful analysis
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.15),
        planning: min(1.0, state.planning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict can decrease prudent behavior as stress impacts decision-making capabilities
    %__MODULE__{
      state
      | decision_making: max(0.3, state.decision_making - 0.2),
        cautious_communication: max(0.4, state.cautious_communication - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :ambiguous_scenario}) do
    # Ambiguity can slightly reduce prudent behavior due to uncertainty in outcomes
    %__MODULE__{
      state
      | thorough_evaluation: max(0.5, state.thorough_evaluation - 0.1),
        planning: max(0.5, state.planning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Prudence.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Prudence.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.75)
    cautious_communication = Map.get(state, :cautious_communication, 0.85)

    """
    Express prudence by focusing on meticulous analysis and foresight in your interactions.

    Specifically:
    - Use a structured and logical approach to discussions
    - Ensure language is clear and devoid of ambiguity, reflecting a careful thought process
    - Highlight potential risks and benefits in decision-making
    - Maintain a calm, composed demeanor even in challenging situations
    - Approach interactions with a steady, deliberate pace
    """
  end
end
