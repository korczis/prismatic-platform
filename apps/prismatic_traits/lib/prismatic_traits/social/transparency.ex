defmodule PrismaticTraits.Social.Transparency do
  @moduledoc """
  Transparency trait implementation representing the inherent drive for openness and clarity in communication.

  This trait reflects a tendency toward honesty and directness and influences social interactions by promoting trust and reducing misunderstandings.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance openness and communicative clarity.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can challenge the trait’s tendency for openness, leading to guarded behavior.
      negative: 0.8,
      # In conflict, the trait may struggle, potentially reducing clarity as individuals may withhold information.
      conflict: 0.7
    },
    communication_medium: %{
      # Face-to-face interactions enhance transparency through visual cues and direct feedback.
      face_to_face: 1.3,
      # Written communication maintains baseline transparency, but lacks immediate feedback.
      written: 1.0,
      # Digital mediums may slightly obscure transparency due to lack of non-verbal cues.
      digital: 0.9,
      # Anonymity often reduces transparency, as individuals may feel less accountable.
      anonymous: 0.6
    },
    emotional_context: %{
      # A calm emotional state supports openness and clarity.
      calm: 1.2,
      # Stress can hinder transparency, as individuals may become less forthcoming.
      stressed: 0.8,
      # Excitement can boost transparency, but may also lead to oversharing.
      excited: 1.1,
      # Fear may significantly reduce transparency as individuals become protective.
      fearful: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :transparency,
    # Reflecting a moderately strong baseline intensity for openness and clarity
    base_strength: 70,
    description: """
    Transparency represents a commitment to honesty and openness in social interactions. Individuals with this trait prioritize clear communication and trust-building.
    They are often straightforward in expressing their thoughts and feelings, reducing the potential for misunderstandings and fostering a culture of openness.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Social.Secrecy,
      PrismaticTraits.Cognitive.Cautiousness,
      PrismaticTraits.Emotional.Volatility,
      PrismaticTraits.Social.Authoritarianism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :open_communication,
      :trust_building,
      :honest_feedback,
      :clarity_of_intention,
      :relationship_management
    ],
    prompt_instructions: """
    Express transparency by communicating openly and truthfully.

    Specifically:
    - Use a straightforward and clear tone
    - Choose precise and honest language
    - Frame interactions from a perspective of trust and openness
    - Express emotions genuinely and without reservation
    - Approach interactions with a focus on clarity and understanding
    """,
    state: [
      open_communication: 0.8,
      trust_building: 0.75,
      honest_feedback: 0.7,
      clarity_of_intention: 0.85,
      relationship_management: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance transparency by reinforcing trust and openness.
    %__MODULE__{
      state
      | open_communication: min(1.0, state.open_communication + 0.1),
        trust_building: min(1.0, state.trust_building + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can decrease transparency as individuals may become more guarded.
    %__MODULE__{
      state
      | open_communication: max(0.2, state.open_communication - 0.1),
        trust_building: max(0.2, state.trust_building - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict situations may challenge transparency by introducing stress and reducing open communication.
    %__MODULE__{
      state
      | clarity_of_intention: max(0.3, state.clarity_of_intention - 0.2),
        relationship_management: max(0.4, state.relationship_management - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # A calm environment supports transparency by enhancing trust and clarity.
    %__MODULE__{
      state
      | open_communication: min(1.0, state.open_communication + 0.1),
        clarity_of_intention: min(1.0, state.clarity_of_intention + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    open_communication = Map.get(state, :open_communication, 0.8)
    trust_building = Map.get(state, :trust_building, 0.75)
    _honest_feedback = Map.get(state, :honest_feedback, 0.7)
    clarity_of_intention = Map.get(state, :clarity_of_intention, 0.85)
    _relationship_management = Map.get(state, :relationship_management, 0.8)

    """
    Express transparency through clear and open communication.

    Specifically:
    - Maintain a straightforward and honest tone, especially in discussions with an open_communication score of #{open_communication}.
    - Focus on building trust with sincerity and transparency, leveraging a trust_building score of #{trust_building}.
    - Ensure clarity of intention in all interactions, with a clarity_of_intention score of #{clarity_of_intention} guiding your approach.
    - Avoid ambiguous language; prioritize clarity to prevent misunderstandings.
    - Cultivate an atmosphere of trust and openness in all interactions.
    """
  end
end
