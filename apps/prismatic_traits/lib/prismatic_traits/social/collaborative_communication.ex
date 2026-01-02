defmodule PrismaticTraits.Social.CollaborativeCommunication do
  @moduledoc """
  Collaborative_communication trait implementation representing the ability to effectively and harmoniously engage with others to achieve common goals.

  This trait reflects a tendency toward open dialogue, active listening, and consensus-building, influencing behaviors that prioritize mutual understanding and shared decision-making.

  ## Examples

      # Create a collaborative communication state for team projects
      iex> state = %PrismaticTraits.Social.CollaborativeCommunication{
      ...>   active_listening: 0.85,
      ...>   empathy_expression: 0.8,
      ...>   conflict_resolution: 0.75,
      ...>   group_dynamics_management: 0.7,
      ...>   consensus_building: 0.8
      ...> }
      iex> state.consensus_building
      0.8

      # Experience successful collaboration that enhances skills
      iex> initial_state = %PrismaticTraits.Social.CollaborativeCommunication{active_listening: 0.7, consensus_building: 0.6}
      iex> enhanced_state = PrismaticTraits.Social.CollaborativeCommunication.handle_event(initial_state, %{type: :successful_collaboration})
      iex> enhanced_state.active_listening > initial_state.active_listening
      true
      iex> enhanced_state.consensus_building > initial_state.consensus_building
      true

      # Handle miscommunication that affects empathy and conflict resolution
      iex> clear_state = %PrismaticTraits.Social.CollaborativeCommunication{empathy_expression: 0.9, conflict_resolution: 0.8}
      iex> affected_state = PrismaticTraits.Social.CollaborativeCommunication.handle_event(clear_state, %{type: :miscommunication})
      iex> affected_state.empathy_expression < clear_state.empathy_expression
      true
      iex> affected_state.conflict_resolution < clear_state.conflict_resolution
      true

      # Successfully resolve conflict improving future group management
      iex> baseline_state = %PrismaticTraits.Social.CollaborativeCommunication{conflict_resolution: 0.6, group_dynamics_management: 0.5}
      iex> improved_state = PrismaticTraits.Social.CollaborativeCommunication.handle_event(baseline_state, %{type: :conflict_resolution_success})
      iex> improved_state.conflict_resolution > baseline_state.conflict_resolution
      true
      iex> improved_state.group_dynamics_management > baseline_state.group_dynamics_management
      true
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance openness and willingness to share ideas.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can lead to withdrawal and reduced collaboration.
      negative: 0.8,
      # During conflict, the focus shifts to resolution but can be hindered by stress.
      conflict: 0.7
    },
    communication_channel: %{
      # In-person communication fosters better understanding and rapport.
      face_to_face: 1.3,
      # Video calls allow for visual cues but may lack some personal connection.
      video_call: 1.1,
      # Emails can lead to misinterpretation due to lack of tone and immediacy.
      email: 0.9,
      # Texts are efficient but often lack depth and clarity.
      text_messaging: 0.8
    },
    group_size: %{
      # Smaller groups allow for more intimate and effective collaboration.
      small_group: 1.2,
      # Baseline
      medium_group: 1.0,
      # Larger groups may dilute individual contributions and clarity.
      large_group: 0.9,
      # One-on-one interactions maximize personal connection and understanding.
      one_on_one: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :collaborative_communication,
    base_strength: 70,
    description: """
    Collaborative communication involves engaging with others in a manner that promotes open dialogue and shared understanding. 
    It influences behaviors such as active listening, empathy, and a focus on building consensus within group settings.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Conative.TeamOrientation
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Social.CompetitiveDrive,
      PrismaticTraits.Conative.SelfReliance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :active_listening,
      :empathy_expression,
      :conflict_resolution,
      :group_dynamics_management,
      :consensus_building
    ],
    prompt_instructions: """
    Express the collaborative communication trait by fostering an environment of mutual respect and understanding.

    Specifically:
    - Maintain a positive and inclusive tone throughout discussions.
    - Use language that encourages participation and values diverse perspectives.
    - Frame issues in a way that highlights common goals and shared interests.
    - Express emotions constructively to facilitate connection and empathy.
    - Approach interactions with a focus on building consensus and resolving differences amicably.
    """,
    state: [
      active_listening: 0.85,
      empathy_expression: 0.8,
      conflict_resolution: 0.75,
      group_dynamics_management: 0.7,
      consensus_building: 0.8
    ]

  @impl true
  def validate_state(%__MODULE__{} = state) do
    case state do
      %{active_listening: al, empathy_expression: ee, conflict_resolution: cr, group_dynamics_management: gdm, consensus_building: cb}
      when is_number(al) and al >= 0.0 and al <= 1.0 and
           is_number(ee) and ee >= 0.0 and ee <= 1.0 and
           is_number(cr) and cr >= 0.0 and cr <= 1.0 and
           is_number(gdm) and gdm >= 0.0 and gdm <= 1.0 and
           is_number(cb) and cb >= 0.0 and cb <= 1.0 ->
        :ok
      _ ->
        {:error, "Invalid collaborative communication state: all values must be numbers between 0.0 and 1.0"}
    end
  end

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_collaboration}) do
    # Successful collaboration enhances the effectiveness of collaborative communication by reinforcing trust and shared goals.
    %__MODULE__{
      state
      | active_listening: min(1.0, state.active_listening + 0.1),
        consensus_building: min(1.0, state.consensus_building + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :miscommunication}) do
    # Miscommunication reduces the effectiveness of communication and may require additional effort to rebuild clarity.
    %__MODULE__{
      state
      | empathy_expression: max(0.2, state.empathy_expression - 0.1),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution_success}) do
    # Successfully resolving conflicts improves trust and the ability to manage group dynamics in the future.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.15),
        group_dynamics_management: min(1.0, state.group_dynamics_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_dynamics_issue}) do
    # Issues in group dynamics can hinder collaborative efforts and require improved management strategies.
    %__MODULE__{
      state
      | group_dynamics_management: max(0.2, state.group_dynamics_management - 0.1),
        consensus_building: max(0.2, state.consensus_building - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(%__MODULE__{} = state) do
    active_listening = Map.get(state, :active_listening, 0.85)
    empathy_expression = Map.get(state, :empathy_expression, 0.8)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.75)
    _group_dynamics_management = Map.get(state, :group_dynamics_management, 0.7)
    consensus_building = Map.get(state, :consensus_building, 0.8)

    """
    Emphasize collaborative_communication by nurturing a culture of open and respectful dialogue.

    Specifically:
    - Prioritize active listening to understand and value each participant's perspective.
    - Cultivate empathy by acknowledging and responding to the emotions and needs of others.
    - Highlight shared objectives and work towards building consensus whenever possible.
    - Encourage contributions from all members to ensure diverse viewpoints are considered.
    - Facilitate a cooperative atmosphere that is conducive to constructive problem-solving.
    """
  end
end
