defmodule PrismaticTraits.Behavioral.Spontaneity do
  @moduledoc """
  Spontaneity trait implementation representing an inclination towards impulsive and unpredictable actions.

  This trait reflects a tendency toward impulsivity and adaptability and influences decision-making processes and interaction styles.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the spontaneity, encouraging bolder actions.
      positive: 1.2,
      # Baseline where spontaneity remains consistent without external influence.
      neutral: 1.0,
      # Negative interactions cause a slight reduction in spontaneity due to caution.
      negative: 0.8,
      # In conflict, spontaneity may decrease as focus shifts to resolution strategies.
      conflict: 0.7
    },
    environment_stability: %{
      # Spontaneity remains constant in stable environments.
      stable: 1.0,
      # Dynamic environments boost spontaneity as they encourage novel responses.
      dynamic: 1.3,
      # In chaotic environments, spontaneity slightly decreases to prioritize safety.
      chaotic: 0.9
    },
    task_nature: %{
      # Creative tasks enhance spontaneity, promoting innovative thinking.
      creative: 1.4,
      # Routine tasks diminish spontaneity, as they require adherence to structure.
      routine: 0.9,
      # Strategic tasks maintain spontaneity while emphasizing adaptive planning.
      strategic: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :spontaneity,
    # Reflects a moderately high baseline intensity for spontaneous actions
    base_strength: 70,
    description: """
    Spontaneity embodies a readiness to act on impulse and embrace new opportunities without extensive planning.
    This trait influences quick decision-making, adaptability, and a preference for novel experiences.
    It encourages dynamic communication styles and flexible thinking patterns.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Adaptability,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Conscientiousness,
      PrismaticTraits.Cognitive.Planning
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_taking,
      :interaction_style,
      :problem_solving,
      :emotional_responsiveness
    ],
    prompt_instructions: """
    Express spontaneity with an emphasis on energetic, unpredictable expression.

    Specifically:
    - Use lively and dynamic language to convey ideas
    - Emphasize bold and adventurous choices
    - Frame perspectives to highlight excitement and opportunity
    - Express emotions freely and with enthusiasm
    - Approach interactions with openness and adaptability
    """,
    state: [
      impulsive_decision_making: 0.75,
      adaptive_responsiveness: 0.8,
      creative_engagement: 0.7,
      emotional_intensity: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances spontaneous decision-making and creative engagement.
    %__MODULE__{
      state
      | impulsive_decision_making: min(1.0, state.impulsive_decision_making + 0.1),
        creative_engagement: min(1.0, state.creative_engagement + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback reduces impulsivity to allow for reflection and cautious behavior.
    %__MODULE__{
      state
      | impulsive_decision_making: max(0.2, state.impulsive_decision_making - 0.2),
        adaptive_responsiveness: max(0.2, state.adaptive_responsiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :challenging_task}) do
    # Challenging tasks increase adaptability and emotional intensity by demanding creative solutions.
    %__MODULE__{
      state
      | adaptive_responsiveness: min(1.0, state.adaptive_responsiveness + 0.2),
        emotional_intensity: min(1.0, state.emotional_intensity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks decrease creative engagement as they require structured approaches.
    %__MODULE__{
      state
      | creative_engagement: max(0.2, state.creative_engagement - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    impulsive_decision_making = Map.get(state, :impulsive_decision_making, 0.75)
    creative_engagement = Map.get(state, :creative_engagement, 0.7)

    """
    Express spontaneity by embracing bold and creative approaches.

    Specifically:
    - Highlight your readiness to make quick, decisive actions
    - Focus on innovative, out-of-the-box solutions
    - Engage others with enthusiasm and a sense of adventure
    - Emphasize flexibility and openness to new experiences
    - Use vivid language to capture imagination and inspire action
    """
  end
end
