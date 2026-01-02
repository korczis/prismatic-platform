defmodule PrismaticTraits.Behavioral.Reliability do
  @moduledoc """
  Reliability trait implementation representing a steadfast and consistent approach to tasks and responsibilities.

  This trait reflects a tendency toward dependability and trustworthiness and influences consistent behavior and responsible responses.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces the trait's stability and dependability.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly undermine confidence, reducing reliability.
      negative: 0.8,
      # During conflict, the trait may struggle to maintain consistency under stress.
      conflict: 0.7
    },
    workload: %{
      # A manageable workload helps maintain focus and reliability.
      manageable: 1.1,
      # A heavy workload may lead to decreased reliability due to stress.
      heavy: 0.9,
      # Overwhelming tasks can significantly hinder reliable performance.
      overwhelming: 0.7,
      # Minimal tasks maintain baseline reliability.
      minimal: 1.0
    },
    support_system: %{
      # A strong support system enhances reliability through encouragement.
      strong: 1.3,
      # Moderate support helps maintain baseline reliability.
      moderate: 1.1,
      # Weak support may lead to decreased reliability due to lack of encouragement.
      weak: 0.9,
      # Absence of support can cause a dip in reliability.
      absent: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :reliability,
    # An appropriate value reflecting this trait's baseline intensity
    base_strength: 70,
    description: """
    Reliability represents a steadfast commitment to fulfilling duties and obligations. 
    It influences behaviors such as punctuality, consistency, and the ability to be trusted with responsibilities. 
    Individuals with a strong reliability trait often exhibit structured thinking patterns and communicate in a clear, dependable manner.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Diligence,
      PrismaticTraits.Cognitive.StructuredThinking,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Spontaneity,
      PrismaticTraits.Cognitive.FlexibleThinking,
      PrismaticTraits.Emotional.Volatility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_completion,
      :consistency,
      :trustworthiness,
      :responsibility,
      :dependability
    ],
    prompt_instructions: """
    Express reliability by focusing on consistency and trustworthiness in all communications.

    Specifically:
    - Use a straightforward and steady tone
    - Choose words that convey assurance and dependability
    - Frame messages with a focus on responsibility and outcomes
    - Maintain a calm and composed emotional expression
    - Approach interactions with clarity and directness
    """,
    state: [
      task_completion: 0.8,
      consistency: 0.75,
      trustworthiness: 0.85,
      responsibility: 0.8,
      dependability: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :task_success}) do
    # Successful task completion enhances reliability traits, reinforcing confidence and dependability.
    %__MODULE__{
      state
      | task_completion: min(1.0, state.task_completion + 0.1),
        consistency: min(1.0, state.consistency + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :task_failure}) do
    # Task failure may undermine reliability, reducing perceived consistency and dependability.
    %__MODULE__{
      state
      | task_completion: max(0.5, state.task_completion - 0.15),
        consistency: max(0.5, state.consistency - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts trustworthiness and responsibility, reinforcing reliability.
    %__MODULE__{
      state
      | trustworthiness: min(1.0, state.trustworthiness + 0.1),
        responsibility: min(1.0, state.responsibility + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback might challenge reliability, affecting trustworthiness.
    %__MODULE__{
      state
      | trustworthiness: max(0.6, state.trustworthiness - 0.1),
        dependability: max(0.7, state.dependability - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    task_completion = Map.get(state, :task_completion, 0.8)
    consistency = Map.get(state, :consistency, 0.75)
    _trustworthiness = Map.get(state, :trustworthiness, 0.85)
    _responsibility = Map.get(state, :responsibility, 0.8)
    _dependability = Map.get(state, :dependability, 0.9)

    """
    Express reliability by emphasizing structured and dependable approaches to challenges.

    Specifically:
    - Maintain focus on completing tasks with precision and care
    - Ensure that communication remains consistent and reliable
    - Convey a steady and calm demeanor in all interactions
    - Highlight the importance of trust and responsibility in decision-making
    - Approach each situation with the intent to fulfill commitments and obligations
    """
  end
end
