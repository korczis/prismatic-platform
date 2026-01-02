defmodule PrismaticTraits.Cognitive.CollaborativeThinking do
  @moduledoc """
  Collaborative_thinking trait implementation representing a deep-seated ability to engage in cooperative problem-solving and shared idea generation.

  This trait reflects a tendency toward open-mindedness, empathy, and adaptability, influencing behaviors such as active listening, consensus-building, and the propensity to integrate diverse perspectives.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `active_listening` - Active listening (0.0 to 1.0)
  - `empathy_expression` - Empathy expression (0.0 to 1.0)
  - `negotiation_skills` - Negotiation skills (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `idea_integration` - Idea integration (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          active_listening: float(),
          empathy_expression: float(),
          negotiation_skills: float(),
          conflict_resolution: float(),
          idea_integration: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the trait's cooperative nature, fostering a more collaborative environment.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may hinder collaboration, reducing the trait's effectiveness.
      negative: 0.8,
      # During conflict, the trait may struggle to assert its cooperative tendencies, leading to decreased collaboration.
      conflict: 0.6
    },
    team_dynamics: %{
      # A harmonious team boosts the collaborative thinking process, facilitating better outcomes.
      harmonious: 1.4,
      # Mixed dynamics offer some challenges but still allow for collaboration.
      mixed: 1.1,
      # Competitive dynamics can detract from collaborative efforts, causing a shift in focus.
      competitive: 0.75,
      # Dysfunctional teams significantly impair the trait's ability to function effectively.
      dysfunctional: 0.5
    },
    decision_making_process: %{
      # Consensus-based decisions amplify the trait's strength, utilizing input from all members.
      consensus_based: 1.5,
      # Hierarchical processes may limit the trait's expression, as input is less distributed.
      hierarchical: 0.9,
      # Spontaneous decisions maintain baseline effectiveness.
      spontaneous: 1.0,
      # Data-driven processes can support collaborative thinking by providing clear, objective information.
      data_driven: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :collaborative_thinking,
    # An appropriate value reflecting this trait's baseline intensity
    base_strength: 72,
    description: """
    Collaborative thinking represents the cognitive ability to work effectively within groups, promoting mutual understanding and shared goals.
    It influences behaviors such as active listening, adaptive communication, and integrative negotiation, allowing individuals to thrive in team settings.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.SelfReliance,
      PrismaticTraits.Cognitive.DogmaticThinking,
      PrismaticTraits.Cognitive.CompetitiveDrive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :active_listening,
      :empathy_expression,
      :negotiation_skills,
      :conflict_resolution,
      :idea_integration
    ],
    prompt_instructions: """
    Express collaborative thinking through inclusive and open-ended dialogue.

    Specifically:
    - Maintain a positive and encouraging tone
    - Use language that fosters inclusivity and respect
    - Present arguments from a collective viewpoint
    - Reflect empathy and understanding in emotional expression
    - Approach interactions with a focus on consensus and shared goals
    """,
    state: [
      active_listening: 0.85,
      empathy_expression: 0.9,
      negotiation_skills: 0.8,
      conflict_resolution: 0.75,
      idea_integration: 0.88
    ]

  @impl true
@doc """
Handles the positive_team_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CollaborativeThinking{}
    iex> event = %{type: :positive_team_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.CollaborativeThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CollaborativeThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_team_interaction}) do

    # Positive team interactions enhance active listening and empathy, facilitating better collaboration.
    %__MODULE__{
      state
      | active_listening: min(1.0, state.active_listening + 0.1),
        empathy_expression: min(1.0, state.empathy_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # Conflict scenarios can reduce the effectiveness of negotiation skills and conflict resolution.
    %__MODULE__{
      state
      | negotiation_skills: max(0.5, state.negotiation_skills - 0.2),
        conflict_resolution: max(0.5, state.conflict_resolution - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :successful_collaboration}) do
    # Successful collaborations reinforce idea integration and negotiation skills.
    %__MODULE__{
      state
      | idea_integration: min(1.0, state.idea_integration + 0.15),
        negotiation_skills: min(1.0, state.negotiation_skills + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CollaborativeThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CollaborativeThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    active_listening = Map.get(state, :active_listening, 0.8)
    empathy_expression = Map.get(state, :empathy_expression, 0.8)
    negotiation_skills = Map.get(state, :negotiation_skills, 0.7)

    """
    Demonstrate collaborative thinking by emphasizing active engagement and empathy.

    Specifically:
    - Actively listen to others with a focus score of #{active_listening}
    - Express empathy with a sensitivity level of #{empathy_expression}
    - Navigate negotiations with skill and adaptability, scoring #{negotiation_skills}
    - Encourage a collaborative atmosphere that values diverse perspectives
    """
  end
end
