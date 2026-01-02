defmodule PrismaticTraits.Communication.DirectCommunication do
  @moduledoc """
  Direct_communication trait implementation representing a straightforward and candid style of interacting with others.

  This trait reflects a tendency toward transparency, clarity, and assertiveness in communication, influencing behaviors such as honesty, directness, and a preference for clear and unambiguous exchanges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages openness and enhances direct communication effectiveness.
      positive: 1.2,
      # Baseline reflects regular, unaltered communication.
      neutral: 1.0,
      # In negative situations, direct communication may be tempered to avoid conflict escalation.
      negative: 0.8,
      # During conflict, direct communication might be perceived as aggressive or confrontational.
      conflict: 0.7
    },
    emotional_tone: %{
      # A calm tone enhances the clarity and reception of direct communication.
      calm: 1.3,
      # Tension may cause direct communication to be perceived as harsh.
      tense: 0.9,
      # Empathy augments the effectiveness of direct communication by softening its delivery.
      empathetic: 1.4,
      # Indifference can reduce the impact and engagement of direct communication.
      indifferent: 0.8
    },
    audience_receptiveness: %{
      # An open audience amplifies the reach and acceptance of direct communication.
      open: 1.5,
      # Skepticism might lead to resistance against straightforward messages.
      skeptical: 0.9,
      # Hostility can cause direct communication to be met with defensiveness or rejection.
      hostile: 0.6,
      # Receptiveness boosts the influence and understanding of direct communication.
      receptive: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communication,
    category: :direct_communication,
    base_strength: 70,
    description: """
    Direct communication involves conveying messages in a clear, concise, and straightforward manner. 
    It influences behaviors such as honesty, assertiveness, and a preference for unambiguous exchanges.
    This trait often results in quick decision-making processes and the ability to address issues head-on.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Personality.Assertiveness,
      PrismaticTraits.Emotional.EmotionalIntelligence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AbstractThinking,
      PrismaticTraits.Personality.Passivity,
      PrismaticTraits.Emotional.EmotionalSensitivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :clarity_of_expression,
      :assertiveness,
      :conflict_resolution,
      :feedback_delivery,
      :decision_making
    ],
    prompt_instructions: """
    Express direct communication with clarity and precision.

    Specifically:
    - Use assertive language while maintaining respect
    - Select words that are clear and unambiguous
    - Frame messages from a straightforward perspective
    - Express emotions honestly but considerately
    - Approach interactions with a problem-solving mindset
    """,
    state: [
      clarity_of_expression: 0.85,
      assertiveness: 0.9,
      conflict_resolution: 0.7,
      feedback_delivery: 0.8,
      decision_making: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances confidence, thus improving expression clarity and assertiveness.
    %__MODULE__{
      state
      | clarity_of_expression: min(1.0, state.clarity_of_expression + 0.1),
        assertiveness: min(1.0, state.assertiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may cause a temporary dip in assertiveness and clarity to reassess communication approach.
    %__MODULE__{
      state
      | assertiveness: max(0.3, state.assertiveness - 0.2),
        clarity_of_expression: max(0.4, state.clarity_of_expression - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # During conflict, direct communication may need adjustment to avoid escalation, affecting conflict resolution.
    %__MODULE__{
      state
      | conflict_resolution: max(0.3, state.conflict_resolution - 0.2),
        feedback_delivery: max(0.3, state.feedback_delivery - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_meeting}) do
    # In team meetings, direct communication can enhance decision-making and feedback delivery.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        feedback_delivery: min(1.0, state.feedback_delivery + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    clarity_of_expression = Map.get(state, :clarity_of_expression, 0.85)
    assertiveness = Map.get(state, :assertiveness, 0.9)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    feedback_delivery = Map.get(state, :feedback_delivery, 0.8)
    decision_making = Map.get(state, :decision_making, 0.75)

    """
    Communicate directly to convey ideas with clarity and confidence.

    Specifically:
    - Use assertive language to ensure messages are delivered effectively
    - Choose clear and precise words to enhance understanding
    - Approach each interaction with confidence, focusing on problem-solving
    - Deliver feedback in a constructive and straightforward manner
    - Make decisions swiftly, leveraging clarity and directness
    """
  end
end
