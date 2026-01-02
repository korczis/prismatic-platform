defmodule PrismaticTraits.Moral.CompassionateIntegrity do
  @moduledoc """
  Compassionate_integrity trait implementation representing an innate drive to balance empathy with ethical principles.

  This trait reflects a tendency toward understanding and fairness, and influences decisions made with both heart and conscience.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces empathetic and principled behavior.
      positive: 1.3,
      # Baseline behavior is maintained in neutral situations.
      neutral: 1.0,
      # Negative interactions may challenge this trait's ability to stay empathetic.
      negative: 0.7,
      # In conflicts, the trait might struggle to maintain its usual fairness.
      conflict: 0.6
    },
    stress_level: %{
      # Low stress allows for a more balanced and thoughtful response.
      low: 1.2,
      # Moderate stress maintains baseline behavior.
      moderate: 1.0,
      # High stress can hinder the ability to act with compassionate integrity.
      high: 0.8,
      # Overwhelming stress severely impacts this trait's expression.
      overwhelming: 0.6
    },
    empathy_presence: %{
      # High empathy presence amplifies compassionate responses.
      high: 1.4,
      # Moderate empathy fosters a balanced expression.
      moderate: 1.1,
      # Low empathy requires effort to maintain integrity.
      low: 0.9,
      # Absence of empathy significantly challenges this trait's core behavior.
      absent: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :moral,
    category: :compassionate_integrity,
    # Reflects a strong but balanced baseline intensity
    base_strength: 70,
    description: """
    Compassionate Integrity embodies the fusion of empathy and ethical conduct.
    It influences decision-making processes, ensuring that actions are both kind-hearted and morally sound.
    This trait fosters communication that is considerate and principled, promoting harmony and justice.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.CollaborativeSpirit
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Social.ConfrontationalApproach
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :ethical_judgment,
      :empathy_expression,
      :conflict_resolution,
      :communication_style
    ],
    prompt_instructions: """
    Express compassionate integrity by valuing empathy and ethics equally.

    Specifically:
    - Use a warm and understanding tone.
    - Choose language that reflects care and principle.
    - Frame perspectives with an emphasis on fairness and kindness.
    - Express emotions with sincerity and balance.
    - Approach interactions with a focus on mutual respect and understanding.
    """,
    state: [
      decision_making: 0.8,
      ethical_judgment: 0.85,
      empathy_expression: 0.9,
      conflict_resolution: 0.75,
      communication_style: 0.8
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Moral.CompassionateIntegrity{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Moral.CompassionateIntegrity.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Moral.CompassionateIntegrity)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance empathy and ethical decision-making, reinforcing compassionate integrity.
    %__MODULE__{
      state
      | empathy_expression: min(1.0, state.empathy_expression + 0.1),
        ethical_judgment: min(1.0, state.ethical_judgment + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions challenge the trait's empathy and fairness, requiring effort to maintain balance.
    %__MODULE__{
      state
      | empathy_expression: max(0.5, state.empathy_expression - 0.15),
        conflict_resolution: max(0.5, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress can impair the trait's ability to act with integrity and empathy.
    %__MODULE__{
      state
      | decision_making: max(0.6, state.decision_making - 0.2),
        communication_style: max(0.6, state.communication_style - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts test the trait's ability to maintain fairness and empathy, often reducing effectiveness.
    %__MODULE__{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.2),
        ethical_judgment: max(0.7, state.ethical_judgment - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Moral.CompassionateIntegrity.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Moral.CompassionateIntegrity.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    empathy_expression = Map.get(state, :empathy_expression, 0.9)
    _decision_making = Map.get(state, :decision_making, 0.8)
    _ethical_judgment = Map.get(state, :ethical_judgment, 0.85)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.75)
    communication_style = Map.get(state, :communication_style, 0.8)

    """
    Demonstrate compassionate integrity by integrating both empathy and ethics in your interactions.

    Specifically:
    - Maintain a warm and understanding tone, especially when empathy is high.
    - Choose language that is both kind and principled, reflecting your communication style.
    - Frame perspectives with a balance of fairness and compassion.
    - Express emotions sincerely, keeping in mind the current level of empathy expression.
    - Approach interactions with mutual respect, ensuring communication is clear and considerate.
    """
  end
end
