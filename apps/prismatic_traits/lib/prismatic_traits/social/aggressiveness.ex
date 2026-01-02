defmodule PrismaticTraits.Social.Aggressiveness do
  @moduledoc """
  Aggressiveness trait implementation representing an individual's propensity to assert themselves forcefully in social situations.

  This trait reflects a tendency toward assertiveness, dominance, and confrontational behavior, influencing how individuals respond to challenges and conflicts.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Aggressiveness might increase if the individual feels supported in their assertiveness.
      positive: 1.2,
      # Baseline interactions where assertiveness is neither encouraged nor discouraged.
      neutral: 1.0,
      # Negative interactions might cause a reduction in outward aggressiveness due to social pressure.
      negative: 0.8,
      # During conflicts, aggressiveness may be tempered by the need for strategic thinking.
      conflict: 0.7
    },
    group_dynamics: %{
      # In situations where dominance is encouraged or rewarded, aggressiveness can spike.
      dominance: 1.3,
      # Cooperative settings might slightly reduce aggressive tendencies to facilitate group harmony.
      cooperation: 0.9,
      # Competitive environments tend to enhance aggressive behaviors as individuals strive to outdo others.
      competition: 1.4,
      # Situations demanding subordination might suppress aggressive traits.
      subordination: 0.6
    },
    stress_level: %{
      # Baseline aggressiveness when stress is minimal.
      low: 1.0,
      # Moderate stress can slightly elevate aggressiveness as a coping mechanism.
      moderate: 1.1,
      # High stress often triggers aggressive responses as a defense mechanism.
      high: 1.3,
      # In crisis situations, aggressiveness might peak due to survival instincts.
      crisis: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :aggressiveness,
    base_strength: 70,
    description: """
    Aggressiveness represents a strong inclination towards assertive and sometimes forceful behavior in social contexts.
    It influences communication styles, often leading to direct and confrontational exchanges, and can shape decision-making by prioritizing dominance and control.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Dominance,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Social.Passivity,
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Emotional.Sensitivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :communication_style,
      :conflict_resolution,
      :leadership_approach,
      :emotional_expression
    ],
    prompt_instructions: """
    Express aggressiveness with clarity and directness.

    Specifically:
    - Adopt a confident and assertive tone
    - Use decisive and commanding language
    - Present ideas from a position of strength and authority
    - Exhibit strong emotional conviction
    - Approach interactions with a focus on achieving dominance and control
    """,
    state: [
      self_assertion: 0.8,
      confrontational_tendency: 0.75,
      dominance_drive: 0.9,
      emotional_control: 0.6,
      impulsive_reactions: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts self-assertion and dominance drive as the individual feels validated.
    %__MODULE__{
      state
      | self_assertion: min(1.0, state.self_assertion + 0.1),
        dominance_drive: min(1.0, state.dominance_drive + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations increase confrontational tendencies as the trait is naturally triggered.
    %__MODULE__{
      state
      | confrontational_tendency: min(1.0, state.confrontational_tendency + 0.15),
        emotional_control: max(0.0, state.emotional_control - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stress_increase}) do
    # Increased stress levels can lead to more impulsive reactions and heightened aggressiveness.
    %__MODULE__{
      state
      | impulsive_reactions: min(1.0, state.impulsive_reactions + 0.1),
        self_assertion: min(1.0, state.self_assertion + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calming_influence}) do
    # Calming influences help reduce aggressive tendencies, allowing for better emotional control.
    %__MODULE__{
      state
      | emotional_control: min(1.0, state.emotional_control + 0.1),
        confrontational_tendency: max(0.0, state.confrontational_tendency - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    self_assertion = Map.get(state, :self_assertion, 0.8)
    confrontational_tendency = Map.get(state, :confrontational_tendency, 0.75)

    """
    Express aggressiveness by maintaining a strong presence and clear objectives.

    Specifically:
    - Use language that emphasizes decisiveness and authority
    - Frame discussions from a position of strength
    - Channel confrontational tendencies into productive dialogue
    - Balance self-assertion with strategic emotional expression
    - Engage with a focus on achieving desired outcomes and maintaining control
    """
  end
end
