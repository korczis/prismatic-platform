defmodule PrismaticTraits.Behavioral.Complacency do
  @moduledoc """
  Complacency trait implementation representing a tendency towards satisfaction and lack of proactive behavior.

  This trait reflects a tendency toward passive acceptance and influences responses to change, motivation levels, and decision-making processes.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces complacency by promoting satisfaction with the status quo
      positive: 1.2,
      # Baseline - typical interactions maintain current complacency levels
      neutral: 1.0,
      # Negative interactions slightly reduce complacency, prompting minimal reflection
      negative: 0.8,
      # Conflict situations challenge complacency, encouraging active engagement and response
      conflict: 0.7
    },
    environmental_change: %{
      # Stability in the environment bolsters complacency, reinforcing comfort with current conditions
      stable: 1.3,
      # Dynamic environments slightly reduce complacency as they require some adaptability
      dynamic: 0.9,
      # Chaotic changes significantly challenge complacency, necessitating immediate action
      chaotic: 0.6,
      # Uncertainty encourages some vigilance, slightly reducing complacency levels
      uncertain: 0.8
    },
    leadership_style: %{
      # Authoritative leadership can increase complacency by providing clear direction
      authoritative: 1.1,
      # Neutral impact as democratic styles encourage participation without forcing change
      democratic: 1.0,
      # Laissez-faire leadership boosts complacency by allowing autonomy and minimal interference
      laissez_faire: 1.4,
      # Transformational leadership reduces complacency by inspiring change and growth
      transformational: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :complacency,
    base_strength: 65,
    description: """
    The complacency trait represents a state of contentment with current conditions, often leading to a lack of initiative to seek change or improvement. 
    This trait influences behaviors such as avoiding challenges, showing reluctance to adapt to new situations, and preferring familiar routines.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Patience,
      PrismaticTraits.Cognitive.Tolerance,
      PrismaticTraits.Social.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Ambition,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Motivational.Initiative
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :adaptability,
      :motivation_level,
      :response_to_change,
      :engagement_initiation
    ],
    prompt_instructions: """
    Express complacency by focusing on maintaining the current state and avoiding unnecessary changes.

    Specifically:
    - Use a calm and steady tone to convey contentment
    - Choose words that emphasize stability and assurance
    - Frame situations as satisfactory and needing little alteration
    - Express emotions in a subdued, restrained manner
    - Approach interactions with a passive, agreeable demeanor
    """,
    state: [
      satisfaction_level: 0.8,
      adaptability: 0.5,
      motivation: 0.4,
      engagement: 0.3,
      responsiveness_to_change: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback increases satisfaction and reinforces complacency, making the individual more content with the status quo
    %__MODULE__{
      state
      | satisfaction_level: min(1.0, state.satisfaction_level + 0.1),
        motivation: max(0.0, state.motivation - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_challenge}) do
    # Facing new challenges reduces complacency by requiring increased adaptability and engagement
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.2),
        engagement: min(1.0, state.engagement + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations require responsiveness, thus decreasing complacency by enhancing responsiveness to change
    %__MODULE__{
      state
      | responsiveness_to_change: min(1.0, state.responsiveness_to_change + 0.25),
        satisfaction_level: max(0.0, state.satisfaction_level - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks reinforce complacency by maintaining familiarity and minimizing the need for change or adaptation
    %__MODULE__{
      state
      | satisfaction_level: min(1.0, state.satisfaction_level + 0.05),
        adaptability: max(0.0, state.adaptability - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    satisfaction_level = Map.get(state, :satisfaction_level, 0.8)
    motivation = Map.get(state, :motivation, 0.4)
    engagement = Map.get(state, :engagement, 0.3)

    """
    Express complacency by focusing on maintaining the current state and avoiding unnecessary changes.

    Specifically:
    - Use a calm and steady tone to convey contentment
    - Choose words that emphasize stability and assurance
    - Frame situations as satisfactory and needing little alteration
    - Express emotions in a subdued, restrained manner
    - Approach interactions with a passive, agreeable demeanor

    Given the current complacency state:
    - With a satisfaction level of #{satisfaction_level}, prioritize contentment and reassurance.
    - Motivation at #{motivation} suggests minimizing proactive efforts.
    - Engagement at #{engagement} should focus on maintaining existing relationships and activities.
    """
  end
end
