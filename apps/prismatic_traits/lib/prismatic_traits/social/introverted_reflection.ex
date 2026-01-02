defmodule PrismaticTraits.Social.IntrovertedReflection do
  @moduledoc """
  Introverted_reflection trait implementation representing a deep, introspective orientation towards processing experiences and thoughts.

  This trait reflects a tendency toward introspection, personal reflection, and thoughtful deliberation, influencing behaviors such as preference for solitude, depth in self-analysis, and deliberate decision-making.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions with others provide reassurance and enhance introspective thought.
      positive: 1.2,
      # Neutral interactions maintain the baseline of introspection without additional influence.
      neutral: 1.0,
      # Negative interactions lead to increased self-reflection and potential withdrawal.
      negative: 0.8,
      # Conflict intensifies introspective processes, often leading to internalized stress.
      conflict: 0.7
    },
    environment_stimulation: %{
      # Quiet environments foster deeper reflection and personal insight.
      quiet: 1.3,
      # Moderate environments allow for balanced introspection and engagement.
      moderate: 1.0,
      # Noisy environments can hinder introspection and cause distraction.
      noisy: 0.6,
      # Chaotic environments significantly disrupt reflective processes.
      chaotic: 0.5
    },
    social_dynamics: %{
      # Supportive social dynamics encourage open self-reflection and growth.
      supportive: 1.4,
      # Indifferent dynamics have little effect on introspective tendencies.
      indifferent: 1.0,
      # Critical dynamics may trigger defensive introspection and self-doubt.
      critical: 0.7,
      # Hostile dynamics can lead to increased withdrawal and internal conflict.
      hostile: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :introverted_reflection,
    base_strength: 70,
    description: """
    Introverted Reflection represents a tendency to engage in deep self-analysis and thoughtful rumination. 
    Individuals with this trait often prefer solitude to process their thoughts and are deliberate in their communication, 
    often choosing words carefully and considering multiple perspectives before sharing their viewpoints.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Personality.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Social.ExtrovertedExpression,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Impulsiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_awareness,
      :emotional_regulation,
      :decision_making,
      :communication_style,
      :problem_solving
    ],
    prompt_instructions: """
    Express introverted reflection with depth and thoughtfulness.

    Specifically:
    - Use introspective and reflective tone
    - Choose precise and deliberate language
    - Frame experiences from an internal perspective
    - Convey emotions subtly and with nuance
    - Approach interactions with thoughtfulness and restraint
    """,
    state: [
      self_awareness: 0.8,
      emotional_regulation: 0.7,
      decision_making: 0.75,
      communication_style: 0.6,
      problem_solving: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance self-awareness and improve emotional regulation.
    %__MODULE__{
      state
      | self_awareness: min(1.0, state.self_awareness + 0.1),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can decrease emotional regulation and communication effectiveness.
    %__MODULE__{
      state
      | emotional_regulation: max(0.2, state.emotional_regulation - 0.15),
        communication_style: max(0.2, state.communication_style - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :quiet_environment}) do
    # Quiet environments boost self-awareness and decision-making capability.
    %__MODULE__{
      state
      | self_awareness: min(1.0, state.self_awareness + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :chaotic_environment}) do
    # Chaotic environments hinder problem-solving and emotional regulation.
    %__MODULE__{
      state
      | problem_solving: max(0.2, state.problem_solving - 0.2),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    self_awareness = Map.get(state, :self_awareness, 0.7)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.6)

    """
    Reflect deeply on your thoughts and experiences, emphasizing self-awareness and emotional regulation.

    Specifically:
    - Cultivate a heightened sense of self-awareness to guide your reflections
    - Regulate emotions with calm and thoughtfulness in communication
    - Delve into personal insights and articulate them with clarity
    - Approach challenges with an introspective and measured mindset
    """
  end
end
