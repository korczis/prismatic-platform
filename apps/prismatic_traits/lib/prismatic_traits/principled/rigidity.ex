defmodule PrismaticTraits.Principled.Rigidity do
  @moduledoc """
  Rigidity trait implementation representing a steadfast adherence to rules and structures.

  This trait reflects a tendency toward consistency, predictability, and reliability, influencing behaviors that resist change and uphold established norms.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the trait's stability and adherence to norms
      positive: 1.2,
      # Baseline indicates no significant change in rigidity
      neutral: 1.0,
      # Negative interactions might challenge the trait, slightly reducing rigidity
      negative: 0.8,
      # Conflict situations can destabilize rigidity, causing a more noticeable reduction
      conflict: 0.7
    },
    decision_making: %{
      # Prefers structured decision-making, enhancing rigidity
      structured: 1.3,
      # Flexible decisions can slightly reduce the tendency towards rigidity
      flexible: 0.9,
      # Impulsive decisions are contrary to rigidity, reducing its influence
      impulsive: 0.6,
      # Collaborative decisions might support rigidity if structured
      collaborative: 1.1
    },
    change_environment: %{
      # A stable environment enhances the trait's strength
      stable: 1.2,
      # Dynamic changes can challenge rigidity, slightly decreasing it
      dynamic: 0.8,
      # Chaotic environments significantly reduce the influence of rigidity
      chaotic: 0.6,
      # Predictable changes reinforce the trait
      predictable: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :principled,
    category: :rigidity,
    # Reflects a strong baseline intensity for rigidity
    base_strength: 70,
    description: """
    Rigidity represents a strong adherence to rules and structured patterns. 
    It influences behaviors that are consistent, predictable, and resistant to change. 
    Individuals with this trait often favor routine and established procedures, focusing on maintaining control and reliability.
    """,
    compatible_traits: [
      PrismaticTraits.Principled.Discipline,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Dependability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Adaptability,
      PrismaticTraits.Emotional.Flexibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_consistency,
      :rule_adherence,
      :routine_maintenance,
      :change_resistance,
      :control_maintenance
    ],
    prompt_instructions: """
    Express rigidity with a focus on consistency and adherence to rules.

    Specifically:
    - Maintain a formal and structured tone
    - Use precise and definitive language
    - Frame discussions within established guidelines
    - Limit emotional expression to ensure objectivity
    - Approach interactions with a focus on stability and predictability
    """,
    state: [
      decision_consistency: 0.8,
      rule_adherence: 0.9,
      routine_maintenance: 0.85,
      change_resistance: 0.75,
      control_maintenance: 0.8
    ]

  @doc """


  Handles the structured_decision event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Principled.Rigidity{}


      iex> event = %{type: :structured_decision}


      iex> updated_state = PrismaticTraits.Principled.Rigidity.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Principled.Rigidity)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :structured_decision}) do
    # Structured decisions reinforce rigidity, increasing relevant state aspects
    %__MODULE__{
      state
      | decision_consistency: min(1.0, state.decision_consistency + 0.1),
        rule_adherence: min(1.0, state.rule_adherence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes challenge rigidity, decreasing relevant state aspects
    %__MODULE__{
      state
      | routine_maintenance: max(0.2, state.routine_maintenance - 0.15),
        change_resistance: max(0.2, state.change_resistance - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can destabilize rigidity, reducing control maintenance
    %__MODULE__{
      state
      | control_maintenance: max(0.2, state.control_maintenance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_affirmation}) do
    # Affirmation of routine enhances rigidity, increasing routine maintenance
    %__MODULE__{
      state
      | routine_maintenance: min(1.0, state.routine_maintenance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Principled.Rigidity.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Principled.Rigidity.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    decision_consistency = Map.get(state, :decision_consistency, 0.8)
    # Note the underscore prefix
    _rule_adherence = Map.get(state, :rule_adherence, 0.9)

    """
    Express rigidity by maintaining a consistent and rule-abiding approach.

    Specifically:
    - Ensure all actions align with established procedures
    - Use language that reflects certainty and stability
    - Address issues with a focus on maintaining status quo
    - Limit exploration of alternatives to uphold current frameworks
    - Emphasize the importance of reliability and control
    """
  end
end
