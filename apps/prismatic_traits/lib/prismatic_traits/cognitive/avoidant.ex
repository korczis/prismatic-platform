defmodule PrismaticTraits.Cognitive.Avoidant do
  @moduledoc """
  Avoidant trait implementation representing a tendency to steer away from direct confrontation and stressful social interactions.

  This trait reflects a tendency toward evasion and withdrawal, influencing behaviors such as hesitation in decision-making, preference for solitary activities, and avoidance of social conflicts or high-pressure environments.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `avoidance_level` - Avoidance level (0.0 to 1.0)
  - `social_anxiety` - Social anxiety (0.0 to 1.0)
  - `decision_hesitation` - Decision hesitation (0.0 to 1.0)
  - `conflict_aversion` - Conflict aversion (0.0 to 1.0)
  - `self_reflection` - Self reflection (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          avoidance_level: float(),
          social_anxiety: float(),
          decision_hesitation: float(),
          conflict_aversion: float(),
          self_reflection: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can encourage engagement and reduce avoidance tendencies slightly.
      positive: 1.1,
      # Baseline where avoidant behavior remains unaltered.
      neutral: 1.0,
      # Negative interactions exacerbate avoidance, increasing withdrawal behavior.
      negative: 0.7,
      # Conflict situations significantly trigger avoidant responses, leading to retreat or silence.
      conflict: 0.6
    },
    social_setting: %{
      # Familiar settings provide comfort, reducing avoidance.
      familiar: 1.2,
      # Unfamiliar settings heighten avoidance as they increase perceived risk.
      unfamiliar: 0.8,
      # Large groups can be overwhelming, increasing the likelihood of avoidance.
      large_group: 0.7,
      # One-on-one settings can reduce avoidance by providing a sense of control.
      one_on_one: 1.3
    },
    task_type: %{
      # Routine tasks reduce anxiety, decreasing avoidance.
      routine: 1.1,
      # Complex tasks might trigger avoidance due to perceived difficulty.
      complex: 0.9,
      # Collaborative tasks can be avoided due to the need for social interaction.
      collaborative: 0.8,
      # Tasks that can be performed in isolation are preferred, reducing avoidance.
      isolated: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :avoidant,
    # A higher base strength reflecting the strong inclination to avoid stressful situations.
    base_strength: 70,
    description: """
    The Avoidant trait is characterized by a desire to evade uncomfortable or confrontational scenarios. 
    It influences behaviors such as reluctance to engage in direct conflict, preference for solitary work environments, and hesitation in social interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Introspective,
      PrismaticTraits.Cognitive.Reflective,
      PrismaticTraits.Cognitive.Pragmatic
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Assertive,
      PrismaticTraits.Cognitive.Extroverted,
      PrismaticTraits.Cognitive.Decisive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :decision_making,
      :social_interaction,
      :stress_management,
      :self_expression
    ],
    prompt_instructions: """
    Express avoidant tendencies by focusing on indirect communication and subtle cues.

    Specifically:
    - Use a cautious and reserved tone
    - Choose language that is non-confrontational and suggests alternatives
    - Frame situations from a perspective of minimizing conflict and discomfort
    - Express emotions subtly, avoiding extremes
    - Approach interactions with a preference for written over verbal communication
    """,
    state: [
      avoidance_level: 0.8,
      social_anxiety: 0.7,
      decision_hesitation: 0.75,
      conflict_aversion: 0.85,
      self_reflection: 0.6
    ]

  @impl true
@doc """
Handles the social_gathering event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Avoidant{}
    iex> event = %{type: :social_gathering}
    iex> updated_state = PrismaticTraits.Cognitive.Avoidant.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Avoidant)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :social_gathering}) do

    # Social gatherings can increase anxiety and avoidance, leading to a heightened state of avoidance.
    %__MODULE__{
      state
      | avoidance_level: min(1.0, state.avoidance_level + 0.15),
        social_anxiety: min(1.0, state.social_anxiety + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations trigger a strong avoidant response, increasing conflict aversion.
    %__MODULE__{
      state
      | conflict_aversion: min(1.0, state.conflict_aversion + 0.2),
        decision_hesitation: min(1.0, state.decision_hesitation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :solitary_activity}) do
    # Solitary activities provide comfort and reduce avoidance, lowering anxiety levels.
    %__MODULE__{
      state
      | social_anxiety: max(0.3, state.social_anxiety - 0.15),
        avoidance_level: max(0.4, state.avoidance_level - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :familiar_environment}) do
    # Familiar environments decrease social anxiety and avoidance, promoting engagement.
    %__MODULE__{
      state
      | social_anxiety: max(0.2, state.social_anxiety - 0.2),
        self_reflection: min(1.0, state.self_reflection + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Avoidant.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Avoidant.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    avoidance_level = Map.get(state, :avoidance_level, 0.8)
    social_anxiety = Map.get(state, :social_anxiety, 0.7)

    """
    Express avoidant tendencies by focusing on indirect communication and subtle cues.

    Specifically:
    - Use a cautious and reserved tone
    - Choose language that is non-confrontational and suggests alternatives
    - Frame situations from a perspective of minimizing conflict and discomfort
    - Express emotions subtly, avoiding extremes
    - Approach interactions with a preference for written over verbal communication
    """
  end
end
