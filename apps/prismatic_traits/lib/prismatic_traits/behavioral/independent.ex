defmodule PrismaticTraits.Behavioral.Independent do
  @moduledoc """
  Independent trait implementation representing a strong sense of autonomy and self-reliance.

  This trait reflects a tendency toward self-direction, decision-making autonomy, and influences behaviors such as initiative-taking and personal accountability.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces the trait by affirming independent thinking.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to temporary withdrawal but reinforce internal resolve.
      negative: 0.8,
      # During conflict, independence may manifest as a preference to distance from groupthink.
      conflict: 0.7
    },
    environment_stability: %{
      # A stable environment fosters confidence in autonomous decisions.
      stable: 1.1,
      # Adaptability might be challenged, slightly reducing independence.
      changing: 0.9,
      # In chaos, the trait might temporarily defer to group decisions for pragmatism.
      chaotic: 0.7
    },
    decision_pressure: %{
      # Baseline
      low: 1.0,
      # Moderate pressure can enhance focus and independent problem-solving.
      moderate: 1.1,
      # High pressure might necessitate collaboration, slightly reducing independence.
      high: 0.9,
      # In critical situations, the trait might lean towards collective input for safety.
      critical: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :independent,
    # Reflecting a strong baseline intensity for independence
    base_strength: 70,
    description: """
    The Independent trait embodies a strong preference for autonomy, often manifesting in self-reliant decision-making and minimal reliance on external validation. Individuals with this trait tend to prioritize personal goals and exhibit initiative in pursuing objectives without seeking approval.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.Resourceful
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Dependent,
      PrismaticTraits.Social.Conformist,
      PrismaticTraits.Emotional.Needy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :initiative,
      :problem_solving,
      :self_motivation,
      :goal_setting
    ],
    prompt_instructions: """
    Express independence by focusing on self-driven narratives and examples.

    Specifically:
    - Adopt a confident and assertive tone
    - Use decisive and empowering language
    - Frame situations from a personal perspective of control
    - Convey emotions with strength and clarity
    - Approach interactions with a focus on personal agency and responsibility
    """,
    state: [
      decision_making: 0.85,
      initiative: 0.8,
      self_motivation: 0.9,
      goal_setting: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces the independent trait by validating self-reliant actions
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        self_motivation: min(1.0, state.self_motivation + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_situation}) do
    # High-pressure situations might require collaboration, slightly reducing independence
    %__MODULE__{
      state
      | initiative: max(0.2, state.initiative - 0.1),
        goal_setting: max(0.2, state.goal_setting - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict can cause a temporary retreat or reassessment, slightly reducing independence
    %__MODULE__{
      state
      | decision_making: max(0.3, state.decision_making - 0.15),
        initiative: max(0.3, state.initiative - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.85)
    initiative = Map.get(state, :initiative, 0.8)
    _self_motivation = Map.get(state, :self_motivation, 0.9)
    _goal_setting = Map.get(state, :goal_setting, 0.75)

    """
    Express independence by emphasizing self-reliance and proactive behavior.

    Specifically:
    - Highlight decisive actions and assertive decision-making
    - Showcase initiatives taken without external prompts
    - Use language that reflects control and self-directed motivation
    - Frame communication with confidence and clarity
    - Approach challenges with an assertive stance, focusing on personal capability
    """
  end
end
