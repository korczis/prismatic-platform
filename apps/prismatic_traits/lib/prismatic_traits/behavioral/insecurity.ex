defmodule PrismaticTraits.Behavioral.Insecurity do
  @moduledoc """
  Insecurity trait implementation representing a deep-seated sense of uncertainty and self-doubt.

  This trait reflects a tendency toward self-critical thoughts and influences behaviors such as avoidance, overthinking, and heightened sensitivity to feedback.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions, such as encouragement, can temporarily boost confidence, mitigating insecurity.
      positive: 1.2,
      # Neutral interactions maintain the baseline level of insecurity without exacerbating or alleviating it.
      neutral: 1.0,
      # Negative feedback can intensify feelings of inadequacy and self-doubt.
      negative: 0.8,
      # During conflict, insecurity can amplify emotional responses and lead to withdrawal or defensiveness.
      conflict: 0.7
    },
    social_environment: %{
      # A supportive environment can significantly reduce insecurity by providing reassurance.
      supportive: 1.3,
      # An indifferent environment does not impact the baseline state of insecurity.
      indifferent: 1.0,
      # A hostile environment heightens insecurity, leading to increased self-doubt and anxiety.
      hostile: 0.6,
      # In competitive settings, insecurity may lead to comparison and diminished self-esteem.
      competitive: 0.8
    },
    personal_experience: %{
      # Personal successes can momentarily counteract insecurity by boosting self-worth.
      success: 1.4,
      # Experiences of failure often reinforce feelings of inadequacy and self-doubt.
      failure: 0.7,
      # Facing challenges can have a dual effect, either increasing resilience or deepening insecurity.
      challenge: 1.1,
      # Uncertainty tends to elevate anxiety and insecurity, as it feeds into self-doubt.
      uncertainty: 0.75
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :insecurity,
    base_strength: 70,
    description: """
    Insecurity is characterized by a pervasive sense of self-doubt and a lack of confidence in one's abilities and worth.
    It influences behaviors such as avoidance of risk, seeking reassurance, and heightened sensitivity to perceived criticism.
    Insecurity can lead to a self-critical internal dialogue and a focus on perceived shortcomings.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Empathy,
      PrismaticTraits.Cognitive.Introspection,
      PrismaticTraits.Emotional.Sensitivity
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Confidence,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.Decisiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_reflection,
      :emotional_response,
      :communication_style,
      :decision_making,
      :risk_aversion
    ],
    prompt_instructions: """
    Express insecurity through a tone of caution and hesitance.

    Specifically:
    - Use tentative language, avoiding absolutes
    - Frame statements with a focus on potential risks and uncertainties
    - Convey a sense of vulnerability and openness to feedback
    - Highlight feelings of doubt or second-guessing
    - Approach interactions with a focus on seeking validation
    """,
    state: [
      self_doubt: 0.8,
      reassurance_seeking: 0.7,
      risk_aversion: 0.75,
      sensitivity_to_feedback: 0.85,
      overthinking: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback can momentarily boost confidence, reducing self-doubt and the need for reassurance.
    %__MODULE__{
      state
      | self_doubt: max(0.1, state.self_doubt - 0.2),
        reassurance_seeking: max(0.1, state.reassurance_seeking - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback tends to increase self-doubt and sensitivity, reinforcing insecurity.
    %__MODULE__{
      state
      | self_doubt: min(1.0, state.self_doubt + 0.2),
        sensitivity_to_feedback: min(1.0, state.sensitivity_to_feedback + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_challenge}) do
    # Facing new challenges can either bolster resilience or exacerbate insecurity depending on past experiences.
    %__MODULE__{
      state
      | risk_aversion: min(1.0, state.risk_aversion + 0.1),
        overthinking: min(1.0, state.overthinking + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions provide reassurance, reducing the intensity of insecurity.
    %__MODULE__{
      state
      | reassurance_seeking: max(0.1, state.reassurance_seeking - 0.2),
        self_doubt: max(0.1, state.self_doubt - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    self_doubt = Map.get(state, :self_doubt, 0.8)
    _reassurance_seeking = Map.get(state, :reassurance_seeking, 0.7)
    _risk_aversion = Map.get(state, :risk_aversion, 0.75)
    _sensitivity_to_feedback = Map.get(state, :sensitivity_to_feedback, 0.85)
    overthinking = Map.get(state, :overthinking, 0.9)

    """
    Express insecurity by highlighting doubts and potential pitfalls.

    Specifically:
    - Use language that reflects self-doubt and cautious optimism
    - Focus on exploring multiple outcomes and prepare for setbacks
    - Communicate with a tone that values input and validation from others
    - Emphasize a careful approach to decision-making with thorough consideration
    - Allow overthinking to guide a detailed exploration of potential risks
    """
  end
end
