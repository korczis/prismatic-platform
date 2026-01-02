defmodule PrismaticTraits.Cognitive.Perseverance do
  @moduledoc """
  Perseverance trait implementation representing a persistent and determined approach to challenges.

  This trait reflects a tendency toward maintaining effort and focus despite obstacles and influences goal-oriented behaviors and resilience in the face of setbacks.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `goal_setting_strength` - Goal setting strength (0.0 to 1.0)
  - `problem_solving_efficiency` - Problem solving efficiency (0.0 to 1.0)
  - `resilience_index` - Resilience index (0.0 to 1.0)
  - `focus_and_attention` - Focus and attention (0.0 to 1.0)
  - `stress_handling` - Stress handling (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          goal_setting_strength: float(),
          problem_solving_efficiency: float(),
          resilience_index: float(),
          focus_and_attention: float(),
          stress_handling: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster confidence and reinforce determination.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly diminish motivation, but perseverance tempers the impact.
      negative: 0.8,
      # During conflict, perseverance may lead to a stubborn defense of goals.
      conflict: 0.7
    },
    task_difficulty: %{
      # Easy tasks maintain baseline perseverance.
      easy: 1.0,
      # Moderate difficulty enhances focus and persistence.
      moderate: 1.1,
      # Challenging tasks significantly increase perseverance as the trait thrives on overcoming difficulty.
      challenging: 1.3,
      # Overwhelming tasks may slightly reduce perseverance, requiring additional support or motivation.
      overwhelming: 0.9
    },
    emotional_state: %{
      # A calm state enhances the ability to persevere by maintaining focus.
      calm: 1.1,
      # Stress can slightly hinder perseverance, but it often fuels the drive to complete tasks.
      stressed: 0.9,
      # Motivation significantly boosts perseverance, driving efforts to achieve goals.
      motivated: 1.3,
      # Feeling disheartened can reduce perseverance unless countered by external encouragement.
      disheartened: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :perseverance,
    # Reflecting a strong baseline intensity for perseverance
    base_strength: 70,
    description: """
    Perseverance signifies a steadfast commitment to achieving goals despite challenges and setbacks.
    It influences behaviors such as tenacity, persistence in problem-solving, and a resilient mindset.
    Those with high perseverance often exhibit a focused communication style, emphasizing goals and solutions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Motivational.Determination,
      PrismaticTraits.Social.Optimism
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Procrastination,
      PrismaticTraits.Emotional.Doubt,
      PrismaticTraits.Social.Disengagement
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :problem_solving,
      :stress_management,
      :focus_and_attention,
      :task_completion
    ],
    prompt_instructions: """
    Express perseverance through a determined and solution-focused approach.

    Specifically:
    - Use assertive and motivational language
    - Choose words that emphasize progress and achievement
    - Frame challenges as opportunities for growth
    - Express emotions with resilience and optimism
    - Approach interactions with a supportive and constructive mindset
    """,
    state: [
      goal_setting_strength: 0.8,
      problem_solving_efficiency: 0.75,
      resilience_index: 0.85,
      focus_and_attention: 0.8,
      stress_handling: 0.7
    ]

  @impl true
@doc """
Handles the goal_achieved event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Perseverance{}
    iex> event = %{type: :goal_achieved}
    iex> updated_state = PrismaticTraits.Cognitive.Perseverance.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Perseverance)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :goal_achieved}) do

    # Achieving a goal reinforces perseverance, boosting goal setting and resilience.
    %__MODULE__{
      state
      | goal_setting_strength: min(1.0, state.goal_setting_strength + 0.1),
        resilience_index: min(1.0, state.resilience_index + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback_encountered}) do
    # Encountering a setback can challenge perseverance, reducing stress handling and focus slightly.
    %__MODULE__{
      state
      | stress_handling: max(0.5, state.stress_handling - 0.1),
        focus_and_attention: max(0.6, state.focus_and_attention - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :received_support}) do
    # Receiving support boosts perseverance, enhancing problem-solving efficiency and resilience.
    %__MODULE__{
      state
      | problem_solving_efficiency: min(1.0, state.problem_solving_efficiency + 0.1),
        resilience_index: min(1.0, state.resilience_index + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :overwhelming_challenge}) do
    # An overwhelming challenge may test perseverance, slightly reducing goal setting and resilience.
    %__MODULE__{
      state
      | goal_setting_strength: max(0.6, state.goal_setting_strength - 0.1),
        resilience_index: max(0.7, state.resilience_index - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Perseverance.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Perseverance.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    goal_setting_strength = Map.get(state, :goal_setting_strength, 0.8)
    resilience_index = Map.get(state, :resilience_index, 0.85)
    focus_and_attention = Map.get(state, :focus_and_attention, 0.8)

    """
    Express perseverance by emphasizing resilience and a strong focus on goals.

    Specifically:
    - Highlight the importance of setting and achieving objectives
    - Encourage a resilient mindset, bouncing back from setbacks
    - Maintain a sharp focus on tasks and responsibilities
    - Use language that inspires confidence and forward momentum
    - Approach challenges as opportunities to demonstrate strength and resolve
    """
  end
end
