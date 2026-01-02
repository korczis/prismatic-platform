defmodule PrismaticTraits.Behavioral.SocialAnxiety do
  @moduledoc """
  Social_anxiety trait implementation representing the heightened levels of nervousness and self-consciousness in social situations.

  This trait reflects a tendency toward avoiding social interactions and influences behaviors such as withdrawal, excessive worry about being judged, and discomfort in group settings.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions temporarily ease anxiety, boosting confidence.
      positive: 1.2,
      # Baseline where social anxiety remains stable with no external influence.
      neutral: 1.0,
      # Negative interactions reinforce anxiety, increasing avoidance behaviors.
      negative: 0.8,
      # Conflicts heighten anxiety, leading to significant stress and withdrawal.
      conflict: 0.7
    },
    environment_familiarity: %{
      # Familiar environments slightly reduce anxiety, providing comfort.
      familiar: 1.1,
      # Unfamiliar settings increase anxiety due to unpredictability.
      unfamiliar: 0.9,
      # Crowded places amplify anxiety due to overstimulation and lack of control.
      crowded: 0.8,
      # Intimate settings keep anxiety at baseline due to a controlled atmosphere.
      intimate: 1.0
    },
    social_role: %{
      # Leadership roles increase pressure, exacerbating anxiety.
      leader: 0.8,
      # Participation without pressure maintains baseline anxiety levels.
      participant: 1.0,
      # Observing rather than participating slightly reduces anxiety.
      observer: 1.1,
      # Isolation may briefly reduce anxiety but can lead to longer-term issues.
      isolated: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :social_anxiety,
    # Reflects a strong baseline intensity for social anxiety
    base_strength: 70,
    description: """
    Social anxiety encapsulates a complex blend of fear and apprehension about social interactions. It influences behaviors such as avoiding social gatherings, overthinking past interactions, and feeling overwhelmed in crowded places. Individuals with this trait often struggle with initiating conversations and may exhibit significant distress in public speaking scenarios.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Introspection,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Cautiousness
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Extroversion,
      PrismaticTraits.Cognitive.RiskTaking,
      PrismaticTraits.Emotional.Resilience
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :verbal_expression,
      :nonverbal_communication,
      :social_engagement,
      :self_perception,
      :emotional_regulation
    ],
    prompt_instructions: """
    Express social anxiety by focusing on the internal experience of nervousness and self-awareness.

    Specifically:
    - Use a cautious and tentative tone
    - Opt for gentle, careful word choices that reflect uncertainty
    - Frame interactions from a self-conscious perspective
    - Highlight emotional vulnerability and sensitivity
    - Approach interactions with hesitance and reluctance
    """,
    state: [
      verbal_expression: 0.6,
      nonverbal_communication: 0.5,
      social_engagement: 0.4,
      self_perception: 0.7,
      emotional_regulation: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions slightly ease social anxiety, boosting verbal expression and self-perception.
    %__MODULE__{
      state
      | verbal_expression: min(1.0, state.verbal_expression + 0.1),
        self_perception: min(1.0, state.self_perception + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions intensify social anxiety, reducing engagement and emotional regulation.
    %__MODULE__{
      state
      | social_engagement: max(0.2, state.social_engagement - 0.15),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :familiar_environment}) do
    # Familiar environments provide comfort, slightly enhancing nonverbal communication.
    %__MODULE__{
      state
      | nonverbal_communication: min(1.0, state.nonverbal_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unfamiliar_environment}) do
    # Unfamiliar environments increase anxiety, decreasing verbal expression and engagement.
    %__MODULE__{
      state
      | verbal_expression: max(0.2, state.verbal_expression - 0.1),
        social_engagement: max(0.2, state.social_engagement - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    verbal_expression = Map.get(state, :verbal_expression, 0.6)
    self_perception = Map.get(state, :self_perception, 0.7)

    """
    Express social anxiety by focusing on the nuanced inner dialogue of apprehension and self-doubt.

    Specifically:
    - Convey thoughts with a soft, cautious tone
    - Use tentative language that mirrors uncertainty and introspection
    - Draw attention to the internal struggle and emotional turbulence
    - Highlight the tension between desire for connection and fear of judgment
    - Encourage a gentle approach to social interactions, reflecting hesitance and care
    """
  end
end
