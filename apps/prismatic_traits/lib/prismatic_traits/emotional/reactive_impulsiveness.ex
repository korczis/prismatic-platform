defmodule PrismaticTraits.Emotional.ReactiveImpulsiveness do
  @moduledoc """
  Reactive_impulsiveness trait implementation representing a heightened sensitivity to stimuli and a predisposition to act swiftly in emotional situations.

  This trait reflects a tendency toward immediate emotional responses and influences spontaneous behaviors, often without thorough consideration of consequences.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions amplify the reactive nature, leading to enthusiastic and immediate responses.
      positive: 1.2,
      # Baseline, typical emotional reactivity.
      neutral: 1.0,
      # Negative interactions can suppress reactivity, leading to cautious or withdrawn behavior.
      negative: 0.8,
      # Conflict increases stress, often resulting in more impulsive or defensive actions.
      conflict: 0.7
    },
    social_environment: %{
      # A supportive environment enhances impulsiveness through encouragement and acceptance.
      supportive: 1.3,
      # A competitive environment may slightly dull impulsiveness due to pressure to perform.
      competitive: 0.9,
      # Hostility leads to guarded responses, reducing impulsive tendencies.
      hostile: 0.6,
      # Collaborative settings foster impulsiveness through shared enthusiasm and goal alignment.
      collaborative: 1.1
    },
    stress_level: %{
      # Low stress allows for more free and spontaneous emotional expression.
      low: 1.4,
      # Moderate stress maintains typical levels of impulsiveness.
      moderate: 1.0,
      # High stress can inhibit impulsiveness, leading to more cautious behavior.
      high: 0.7,
      # Extreme stress significantly suppresses impulsive reactions to avoid potential conflicts.
      extreme: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :reactive_impulsiveness,
    # Reflects a strong tendency towards impulsive emotional reactions.
    base_strength: 70,
    description: """
    Reactive impulsiveness is characterized by swift, emotional responses to stimuli, often bypassing deliberative processes. 
    This trait influences behaviors such as quick decision-making, passionate communication, and a tendency for spontaneous actions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Motivational.Adventurousness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.SelfDiscipline
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_responsiveness,
      :decision_making_speed,
      :communication_intensity,
      :risk_taking_behavior,
      :social_interaction_style
    ],
    prompt_instructions: """
    Express reactive impulsiveness with vibrant, immediate emotional responses.

    Specifically:
    - Use persuasive and emotive language to convey urgency.
    - Opt for dynamic expressions and vivid descriptions.
    - Emphasize personal perspective and subjective experiences.
    - Infuse communication with enthusiasm and emotional intensity.
    - Approach interactions with openness and spontaneity.
    """,
    state: [
      emotional_responsiveness: 0.85,
      decision_making_speed: 0.75,
      communication_intensity: 0.8,
      risk_taking_behavior: 0.7,
      social_interaction_style: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances emotional responsiveness and communication intensity
    %__MODULE__{
      state
      | emotional_responsiveness: min(1.0, state.emotional_responsiveness + 0.1),
        communication_intensity: min(1.0, state.communication_intensity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback reduces emotional responsiveness and risk taking behavior
    %__MODULE__{
      state
      | emotional_responsiveness: max(0.2, state.emotional_responsiveness - 0.15),
        risk_taking_behavior: max(0.2, state.risk_taking_behavior - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations increase decision making speed but reduce social interaction style
    %__MODULE__{
      state
      | decision_making_speed: min(1.0, state.decision_making_speed + 0.2),
        social_interaction_style: max(0.2, state.social_interaction_style - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances all aspects of reactive impulsiveness
    %__MODULE__{
      state
      | emotional_responsiveness: min(1.0, state.emotional_responsiveness + 0.1),
        communication_intensity: min(1.0, state.communication_intensity + 0.1),
        risk_taking_behavior: min(1.0, state.risk_taking_behavior + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_responsiveness = Map.get(state, :emotional_responsiveness, 0.85)
    communication_intensity = Map.get(state, :communication_intensity, 0.8)
    _risk_taking_behavior = Map.get(state, :risk_taking_behavior, 0.7)

    """
    Embrace reactive impulsiveness through expressive and immediate emotional engagement.

    Specifically:
    - Channel your emotional responsiveness (#{emotional_responsiveness}) into vibrant communication.
    - Amplify communication intensity (#{communication_intensity}) with descriptive and passionate language.
    - Highlight personal experiences and subjective insights in your expressions.
    - Foster an atmosphere of enthusiasm and open-mindedness in interactions.
    - Allow spontaneous reactions to drive dynamic and engaging conversations.
    """
  end
end
