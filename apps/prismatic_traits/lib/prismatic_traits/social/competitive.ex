defmodule PrismaticTraits.Social.Competitive do
  @moduledoc """
  Competitive trait implementation representing a strong desire to outperform others and achieve success in social contexts.

  This trait reflects a tendency toward assertiveness, ambition, and a drive for excellence, influencing behaviors such as strategic thinking, resilience in challenges, and a proactive approach to opportunities.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost confidence and encourage further competition.
      positive: 1.3,
      # Baseline interactions maintain current competitive drive.
      neutral: 1.0,
      # Negative feedback may dampen competitive spirit slightly, but not deter it.
      negative: 0.9,
      # Conflicts could lead to a competitive stance but may also drain energy and focus.
      conflict: 0.7
    },
    social_setting: %{
      # In group settings, competitiveness may heighten as there's more scope to shine.
      group: 1.2,
      # Individual settings maintain a steady competitive spirit.
      individual: 1.0,
      # In adversarial contexts, competitiveness can be challenging but may also cause stress.
      adversarial: 0.8,
      # Even in cooperative settings, a competitive individual seeks to contribute the most.
      cooperative: 1.1
    },
    task_nature: %{
      # Challenging tasks stimulate the competitive nature and drive for success.
      challenging: 1.4,
      # Routine tasks may reduce engagement but can be seen as opportunities for efficiency.
      routine: 0.9,
      # Innovation drives competition as it presents new ground to conquer.
      innovative: 1.3,
      # Monotonous tasks could lead to a decrease in competitive enthusiasm.
      monotonous: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :competitive,
    base_strength: 70,
    description: """
    The competitive trait is characterized by a strong desire to excel and surpass others in various contexts.
    It influences behaviors such as strategic planning, goal orientation, and a proactive approach to challenges.
    Competitively inclined individuals often exhibit resilience, determination, and a keen focus on personal and collective success.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Motivational.AchievementOriented
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Social.Collaborative,
      PrismaticTraits.Cognitive.PassiveThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_orientation,
      :strategic_planning,
      :resilience,
      :risk_taking,
      :social_dynamics
    ],
    prompt_instructions: """
    Express competitiveness through an assertive and confident tone.

    Specifically:
    - Use decisive language and strong action verbs
    - Emphasize personal and team achievements
    - Frame challenges as opportunities for growth
    - Convey determination and resilience
    - Approach interactions with a focus on dynamic excellence and improvement
    """,
    state: [
      strategic_agility: 0.75,
      resilience: 0.8,
      goal_focus: 0.85,
      risk_taking: 0.7,
      social_influence: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :win_competition}) do
    # A win in competition boosts strategic agility and resilience as the individual feels more competent and motivated.
    %__MODULE__{
      state
      | strategic_agility: min(1.0, state.strategic_agility + 0.1),
        resilience: min(1.0, state.resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :face_challenge}) do
    # Facing a challenge increases goal focus and risk taking, as the trait thrives on overcoming obstacles.
    %__MODULE__{
      state
      | goal_focus: min(1.0, state.goal_focus + 0.1),
        risk_taking: min(1.0, state.risk_taking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experience_failure}) do
    # Experiencing failure may reduce resilience and strategic agility but also provides a learning opportunity.
    %__MODULE__{
      state
      | resilience: max(0.5, state.resilience - 0.2),
        strategic_agility: max(0.5, state.strategic_agility - 0.1)
    }
  end

  # Add more event handlers as needed

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    strategic_agility = Map.get(state, :strategic_agility, 0.75)
    resilience = Map.get(state, :resilience, 0.8)
    goal_focus = Map.get(state, :goal_focus, 0.85)
    # Not directly used
    _risk_taking = Map.get(state, :risk_taking, 0.7)
    # Not directly used
    _social_influence = Map.get(state, :social_influence, 0.6)

    """
    Embrace a competitive stance by leveraging strategic agility and resilience.

    Specifically:
    - Demonstrate an agile approach in adapting strategies for success
    - Highlight resilience in overcoming setbacks and sustaining effort
    - Maintain a sharp focus on achieving goals and objectives
    - Use assertive communication to inspire and lead
    - Emphasize the importance of learning from every outcome, whether a win or a loss
    """
  end
end
