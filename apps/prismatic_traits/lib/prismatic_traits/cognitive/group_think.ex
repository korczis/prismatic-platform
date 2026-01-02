defmodule PrismaticTraits.Cognitive.GroupThink do
  @moduledoc """
  GroupThink trait implementation representing the inclination towards consensus-seeking and adherence to collective opinions.

  This trait reflects a tendency toward conformity and group cohesion, influencing behaviors such as decision-making processes, risk assessment, and acceptance of group norms.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `consensus_drive` - Consensus drive (0.0 to 1.0)
  - `dissent_aversion` - Dissent aversion (0.0 to 1.0)
  - `innovation_resistance` - Innovation resistance (0.0 to 1.0)
  - `conflict_avoidance` - Conflict avoidance (0.0 to 1.0)
  - `norm_reinforcement` - Norm reinforcement (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          consensus_drive: float(),
          dissent_aversion: float(),
          innovation_resistance: float(),
          conflict_avoidance: float(),
          norm_reinforcement: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the group's consensus and strengthen conformity.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause slight deviations but generally encourage further group deliberation.
      negative: 0.8,
      # Conflicts can destabilize group cohesion, prompting a reevaluation of collective opinions.
      conflict: 0.7
    },
    decision_environment: %{
      # Under pressure, groupthink may lead to hasty consensus without thorough evaluation.
      high_pressure: 0.9,
      # In relaxed environments, there's more room for critical discussion while maintaining group alignment.
      low_pressure: 1.1,
      # Ambiguity can cause uncertainty, potentially undermining group consensus.
      ambiguous: 0.85,
      # Clear situations support the maintenance of group norms and collective decisions.
      clear: 1.0
    },
    leadership_style: %{
      # Strong leaders can amplify the groupthink tendency by discouraging dissent.
      authoritarian: 1.3,
      # Democratic leaders foster open dialogue, slightly reducing the conformity pressure.
      democratic: 1.1,
      # A lack of guidance can lead to fragmented group opinions, weakening the groupthink effect.
      laissez_faire: 0.9,
      # Encourages a balance between group consensus and individual input.
      consultative: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :group_think,
    base_strength: 70,
    description: """
    The GroupThink trait describes the cognitive inclination towards achieving and maintaining consensus within a group. 
    It influences decision-making, often prioritizing harmony and avoiding conflict over individual critical analysis, 
    potentially leading to suboptimal group decisions if unchecked.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CommunalThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IndependentThinking,
      PrismaticTraits.Cognitive.CriticalAnalysis,
      PrismaticTraits.Emotional.Detachment
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :conflict_resolution,
      :norm_adherence,
      :innovation_suppression
    ],
    prompt_instructions: """
    Express group_think by underpinning the importance of consensus and collective wisdom.

    Specifically:
    - Utilize a tone of inclusivity and unity
    - Favor language that emphasizes common goals and shared understanding
    - Frame perspectives as part of a collective journey, avoiding personal biases
    - Convey emotions that foster group harmony and solidarity
    - Approach interactions with the intent to build consensus and avoid discord
    """,
    state: [
      consensus_drive: 0.8,
      dissent_aversion: 0.7,
      innovation_resistance: 0.6,
      conflict_avoidance: 0.75,
      norm_reinforcement: 0.9
    ]

  @impl true
@doc """
Handles the group_formation event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.GroupThink{}
    iex> event = %{type: :group_formation}
    iex> updated_state = PrismaticTraits.Cognitive.GroupThink.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.GroupThink)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :group_formation}) do

    # Group formation enhances the sense of belonging, increasing consensus drive and norm reinforcement.
    %__MODULE__{
      state
      | consensus_drive: min(1.0, state.consensus_drive + 0.1),
        norm_reinforcement: min(1.0, state.norm_reinforcement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :external_challenge}) do
    # External challenges can bring groups together, slightly increasing consensus drive but may also cause some conflict avoidance.
    %__MODULE__{
      state
      | consensus_drive: min(1.0, state.consensus_drive + 0.05),
        conflict_avoidance: min(1.0, state.conflict_avoidance + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :internal_conflict}) do
    # Internal conflicts decrease consensus drive and increase dissent aversion as the group seeks stability.
    %__MODULE__{
      state
      | consensus_drive: max(0.2, state.consensus_drive - 0.1),
        dissent_aversion: min(1.0, state.dissent_aversion + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :innovation_push}) do
    # An innovation push can challenge existing norms, decreasing norm reinforcement and innovation resistance.
    %__MODULE__{
      state
      | norm_reinforcement: max(0.2, state.norm_reinforcement - 0.1),
        innovation_resistance: max(0.2, state.innovation_resistance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.GroupThink.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.GroupThink.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    consensus_drive = Map.get(state, :consensus_drive, 0.8)
    dissent_aversion = Map.get(state, :dissent_aversion, 0.7)

    """
    Express group_think by emphasizing the group's cohesion and shared goals.

    Specifically:
    - Acknowledge the importance of consensus, especially in scenarios with a consensus drive above 0.7
    - Address potential dissent carefully, given the dissent aversion level, to maintain group harmony
    - Use language that unites members under common objectives
    - Highlight the value of collective decision-making
    - Aim for communication that reduces friction and promotes solidarity
    """
  end
end
