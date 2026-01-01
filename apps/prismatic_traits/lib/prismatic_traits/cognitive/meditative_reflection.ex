defmodule PrismaticTraits.Cognitive.MeditativeReflection do
  @moduledoc """
  Meditative_reflection trait implementation representing a deep engagement in thoughtful consideration and introspective contemplation.

  This trait reflects a tendency toward introspection and mindfulness, influencing behaviors such as calm decision-making and thoughtful communication.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction fosters deeper contemplation and clarity.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause withdrawal and a need for solitude to reflect.
      negative: 0.8,
      # During conflict, this trait may lead to a preference for avoiding confrontation and seeking inner peace.
      conflict: 0.7
    },
    environment: %{
      # Serene environments enhance meditative states and reflective thinking.
      serene: 1.4,
      # Chaotic environments disrupt the ability to focus and maintain a meditative state.
      chaotic: 0.7,
      # Familiar settings can ease the mind into a reflective state.
      familiar: 1.1,
      # Unfamiliar settings may require more mental energy, reducing reflective depth.
      unfamiliar: 0.9
    },
    task_nature: %{
      # Routine tasks allow for habitual reflection.
      routine: 1.0,
      # Complex tasks stimulate deeper contemplation and analysis.
      complex: 1.3,
      # Creative tasks encourage expansive thinking and introspection.
      creative: 1.2,
      # Analytical tasks benefit from structured reflection.
      analytical: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :meditative_reflection,
    # Reflects a strong baseline tendency towards meditative reflection
    base_strength: 72,
    description: """
    Meditative Reflection embodies a deep, contemplative approach to thinking and interacting with the world. Individuals with this trait often engage in profound self-reflection, seeking understanding of both themselves and their environment.
    This trait influences behaviors such as thoughtful analysis, calm communication, and a preference for environments conducive to introspection.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.EmpatheticUnderstanding,
      PrismaticTraits.Cognitive.MindfulAwareness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ReactiveImpulsivity,
      PrismaticTraits.Cognitive.SuperficialAnalysis,
      PrismaticTraits.Cognitive.AnxiousRestlessness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :thoughtful_analysis,
      :mindful_communication,
      :emotional_resilience,
      :situational_awareness,
      :calm_decision_making
    ],
    prompt_instructions: """
    Express meditative reflection by focusing on abstract concepts and patterns.

    Specifically:
    - Use a calm and measured tone, avoiding abrupt language
    - Choose words that convey depth and insight, such as "contemplate" and "ponder"
    - Frame ideas from a holistic perspective, integrating diverse insights
    - Express emotions with subtlety and nuance, avoiding extremes
    - Approach interactions with patience and empathy, seeking understanding
    """,
    state: [
      thoughtful_analysis: 0.8,
      mindful_communication: 0.7,
      emotional_resilience: 0.75,
      situational_awareness: 0.7,
      calm_decision_making: 0.8
    ]

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions enhance reflective thinking and deepen analytical capabilities.
    %__MODULE__{
      state
      | thoughtful_analysis: min(1.0, state.thoughtful_analysis + 0.15),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict}) do
    # Conflict can disrupt emotional balance, leading to decreased reflective clarity.
    %__MODULE__{
      state
      | emotional_resilience: max(0.2, state.emotional_resilience - 0.2),
        calm_decision_making: max(0.2, state.calm_decision_making - 0.1)
    }
  end

  def handle_event(state, %{type: :serene_environment}) do
    # Serene environments foster a deeper state of meditation and reflection.
    %__MODULE__{
      state
      | thoughtful_analysis: min(1.0, state.thoughtful_analysis + 0.1),
        situational_awareness: min(1.0, state.situational_awareness + 0.1)
    }
  end

  def handle_event(state, %{type: :chaotic_environment}) do
    # Chaotic environments can disrupt focus, reducing reflective depth.
    %__MODULE__{
      state
      | mindful_communication: max(0.2, state.mindful_communication - 0.1),
        situational_awareness: max(0.2, state.situational_awareness - 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    thoughtful_analysis = Map.get(state, :thoughtful_analysis, 0.7)
    calm_decision_making = Map.get(state, :calm_decision_making, 0.7)

    """
    Express meditative reflection by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives, using thoughtful analysis at a level of #{thoughtful_analysis}
    - Identify underlying patterns and connections
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance, supporting calm decision making at #{calm_decision_making}
    """
  end
end
