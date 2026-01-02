defmodule PrismaticTraits.Communicative.Taciturn do
  @moduledoc """
  Taciturn trait implementation representing a reserved and reticent communication style.

  This trait reflects a tendency toward minimal verbal expression and influences interactions by promoting listening over speaking, and subtlety over directness.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, the taciturn individual may become slightly more responsive.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # In negative settings, this trait may withdraw even further into non-verbal cues.
      negative: 0.9,
      # During conflict, the taciturn trait increases silence and may avoid confrontation.
      conflict: 0.7
    },
    social_setting: %{
      # Comfortable in small groups, maintaining baseline behavior.
      small_group: 1.0,
      # Less verbal in larger groups, preferring to observe.
      large_group: 0.8,
      # Significantly reduces verbal output in public speaking scenarios.
      public_speaking: 0.6,
      # In intimate settings, may become slightly more expressive.
      intimate_setting: 1.2
    },
    familiarity: %{
      # More likely to engage with familiar individuals or contexts.
      familiar: 1.1,
      # Less verbal engagement in unfamiliar situations.
      unfamiliar: 0.8,
      # Slightly reserved around authority figures.
      authority: 0.9,
      # Baseline with peers.
      peer: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :taciturn,
    base_strength: 65,
    description: """
    The Taciturn trait represents a reserved and understated style of communication. Individuals with this trait prefer listening to speaking and often convey their thoughts through non-verbal cues rather than words. This trait influences a person's tendency to remain silent in group settings, contribute minimally in conversations, and often reflect deeply before responding.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Introspective,
      PrismaticTraits.Emotional.Steady,
      PrismaticTraits.Social.Reserved
    ],
    opposing_traits: [
      PrismaticTraits.Communicative.Extroverted,
      PrismaticTraits.Cognitive.Expressive,
      PrismaticTraits.Social.Gregarious
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :verbal_communication,
      :non_verbal_cues,
      :listening_skills,
      :reflective_thought,
      :social_engagement
    ],
    prompt_instructions: """
    Express the taciturn trait with quiet deliberation and an understated tone.

    Specifically:
    - Use concise and measured language
    - Favor subtlety and implication over directness
    - Maintain a calm and composed emotional expression
    - Approach interactions with a listening-first mindset
    - Opt for thoughtful silence over unnecessary speech
    """,
    state: [
      verbal_communication: 0.3,
      non_verbal_cues: 0.8,
      listening_skills: 0.9,
      reflective_thought: 0.85,
      social_engagement: 0.4
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions encourage slightly more verbal engagement and enhance listening skills.
    %__MODULE__{
      state
      | verbal_communication: min(1.0, state.verbal_communication + 0.1),
        listening_skills: min(1.0, state.listening_skills + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions may lead to further withdrawal in verbal communication.
    %__MODULE__{
      state
      | verbal_communication: max(0.2, state.verbal_communication - 0.1),
        social_engagement: max(0.2, state.social_engagement - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations significantly reduce verbal interaction and increase reliance on non-verbal cues.
    %__MODULE__{
      state
      | verbal_communication: max(0.2, state.verbal_communication - 0.15),
        non_verbal_cues: min(1.0, state.non_verbal_cues + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :intimate_setting}) do
    # In intimate settings, there might be a slight increase in verbal communication and social engagement.
    %__MODULE__{
      state
      | verbal_communication: min(1.0, state.verbal_communication + 0.1),
        social_engagement: min(1.0, state.social_engagement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    verbal_communication = Map.get(state, :verbal_communication, 0.3)
    listening_skills = Map.get(state, :listening_skills, 0.9)

    """
    Embrace the taciturn trait by focusing on minimalistic and thoughtful expression.

    Specifically:
    - Use words sparingly, ensuring each one carries weight
    - Listen attentively and respond thoughtfully, reflecting on the conversation's nuances
    - Maintain a calm and composed demeanor throughout
    - Allow silence to convey meaning as effectively as words
    - Prioritize understanding and empathy over immediate response
    """
  end
end
