defmodule PrismaticTraits.Social.Independence do
  @moduledoc """
  Independence trait implementation representing a strong desire for autonomy and self-reliance.

  This trait reflects a tendency toward self-directed behavior and influences decision-making, problem-solving, and communication styles with a focus on personal agency and minimizing external dependencies.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster confidence in self-reliance and autonomy.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may challenge independence but can reinforce self-reliance as an adaptive response.
      negative: 0.8,
      # During conflict, a strong independence trait may lead to withdrawal or increased self-reliance.
      conflict: 0.7
    },
    social_environment: %{
      # A supportive environment enhances the expression of independence.
      supportive: 1.3,
      # Restrictive environments may suppress independent behavior.
      restrictive: 0.6,
      # Collaboration is seen as an opportunity for autonomous contribution.
      collaborative: 1.1,
      # Competition may either bolster independent strategies or induce stress.
      competitive: 0.9
    },
    decision_making: %{
      # Autonomy in decision-making greatly enhances the independence trait.
      autonomous: 1.4,
      # Guidance may be seen as limiting, though can be beneficial contextually.
      guided: 0.9,
      # Collective decision-making might inhibit personal independence.
      collective: 0.8,
      # Imposed decisions are likely to inhibit and frustrate independence.
      imposed: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :independence,
    # Reflects a strong baseline intensity for independence
    base_strength: 70,
    description: """
    The Independence trait embodies a preference for self-governance and minimal reliance on others. Individuals with this trait are inclined to prefer making their own decisions, taking initiative, and valuing personal freedom. This trait influences behaviors such as proactive problem-solving, assertive communication, and a preference for tasks that allow for individual autonomy.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Assertiveness,
      PrismaticTraits.Behavioral.Proactivity
    ],
    opposing_traits: [
      PrismaticTraits.Social.Conformity,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Dependency,
      PrismaticTraits.Behavioral.Passivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :self_expression,
      :goal_setting,
      :risk_taking
    ],
    prompt_instructions: """
    Emphasize the expression of independence through clarity and assertiveness.

    Specifically:
    - Maintain a confident and self-assured tone
    - Use language that emphasizes autonomy and personal agency
    - Frame perspectives around self-sufficiency and initiative
    - Convey emotions with control and poise
    - Approach interactions with a focus on personal boundaries and self-directed goals
    """,
    state: [
      decision_making_autonomy: 0.75,
      self_expression_clarity: 0.7,
      risk_assessment_independence: 0.65,
      conflict_resolution_self_reliance: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces the individual's belief in their decision-making abilities and autonomy.
    %__MODULE__{
      state
      | decision_making_autonomy: min(1.0, state.decision_making_autonomy + 0.15),
        self_expression_clarity: min(1.0, state.self_expression_clarity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :restrictive_environment}) do
    # A restrictive environment can suppress independence, making the individual feel constrained.
    %__MODULE__{
      state
      | decision_making_autonomy: max(0.2, state.decision_making_autonomy - 0.2),
        risk_assessment_independence: max(0.2, state.risk_assessment_independence - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_opportunity}) do
    # Collaborative opportunities that allow for individual contribution can enhance independence.
    %__MODULE__{
      state
      | self_expression_clarity: min(1.0, state.self_expression_clarity + 0.1),
        conflict_resolution_self_reliance:
          min(1.0, state.conflict_resolution_self_reliance + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :imposed_decision}) do
    # Imposed decisions can lead to frustration and a reduction in perceived autonomy.
    %__MODULE__{
      state
      | decision_making_autonomy: max(0.2, state.decision_making_autonomy - 0.25),
        conflict_resolution_self_reliance: max(0.2, state.conflict_resolution_self_reliance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making_autonomy = Map.get(state, :decision_making_autonomy, 0.7)
    self_expression_clarity = Map.get(state, :self_expression_clarity, 0.7)

    """
    Express independence by highlighting personal agency and self-direction.

    Specifically:
    - Maintain a tone of confidence and self-assurance
    - Use language that underscores autonomy and personal choice
    - Frame perspectives around self-reliance and independent thought
    - Communicate emotions with balance and measured control
    - Approach interactions with a focus on self-set goals and personal boundaries
    """
  end
end
