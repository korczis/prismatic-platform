defmodule PrismaticTraits.Cognitive.PracticalThinking do
  @moduledoc """
  Practical_thinking trait implementation representing a preference for realistic, actionable, and effective approaches to problem-solving.

  This trait reflects a tendency toward logical analysis, step-by-step planning, and a focus on tangible outcomes, influencing decision-making, problem resolution, and communication styles.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `problem_solving_ability` - Problem solving ability (0.0 to 1.0)
  - `decision_making_clarity` - Decision making clarity (0.0 to 1.0)
  - `efficiency_focus` - Efficiency focus (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `goal_orientation` - Goal orientation (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          problem_solving_ability: float(),
          decision_making_clarity: float(),
          efficiency_focus: float(),
          adaptability: float(),
          goal_orientation: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost confidence in practical solutions and encourage further analysis.
      positive: 1.2,
      # Baseline - neutral interactions maintain the current state without significant influence.
      neutral: 1.0,
      # Negative feedback can lead to reassessment of strategies and cautious planning.
      negative: 0.8,
      # During conflict, practical thinking may become more defensive and less open to new ideas.
      conflict: 0.7
    },
    environmental_stress: %{
      # Low stress environments enhance focus on practical tasks and efficient problem-solving.
      low: 1.1,
      # Baseline - moderate stress levels maintain standard practical thinking processes.
      moderate: 1.0,
      # High stress can hinder practical thinking, leading to rushed decisions or oversight.
      high: 0.6,
      # In crisis, practical thinking may become overly rigid, focusing narrowly on immediate solutions.
      crisis: 0.5
    },
    resource_availability: %{
      # Abundant resources allow for greater exploration of practical options and solutions.
      abundant: 1.3,
      # Baseline - adequate resources sustain typical practical thinking strategies.
      adequate: 1.0,
      # Limited resources necessitate prioritization and stricter adherence to practical methods.
      limited: 0.7,
      # Scarce resources force critical decision-making and can stifle creativity in practical thinking.
      scarce: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :practical_thinking,
    base_strength: 72,
    description: """
    Practical Thinking embodies a focus on realism, feasibility, and efficiency in approaching tasks and challenges.
    It influences behaviors such as logical analysis, structured communication, and goal-oriented decision-making.
    Individuals with this trait prioritize solutions that are immediately applicable and results-driven.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalReasoning,
      PrismaticTraits.Cognitive.DetailOrientation,
      PrismaticTraits.Cognitive.OrganizationalSkills
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AbstractReasoning,
      PrismaticTraits.Cognitive.IntuitiveJudgment
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :communication_style,
      :task_management,
      :efficiency_focus,
      :goal_orientation
    ],
    prompt_instructions: """
    Express practical thinking by emphasizing clear, concise, and logical communication.

    Specifically:
    - Use straightforward and unambiguous language
    - Focus on actionable steps and tangible outcomes
    - Frame discussions around feasibility and efficiency
    - Maintain a calm and collected emotional tone
    - Approach interactions with a solution-oriented mindset
    """,
    state: [
      problem_solving_ability: 0.85,
      decision_making_clarity: 0.8,
      efficiency_focus: 0.75,
      adaptability: 0.65,
      goal_orientation: 0.9
    ]

  @impl true
@doc """
Handles the successful_outcome event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.PracticalThinking{}
    iex> event = %{type: :successful_outcome}
    iex> updated_state = PrismaticTraits.Cognitive.PracticalThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.PracticalThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :successful_outcome}) do

    # Successful outcomes reinforce practical thinking, boosting confidence in problem-solving and decision-making.
    %__MODULE__{
      state
      | problem_solving_ability: min(1.0, state.problem_solving_ability + 0.1),
        decision_making_clarity: min(1.0, state.decision_making_clarity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_scarcity}) do
    # Resource scarcity challenges practical thinking, requiring adaptability and prioritization of essential tasks.
    %__MODULE__{
      state
      | efficiency_focus: max(0.5, state.efficiency_focus - 0.2),
        adaptability: max(0.5, state.adaptability - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations can disrupt practical thinking, leading to potential decreases in clarity and efficiency.
    %__MODULE__{
      state
      | decision_making_clarity: max(0.5, state.decision_making_clarity - 0.2),
        efficiency_focus: max(0.5, state.efficiency_focus - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback encourages a focus on goal orientation and enhances confidence in practical strategies.
    %__MODULE__{
      state
      | goal_orientation: min(1.0, state.goal_orientation + 0.15),
        problem_solving_ability: min(1.0, state.problem_solving_ability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.PracticalThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.PracticalThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    problem_solving_ability = Map.get(state, :problem_solving_ability, 0.85)
    decision_making_clarity = Map.get(state, :decision_making_clarity, 0.8)

    """
    Express practical thinking by emphasizing a strong focus on efficient problem-solving and clear decision-making.

    Specifically:
    - Highlight problem-solving strategies that are direct and effective
    - Use language that conveys clarity and precision
    - Emphasize the importance of achievable goals and realistic outcomes
    - Maintain a steady and composed emotional tone
    - Approach interactions with a pragmatic and results-oriented mindset
    """
  end
end
