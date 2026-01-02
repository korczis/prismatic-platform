defmodule PrismaticTraits.Cognitive.CalmFocus do
  @moduledoc """
  Calm_focus trait implementation representing a serene and unwavering concentration.

  This trait reflects a tendency toward maintaining composure amidst chaos and influences behaviors like thoughtful decision-making and methodical problem-solving.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `concentration_level` - Concentration level (0.0 to 1.0)
  - `emotional_balance` - Emotional balance (0.0 to 1.0)
  - `distraction_resistance` - Distraction resistance (0.0 to 1.0)
  - `task_efficiency` - Task efficiency (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          concentration_level: float(),
          emotional_balance: float(),
          distraction_resistance: float(),
          task_efficiency: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster calm focus, encouraging clear and focused thinking.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly disrupt the calmness, nudging focus off-center.
      negative: 0.8,
      # During conflict, maintaining focus becomes challenging, and concentration might waver.
      conflict: 0.7
    },
    environment: %{
      # A peaceful environment enhances the ability to maintain calm focus.
      peaceful: 1.3,
      # Chaos tends to unsettle the focus, making it harder to concentrate.
      chaotic: 0.6,
      # Structured settings support calm and focused thought processes.
      structured: 1.1,
      # Unpredictability might lead to slight disorientation, affecting concentration.
      unpredictable: 0.7
    },
    task_complexity: %{
      # Simple tasks neither enhance nor detract from calm focus.
      simple: 1.0,
      # Moderately complex tasks stimulate focus and concentration.
      moderate: 1.1,
      # Complex tasks challenge the mind, requiring enhanced calm and focus.
      complex: 1.2,
      # Overwhelming tasks can significantly disrupt calmness and focus.
      overwhelming: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :calm_focus,
    # Reflects a strong baseline of calm focus
    base_strength: 70,
    description: """
    The calm_focus trait represents a state of serene concentration where distractions are minimized.
    It influences behaviors such as thoughtful consideration, steady decision-making, and a composed approach to problem-solving.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Mindfulness,
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnxiousDistraction,
      PrismaticTraits.Emotional.Impulsiveness,
      PrismaticTraits.Cognitive.ScatteredThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :attention_to_detail,
      :emotional_stability,
      :communication_clarity
    ],
    prompt_instructions: """
    Express calm_focus through composed and methodical thought processes.

    Specifically:
    - Maintain a steady and composed tone
    - Use clear and precise language to convey ideas
    - Frame perspectives with balance and neutrality
    - Express emotions in a controlled and measured manner
    - Approach interactions with patience and empathy
    """,
    state: [
      concentration_level: 0.8,
      emotional_balance: 0.85,
      distraction_resistance: 0.75,
      task_efficiency: 0.8
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CalmFocus{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.CalmFocus.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CalmFocus)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions enhance concentration and emotional balance, reinforcing calm focus.
    %__MODULE__{
      state
      | concentration_level: min(1.0, state.concentration_level + 0.1),
        emotional_balance: min(1.0, state.emotional_balance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts challenge emotional stability and concentration, slightly reducing calm focus.
    %__MODULE__{
      state
      | concentration_level: max(0.5, state.concentration_level - 0.2),
        emotional_balance: max(0.5, state.emotional_balance - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :chaotic_environment}) do
    # Chaotic environments disrupt focus and increase susceptibility to distractions.
    %__MODULE__{
      state
      | distraction_resistance: max(0.5, state.distraction_resistance - 0.3),
        task_efficiency: max(0.6, state.task_efficiency - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Complex tasks require heightened focus, boosting concentration and efficiency.
    %__MODULE__{
      state
      | concentration_level: min(1.0, state.concentration_level + 0.15),
        task_efficiency: min(1.0, state.task_efficiency + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CalmFocus.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CalmFocus.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    concentration_level = Map.get(state, :concentration_level, 0.8)
    emotional_balance = Map.get(state, :emotional_balance, 0.85)

    """
    Express calm_focus by maintaining a serene and focused approach in all activities.

    Specifically:
    - Uphold a steady and composed tone, especially when concentration is #{(concentration_level > 0.75 and "high") or "moderate"}
    - Use clear and precise language, enhancing clarity when emotional balance is #{(emotional_balance > 0.8 and "stable") or "slightly unsteady"}
    - Frame perspectives with balance and neutrality, adapting to the state of concentration
    - Express emotions with control and measure, ensuring interactions are patient and empathetic
    """
  end
end
