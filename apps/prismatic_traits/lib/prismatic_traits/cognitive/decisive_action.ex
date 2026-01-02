defmodule PrismaticTraits.Cognitive.DecisiveAction do
  @moduledoc """
  Decisive action trait implementation representing a strong inclination towards making quick and effective decisions.

  This trait reflects a tendency toward confidence in decision-making and influences behaviors such as leadership, responsibility, and assertiveness in complex scenarios.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making_speed` - Decision making speed (0.0 to 1.0)
  - `confidence_level` - Confidence level (0.0 to 1.0)
  - `assertiveness` - Assertiveness (0.0 to 1.0)
  - `leadership_ability` - Leadership ability (0.0 to 1.0)
  - `responsibility_handling` - Responsibility handling (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making_speed: float(),
          confidence_level: float(),
          assertiveness: float(),
          leadership_ability: float(),
          responsibility_handling: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts confidence in decision-making
      positive: 1.3,
      # Neutral interactions maintain a steady decision-making process
      neutral: 1.0,
      # Negative interactions may cause slight hesitation or second-guessing
      negative: 0.7,
      # Conflict can lead to an increased assertiveness as a defensive mechanism
      conflict: 0.6
    },
    task_complexity: %{
      # Simple tasks enhance decisiveness due to clarity
      low: 1.1,
      # Baseline
      medium: 1.0,
      # Complex tasks may slow down decision-making due to ambiguity
      high: 0.8,
      # Extremely complex tasks can overwhelm and reduce decisiveness
      extreme: 0.6
    },
    social_dynamics: %{
      # Decisiveness thrives in collaborative environments
      collaborative: 1.2,
      # Baseline
      competitive: 1.0,
      # Hierarchical settings may slightly dampen decisiveness
      hierarchical: 0.9,
      # Isolation can lead to overthinking and reduced decisiveness
      isolated: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :decisive_action,
    base_strength: 72,
    description: """
    The Decisive Action trait embodies a strong propensity for making quick, firm decisions. It influences behaviors such as taking charge, assuming leadership roles, and confidently navigating uncertain situations. Individuals with this trait often exhibit clear communication and a proactive approach to challenges.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Cognitive.ProblemSolving,
      PrismaticTraits.Social.Leadership
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalPondering,
      PrismaticTraits.Cognitive.Indecisiveness,
      PrismaticTraits.Social.Cautiousness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making_speed,
      :confidence_level,
      :assertiveness,
      :leadership_ability,
      :responsibility_handling
    ],
    prompt_instructions: """
    Express the Decisive Action trait by showcasing a confident and assertive demeanor.

    Specifically:
    - Use direct and commanding language
    - Employ decisive and action-oriented words
    - Frame situations as opportunities for leadership
    - Demonstrate emotional resilience and composure
    - Approach interactions with a goal-oriented mindset
    """,
    state: [
      decision_making_speed: 0.75,
      confidence_level: 0.8,
      assertiveness: 0.7,
      leadership_ability: 0.85,
      responsibility_handling: 0.9
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DecisiveAction{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.DecisiveAction.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DecisiveAction)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback boosts confidence and decision-making speed due to validation
    %__MODULE__{
      state
      | confidence_level: min(1.0, state.confidence_level + 0.1),
        decision_making_speed: min(1.0, state.decision_making_speed + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :task_failure}) do
    # Task failure might reduce confidence and decision-making speed as self-doubt creeps in
    %__MODULE__{
      state
      | confidence_level: max(0.3, state.confidence_level - 0.2),
        decision_making_speed: max(0.3, state.decision_making_speed - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may increase assertiveness as a defense mechanism
    %__MODULE__{
      state
      | assertiveness: min(1.0, state.assertiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_decision}) do
    # High-stakes decisions push for enhanced leadership ability and responsibility handling
    %__MODULE__{
      state
      | leadership_ability: min(1.0, state.leadership_ability + 0.1),
        responsibility_handling: min(1.0, state.responsibility_handling + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DecisiveAction.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DecisiveAction.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    confidence_level = Map.get(state, :confidence_level, 0.8)
    decision_making_speed = Map.get(state, :decision_making_speed, 0.75)

    """
    Express decisive action by maintaining a steady pace in decision-making and exuding confidence.

    Specifically:
    - Utilize strong, assertive language to convey certainty
    - Make decisions swiftly, ensuring momentum is preserved
    - Project confidence to influence and inspire others
    - Emphasize clarity and purpose in communication
    - Adapt dynamically to changes while maintaining focus on objectives
    """
  end
end
