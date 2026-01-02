defmodule PrismaticTraits.Emotional.SelfAwareness do
  @moduledoc """
  Self_awareness trait implementation representing an individual's ability to understand and reflect on their emotions.

  This trait reflects a tendency toward introspection and emotional insight and influences how individuals recognize their emotional triggers and adapt their behaviors in various situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage deeper reflection and emotional clarity.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause emotional defensiveness, reducing self-awareness.
      negative: 0.7,
      # During conflicts, self-awareness may be challenged by heightened emotions.
      conflict: 0.6
    },
    environmental_factors: %{
      # A calm setting promotes introspection and emotional understanding.
      calm_environment: 1.4,
      # A chaotic setting disrupts emotional clarity and self-reflection.
      chaotic_environment: 0.8,
      # Familiarity aids in recognizing emotional patterns.
      familiar_environment: 1.2,
      # Unfamiliarity may cause emotional responses that are harder to recognize.
      unfamiliar_environment: 0.9
    },
    stress_levels: %{
      # Low stress enhances the ability to process and understand emotions.
      low_stress: 1.5,
      # Moderate stress maintains baseline self-awareness.
      moderate_stress: 1.0,
      # High stress can cloud emotional judgment and reduce self-awareness.
      high_stress: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :self_awareness,
    base_strength: 70,
    description: """
    The self-awareness trait represents one's ability to recognize and understand their emotional states, triggers, and responses. 
    It influences behaviors by encouraging introspective thinking, emotional regulation, and adaptive responses to emotional stimuli.
    Individuals with heightened self-awareness are often more adept at managing their emotional reactions and communicating their feelings effectively.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Reflection,
      PrismaticTraits.Social.CommunicationSkills
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Impetuousness,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Social.Aggression
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :introspective_thinking,
      :emotional_recognition,
      :adaptive_response,
      :emotional_expression
    ],
    prompt_instructions: """
    Express self-awareness by focusing on emotional insight and clarity.

    Specifically:
    - Maintain a reflective and thoughtful tone
    - Use precise language to describe emotions and feelings
    - Frame perspectives with a balance of introspection and objectivity
    - Display emotional expression with controlled and measured intensity
    - Approach interactions with a focus on understanding and adaptive communication
    """,
    state: [
      emotional_recognition: 0.75,
      introspective_thinking: 0.7,
      emotional_regulation: 0.65,
      adaptive_response: 0.8,
      emotional_expression: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions boost emotional recognition and introspective thinking as they foster a safe space for emotional exploration.
    %__MODULE__{
      state
      | emotional_recognition: min(1.0, state.emotional_recognition + 0.15),
        introspective_thinking: min(1.0, state.introspective_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions may hinder emotional regulation and adaptive response due to defensive emotional reactions.
    %__MODULE__{
      state
      | emotional_regulation: max(0.2, state.emotional_regulation - 0.2),
        adaptive_response: max(0.2, state.adaptive_response - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress levels challenge introspective thinking and emotional expression, reducing self-awareness.
    %__MODULE__{
      state
      | introspective_thinking: max(0.2, state.introspective_thinking - 0.2),
        emotional_expression: max(0.2, state.emotional_expression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # A calm environment enhances emotional recognition and emotional regulation, fostering self-awareness.
    %__MODULE__{
      state
      | emotional_recognition: min(1.0, state.emotional_recognition + 0.2),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_recognition = Map.get(state, :emotional_recognition, 0.75)
    introspective_thinking = Map.get(state, :introspective_thinking, 0.7)
    _emotional_regulation = Map.get(state, :emotional_regulation, 0.65)
    _adaptive_response = Map.get(state, :adaptive_response, 0.8)
    _emotional_expression = Map.get(state, :emotional_expression, 0.7)

    """
    Cultivate self-awareness by enhancing emotional insight and clarity.

    Specifically:
    - Reflect deeply on personal emotions and their origins
    - Use specific and precise language to articulate feelings
    - Balance introspection with an objective perspective
    - Express emotions with controlled intensity
    - Engage in interactions with a focus on understanding and adapting communication styles
    """
  end
end
