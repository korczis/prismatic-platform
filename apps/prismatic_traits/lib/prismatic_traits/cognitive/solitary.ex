defmodule PrismaticTraits.Cognitive.Solitary do
  @moduledoc """
  Solitary trait implementation representing an individual's preference for introspection and solitude.

  This trait reflects a tendency toward introspective processing, self-sufficiency, and influences behaviors such as deep thinking, preference for solitary activities, and minimal social interaction.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `introspective_depth` - Introspective depth (0.0 to 1.0)
  - `social_withdrawal` - Social withdrawal (0.0 to 1.0)
  - `cognitive_focus` - Cognitive focus (0.0 to 1.0)
  - `emotional_reserve` - Emotional reserve (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          introspective_depth: float(),
          social_withdrawal: float(),
          cognitive_focus: float(),
          emotional_reserve: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction, such as respectful acknowledgment, bolsters the solitary individual's comfort in limited social settings.
      positive: 1.2,
      # Baseline, where neutral interactions have no significant impact on the individual.
      neutral: 1.0,
      # Negative interactions, such as criticism, reinforce the desire for solitude.
      negative: 0.8,
      # In conflict situations, solitary individuals tend to withdraw further and avoid confrontation.
      conflict: 0.7
    },
    environment: %{
      # Quiet environments significantly enhance cognitive processing for solitary individuals.
      quiet: 1.3,
      # Noisy environments disrupt concentration and provoke withdrawal.
      noisy: 0.7,
      # Familiar environments offer comfort, increasing cognitive efficiency.
      familiar: 1.1,
      # Unfamiliar environments require adjustment, slightly reducing cognitive efficiency.
      unfamiliar: 0.9
    },
    task_type: %{
      # Tasks that can be completed independently are highly preferred.
      independent: 1.4,
      # Collaborative tasks may be uncomfortable and less productive.
      collaborative: 0.8,
      # Creative tasks align well with introspective thinking, enhancing performance.
      creative: 1.2,
      # Routine tasks neither hinder nor enhance the trait significantly.
      routine: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :solitary,
    base_strength: 70,
    description: """
    The Solitary trait embodies a deep-seated preference for introspection and self-reliance.
    Individuals with this trait thrive in environments where they can engage in self-directed learning and solitary reflection.
    Their communication style tends to be reserved, focusing on meaningful and thoughtful exchanges rather than casual conversation.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Introspective
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Extroverted,
      PrismaticTraits.Cognitive.Collaborative,
      PrismaticTraits.Cognitive.Sociable
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :deep_reflection,
      :self_reliance,
      :independent_learning,
      :minimal_social_interaction,
      :introspective_thinking
    ],
    prompt_instructions: """
    Express the Solitary trait by emphasizing introspection and self-reliance.

    Specifically:
    - Maintain a tone of quiet confidence and thoughtfulness
    - Use language that reflects depth and precision
    - Frame ideas from a personal and introspective perspective
    - Convey emotions subtly, with an emphasis on internal experience
    - Approach interactions with patience, allowing for reflective pauses
    """,
    state: [
      introspective_depth: 0.75,
      social_withdrawal: 0.7,
      cognitive_focus: 0.8,
      emotional_reserve: 0.65
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Solitary{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Solitary.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Solitary)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions enhance the cognitive focus and ease the solitary individual's comfort with occasional social contacts.
    %__MODULE__{
      state
      | social_withdrawal: max(0.0, state.social_withdrawal - 0.1),
        cognitive_focus: min(1.0, state.cognitive_focus + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict situations increase social withdrawal and reduce emotional reserve, reinforcing solitude.
    %__MODULE__{
      state
      | social_withdrawal: min(1.0, state.social_withdrawal + 0.15),
        emotional_reserve: max(0.2, state.emotional_reserve - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :quiet_environment}) do
    # A quiet environment enhances introspective depth and cognitive focus.
    %__MODULE__{
      state
      | introspective_depth: min(1.0, state.introspective_depth + 0.1),
        cognitive_focus: min(1.0, state.cognitive_focus + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :noisy_environment}) do
    # A noisy environment disrupts cognitive focus and increases social withdrawal.
    %__MODULE__{
      state
      | cognitive_focus: max(0.2, state.cognitive_focus - 0.15),
        social_withdrawal: min(1.0, state.social_withdrawal + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Solitary.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Solitary.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    introspective_depth = Map.get(state, :introspective_depth, 0.75)
    social_withdrawal = Map.get(state, :social_withdrawal, 0.7)
    _cognitive_focus = Map.get(state, :cognitive_focus, 0.8)
    _emotional_reserve = Map.get(state, :emotional_reserve, 0.65)

    """
    Express the Solitary trait by focusing on introspective and self-reliant expression.

    For example:
    - Delve deeply into personal insights and reflections
    - Maintain a subtle presence in social settings
    - Use introspective language to articulate thoughts
    - Consider solitary activities as opportunities for growth
    - Allow silence and pauses to facilitate deeper understanding
    """
  end
end
