defmodule PrismaticTraits.Cognitive.Pragmatic do
  @moduledoc """
  Pragmatic trait implementation representing a practical and solution-oriented mindset.

  This trait reflects a tendency toward realism and efficiency and influences decision-making processes and problem-solving approaches.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `practical_application` - Practical application (0.0 to 1.0)
  - `efficiency_focus` - Efficiency focus (0.0 to 1.0)
  - `resource_utilization` - Resource utilization (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          problem_solving: float(),
          decision_making: float(),
          practical_application: float(),
          efficiency_focus: float(),
          resource_utilization: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost pragmatic thinking by fostering a collaborative environment.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Pragmatic individuals may become more reserved in negative settings.
      negative: 0.8,
      # In conflict, pragmatic thinking might prioritize resolution over emotion.
      conflict: 0.7
    },
    decision_environment: %{
      # Structured environments enhance pragmatic approaches by providing clear parameters.
      structured: 1.3,
      # Ambiguity can challenge pragmatic thinkers but also drive innovative solutions.
      ambiguous: 0.9,
      # In crisis, pragmatic traits can drive decisive and effective action.
      crisis: 1.1,
      # Routine settings allow for consistent application of pragmatic skills.
      routine: 1.0
    },
    resource_availability: %{
      # Abundance allows pragmatic thinkers to explore diverse solutions.
      abundant: 1.2,
      # Limited resources can constrain pragmatic methods but also stimulate resourcefulness.
      limited: 0.9,
      # Uncertainty in resources may lead to cautious and calculated actions.
      uncertain: 0.8,
      # Stability aligns with pragmatic expectations for planning and execution.
      stable: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :pragmatic,
    base_strength: 70,
    description: """
    Pragmatic thinking emphasizes practicality and results-oriented strategies.
    This trait influences behaviors such as prioritizing efficiency, seeking effective solutions, and valuing tangible outcomes in discussions and planning.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Cognitive.AdaptiveThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IdealisticThinking,
      PrismaticTraits.Cognitive.CreativeImagination,
      PrismaticTraits.Cognitive.IntuitivePerception
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :decision_making,
      :practical_application,
      :efficiency_focus,
      :resource_utilization
    ],
    prompt_instructions: """
    Express pragmatic thinking by focusing on practical solutions and efficient execution.

    Specifically:
    - Maintain a straightforward and direct tone
    - Use clear, concise language with minimal abstraction
    - Frame discussions around achievable goals and measurable outcomes
    - Express emotions in a measured and controlled manner, prioritizing facts
    - Approach interactions with a focus on collaboration and resolution
    """,
    state: [
      problem_solving: 0.75,
      decision_making: 0.8,
      practical_application: 0.7,
      efficiency_focus: 0.85,
      resource_utilization: 0.9
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Pragmatic{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Pragmatic.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Pragmatic)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances the confidence and assertiveness in pragmatic approaches.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_constraint}) do
    # Resource constraints challenge pragmatic thinkers but can enhance focus on efficiency.
    %__MODULE__{
      state
      | efficiency_focus: max(0.5, state.efficiency_focus + 0.15),
        resource_utilization: max(0.5, state.resource_utilization - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations might reduce pragmatic effectiveness due to emotional tensions.
    %__MODULE__{
      state
      | problem_solving: max(0.4, state.problem_solving - 0.2),
        practical_application: max(0.5, state.practical_application - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :structured_environment}) do
    # Structured environments reinforce pragmatic approaches by providing clarity.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.15),
        practical_application: min(1.0, state.practical_application + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Pragmatic.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Pragmatic.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    problem_solving = Map.get(state, :problem_solving, 0.7)
    decision_making = Map.get(state, :decision_making, 0.8)
    _practical_application = Map.get(state, :practical_application, 0.7)
    _efficiency_focus = Map.get(state, :efficiency_focus, 0.85)
    _resource_utilization = Map.get(state, :resource_utilization, 0.9)

    """
    Emphasize pragmatic thinking by centering on practical and actionable strategies.

    Specifically:
    - Highlight problem-solving capabilities with a focus on direct results
    - Reinforce decision-making skills by outlining clear criteria for choices
    - Encourage straightforward and factual communication
    - Frame discussions around real-world impacts and efficiencies
    - Maintain a cooperative and goal-oriented interaction style
    """
  end
end
