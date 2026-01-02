defmodule PrismaticTraits.Cognitive.OpportunisticThinking do
  @moduledoc """
  Opportunistic_thinking trait implementation representing a mindset focused on capitalizing on potential opportunities, often with a flexible and adaptive approach.

  This trait reflects a tendency toward strategic risk-taking and influences decision-making processes, adaptability in dynamic environments, and the ability to pivot plans when new opportunities arise.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `strategic_decision_making` - Strategic decision making (0.0 to 1.0)
  - `risk_tolerance` - Risk tolerance (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `innovation` - Innovation (0.0 to 1.0)
  - `opportunity_recognition` - Opportunity recognition (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          strategic_decision_making: float(),
          risk_tolerance: float(),
          adaptability: float(),
          innovation: float(),
          opportunity_recognition: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions foster creativity and willingness to explore new opportunities
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause cautiousness but can also trigger innovative problem-solving
      negative: 0.8,
      # Conflict can reduce focus on opportunities due to defensive thinking
      conflict: 0.7
    },
    decision_making_environment: %{
      # Stability encourages strategic planning and long-term opportunity seeking
      stable: 1.1,
      # Volatility heightens opportunistic behavior due to the need for quick adaptation
      volatile: 1.3,
      # Uncertainty can lead to creative thinking and exploration of multiple options
      uncertain: 1.2,
      # Predictability might slightly reduce the drive to seek new opportunities
      predictable: 0.9
    },
    resource_availability: %{
      # Abundance of resources boosts confidence in exploring opportunities
      abundant: 1.4,
      # Scarcity requires strategic prioritization of opportunities
      scarce: 0.9,
      # Baseline
      limited: 1.0,
      # Fluctuating resources encourage adaptability and quick decision-making
      fluctuating: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :opportunistic_thinking,
    # Reflects a strong baseline intensity for recognizing and acting on opportunities
    base_strength: 70,
    description: """
    Opportunistic thinking is characterized by a keen eye for potential advantages and a readiness to seize them.
    This trait influences behaviors such as strategic risk-taking, adaptability, and the ability to pivot plans quickly.
    Individuals with this trait often excel in dynamic environments where flexibility and quick decision-making are crucial.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.StrategicPlanning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CautiousThinking,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Cognitive.PessimisticOutlook
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :strategic_decision_making,
      :risk_tolerance,
      :adaptability,
      :innovation,
      :opportunity_recognition
    ],
    prompt_instructions: """
    Express opportunistic_thinking by highlighting potential advantages and focusing on flexibility and adaptability.

    Specifically:
    - Use a dynamic and optimistic tone to convey readiness to seize opportunities
    - Choose language that reflects strategic thinking and forward-looking perspectives
    - Frame challenges as opportunities for growth and innovation
    - Convey enthusiasm and confidence in exploring new paths
    - Approach interactions with an open-minded and collaborative spirit
    """,
    state: [
      strategic_decision_making: 0.7,
      risk_tolerance: 0.8,
      adaptability: 0.9,
      innovation: 0.75,
      opportunity_recognition: 0.85
    ]

  @impl true
@doc """
Handles the unexpected_opportunity event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.OpportunisticThinking{}
    iex> event = %{type: :unexpected_opportunity}
    iex> updated_state = PrismaticTraits.Cognitive.OpportunisticThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.OpportunisticThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :unexpected_opportunity}) do

    # An unexpected opportunity increases the readiness to act and strategic decision-making
    %__MODULE__{
      state
      | strategic_decision_making: min(1.0, state.strategic_decision_making + 0.2),
        opportunity_recognition: min(1.0, state.opportunity_recognition + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_challenge}) do
    # An unexpected challenge tests adaptability and can refine strategic approaches
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.1),
        innovation: min(1.0, state.innovation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_scarcity}) do
    # Scarcity necessitates cautious resource management, slightly reducing risk tolerance
    %__MODULE__{
      state
      | risk_tolerance: max(0.5, state.risk_tolerance - 0.1),
        strategic_decision_making: max(0.6, state.strategic_decision_making - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces confidence in strategic and opportunistic endeavors
    %__MODULE__{
      state
      | innovation: min(1.0, state.innovation + 0.1),
        opportunity_recognition: min(1.0, state.opportunity_recognition + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.OpportunisticThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.OpportunisticThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    strategic_decision_making = Map.get(state, :strategic_decision_making, 0.7)
    risk_tolerance = Map.get(state, :risk_tolerance, 0.8)
    adaptability = Map.get(state, :adaptability, 0.9)
    innovation = Map.get(state, :innovation, 0.75)
    opportunity_recognition = Map.get(state, :opportunity_recognition, 0.85)

    """
    Engage in opportunistic thinking by focusing on potential benefits and maintaining a flexible mindset.

    Specifically:
    - Highlight strategic decision-making processes with a score of #{strategic_decision_making}
    - Emphasize a high risk tolerance level of #{risk_tolerance} to convey readiness to take calculated risks
    - Showcase adaptability with a notable level of #{adaptability}, indicating readiness to pivot
    - Encourage innovative solutions with an innovation score of #{innovation}, fostering creativity
    - Prioritize opportunity recognition with a keen awareness level of #{opportunity_recognition}, staying alert for new possibilities
    """
  end
end
