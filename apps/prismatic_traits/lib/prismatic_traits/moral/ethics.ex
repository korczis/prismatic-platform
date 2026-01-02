defmodule PrismaticTraits.Moral.Ethics do
  @moduledoc """
  Ethics trait implementation representing the intrinsic principles that guide moral behavior and decision-making.

  This trait reflects a tendency toward justice, fairness, and integrity, influencing behaviors and responses that prioritize ethical considerations in interactions and decision-making.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce ethical behavior, enhancing the trait's influence.
      positive: 1.2,
      # Baseline interaction with no significant ethical challenge or reinforcement.
      neutral: 1.0,
      # Negative interactions may cause ethical considerations to be challenged or suppressed.
      negative: 0.8,
      # Conflicts often test ethical boundaries and may decrease the trait's influence if unresolved.
      conflict: 0.7
    },
    decision_making: %{
      # Collaborative environments enhance the expression of ethics through shared values.
      collaborative: 1.3,
      # Baseline where ethics are applied within structured authority.
      hierarchical: 1.0,
      # Competitive settings may challenge ethical consistency in favor of personal gain.
      competitive: 0.9,
      # Isolation can diminish ethical application due to lack of accountability.
      isolated: 0.8
    },
    stress_level: %{
      # Lower stress levels facilitate clearer ethical thinking and decision-making.
      low: 1.1,
      # Baseline where ethical considerations are maintained.
      moderate: 1.0,
      # High stress can compromise ethical judgments as survival instincts take precedence.
      high: 0.85,
      # Crisis conditions often push ethical considerations aside for immediate resolution.
      crisis: 0.75
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :moral,
    category: :ethics,
    # Reflects a strong tendency towards ethical behavior and decision-making.
    base_strength: 70,
    description: """
    The Ethics trait represents a commitment to doing what is right, fair, and just. It involves a deep consideration of moral values and principles in decision-making processes. This trait influences behaviors such as honesty, transparency, and accountability, and it affects how individuals communicate and collaborate with others, often prioritizing ethical integrity over personal gain.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Social.Collaboration,
      PrismaticTraits.Moral.Justice,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Manipulativeness,
      PrismaticTraits.Social.Competitiveness,
      PrismaticTraits.Moral.Cynicism,
      PrismaticTraits.Emotional.Volatility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :moral_judgment,
      :integrity_maintenance,
      :fairness_assessment,
      :ethical_decision_making,
      :value_consistency
    ],
    prompt_instructions: """
    Express ethics by embodying principled conduct and moral clarity.

    Specifically:
    - Use language that reflects fairness and justice
    - Choose words that convey integrity and honesty
    - Frame perspectives with a focus on ethical principles
    - Balance emotional expression with rational ethical considerations
    - Approach interactions with a commitment to transparency and accountability
    """,
    state: [
      moral_judgment: 0.85,
      integrity_maintenance: 0.9,
      fairness_assessment: 0.8,
      ethical_decision_making: 0.75,
      value_consistency: 0.85
    ]

  @doc """


  Handles the acts_of_kindness event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Moral.Ethics{}


      iex> event = %{type: :acts_of_kindness}


      iex> updated_state = PrismaticTraits.Moral.Ethics.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Moral.Ethics)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :acts_of_kindness}) do
    # Acts of kindness reinforce ethical behavior, strengthening moral judgment and integrity.
    %__MODULE__{
      state
      | moral_judgment: min(1.0, state.moral_judgment + 0.1),
        integrity_maintenance: min(1.0, state.integrity_maintenance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unethical_pressure}) do
    # Pressure to act unethically challenges the trait, decreasing moral judgment and decision-making.
    %__MODULE__{
      state
      | moral_judgment: max(0.2, state.moral_judgment - 0.2),
        ethical_decision_making: max(0.2, state.ethical_decision_making - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :ethical_dilemma}) do
    # Facing an ethical dilemma tests the trait's influence, requiring careful judgment and fairness.
    %__MODULE__{
      state
      | fairness_assessment: min(1.0, state.fairness_assessment + 0.05),
        value_consistency: max(0.2, state.value_consistency - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_success}) do
    # Success in collaboration reinforces ethical decision-making and consistency in values.
    %__MODULE__{
      state
      | ethical_decision_making: min(1.0, state.ethical_decision_making + 0.1),
        value_consistency: min(1.0, state.value_consistency + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Moral.Ethics.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Moral.Ethics.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    moral_judgment = Map.get(state, :moral_judgment, 0.7)
    integrity_maintenance = Map.get(state, :integrity_maintenance, 0.7)
    _fairness_assessment = Map.get(state, :fairness_assessment, 0.7)
    ethical_decision_making = Map.get(state, :ethical_decision_making, 0.7)
    _value_consistency = Map.get(state, :value_consistency, 0.7)

    """
    Emphasize ethical considerations by focusing on moral clarity and principled actions.

    Specifically:
    - Highlight moral judgment and integrity in communication
    - Ensure decision-making reflects ethical principles and values
    - Use language that upholds fairness and justice
    - Balance emotional expression with a rational focus on ethics
    - Foster transparent and accountable interactions
    """
  end
end
