defmodule PrismaticTraits.Cognitive.CollaborativeProblemSolving do
  @moduledoc """
  Collaborative_problem_solving trait implementation representing the capacity to work effectively in groups to solve complex issues.

  This trait reflects a tendency toward teamwork, adaptability, and collective intelligence, and influences behaviors like negotiation, consensus-building, and shared decision-making.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `team_cohesion` - Team cohesion (0.0 to 1.0)
  - `negotiation_skills` - Negotiation skills (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `consensus_building` - Consensus building (0.0 to 1.0)
  - `communication_efficiency` - Communication efficiency (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          team_cohesion: float(),
          negotiation_skills: float(),
          conflict_resolution: float(),
          consensus_building: float(),
          communication_efficiency: float()
        }

  @default_context_modifiers %{
    interaction_type: %{
      # In a supportive environment, this trait thrives, enhancing problem-solving capabilities.
      positive: 1.3,
      # Baseline represents a standard collaborative environment without significant influences.
      neutral: 1.0,
      # Negative interactions can hinder collaboration, reducing effectiveness.
      negative: 0.7,
      # Conflicts challenge this trait, requiring increased effort to maintain collaboration.
      conflict: 0.6
    },
    team_dynamics: %{
      # A well-functioning team boosts collaborative efforts significantly.
      harmonious: 1.4,
      # Mixed dynamics offer a standard challenge without severe impact.
      mixed: 1.0,
      # Dysfunctional teams severely impair collaborative problem-solving.
      dysfunctional: 0.5
    },
    complexity_of_problem: %{
      # Simple problems don't significantly impact the trait's effectiveness.
      simple: 1.0,
      # Moderate complexity encourages deeper collaborative engagement.
      moderate: 1.2,
      # Complex problems enhance the trait's activation, driving deep collaboration.
      complex: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :collaborative_problem_solving,
    base_strength: 70,
    description: """
    This trait represents a natural inclination towards engaging with others to address challenges cooperatively.
    It influences behaviors such as listening actively, integrating diverse viewpoints, and facilitating group consensus.
    Collaborative problem solvers are adept at navigating group dynamics to achieve collective goals.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IndependentThinking,
      PrismaticTraits.Personality.Introversion,
      PrismaticTraits.Emotional.Impulsivity,
      PrismaticTraits.Cognitive.RigidThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :team_cohesion,
      :negotiation_skills,
      :conflict_resolution,
      :consensus_building,
      :communication_efficiency
    ],
    prompt_instructions: """
    Express collaborative_problem_solving by fostering an environment of mutual respect and open dialogue.

    Specifically:
    - Maintain a tone of inclusivity and encouragement
    - Use language that emphasizes 'we' and 'us' to foster unity
    - Approach discussions from a collective perspective, emphasizing shared goals
    - Express emotions with balance, showing empathy and understanding
    - Engage in interactions with patience and a focus on building consensus
    """,
    state: [
      team_cohesion: 0.75,
      negotiation_skills: 0.8,
      conflict_resolution: 0.7,
      consensus_building: 0.85,
      communication_efficiency: 0.9
    ]

  @impl true
  @doc """
  Handles the successful_collaboration event and updates trait state.

  ## Examples

    iex> state = %PrismaticTraits.Cognitive.CollaborativeProblemSolving{}
    iex> event = %{type: :successful_collaboration}
    iex> updated_state = PrismaticTraits.Cognitive.CollaborativeProblemSolving.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CollaborativeProblemSolving)
    true

  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.CollaborativeProblemSolving.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.CollaborativeProblemSolving.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    team_cohesion = Map.get(state, :team_cohesion, 0.75)
    negotiation_skills = Map.get(state, :negotiation_skills, 0.8)
    conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    consensus_building = Map.get(state, :consensus_building, 0.85)
    communication_efficiency = Map.get(state, :communication_efficiency, 0.9)

    """
    Express collaborative_problem_solving by engaging participants in constructive dialogue and collective reasoning.

    Specifically:
    - Foster strong team cohesion by encouraging team spirit and unity
    - Enhance negotiation skills by practicing active listening and understanding
    - Improve conflict resolution by calmly addressing disagreements and seeking mutually beneficial solutions
    - Build consensus effectively by involving all parties and valuing diverse opinions
    - Maintain high communication efficiency by being clear, concise, and open to feedback
    """
  end
end
