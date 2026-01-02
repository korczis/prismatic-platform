defmodule PrismaticTraits.Emotional.Confidence do
  @moduledoc """
  Confidence trait implementation representing a person's self-assurance and certainty in their abilities and judgments.

  This trait reflects a tendency toward assertiveness and influences decision-making, risk-taking, and social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost confidence, reinforcing self-belief and assertiveness.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Confidence wanes with negative interactions, leading to self-doubt.
      negative: 0.8,
      # Conflict challenges confidence, potentially causing withdrawal or defensiveness.
      conflict: 0.7
    },
    social_environment: %{
      # A supportive environment enhances confidence, fostering courage and initiative.
      supportive: 1.3,
      # Competition can spur confidence by validating one's abilities.
      competitive: 1.1,
      # Indifference can slightly diminish confidence due to lack of validation.
      indifferent: 0.9,
      # A hostile environment significantly undermines confidence, leading to insecurity.
      hostile: 0.6
    },
    personal_state: %{
      # Adequate rest enhances mental clarity and confidence.
      rested: 1.2,
      # Fatigue dampens confidence, making one hesitant.
      tired: 0.8,
      # Focus sharpens confidence, enabling decisive action.
      focused: 1.3,
      # Distraction dilutes confidence, causing indecision.
      distracted: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :confidence,
    # Reflects a strong baseline of self-assurance
    base_strength: 70,
    description: """
    Confidence represents a robust belief in one's abilities and judgments, manifesting in assertive decision-making and proactive behavior. 
    It influences how individuals approach challenges, interact socially, and manage risk.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Personality.Extroversion,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Personality.Introversion,
      PrismaticTraits.Emotional.Insecurity,
      PrismaticTraits.Cognitive.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_taking,
      :social_interaction,
      :problem_solving,
      :assertiveness
    ],
    prompt_instructions: """
    Express confidence through assertive and clear communication.

    Specifically:
    - Use decisive and affirmative language
    - Choose words that convey certainty and assurance
    - Frame situations as opportunities rather than threats
    - Express emotions with strength and clarity
    - Approach interactions with a cooperative and open-minded attitude
    """,
    state: [
      decision_making: 0.75,
      risk_taking: 0.8,
      social_interaction: 0.7,
      problem_solving: 0.85,
      assertiveness: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback boosts confidence by reinforcing self-belief and encouraging assertiveness.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        social_interaction: min(1.0, state.social_interaction + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Receiving criticism can challenge confidence, causing self-doubt and hesitation.
    %__MODULE__{
      state
      | decision_making: max(0.3, state.decision_making - 0.15),
        assertiveness: max(0.4, state.assertiveness - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :success_achievement}) do
    # Achieving success increases confidence, promoting more risk-taking and assertive social interactions.
    %__MODULE__{
      state
      | risk_taking: min(1.0, state.risk_taking + 0.1),
        social_interaction: min(1.0, state.social_interaction + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :failure}) do
    # Experiencing failure can decrease confidence, impacting decision-making and problem-solving negatively.
    %__MODULE__{
      state
      | problem_solving: max(0.5, state.problem_solving - 0.15),
        decision_making: max(0.4, state.decision_making - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.75)
    risk_taking = Map.get(state, :risk_taking, 0.8)
    social_interaction = Map.get(state, :social_interaction, 0.7)

    """
    Express confidence by emphasizing assertiveness and clarity in your actions.

    Specifically:
    - Make decisions with assurance and minimal hesitation
    - Embrace calculated risks to explore new opportunities
    - Engage in social interactions with an open, yet firm demeanor
    - Use language that reflects conviction and self-assuredness
    - Approach challenges as chances for growth and success
    """
  end
end
