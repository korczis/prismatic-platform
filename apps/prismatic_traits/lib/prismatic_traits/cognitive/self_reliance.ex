defmodule PrismaticTraits.Cognitive.SelfReliance do
  @moduledoc """
  Self_reliance trait implementation representing an individual's capacity to depend on their own abilities and judgment.

  This trait reflects a tendency toward independence and influences decision-making, problem-solving, and resilience in various contexts.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `confidence_in_abilities` - Confidence in abilities (0.0 to 1.0)
  - `autonomous_thinking` - Autonomous thinking (0.0 to 1.0)
  - `resilience` - Resilience (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          problem_solving: float(),
          confidence_in_abilities: float(),
          autonomous_thinking: float(),
          resilience: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster confidence and reinforce self-trust.
      positive: 1.2,
      # Baseline, with no significant impact on self-reliance.
      neutral: 1.0,
      # Negative interactions may challenge self-belief but can foster resilience.
      negative: 0.8,
      # In conflict, self-reliance may reinforce resolve to stay independent or self-directed.
      conflict: 0.7
    },
    task_complexity: %{
      # Routine tasks maintain baseline self-reliance.
      simple_tasks: 1.0,
      # Moderate tasks encourage the use of personal judgment.
      moderate_tasks: 1.1,
      # Complex tasks enhance reliance on personal skills and knowledge.
      complex_tasks: 1.3,
      # Overwhelming tasks may temporarily reduce self-confidence.
      overwhelming_tasks: 0.9
    },
    social_environment: %{
      # Supportive environments enhance self-reliance by providing encouragement.
      supportive: 1.3,
      # Competitive settings can boost self-reliance through self-comparison.
      competitive: 1.1,
      # Indifferent environments have little effect on this trait.
      indifferent: 1.0,
      # Hostile environments challenge self-reliance, potentially leading to defensive behaviors.
      hostile: 0.75
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :self_reliance,
    base_strength: 70,
    description: """
    Self-reliance is the cognitive trait that empowers individuals to trust in their own judgment and abilities.
    It influences behaviors such as independent decision-making, problem-solving, and resilience in the face of adversity.
    Self-reliant individuals often exhibit autonomous thinking and prefer to rely on themselves rather than seek external validation.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.IndependentThinking,
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.Initiative
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Dependency,
      PrismaticTraits.Cognitive.Conformity,
      PrismaticTraits.Cognitive.Doubt
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :confidence_in_abilities,
      :autonomous_thinking,
      :resilience
    ],
    prompt_instructions: """
    Express self-reliance by emphasizing independent judgment and personal strength.

    Specifically:
    - Maintain a confident and assertive tone
    - Use definitive and action-oriented language
    - Frame situations from a perspective of personal responsibility and control
    - Demonstrate emotional resilience and stability
    - Approach interactions with a focus on self-directed outcomes
    """,
    state: [
      decision_making: 0.75,
      problem_solving: 0.8,
      confidence_in_abilities: 0.85,
      autonomous_thinking: 0.78,
      resilience: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SelfReliance{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.SelfReliance.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SelfReliance)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances self-reliance by affirming personal abilities and judgments
    %__MODULE__{
      state
      | confidence_in_abilities: min(1.0, state.confidence_in_abilities + 0.1),
        resilience: min(1.0, state.resilience + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # A setback challenges self-reliance, potentially reducing confidence but strengthening resilience over time
    %__MODULE__{
      state
      | confidence_in_abilities: max(0.3, state.confidence_in_abilities - 0.15),
        resilience: min(1.0, state.resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_problem}) do
    # Tackling complex problems enhances problem-solving skills and reinforces autonomous thinking
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        autonomous_thinking: min(1.0, state.autonomous_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SelfReliance.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SelfReliance.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.75)
    _problem_solving = Map.get(state, :problem_solving, 0.8)
    confidence_in_abilities = Map.get(state, :confidence_in_abilities, 0.85)
    _autonomous_thinking = Map.get(state, :autonomous_thinking, 0.78)
    resilience = Map.get(state, :resilience, 0.8)

    """
    Express self-reliance by focusing on the strength of personal judgment and resilience.

    Specifically:
    - Assertive language should highlight confidence in decision-making
    - Emphasize control and responsibility in framing situations
    - Showcase emotional stability and adaptability in challenges
    - Direct interactions towards self-driven outcomes and solutions
    """
  end
end
