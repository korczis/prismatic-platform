defmodule PrismaticTraits.Ethical.Opportunism do
  @moduledoc """
  Opportunism trait implementation representing a balanced approach to seizing opportunities ethically.

  This trait reflects a tendency toward strategic thinking and adaptive behavior, influencing decision-making processes and social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, this trait shines by leveraging goodwill to create mutually beneficial outcomes.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In the face of negativity, this trait becomes more cautious but remains opportunistic.
      negative: 0.8,
      # During conflict, the trait's effectiveness diminishes as ethical considerations limit opportunistic behavior.
      conflict: 0.7
    },
    decision_complexity: %{
      # Simple decisions allow for quick opportunistic actions that are ethically sound.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # In complex scenarios, the trait balances opportunity with ethical considerations, slowing down the decision-making.
      complex: 0.9,
      # Ambiguity challenges this trait, as ethical dilemmas require deeper analysis.
      ambiguous: 0.8
    },
    resource_availability: %{
      # With ample resources, this trait maximizes potential gains while adhering to ethical norms.
      abundant: 1.3,
      # Baseline
      sufficient: 1.0,
      # Scarcity forces prioritization of ethical over opportunistic actions.
      scarce: 0.7,
      # In critical scarcity, ethical commitments override opportunistic tendencies.
      critical: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :ethical,
    category: :opportunism,
    # Reflects a strong but morally grounded opportunistic trait
    base_strength: 70,
    description: """
    Ethical opportunism represents the ability to strategically seize opportunities while maintaining moral integrity.
    It influences decision-making by balancing personal gain with ethical considerations and promotes adaptive social interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Social.Adaptability,
      PrismaticTraits.Ethical.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Ethical.Altruism,
      PrismaticTraits.Principled.Rigidity,
      PrismaticTraits.Cognitive.ConcreteThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :social_interaction,
      :risk_assessment,
      :ethical_consideration,
      :strategic_planning
    ],
    prompt_instructions: """
    Express the ethical opportunism trait by focusing on strategic and morally sound decisions.

    Specifically:
    - Maintain a balanced tone that reflects ethical considerations
    - Use language that highlights both opportunity and integrity
    - Approach scenarios with a perspective that values both gain and ethics
    - Convey emotions that align with responsible opportunism
    - Interact with others by considering the greater good alongside personal benefit
    """,
    state: [
      decision_making: 0.7,
      social_interaction: 0.6,
      risk_assessment: 0.8,
      ethical_consideration: 0.9,
      strategic_planning: 0.75
    ]

  @doc """


  Handles event and updates trait state.


  """


  @doc """



  Handles the opportunity_present event and updates trait state.



  



  ## Examples



  



      iex> state = %PrismaticTraits.Ethical.Opportunism{}



      iex> event = %{type: :opportunity_present}



      iex> updated_state = PrismaticTraits.Ethical.Opportunism.handle_event(state, event)



      iex> is_struct(updated_state, PrismaticTraits.Ethical.Opportunism)



      true



  



  """



  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :opportunity_present}) do
    # When presented with an opportunity, this trait enhances decision making and strategic planning.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.15),
        strategic_planning: min(1.0, state.strategic_planning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :ethical_dilemma}) do
    # Facing an ethical dilemma, the trait emphasizes ethical consideration and reduces risk-taking.
    %__MODULE__{
      state
      | ethical_consideration: min(1.0, state.ethical_consideration + 0.2),
        risk_assessment: max(0.5, state.risk_assessment - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_scarcity}) do
    # In resource scarcity, ethical consideration becomes paramount, reducing opportunistic behavior.
    %__MODULE__{
      state
      | social_interaction: max(0.4, state.social_interaction - 0.1),
        ethical_consideration: min(1.0, state.ethical_consideration + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # During conflicts, the trait's opportunistic nature is subdued to prioritize ethical resolution.
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.2),
        risk_assessment: max(0.5, state.risk_assessment - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions.


  """


  @doc """



  Generates dynamic prompt instructions based on current trait state.



  



  ## Examples



  



      iex> state = %{}



      iex> instructions = PrismaticTraits.Ethical.Opportunism.prompt_instructions(state)



      iex> is_binary(instructions)



      true



  



      iex> state = %{some_field: 0.8}



      iex> instructions = PrismaticTraits.Ethical.Opportunism.prompt_instructions(state)



      iex> String.length(instructions) > 0



      true



  



  """



  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.7)
    ethical_consideration = Map.get(state, :ethical_consideration, 0.9)

    """
    Express ethical opportunism by focusing on strategic opportunities that align with moral values.

    Specifically:
    - Balance decision-making with a strong ethical framework
    - Use language that clearly articulates the importance of both opportunity and ethics
    - Encourage perspectives that highlight strategic benefits without compromising integrity
    - Convey emotions that reflect responsible and thoughtful opportunism
    - Approach interactions by prioritizing ethical outcomes alongside personal and collective benefits
    """
  end
end
