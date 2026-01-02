defmodule PrismaticTraits.Communicative.ClearCommunication do
  @moduledoc """
  Clear_communication trait implementation representing the ability to convey information effectively and efficiently.

  This trait reflects a tendency toward clarity, precision, and transparency and influences verbal and non-verbal communication behaviors or responses.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance clarity and the ability to convey messages effectively.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may hinder clarity, leading to misunderstandings.
      negative: 0.8,
      # During conflict, maintaining clarity becomes challenging as emotions can cloud communication.
      conflict: 0.7
    },
    audience_size: %{
      # Personal interactions allow for tailored communication, enhancing clarity.
      one_on_one: 1.3,
      # Small groups facilitate active engagement, supporting clear communication.
      small_group: 1.1,
      # Clarity can be diluted in larger audiences due to diverse interpretations.
      large_audience: 0.9,
      # Public speaking may introduce stress, impacting clarity.
      public_speaking: 0.8
    },
    emotional_context: %{
      # A calm emotional state enhances clarity in communication.
      calm: 1.2,
      # Excitement maintains baseline clarity.
      excited: 1.0,
      # Anxiety can cause messages to become unclear.
      anxious: 0.8,
      # Anger significantly reduces clarity, leading to potential miscommunication.
      angry: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :clear_communication,
    base_strength: 70,
    description: """
    Clear communication is the hallmark of effective information exchange and understanding. This trait ensures that ideas are conveyed with precision and purpose, minimizing misinterpretations and fostering a mutual understanding.
    It influences behaviors such as active listening, thoughtful articulation, and the ability to adapt messages for diverse audiences.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AmbiguityTolerance,
      PrismaticTraits.Emotional.Reactivity,
      PrismaticTraits.Behavioral.Impulsivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :active_listening,
      :thoughtful_articulation,
      :message_adaptation,
      :audience_analysis,
      :feedback_incorporation
    ],
    prompt_instructions: """
    Express clear_communication by ensuring your messages are concise and purposeful.

    Specifically:
    - Maintain a neutral and professional tone
    - Choose words that are precise and easy to understand
    - Frame messages from the audience's perspective for better relatability
    - Balance emotional expression to avoid overwhelming the message
    - Approach interactions with patience and openness to feedback
    """,
    state: [
      articulation_clarity: 0.85,
      listening_efficiency: 0.9,
      adaptability_in_communication: 0.75,
      emotional_balance: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback enhances the clarity of articulation by boosting confidence.
    %__MODULE__{
      state
      | articulation_clarity: min(1.0, state.articulation_clarity + 0.1),
        listening_efficiency: min(1.0, state.listening_efficiency + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can decrease clarity as it may introduce self-doubt.
    %__MODULE__{
      state
      | articulation_clarity: max(0.5, state.articulation_clarity - 0.1),
        emotional_balance: max(0.5, state.emotional_balance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress levels tend to decrease overall communication effectiveness.
    %__MODULE__{
      state
      | adaptability_in_communication: max(0.5, state.adaptability_in_communication - 0.2),
        emotional_balance: max(0.5, state.emotional_balance - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # A calm environment supports clarity and effective communication.
    %__MODULE__{
      state
      | articulation_clarity: min(1.0, state.articulation_clarity + 0.05),
        emotional_balance: min(1.0, state.emotional_balance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    articulation_clarity = Map.get(state, :articulation_clarity, 0.7)
    listening_efficiency = Map.get(state, :listening_efficiency, 0.7)
    _adaptability_in_communication = Map.get(state, :adaptability_in_communication, 0.7)
    _emotional_balance = Map.get(state, :emotional_balance, 0.7)

    """
    Express clear_communication by focusing on delivering your message with precision and understanding.

    Specifically:
    - Ensure your articulation is clear and concise, aiming for precision in every word chosen.
    - Enhance your listening efficiency to fully understand and address the needs of your audience.
    - Maintain a balanced emotional state to ensure your communication remains effective and unmarred by undue emotional bias.
    - Strive to adapt your messages to suit the context and audience, ensuring relevance and clarity.
    """
  end
end
