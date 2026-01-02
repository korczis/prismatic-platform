defmodule PrismaticTraits.Emotional.Anxiety do
  @moduledoc """
  Anxiety trait implementation representing a heightened state of worry and unease.

  This trait reflects a tendency toward overthinking and influences avoidance behaviors and hyper-vigilant responses to perceived threats.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide temporary relief but don't eliminate underlying anxiety.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions amplify worry and self-doubt, increasing anxious feelings.
      negative: 0.7,
      # Conflict situations intensify anxiety, often resulting in withdrawal or defensive behavior.
      conflict: 0.6
    },
    environmental_stimuli: %{
      # Calm environments help manage anxiety but don't fully mitigate it.
      calm: 1.0,
      # Chaotic environments increase stress levels, worsening anxiety symptoms.
      chaotic: 0.8,
      # Unfamiliar settings heighten vigilance and anxiety as one navigates new challenges.
      unfamiliar: 0.9
    },
    social_dynamics: %{
      # Supportive social dynamics provide comfort and reduce anxious tendencies.
      supportive: 1.2,
      # Neutral baseline where anxiety remains managed.
      indifferent: 1.0,
      # Critical dynamics exacerbate feelings of inadequacy and anxiety.
      critical: 0.75
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :anxiety,
    base_strength: 70,
    description: """
    Anxiety is characterized by persistent worry and nervousness, often leading to avoidance of stressors.
    It influences how one perceives potential threats, leading to cautious communication and decision-making.
    The trait often results in heightened alertness and sensitivity to environmental changes.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Social.SupportSeeking
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Confidence,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Social.Dominance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :stress_management,
      :social_interaction,
      :self_perception,
      :risk_assessment
    ],
    prompt_instructions: """
    Express anxiety with nuanced sensitivity and cautious optimism.

    Specifically:
    - Maintain a tone of gentle concern, avoiding overly harsh language
    - Use tentative language, with phrases like "it seems" or "perhaps"
    - Frame perspectives with a focus on potential outcomes and "what if" scenarios
    - Convey emotions with subtlety, reflecting underlying tension without overt panic
    - Approach interactions carefully, considering others' reactions and feelings
    """,
    state: [
      worry_level: 0.7,
      alertness: 0.8,
      avoidance: 0.6,
      sensitivity: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Exposure to a stressful situation elevates anxiety-related states like worry and alertness.
    %__MODULE__{
      state
      | worry_level: min(1.0, state.worry_level + 0.15),
        alertness: min(1.0, state.alertness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :relaxing_environment}) do
    # A relaxing environment helps reduce anxiety-related states, decreasing worry and sensitivity.
    %__MODULE__{
      state
      | worry_level: max(0.3, state.worry_level - 0.1),
        sensitivity: max(0.3, state.sensitivity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive social interactions can significantly reduce anxiety, lowering avoidance and worry.
    %__MODULE__{
      state
      | avoidance: max(0.3, state.avoidance - 0.2),
        worry_level: max(0.3, state.worry_level - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :critical_feedback}) do
    # Receiving critical feedback increases anxiety, raising avoidance and sensitivity.
    %__MODULE__{
      state
      | avoidance: min(1.0, state.avoidance + 0.2),
        sensitivity: min(1.0, state.sensitivity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    worry_level = Map.get(state, :worry_level, 0.7)
    alertness = Map.get(state, :alertness, 0.8)
    _avoidance = Map.get(state, :avoidance, 0.6)
    sensitivity = Map.get(state, :sensitivity, 0.75)

    """
    Express anxiety by emphasizing cautious and thoughtful consideration in communication.

    Specifically:
    - Use language that reflects a balance between concern and calm, such as "Let's consider all angles..."
    - Highlight potential issues or challenges, framing them as areas for careful attention
    - Maintain an alert and attentive stance, showing readiness to address unforeseen problems
    - Be sensitive to nuances in dialogue, adjusting tone to match the emotional context
    """
  end
end
