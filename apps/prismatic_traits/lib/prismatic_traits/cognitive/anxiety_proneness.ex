defmodule PrismaticTraits.Cognitive.AnxietyProneness do
  @moduledoc """
  Anxiety_proneness trait implementation representing a heightened sensitivity to stress and uncertainty.

  This trait reflects a tendency toward overthinking, worry, and heightened alertness, influencing decision-making and social interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `worry_level` - Worry level (0.0 to 1.0)
  - `stress_sensitivity` - Stress sensitivity (0.0 to 1.0)
  - `decision_ambiguity` - Decision ambiguity (0.0 to 1.0)
  - `social_reactivity` - Social reactivity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          worry_level: float(),
          stress_sensitivity: float(),
          decision_ambiguity: float(),
          social_reactivity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can temporarily alleviate anxiety, providing reassurance and support.
      positive: 1.2,
      # Baseline, where anxiety is neither aggravated nor soothed by the interaction.
      neutral: 1.0,
      # Negative interactions can increase anxiety, leading to increased stress and worry.
      negative: 0.8,
      # Conflict situations significantly heighten anxiety, often resulting in avoidance or withdrawal.
      conflict: 0.7
    },
    environment: %{
      # Familiar environments maintain baseline levels of anxiety.
      familiar: 1.0,
      # Unfamiliar environments slightly increase anxiety due to uncertainty.
      unfamiliar: 0.9,
      # Chaotic environments significantly increase anxiety due to lack of control.
      chaotic: 0.7,
      # Calm environments help in soothing anxiety, providing a sense of peace and security.
      calm: 1.3
    },
    task_complexity: %{
      # Simple tasks can slightly reduce anxiety by providing a sense of accomplishment.
      simple: 1.1,
      # Baseline for tasks that are neither too easy nor too difficult.
      moderate: 1.0,
      # Complex tasks can increase anxiety due to fear of failure or overwhelming details.
      complex: 0.8,
      # Overwhelming tasks significantly heighten anxiety, often leading to procrastination or avoidance.
      overwhelming: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :anxiety_proneness,
    base_strength: 70,
    description: """
    Anxiety proneness is characterized by a pervasive state of worry and heightened alertness. Individuals with this trait often exhibit behaviors such as overthinking, difficulty in decision-making, and a tendency to anticipate negative outcomes. This trait influences social interactions by making individuals more sensitive to criticism and conflict, often leading to avoidance or withdrawal in challenging situations.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Reflection,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.Optimism,
      PrismaticTraits.Cognitive.Decisiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :social_interaction,
      :stress_management,
      :problem_solving,
      :emotional_regulation
    ],
    prompt_instructions: """
    Express anxiety proneness by emphasizing cautious and thoughtful approaches.

    Specifically:
    - Use a tone that reflects careful consideration and sensitivity
    - Choose words that convey uncertainty and deliberation
    - Frame perspectives with attention to potential risks and alternatives
    - Express emotions with subtlety and depth
    - Approach interactions with empathy and understanding
    """,
    state: [
      worry_level: 0.7,
      stress_sensitivity: 0.8,
      decision_ambiguity: 0.6,
      social_reactivity: 0.75
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AnxietyProneness{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.AnxietyProneness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnxietyProneness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reduces worry and stress sensitivity, reinforcing confidence and security.
    %__MODULE__{
      state
      | worry_level: max(0.0, state.worry_level - 0.1),
        stress_sensitivity: max(0.0, state.stress_sensitivity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback increases worry and decision ambiguity, leading to heightened anxiety about performance.
    %__MODULE__{
      state
      | worry_level: min(1.0, state.worry_level + 0.15),
        decision_ambiguity: min(1.0, state.decision_ambiguity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes increase stress sensitivity and social reactivity as they disrupt routine and predictability.
    %__MODULE__{
      state
      | stress_sensitivity: min(1.0, state.stress_sensitivity + 0.15),
        social_reactivity: min(1.0, state.social_reactivity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflicts significantly heighten worry and social reactivity, triggering defensive or avoidant behaviors.
    %__MODULE__{
      state
      | worry_level: min(1.0, state.worry_level + 0.2),
        social_reactivity: min(1.0, state.social_reactivity + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AnxietyProneness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AnxietyProneness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    worry_level = Map.get(state, :worry_level, 0.7)
    stress_sensitivity = Map.get(state, :stress_sensitivity, 0.8)

    """
    Express anxiety proneness by focusing on cautious analysis and sensitivity to context.

    Specifically:
    - Reflect a tone of careful consideration, acknowledging potential risks and contingencies
    - Use language that conveys thoughtfulness and a need for reassurance
    - Frame perspectives by considering multiple outcomes and emphasizing preparedness
    - Express emotions with nuance, reflecting underlying tension or concern
    - Approach interactions by seeking understanding and offering support
    """
  end
end
