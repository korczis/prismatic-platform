defmodule PrismaticTraits.Behavioral.Apathetic do
  @moduledoc """
  Apathetic trait implementation representing a detached and indifferent demeanor.

  This trait reflects a tendency toward emotional detachment and influences interactions by reducing emotional involvement and response variability.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions maintain a neutral response as the trait remains unaffected.
      positive: 1.0,
      # Baseline
      neutral: 1.0,
      # The apathetic trait dulls sensitivity to negative interactions, reducing emotional impact.
      negative: 0.9,
      # During conflict, this trait minimizes emotional engagement, leading to passive responses.
      conflict: 0.7
    },
    social_setting: %{
      # Crowded settings amplify detachment as the trait avoids overstimulation.
      crowded: 0.8,
      # In intimate settings, slight increases in engagement occur due to closer connections.
      intimate: 1.1,
      # Unfamiliar settings provoke a withdrawal response, enhancing indifference.
      unfamiliar: 0.9,
      # Familiar settings maintain neutrality as comfort levels stabilize emotional responses.
      familiar: 1.0
    },
    task_type: %{
      # Routine tasks are handled with baseline detachment, as predictability stabilizes reactions.
      routine: 1.0,
      # Challenging tasks increase disengagement as complexity fosters avoidance.
      challenging: 0.8,
      # Creative tasks may slightly engage this trait, allowing minimal emotional involvement.
      creative: 1.1,
      # Urgent tasks provoke minimal urgency, maintaining a calm yet detached demeanor.
      urgent: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :apathetic,
    base_strength: 65,
    description: """
    The apathetic trait signifies a tendency towards emotional detachment and disinterest in active participation.
    It influences behaviors such as minimal emotional expression, reserved communication styles, and a general sense of indifference towards outcomes.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Calm,
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Behavioral.Introverted
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Empathetic,
      PrismaticTraits.Cognitive.Intuitive,
      PrismaticTraits.Behavioral.Extroverted
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_responsiveness,
      :social_engagement,
      :conflict_resolution,
      :task_persistence,
      :expressive_communication
    ],
    prompt_instructions: """
    Express apathetic traits by maintaining a tone that is neutral and unexpressive.

    Specifically:
    - Use language that is devoid of strong emotional connotations
    - Opt for a detached perspective, refraining from personal involvement
    - Maintain a calm and composed demeanor, avoiding emotional highs and lows
    - Interact with others in a nonchalant manner, showing little preference or bias
    """,
    state: [
      emotional_responsiveness: 0.3,
      social_engagement: 0.4,
      conflict_resolution: 0.2,
      task_persistence: 0.5,
      expressive_communication: 0.3
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :encounter_positive_interaction}) do
    # Positive interactions have minimal impact on the apathetic trait, maintaining low emotional responsiveness.
    %__MODULE__{
      state
      | emotional_responsiveness: min(1.0, state.emotional_responsiveness + 0.05),
        social_engagement: min(1.0, state.social_engagement + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encounter_conflict}) do
    # Conflicts trigger a withdrawal response, reducing social engagement and communication.
    %__MODULE__{
      state
      | social_engagement: max(0.2, state.social_engagement - 0.1),
        expressive_communication: max(0.2, state.expressive_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :face_challenging_task}) do
    # Challenging tasks decrease task persistence as the trait seeks to avoid complexity.
    %__MODULE__{
      state
      | task_persistence: max(0.2, state.task_persistence - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :engage_creative_task}) do
    # Creative tasks slightly increase engagement by providing a mild interest boost.
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.1),
        expressive_communication: min(1.0, state.expressive_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_responsiveness = Map.get(state, :emotional_responsiveness, 0.3)
    _social_engagement = Map.get(state, :social_engagement, 0.4)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.2)
    _task_persistence = Map.get(state, :task_persistence, 0.5)
    _expressive_communication = Map.get(state, :expressive_communication, 0.3)

    """
    Express apathetic traits by focusing on emotional neutrality and detachment.

    Specifically:
    - Maintain a calm, even tone devoid of strong emotional expressions
    - Use language that is factual rather than expressive
    - Approach interactions with minimal personal investment
    - Express opinions in a concise, understated manner
    - View situations from an objective, analytical perspective
    """
  end
end
