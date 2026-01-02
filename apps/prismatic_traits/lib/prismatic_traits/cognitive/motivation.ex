defmodule PrismaticTraits.Cognitive.Motivation do
  @moduledoc """
  Motivation trait implementation representing an individual's drive and determination to achieve goals.

  This trait reflects a tendency toward goal-oriented behavior and influences persistence, initiative, and resilience in the face of challenges.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `goal_setting` - Goal setting (0.0 to 1.0)
  - `task_completion` - Task completion (0.0 to 1.0)
  - `resilience` - Resilience (0.0 to 1.0)
  - `initiative` - Initiative (0.0 to 1.0)
  - `energy_levels` - Energy levels (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          goal_setting: float(),
          task_completion: float(),
          resilience: float(),
          initiative: float(),
          energy_levels: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive encouragement boosts motivation significantly, enhancing drive and enthusiasm.
      positive: 1.3,
      # Baseline where motivation remains steady without external influence.
      neutral: 1.0,
      # Negative feedback slightly diminishes motivation, requiring more self-driven effort.
      negative: 0.9,
      # Conflict can hinder motivation, as energy is diverted to resolving disputes rather than pursuing goals.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks can boost motivation through quick wins and reinforcement.
      simple: 1.1,
      # Baseline for tasks that match typical challenge levels.
      moderate: 1.0,
      # Highly complex tasks may reduce motivation due to perceived difficulty.
      complex: 0.8,
      # Overwhelming tasks can significantly drain motivation as they feel insurmountable.
      overwhelming: 0.6
    },
    emotional_state: %{
      # Optimism enhances motivation, as a positive outlook fuels determination.
      optimistic: 1.4,
      # A balanced emotional state keeps motivation steady.
      balanced: 1.0,
      # Anxiety can undermine motivation by introducing doubt and hesitation.
      anxious: 0.85,
      # Depression considerably lowers motivation, making goal pursuit challenging.
      depressed: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :motivation,
    # A strong baseline reflecting a naturally high level of drive and determination.
    base_strength: 70,
    description: """
    Motivation represents the internal drive that propels individuals to pursue and achieve their goals. It influences how persistently and enthusiastically one approaches tasks, and it affects resilience in overcoming obstacles. Individuals with high motivation tend to initiate actions, sustain effort, and demonstrate perseverance.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Optimism,
      PrismaticTraits.Behavioral.Initiative
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Apathy,
      PrismaticTraits.Emotional.Pessimism,
      PrismaticTraits.Cognitive.Lethargy,
      PrismaticTraits.Behavioral.Indifference
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :task_completion,
      :resilience,
      :initiative,
      :energy_levels,
      :perseverance
    ],
    prompt_instructions: """
    Express motivation by demonstrating a proactive and goal-focused mindset.

    Specifically:
    - Use assertive and positive language to convey determination
    - Emphasize words that imply action and progress
    - Frame discussions in terms of potential achievements and milestones
    - Express emotions with enthusiasm and vigor
    - Approach interactions with an encouraging and supportive demeanor
    """,
    state: [
      goal_setting: 0.85,
      task_completion: 0.8,
      resilience: 0.75,
      initiative: 0.9,
      energy_levels: 0.8
    ]

  @impl true
@doc """
Handles the goal_achievement event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Motivation{}
    iex> event = %{type: :goal_achievement}
    iex> updated_state = PrismaticTraits.Cognitive.Motivation.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Motivation)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :goal_achievement}) do

    # Achieving a goal boosts motivation by reinforcing the individual's capability and success.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        task_completion: min(1.0, state.task_completion + 0.1),
        energy_levels: min(1.0, state.energy_levels + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback_encounter}) do
    # Experiencing a setback can decrease motivation temporarily as it challenges the individual's progress.
    %__MODULE__{
      state
      | resilience: max(0.5, state.resilience - 0.15),
        energy_levels: max(0.6, state.energy_levels - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback enhances motivation by validating efforts and boosting morale.
    %__MODULE__{
      state
      | initiative: min(1.0, state.initiative + 0.1),
        energy_levels: min(1.0, state.energy_levels + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may diminish motivation, leading to self-doubt and hesitation.
    %__MODULE__{
      state
      | initiative: max(0.5, state.initiative - 0.1),
        resilience: max(0.5, state.resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Motivation.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Motivation.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    goal_setting = Map.get(state, :goal_setting, 0.85)
    energy_levels = Map.get(state, :energy_levels, 0.8)

    """
    Demonstrate motivation through a focus on achieving goals and maintaining high energy levels.

    Specifically:
    - Highlight your capacity to set and pursue ambitious goals
    - Maintain a positive and energetic disposition, regardless of challenges
    - Use language that reflects confidence and determination
    - Engage with tasks actively and with a clear sense of purpose
    - Reinforce your commitment to overcoming obstacles
    """
  end
end
