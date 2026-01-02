defmodule PrismaticTraits.Cognitive.CollectiveThinking do
  @moduledoc """
  Collective_thinking trait implementation representing the ability to synthesize and evaluate information collaboratively.

  This trait reflects a tendency toward group-oriented problem solving, consensus-building, and influences collaborative decision-making and idea generation.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `group_decision_making` - Group decision making (0.0 to 1.0)
  - `consensus_building` - Consensus building (0.0 to 1.0)
  - `idea_synthesis` - Idea synthesis (0.0 to 1.0)
  - `perspective_sharing` - Perspective sharing (0.0 to 1.0)
  - `collaborative_problem_solving` - Collaborative problem solving (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          group_decision_making: float(),
          consensus_building: float(),
          idea_synthesis: float(),
          perspective_sharing: float(),
          collaborative_problem_solving: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances group synergy and idea generation.
      positive: 1.2,
      # Baseline context where group dynamics are neither enhanced nor hindered.
      neutral: 1.0,
      # Negative interactions diminish collective coherence and hinder decision-making.
      negative: 0.8,
      # During conflict, this trait struggles to maintain group unity and consensus.
      conflict: 0.7
    },
    decision_environment: %{
      # A structured environment aids in organizing collective thoughts.
      structured: 1.1,
      # Chaos disrupts the ability to think collectively and reach consensus.
      chaotic: 0.6,
      # Competitive settings reduce cooperative problem-solving.
      competitive: 0.75,
      # Collaborative environments enhance collective thinking capabilities.
      collaborative: 1.3
    },
    group_size: %{
      # Smaller groups facilitate easier consensus and idea sharing.
      small: 1.1,
      # Baseline for optimal group size fostering collective thinking.
      medium: 1.0,
      # Large groups may struggle with coordination and unified thinking.
      large: 0.9,
      # Diversity in group composition enhances perspective taking and idea synthesis.
      diverse: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :collective_thinking,
    # Reflects a strong baseline intensity for collaborative cognition
    base_strength: 70,
    description: """
    The collective_thinking trait embodies the capacity to engage in integrative and cooperative cognitive processes within a group setting. It encourages behaviors such as consensus-building, shared decision-making, and the synthesis of diverse perspectives. Individuals with strong collective_thinking skills often excel in team environments, valuing collaboration and the pooling of group knowledge.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Individualism,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Authoritarianism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :group_decision_making,
      :consensus_building,
      :idea_synthesis,
      :perspective_sharing,
      :collaborative_problem_solving
    ],
    prompt_instructions: """
    Express collective_thinking by emphasizing the synergy and shared insights of group dynamics.

    Specifically:
    - Adopt a cooperative and inclusive tone, welcoming diverse inputs.
    - Use language that highlights connection and mutual understanding.
    - Frame ideas in the context of shared objectives and collective benefits.
    - Communicate with empathy and openness to foster positive group environments.
    - Approach interactions with a focus on building consensus and unity.
    """,
    state: [
      group_decision_making: 0.75,
      consensus_building: 0.8,
      idea_synthesis: 0.7,
      perspective_sharing: 0.85,
      collaborative_problem_solving: 0.8
    ]

  @impl true
@doc """
Handles the positive_group_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CollectiveThinking{}
    iex> event = %{type: :positive_group_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.CollectiveThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CollectiveThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_group_interaction}) do

    # Positive group interactions enhance consensus-building and idea sharing.
    %__MODULE__{
      state
      | consensus_building: min(1.0, state.consensus_building + 0.1),
        perspective_sharing: min(1.0, state.perspective_sharing + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # Conflict scenarios reduce group coherence and collective decision-making ability.
    %__MODULE__{
      state
      | group_decision_making: max(0.2, state.group_decision_making - 0.15),
        collaborative_problem_solving: max(0.2, state.collaborative_problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :diverse_ideas_exposure}) do
    # Exposure to diverse ideas enhances idea synthesis and perspective sharing.
    %__MODULE__{
      state
      | idea_synthesis: min(1.0, state.idea_synthesis + 0.15),
        perspective_sharing: min(1.0, state.perspective_sharing + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :competitive_environment}) do
    # Competitive environments hinder consensus-building and collaborative processes.
    %__MODULE__{
      state
      | consensus_building: max(0.2, state.consensus_building - 0.2),
        collaborative_problem_solving: max(0.2, state.collaborative_problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CollectiveThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CollectiveThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    group_decision_making = Map.get(state, :group_decision_making, 0.75)
    consensus_building = Map.get(state, :consensus_building, 0.8)
    _idea_synthesis = Map.get(state, :idea_synthesis, 0.7)
    perspective_sharing = Map.get(state, :perspective_sharing, 0.85)
    _collaborative_problem_solving = Map.get(state, :collaborative_problem_solving, 0.8)

    """
    Express collective_thinking by synthesizing diverse perspectives into coherent group strategies.

    Specifically:
    - Foster a collaborative atmosphere with a tone that supports group unity and understanding.
    - Highlight shared goals and mutual benefits to enhance group decision-making.
    - Leverage language that values diverse insights and encourages open dialogue.
    - Frame discussions with a consensus-building approach, prioritizing group cohesion.
    - Maintain a perspective that emphasizes empathy and inclusivity during interactions.
    """
  end
end
