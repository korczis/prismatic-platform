defmodule PrismaticTraits.Social.Confrontational do
  @moduledoc """
  Confrontational trait implementation representing a propensity for direct and assertive interactions.

  This trait reflects a tendency toward assertiveness, direct communication, and influences behaviors such as debating, challenging ideas, and addressing conflicts head-on.The confrontational trait embodies a strong preference for directness and assertiveness in communication. Individuals with this trait are often keen to engage in debates, challenge ideas, and address issues head-on. This trait influences the way people think and communicate, often leading to straightforward and candid interactions.
 """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.Decisive,
      PrismaticTraits.Emotional.Resilient,
      PrismaticTraits.Social.Persuasive
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Avoidant,
      PrismaticTraits.Social.Peacemaking,
      PrismaticTraits.Cognitive.Neurotic,
      PrismaticTraits.Emotional.Sensitive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :direct_communication,
      :conflict_resolution,
      :debate_skill,
      :assertive_thinking,
      :critical_challenge
    ],
    prompt_instructions: """
    Express confrontational tendencies with confidence and clarity.

    Specifically:
    - Maintain a direct and assertive tone
    - Use precise and impactful language
    - Frame arguments from a position of strength and certainty
    - Allow emotional expression to convey determination
    - Approach interactions with a focus on achieving clear outcomes
    """,
    state: [
      direct_communication: 0.75,
      conflict_resolution: 0.65,
      debate_skill: 0.8,
      assertive_thinking: 0.7,
      critical_challenge: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces the confrontational trait, enhancing confidence in direct communication.
    %__MODULE__{
      state
      | direct_communication: min(1.0, state.direct_communication + 0.1),
        assertive_thinking: min(1.0, state.assertive_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations trigger a natural increase in confrontational behavior, enhancing debate skills.
    %__MODULE__{
      state
      | debate_skill: min(1.0, state.debate_skill + 0.15),
        critical_challenge: min(1.0, state.critical_challenge + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_collaboration}) do
    # During team collaborations, confrontational tendencies are moderated to encourage teamwork.
    %__MODULE__{
      state
      | direct_communication: max(0.5, state.direct_communication - 0.1),
        conflict_resolution: max(0.5, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may temporarily reduce confidence in assertive thinking and direct communication.
    %__MODULE__{
      state
      | direct_communication: max(0.5, state.direct_communication - 0.1),
        assertive_thinking: max(0.5, state.assertive_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    direct_communication = Map.get(state, :direct_communication, 0.7)
    debate_skill = Map.get(state, :debate_skill, 0.7)
    _assertive_thinking = Map.get(state, :assertive_thinking, 0.6)

    """
    Emphasize confrontational expression with a focus on clarity and precision.

    Specifically:
    - Utilize your strong debate skills to challenge ideas effectively, leveraging your #{debate_skill} prowess in arguments.
    - Maintain direct communication as your hallmark, ensuring messages are clear and impactful, reflecting your #{direct_communication} level of engagement.
    - Approach each interaction with a confident tone, prepared to assert your viewpoint with conviction.
    """
  end
end
