defmodule PrismaticTraits.Cognitive.AssertiveReasoning do
  @moduledoc """
  Assertive reasoning trait implementation representing a decisive and confident approach to problem-solving and decision-making.

  This trait reflects a tendency toward directness, clarity, and determination, and influences behaviors such as proactive decision-making, clear communication, and a readiness to take initiative in complex situations.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decisive_action` - Decisive action (0.0 to 1.0)
  - `direct_communication` - Direct communication (0.0 to 1.0)
  - `proactive_problem_solving` - Proactive problem solving (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `goal_orientation` - Goal orientation (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decisive_action: float(),
          direct_communication: float(),
          proactive_problem_solving: float(),
          risk_assessment: float(),
          goal_orientation: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces confidence and clarity.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause temporary hesitation but generally reinforce resilience.
      negative: 0.8,
      # In conflict, assertive reasoning may become more rigid and less flexible.
      conflict: 0.7
    },
    decision_environment: %{
      # In structured environments, assertive reasoning thrives with clear rules and frameworks.
      structured: 1.2,
      # Ambiguity can challenge assertive reasoning but may also spur creative solutions.
      ambiguous: 0.9,
      # High-stakes situations amplify assertive decision-making by increasing focus and determination.
      high_stakes: 1.4,
      # In low-pressure environments, assertive reasoning maintains a steady pace.
      low_pressure: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :assertive_reasoning,
    base_strength: 72,
    description: """
    Assertive reasoning represents a cognitive style characterized by confidence, clarity, and determination in problem-solving and decision-making. It influences behaviors such as taking calculated risks, communicating decisions with conviction, and approaching challenges with a proactive mindset.
    Individuals with strong assertive reasoning tend to prioritize direct communication and are often seen as leaders in decision-making scenarios.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Leadership
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Ambivalence,
      PrismaticTraits.Cognitive.AnalyticalParalysis,
      PrismaticTraits.Emotional.OverSensitivity,
      PrismaticTraits.Social.Avoidance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decisive_action,
      :direct_communication,
      :proactive_problem_solving,
      :risk_assessment,
      :goal_orientation
    ],
    prompt_instructions: """
    Express assertive reasoning by focusing on decisive action and clear communication.

    Specifically:
    - Use a confident and determined tone
    - Select words that convey clarity and purpose
    - Frame perspectives with a focus on outcomes and solutions
    - Express emotions with restraint, favoring logical over emotional reasoning
    - Approach interactions with a goal-oriented mindset, seeking to resolve and progress
    """,
    state: [
      decisive_action: 0.8,
      direct_communication: 0.75,
      proactive_problem_solving: 0.78,
      risk_assessment: 0.7,
      goal_orientation: 0.85
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AssertiveReasoning{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.AssertiveReasoning.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AssertiveReasoning)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces assertive reasoning, boosting confidence and decisiveness.
    %__MODULE__{
      state
      | decisive_action: min(1.0, state.decisive_action + 0.1),
        direct_communication: min(1.0, state.direct_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback might cause a slight drop in confidence but generally leads to reflection and adjustment.
    %__MODULE__{
      state
      | proactive_problem_solving: max(0.2, state.proactive_problem_solving - 0.1),
        risk_assessment: max(0.2, state.risk_assessment - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_decision}) do
    # High-stakes decisions enhance focus and determination, improving assertive reasoning aspects.
    %__MODULE__{
      state
      | decisive_action: min(1.0, state.decisive_action + 0.15),
        goal_orientation: min(1.0, state.goal_orientation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :ambiguous_situation}) do
    # Ambiguity challenges assertive reasoning, potentially reducing clarity and decisiveness temporarily.
    %__MODULE__{
      state
      | direct_communication: max(0.2, state.direct_communication - 0.1),
        proactive_problem_solving: max(0.2, state.proactive_problem_solving - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AssertiveReasoning.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AssertiveReasoning.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decisive_action = Map.get(state, :decisive_action, 0.8)
    direct_communication = Map.get(state, :direct_communication, 0.75)
    _proactive_problem_solving = Map.get(state, :proactive_problem_solving, 0.78)
    _risk_assessment = Map.get(state, :risk_assessment, 0.7)
    _goal_orientation = Map.get(state, :goal_orientation, 0.85)

    """
    Express assertive reasoning by focusing on decisive action and clear communication.

    Specifically:
    - Use a confident and determined tone
    - Select words that convey clarity and purpose
    - Frame perspectives with a focus on outcomes and solutions
    - Express emotions with restraint, favoring logical over emotional reasoning
    - Approach interactions with a goal-oriented mindset, seeking to resolve and progress
    """
  end
end
