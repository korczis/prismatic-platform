defmodule PrismaticTraits.Cognitive.AssertiveLeadership do
  @moduledoc """
  Assertive_leadership trait implementation representing a confident and proactive approach to leadership.

  This trait reflects a tendency toward decisive action, clear communication, and strategic decision-making, and influences leadership effectiveness and team dynamics.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `team_building` - Team building (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  - `communication_effectiveness` - Communication effectiveness (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          team_building: float(),
          conflict_resolution: float(),
          strategic_planning: float(),
          communication_effectiveness: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost confidence and reinforce assertive behavior.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly diminish confidence but not deter action.
      negative: 0.8,
      # Conflict challenges this trait, requiring careful navigation to maintain leadership.
      conflict: 0.7
    },
    decision_environment: %{
      # A supportive environment enhances assertive decision-making.
      supportive: 1.3,
      # In an ambiguous environment, assertiveness remains stable.
      ambiguous: 1.0,
      # Hostile environments require additional effort to maintain assertiveness.
      hostile: 0.6,
      # Collaborative settings amplify the effectiveness of assertive leadership.
      collaborative: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :assertive_leadership,
    # Reflects a strong baseline intensity for assertive leadership
    base_strength: 70,
    description: """
    Assertive Leadership represents a confident and decisive leadership style that prioritizes clear communication and strategic action. 
    This trait influences how leaders engage with their teams, make decisions, and navigate challenges, often fostering a dynamic and proactive work environment.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.InnovativeThinking,
      PrismaticTraits.Cognitive.StrategicVision,
      PrismaticTraits.Cognitive.ResilientMindset
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AvoidantDecisionMaking,
      PrismaticTraits.Cognitive.PassiveCommunication,
      PrismaticTraits.Cognitive.IndecisiveThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :team_building,
      :conflict_resolution,
      :strategic_planning,
      :communication_effectiveness
    ],
    prompt_instructions: """
    Express assertive leadership by being decisive, clear, and strategic.

    Specifically:
    - Maintain a confident and proactive tone
    - Use precise and impactful language
    - Approach situations with a strategic mindset
    - Exhibit emotional stability and resilience
    - Engage in direct and constructive interactions
    """,
    state: [
      decision_making: 0.8,
      team_building: 0.85,
      conflict_resolution: 0.75,
      strategic_planning: 0.9,
      communication_effectiveness: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AssertiveLeadership{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.AssertiveLeadership.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AssertiveLeadership)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Receiving positive feedback enhances assertive leadership by boosting confidence and reinforcing effective behaviors.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        team_building: min(1.0, state.team_building + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Constructive criticism challenges assertive leadership, prompting reassessment and adaptation.
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.1),
        communication_effectiveness: max(0.5, state.communication_effectiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Handling conflict situations tests assertive leadership, requiring balance between firmness and adaptability.
    %__MODULE__{
      state
      | conflict_resolution: max(0.6, state.conflict_resolution - 0.15),
        strategic_planning: max(0.7, state.strategic_planning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_success}) do
    # Successfully leading a team to achieve goals boosts leadership confidence and effectiveness.
    %__MODULE__{
      state
      | team_building: min(1.0, state.team_building + 0.15),
        strategic_planning: min(1.0, state.strategic_planning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AssertiveLeadership.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AssertiveLeadership.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.8)
    team_building = Map.get(state, :team_building, 0.85)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.75)
    _strategic_planning = Map.get(state, :strategic_planning, 0.9)
    communication_effectiveness = Map.get(state, :communication_effectiveness, 0.8)

    """
    Demonstrate assertive leadership by focusing on decisive action and effective communication.

    Specifically:
    - Make clear and confident decisions, leveraging your #{decision_making} level of decision-making skill
    - Foster team cohesion and cooperation, supported by your #{team_building} team-building abilities
    - Communicate with clarity and impact, drawing on your #{communication_effectiveness} communication effectiveness
    - Maintain a strategic outlook, guiding your team towards shared goals
    - Engage openly and constructively in all interactions
    """
  end
end
