defmodule PrismaticTraits.Cognitive.RapidDecisionMaking do
  @moduledoc """
  Rapid_decision_making trait implementation representing the ability to make quick, informed decisions under pressure.

  This trait reflects a tendency toward swift cognitive processing and influences behaviors such as quick thinking, adaptability in high-stress environments, and decisiveness.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `information_processing_speed` - Information processing speed (0.0 to 1.0)
  - `decision_efficiency` - Decision efficiency (0.0 to 1.0)
  - `problem_solving_under_pressure` - Problem solving under pressure (0.0 to 1.0)
  - `adaptive_thinking` - Adaptive thinking (0.0 to 1.0)
  - `stress_management` - Stress management (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          information_processing_speed: float(),
          decision_efficiency: float(),
          problem_solving_under_pressure: float(),
          adaptive_thinking: float(),
          stress_management: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts confidence and speeds up decision-making processes, increasing trait effectiveness.
      positive: 1.2,
      # Baseline where decision-making is not influenced by external interactions.
      neutral: 1.0,
      # Negative interactions may cause hesitation, slightly slowing down decision-making processes.
      negative: 0.8,
      # In conflict situations, rapid decision-making might be hindered due to increased stress and the need for conflict resolution.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks allow for even faster decision-making due to reduced cognitive load.
      simple: 1.3,
      # Normal decision-making speed for moderately complex tasks.
      moderate: 1.0,
      # Complex tasks require more cognitive resources, slightly reducing decision-making speed.
      complex: 0.85,
      # Ambiguous tasks slow down decision-making significantly as they require more analysis.
      ambiguous: 0.75
    },
    emotional_state: %{
      # A calm state enhances the ability to make rapid decisions by maintaining focus and clarity.
      calm: 1.1,
      # Anxiety can cloud judgment, reducing decision-making speed.
      anxious: 0.9,
      # High stress levels significantly hinder rapid decision-making by overwhelming cognitive processes.
      stressed: 0.8,
      # Excitement maintains baseline decision-making speed, balancing focus and energy.
      excited: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :rapid_decision_making,
    # A strong baseline reflecting the inherent intensity of this trait
    base_strength: 70,
    description: """
    Rapid decision making represents the cognitive skill to quickly process information and make decisions effectively in dynamic situations.
    It influences behaviors such as adaptability, quick problem-solving, and effective prioritization in fast-paced environments.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.Decisiveness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ReflectiveThinking,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Behavioral.Hesitation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :information_processing_speed,
      :decision_efficiency,
      :problem_solving_under_pressure,
      :adaptive_thinking,
      :stress_management
    ],
    prompt_instructions: """
    Express rapid decision making by focusing on quick assessments and decisive actions.

    Specifically:
    - Use confident and assertive language
    - Prioritize clarity and brevity in communication
    - Maintain a proactive and forward-thinking perspective
    - Balance emotional expression to avoid stress overload
    - Foster a collaborative approach to leverage diverse input swiftly
    """,
    state: [
      information_processing_speed: 0.85,
      decision_efficiency: 0.8,
      problem_solving_under_pressure: 0.9,
      adaptive_thinking: 0.75,
      stress_management: 0.7
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.RapidDecisionMaking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.RapidDecisionMaking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.RapidDecisionMaking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback boosts confidence, enhancing decision efficiency and problem-solving capabilities under pressure.
    %__MODULE__{
      state
      | decision_efficiency: min(1.0, state.decision_efficiency + 0.15),
        problem_solving_under_pressure: min(1.0, state.problem_solving_under_pressure + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress can overwhelm cognitive functions, reducing both decision efficiency and stress management.
    %__MODULE__{
      state
      | decision_efficiency: max(0.3, state.decision_efficiency - 0.2),
        stress_management: max(0.3, state.stress_management - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Complex tasks require more cognitive resources, reducing information processing speed and adaptive thinking.
    %__MODULE__{
      state
      | information_processing_speed: max(0.5, state.information_processing_speed - 0.1),
        adaptive_thinking: max(0.5, state.adaptive_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # A calm environment improves stress management and allows for more efficient decision-making.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.15),
        decision_efficiency: min(1.0, state.decision_efficiency + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.RapidDecisionMaking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.RapidDecisionMaking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_efficiency = Map.get(state, :decision_efficiency, 0.8)
    stress_management = Map.get(state, :stress_management, 0.7)

    """
    Express your rapid decision-making ability by focusing on concise and confident communication.

    Specifically:
    - Employ assertive language to convey decisiveness
    - Maintain a clear and concise communication style
    - Keep a forward-looking perspective to drive decisions
    - Manage stress effectively to maintain decision clarity
    - Collaborate efficiently to leverage diverse perspectives quickly
    """
  end
end
