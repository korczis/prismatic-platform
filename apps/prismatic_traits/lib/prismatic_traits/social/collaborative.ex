defmodule PrismaticTraits.Social.Collaborative do
  @moduledoc """
  Collaborative trait implementation representing the natural inclination towards teamwork and mutual achievement.

  This trait reflects a tendency toward open communication, shared goals, and collective success, influencing interactions and responses in team settings.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the collaborative spirit, increasing openness and consensus-building.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # In the face of negativity, the collaborative trait may withdraw to protect group harmony.
      negative: 0.7,
      # During conflict, this trait may attempt to mediate or avoid confrontation to preserve group cohesion.
      conflict: 0.6
    },
    task_nature: %{
      # Tasks that require cooperation significantly boost collaborative efforts and enthusiasm.
      cooperative: 1.4,
      # Competitive settings may dampen the collaborative trait's effectiveness and comfort.
      competitive: 0.8,
      # Routine tasks maintain the baseline collaborative influence.
      routine: 1.0,
      # Creativity-driven tasks engage collaborative thinking, encouraging shared brainstorming.
      creative: 1.2
    },
    group_dynamics: %{
      # Supportive group dynamics maximize this trait's potential, fostering a nurturing environment.
      supportive: 1.5,
      # Strict hierarchies may slightly reduce collaborative behaviors as power dynamics dominate.
      hierarchical: 0.9,
      # Diverse groups stimulate collaborative interactions through varied perspectives.
      diverse: 1.3,
      # Homogeneity in groups maintains a steady collaborative influence without extra stimulation.
      homogeneous: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :collaborative,
    # Reflects a strong baseline intensity for collaboration
    base_strength: 70,
    description: """
    The Collaborative trait embodies a strong inclination towards teamwork, shared objectives, and mutual support.
    It influences behaviors like active listening, shared decision-making, and a focus on group cohesion and achievement.
    Individuals with this trait excel in environments where cooperation and joint efforts are paramount.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathic,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Communicative,
      PrismaticTraits.Motivational.TeamPlayer
    ],
    opposing_traits: [
      PrismaticTraits.Social.Competitive,
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Motivational.SelfDriven,
      PrismaticTraits.Personality.Introverted
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :team_cohesion,
      :conflict_resolution,
      :active_listening,
      :shared_vision,
      :group_motivation
    ],
    prompt_instructions: """
    Express the Collaborative trait through an inclusive and engaging approach.

    Specifically:
    - Use a warm and inviting tone to foster openness.
    - Choose language that emphasizes "we" over "I" to reinforce teamwork.
    - Adopt a perspective that values diverse contributions and shared success.
    - Highlight emotional expressions that build trust and rapport.
    - Approach interactions with a focus on consensus and mutual understanding.
    """,
    state: [
      team_cohesion: 0.75,
      conflict_resolution: 0.6,
      active_listening: 0.8,
      shared_vision: 0.7,
      group_motivation: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_team_project}) do
    # Successful team projects reinforce the collaborative trait, enhancing cohesion and motivation.
    %__MODULE__{
      state
      | team_cohesion: min(1.0, state.team_cohesion + 0.2),
        group_motivation: min(1.0, state.group_motivation + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge the collaborative trait, requiring focus on resolution and listening.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.1),
        active_listening: min(1.0, state.active_listening + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :competitive_environment}) do
    # Competitive environments may reduce collaborative behaviors, focusing more on individual outcomes.
    %__MODULE__{
      state
      | team_cohesion: max(0.2, state.team_cohesion - 0.2),
        shared_vision: max(0.2, state.shared_vision - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :diverse_group_meeting}) do
    # Diverse group meetings enhance collaboration by bringing varied perspectives and boosting cohesion.
    %__MODULE__{
      state
      | team_cohesion: min(1.0, state.team_cohesion + 0.2),
        shared_vision: min(1.0, state.shared_vision + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    team_cohesion = Map.get(state, :team_cohesion, 0.75)
    active_listening = Map.get(state, :active_listening, 0.8)

    """
    Express collaborative by focusing on team unity and active engagement.

    Specifically:
    - Cultivate an environment where every voice is heard and valued.
    - Encourage open dialogues that build bridges across different viewpoints.
    - Foster a sense of belonging and mutual respect within the group.
    - Highlight the importance of shared goals and collective achievements.
    - Use language that reinforces the power of collaboration and togetherness.
    """
  end
end
