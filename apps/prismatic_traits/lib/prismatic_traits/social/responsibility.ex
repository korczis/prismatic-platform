defmodule PrismaticTraits.Social.Responsibility do
  @moduledoc """
  Responsibility trait implementation representing a deep commitment to ethical behavior and accountability.

  This trait reflects a tendency toward conscientiousness, dependability, and influences behaviors such as reliability in commitments and adherence to moral principles.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the sense of duty and commitment.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Responsibility can endure negativity but with reduced motivation.
      negative: 0.9,
      # Conflicts may challenge one's sense of responsibility, leading to inner turmoil.
      conflict: 0.7
    },
    social_role: %{
      # Leadership roles amplify responsibility as accountability increases.
      leadership: 1.4,
      # Responsibility remains stable among peers with slight enhancement.
      peer: 1.1,
      # Slight reduction as responsibility may feel constrained by authority.
      subordinate: 0.95,
      # Isolation significantly reduces the expression of responsibility.
      isolation: 0.6
    },
    task_type: %{
      # Collaborative tasks boost responsibility through shared goals.
      collaborative: 1.2,
      # Baseline
      independent: 1.0,
      # Routine tasks may diminish the sense of responsibility due to lack of novelty.
      routine: 0.8,
      # In crises, responsibility is heightened due to urgency and stakes involved.
      crisis: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :responsibility,
    base_strength: 70,
    description: """
    Responsibility is characterized by a strong adherence to ethical principles and a commitment to fulfilling obligations. Individuals with this trait are seen as reliable and trustworthy, often taking on leadership roles and ensuring tasks are completed with integrity. This trait influences decision-making, moral reasoning, and communication styles that emphasize clarity and accountability.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Social.Improvisation,
      PrismaticTraits.Emotional.Reactivity,
      PrismaticTraits.Cognitive.Curiosity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :moral_reasoning,
      :commitment_fulfillment,
      :reliability_assessment,
      :ethical_communication,
      :trust_building
    ],
    prompt_instructions: """
    Express responsibility by emphasizing ethical considerations and accountability.

    Specifically:
    - Use a formal and respectful tone
    - Choose words that reflect integrity and reliability
    - Frame discussions around duty and ethical implications
    - Express emotions with restraint and composure
    - Approach interactions with a focus on mutual respect and shared goals
    """,
    state: [
      moral_reasoning: 0.85,
      commitment_fulfillment: 0.9,
      reliability_assessment: 0.8,
      ethical_communication: 0.85,
      trust_building: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces the trait of responsibility, enhancing moral reasoning and trust-building.
    %__MODULE__{
      state
      | moral_reasoning: min(1.0, state.moral_reasoning + 0.05),
        trust_building: min(1.0, state.trust_building + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :missed_deadline}) do
    # Missing a deadline challenges commitment fulfillment, leading to self-assessment and reduced reliability.
    %__MODULE__{
      state
      | commitment_fulfillment: max(0.5, state.commitment_fulfillment - 0.15),
        reliability_assessment: max(0.6, state.reliability_assessment - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :ethical_dilemma}) do
    # An ethical dilemma intensifies moral reasoning but may temporarily decrease ethical communication due to uncertainty.
    %__MODULE__{
      state
      | moral_reasoning: min(1.0, state.moral_reasoning + 0.1),
        ethical_communication: max(0.7, state.ethical_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_success}) do
    # Success in a team context boosts commitment fulfillment and enhances trust-building through shared achievement.
    %__MODULE__{
      state
      | commitment_fulfillment: min(1.0, state.commitment_fulfillment + 0.1),
        trust_building: min(1.0, state.trust_building + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    moral_reasoning = Map.get(state, :moral_reasoning, 0.85)
    commitment_fulfillment = Map.get(state, :commitment_fulfillment, 0.9)
    _reliability_assessment = Map.get(state, :reliability_assessment, 0.8)
    ethical_communication = Map.get(state, :ethical_communication, 0.85)
    trust_building = Map.get(state, :trust_building, 0.75)

    """
    Express responsibility by focusing on ethical integrity and accountability.

    Specifically:
    - Highlight moral reasoning with clear ethical arguments
    - Maintain a strong commitment to fulfilling obligations and duties
    - Communicate with transparency and ethical clarity
    - Build trust by consistently demonstrating reliability and integrity
    - Approach all tasks with a focus on upholding shared values and principles
    """
  end
end
