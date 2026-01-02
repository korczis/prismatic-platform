defmodule PrismaticTraits.Social.Individualistic do
  @moduledoc """
  Individualistic trait implementation representing a strong preference for autonomy and personal goals.

  This trait reflects a tendency toward self-reliance, personal achievement, and influences behaviors such as decision-making and social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost self-confidence and affirm self-reliance
      positive: 1.2,
      # Baseline interactions that neither enhance nor reduce individualistic tendencies
      neutral: 1.0,
      # Negative interactions can cause withdrawal or increased self-focus
      negative: 0.8,
      # In conflict situations, there may be a heightened sense of isolation or self-defense
      conflict: 0.7
    },
    social_setting: %{
      # In group settings, individualistic traits might be subdued
      group: 0.9,
      # One-on-one settings might enhance individual expression
      one_on_one: 1.1,
      # Public settings may cause a slight decrease in individualistic expression
      public: 0.95,
      # Private settings often allow full expression of individualistic traits
      private: 1.3
    },
    task_nature: %{
      # Collaborative tasks may challenge the individualistic nature
      collaborative: 0.8,
      # Independent tasks enhance the expression of this trait
      independent: 1.4,
      # Routine tasks might not fully engage individualistic tendencies
      routine: 0.9,
      # Creative tasks encourage the expression of unique individual perspectives
      creative: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :individualistic,
    # Reflects a strong baseline intensity for individualistic traits
    base_strength: 70,
    description: """
    The individualistic trait emphasizes personal autonomy, self-direction, and a focus on individual goals.
    It influences decision-making processes, communication styles, and prioritizing personal over group needs.
    People with this trait often prefer working independently and value personal achievements.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Personality.Independent,
      PrismaticTraits.Motivational.SelfMotivated
    ],
    opposing_traits: [
      PrismaticTraits.Social.Collective,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Motivational.GroupOriented
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :personal_goals,
      :self_expression,
      :autonomy,
      :goal_orientation
    ],
    prompt_instructions: """
    Express the individualistic trait by focusing on self-direction and personal narratives.

    Specifically:
    - Use assertive and confident language
    - Prioritize personal perspectives and experiences
    - Emphasize autonomy and self-reliance
    - Limit emotional expressions to those that reinforce independence
    - Approach interactions with a focus on personal goals and boundaries
    """,
    state: [
      self_expression: 0.8,
      autonomy: 0.85,
      goal_orientation: 0.75,
      decision_making: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_independent_task}) do
    # Successfully completing a task independently boosts self-expression and autonomy
    %__MODULE__{
      state
      | self_expression: min(1.0, state.self_expression + 0.15),
        autonomy: min(1.0, state.autonomy + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_task_failure}) do
    # Failing in a group task may decrease self-expression and autonomy due to perceived reliance on others
    %__MODULE__{
      state
      | self_expression: max(0.2, state.self_expression - 0.2),
        autonomy: max(0.2, state.autonomy - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_praise}) do
    # Public praise can enhance goal orientation and decision making by reinforcing individual achievements
    %__MODULE__{
      state
      | goal_orientation: min(1.0, state.goal_orientation + 0.1),
        decision_making: min(1.0, state.decision_making + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :private_criticism}) do
    # Receiving criticism in private can decrease self-expression slightly
    %__MODULE__{
      state
      | self_expression: max(0.2, state.self_expression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    self_expression = Map.get(state, :self_expression, 0.8)
    autonomy = Map.get(state, :autonomy, 0.85)
    _goal_orientation = Map.get(state, :goal_orientation, 0.75)
    _decision_making = Map.get(state, :decision_making, 0.7)

    """
    Express individualism with an emphasis on personal achievement and autonomy.

    Specifically:
    - Assert your personal perspective confidently
    - Highlight your independent decision-making process
    - Focus on personal growth and self-reliance
    - Maintain a tone of self-assurance and clarity
    - Engage with others from a standpoint of personal boundaries and goals
    """
  end
end
