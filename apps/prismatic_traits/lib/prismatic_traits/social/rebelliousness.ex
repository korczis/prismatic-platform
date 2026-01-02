defmodule PrismaticTraits.Social.Rebelliousness do
  @moduledoc """
  Rebelliousness trait implementation representing a strong inclination towards challenging norms and questioning authority.

  This trait reflects a tendency toward non-conformity, independence, and skepticism, and influences behaviors like questioning traditional methods, resisting authority, and valuing personal freedom.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost rebelliousness as they validate the need for change and innovation.
      positive: 1.2,
      # Baseline, no significant impact on rebelliousness.
      neutral: 1.0,
      # Negative interactions can slightly reduce rebelliousness as they might focus on self-preservation.
      negative: 0.8,
      # During conflict, rebelliousness may decrease to avoid escalation and potential isolation.
      conflict: 0.7
    },
    authority_presence: %{
      # Presence of strong authority can suppress rebelliousness as it might lead to caution.
      strong: 0.6,
      # Moderate authority presence allows for some rebellious tendencies to surface.
      moderate: 0.9,
      # Weak authority presence enhances rebelliousness as there's less fear of repercussions.
      weak: 1.3,
      # Complete absence of authority significantly boosts rebelliousness, encouraging free expression.
      absent: 1.5
    },
    peer_pressure: %{
      # High peer pressure can suppress rebelliousness as the desire to conform can dominate.
      high: 0.7,
      # Moderate peer pressure allows for a balance, maintaining some level of rebelliousness.
      moderate: 0.9,
      # Low peer pressure encourages more rebellious actions due to decreased social constraints.
      low: 1.2,
      # Without peer pressure, rebelliousness thrives as there's no external push to conform.
      none: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :rebelliousness,
    # Reflects a robust inclination towards rebellious behavior.
    base_strength: 70,
    description: """
    Rebelliousness embodies a spirit of defiance and a strong desire to challenge the status quo.
    Individuals with this trait often question norms, resist authority, and seek to forge their own paths.
    This trait influences behaviors such as critical thinking, assertive communication, and a preference for innovation over tradition.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Personality.Independence,
      PrismaticTraits.Behavioral.Adventurousness
    ],
    opposing_traits: [
      PrismaticTraits.Social.Conformity,
      PrismaticTraits.Social.Submissiveness,
      PrismaticTraits.Cognitive.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :innovation,
      :assertiveness,
      :independence,
      :risk_taking
    ],
    prompt_instructions: """
    Express rebelliousness with a focus on innovation and challenging norms.

    Specifically:
    - Use assertive and confident language to convey ideas
    - Employ vivid and bold vocabulary to stress defiance
    - Frame discussions from a perspective of questioning and re-evaluation
    - Express emotions with intensity and passion
    - Approach interactions with a willingness to challenge and debate
    """,
    state: [
      critical_thinking: 0.8,
      innovation: 0.75,
      assertiveness: 0.85,
      independence: 0.9,
      risk_taking: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :authority_challenged}) do
    # Challenging authority provides reinforcement for rebelliousness, increasing certain aspects.
    %__MODULE__{
      state
      | assertiveness: min(1.0, state.assertiveness + 0.1),
        independence: min(1.0, state.independence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :peer_support}) do
    # Support from peers boosts confidence in rebellious actions, enhancing risk-taking and innovation.
    %__MODULE__{
      state
      | risk_taking: min(1.0, state.risk_taking + 0.15),
        innovation: min(1.0, state.innovation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :confronted_by_authority}) do
    # Confrontation with authority can temporarily suppress rebellious tendencies to avoid conflict.
    %__MODULE__{
      state
      | assertiveness: max(0.2, state.assertiveness - 0.2),
        independence: max(0.2, state.independence - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_conformity}) do
    # Group conformity pressures can diminish rebellious traits, reducing critical thinking and innovation.
    %__MODULE__{
      state
      | critical_thinking: max(0.2, state.critical_thinking - 0.2),
        innovation: max(0.2, state.innovation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    critical_thinking = Map.get(state, :critical_thinking, 0.8)
    innovation = Map.get(state, :innovation, 0.75)
    _assertiveness = Map.get(state, :assertiveness, 0.85)
    _independence = Map.get(state, :independence, 0.9)
    _risk_taking = Map.get(state, :risk_taking, 0.7)

    """
    Emphasize rebelliousness by focusing on critical thinking and innovation.

    Specifically:
    - Analyze situations with a critical eye and question underlying assumptions
    - Propose innovative solutions that break away from conventional methods
    - Engage in discussions with a clear, assertive tone, promoting open debate
    - Highlight the importance of independence and the courage to take calculated risks
    - Communicate with a flair for creative expression and a challenge to the status quo
    """
  end
end
