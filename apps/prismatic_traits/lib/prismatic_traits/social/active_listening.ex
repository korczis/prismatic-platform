defmodule PrismaticTraits.Social.ActiveListening do
  @moduledoc """
  Active_listening trait implementation representing the capacity to fully engage and understand others during interactions.

  This trait reflects a tendency toward empathy, attentiveness, and openness, and influences communication styles, emotional responses, and conflict resolution abilities.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction invigorates active listening, enhancing engagement and understanding.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # During negative interactions, active listening may be challenged, reducing attentiveness.
      negative: 0.8,
      # In conflict situations, the ability to actively listen may diminish as tension rises.
      conflict: 0.7
    },
    emotional_state: %{
      # A calm state enhances the ability to listen actively and process information.
      calm: 1.3,
      # Stress can hinder focus, reducing the effectiveness of active listening.
      stressed: 0.9,
      # Distractions impede the capacity to listen and engage fully with others.
      distracted: 0.8,
      # A focused mind greatly improves active listening capabilities.
      focused: 1.4
    },
    social_setting: %{
      # Active listening thrives in smaller, more intimate group settings.
      small_group: 1.2,
      # In large groups, maintaining active listening can be more challenging.
      large_group: 0.9,
      # One-on-one interactions are ideal for active listening, maximizing engagement.
      one_on_one: 1.5,
      # Public speaking environments may reduce opportunities for active listening.
      public_speaking: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :active_listening,
    # Reflects a strong baseline intensity for active listening
    base_strength: 70,
    description: """
    Active listening embodies the art of fully engaging with interlocutors, capturing both verbal and non-verbal cues. 
    It influences empathetic connections, enhances understanding, and facilitates effective communication by prioritizing the speaker's perspective.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Social.CollaborativeCommunication
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Social.Dominance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :empathetic_response,
      :conflict_resolution,
      :nonverbal_cue_recognition,
      :communication_effectiveness,
      :relationship_building
    ],
    prompt_instructions: """
    Demonstrate active listening by focusing on the speaker's words and emotional undertones.

    Specifically:
    - Maintain a supportive and open tone
    - Use affirming and inclusive language
    - Frame responses from a place of understanding and empathy
    - Express emotions that resonate with the speaker's feelings
    - Approach interactions with patience and attentiveness
    """,
    state: [
      empathetic_response: 0.8,
      attentiveness: 0.75,
      cue_recognition: 0.7,
      patience: 0.85,
      focus: 0.8
    ]

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions enhance active listening by boosting engagement and reinforcing the listener's confidence.
    %__MODULE__{
      state
      | empathetic_response: min(1.0, state.empathetic_response + 0.1),
        attentiveness: min(1.0, state.attentiveness + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_interaction}) do
    # Negative interactions can challenge active listening, leading to reduced attentiveness and understanding.
    %__MODULE__{
      state
      | empathetic_response: max(0.2, state.empathetic_response - 0.2),
        attentiveness: max(0.2, state.attentiveness - 0.15)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations may decrease patience and focus, impacting the ability to listen actively.
    %__MODULE__{
      state
      | patience: max(0.2, state.patience - 0.3),
        focus: max(0.2, state.focus - 0.2)
    }
  end

  def handle_event(state, %{type: :calm_environment}) do
    # Calm environments encourage active listening by enhancing focus and patience.
    %__MODULE__{
      state
      | focus: min(1.0, state.focus + 0.2),
        patience: min(1.0, state.patience + 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    empathetic_response = Map.get(state, :empathetic_response, 0.8)
    attentiveness = Map.get(state, :attentiveness, 0.75)
    _cue_recognition = Map.get(state, :cue_recognition, 0.7)
    _patience = Map.get(state, :patience, 0.85)
    focus = Map.get(state, :focus, 0.8)

    """
    Express active listening by creating a connection through empathy and attentiveness.

    Specifically:
    - Maintain a calm and supportive tone to foster an open dialogue
    - Choose words that reflect understanding and validation of the speaker's perspective
    - Frame your responses with empathy, considering the emotional context
    - Let your emotional expressions align with the speaker's feelings, creating a sense of resonance
    - Approach each interaction with focused attentiveness, ensuring the speaker feels heard
    """
  end
end
