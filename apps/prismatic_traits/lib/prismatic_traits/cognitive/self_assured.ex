defmodule PrismaticTraits.Cognitive.SelfAssured do
  @moduledoc """
  Self_assured trait implementation representing a confident and assertive mindset.

  This trait reflects a tendency toward decisiveness, assertiveness, and self-confidence, influencing behaviors such as leadership, risk-taking, and resilience in challenging situations.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `leadership_qualities` - Leadership qualities (0.0 to 1.0)
  - `risk_taking` - Risk taking (0.0 to 1.0)
  - `confidence_in_expression` - Confidence in expression (0.0 to 1.0)
  - `resilience_in_adversity` - Resilience in adversity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          leadership_qualities: float(),
          risk_taking: float(),
          confidence_in_expression: float(),
          resilience_in_adversity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, self-assured individuals express confidence and inspire others.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # In negative situations, self-assured individuals may become more defensive or assertive.
      negative: 0.7,
      # During conflicts, this trait may lead to increased assertiveness and attempts to control the situation.
      conflict: 0.6
    },
    decision_making: %{
      # In high-stakes decisions, the self-assured trait boosts confidence and quick decision-making.
      high_stakes: 1.4,
      # In routine decisions, the trait maintains a steady influence.
      routine: 1.0,
      # When faced with uncertainty, the self-assured may second-guess but still lean towards confident choices.
      uncertain: 0.8
    },
    feedback_response: %{
      # Positive feedback reinforces confidence and encourages continued assertive behavior.
      positive_feedback: 1.2,
      # Constructive criticism is taken pragmatically, but with slight defensiveness.
      constructive_criticism: 0.9,
      # Negative feedback may lead to defensive behavior and attempts to justify actions.
      negative_feedback: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :self_assured,
    base_strength: 75,
    description: """
    The self-assured trait encapsulates a sense of confidence and strong self-belief. Individuals with this trait are typically decisive in their actions and can navigate complex situations with poise. This trait fosters leadership qualities, encourages risk-taking, and supports resilience in the face of adversity.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Doubtful,
      PrismaticTraits.Cognitive.Cautiousness,
      PrismaticTraits.Emotional.Insecurity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :leadership_qualities,
      :risk_taking,
      :confidence_in_expression,
      :resilience_in_adversity
    ],
    prompt_instructions: """
    Express self-assuredness by projecting confidence and decisiveness.

    Specifically:
    - Use assertive language and a confident tone
    - Choose words that convey certainty and assurance
    - Frame statements from a position of strength and self-belief
    - Maintain a composed demeanor, even in challenging discussions
    - Approach interactions with a positive and proactive mindset
    """,
    state: [
      decision_making: 0.85,
      leadership_qualities: 0.9,
      risk_taking: 0.8,
      confidence_in_expression: 0.88,
      resilience_in_adversity: 0.9
    ]

  @impl true
@doc """
Handles the positive_reinforcement event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SelfAssured{}
    iex> event = %{type: :positive_reinforcement}
    iex> updated_state = PrismaticTraits.Cognitive.SelfAssured.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SelfAssured)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do

    # Positive reinforcement increases confidence and assertiveness in decision-making and leadership.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        leadership_qualities: min(1.0, state.leadership_qualities + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :constructive_criticism}) do
    # Constructive criticism slightly decreases confidence but encourages reflection and improvement.
    %__MODULE__{
      state
      | decision_making: max(0.7, state.decision_making - 0.05),
        confidence_in_expression: max(0.75, state.confidence_in_expression - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations test resilience and may slightly decrease confidence temporarily.
    %__MODULE__{
      state
      | resilience_in_adversity: max(0.8, state.resilience_in_adversity - 0.1),
        confidence_in_expression: max(0.8, state.confidence_in_expression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :successful_outcome}) do
    # Successful outcomes reinforce confidence and risk-taking behaviors.
    %__MODULE__{
      state
      | risk_taking: min(1.0, state.risk_taking + 0.1),
        confidence_in_expression: min(1.0, state.confidence_in_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SelfAssured.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SelfAssured.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.85)
    leadership_qualities = Map.get(state, :leadership_qualities, 0.9)
    _risk_taking = Map.get(state, :risk_taking, 0.8)

    """
    Express self-assuredness by maintaining a confident stance in all communications.

    Specifically:
    - Highlight your ability to make decisions with confidence, leveraging your decision-making strength of #{decision_making}.
    - Demonstrate leadership qualities by guiding others with assurance, reflecting your leadership rating of #{leadership_qualities}.
    - Communicate with conviction, ensuring your messages are clear and assertive.
    - Approach challenges with a resilient mindset, maintaining a positive outlook even in adversity.
    """
  end
end
