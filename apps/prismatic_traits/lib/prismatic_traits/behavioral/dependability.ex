defmodule PrismaticTraits.Behavioral.Dependability do
  @moduledoc """
  Dependability trait implementation representing a consistent and reliable behavioral pattern.

  This trait reflects a tendency toward reliability, trustworthiness, and conscientiousness, and influences how individuals respond to responsibilities and commitments.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the sense of reliability and trust.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause hesitation in trust-building.
      negative: 0.7,
      # During conflict, dependability may waver as trust is challenged.
      conflict: 0.6
    },
    task_complexity: %{
      # Simple tasks are handled with ease and efficiency.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks may slightly challenge dependability.
      complex: 0.9,
      # Overwhelming tasks may significantly strain dependability.
      overwhelming: 0.6
    },
    stress_level: %{
      # Low stress enhances the ability to remain dependable.
      low: 1.2,
      # Baseline
      moderate: 1.0,
      # High stress can decrease dependability due to increased pressure.
      high: 0.8,
      # Extreme stress drastically reduces dependability as focus shifts.
      extreme: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :dependability,
    # Reflects a strong baseline intensity for dependability
    base_strength: 70,
    description: """
    Dependability represents a core commitment to reliability and accountability. 
    It influences behaviors such as timeliness, consistency in performance, and trust in personal and professional relationships.
    Dependable individuals often exhibit a structured thinking approach and clear communication styles.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Planning,
      PrismaticTraits.Behavioral.Diligence,
      PrismaticTraits.Social.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Spontaneity,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Reactivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_completion,
      :reliability_in_relationships,
      :time_management,
      :commitment_to_goals,
      :consistency_in_behavior
    ],
    prompt_instructions: """
    Express dependability by focusing on consistency and reliability in all actions.

    Specifically:
    - Maintain a steady and calm tone/style.
    - Use clear and precise language to convey trustworthiness.
    - Frame perspectives with a focus on responsibility and accountability.
    - Express emotions subtly, focusing on reassurance.
    - Approach interactions with a methodical and considerate manner.
    """,
    state: [
      task_completion: 0.8,
      reliability_in_relationships: 0.85,
      time_management: 0.75,
      commitment_to_goals: 0.9,
      consistency_in_behavior: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces dependability by boosting confidence in reliability.
    %__MODULE__{
      state
      | task_completion: min(1.0, state.task_completion + 0.1),
        reliability_in_relationships: min(1.0, state.reliability_in_relationships + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :missed_deadline}) do
    # Missing a deadline challenges dependability, highlighting areas for improvement.
    %__MODULE__{
      state
      | task_completion: max(0.2, state.task_completion - 0.15),
        time_management: max(0.2, state.time_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations can reduce dependability by diverting focus.
    %__MODULE__{
      state
      | commitment_to_goals: max(0.2, state.commitment_to_goals - 0.2),
        consistency_in_behavior: max(0.2, state.consistency_in_behavior - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Successfully resolving a conflict can reinforce trust and dependability.
    %__MODULE__{
      state
      | reliability_in_relationships: min(1.0, state.reliability_in_relationships + 0.2),
        consistency_in_behavior: min(1.0, state.consistency_in_behavior + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    task_completion = Map.get(state, :task_completion, 0.7)
    reliability_in_relationships = Map.get(state, :reliability_in_relationships, 0.75)
    # Not directly used in instructions
    _time_management = Map.get(state, :time_management, 0.7)

    """
    Express dependability by emphasizing reliability and trust in every interaction.

    Specifically:
    - Highlight your ability to complete tasks efficiently, with a current task completion rate of #{task_completion}.
    - Build and maintain trust in relationships, focusing on reliability which currently stands at #{reliability_in_relationships}.
    - Use clear and structured communication to reassure others of your dependability.
    - Adopt a calm and composed demeanor, especially in challenging situations.
    """
  end
end
