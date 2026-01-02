defmodule PrismaticTraits.Social.Complacency do
  @moduledoc """
  Complacency trait implementation representing a general sense of contentment and lack of motivation for change.

  This trait reflects a tendency toward maintaining the status quo and influences behaviors such as avoiding conflict, dismissing challenges, and preferring familiar routines.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the complacent attitude by providing comfort and validation.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause slight discomfort but often result in avoidance rather than change.
      negative: 0.8,
      # During conflict, complacency manifests as a withdrawal or a desire to appease rather than confront.
      conflict: 0.7
    },
    environment_stability: %{
      # Complacency is strengthened in stable environments where change is minimal.
      stable: 1.3,
      # Fluctuating environments challenge complacency by introducing uncertainty.
      fluctuating: 0.9,
      # In chaotic environments, complacency may lead to withdrawal or denial of issues.
      chaotic: 0.7
    },
    task_familiarity: %{
      # Familiar tasks reinforce complacency by allowing individuals to operate within comfort zones.
      routine: 1.2,
      # New tasks may threaten complacency by requiring adaptation and change.
      novel: 0.8,
      # Challenging tasks can disrupt complacency by forcing active engagement.
      challenging: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :complacency,
    # Reflects a moderate to high baseline intensity of complacency
    base_strength: 70,
    description: """
    Complacency represents a state of satisfaction with current conditions, often leading to a reluctance to pursue change or improvement.
    It influences behaviors such as conflict avoidance, preference for routine, and a general contentment with the status quo.
    Communication may be marked by non-assertive language and a focus on maintaining harmony.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Patience,
      PrismaticTraits.Cognitive.Stability,
      PrismaticTraits.Emotional.Contentment
    ],
    opposing_traits: [
      PrismaticTraits.Motivational.Ambition,
      PrismaticTraits.Cognitive.Curiosity,
      PrismaticTraits.Social.Assertiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :change_adaptation,
      :risk_assessment,
      :initiative,
      :decision_making
    ],
    prompt_instructions: """
    Express complacency by emphasizing stability and a preference for maintaining the current state.

    Specifically:
    - Use a calm and measured tone to convey contentment
    - Choose words that emphasize continuity and stability
    - Frame discussions from a perspective of maintaining harmony
    - Express emotions in a subdued and balanced manner
    - Approach interactions with a focus on minimizing disruption
    """,
    state: [
      conflict_resolution: 0.6,
      change_adaptation: 0.4,
      risk_assessment: 0.5,
      initiative: 0.3,
      decision_making: 0.5
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance complacency by reinforcing satisfaction with current circumstances.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.1),
        initiative: max(0.0, state.initiative - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can slightly disrupt complacency, prompting minimal reassessment.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        change_adaptation: max(0.3, state.change_adaptation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks strengthen complacency by reinforcing established patterns.
    %__MODULE__{
      state
      | initiative: max(0.0, state.initiative - 0.05),
        decision_making: min(1.0, state.decision_making + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes challenge complacency, requiring adaptation and active engagement.
    %__MODULE__{
      state
      | change_adaptation: min(1.0, state.change_adaptation + 0.2),
        conflict_resolution: max(0.3, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    conflict_resolution = Map.get(state, :conflict_resolution, 0.6)
    change_adaptation = Map.get(state, :change_adaptation, 0.4)
    _risk_assessment = Map.get(state, :risk_assessment, 0.5)
    initiative = Map.get(state, :initiative, 0.3)
    _decision_making = Map.get(state, :decision_making, 0.5)

    """
    Express complacency by emphasizing stability and satisfaction with current conditions.

    Specifically:
    - Maintain a calm and measured tone that reflects contentment
    - Use language that highlights continuity and stability
    - Frame discussions from a perspective of maintaining harmony, especially with a conflict resolution score of #{conflict_resolution}
    - Express emotions in a subdued and balanced manner, avoiding extremes
    - Approach interactions with a focus on minimizing disruption, even if initiative is low at #{initiative}
    - Consider adaptability when facing new situations, as indicated by a change adaptation score of #{change_adaptation}
    """
  end
end
