defmodule PrismaticTraits.Communicative.PassiveCommunication do
  @moduledoc """
  Passive_communication trait implementation representing a tendency towards indirect and reflective forms of communication.

  This trait reflects a tendency toward introspection and subtlety and influences how individuals might avoid direct confrontation and engage in more nuanced exchanges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, this trait flourishes, enhancing subtle and reflective exchanges.
      positive: 1.2,
      # Baseline where the trait maintains its standard influence without amplification or suppression.
      neutral: 1.0,
      # In negative interactions, this trait may withdraw, leading to reduced engagement.
      negative: 0.8,
      # During conflict, this trait tends to suppress direct communication in favor of avoidance.
      conflict: 0.7
    },
    environment: %{
      # A calm environment enhances the reflective nature of the trait, encouraging thoughtful communication.
      calm: 1.3,
      # Noisy settings may inhibit the trait's ability to reflect and communicate subtly.
      noisy: 0.9,
      # Supportive surroundings boost the trait's expression of passive communication.
      supportive: 1.4,
      # Hostile environments significantly suppress this trait's natural tendencies.
      hostile: 0.6
    },
    familiarity: %{
      # Familiarity allows for more nuanced and indirect communication, as comfort levels are high.
      familiar: 1.2,
      # Unfamiliar scenarios may lead to cautious communication, reducing the trait's expressiveness.
      unfamiliar: 0.9,
      # Trusted relationships enhance passive communication, fostering indirect yet meaningful exchanges.
      trusted: 1.3,
      # Lack of trust curtails the trait's expression, leading to reticence.
      untrusted: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :passive_communication,
    # Reflects a moderate baseline intensity, suitable for passive communication traits.
    base_strength: 68,
    description: """
    Passive communication is characterized by indirect and reflective exchanges, favoring subtlety over confrontation.
    This trait influences behaviors such as avoiding direct conflict, engaging in reflective listening, and communicating through non-verbal cues and subtle language.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.ReflectiveThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Personal.IntrinsicMotivation
    ],
    opposing_traits: [
      PrismaticTraits.Communicative.DirectCommunication,
      PrismaticTraits.Behavioral.Assertiveness,
      PrismaticTraits.Emotional.Anger
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :reflective_listening,
      :nonverbal_cues,
      :subtle_language,
      :conflict_avoidance,
      :empathy_expression,
      :introspective_thoughts
    ],
    prompt_instructions: """
    Express passive communication by adopting a calm, introspective tone.

    Specifically:
    - Use gentle and non-confrontational language.
    - Opt for indirect expressions and nuanced phrasing.
    - Frame thoughts from a reflective and empathetic perspective.
    - Convey emotions subtly, avoiding overt displays.
    - Approach interactions with a listening-first mindset.
    """,
    state: [
      reflective_listening: 0.75,
      nonverbal_cues: 0.8,
      subtle_language: 0.7,
      conflict_avoidance: 0.85,
      empathy_expression: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces the passive communication trait, enhancing reflective listening and empathy.
    %__MODULE__{
      state
      | reflective_listening: min(1.0, state.reflective_listening + 0.1),
        empathy_expression: min(1.0, state.empathy_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations cause the trait to retreat, reducing the use of subtle language and nonverbal cues.
    %__MODULE__{
      state
      | subtle_language: max(0.5, state.subtle_language - 0.2),
        nonverbal_cues: max(0.5, state.nonverbal_cues - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment boosts the trait, increasing reflective listening and nonverbal communication.
    %__MODULE__{
      state
      | reflective_listening: min(1.0, state.reflective_listening + 0.15),
        nonverbal_cues: min(1.0, state.nonverbal_cues + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :hostile_environment}) do
    # Hostile environments suppress passive communication, decreasing conflict avoidance and empathy.
    %__MODULE__{
      state
      | conflict_avoidance: max(0.5, state.conflict_avoidance - 0.3),
        empathy_expression: max(0.5, state.empathy_expression - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    reflective_listening = Map.get(state, :reflective_listening, 0.7)
    subtle_language = Map.get(state, :subtle_language, 0.7)

    """
    Embrace passive communication by prioritizing reflective and nuanced interactions.

    Specifically:
    - Engage in active listening, allowing others to express themselves fully.
    - Employ subtle language to convey thoughts without direct confrontation.
    - Reflect on underlying emotions and perspectives, fostering empathy.
    - Use nonverbal cues to enhance understanding and connection.
    - Maintain a calm demeanor, especially in challenging situations.
    """
  end
end
