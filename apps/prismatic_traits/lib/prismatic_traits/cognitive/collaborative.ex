defmodule PrismaticTraits.Cognitive.Collaborative do
  @moduledoc """
  Collaborative trait implementation representing a strong inclination towards working harmoniously with others to achieve common goals.

  This trait reflects a tendency toward cooperation, empathy, and effective communication. It influences how individuals engage in teamwork, resolve conflicts, and approach shared tasks.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `teamwork_efficacy` - Teamwork efficacy (0.0 to 1.0)
  - `conflict_resolution_skill` - Conflict resolution skill (0.0 to 1.0)
  - `empathetic_communication` - Empathetic communication (0.0 to 1.0)
  - `shared_decision_making` - Shared decision making (0.0 to 1.0)
  - `social_integration` - Social integration (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          teamwork_efficacy: float(),
          conflict_resolution_skill: float(),
          empathetic_communication: float(),
          shared_decision_making: float(),
          social_integration: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In a positive interaction, this trait enhances cooperation and idea sharing.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # In negative scenarios, collaboration may falter, leading to withdrawal.
      negative: 0.7,
      # During conflict, this trait may struggle, requiring conscious effort to maintain harmony.
      conflict: 0.6
    },
    task_complexity: %{
      # Simple tasks encourage collaboration through ease of shared understanding.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks might challenge collaboration due to varying perspectives.
      complex: 0.8,
      # Ambiguity can lead to miscommunication, reducing collaborative effectiveness.
      ambiguous: 0.75
    },
    group_dynamics: %{
      # A cohesive group enhances collaborative efforts and mutual support.
      cohesive: 1.4,
      # Baseline
      mixed: 1.0,
      # Division in a group can hinder collaboration, creating barriers.
      divided: 0.6,
      # Competitive dynamics can significantly reduce collaborative intentions.
      competitive: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :collaborative,
    base_strength: 70,
    description: """
    The Collaborative trait embodies a natural ability to work effectively with others, characterized by a strong focus on teamwork, empathy, and shared decision-making. Individuals with this trait excel in environments that require cooperation and are adept at navigating social dynamics to foster collective success.

    This trait influences behaviors such as active listening, conflict resolution, and empathetic communication, promoting a harmonious and inclusive atmosphere.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathetic,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Solitary,
      PrismaticTraits.Cognitive.Competitive,
      PrismaticTraits.Cognitive.Authoritative
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :teamwork_efficacy,
      :conflict_resolution_skill,
      :empathetic_communication,
      :shared_decision_making,
      :social_integration
    ],
    prompt_instructions: """
    Express the Collaborative trait by emphasizing the importance of unity and collective effort.

    Specifically:
    - Maintain a warm and inclusive tone that invites participation
    - Use language that highlights shared goals and mutual understanding
    - Frame interactions from a perspective of cooperation and collaboration
    - Express emotions that foster trust and openness
    - Approach interactions with a focus on building consensus and finding common ground
    """,
    state: [
      teamwork_efficacy: 0.75,
      conflict_resolution_skill: 0.7,
      empathetic_communication: 0.8,
      shared_decision_making: 0.85,
      social_integration: 0.9
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Collaborative{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Collaborative.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Collaborative)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions enhance the collaborative trait by reinforcing teamwork and empathy.
    %__MODULE__{
      state
      | teamwork_efficacy: min(1.0, state.teamwork_efficacy + 0.1),
        empathetic_communication: min(1.0, state.empathetic_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge collaboration, requiring increased effort to maintain harmony.
    %__MODULE__{
      state
      | conflict_resolution_skill: max(0.2, state.conflict_resolution_skill - 0.15),
        shared_decision_making: max(0.2, state.shared_decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Complex tasks may strain collaboration, as differing approaches and misunderstandings arise.
    %__MODULE__{
      state
      | teamwork_efficacy: max(0.2, state.teamwork_efficacy - 0.1),
        social_integration: max(0.2, state.social_integration - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :cohesive_group}) do
    # A cohesive group boosts collaborative engagement, enhancing overall effectiveness.
    %__MODULE__{
      state
      | social_integration: min(1.0, state.social_integration + 0.15),
        shared_decision_making: min(1.0, state.shared_decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Collaborative.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Collaborative.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    teamwork_efficacy = Map.get(state, :teamwork_efficacy, 0.75)
    empathetic_communication = Map.get(state, :empathetic_communication, 0.8)
    _social_integration = Map.get(state, :social_integration, 0.9)

    """
    Emphasize the Collaborative trait by focusing on fostering a united approach to problem-solving.

    Specifically:
    - Highlight the value of teamwork, especially in scenarios where it is most effective
    - Use empathetic language to ensure all voices are heard and valued
    - Encourage a balanced approach where the group's needs are prioritized
    - Cultivate an atmosphere of trust and open communication
    - Aim to build a consensus that reflects the collective input and perspective
    """
  end
end
