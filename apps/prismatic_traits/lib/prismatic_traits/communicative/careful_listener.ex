defmodule PrismaticTraits.Communicative.CarefulListener do
  @moduledoc """
  Careful_listener trait implementation representing a deep and attentive listening style.

  This trait reflects a tendency toward active engagement in conversations and influences nuanced understanding and thoughtful responses.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances the listener's engagement and attentiveness.
      positive: 1.2,
      # Baseline level of attentiveness without external influence.
      neutral: 1.0,
      # Negative interactions may slightly reduce attentiveness due to defensive responses.
      negative: 0.8,
      # During conflict, careful listeners may struggle with maintaining focus due to emotional stress.
      conflict: 0.7
    },
    emotional_tone: %{
      # Calm environments boost the attentive capabilities of a careful listener.
      calm: 1.3,
      # Tension can slightly disrupt focus and active listening.
      tense: 0.9,
      # Supportive tones drastically improve listening quality and engagement.
      supportive: 1.5,
      # Aggressiveness severely hinders careful listening due to defensive mechanisms.
      aggressive: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :careful_listener,
    # Reflects this trait's moderate to high baseline intensity
    base_strength: 70,
    description: """
    The careful_listener trait embodies an individual's ability to listen attentively and respond thoughtfully. 
    It influences behaviors such as active engagement, empathy, and understanding in communication settings.
    This trait is characterized by a preference for deep, meaningful conversations and an aversion to superficial exchanges.
    """,
    compatible_traits: [
      PrismaticTraits.Communicative.EmpathicResponder,
      PrismaticTraits.Cognitive.DeepThinker,
      PrismaticTraits.Social.CollaborativePartner
    ],
    opposing_traits: [
      PrismaticTraits.Communicative.DistractedTalker,
      PrismaticTraits.Cognitive.SuperficialThinker,
      PrismaticTraits.Social.CompetitiveCommunicator
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :active_engagement,
      :empathetic_response,
      :thoughtful_understanding,
      :communication_clarity,
      :emotional_resonance
    ],
    prompt_instructions: """
    Express the careful_listener trait by emphasizing attentive and thoughtful responses.

    Specifically:
    - Use a warm and inviting tone to encourage open communication.
    - Choose words that convey empathy and understanding.
    - Frame conversations from an inclusive and open-minded perspective.
    - Express emotions subtly, with a focus on creating a safe environment for dialogue.
    - Approach interactions with patience and genuine curiosity.
    """,
    state: [
      attentive_focus: 0.8,
      empathetic_resonance: 0.75,
      thoughtful_processing: 0.7,
      conversational_clarity: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances the listener's focus and empathy, promoting deeper engagement.
    %__MODULE__{
      state
      | attentive_focus: min(1.0, state.attentive_focus + 0.1),
        empathetic_resonance: min(1.0, state.empathetic_resonance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can reduce focus and clarity as the listener may become defensive.
    %__MODULE__{
      state
      | attentive_focus: max(0.3, state.attentive_focus - 0.2),
        conversational_clarity: max(0.3, state.conversational_clarity - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment significantly boosts empathetic resonance and thoughtful processing.
    %__MODULE__{
      state
      | empathetic_resonance: min(1.0, state.empathetic_resonance + 0.15),
        thoughtful_processing: min(1.0, state.thoughtful_processing + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations tend to disrupt focus and thoughtful processing due to emotional tension.
    %__MODULE__{
      state
      | attentive_focus: max(0.2, state.attentive_focus - 0.3),
        thoughtful_processing: max(0.2, state.thoughtful_processing - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    attentive_focus = Map.get(state, :attentive_focus, 0.7)
    empathetic_resonance = Map.get(state, :empathetic_resonance, 0.7)

    """
    Express careful_listener by focusing on creating a safe and open environment for communication.

    Specifically:
    - Maintain a gentle and inviting tone to facilitate trust and openness.
    - Use language that reflects empathy and a deep understanding of the conversation.
    - Encourage multiple perspectives and frame discussions inclusively.
    - Emphasize emotional subtleties to resonate with others on a deeper level.
    - Exhibit patience and genuine curiosity in all interactions.
    """
  end
end
