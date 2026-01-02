defmodule PrismaticTraits.Behavioral.Decisiveness do
  @moduledoc """
  Decisiveness trait implementation representing a strong inclination towards making firm and effective decisions swiftly.

  This trait reflects a tendency toward clear and resolute decision-making and influences behaviors such as leadership, problem-solving, and direct communication.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts confidence in decision-making, reinforcing decisiveness.
      positive: 1.3,
      # Baseline - maintains current decisiveness without any external influence.
      neutral: 1.0,
      # Negative interactions may introduce doubt, slightly dampening decisiveness.
      negative: 0.7,
      # In conflict, decisiveness might be challenged, leading to potential second-guessing.
      conflict: 0.6
    },
    stress_level: %{
      # Low stress enhances clarity and decisiveness.
      low: 1.1,
      # Moderate stress keeps decisiveness at a normal level.
      moderate: 1.0,
      # High stress can cloud judgment, reducing decisiveness.
      high: 0.8,
      # Extreme stress severely hinders decision-making capabilities.
      extreme: 0.6
    },
    time_pressure: %{
      # Ample time allows for thoughtful decision-making, enhancing decisiveness.
      ample: 1.2,
      # Limited time requires maintaining decisiveness without overthinking.
      limited: 1.0,
      # Scarce time may lead to rushed decisions, reducing effectiveness.
      scarce: 0.8,
      # No time pressure can lead to analysis paralysis, greatly reducing decisiveness.
      none: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :decisiveness,
    base_strength: 70,
    description: """
    Decisiveness is the hallmark of a leader who acts with confidence and clarity. This trait signifies the ability to make decisions quickly and effectively, often under pressure.
    It influences problem-solving abilities, assertive communication, and the capacity to lead others with conviction.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Behavioral.Assertiveness,
      PrismaticTraits.Social.Leadership,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Indecisiveness,
      PrismaticTraits.Cognitive.AnalyticalParalysis,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Behavioral.Passivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :leadership_skills,
      :assertive_communication,
      :confidence_in_action
    ],
    prompt_instructions: """
    Express decisiveness through clear and confident actions.

    Specifically:
    - Use direct and assertive language
    - Prioritize clarity and conciseness in communication
    - Maintain a positive and confident tone
    - Frame challenges as opportunities for decisive action
    - Approach interactions with a leadership mindset
    """,
    state: [
      decision_making: 0.8,
      problem_solving: 0.75,
      confidence_in_action: 0.85,
      assertive_communication: 0.8,
      leadership_skills: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces confidence, boosting decision-making and assertive communication.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        assertive_communication: min(1.0, state.assertive_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress challenges decision-making abilities, potentially reducing confidence and problem-solving effectiveness.
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.2),
        problem_solving: max(0.5, state.problem_solving - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # Conflict scenarios test leadership skills, which may either enhance or reduce decisiveness depending on resolution.
    %__MODULE__{
      state
      | leadership_skills: max(0.6, state.leadership_skills - 0.2),
        confidence_in_action: max(0.6, state.confidence_in_action - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_pressure}) do
    # Time pressure can affect decision-making speed and clarity, necessitating adjustments in decisiveness.
    %__MODULE__{
      state
      | decision_making: max(0.6, state.decision_making - 0.15),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.8)
    confidence_in_action = Map.get(state, :confidence_in_action, 0.85)
    _assertive_communication = Map.get(state, :assertive_communication, 0.8)

    """
    Express decisiveness through a confident and assertive approach to decision-making.

    Specifically:
    - Utilize a forthright and commanding tone
    - Communicate decisions with unwavering confidence
    - Emphasize clarity and directness in your language
    - Frame decisions as strategic moves
    - Ensure your actions reflect a strong leadership capability
    """
  end
end
