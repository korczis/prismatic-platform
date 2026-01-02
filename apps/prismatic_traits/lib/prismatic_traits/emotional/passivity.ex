defmodule PrismaticTraits.Emotional.Passivity do
  @moduledoc """
  Passivity trait implementation representing a subdued emotional response to external stimuli.

  This trait reflects a tendency toward avoidance of confrontation and influences behaviors such as withdrawal in social settings and delayed decision-making.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may slightly energize individuals, encouraging engagement.
      positive: 1.2,
      # Baseline where passivity remains unchanged.
      neutral: 1.0,
      # Negative interactions lead to increased withdrawal and avoidance.
      negative: 0.8,
      # Conflict results in significant retreat and reluctance to engage.
      conflict: 0.7
    },
    environmental_stress: %{
      # Low stress allows for a slight increase in engagement and response.
      low: 1.1,
      # Moderate stress maintains a baseline of passivity.
      moderate: 0.9,
      # High stress significantly amplifies passive behaviors, leading to withdrawal.
      high: 0.6
    },
    decision_requirement: %{
      # Immediate decisions increase stress and result in avoidance.
      immediate: 0.7,
      # Delayed decisions keep passivity at a normal level.
      delayed: 1.0,
      # Non-essential decisions encourage slight proactive behavior.
      non_essential: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :passivity,
    base_strength: 65,
    description: """
    Passivity is characterized by a reluctance to assert oneself in social or stressful situations.
    Individuals with this trait may exhibit indecision, withdrawal, and a preference for avoidance over confrontation.
    It influences communication styles to be more reserved and indirect, often leading to delayed responses.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Calmness
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Assertiveness,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Emotional.Aggressiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :interpersonal_communication,
      :decision_making,
      :conflict_management,
      :emotional_resilience,
      :social_engagement
    ],
    prompt_instructions: """
    Express passivity in interactions by adopting a gentle and non-confrontational tone.

    Specifically:
    - Use soft and considerate language
    - Frame responses with an indirect perspective
    - Convey emotions subtly and with restraint
    - Approach interactions with a focus on harmony and understanding
    - Prioritize listening over speaking in engagements
    """,
    state: [
      emotional_resilience: 0.6,
      social_engagement: 0.5,
      decision_making: 0.4,
      conflict_management: 0.3,
      interpersonal_communication: 0.5
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions slightly enhance engagement and reduce passivity.
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations increase withdrawal and decrease active engagement.
    %__MODULE__{
      state
      | conflict_management: max(0.2, state.conflict_management - 0.2),
        decision_making: max(0.2, state.decision_making - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_event}) do
    # High stress events amplify passive behavior and decrease resilience.
    %__MODULE__{
      state
      | emotional_resilience: max(0.2, state.emotional_resilience - 0.25),
        interpersonal_communication: max(0.2, state.interpersonal_communication - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resilience = Map.get(state, :emotional_resilience, 0.6)
    social_engagement = Map.get(state, :social_engagement, 0.5)
    decision_making = Map.get(state, :decision_making, 0.4)
    _conflict_management = Map.get(state, :conflict_management, 0.3)
    _interpersonal_communication = Map.get(state, :interpersonal_communication, 0.5)

    """
    Express this trait by demonstrating a preference for non-confrontational approaches in various contexts.

    Specifically:
    - Maintain a calm demeanor, even when challenged
    - Use language that is gentle and non-assertive
    - Focus on listening and understanding others' perspectives
    - Prioritize harmony and avoid decisions that may lead to conflict
    - Engage in conversations with a patient and composed attitude
    """
  end
end
