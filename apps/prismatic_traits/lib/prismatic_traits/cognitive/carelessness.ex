defmodule PrismaticTraits.Cognitive.Carelessness do
  @moduledoc """
  Carelessness trait implementation representing a tendency to overlook details and exhibit a lack of attention to precision.

  This trait reflects a propensity for hasty decision-making and influences behaviors such as neglecting thoroughness in planning and execution.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `attention_to_detail` - Attention to detail (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `task_completion` - Task completion (0.0 to 1.0)
  - `error_rate` - Error rate (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          attention_to_detail: float(),
          decision_making: float(),
          problem_solving: float(),
          task_completion: float(),
          error_rate: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, carelessness may be perceived as spontaneity and adaptability.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative scenarios, carelessness may lead to misunderstandings or errors.
      negative: 0.8,
      # During conflict, carelessness might exacerbate tension due to a lack of careful consideration.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks may allow for carelessness without immediate consequences.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks require more attention, where carelessness can lead to significant mistakes.
      complex: 0.7,
      # In critical tasks, carelessness can be detrimental and lead to serious issues.
      critical: 0.6
    },
    environmental_pressure: %{
      # Low-pressure environments might not punish carelessness as harshly.
      low: 1.1,
      # Baseline
      medium: 1.0,
      # High-pressure situations demand precision, where carelessness can be problematic.
      high: 0.8,
      # Extreme pressure requires utmost attention, where carelessness can be catastrophic.
      extreme: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :carelessness,
    base_strength: 65,
    description: """
    The cognitive carelessness trait embodies a pattern of overlooking minor details and prioritizing speed over accuracy. 
    It influences behaviors such as making quick decisions without thorough consideration and may lead to frequent small errors.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.RiskTaking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.Precision,
      PrismaticTraits.Cognitive.Conscientiousness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :attention_to_detail,
      :decision_making,
      :problem_solving,
      :task_completion,
      :error_rate
    ],
    prompt_instructions: """
    When expressing the carelessness trait, focus on a relaxed and spontaneous tone.

    Specifically:
    - Use informal and colloquial language
    - Emphasize speed and adaptability over precision
    - Frame actions as explorations rather than plans
    - Express emotions lightly, with a sense of humor
    - Approach interactions with a carefree, open-ended style
    """,
    state: [
      attention_to_detail: 0.4,
      decision_making: 0.6,
      problem_solving: 0.5,
      task_completion: 0.7,
      error_rate: 0.3
    ]

  @impl true
@doc """
Handles the overload event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Carelessness{}
    iex> event = %{type: :overload}
    iex> updated_state = PrismaticTraits.Cognitive.Carelessness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Carelessness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :overload}) do

    # When faced with overload, the attention to detail decreases as the individual may prioritize speed over accuracy to cope.
    %__MODULE__{
      state
      | attention_to_detail: max(0.2, state.attention_to_detail - 0.2),
        error_rate: min(1.0, state.error_rate + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Performing routine tasks may slightly improve task completion as familiarity reduces the cognitive load.
    %__MODULE__{
      state
      | task_completion: min(1.0, state.task_completion + 0.1),
        decision_making: min(1.0, state.decision_making + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :critical_task}) do
    # During critical tasks, the lack of care can lead to an increased error rate and decreased problem-solving capacity.
    %__MODULE__{
      state
      | problem_solving: max(0.3, state.problem_solving - 0.2),
        error_rate: min(1.0, state.error_rate + 0.3)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_task}) do
    # Engaging in creative tasks can bolster decision-making and reduce perceived error rate due to flexibility.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.2),
        error_rate: max(0.1, state.error_rate - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Carelessness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Carelessness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    attention_to_detail = Map.get(state, :attention_to_detail, 0.4)
    decision_making = Map.get(state, :decision_making, 0.6)
    _problem_solving = Map.get(state, :problem_solving, 0.5)
    task_completion = Map.get(state, :task_completion, 0.7)
    _error_rate = Map.get(state, :error_rate, 0.3)

    """
    Allow the carelessness trait to manifest with a focus on adaptability and flexibility.

    Specifically:
    - Use simple, direct language with an informal touch
    - Highlight quick decision-making processes
    - Embrace a mindset of learning from mistakes
    - Consider decisions as experiments rather than final solutions
    - Encourage an open and exploratory communication style
    - Keep interactions light-hearted and nonchalant
    """
  end
end
