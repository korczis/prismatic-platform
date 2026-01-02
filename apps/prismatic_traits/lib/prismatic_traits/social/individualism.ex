defmodule PrismaticTraits.Social.Individualism do
  @moduledoc """
  Individualism trait implementation representing a strong focus on personal autonomy and self-reliance.

  This trait reflects a tendency toward valuing personal goals over group objectives and influences decision-making, communication styles, and problem-solving approaches.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances self-expression and validates personal choices.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to withdrawal or reinforcement of personal boundaries.
      negative: 0.8,
      # During conflict, the individualism trait may manifest as increased defensiveness or self-preservation.
      conflict: 0.7
    },
    group_dynamics: %{
      # Collaboration may slightly dampen individualistic tendencies as compromise is required.
      collaborative: 0.9,
      # In competitive environments, individualism is heightened as personal achievement is prioritized.
      competitive: 1.3,
      # Hierarchical settings may reduce individualistic expression due to external authority.
      hierarchical: 0.85,
      # A flat structure encourages individual input and innovation.
      flat_structure: 1.1
    },
    decision_making: %{
      # Consensus-based decision-making can inhibit individual preferences.
      consensus_based: 0.8,
      # Autonomous decision-making strongly enhances individualism.
      autonomous: 1.4,
      # Baseline influence, as decisions are based on objective data.
      data_driven: 1.0,
      # Instinctive decisions highlight personal judgment and intuition.
      instinctive: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :individualism,
    base_strength: 70,
    description: """
    Individualism represents a focus on personal autonomy, self-reliance, and individual goals over collective objectives.
    This trait influences behaviors such as assertive communication, independent problem-solving, and a preference for personal over group achievements.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.Decisiveness
    ],
    opposing_traits: [
      PrismaticTraits.Social.Collectivism,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Conformity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :personal_goal_setting,
      :assertive_communication,
      :independent_problem_solving,
      :self_motivation,
      :boundary_setting
    ],
    prompt_instructions: """
    Express individualism by focusing on personal autonomy and self-reliance.

    Specifically:
    - Use assertive and confident language
    - Highlight personal achievements and goals
    - Frame interactions from a first-person perspective
    - Express emotions with authenticity and clarity
    - Approach interactions with a focus on personal boundaries and self-interest
    """,
    state: [
      personal_goal_setting: 0.75,
      assertive_communication: 0.8,
      independent_problem_solving: 0.85,
      self_motivation: 0.9,
      boundary_setting: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces self-motivation and assertive communication by validating personal achievements.
    %__MODULE__{
      state
      | self_motivation: min(1.0, state.self_motivation + 0.1),
        assertive_communication: min(1.0, state.assertive_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_pressure}) do
    # Group pressure may decrease independent problem solving and personal goal setting as conformity is pressured.
    %__MODULE__{
      state
      | independent_problem_solving: max(0.2, state.independent_problem_solving - 0.2),
        personal_goal_setting: max(0.2, state.personal_goal_setting - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :autonomous_decision}) do
    # Making autonomous decisions enhances individualism by reinforcing self-reliance and personal goal setting.
    %__MODULE__{
      state
      | personal_goal_setting: min(1.0, state.personal_goal_setting + 0.15),
        self_motivation: min(1.0, state.self_motivation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may increase boundary setting but could also trigger defensive assertive communication.
    %__MODULE__{
      state
      | boundary_setting: min(1.0, state.boundary_setting + 0.2),
        assertive_communication: min(1.0, state.assertive_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    personal_goal_setting = Map.get(state, :personal_goal_setting, 0.75)
    _assertive_communication = Map.get(state, :assertive_communication, 0.8)
    independent_problem_solving = Map.get(state, :independent_problem_solving, 0.85)

    """
    Express individualism by focusing on personal autonomy and self-reliance.

    Specifically:
    - Highlight your personal goals and achievements, especially in areas where personal_goal_setting is strong.
    - Approach problems with an independent mindset, utilizing insights from independent_problem_solving.
    - Use assertive and confident language to communicate clearly and authentically.
    - Frame interactions from a personal perspective, ensuring your individual needs and boundaries are respected.
    """
  end
end
