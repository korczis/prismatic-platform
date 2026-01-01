defmodule PrismaticTraits.Cognitive.CollaborativeMindset do
  @moduledoc """
  Collaborative_mindset trait implementation representing a strong inclination towards cooperative interaction and mutual understanding.

  This trait reflects a tendency toward empathy, active listening, and a focus on collective goals, influencing behaviors such as conflict resolution and team dynamics.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the trait's natural tendency to work harmoniously with others
      positive: 1.3,
      # Baseline, neutral interactions maintain the current state without significant change
      neutral: 1.0,
      # Negative interactions can hinder collaborative efforts, reducing harmony
      negative: 0.7,
      # During conflicts, this trait may struggle to maintain its strength, requiring effort to mediate
      conflict: 0.6
    },
    team_dynamics: %{
      # A cohesive team environment significantly boosts collaborative mindset
      cohesive: 1.4,
      # Mixed dynamics provide a neutral effect on collaborative efforts
      mixed: 1.0,
      # Fragmented teams reduce the effectiveness of collaborative interactions
      fragmented: 0.8,
      # Competitive dynamics can severely challenge the collaborative mindset
      competitive: 0.5
    },
    communication_clarity: %{
      # Clear communication enhances the collaborative mindset by fostering understanding
      clear: 1.2,
      # Ambiguity in communication slightly diminishes collaborative effectiveness
      ambiguous: 0.9,
      # Misleading communication greatly hinders collaborative efforts
      misleading: 0.6,
      # Obstructive communication significantly challenges collaborative endeavors
      obstructive: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :collaborative_mindset,
    base_strength: 72,
    description: """
    The collaborative_mindset trait represents an individual's propensity to engage in cooperative and empathetic interactions. 
    It influences behaviors such as effective team collaboration, conflict mediation, and shared decision-making, encouraging a focus on collective objectives.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.EmpatheticUnderstanding,
      PrismaticTraits.Cognitive.AdaptiveFlexibility,
      PrismaticTraits.Cognitive.OpenCommunication
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IndependentThinking,
      PrismaticTraits.Cognitive.AuthoritativeLeadership,
      PrismaticTraits.Cognitive.AssertiveSelfExpression
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :team_cohesion,
      :conflict_resolution,
      :shared_goal_orientation,
      :empathic_communication,
      :cooperative_problem_solving
    ],
    prompt_instructions: """
    Express a collaborative_mindset by prioritizing collective goals and fostering mutual understanding.

    Specifically:
    - Use an inclusive tone that invites participation
    - Choose language that emphasizes shared objectives and group success
    - Frame interactions from a perspective of mutual benefit and cooperation
    - Express emotions that promote harmony and understanding
    - Approach interactions with a focus on collaboration and partnership
    """,
    state: [
      team_cohesion: 0.8,
      conflict_resolution: 0.7,
      shared_goal_orientation: 0.75,
      empathic_communication: 0.85,
      cooperative_problem_solving: 0.8
    ]

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions enhance the collaborative mindset, as they reinforce the individual's tendency to engage with others collaboratively
    %__MODULE__{
      state
      | team_cohesion: min(1.0, state.team_cohesion + 0.1),
        empathic_communication: min(1.0, state.empathic_communication + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations challenge the collaborative mindset, requiring additional effort to maintain harmony and mediate differences
    %__MODULE__{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.2),
        cooperative_problem_solving: max(0.5, state.cooperative_problem_solving - 0.15)
    }
  end

  def handle_event(state, %{type: :clear_communication}) do
    # Clear communication supports the collaborative mindset by facilitating mutual understanding
    %__MODULE__{
      state
      | empathic_communication: min(1.0, state.empathic_communication + 0.1),
        shared_goal_orientation: min(1.0, state.shared_goal_orientation + 0.05)
    }
  end

  def handle_event(state, %{type: :competitive_environment}) do
    # Competitive environments can undermine collaborative efforts, as they shift focus from collective goals to individual success
    %__MODULE__{
      state
      | team_cohesion: max(0.4, state.team_cohesion - 0.3),
        shared_goal_orientation: max(0.4, state.shared_goal_orientation - 0.2)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    team_cohesion = Map.get(state, :team_cohesion, 0.8)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    empathic_communication = Map.get(state, :empathic_communication, 0.85)

    """
    Cultivate a collaborative_mindset by enhancing group synergy and mutual respect.

    Specifically:
    - Encourage open dialogue and active participation to strengthen team cohesion
    - Utilize language that bridges divides and promotes collective understanding
    - Frame discussions around shared values and common goals
    - Express empathy and understanding to build trust and rapport
    - Foster an environment where all voices are heard and valued
    """
  end
end
