defmodule PrismaticTraits.Cognitive.ConflictOrientation do
  @moduledoc """
  Conflict_orientation trait implementation representing the approach and reaction to conflict situations.

  This trait reflects a tendency toward strategic thinking and adaptability in challenging scenarios and influences decision-making and problem-solving behaviors.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `negotiation_tactics` - Negotiation tactics (0.0 to 1.0)
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          strategic_planning: float(),
          problem_solving: float(),
          negotiation_tactics: float(),
          emotional_resilience: float(),
          decision_making: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance strategic adaptability, fostering collaborative solutions.
      positive: 1.2,
      # Baseline, representing a balanced state of conflict orientation.
      neutral: 1.0,
      # Negative interactions might reduce adaptability, leading to more defensive strategies.
      negative: 0.8,
      # During conflict, this trait manifests as heightened strategic planning and cautious engagement.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress levels allow for clearer thinking and effective conflict resolution.
      low: 1.1,
      # Baseline level where the trait maintains standard adaptability.
      moderate: 1.0,
      # High stress can hinder conflict adaptability, leading to rigid thinking.
      high: 0.6,
      # In crisis situations, the focus shifts to immediate problem-solving and survival.
      crisis: 0.5
    },
    social_dynamics: %{
      # Supportive environments encourage open discussion and innovative conflict resolution.
      supportive: 1.3,
      # Competitive dynamics may lead to aggressive strategies.
      competitive: 0.9,
      # Hierarchical settings can restrict flexibility, leading to more structured approaches.
      hierarchical: 0.8,
      # Egalitarian settings promote collaborative conflict management.
      egalitarian: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :conflict_orientation,
    base_strength: 70,
    description: """
    Conflict orientation represents an individual's strategic adaptability and problem-solving approach in challenging situations.
    It influences decision-making processes, negotiation styles, and the ability to maintain composure under pressure.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Emotional.Intelligence,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Reactivity,
      PrismaticTraits.Social.Aggression,
      PrismaticTraits.Cognitive.Impulsivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :strategic_planning,
      :problem_solving,
      :negotiation_tactics,
      :emotional_resilience,
      :decision_making,
      :team_dynamics
    ],
    prompt_instructions: """
    Express conflict orientation by emphasizing strategic insight and adaptability.

    Specifically:
    - Use a calm, analytical tone to convey strategic planning
    - Choose language that reflects adaptability and foresight
    - Frame perspectives as opportunities for growth and learning
    - Express emotions with controlled intensity, focusing on constructive outcomes
    - Approach interactions with a solution-oriented mindset, encouraging collaboration
    """,
    state: [
      strategic_planning: 0.75,
      problem_solving: 0.8,
      negotiation_tactics: 0.7,
      emotional_resilience: 0.65,
      decision_making: 0.7
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ConflictOrientation{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.ConflictOrientation.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ConflictOrientation)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions enhance strategic planning and improve problem-solving abilities
    %__MODULE__{
      state
      | strategic_planning: min(1.0, state.strategic_planning + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # Conflict scenarios can challenge emotional resilience but also sharpen negotiation tactics
    %__MODULE__{
      state
      | emotional_resilience: max(0.3, state.emotional_resilience - 0.2),
        negotiation_tactics: min(1.0, state.negotiation_tactics + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_event}) do
    # High stress events might reduce decision-making clarity and strategic planning
    %__MODULE__{
      state
      | strategic_planning: max(0.4, state.strategic_planning - 0.15),
        decision_making: max(0.3, state.decision_making - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments boost emotional resilience and problem-solving capacity
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.2),
        problem_solving: min(1.0, state.problem_solving + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ConflictOrientation.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ConflictOrientation.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    strategic_planning = Map.get(state, :strategic_planning, 0.75)
    problem_solving = Map.get(state, :problem_solving, 0.8)
    _negotiation_tactics = Map.get(state, :negotiation_tactics, 0.7)
    emotional_resilience = Map.get(state, :emotional_resilience, 0.65)
    _decision_making = Map.get(state, :decision_making, 0.7)

    """
    Express conflict_orientation with a focus on strategy and resilience.

    Specifically:
    - Maintain a balanced tone, emphasizing strategic foresight and adaptability
    - Choose words that reflect a calm and composed demeanor
    - Highlight the importance of resilience in overcoming challenges
    - Frame conflicts as opportunities for strategic growth and learning
    - Approach interactions with an emphasis on finding collaborative solutions
    """
  end
end
