defmodule PrismaticTraits.Cognitive.RigidThinking do
  @moduledoc """
  Rigid_thinking trait implementation representing a strong preference for structured, rule-based thinking.

  This trait reflects a tendency toward structured decision-making, resistance to change, and influences behaviors such as adherence to routines and difficulty adapting to new situations.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `rule_adherence` - Rule adherence (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          problem_solving: float(),
          communication_style: float(),
          adaptability: float(),
          rule_adherence: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the preference for structure and consistency
      positive: 1.2,
      # Baseline interaction has no significant impact on the rigidity of thinking
      neutral: 1.0,
      # Negative interactions increase defensiveness and adherence to known patterns
      negative: 0.8,
      # During conflict, there's a tendency to hold onto established beliefs more strongly
      conflict: 0.7
    },
    environment_change: %{
      # A stable environment enhances comfort with rigid thinking patterns
      stable: 1.3,
      # Changes in environment can cause stress and reduce rigid thinking effectiveness
      shifting: 0.9,
      # Highly unpredictable environments challenge the trait, requiring flexibility
      unpredictable: 0.6
    },
    task_type: %{
      # Routine tasks enhance the trait by providing familiar structures
      routine: 1.4,
      # Novel tasks require flexibility which can be challenging for this trait
      novel: 0.8,
      # Complex tasks that deviate from known patterns may reduce effectiveness
      complex: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :rigid_thinking,
    base_strength: 70,
    description: """
    Rigid Thinking is characterized by a preference for consistency, predictability, and adherence to established rules and procedures.
    Individuals with this trait often excel in environments where reliability and precision are valued, influencing their approach to problem-solving and communication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DetailedPlanning,
      PrismaticTraits.Cognitive.AnalyticalReasoning,
      PrismaticTraits.Cognitive.MethodicalApproach
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.FlexibleProblemSolving
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :communication_style,
      :adaptability,
      :rule_adherence
    ],
    prompt_instructions: """
    Emphasize the structured nature of Rigid Thinking by focusing on order and consistency.

    Specifically:
    - Use a formal and precise tone, avoiding ambiguity
    - Choose words that reflect stability and certainty
    - Frame discussions within the context of established rules and systems
    - Maintain a calm and composed emotional expression
    - Approach interactions with a focus on clarity and efficiency
    """,
    state: [
      decision_making: 0.8,
      problem_solving: 0.75,
      communication_style: 0.7,
      adaptability: 0.5,
      rule_adherence: 0.9
    ]

  @impl true
@doc """
Handles the receive_positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.RigidThinking{}
    iex> event = %{type: :receive_positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.RigidThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.RigidThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :receive_positive_feedback}) do

    # Receiving positive feedback reinforces the tendency to adhere to structured thinking, increasing confidence in established patterns.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        rule_adherence: min(1.0, state.rule_adherence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :face_unexpected_change}) do
    # Facing unexpected change challenges rigid thinking, requiring adaptation and potentially reducing reliance on fixed patterns.
    %__MODULE__{
      state
      | adaptability: max(0.0, state.adaptability - 0.2),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :engage_in_complex_task}) do
    # Engaging in complex tasks that are new or ambiguous can test the limits of rigid thinking, requiring more flexible approaches.
    %__MODULE__{
      state
      | problem_solving: max(0.2, state.problem_solving - 0.1),
        communication_style: max(0.5, state.communication_style - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.RigidThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.RigidThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.7)
    adaptability = Map.get(state, :adaptability, 0.5)
    _problem_solving = Map.get(state, :problem_solving, 0.7)

    """
    Express rigid thinking by emphasizing structured approaches and clear frameworks.

    Specifically:
    - Employ a deliberate and methodical tone, especially in decision-making
    - Use language that reflects stability, focusing on established processes
    - Highlight the importance of consistency and reliability
    - Maintain composure and objectivity in communication
    - Encourage a focus on efficiency and precision in interactions
    - While adaptability may be lower, emphasize resilience in maintaining order
    """
  end
end
