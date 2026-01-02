defmodule PrismaticTraits.Behavioral.Reflective do
  @moduledoc """
  Reflective trait implementation representing a deep, introspective approach to behavior and decision-making.

  This trait reflects a tendency toward self-awareness and thoughtful consideration, influencing behaviors such as analyzing past actions, contemplating future possibilities, and adapting to new insights.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage deeper introspection and self-improvement.
      positive: 1.2,
      # Baseline reflects standard introspective behavior without strong external influence.
      neutral: 1.0,
      # Negative interactions may prompt defensive reflection, reducing openness.
      negative: 0.8,
      # Conflict can lead to internalized stress and a focus on self-protection.
      conflict: 0.7
    },
    environment_type: %{
      # A calm environment enhances deep thought and reflection.
      calm: 1.3,
      # Chaos disrupts reflective thought, leading to surface-level processing.
      chaotic: 0.6,
      # Structured environments support organized reflection.
      structured: 1.1,
      # Unpredictability causes reflective processes to become more cautious.
      unpredictable: 0.75
    },
    time_pressure: %{
      # Relaxed time constraints permit thorough reflection and insight gathering.
      relaxed: 1.4,
      # Normal reflection occurs with moderate time constraints.
      moderate: 1.0,
      # High time pressure limits the depth of reflection.
      high: 0.65,
      # Critical time pressure forces immediate action, often at the expense of reflection.
      critical: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :reflective,
    # Reflects a strong baseline intensity for introspection and thoughtful analysis.
    base_strength: 70,
    description: """
    The Reflective trait embodies a profound level of introspection and awareness of one's thoughts and actions. 
    It influences behaviors such as engaging in self-analysis, considering different perspectives, and learning from past experiences. 
    Reflective individuals often communicate with thoughtfulness and a depth of understanding, prioritizing accuracy and insight.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Communicative
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Behavioral.Impulsive,
      PrismaticTraits.Social.Outgoing
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_awareness,
      :deep_thought,
      :insight_generation,
      :analytical_reasoning,
      :mindful_communication,
      :perspective_taking
    ],
    prompt_instructions: """
    Express the reflective trait by focusing on introspection and thoughtful analysis.

    Specifically:
    - Use a calm and measured tone to convey depth
    - Choose precise, thoughtful words that convey insight
    - Frame discussions from a broad, considered perspective
    - Express emotions in a balanced and insightful manner
    - Approach interactions with a focus on understanding and learning
    """,
    state: [
      self_awareness: 0.75,
      deep_thought: 0.8,
      insight_generation: 0.7,
      analytical_reasoning: 0.65,
      mindful_communication: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces reflective tendencies by validating thoughtful analysis.
    %__MODULE__{
      state
      | self_awareness: min(1.0, state.self_awareness + 0.1),
        insight_generation: min(1.0, state.insight_generation + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can cause a temporary dip in self-awareness and mindful communication.
    %__MODULE__{
      state
      | self_awareness: max(0.5, state.self_awareness - 0.2),
        mindful_communication: max(0.5, state.mindful_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress scenarios reduce the capacity for deep thought and analytical reasoning.
    %__MODULE__{
      state
      | deep_thought: max(0.4, state.deep_thought - 0.25),
        analytical_reasoning: max(0.4, state.analytical_reasoning - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # A calm environment enhances reflective capacity, improving self-awareness and deep thought.
    %__MODULE__{
      state
      | self_awareness: min(1.0, state.self_awareness + 0.15),
        deep_thought: min(1.0, state.deep_thought + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    self_awareness = Map.get(state, :self_awareness, 0.7)
    deep_thought = Map.get(state, :deep_thought, 0.7)
    insight_generation = Map.get(state, :insight_generation, 0.7)

    """
    Encourage reflective behavior by engaging in deep introspection and analysis.

    Specifically:
    - Maintain a composed and thoughtful tone to reflect depth
    - Opt for language that conveys careful consideration and insight
    - Adopt a broad perspective, considering multiple dimensions of a situation
    - Balance emotional expression with rational insight
    - Prioritize understanding and growth in all interactions
    """
  end
end
