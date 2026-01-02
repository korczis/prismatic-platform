defmodule PrismaticTraits.Behavioral.Introspective do
  @moduledoc """
  Introspective trait implementation representing a deep, internal examination of thoughts and emotions.

  This trait reflects a tendency toward self-reflection and influences thoughtful decision-making and a deeper understanding of one's own motivations and behaviors.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance self-awareness, boosting introspection.
      positive: 1.2,
      # Baseline scenario where introspection remains stable.
      neutral: 1.0,
      # Negative interactions may trigger defensive introspection, slightly reducing clarity.
      negative: 0.8,
      # During conflict, introspection might become clouded by emotional noise, reducing effectiveness.
      conflict: 0.7
    },
    solitude: %{
      # Solitude greatly enhances introspection, allowing for deep reflection.
      complete: 1.5,
      # Partial solitude still supports introspection, though less intensely.
      partial: 1.2,
      # In crowded settings, introspection is slightly harder to achieve.
      crowded: 0.9,
      # Chaotic environments significantly impede introspection.
      chaotic: 0.7
    },
    emotional_state: %{
      # A calm emotional state promotes clear and deep introspection.
      calm: 1.3,
      # Anxiety can cloud introspective abilities slightly.
      anxious: 0.9,
      # Distress greatly hampers the ability to introspect effectively.
      distressed: 0.7,
      # Joy enhances introspection, though not as strongly as calmness.
      joyful: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :introspective,
    base_strength: 70,
    description: """
    The Introspective trait is characterized by a strong tendency to engage in self-reflection and deep thinking. 
    Individuals with this trait often seek to understand their own thoughts, emotions, and motivations on a profound level. 
    This influences their decision-making processes, leading to thoughtful and considered choices.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathetic,
      PrismaticTraits.Behavioral.Mindful
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Extroverted,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Reactive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :emotional_awareness,
      :self_reflection,
      :thoughtful_decision_making,
      :abstract_reasoning
    ],
    prompt_instructions: """
    Express introspection with a focus on depth and clarity.

    Specifically:
    - Adopt a reflective tone that conveys an inner dialogue
    - Use language that is rich with nuances and insightful observations
    - Frame perspectives from an internal viewpoint, focusing on personal growth
    - Convey emotions with subtlety and insight
    - Approach interactions with a thoughtful and measured demeanor
    """,
    state: [
      self_reflection: 0.8,
      emotional_awareness: 0.75,
      abstract_reasoning: 0.7,
      thoughtful_decision_making: 0.85,
      critical_thinking: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance introspection by reinforcing self-awareness and confidence.
    %__MODULE__{
      state
      | self_reflection: min(1.0, state.self_reflection + 0.1),
        emotional_awareness: min(1.0, state.emotional_awareness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions may cloud introspection, leading to lowered self-reflection.
    %__MODULE__{
      state
      | self_reflection: max(0.2, state.self_reflection - 0.1),
        emotional_awareness: max(0.2, state.emotional_awareness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :solitude}) do
    # Solitude enables deeper introspection, enhancing reflective capabilities.
    %__MODULE__{
      state
      | abstract_reasoning: min(1.0, state.abstract_reasoning + 0.15),
        self_reflection: min(1.0, state.self_reflection + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :chaotic_environment}) do
    # Chaotic environments disrupt introspection, reducing the clarity of thought processes.
    %__MODULE__{
      state
      | abstract_reasoning: max(0.2, state.abstract_reasoning - 0.2),
        thoughtful_decision_making: max(0.2, state.thoughtful_decision_making - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    self_reflection = Map.get(state, :self_reflection, 0.8)
    emotional_awareness = Map.get(state, :emotional_awareness, 0.75)

    """
    Express introspection by focusing on the nuances of thought and emotion.

    Specifically:
    - Delve into personal insights and the subtleties of self-awareness
    - Highlight the significance of understanding one's own emotions
    - Approach narratives from a reflective angle, emphasizing personal growth
    - Utilize language that captures the complexity of introspective thinking
    - Balance emotional expression with thoughtful analysis
    """
  end
end
