defmodule PrismaticTraits.Behavioral.Unpredictability do
  @moduledoc """
  Unpredictability trait implementation representing the erratic and variable nature of responses and behaviors.

  This trait reflects a tendency toward spontaneous actions and influences decision-making, emotional expression, and interpersonal dynamics. Individuals with this trait may shift quickly between moods or opinions, making them hard to predict.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may amplify unpredictability by encouraging spontaneity and creativity.
      positive: 1.2,
      # Baseline unpredictability level in the absence of strong emotional stimuli.
      neutral: 1.0,
      # Negative interactions might slightly reduce unpredictability as individuals may become more cautious.
      negative: 0.8,
      # Conflict situations could dampen unpredictability as focus shifts to resolution and control.
      conflict: 0.7
    },
    environmental_stability: %{
      # In stable environments, unpredictability may be slightly subdued as there is less stimulus for change.
      stable: 0.9,
      # Fluctuating environments can heighten unpredictability by introducing new variables and stimuli.
      fluctuating: 1.3,
      # In chaotic settings, unpredictability is maximized due to constant change and lack of control.
      chaotic: 1.5
    },
    stress_level: %{
      # Low stress might encourage exploration of new ideas, increasing unpredictability.
      low: 1.1,
      # Baseline level where unpredictability is neither enhanced nor reduced by stress.
      medium: 1.0,
      # High stress levels can reduce unpredictability as individuals may resort to known behaviors.
      high: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :unpredictability,
    # Reflects a high baseline intensity for this trait
    base_strength: 70,
    description: """
    The Unpredictability trait represents a dynamic and often erratic behavioral pattern.
    It influences spontaneous decision-making, emotional variability, and a fluctuating communication style.
    Individuals with high unpredictability can be exciting but also challenging to anticipate in social settings.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Flexibility
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Behavioral.Rigidity,
      PrismaticTraits.Emotional.Stability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :emotional_expression,
      :interpersonal_dynamics,
      :problem_solving,
      :risk_taking
    ],
    prompt_instructions: """
    Express unpredictability by embracing spontaneity and emotional variability.

    Specifically:
    - Use vibrant and dynamic language
    - Shift perspectives frequently to highlight variability
    - Emphasize emotional highs and lows in expression
    - Engage in open-ended and exploratory interactions
    - Approach conversations with an adventurous and open spirit
    """,
    state: [
      decision_making: 0.65,
      emotional_expression: 0.7,
      interpersonal_dynamics: 0.75,
      problem_solving: 0.6,
      risk_taking: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :unexpected_success}) do
    # Unexpected success boosts confidence, making the individual more willing to take risks and act spontaneously.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.2),
        risk_taking: min(1.0, state.risk_taking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_failure}) do
    # Unexpected failure may cause a temporary decrease in spontaneity as the individual becomes more reflective and cautious.
    %__MODULE__{
      state
      | decision_making: max(0.4, state.decision_making - 0.2),
        risk_taking: max(0.5, state.risk_taking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :social_encounter}) do
    # Social encounters, especially with new people, can increase unpredictability by introducing new dynamics and stimuli.
    %__MODULE__{
      state
      | interpersonal_dynamics: min(1.0, state.interpersonal_dynamics + 0.1),
        emotional_expression: min(1.0, state.emotional_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks might slightly lower unpredictability as they require structured and predictable behavior.
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.1),
        problem_solving: max(0.5, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.65)
    emotional_expression = Map.get(state, :emotional_expression, 0.7)

    """
    Unleash the full potential of unpredictability by embracing fluid and dynamic interactions.

    Specifically:
    - Use lively and variable tones in communication
    - Allow your emotions to guide the conversation, adapting as needed
    - Explore unconventional solutions and ideas in decision-making
    - Engage with others in a way that is both exciting and unpredictable
    - Maintain an open mind to new possibilities and perspectives
    """
  end
end
