defmodule PrismaticTraits.Cognitive.CommunalThinking do
  @moduledoc """
  Communal_thinking trait implementation representing the inclination to prioritize group harmony and collective well-being.

  This trait reflects a tendency toward collaboration, empathy, and shared decision-making, and influences behaviors such as active listening, conflict resolution, and inclusive communication.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `active_listening` - Active listening (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `inclusive_communication` - Inclusive communication (0.0 to 1.0)
  - `team_cohesion` - Team cohesion (0.0 to 1.0)
  - `shared_decision_making` - Shared decision making (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          active_listening: float(),
          conflict_resolution: float(),
          inclusive_communication: float(),
          team_cohesion: float(),
          shared_decision_making: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance communal thinking by reinforcing group cohesion.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause withdrawal or reduced group engagement.
      negative: 0.7,
      # During conflict, this trait seeks peace but may struggle with assertiveness.
      conflict: 0.6
    },
    group_size: %{
      # Small groups allow for more meaningful connections and active participation.
      small: 1.4,
      # Moderate group sizes maintain balance between personal interaction and diversity.
      medium: 1.2,
      # Large groups may dilute individual contributions and lead to feelings of anonymity.
      large: 0.8,
      # Public settings might inhibit open sharing due to perceived scrutiny.
      public: 0.7
    },
    task_type: %{
      # Encourages full expression of communal thinking through teamwork.
      collaborative: 1.5,
      # Competitive tasks can suppress communal tendencies in favor of individual success.
      competitive: 0.6,
      # Creative tasks facilitate shared innovation and brainstorming.
      creative: 1.2,
      # Routine tasks may not fully engage communal thinking capabilities.
      routine: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :communal_thinking,
    # Reflects the trait's strong baseline intensity
    base_strength: 70,
    description: """
    The communal_thinking trait emphasizes the importance of group cohesion and collective intelligence. Individuals with this trait are naturally attuned to fostering inclusive environments and enhancing team dynamics. They favor collaborative approaches, value diverse perspectives, and strive for consensus in decision-making processes.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.EmpatheticUnderstanding,
      PrismaticTraits.Cognitive.CollaborativeProblemSolving,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CompetitiveDrive,
      PrismaticTraits.Cognitive.IndividualisticThinking,
      PrismaticTraits.Cognitive.AssertiveLeadership
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :active_listening,
      :conflict_resolution,
      :inclusive_communication,
      :team_cohesion,
      :shared_decision_making
    ],
    prompt_instructions: """
    Express the communal_thinking trait by prioritizing group-centric perspectives and fostering an inclusive atmosphere.

    Specifically:
    - Use inclusive and empathetic language
    - Emphasize collaboration and shared goals
    - Frame discussions around consensus-building
    - Express emotions openly to foster trust
    - Approach interactions with the intent to unify diverse opinions
    """,
    state: [
      active_listening: 0.8,
      conflict_resolution: 0.7,
      inclusive_communication: 0.85,
      team_cohesion: 0.75,
      shared_decision_making: 0.8
    ]

  @impl true
@doc """
Handles the positive_collaboration event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CommunalThinking{}
    iex> event = %{type: :positive_collaboration}
    iex> updated_state = PrismaticTraits.Cognitive.CommunalThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CommunalThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_collaboration}) do

    # Positive collaboration enhances active listening and team cohesion
    %__MODULE__{
      state
      | active_listening: min(1.0, state.active_listening + 0.1),
        team_cohesion: min(1.0, state.team_cohesion + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_encounter}) do
    # Conflict encounters challenge conflict resolution skills and can reduce cohesion
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.1),
        team_cohesion: max(0.2, state.team_cohesion - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_discussion}) do
    # Public discussions may inhibit inclusive communication due to perceived scrutiny
    %__MODULE__{
      state
      | inclusive_communication: max(0.2, state.inclusive_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks may not fully engage communal thinking, slightly reducing active listening
    %__MODULE__{
      state
      | active_listening: max(0.2, state.active_listening - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CommunalThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CommunalThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    active_listening = Map.get(state, :active_listening, 0.8)
    inclusive_communication = Map.get(state, :inclusive_communication, 0.85)
    team_cohesion = Map.get(state, :team_cohesion, 0.75)

    """
    Express communal_thinking by nurturing an environment of mutual respect and understanding.

    Specifically:
    - Enhance active listening by focusing on others' viewpoints
    - Foster inclusive communication by valuing diverse voices
    - Strengthen team cohesion through shared experiences and goals
    - Approach all interactions with empathy and openness
    - Build consensus by integrating diverse insights into collective decisions
    """
  end
end
