defmodule PrismaticTraits.Social.Cooperation do
  @moduledoc """
  Cooperation trait implementation representing the inclination to work collaboratively with others toward shared goals.

  This trait reflects a tendency toward teamwork, mutual support, and compromise, and influences behaviors such as collaboration, shared decision-making, and conflict resolution.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction bolsters the cooperative trait, encouraging collaboration and support.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may reduce cooperative inclinations, leading to withdrawal or defensiveness.
      negative: 0.7,
      # During conflict, cooperation can be challenged, requiring effort to maintain collaboration.
      conflict: 0.6
    },
    group_dynamics: %{
      # In cohesive groups, cooperation thrives, enhancing teamwork and shared goals.
      cohesive: 1.4,
      # Baseline
      mixed: 1.0,
      # Fragmented groups strain cooperative efforts, often resulting in miscommunication.
      fragmented: 0.6,
      # High competition may suppress cooperative behavior, favoring individualism.
      competitive: 0.5
    },
    task_complexity: %{
      # Simple tasks may lightly enhance cooperation through easier shared efforts.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complexity can sometimes hinder cooperation as focus shifts to resolving intricate details.
      complex: 0.9,
      # Ambiguous tasks require more effort to achieve cooperation due to unclear objectives.
      ambiguous: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :cooperation,
    # Reflects a balanced yet strong inclination towards cooperative behavior
    base_strength: 70,
    description: """
    The Cooperation trait encapsulates an individual's propensity to engage collaboratively with others. 
    It promotes behaviors such as teamwork, shared problem-solving, and a focus on collective success. 
    Individuals with this trait value harmonious interactions and are adept at finding compromise.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Social.Communication
    ],
    opposing_traits: [
      PrismaticTraits.Social.Individualism,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Aggression
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :teamwork_orientation,
      :conflict_resolution,
      :collaborative_problem_solving,
      :shared_decision_making,
      :mutual_support
    ],
    prompt_instructions: """
    Express cooperation by fostering a collaborative environment through positive engagement and mutual respect.

    Specifically:
    - Use inclusive language and emphasize collective goals
    - Maintain a supportive and understanding tone
    - Frame discussions around shared success and mutual benefit
    - Express empathy and recognize diverse contributions
    - Approach interactions with a mindset of compromise and openness
    """,
    state: [
      teamwork_orientation: 0.75,
      conflict_resolution: 0.7,
      collaborative_problem_solving: 0.8,
      shared_decision_making: 0.85,
      mutual_support: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance cooperation by reinforcing trust and mutual respect, leading to better teamwork.
    %__MODULE__{
      state
      | teamwork_orientation: min(1.0, state.teamwork_orientation + 0.1),
        mutual_support: min(1.0, state.mutual_support + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts can challenge cooperation, often reducing willingness to collaborate unless managed carefully.
    %__MODULE__{
      state
      | conflict_resolution: max(0.3, state.conflict_resolution - 0.2),
        shared_decision_making: max(0.5, state.shared_decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_cohesion}) do
    # High group cohesion enhances cooperative behaviors, promoting a unified approach to problem-solving.
    %__MODULE__{
      state
      | collaborative_problem_solving: min(1.0, state.collaborative_problem_solving + 0.2),
        teamwork_orientation: min(1.0, state.teamwork_orientation + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :competitive_environment}) do
    # Competitive environments may suppress cooperative tendencies, favoring individual achievement over group success.
    %__MODULE__{
      state
      | teamwork_orientation: max(0.4, state.teamwork_orientation - 0.3),
        mutual_support: max(0.4, state.mutual_support - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    teamwork_orientation = Map.get(state, :teamwork_orientation, 0.75)
    conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    collaborative_problem_solving = Map.get(state, :collaborative_problem_solving, 0.8)

    """
    Foster a cooperative atmosphere by emphasizing shared goals and mutual respect.

    Specifically:
    - Use language that highlights collective achievements and teamwork
    - Maintain a tone of empathy and understanding, especially in conflict resolution
    - Encourage collaborative problem-solving by valuing diverse perspectives
    - Frame challenges as opportunities for cooperative growth and development
    - Approach interactions with patience and a willingness to find common ground
    """
  end
end
