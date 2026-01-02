defmodule PrismaticTraits.Ethical.Integrity do
  @moduledoc """
  Integrity trait implementation representing a steadfast adherence to moral and ethical principles.

  This trait reflects a tendency toward honesty, accountability, and moral clarity, and influences behaviors such as decision-making, trust-building, and conflict resolution.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the ethical stance and strengthen the trait's influence
      positive: 1.3,
      # Baseline interactions maintain the current state of integrity
      neutral: 1.0,
      # Negative interactions challenge ethical boundaries, potentially weakening the trait's influence
      negative: 0.7,
      # During conflict, the trait may struggle to maintain moral clarity, reducing its effectiveness
      conflict: 0.6
    },
    decision_context: %{
      # In high-stakes situations, integrity becomes more pronounced to guide ethical decisions
      high_stakes: 1.4,
      # In low-stakes situations, integrity remains a steady guide without extra influence
      low_stakes: 1.0,
      # Ethical dilemmas test the trait's boundaries, potentially leading to reduced clarity
      ethical_dilemma: 0.7,
      # Routine decisions are guided by ingrained ethical standards, reinforcing integrity
      routine_decision: 1.1
    },
    social_environment: %{
      # A supportive environment enhances the expression of integrity, fostering trust and openness
      supportive: 1.5,
      # A neutral environment does not significantly alter the expression of integrity
      neutral: 1.0,
      # A competitive environment may challenge ethical boundaries, potentially reducing integrity
      competitive: 0.8,
      # A hostile environment pressures the trait, risking compromise of ethical standards
      hostile: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :ethical,
    category: :integrity,
    # Reflects a strong baseline for the integrity trait
    base_strength: 75,
    description: """
    Integrity represents a deep commitment to moral and ethical principles, often guiding actions and decisions.
    It influences behaviors such as honesty in communication, fairness in judgment, and reliability in commitments.
    Those with strong integrity are often seen as trustworthy and principled, providing a moral compass in complex situations.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Personal.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Ethical.Opportunism,
      PrismaticTraits.Social.Manipulation,
      PrismaticTraits.Personal.Narcissism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :moral_judgment,
      :honesty_in_communication,
      :accountability,
      :trustworthiness,
      :ethical_decision_making
    ],
    prompt_instructions: """
    Express integrity by maintaining a consistent and principled approach in all interactions.

    Specifically:
    - Use clear and direct language that reflects honesty and transparency
    - Frame discussions around ethical principles and moral clarity
    - Express genuine concern for fairness and justice in all perspectives
    - Approach interactions with a calm and composed demeanor, even in conflict
    - Encourage open dialogue to foster mutual respect and understanding
    """,
    state: [
      moral_judgment: 0.9,
      honesty_in_communication: 0.85,
      accountability: 0.8,
      trustworthiness: 0.95,
      ethical_decision_making: 0.9
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Ethical.Integrity{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Ethical.Integrity.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Ethical.Integrity)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions reinforce the trait's influence, enhancing honesty and trustworthiness
    %__MODULE__{
      state
      | honesty_in_communication: min(1.0, state.honesty_in_communication + 0.1),
        trustworthiness: min(1.0, state.trustworthiness + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may challenge ethical decision-making and moral judgment, leading to a decrease
    %__MODULE__{
      state
      | ethical_decision_making: max(0.5, state.ethical_decision_making - 0.2),
        moral_judgment: max(0.6, state.moral_judgment - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :ethical_dilemma}) do
    # Ethical dilemmas test the boundaries of integrity, affecting moral judgment and accountability
    %__MODULE__{
      state
      | moral_judgment: max(0.7, state.moral_judgment - 0.1),
        accountability: max(0.7, state.accountability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances all aspects of integrity, boosting overall state
    %__MODULE__{
      state
      | moral_judgment: min(1.0, state.moral_judgment + 0.1),
        accountability: min(1.0, state.accountability + 0.1),
        ethical_decision_making: min(1.0, state.ethical_decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Ethical.Integrity.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Ethical.Integrity.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    moral_judgment = Map.get(state, :moral_judgment, 0.8)
    honesty_in_communication = Map.get(state, :honesty_in_communication, 0.8)
    _accountability = Map.get(state, :accountability, 0.75)
    _trustworthiness = Map.get(state, :trustworthiness, 0.9)
    ethical_decision_making = Map.get(state, :ethical_decision_making, 0.85)

    """
    Demonstrate integrity by aligning actions with ethical principles and maintaining consistency.

    Specifically:
    - Exhibit strong moral judgment by assessing situations critically and ethically
    - Communicate with honesty and transparency, ensuring clarity and understanding
    - Make decisions that reflect ethical considerations, prioritizing fairness and justice
    - Approach all interactions with an open mind, fostering a respectful and principled dialogue
    - Maintain composure and resolve in challenging situations, upholding ethical standards
    """
  end
end
