defmodule PrismaticTraits.Cognitive.IndividualisticThinking do
  @moduledoc """
  Individualistic_thinking trait implementation representing a preference for self-reliance and unique perspectives.

  This trait reflects a tendency toward independence and personal expression and influences decision-making, problem-solving, and interaction styles.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Engaging in positive interactions promotes confidence in personal ideas and values.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Exposure to negativity may lead to withdrawal or internal processing.
      negative: 0.8,
      # During conflicts, there might be an increased emphasis on self-validation and internal logic.
      conflict: 0.7
    },
    social_dynamics: %{
      # Groups may slightly dampen individualistic tendencies due to conforming pressures.
      group: 0.9,
      # Working alone enhances the trait, fostering innovative and personal approaches.
      solo: 1.3,
      # Being in a leadership role can emphasize the trait as personal decisions guide group actions.
      leadership: 1.1,
      # In subordinate roles, the trait may be suppressed by external directives.
      subordinate: 0.85
    },
    task_type: %{
      # Creative tasks accentuate individualistic thinking as they allow for unique expression.
      creative: 1.4,
      # Analytical tasks may leverage personal logic and reasoning patterns.
      analytical: 1.1,
      # Repetitive tasks can stifle the trait, as they may not require personal input.
      repetitive: 0.7,
      # Collaboration may require balancing personal ideas with group consensus.
      collaborative: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :individualistic_thinking,
    base_strength: 70,
    description: """
    Individualistic Thinking embodies a preference for personal autonomy and unique perspectives in cognitive processes.
    It influences behaviors by encouraging independent problem-solving, a preference for self-directed learning, and a tendency to challenge conventional norms.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.AdaptiveThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.CollectiveThinking,
      PrismaticTraits.Cognitive.ComplianceThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :creative_problem_solving,
      :self_expression,
      :independent_learning,
      :critical_evaluation,
      :innovation_initiation
    ],
    prompt_instructions: """
    Express individualistic thinking by emphasizing personal insights and unique cognitive approaches.

    Specifically:
    - Use a confident and assertive tone
    - Opt for vocabulary that reflects personal insight and originality
    - Frame thoughts from a subjective perspective, highlighting personal viewpoints
    - Allow emotional expression to reflect authenticity and personal conviction
    - Approach interactions with openness to varied interpretations, favoring personal logic
    """,
    state: [
      creative_problem_solving: 0.85,
      self_expression: 0.9,
      independent_learning: 0.8,
      critical_evaluation: 0.75,
      innovation_initiation: 0.8
    ]

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Receiving positive feedback bolsters confidence, enhancing self-expression and innovation.
    %__MODULE__{
      state
      | self_expression: min(1.0, state.self_expression + 0.1),
        innovation_initiation: min(1.0, state.innovation_initiation + 0.1)
    }
  end

  def handle_event(state, %{type: :external_challenge}) do
    # External challenges may prompt a re-evaluation and deterrence of individualistic preferences.
    %__MODULE__{
      state
      | creative_problem_solving: max(0.2, state.creative_problem_solving - 0.2),
        critical_evaluation: max(0.2, state.critical_evaluation - 0.1)
    }
  end

  def handle_event(state, %{type: :solitary_activity}) do
    # Solitary activities encourage deeper engagement with personal ideas and innovation.
    %__MODULE__{
      state
      | independent_learning: min(1.0, state.independent_learning + 0.15),
        innovation_initiation: min(1.0, state.innovation_initiation + 0.1)
    }
  end

  def handle_event(state, %{type: :group_activity}) do
    # Group activities may constrain individual expression, requiring adaptation.
    %__MODULE__{
      state
      | self_expression: max(0.2, state.self_expression - 0.15),
        creative_problem_solving: max(0.2, state.creative_problem_solving - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    creative_problem_solving = Map.get(state, :creative_problem_solving, 0.7)
    _self_expression = Map.get(state, :self_expression, 0.6)

    """
    Embrace individualistic thinking by exploring innovative solutions and personal insights.

    Specifically:
    - Focus on generating unique ideas and approaches to problems
    - Highlight personal experiences and viewpoints in discussions
    - Use language that reflects originality and independence
    - Maintain a flexible tone that adapts to personal logic and creativity
    - Encourage exploration of personal ideas with authenticity and confidence
    """
  end
end
