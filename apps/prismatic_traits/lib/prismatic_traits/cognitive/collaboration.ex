defmodule PrismaticTraits.Cognitive.Collaboration do
  @moduledoc """
  Collaboration trait implementation representing the ability to work effectively and harmoniously with others toward a common goal.

  This trait reflects a tendency toward teamwork, openness to others' ideas, and a focus on collective success. It influences behaviors such as communication, relationship building, and conflict resolution.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `teamwork_efficiency` - Teamwork efficiency (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `relationship_building` - Relationship building (0.0 to 1.0)
  - `communication_clarity` - Communication clarity (0.0 to 1.0)
  - `shared_goal_focus` - Shared goal focus (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          teamwork_efficiency: float(),
          conflict_resolution: float(),
          relationship_building: float(),
          communication_clarity: float(),
          shared_goal_focus: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction, such as constructive feedback or encouragement, enhances collaborative efforts.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions, like criticism without support, can hinder collaboration.
      negative: 0.8,
      # During conflict, collaboration might suffer as focus shifts to resolving issues rather than teamwork.
      conflict: 0.7
    },
    team_dynamics: %{
      # In a cohesive team, collaboration flourishes as trust and understanding are high.
      cohesive: 1.3,
      # Baseline
      mixed: 1.0,
      # Competitive dynamics may reduce collaborative efforts in favor of individual achievements.
      competitive: 0.9,
      # In fragmented teams, collaboration is challenging due to lack of unity and communication.
      fragmented: 0.6
    },
    project_phase: %{
      # Early stages require high collaboration to set objectives and roles.
      initiation: 1.1,
      # Baseline
      development: 1.0,
      # In crisis, collaboration might decrease as stress levels rise and focus narrows.
      crisis: 0.75,
      # As a project nears completion, collaboration may shift towards finalizing tasks.
      completion: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :collaboration,
    base_strength: 70,
    description: """
    The collaboration trait represents an individual's propensity to engage in cooperative efforts with others. It encourages open communication, active listening, and a shared vision to achieve common goals. This trait influences behaviors such as empathy, adaptability, and effective teamwork.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Communication,
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.Innovation
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Independence,
      PrismaticTraits.Cognitive.Authoritarianism,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.Competitiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :teamwork_efficiency,
      :conflict_resolution,
      :relationship_building,
      :communication_clarity,
      :shared_goal_focus
    ],
    prompt_instructions: """
    Express collaboration through supportive and inclusive language, emphasizing collective success.

    Specifically:
    - Use an encouraging and optimistic tone
    - Choose words that promote unity and teamwork
    - Frame discussions around shared goals and mutual benefits
    - Express empathy and understanding towards others' perspectives
    - Approach interactions with a willingness to compromise and adapt
    """,
    state: [
      teamwork_efficiency: 0.8,
      conflict_resolution: 0.7,
      relationship_building: 0.75,
      communication_clarity: 0.8,
      shared_goal_focus: 0.85
    ]

  @impl true
@doc """
Handles the positive_feedback_received event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Collaboration{}
    iex> event = %{type: :positive_feedback_received}
    iex> updated_state = PrismaticTraits.Cognitive.Collaboration.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Collaboration)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback_received}) do

    # Receiving positive feedback boosts the collaboration trait by reinforcing teamwork and communication.
    %__MODULE__{
      state
      | teamwork_efficiency: min(1.0, state.teamwork_efficiency + 0.1),
        communication_clarity: min(1.0, state.communication_clarity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_encountered}) do
    # Encountering conflict can temporarily reduce collaborative efficiency as focus shifts to conflict resolution.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        relationship_building: max(0.2, state.relationship_building - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :successful_team_project}) do
    # Successfully completing a team project enhances collaboration by reinforcing positive team dynamics.
    %__MODULE__{
      state
      | teamwork_efficiency: min(1.0, state.teamwork_efficiency + 0.15),
        shared_goal_focus: min(1.0, state.shared_goal_focus + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :communication_breakdown}) do
    # A communication breakdown can decrease the clarity and effectiveness of collaboration efforts.
    %__MODULE__{
      state
      | communication_clarity: max(0.2, state.communication_clarity - 0.2),
        teamwork_efficiency: max(0.2, state.teamwork_efficiency - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Collaboration.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Collaboration.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    teamwork_efficiency = Map.get(state, :teamwork_efficiency, 0.8)
    communication_clarity = Map.get(state, :communication_clarity, 0.8)

    """
    Express collaboration by fostering a positive and inclusive environment.

    Specifically:
    - Highlight the importance of teamwork efficiency: Promote cooperative strategies and streamline collective efforts.
    - Enhance communication clarity: Ensure messages are clear, concise, and understood by all parties.
    - Encourage open dialogue and active listening
    - Foster a culture of mutual respect and shared accountability
    - Adapt to diverse perspectives and integrate them into the team's objectives
    """
  end
end
