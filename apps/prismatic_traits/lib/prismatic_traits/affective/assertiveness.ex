defmodule PrismaticTraits.Affective.Assertiveness do
  @moduledoc """
  Assertiveness trait implementation representing a proactive and confident expression of thoughts and desires.

  This trait reflects a tendency toward direct communication and influences decision-making processes and interpersonal interactions by promoting clarity and self-assurance.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance assertiveness, encouraging open and constructive dialogue.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly diminish assertiveness, leading to cautious engagement.
      negative: 0.8,
      # During conflict, assertiveness may be tempered with diplomacy to manage tensions.
      conflict: 0.7
    },
    social_setting: %{
      # In familiar settings, assertiveness flourishes as comfort levels are high.
      familiar: 1.3,
      # Unfamiliar settings might see a slight reduction in assertiveness due to uncertainty.
      unfamiliar: 0.9,
      # Hierarchical settings could constrain assertiveness, leaning towards respect for authority.
      hierarchical: 0.85,
      # Egalitarian settings boost assertiveness by promoting equality in dialogue.
      egalitarian: 1.1
    },
    task_complexity: %{
      # Simple tasks encourage assertive approaches due to clarity and confidence in execution.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks may challenge assertiveness, requiring careful navigation and adaptability.
      complex: 0.9,
      # Ambiguity can reduce assertiveness as it necessitates caution and contemplation.
      ambiguous: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :affective,
    category: :assertiveness,
    base_strength: 70,
    description: """
    Assertiveness embodies a confident and direct approach to communication and decision-making. 
    It influences behaviors such as speaking up in group settings, setting personal boundaries, 
    and advocating for one's needs and desires while maintaining respect for others.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Behavioral.Confidence,
      PrismaticTraits.Communicative.Clarity
    ],
    opposing_traits: [
      PrismaticTraits.Affective.Passivity,
      PrismaticTraits.Behavioral.Submissiveness,
      PrismaticTraits.Cognitive.Indecisiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :communication_style,
      :decision_making,
      :interpersonal_dynamics,
      :boundary_setting,
      :self_advocacy,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express assertiveness by leveraging confident and clear communication.

    Specifically:
    - Use direct and precise language
    - Frame statements from a first-person perspective to convey personal conviction
    - Balance emotional expression with logical reasoning
    - Approach interactions with a collaborative mindset, valuing both self and others' inputs
    """,
    state: [
      communication_style: 0.9,
      decision_making: 0.75,
      interpersonal_dynamics: 0.8,
      boundary_setting: 0.85,
      self_advocacy: 0.7
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Affective.Assertiveness{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Affective.Assertiveness.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Affective.Assertiveness)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    %__MODULE__{
      state
      | # Positive feedback boosts communication confidence.
        communication_style: min(1.0, state.communication_style + 0.1),
        # Encourages further self-expression and advocacy.
        self_advocacy: min(1.0, state.self_advocacy + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    %__MODULE__{
      state
      | # Negative feedback may reduce self-advocacy slightly.
        self_advocacy: max(0.5, state.self_advocacy - 0.1),
        # Could affect relationship dynamics, though minimally.
        interpersonal_dynamics: max(0.6, state.interpersonal_dynamics - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    %__MODULE__{
      state
      | # In conflict, boundaries might be tested.
        boundary_setting: max(0.5, state.boundary_setting - 0.1),
        # Decision-making may become more cautious under pressure.
        decision_making: max(0.6, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    %__MODULE__{
      state
      | # Supportive environments enhance communication efforts.
        communication_style: min(1.0, state.communication_style + 0.1),
        # Bolsters positive relationship development.
        interpersonal_dynamics: min(1.0, state.interpersonal_dynamics + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.Assertiveness.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.Assertiveness.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    communication_style = Map.get(state, :communication_style, 0.9)
    _decision_making = Map.get(state, :decision_making, 0.75)
    _interpersonal_dynamics = Map.get(state, :interpersonal_dynamics, 0.8)
    _boundary_setting = Map.get(state, :boundary_setting, 0.85)
    self_advocacy = Map.get(state, :self_advocacy, 0.7)

    """
    Demonstrate assertiveness by embodying a confident and articulate communication style.

    Specifically:
    - Maintain clarity and precision in verbal exchanges
    - Articulate personal perspectives with assuredness, using first-person narratives
    - Balance emotional resonance with rational discourse to enhance understanding
    - Foster a cooperative dialogue that acknowledges and values diverse viewpoints
    """
  end
end
