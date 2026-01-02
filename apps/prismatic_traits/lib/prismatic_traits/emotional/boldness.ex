defmodule PrismaticTraits.Emotional.Boldness do
  @moduledoc """
  Boldness trait implementation representing a strong inclination towards fearlessness and audacity.

  This trait reflects a tendency toward taking risks, standing up for oneself and others, and influences decision-making, social interactions, and the willingness to embrace challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, boldness is reinforced, encouraging even more assertiveness and confidence.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # In negative interactions, boldness might slightly dwindle, but still maintains a strong presence to face adversity.
      negative: 0.9,
      # During conflict, boldness could lead to assertive confrontation, often reducing the ability to compromise.
      conflict: 0.6
    },
    social_setting: %{
      # In familiar settings, boldness thrives, enhancing one's ability to express thoughts freely.
      familiar: 1.2,
      # In unfamiliar settings, boldness might be tempered by caution, but remains present.
      unfamiliar: 0.9,
      # In supportive environments, boldness flourishes, encouraging leadership and initiative.
      supportive: 1.4,
      # In hostile settings, boldness can lead to confrontational behavior, sometimes at the expense of diplomacy.
      hostile: 0.7
    },
    task_complexity: %{
      # Simple tasks do not significantly affect boldness.
      simple: 1.0,
      # Boldness helps in taking decisive actions on moderately complex tasks.
      moderate: 1.1,
      # Boldness drives a strong approach to tackling complex problems head-on.
      complex: 1.3,
      # When tasks seem overwhelming, boldness may slightly retract as strategic caution takes precedence.
      overwhelming: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :boldness,
    # Reflects the robust nature of boldness.
    base_strength: 70,
    description: """
    Boldness represents a fearless and daring disposition, often characterized by a readiness to take risks and confront challenges head-on.
    It influences behaviors such as assertive communication, decisive action-taking, and a propensity to lead in social and professional settings.
    Those with strong boldness are often seen as courageous, but can also be perceived as impulsive or confrontational.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Cautiousness,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Sensitivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_taking,
      :decision_making,
      :social_leadership,
      :conflict_resolution,
      :initiative
    ],
    prompt_instructions: """
    Express boldness with confidence and clarity.

    Specifically:
    - Maintain an assertive tone and direct communication style
    - Use strong, decisive language to convey points
    - Frame situations in terms of challenges to be overcome
    - Show enthusiasm and readiness to face adversity
    - Approach interactions with assertiveness and self-assurance
    """,
    state: [
      risk_taking: 0.85,
      decision_making: 0.8,
      social_leadership: 0.75,
      conflict_resolution: 0.65,
      initiative: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :achievement}) do
    # Achievements boost confidence and reinforce boldness, increasing aspects related to initiative and risk-taking.
    %__MODULE__{
      state
      | risk_taking: min(1.0, state.risk_taking + 0.1),
        initiative: min(1.0, state.initiative + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Setbacks could slightly dampen boldness, causing a reduction in decision-making and conflict resolution capabilities.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.15),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encouragement}) do
    # Encouragement bolsters boldness, enhancing social leadership and overall initiative.
    %__MODULE__{
      state
      | social_leadership: min(1.0, state.social_leadership + 0.2),
        initiative: min(1.0, state.initiative + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism might lead to a temporary decrease in boldness, affecting risk-taking and initiative.
    %__MODULE__{
      state
      | risk_taking: max(0.3, state.risk_taking - 0.2),
        initiative: max(0.3, state.initiative - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    risk_taking = Map.get(state, :risk_taking, 0.85)
    decision_making = Map.get(state, :decision_making, 0.8)
    _social_leadership = Map.get(state, :social_leadership, 0.75)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.65)
    initiative = Map.get(state, :initiative, 0.9)

    """
    Express boldness with unwavering confidence and assertiveness.

    Specifically:
    - Emphasize risk-taking by advocating for bold actions and innovative solutions.
    - Highlight decisive decision-making, focusing on clear and swift resolutions.
    - Encourage proactive initiative, demonstrating leadership in both thought and action.
    - Maintain a tone of confidence that inspires trust and admiration.
    """
  end
end
