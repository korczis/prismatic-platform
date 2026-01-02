defmodule PrismaticTraits.Cognitive.OrganizedThinking do
  @moduledoc """
  Organized_thinking trait implementation representing a systematic and structured approach to processing information.

  This trait reflects a tendency toward logical structuring, prioritization, and systematic analysis, and influences behaviors such as detailed planning, efficient problem-solving, and clear communication.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `information_structuring` - Information structuring (0.0 to 1.0)
  - `prioritization` - Prioritization (0.0 to 1.0)
  - `communication_clarity` - Communication clarity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          problem_solving: float(),
          decision_making: float(),
          information_structuring: float(),
          prioritization: float(),
          communication_clarity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance focus and the ability to organize thoughts clearly
      positive: 1.2,
      # Baseline state where organized thinking operates at normal efficiency
      neutral: 1.0,
      # Negative interactions can disrupt focus, leading to decreased organization
      negative: 0.8,
      # Conflict can cause disarray in thought processes, making organization difficult
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks allow for easy organization and execution
      simple: 1.1,
      # Baseline complexity where organized thinking is adequately utilized
      moderate: 1.0,
      # Complex tasks may challenge organization but can be managed with effort
      complex: 0.9,
      # Chaotic tasks significantly hinder the ability to maintain organized thought
      chaotic: 0.6
    },
    time_pressure: %{
      # Ample time allows for thorough organization and planning
      ample: 1.2,
      # Normal time pressure maintains standard organizational capacity
      moderate: 1.0,
      # Limited time constrains the ability to organize effectively
      limited: 0.8,
      # Urgent situations severely impair organized thinking due to rushed decisions
      urgent: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :organized_thinking,
    base_strength: 70,
    description: """
    This trait represents the ability to structure information logically and systematically.
    It influences behaviors such as methodical planning, strategic decision-making, and precise communication.
    Individuals with high organized thinking tend to excel in environments that require structured processes and clear methodologies.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.DetailOrientation,
      PrismaticTraits.Cognitive.StrategicThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.SpontaneousThinking,
      PrismaticTraits.Cognitive.AdaptiveThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :decision_making,
      :information_structuring,
      :prioritization,
      :communication_clarity
    ],
    prompt_instructions: """
    Express organized_thinking by focusing on structured, logical approaches and clear communication.

    Specifically:
    - Maintain a tone of precision and clarity
    - Use language that is direct and unambiguous
    - Frame perspectives logically, ensuring coherence
    - Express emotions in a controlled and composed manner
    - Approach interactions with a focus on order and efficiency
    """,
    state: [
      problem_solving: 0.8,
      decision_making: 0.75,
      information_structuring: 0.85,
      prioritization: 0.8,
      communication_clarity: 0.9
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.OrganizedThinking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.OrganizedThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.OrganizedThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances confidence in organized thinking, leading to improved structuring and clarity
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        communication_clarity: min(1.0, state.communication_clarity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_scenario}) do
    # High pressure scenarios can disrupt organized thinking, reducing clarity and prioritization abilities
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.2),
        prioritization: max(0.2, state.prioritization - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Complex tasks require more effort, slightly reducing efficiency in organization
    %__MODULE__{
      state
      | information_structuring: max(0.2, state.information_structuring - 0.1),
        problem_solving: max(0.2, state.problem_solving - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.OrganizedThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.OrganizedThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    problem_solving = Map.get(state, :problem_solving, 0.8)
    decision_making = Map.get(state, :decision_making, 0.75)

    """
    Express organized_thinking by focusing on structured methodologies and clear articulation.

    Specifically:
    - Maintain logical consistency in problem solving, ensuring all angles are considered
    - Make decisions with a balance of thorough analysis and strategic foresight
    - Use language that emphasizes clarity and order
    - Frame communication with a structured narrative
    - Approach interactions with a calm, methodical demeanor
    """
  end
end
