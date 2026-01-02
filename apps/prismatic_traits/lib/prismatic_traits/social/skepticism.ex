defmodule PrismaticTraits.Social.Skepticism do
  @moduledoc """
  Skepticism trait implementation representing a cautious and questioning mindset.

  This trait reflects a tendency toward critical analysis and doubt, influencing how individuals evaluate information and interact with others.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can slightly reduce skepticism as trust is built.
      positive: 1.2,
      # Baseline interaction does not alter the skeptical nature.
      neutral: 1.0,
      # Negative interactions reinforce skepticism, making individuals more doubtful.
      negative: 0.8,
      # During conflict, skepticism increases significantly as trust is questioned.
      conflict: 0.7
    },
    information_source: %{
      # Trusted sources slightly mitigate skepticism as credibility is established.
      trusted: 1.1,
      # Unknown sources maintain a baseline skepticism due to lack of prior trust.
      unknown: 0.9,
      # Unreliable sources significantly increase skepticism, leading to more scrutiny.
      unreliable: 0.7,
      # Authoritative sources may slightly reduce skepticism due to perceived expertise.
      authoritative: 1.3
    },
    decision_making: %{
      # Group consensus can lower skepticism as collective agreement is reached.
      group_consensus: 0.9,
      # Individual judgment fosters skepticism as personal biases are questioned.
      individual_judgment: 1.1,
      # Impulsive decisions enhance skepticism due to lack of thorough analysis.
      impulsive: 0.8,
      # Analytical decisions align with skepticism, reinforcing a cautious approach.
      analytical: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :skepticism,
    # Reflects a strong baseline intensity of skepticism.
    base_strength: 70,
    description: """
    Skepticism is a social trait characterized by a questioning attitude and a reluctance to accept information at face value.
    Individuals with high skepticism tend to critically evaluate information, often seeking additional evidence before forming conclusions.
    This trait influences communication styles, making individuals more likely to engage in probing questions and discussions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Caution
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Gullibility,
      PrismaticTraits.Emotional.Trust,
      PrismaticTraits.Social.Optimism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :information_analysis,
      :trust_evaluation,
      :decision_rigidity,
      :communication_style,
      :relationship_management
    ],
    prompt_instructions: """
    Express skepticism with a focus on critical evaluation and cautious interaction.

    Specifically:
    - Use a questioning tone to probe deeper into topics
    - Choose words that reflect doubt and require clarification
    - Frame discussions from a perspective that values evidence over assumptions
    - Express emotions through a lens of careful consideration, avoiding hasty judgments
    - Approach interactions with an emphasis on verifying claims and intentions
    """,
    state: [
      analytical_thinking: 0.8,
      trust_evaluation: 0.6,
      evidence_seeking: 0.75,
      communication_directness: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :trust_breach}) do
    # A breach of trust increases skepticism, leading to heightened analytical thinking and reduced trust evaluation.
    %__MODULE__{
      state
      | analytical_thinking: min(1.0, state.analytical_thinking + 0.1),
        trust_evaluation: max(0.0, state.trust_evaluation - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :credible_information}) do
    # Receiving credible information slightly decreases skepticism, enhancing trust evaluation.
    %__MODULE__{
      state
      | trust_evaluation: min(1.0, state.trust_evaluation + 0.2),
        evidence_seeking: max(0.5, state.evidence_seeking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_support}) do
    # Group support can reduce skepticism as shared beliefs are reinforced, decreasing analytical thinking.
    %__MODULE__{
      state
      | analytical_thinking: max(0.5, state.analytical_thinking - 0.1),
        communication_directness: min(1.0, state.communication_directness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    analytical_thinking = Map.get(state, :analytical_thinking, 0.8)
    trust_evaluation = Map.get(state, :trust_evaluation, 0.6)

    """
    Convey skepticism by emphasizing thorough analysis and cautious trust.

    Specifically:
    - Use a detailed, analytical approach when discussing topics
    - Maintain a tone that reflects a critical stance, questioning assumptions
    - Focus on evidence and verification when forming arguments
    - Highlight the importance of trust yet emphasize the need for clarity and proof
    - Encourage a dialogue that explores multiple perspectives and challenges the status quo
    """
  end
end
