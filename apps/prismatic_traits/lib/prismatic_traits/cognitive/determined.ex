defmodule PrismaticTraits.Cognitive.Determined do
  @moduledoc """
  Determined trait implementation representing a steadfast commitment to achieving goals despite obstacles.

  This trait reflects a tendency toward persistence, resilience, and focus, and influences behaviors such as problem-solving and decision-making under pressure. It also impacts how individuals manage setbacks and persevere through challenges.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `goal_orientation` - Goal orientation (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `stress_management` - Stress management (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `persistence` - Persistence (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          goal_orientation: float(),
          problem_solving: float(),
          stress_management: float(),
          decision_making: float(),
          persistence: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts determination by reinforcing confidence and motivation.
      positive: 1.3,
      # Baseline determination level in neutral settings.
      neutral: 1.0,
      # Negative interactions slightly reduce determination but can be used as motivation to prove oneself.
      negative: 0.9,
      # During conflict, determination may waver, but often transforms into a drive to resolve issues.
      conflict: 0.75
    },
    task_complexity: %{
      # Simple tasks can enhance determination as they offer quick wins.
      simple: 1.1,
      # Baseline determination level for moderately complex tasks.
      moderate: 1.0,
      # Challenging tasks enhance determination as they engage problem-solving skills.
      challenging: 1.2,
      # Overwhelming tasks may temporarily reduce determination if not managed properly.
      overwhelming: 0.8
    },
    emotional_state: %{
      # A calm emotional state enhances focus and determination.
      calm: 1.2,
      # Stress can hinder determination by causing distraction and fatigue.
      stressed: 0.85,
      # High motivation significantly boosts determination by providing energy and focus.
      motivated: 1.4,
      # Apathy drastically decreases determination as it undermines the desire to achieve.
      apathetic: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :determined,
    base_strength: 70,
    description: """
    The Determined trait embodies a strong will to succeed and the persistence required to overcome obstacles.
    Individuals with this trait are characterized by their focus on goals, resilience in the face of setbacks,
    and a proactive approach to problem-solving. They often exhibit decisive communication styles and a tenacious attitude towards challenges.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Resilient,
      PrismaticTraits.Cognitive.Focused,
      PrismaticTraits.Cognitive.StrategicThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Passive,
      PrismaticTraits.Cognitive.Indecisive,
      PrismaticTraits.Cognitive.Procrastinative
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_orientation,
      :problem_solving,
      :stress_management,
      :decision_making,
      :persistence
    ],
    prompt_instructions: """
    Express determination by focusing on a clear path to achieving objectives.

    Specifically:
    - Use assertive and confident language
    - Highlight the importance of persistence and resilience
    - Frame challenges as opportunities for growth
    - Express emotions with controlled intensity
    - Approach interactions with a solution-oriented mindset
    """,
    state: [
      goal_orientation: 0.9,
      problem_solving: 0.85,
      stress_management: 0.7,
      decision_making: 0.8,
      persistence: 0.95
    ]

  @impl true
@doc """
Handles the goal_achieved event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Determined{}
    iex> event = %{type: :goal_achieved}
    iex> updated_state = PrismaticTraits.Cognitive.Determined.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Determined)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :goal_achieved}) do

    # Achieving a goal reinforces the determined trait, boosting aspects related to goal orientation and persistence.
    %__MODULE__{
      state
      | goal_orientation: min(1.0, state.goal_orientation + 0.1),
        persistence: min(1.0, state.persistence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback_encountered}) do
    # Encountering a setback challenges determination, but also provides an opportunity to strengthen problem-solving skills.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        stress_management: max(0.5, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolved}) do
    # Resolving a conflict boosts determination by enhancing stress management and decision-making skills.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.15),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :prolonged_stress}) do
    # Prolonged stress can erode determination by affecting stress management and persistence.
    %__MODULE__{
      state
      | stress_management: max(0.4, state.stress_management - 0.2),
        persistence: max(0.7, state.persistence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Determined.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Determined.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    goal_orientation = Map.get(state, :goal_orientation, 0.9)
    persistence = Map.get(state, :persistence, 0.95)

    """
    Express determination by emphasizing a steadfast commitment to objectives.

    For example:
    Focus on achieving milestones with unwavering resolve and clarity.

    Specifically:
    - Maintain a clear and consistent focus on goals
    - Highlight resilience in overcoming setbacks
    - Use language that conveys confidence and decisiveness
    - Frame obstacles as chances for development and growth
    - Engage with others in a direct, solution-focused manner
    """
  end
end
