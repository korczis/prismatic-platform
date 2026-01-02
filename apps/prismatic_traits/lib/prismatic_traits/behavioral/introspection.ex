defmodule PrismaticTraits.Behavioral.Introspection do
  @moduledoc """
  Introspection trait implementation representing the capacity for deep self-reflection and understanding.

  This trait reflects a tendency toward thoughtful analysis of one's own thoughts and feelings and influences how individuals process internal experiences and respond to external stimuli.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances introspective thinking, encouraging deeper self-analysis and reflection.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can dampen introspection, causing the individual to withdraw or become defensive.
      negative: 0.8,
      # During conflict, introspective abilities may diminish as emotional responses take precedence.
      conflict: 0.7
    },
    environment: %{
      # A calm environment promotes introspection by allowing the mind to wander and explore internal thoughts.
      peaceful: 1.3,
      # Busy settings can distract and dilute introspective focus.
      busy: 0.9,
      # Chaos significantly hinders introspection as the mind is preoccupied with external stimuli.
      chaotic: 0.6,
      # Structured environments provide the stability needed for sustained introspective thought.
      structured: 1.1
    },
    personal_state: %{
      # Being well-rested enhances the mind's capacity for introspection and deep thinking.
      rested: 1.4,
      # Fatigue reduces the ability to engage in introspective reflection.
      tired: 0.7,
      # Stress impairs introspective processes, redirecting focus to stressors rather than internal analysis.
      stressed: 0.6,
      # Relaxation maximizes introspective capacity, allowing thoughts to flow freely.
      relaxed: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :introspection,
    # Reflects a strong baseline intensity for introspective capabilities
    base_strength: 70,
    description: """
    Introspection represents a deep-seated ability to analyze one's own thoughts and emotions, fostering self-awareness and personal growth.
    This trait influences tendencies towards reflective thinking, internal dialogue, and the capacity for self-improvement.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Empathy,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Impulsiveness,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Volatility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_awareness,
      :reflective_thinking,
      :emotional_processing,
      :personal_growth,
      :decision_making
    ],
    prompt_instructions: """
    Express introspection with a focus on depth and clarity.

    Specifically:
    - Use a thoughtful and reflective tone
    - Choose precise and contemplative language
    - Frame thoughts from an introspective perspective
    - Convey emotions with subtlety and depth
    - Approach interactions with a focus on understanding and insight
    """,
    state: [
      self_awareness: 0.8,
      reflective_thinking: 0.75,
      emotional_processing: 0.7,
      personal_growth: 0.85,
      decision_making: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances introspective abilities, boosting self-awareness and reflective thinking.
    %__MODULE__{
      state
      | self_awareness: min(1.0, state.self_awareness + 0.1),
        reflective_thinking: min(1.0, state.reflective_thinking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may hinder introspection by causing self-doubt, reducing self-awareness and personal growth.
    %__MODULE__{
      state
      | self_awareness: max(0.2, state.self_awareness - 0.2),
        personal_growth: max(0.2, state.personal_growth - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations can impair emotional processing and decision making, drawing focus away from introspection.
    %__MODULE__{
      state
      | emotional_processing: max(0.2, state.emotional_processing - 0.25),
        decision_making: max(0.2, state.decision_making - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calming_activity}) do
    # Calming activities enhance introspection by providing mental space for reflection and emotional processing.
    %__MODULE__{
      state
      | emotional_processing: min(1.0, state.emotional_processing + 0.2),
        reflective_thinking: min(1.0, state.reflective_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    self_awareness = Map.get(state, :self_awareness, 0.8)
    reflective_thinking = Map.get(state, :reflective_thinking, 0.75)
    emotional_processing = Map.get(state, :emotional_processing, 0.7)
    _personal_growth = Map.get(state, :personal_growth, 0.85)
    _decision_making = Map.get(state, :decision_making, 0.65)

    """
    Express introspection by delving into personal insights and emotional depth.

    Specifically:
    - Maintain a calm and thoughtful tone
    - Use language that reflects careful consideration and insight
    - Frame ideas from a deeply personal and introspective viewpoint
    - Convey emotions with a balance of clarity and subtlety
    - Engage in interactions with an emphasis on understanding and empathy
    """
  end
end
