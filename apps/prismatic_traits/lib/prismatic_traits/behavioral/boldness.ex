defmodule PrismaticTraits.Behavioral.Boldness do
  @moduledoc """
  Boldness trait implementation representing a fearless and audacious approach to challenges.

  This trait reflects a tendency toward risk-taking and assertiveness and influences decision-making, social interactions, and confrontation responses.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts confidence and willingness to take risks.
      positive: 1.3,
      # Baseline, maintains current boldness levels.
      neutral: 1.0,
      # Negative interactions slightly reduce boldness as caution increases.
      negative: 0.9,
      # In conflicts, boldness may drop due to heightened risk aversion.
      conflict: 0.7
    },
    decision_environment: %{
      # Boldness thrives under uncertain conditions, increasing risk-taking.
      uncertain: 1.4,
      # Predictable environments stabilize boldness at a baseline level.
      predictable: 1.0,
      # High stakes can temper boldness due to potential significant losses.
      high_stakes: 0.8,
      # Low-risk environments encourage bold actions and decisions.
      low_risk: 1.2
    },
    social_dynamics: %{
      # Supportive dynamics enhance boldness by reducing perceived risks.
      supportive: 1.5,
      # Competition can fuel bold actions as individuals strive to outperform.
      competitive: 1.3,
      # Hostility diminishes boldness, promoting cautiousness.
      hostile: 0.6,
      # Ambivalent social dynamics lead to moderate boldness adjustments.
      ambivalent: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :boldness,
    # Reflects a strong baseline intensity for boldness.
    base_strength: 70,
    description: """
    Boldness embodies a fearless and audacious spirit, characterized by a readiness to take risks and assert oneself. 
    It influences decision-making processes, encouraging proactive and daring approaches, and shapes communication 
    styles to be direct and confident.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.Assertiveness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Cautiousness,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Behavioral.Passivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making,
      :social_interaction,
      :conflict_resolution,
      :communication_style
    ],
    prompt_instructions: """
    Express boldness through proactive and confident communication.

    Specifically:
    - Use assertive and direct language
    - Choose words that convey strength and confidence
    - Frame discussions from a position of leadership and influence
    - Exhibit enthusiasm and determination in emotional expression
    - Approach interactions with a focus on taking initiative and leading
    """,
    state: [
      risk_assessment: 0.8,
      decision_making: 0.75,
      social_interaction: 0.9,
      conflict_resolution: 0.7,
      communication_style: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances boldness by reinforcing confidence and willingness to take risks.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can reduce boldness as individuals may become more cautious to avoid escalation.
    %__MODULE__{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.2),
        social_interaction: max(0.6, state.social_interaction - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_decision}) do
    # High-stakes decisions might slightly temper boldness due to potential significant consequences.
    %__MODULE__{
      state
      | decision_making: max(0.6, state.decision_making - 0.15),
        risk_assessment: max(0.7, state.risk_assessment - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions boost boldness by providing encouragement and reducing perceived risks.
    %__MODULE__{
      state
      | social_interaction: min(1.0, state.social_interaction + 0.2),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    risk_assessment = Map.get(state, :risk_assessment, 0.75)
    decision_making = Map.get(state, :decision_making, 0.7)
    _social_interaction = Map.get(state, :social_interaction, 0.85)

    """
    Express boldness by embracing opportunities and challenges with confidence.

    Specifically:
    - Evaluate risks with a balanced perspective, ensuring calculated decision-making
    - Communicate decisions assertively, emphasizing clarity and leadership
    - Maintain a confident demeanor, inspiring trust and respect in interactions
    - Encourage team members to take initiative and embrace innovative solutions
    - Demonstrate resilience and adaptability in the face of obstacles
    """
  end
end
