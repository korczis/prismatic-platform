defmodule PrismaticTraits.Cognitive.Assertive do
  @moduledoc """
  Assertive trait implementation representing a strong-willed and confident cognitive style.

  This trait reflects a tendency toward direct communication, decisiveness, and influences behaviors such as taking initiative and leading discussions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  - `leadership` - Leadership (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `risk_taking` - Risk taking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          communication_style: float(),
          leadership: float(),
          problem_solving: float(),
          risk_taking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, assertiveness leads to enhanced leadership and influence
      positive: 1.2,
      # Baseline where assertive traits remain stable and consistent
      neutral: 1.0,
      # In negative interactions, assertiveness may appear as stubbornness or defensiveness
      negative: 0.8,
      # During conflicts, assertiveness can lead to dominance or assertive confrontation
      conflict: 0.7
    },
    social_setting: %{
      # In large groups, assertiveness often leads to taking charge and guiding discussions
      large_group: 1.1,
      # Baseline behavior in small groups
      small_group: 1.0,
      # In one-on-one settings, assertiveness may soften to accommodate personal connection
      one_on_one: 0.9,
      # In unfamiliar settings, assertiveness might decrease due to cautious adaptation
      unfamiliar: 0.8
    },
    task_complexity: %{
      # With high complexity tasks, assertiveness drives problem-solving and decision-making
      high: 1.3,
      # Baseline behavior with medium complexity
      medium: 1.0,
      # Lower task complexity might reduce the need for assertive intervention
      low: 0.9,
      # With unknown complexity, assertiveness may adapt based on emerging challenges
      unknown: 0.85
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :assertive,
    # A strong baseline reflecting confident and decisive nature
    base_strength: 75,
    description: """
    The Assertive trait embodies a confident and decisive cognitive style that is direct and straightforward. 
    It influences behaviors such as taking the lead in discussions, making quick decisions, and expressing opinions boldly.
    Assertive individuals are often seen as leaders who are not afraid to voice their thoughts and take charge of situations.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Decisive,
      PrismaticTraits.Cognitive.Confident,
      PrismaticTraits.Cognitive.Innovative,
      PrismaticTraits.Cognitive.StrategicThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Passive,
      PrismaticTraits.Cognitive.Indecisive,
      PrismaticTraits.Cognitive.Apprehensive,
      PrismaticTraits.Cognitive.Avoidant
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :communication_style,
      :leadership,
      :problem_solving,
      :risk_taking
    ],
    prompt_instructions: """
    Express assertiveness with confidence and clarity.

    Specifically:
    - Use direct and unambiguous language
    - Choose words that convey certainty and determination
    - Frame perspectives with authority and conviction
    - Express emotions with a balance of confidence and empathy
    - Approach interactions with a goal-oriented mindset
    """,
    state: [
      decision_making: 0.85,
      communication_style: 0.8,
      leadership: 0.75,
      problem_solving: 0.8,
      risk_taking: 0.7
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Assertive{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Assertive.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Assertive)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances assertiveness, boosting leadership and decision-making abilities
    %__MODULE__{
      state
      | leadership: min(1.0, state.leadership + 0.15),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can challenge assertiveness, slightly reducing confidence and communication efficacy
    %__MODULE__{
      state
      | communication_style: max(0.5, state.communication_style - 0.1),
        risk_taking: max(0.5, state.risk_taking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may cause assertiveness to manifest as defensiveness, affecting problem-solving negatively
    %__MODULE__{
      state
      | problem_solving: max(0.5, state.problem_solving - 0.2),
        leadership: max(0.5, state.leadership - 0.15)
    }
  end

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Assertive.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Assertive.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.8)
    communication_style = Map.get(state, :communication_style, 0.7)
    _leadership = Map.get(state, :leadership, 0.7)

    """
    Express assertive behavior by focusing on decisive actions and clear communication.

    Specifically:
    - Make decisions swiftly with confidence and authority
    - Use clear and direct language that reflects your assertive nature
    - Approach challenges with a problem-solving mindset, ensuring solutions are both practical and innovative
    - Balance assertiveness with empathy to ensure persuasive and considerate interactions
    - Maintain a confident stance in discussions, guiding conversations towards meaningful outcomes
    """
  end
end
