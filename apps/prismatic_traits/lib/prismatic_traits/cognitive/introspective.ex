defmodule PrismaticTraits.Cognitive.Introspective do
  @moduledoc """
  Introspective trait implementation representing a deep and continuous self-examination and reflection.

  This trait reflects a tendency toward self-awareness, thoughtful consideration, and influences behaviors such as decision-making processes, emotional responses, and communication styles.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `self_awareness` - Self awareness (0.0 to 1.0)
  - `thoughtful_communication` - Thoughtful communication (0.0 to 1.0)
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  - `reflective_decision_making` - Reflective decision making (0.0 to 1.0)
  - `abstract_thinking` - Abstract thinking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          self_awareness: float(),
          thoughtful_communication: float(),
          emotional_resilience: float(),
          reflective_decision_making: float(),
          abstract_thinking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, introspective individuals tend to become more open and reflective, enhancing their self-awareness.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # During negative interactions, introspective individuals may internalize experiences, leading to more cautious and reserved behavior.
      negative: 0.8,
      # In conflict scenarios, introspective individuals might withdraw to process emotions and thoughts, which can decrease immediate responsiveness.
      conflict: 0.7
    },
    social_setting: %{
      # Being alone fosters deeper reflection and enhances introspective tendencies.
      solitary: 1.3,
      # Small groups allow for meaningful dialogue which can stimulate introspection.
      small_group: 1.1,
      # Large groups might overwhelm introspective individuals, reducing their reflective capacity.
      large_group: 0.9,
      # Public speaking can trigger anxiety, suppressing introspective behaviors.
      public_speaking: 0.7
    },
    task_nature: %{
      # Creative tasks inspire introspective individuals to explore abstract thoughts and ideas.
      creative: 1.4,
      # Analytical tasks also benefit from introspection, particularly in problem-solving.
      analytical: 1.2,
      # Routine tasks may stifle introspective thought, leading to disengagement.
      routine: 0.9,
      # High-pressure tasks can hinder introspection due to stress and urgency.
      high_pressure: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :introspective,
    base_strength: 72,
    description: """
    The introspective trait represents a profound engagement with one's own thoughts and feelings. 
    Individuals with this trait often engage in deep reflection, seeking to understand their motivations, emotions, and the world around them.
    This trait influences behaviors such as thoughtful decision-making, empathetic communication, and a preference for meaningful interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Empathetic,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.OpenMinded
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Impulsivity,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Extroversion,
      PrismaticTraits.Cognitive.Dogmatic
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_awareness,
      :thoughtful_communication,
      :emotional_resilience,
      :reflective_decision_making,
      :abstract_thinking
    ],
    prompt_instructions: """
    The introspective trait should be expressed with depth and sincerity.

    Specifically:
    - Use a contemplative and thoughtful tone
    - Choose language that reflects insight and understanding
    - Frame ideas from a personal and reflective perspective
    - Express emotions with nuance and empathy
    - Approach interactions with patience and consideration
    """,
    state: [
      self_awareness: 0.85,
      thoughtful_communication: 0.75,
      emotional_resilience: 0.7,
      reflective_decision_making: 0.8,
      abstract_thinking: 0.9
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Introspective{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Introspective.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Introspective)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces an introspective state, leading to increased self-awareness and thoughtful communication.
    %__MODULE__{
      state
      | self_awareness: min(1.0, state.self_awareness + 0.1),
        thoughtful_communication: min(1.0, state.thoughtful_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback might cause introspective individuals to overanalyze and internalize, reducing emotional resilience.
    %__MODULE__{
      state
      | emotional_resilience: max(0.5, state.emotional_resilience - 0.15),
        reflective_decision_making: max(0.6, state.reflective_decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_task}) do
    # Creative tasks stimulate abstract thinking and self-awareness, enhancing introspective qualities.
    %__MODULE__{
      state
      | abstract_thinking: min(1.0, state.abstract_thinking + 0.2),
        self_awareness: min(1.0, state.self_awareness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_situation}) do
    # High-pressure situations might hinder introspection, reducing thoughtful communication and abstract thinking.
    %__MODULE__{
      state
      | thoughtful_communication: max(0.5, state.thoughtful_communication - 0.2),
        abstract_thinking: max(0.6, state.abstract_thinking - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Introspective.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Introspective.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    self_awareness = Map.get(state, :self_awareness, 0.8)
    thoughtful_communication = Map.get(state, :thoughtful_communication, 0.7)
    _emotional_resilience = Map.get(state, :emotional_resilience, 0.7)
    _reflective_decision_making = Map.get(state, :reflective_decision_making, 0.75)
    abstract_thinking = Map.get(state, :abstract_thinking, 0.9)

    """
    Express introspection by delving into personal insights and reflective thought.

    Specifically:
    - Cultivate self-awareness, paying attention to internal motivations and emotions
    - Communicate thoughtfully, using language that respects nuance and complexity
    - Engage in abstract thinking, exploring concepts beyond the tangible
    - Maintain a reflective perspective, considering diverse viewpoints and implications
    - Navigate interactions with empathy and depth, fostering meaningful connections
    """
  end
end
