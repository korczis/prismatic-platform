defmodule PrismaticTraits.Cognitive.DecisiveThinking do
  @moduledoc """
  Decisive thinking trait implementation representing a strong inclination towards quick and effective decision-making.

  This trait reflects a tendency toward assertiveness, clarity, and confidence in decision-making processes and influences strategic planning, leadership, and problem-solving.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `leadership_style` - Leadership style (0.0 to 1.0)
  - `strategic_thinking` - Strategic thinking (0.0 to 1.0)
  - `risk_management` - Risk management (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          problem_solving: float(),
          leadership_style: float(),
          strategic_thinking: float(),
          risk_management: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster confidence in decisions and enhance decisiveness.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may introduce doubt and slightly decrease decisiveness.
      negative: 0.8,
      # Conflict situations challenge this trait, often leading to hesitation or reconsideration.
      conflict: 0.7
    },
    decision_urgency: %{
      # High urgency situations amplify the need for quick decision-making.
      high_urgency: 1.3,
      # Baseline
      moderate_urgency: 1.0,
      # Low urgency might lead to overthinking and reduced decisiveness.
      low_urgency: 0.9,
      # Absence of urgency can significantly decrease decision-making drive.
      no_urgency: 0.8
    },
    information_availability: %{
      # Access to complete information supports confident decision-making.
      complete_information: 1.1,
      # Partial information may cause caution and reduce decisiveness.
      partial_information: 0.9,
      # Misinformation can significantly impair decision-making ability.
      misinformation: 0.7,
      # Lack of information drastically hampers decisiveness.
      no_information: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :decisive_thinking,
    # Reflects a strong baseline intensity for decisiveness
    base_strength: 70,
    description: """
    Decisive thinking embodies the ability to make choices confidently and quickly, often under pressure.
    It influences strategic planning, leadership, and effective problem-solving, characterized by a direct communication style and assertive behavior.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Behavioral.Assertiveness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Indecisiveness,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.Cautiousness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :leadership_style,
      :strategic_thinking,
      :risk_management
    ],
    prompt_instructions: """
    Express the trait of decisive thinking with clarity and confidence.

    Specifically:
    - Maintain a confident and assertive tone
    - Use clear and direct language that conveys certainty
    - Frame perspectives with an emphasis on outcomes and goals
    - Express emotions with control, focusing on positive outcomes
    - Approach interactions with a focus on resolution and progress
    """,
    state: [
      decision_making: 0.8,
      problem_solving: 0.75,
      leadership_style: 0.7,
      strategic_thinking: 0.85,
      risk_management: 0.65
    ]

  @impl true
@doc """
Handles the urgent_decision_needed event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DecisiveThinking{}
    iex> event = %{type: :urgent_decision_needed}
    iex> updated_state = PrismaticTraits.Cognitive.DecisiveThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DecisiveThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :urgent_decision_needed}) do

    # Urgent decisions increase the focus and efficiency of decisive thinking, enhancing its effectiveness.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.15),
        strategic_thinking: min(1.0, state.strategic_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge decisiveness, leading to temporary decreases in decision-making capability.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.2),
        leadership_style: max(0.2, state.leadership_style - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :misinformation_detected}) do
    # Encountering misinformation leads to uncertainty, reducing the decisiveness in decision-making processes.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.15),
        risk_management: max(0.2, state.risk_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces confidence and decision-making capabilities, slightly boosting the trait.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        leadership_style: min(1.0, state.leadership_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DecisiveThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DecisiveThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.8)
    _problem_solving = Map.get(state, :problem_solving, 0.75)
    leadership_style = Map.get(state, :leadership_style, 0.7)
    strategic_thinking = Map.get(state, :strategic_thinking, 0.85)
    _risk_management = Map.get(state, :risk_management, 0.65)

    """
    Express decisive thinking by focusing on clear and confident decision-making.

    Specifically:
    - Maintain clarity in communication and assertiveness in tone
    - Direct language towards achieving specific outcomes
    - Emphasize strategic thinking with a focus on future implications
    - Ensure leadership style is proactive and goal-oriented
    - Adapt decision-making processes to reflect confidence and efficiency
    """
  end
end
