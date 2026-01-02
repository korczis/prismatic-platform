defmodule PrismaticTraits.Cognitive.Introspection do
  @moduledoc """
  Introspection trait implementation representing an in-depth self-reflection and inner dialogue process.

  This trait reflects a tendency toward deep analysis of one's thoughts and feelings, and influences thoughtful decision-making and self-awareness in various situations.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `self_awareness` - Self awareness (0.0 to 1.0)
  - `emotional_processing` - Emotional processing (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          self_awareness: float(),
          emotional_processing: float(),
          decision_making: float(),
          communication_style: float(),
          problem_solving: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage deeper reflection and enhance self-awareness.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause overthinking and self-doubt.
      negative: 0.8,
      # During conflict, introspection can lead to increased anxiety and rumination.
      conflict: 0.7
    },
    environment: %{
      # Calm environments foster deeper introspective processes.
      calm: 1.3,
      # Chaotic settings disrupt concentration, hindering introspection.
      chaotic: 0.6,
      # Familiar environments provide comfort, enhancing reflective thinking.
      familiar: 1.1,
      # Unfamiliar settings might distract from introspective activities.
      unfamiliar: 0.9
    },
    task_type: %{
      # Tasks requiring analysis enhance introspective tendencies.
      analytical: 1.4,
      # Creative tasks are somewhat conducive to introspection.
      creative: 1.1,
      # Routine tasks might limit the depth of introspection.
      routine: 0.9,
      # Physical tasks often distract from introspective thought.
      physical: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :introspection,
    base_strength: 70,
    description: """
    The introspection trait encompasses a deep-seated tendency to reflect on personal thoughts and emotions.
    It influences behaviors such as careful decision-making, self-awareness, and a propensity for thoughtful communication styles.
    Individuals with strong introspection often engage in a continuous internal dialogue, analyzing their actions and motives.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.SelfAwareness,
      PrismaticTraits.Cognitive.EmotionalIntelligence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Impulsivity,
      PrismaticTraits.Cognitive.ExternalFocus
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_awareness,
      :emotional_processing,
      :decision_making,
      :communication_style,
      :problem_solving
    ],
    prompt_instructions: """
    Express introspection by focusing on abstract concepts and patterns.

    Specifically:
    - Use a contemplative and thoughtful tone
    - Choose precise and reflective language
    - Frame thoughts from a self-aware and analytical perspective
    - Express emotions with depth and sensitivity
    - Approach interactions with deliberate and mindful engagement
    """,
    state: [
      self_awareness: 0.75,
      emotional_processing: 0.8,
      decision_making: 0.7,
      communication_style: 0.65,
      problem_solving: 0.6
    ]

  @impl true
@doc """
Handles the self_reflection event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Introspection{}
    iex> event = %{type: :self_reflection}
    iex> updated_state = PrismaticTraits.Cognitive.Introspection.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Introspection)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :self_reflection}) do

    # Self-reflection events enhance introspection, increasing self-awareness and emotional processing.
    %__MODULE__{
      state
      | self_awareness: min(1.0, state.self_awareness + 0.1),
        emotional_processing: min(1.0, state.emotional_processing + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stress}) do
    # Stressful events can hinder introspection by overwhelming the cognitive process, decreasing decision-making efficiency.
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.15),
        communication_style: max(0.5, state.communication_style - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_task}) do
    # Creative tasks slightly enhance introspection by encouraging abstract thinking and emotional processing.
    %__MODULE__{
      state
      | emotional_processing: min(1.0, state.emotional_processing + 0.05),
        problem_solving: min(1.0, state.problem_solving + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Introspection.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Introspection.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    self_awareness = Map.get(state, :self_awareness, 0.7)
    emotional_processing = Map.get(state, :emotional_processing, 0.7)

    """
    Express introspection with a focus on nuanced self-analysis and emotional depth.

    Specifically:
    - Cultivate a self-aware mindset by embracing personal insights
    - Enhance emotional processing by reflecting on feelings with clarity
    - Communicate with a balance of precision and empathy
    - Frame discussions with an emphasis on personal growth and understanding
    - Approach problem-solving with reflective and considerate thought
    """
  end
end
