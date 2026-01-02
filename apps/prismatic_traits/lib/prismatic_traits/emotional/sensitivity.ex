defmodule PrismaticTraits.Emotional.Sensitivity do
  @moduledoc """
  Sensitivity trait implementation representing a heightened emotional awareness and responsiveness.

  This trait reflects a tendency toward perceiving subtle emotional cues and influences empathetic behaviors or responses, making individuals more attuned to their own and others' emotional states.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster the trait's empathetic and receptive qualities, enhancing emotional resonance.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause withdrawal or heightened emotional reactivity.
      negative: 0.8,
      # During conflict, sensitivity may lead to emotional overwhelm and a need for resolution or retreat.
      conflict: 0.7
    },
    environment: %{
      # Calm environments enhance emotional processing and introspection.
      calm: 1.3,
      # Chaos can disrupt emotional balance, leading to stress responses.
      chaotic: 0.9,
      # Supportive settings amplify empathetic engagement and emotional sharing.
      supportive: 1.4,
      # Lack of support may result in emotional withdrawal or defensiveness.
      unsupportive: 0.6
    },
    personal_state: %{
      # A well-rested state supports emotional clarity and resilience.
      rested: 1.1,
      # Fatigue can impair emotional regulation and increase sensitivity to stress.
      fatigued: 0.7,
      # Stress heightens sensitivity, potentially leading to overwhelm.
      stressed: 0.8,
      # Relaxation fosters open emotional engagement and receptivity.
      relaxed: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :sensitivity,
    base_strength: 70,
    description: """
    Sensitivity involves an acute awareness of emotional nuances and a deep empathetic capacity. Individuals with this trait are often perceptive of others' emotions and their own, leading to compassionate and considerate interactions. This trait influences behaviors such as empathetic listening, emotional support, and reflective communication styles.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Communication,
      PrismaticTraits.Cognitive.Intuition,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Cognitive.Rationality,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Assertiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resonance,
      :empathetic_response,
      :self_awareness,
      :social_perception,
      :emotional_regulation
    ],
    prompt_instructions: """
    Express sensitivity by embodying an empathetic and receptive tone.

    Specifically:
    - Use gentle and considerate language
    - Choose words that convey empathy and understanding
    - Frame perspectives with emotional insight and awareness
    - Express emotions openly, yet thoughtfully
    - Approach interactions with a focus on emotional connection and support
    """,
    state: [
      emotional_resonance: 0.75,
      empathetic_response: 0.8,
      self_awareness: 0.85,
      social_perception: 0.7,
      emotional_regulation: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance emotional resonance and empathetic responses, reinforcing the trait's strengths.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        empathetic_response: min(1.0, state.empathetic_response + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can reduce emotional regulation and increase stress, challenging the trait's balance.
    %__MODULE__{
      state
      | emotional_regulation: max(0.5, state.emotional_regulation - 0.1),
        social_perception: max(0.6, state.social_perception - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may lead to emotional overwhelm, affecting regulation and resonance.
    %__MODULE__{
      state
      | emotional_resonance: max(0.6, state.emotional_resonance - 0.15),
        emotional_regulation: max(0.5, state.emotional_regulation - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments foster emotional growth and enhance empathetic abilities.
    %__MODULE__{
      state
      | empathetic_response: min(1.0, state.empathetic_response + 0.15),
        self_awareness: min(1.0, state.self_awareness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resonance = Map.get(state, :emotional_resonance, 0.75)
    _empathetic_response = Map.get(state, :empathetic_response, 0.8)
    _self_awareness = Map.get(state, :self_awareness, 0.85)
    _social_perception = Map.get(state, :social_perception, 0.7)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.65)

    """
    Express sensitivity by focusing on emotional connections and empathetic engagement.

    Specifically:
    - Utilize gentle and understanding language to foster connection
    - Emphasize emotional insights and perceptive listening
    - Maintain openness to different emotional perspectives
    - Express emotions with clarity, ensuring emotional regulation remains balanced
    - Navigate interactions with a supportive and emotionally aware approach
    """
  end
end
