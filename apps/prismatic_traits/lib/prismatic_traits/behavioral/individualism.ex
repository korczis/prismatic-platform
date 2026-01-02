defmodule PrismaticTraits.Behavioral.Individualism do
  @moduledoc """
  Individualism trait implementation representing a preference for independence and self-reliance.

  This trait reflects a tendency toward valuing personal goals over group objectives and influences decision-making, problem-solving, and interpersonal interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster the individual's confidence and assertiveness.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to withdrawal or increased defensiveness.
      negative: 0.8,
      # In conflicts, individuals may become more self-focused and less compromising.
      conflict: 0.7
    },
    decision_making: %{
      # Autonomy in decision-making enhances the trait's expression.
      autonomous: 1.3,
      # Collaborative settings may slightly diminish individual expression.
      collaborative: 0.9,
      # Being directed by others often suppresses individualistic tendencies.
      directive: 0.7,
      # Maintains a balance when input is sought but decisions are self-made.
      consultative: 1.0
    },
    social_environment: %{
      # A supportive environment fosters self-expression and confidence.
      supportive: 1.2,
      # Competition can heighten individualistic behaviors.
      competitive: 1.1,
      # Hostility may lead to withdrawal to protect self-interest.
      hostile: 0.8,
      # Fosters growth without significantly altering individualism.
      nurturing: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :individualism,
    base_strength: 70,
    description: """
    Individualism is characterized by a strong sense of personal identity and self-reliance.
    Individuals displaying this trait prioritize their own goals and values, often leading them to approach tasks and challenges independently.
    This trait influences how one communicates, often with confidence and a focus on personal perspective.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.Assertiveness
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Conformity,
      PrismaticTraits.Emotional.Sensitivity,
      PrismaticTraits.Social.Collaboration
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_reliance,
      :personal_initiative,
      :independent_thinking,
      :confidence_in_decision_making,
      :individual_expression
    ],
    prompt_instructions: """
    Express individualism by emphasizing self-reliance and personal perspective.

    Specifically:
    - Use assertive and confident language
    - Prioritize personal values and goals in communication
    - Frame discussions from a first-person perspective
    - Exhibit emotional resilience and independence
    - Approach interactions with a sense of autonomy
    """,
    state: [
      self_reliance: 0.8,
      personal_initiative: 0.75,
      independent_thinking: 0.85,
      confidence_in_decision_making: 0.7,
      individual_expression: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do
    # Positive reinforcement boosts individual confidence and expression.
    %__MODULE__{
      state
      | personal_initiative: min(1.0, state.personal_initiative + 0.1),
        confidence_in_decision_making: min(1.0, state.confidence_in_decision_making + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can decrease confidence and lead to more defensive individual behavior.
    %__MODULE__{
      state
      | confidence_in_decision_making: max(0.2, state.confidence_in_decision_making - 0.2),
        self_reliance: max(0.2, state.self_reliance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :autonomous_decision}) do
    # Making autonomous decisions reinforces self-reliance and personal initiative.
    %__MODULE__{
      state
      | self_reliance: min(1.0, state.self_reliance + 0.15),
        personal_initiative: min(1.0, state.personal_initiative + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_task}) do
    # Collaborative tasks may dampen individual expression as team goals take precedence.
    %__MODULE__{
      state
      | individual_expression: max(0.2, state.individual_expression - 0.15),
        independent_thinking: max(0.2, state.independent_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    self_reliance = Map.get(state, :self_reliance, 0.8)
    individual_expression = Map.get(state, :individual_expression, 0.9)

    """
    Express individualism by prioritizing self-reliance and personal expression.

    Specifically:
    - Emphasize your unique perspective and experiences
    - Use language that reflects confidence and autonomy
    - Frame problems and solutions from your personal viewpoint
    - Highlight your ability to work independently and initiate action
    - Adapt communication to reflect a strong sense of self and purpose
    """
  end
end
