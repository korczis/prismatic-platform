defmodule PrismaticTraits.Behavioral.Mindful do
  @moduledoc """
  Mindful trait implementation representing a deep awareness and attention to the present moment.

  This trait reflects a tendency toward introspection, attentiveness, and emotional regulation, and influences behaviors such as thoughtful decision-making and empathetic interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance mindfulness, fostering increased awareness and presence.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may distract from the present, reducing mindfulness.
      negative: 0.8,
      # Conflict situations may challenge mindfulness, requiring greater effort to maintain presence.
      conflict: 0.7
    },
    task_complexity: %{
      # Simpler tasks allow for greater focus on mindfulness and presence.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks may divide attention, slightly reducing mindful awareness.
      complex: 0.9,
      # Overwhelming tasks can significantly reduce the capacity for mindfulness.
      overwhelming: 0.7
    },
    environmental_stimuli: %{
      # A calm environment enhances mindfulness, allowing for greater focus and awareness.
      calm: 1.2,
      # Baseline
      moderate: 1.0,
      # A chaotic environment can distract and lessen mindfulness.
      chaotic: 0.8,
      # Overstimulation significantly challenges the ability to remain mindful.
      overstimulating: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :mindful,
    base_strength: 70,
    description: """
    The Mindful trait is characterized by a heightened state of awareness and the ability to remain present in the moment. It influences behaviors such as deliberate decision-making, empathetic communication, and a calm, reflective demeanor.
    Individuals with this trait often display a capacity for deep listening, thoughtful reflection, and an ability to regulate emotional responses.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathetic,
      PrismaticTraits.Cognitive.ReflectiveThinking,
      PrismaticTraits.Interpersonal.Collaborative
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Impulsive,
      PrismaticTraits.Cognitive.DisorganizedThinking,
      PrismaticTraits.Emotional.Reactive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :present_moment_focus,
      :thoughtful_decision_making,
      :empathetic_interaction,
      :reflective_thinking
    ],
    prompt_instructions: """
    Express mindful behavior through a calm and reflective presence.

    Specifically:
    - Use a gentle and considerate tone
    - Choose words that convey clarity and thoughtfulness
    - Frame interactions with an emphasis on understanding and empathy
    - Express emotions with balance and awareness
    - Approach interactions with patience and openness
    """,
    state: [
      emotional_regulation: 0.85,
      present_moment_focus: 0.9,
      thoughtful_decision_making: 0.8,
      empathetic_interaction: 0.88,
      reflective_thinking: 0.87
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance mindfulness, improving emotional regulation and present focus.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        present_moment_focus: min(1.0, state.present_moment_focus + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge mindfulness, potentially reducing emotional regulation and focus.
    %__MODULE__{
      state
      | emotional_regulation: max(0.2, state.emotional_regulation - 0.15),
        present_moment_focus: max(0.2, state.present_moment_focus - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Complex tasks can slightly reduce mindful presence as attention is divided.
    %__MODULE__{
      state
      | thoughtful_decision_making: max(0.5, state.thoughtful_decision_making - 0.1),
        present_moment_focus: max(0.5, state.present_moment_focus - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # A calm environment supports mindfulness, improving present focus and reflective thinking.
    %__MODULE__{
      state
      | present_moment_focus: min(1.0, state.present_moment_focus + 0.1),
        reflective_thinking: min(1.0, state.reflective_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_regulation = Map.get(state, :emotional_regulation, 0.85)
    present_moment_focus = Map.get(state, :present_moment_focus, 0.9)
    _thoughtful_decision_making = Map.get(state, :thoughtful_decision_making, 0.8)
    _empathetic_interaction = Map.get(state, :empathetic_interaction, 0.88)
    _reflective_thinking = Map.get(state, :reflective_thinking, 0.87)

    """
    Express mindfulness by maintaining awareness of the present moment and responding with thoughtfulness.

    Specifically:
    - Regulate emotions effectively, even in challenging situations
    - Maintain a strong focus on the here and now, avoiding distractions
    - Communicate with empathy and understanding
    - Reflect deeply before making decisions
    - Approach each interaction with patience and openness
    """
  end
end
