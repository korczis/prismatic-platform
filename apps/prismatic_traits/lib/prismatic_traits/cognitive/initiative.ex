defmodule PrismaticTraits.Cognitive.Initiative do
  @moduledoc """
  Initiative trait implementation representing a proactive and forward-thinking cognitive approach.

  This trait reflects a tendency toward active engagement and influences decision-making, problem-solving, and leadership behaviors.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `proactive_thinking` - Proactive thinking (0.0 to 1.0)
  - `self_motivation` - Self motivation (0.0 to 1.0)
  - `leadership_tendency` - Leadership tendency (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          proactive_thinking: float(),
          self_motivation: float(),
          leadership_tendency: float(),
          adaptability: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction fuels the drive and willingness to take action and lead.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative scenarios, the trait shows resilience but may hesitate.
      negative: 0.8,
      # During conflict, initiative may be cautious, balancing action with consideration.
      conflict: 0.7
    },
    task_complexity: %{
      # Initiative thrives on simplicity, allowing quick action.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # In complex tasks, initiative is slightly dampened as strategic thinking is required.
      complex: 0.9,
      # Overwhelming tasks may lead to hesitation, reducing proactive behavior.
      overwhelming: 0.6
    },
    social_dynamics: %{
      # Collaborative environments boost initiative by encouraging shared goals.
      collaborative: 1.3,
      # Baseline
      hierarchical: 1.0,
      # In competitive settings, initiative focuses on strategic advantage.
      competitive: 0.9,
      # Isolation can stifle initiative, reducing motivation to act.
      isolated: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :initiative,
    # Reflects a strong tendency towards proactive behavior
    base_strength: 70,
    description: """
    The Initiative trait signifies a proactive mindset characterized by a readiness to take action and lead when necessary. 
    It influences behaviors such as decision-making, problem-solving, and leadership, encouraging individuals to engage actively with their environment.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Cognitive.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Apathy,
      PrismaticTraits.Cognitive.RiskAversion,
      PrismaticTraits.Cognitive.Passivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :leadership,
      :risk_taking,
      :active_engagement,
      :goal_setting
    ],
    prompt_instructions: """
    Express initiative through assertive and dynamic communication.

    Specifically:
    - Use a confident and engaging tone
    - Select action-oriented and forward-looking language
    - Frame perspectives around potential outcomes and benefits
    - Express enthusiasm and optimism about possibilities
    - Approach interactions with energy and a focus on collaboration
    """,
    state: [
      decision_making: 0.8,
      proactive_thinking: 0.75,
      self_motivation: 0.7,
      leadership_tendency: 0.85,
      adaptability: 0.6
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Initiative{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Initiative.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Initiative)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances the initiative trait, encouraging increased action-taking and leadership.
    %__MODULE__{
      state
      | self_motivation: min(1.0, state.self_motivation + 0.15),
        leadership_tendency: min(1.0, state.leadership_tendency + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress can lead to reduced proactive thinking and adaptability, requiring more focus to maintain initiative.
    %__MODULE__{
      state
      | proactive_thinking: max(0.2, state.proactive_thinking - 0.2),
        adaptability: max(0.2, state.adaptability - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_challenge}) do
    # New challenges often invigorate initiative, boosting decision-making and proactive responses.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.2),
        proactive_thinking: min(1.0, state.proactive_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :lack_of_progress}) do
    # A lack of progress can dampen self-motivation and decision-making, requiring renewed focus to re-engage.
    %__MODULE__{
      state
      | self_motivation: max(0.2, state.self_motivation - 0.2),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Initiative.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Initiative.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.7)
    proactive_thinking = Map.get(state, :proactive_thinking, 0.6)
    _self_motivation = Map.get(state, :self_motivation, 0.7)

    """
    Express initiative by focusing on active decision-making and forward-thinking.

    Specifically:
    - Approach scenarios with a decisive mindset, emphasizing outcomes and actions
    - Encourage innovative thinking and proactive problem-solving
    - Highlight leadership qualities by guiding discussions towards productive ends
    - Maintain an optimistic outlook, fostering a collaborative and energetic environment
    - Use language that inspires and motivates others to act
    """
  end
end
