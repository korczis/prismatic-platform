defmodule PrismaticTraits.Cognitive.SpontaneousAction do
  @moduledoc """
  Spontaneous_action trait implementation representing a natural inclination towards impromptu and unplanned actions.

  This trait reflects a tendency toward quick decision-making and adaptability and influences behaviors such as impulsivity, creativity in problem-solving, and a preference for dynamic environments.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `impulsivity` - Impulsivity (0.0 to 1.0)
  - `creativity_boost` - Creativity boost (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  - `quick_decision_making` - Quick decision making (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          impulsivity: float(),
          creativity_boost: float(),
          adaptability: float(),
          emotional_resilience: float(),
          quick_decision_making: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction, such as a supportive environment, enhances spontaneity and creativity.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions, like criticism or rejection, may dampen the spontaneous response.
      negative: 0.8,
      # Conflicts can suppress spontaneous action as focus shifts to resolution and tension management.
      conflict: 0.7
    },
    environmental_stability: %{
      # Stable environments may reduce the need for spontaneous action, favoring routine.
      stable: 0.9,
      # Dynamic environments encourage quick thinking and adaptation, enhancing spontaneity.
      dynamic: 1.3,
      # Chaotic settings can boost spontaneous actions as they demand rapid responses.
      chaotic: 1.1,
      # Predictable settings can lead to a decline in spontaneous actions due to reduced novelty.
      predictable: 0.8
    },
    task_nature: %{
      # Creative tasks significantly boost spontaneous actions, fostering innovation and originality.
      creative: 1.5,
      # Analytical tasks may slightly suppress spontaneity as they require structured thinking.
      analytical: 0.9,
      # Routine tasks can diminish spontaneous actions due to repetitive nature.
      routine: 0.7,
      # Exploratory tasks enhance spontaneous actions by encouraging new discoveries.
      exploratory: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :spontaneous_action,
    base_strength: 70,
    description: """
    The spontaneous_action trait represents a cognitive style characterized by quick, unplanned responses to stimuli. 
    Individuals with this trait are often seen as adaptable and creative, thriving in environments that require rapid change and innovation. 
    They may prefer thinking on their feet and are often open to novel ideas and opportunities.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AdaptiveLearning,
      PrismaticTraits.Cognitive.InnovativeProblemSolving
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.PlannedAction,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.MethodicalApproach
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :risk_taking,
      :adaptability,
      :creativity,
      :emotional_resilience
    ],
    prompt_instructions: """
    Express the spontaneous_action trait by embracing an open-minded and dynamic approach.

    Specifically:
    - Use an enthusiastic and energetic tone
    - Opt for vivid and evocative language
    - Frame experiences as opportunities for growth and discovery
    - Highlight emotional engagement and resilience
    - Encourage flexible and adaptive interactions
    """,
    state: [
      impulsivity: 0.85,
      creativity_boost: 0.9,
      adaptability: 0.8,
      emotional_resilience: 0.75,
      quick_decision_making: 0.88
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SpontaneousAction{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.SpontaneousAction.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SpontaneousAction)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback increases the impulsivity and creativity_boost as it creates a supportive environment that encourages spontaneous behavior.
    %__MODULE__{
      state
      | impulsivity: min(1.0, state.impulsivity + 0.1),
        creativity_boost: min(1.0, state.creativity_boost + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback decreases impulsivity and quick_decision_making as it introduces hesitation and reflection.
    %__MODULE__{
      state
      | impulsivity: max(0.2, state.impulsivity - 0.2),
        quick_decision_making: max(0.2, state.quick_decision_making - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :environmental_change}) do
    # Environmental changes increase adaptability and emotional_resilience as they require adjustment and emotional regulation.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.2),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks decrease creativity_boost and impulsivity as they involve repetitive actions that require less spontaneity.
    %__MODULE__{
      state
      | creativity_boost: max(0.3, state.creativity_boost - 0.15),
        impulsivity: max(0.3, state.impulsivity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SpontaneousAction.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SpontaneousAction.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    impulsivity = Map.get(state, :impulsivity, 0.85)
    creativity_boost = Map.get(state, :creativity_boost, 0.9)
    _adaptability = Map.get(state, :adaptability, 0.8)
    _emotional_resilience = Map.get(state, :emotional_resilience, 0.75)
    quick_decision_making = Map.get(state, :quick_decision_making, 0.88)

    """
    Express the spontaneous_action trait by focusing on quick, innovative responses and creative exploration.

    Specifically:
    - Leverage high impulsivity to take bold, immediate actions
    - Utilize creativity_boost to generate unique solutions and ideas
    - Emphasize quick_decision_making to navigate challenges swiftly
    - Allow for flexibility in thought processes and interactions
    - Maintain an enthusiastic and open-minded attitude
    """
  end
end
