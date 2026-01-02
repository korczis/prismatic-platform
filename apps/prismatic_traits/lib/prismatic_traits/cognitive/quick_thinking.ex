defmodule PrismaticTraits.Cognitive.QuickThinking do
  @moduledoc """
  Quick_thinking trait implementation representing the ability to rapidly process information and make decisions.

  This trait reflects a tendency toward rapid cognition and adaptability, influencing spontaneous decision-making and efficient problem-solving abilities.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making_speed` - Decision making speed (0.0 to 1.0)
  - `problem_solving_efficiency` - Problem solving efficiency (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `information_processing` - Information processing (0.0 to 1.0)
  - `spontaneous_reaction` - Spontaneous reaction (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making_speed: float(),
          problem_solving_efficiency: float(),
          adaptability: float(),
          information_processing: float(),
          spontaneous_reaction: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions stimulate and enhance quick thinking, leading to faster processing.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can cause hesitation, slightly slowing cognitive processes.
      negative: 0.8,
      # Conflict tends to disrupt quick thinking, causing delays as focus is split.
      conflict: 0.7
    },
    task_complexity: %{
      # Quick thinking thrives in simple tasks, enhancing speed.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks require more deliberation, slightly reducing speed.
      complex: 0.9,
      # In chaotic situations, quick thinking can be overwhelmed, slowing down decision-making.
      chaotic: 0.75
    },
    environment_stability: %{
      # Baseline
      stable: 1.0,
      # A changing environment can spur quick thinking to adapt rapidly.
      changing: 1.1,
      # Unstable environments can distract, reducing effectiveness.
      unstable: 0.85,
      # Unpredictable settings challenge quick thinking, creating cognitive delays.
      unpredictable: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :quick_thinking,
    base_strength: 70,
    description: """
    Quick Thinking is characterized by the ability to swiftly process information and make decisions on the fly.
    It influences behaviors such as spontaneous decision-making, efficient adaptation to new information, and rapid response to dynamic situations.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AdaptiveLearning,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Charismatic
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.DeliberativeThinking,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Social.Reserved
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making_speed,
      :problem_solving_efficiency,
      :adaptability,
      :information_processing,
      :spontaneous_reaction
    ],
    prompt_instructions: """
    Express quick thinking through concise and direct communication. 

    Specifically:
    - Use active and dynamic language to convey decisiveness.
    - Choose words that reflect clarity and precision.
    - Frame ideas from a forward-thinking perspective.
    - Exude confidence and optimism in emotional expression.
    - Engage with others through an assertive and open approach.
    """,
    state: [
      decision_making_speed: 0.85,
      problem_solving_efficiency: 0.8,
      adaptability: 0.9,
      information_processing: 0.9,
      spontaneous_reaction: 0.88
    ]

  @impl true
@doc """
Handles the stimulating_challenge event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.QuickThinking{}
    iex> event = %{type: :stimulating_challenge}
    iex> updated_state = PrismaticTraits.Cognitive.QuickThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.QuickThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :stimulating_challenge}) do

    # Stimulating challenges boost quick thinking, leading to enhanced decision-making and processing.
    %__MODULE__{
      state
      | decision_making_speed: min(1.0, state.decision_making_speed + 0.15),
        information_processing: min(1.0, state.information_processing + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress can overwhelm quick thinking, reducing speed and efficiency.
    %__MODULE__{
      state
      | decision_making_speed: max(0.2, state.decision_making_speed - 0.2),
        problem_solving_efficiency: max(0.2, state.problem_solving_efficiency - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes can either sharpen or dull quick thinking depending on adaptability.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.1),
        spontaneous_reaction: min(1.0, state.spontaneous_reaction + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks may dull quick thinking over time as they require less stimulation.
    %__MODULE__{
      state
      | decision_making_speed: max(0.2, state.decision_making_speed - 0.1),
        adaptability: max(0.2, state.adaptability - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.QuickThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.QuickThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making_speed = Map.get(state, :decision_making_speed, 0.8)
    spontaneous_reaction = Map.get(state, :spontaneous_reaction, 0.85)

    """
    Demonstrate quick thinking by embracing agility and innovation in your approach.

    Specifically:
    - Keep your communication crisp and impactful, showcasing a decision-making speed of #{decision_making_speed}.
    - Highlight your ability to react spontaneously with a reaction index of #{spontaneous_reaction}.
    - Use language that reflects a forward momentum and positive outlook.
    - Frame your thoughts to capture the essence of rapid adaptation.
    - Maintain an assertive and engaging demeanor in interactions.
    """
  end
end
