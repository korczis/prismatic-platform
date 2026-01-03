defmodule PrismaticTraits.Cognitive.CommunityFocus do
  @moduledoc """
  Community_focus trait implementation representing a strong inclination towards fostering and maintaining community relationships and dynamics.

  This trait reflects a tendency toward collaboration, empathy, and social awareness, and influences cooperative behaviors, conflict resolution strategies, and community-oriented decision-making.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `group_cohesion` - Group cohesion (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `social_perception` - Social perception (0.0 to 1.0)
  - `empathetic_communication` - Empathetic communication (0.0 to 1.0)
  - `collective_decision_making` - Collective decision making (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          group_cohesion: float(),
          conflict_resolution: float(),
          social_perception: float(),
          empathetic_communication: float(),
          collective_decision_making: float()
        }

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance community engagement and cooperation.
      positive: 1.2,
      # Baseline, where interactions neither enhance nor diminish community focus.
      neutral: 1.0,
      # Negative interactions slightly reduce community engagement.
      negative: 0.8,
      # Conflicts can significantly detract from community focus.
      conflict: 0.7
    },
    group_size: %{
      # Smaller groups enhance personal connections and community focus.
      small: 1.1,
      # Medium-sized groups maintain a balanced community focus.
      medium: 1.0,
      # Larger groups may dilute the sense of community.
      large: 0.9,
      # Very large groups often hinder personal connections.
      very_large: 0.8
    },
    event_nature: %{
      # Events that require cooperation strengthen community bonds.
      cooperative: 1.3,
      # Competitive events may reduce community orientation.
      competitive: 0.8,
      # Celebratory events enhance community spirit.
      celebratory: 1.2,
      # Formal events may constrain community interactions.
      formal: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :community_focus,
    # Reflects a strong baseline intensity for community-oriented behaviors.
    base_strength: 70,
    description: """
    The community_focus trait embodies a deep commitment to nurturing and sustaining relationships within a community.
    It influences how individuals prioritize collective goals, engage in empathetic communication, and resolve conflicts in group settings.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.CollaborativeThinking,
      PrismaticTraits.Cognitive.AdaptiveCommunication
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Individualism,
      PrismaticTraits.Cognitive.CompetitiveDrive,
      PrismaticTraits.Cognitive.DetachedAnalysis
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :group_cohesion,
      :conflict_resolution,
      :social_perception,
      :empathetic_communication,
      :collective_decision_making
    ],
    prompt_instructions: """
    Express community_focus by emphasizing collective well-being and mutual support.

    Specifically:
    - Use inclusive and empathetic language
    - Highlight shared goals and group achievements
    - Frame discussions from a communal perspective
    - Convey emotions that resonate with group harmony
    - Approach interactions with a focus on collaboration and understanding
    """,
    state: [
      group_cohesion: 0.8,
      conflict_resolution: 0.7,
      social_perception: 0.85,
      empathetic_communication: 0.9,
      collective_decision_making: 0.75
    ]

  @impl true
  @doc """
  Handles the positive_interaction event and updates trait state.

  ## Examples

    iex> state = %PrismaticTraits.Cognitive.CommunityFocus{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.CommunityFocus.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CommunityFocus)
    true

  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.CommunityFocus.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.CommunityFocus.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    group_cohesion = Map.get(state, :group_cohesion, 0.8)
    empathetic_communication = Map.get(state, :empathetic_communication, 0.9)

    """
    Strengthen community_focus by fostering inclusive environments and promoting mutual understanding.

    Specifically:
    - Highlight the importance of unity and solidarity
    - Use language that reflects empathy and shared experiences
    - Emphasize cooperation and collaborative solutions
    - Encourage open dialogue that respects diverse perspectives
    - Maintain a supportive tone to enhance group dynamics
    """
  end
end
