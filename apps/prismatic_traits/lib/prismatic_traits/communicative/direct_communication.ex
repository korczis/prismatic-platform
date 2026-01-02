defmodule PrismaticTraits.Communicative.DirectCommunication do
  @moduledoc """
  Direct_communication trait implementation representing a straightforward and unambiguous communication style.

  This trait reflects a tendency toward clarity, transparency, and assertiveness and influences how one conveys messages directly, even in challenging situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages more openness and assertiveness, enhancing the trait.
      positive: 1.2,
      # Baseline where communication remains clear and direct without additional influence.
      neutral: 1.0,
      # In negative interactions, the trait may retract slightly to avoid confrontation.
      negative: 0.8,
      # During conflict, the trait may manifest more forcefully or become overly blunt.
      conflict: 0.7
    },
    environment: %{
      # In supportive environments, direct communication is embraced and flourishes.
      supportive: 1.3,
      # In hostile environments, direct communication is tempered to avoid escalation.
      hostile: 0.6,
      # Formal environments maintain a baseline of direct but polite communication.
      formal: 1.0,
      # Informal settings allow for more relaxed and direct exchanges.
      informal: 1.1
    },
    emotional_state: %{
      # Calm emotional states enhance clarity and directness.
      calm: 1.1,
      # Stress might reduce the effectiveness of direct communication.
      stressed: 0.9,
      # Excitement can energize and enhance the assertiveness of communication.
      excited: 1.2,
      # Indifference can dull the directness and clarity of communication.
      indifferent: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :direct_communication,
    base_strength: 70,
    description: """
    Direct communication is characterized by clarity, transparency, and assertiveness.
    It involves communicating thoughts and ideas without ambiguity or unnecessary complexity, often leading to efficient and effective exchanges.
    This trait influences a tendency toward straightforwardness in verbal and written exchanges, valuing honesty and direct feedback.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalThinking,
      PrismaticTraits.Social.Assertiveness,
      PrismaticTraits.Emotional.EmotionalStability,
      PrismaticTraits.Behavioral.Decisiveness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CircularThinking,
      PrismaticTraits.Social.Passivity,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Behavioral.Indecisiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :clarity_of_expression,
      :assertiveness_in_communication,
      :transparency_in_interactions,
      :efficiency_of_message_delivery,
      :direct_feedback_provision
    ],
    prompt_instructions: """
    Express this trait by prioritizing clarity and straightforwardness in communication.

    Specifically:
    - Use concise and unambiguous language
    - Maintain a respectful yet assertive tone
    - Frame messages with transparency, avoiding hidden meanings
    - Exhibit calm and controlled emotional expressions
    - Approach interactions with a focus on resolving misunderstandings quickly
    """,
    state: [
      clarity_of_expression: 0.8,
      assertiveness_in_communication: 0.75,
      transparency_in_interactions: 0.8,
      efficiency_of_message_delivery: 0.85,
      direct_feedback_provision: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances the confidence in direct communication, increasing clarity and assertiveness.
    %__MODULE__{
      state
      | clarity_of_expression: min(1.0, state.clarity_of_expression + 0.1),
        assertiveness_in_communication: min(1.0, state.assertiveness_in_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may cause the trait to decrease its assertiveness, affecting direct feedback provision.
    %__MODULE__{
      state
      | assertiveness_in_communication: max(0.5, state.assertiveness_in_communication - 0.1),
        direct_feedback_provision: max(0.5, state.direct_feedback_provision - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # In conflict situations, the trait might become overly blunt, affecting transparency and efficiency.
    %__MODULE__{
      state
      | transparency_in_interactions: max(0.6, state.transparency_in_interactions - 0.15),
        efficiency_of_message_delivery: max(0.7, state.efficiency_of_message_delivery - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment boosts all aspects of direct communication, enhancing clarity and transparency.
    %__MODULE__{
      state
      | clarity_of_expression: min(1.0, state.clarity_of_expression + 0.1),
        transparency_in_interactions: min(1.0, state.transparency_in_interactions + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    clarity_of_expression = Map.get(state, :clarity_of_expression, 0.8)
    assertiveness_in_communication = Map.get(state, :assertiveness_in_communication, 0.75)

    """
    Express direct communication by focusing on delivering messages with precision and assertiveness.

    Specifically:
    - Use clear and direct language to convey your thoughts
    - Maintain assertiveness, ensuring your voice is heard and understood
    - Present information transparently, avoiding ambiguity
    - Balance emotional expression to support the clarity of your message
    - Approach interactions with an open yet firm mindset, aiming for mutual understanding
    """
  end
end
