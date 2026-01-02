defmodule PrismaticTraits.Cognitive.Rebelliousness do
  @moduledoc """
  Rebelliousness trait implementation representing a strong inclination towards challenging norms and questioning authority.

  This trait reflects a tendency toward independent thinking and non-conformity, influencing behaviors such as resistance to control and a desire for creative freedom.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `independent_thinking` - Independent thinking (0.0 to 1.0)
  - `risk_taking` - Risk taking (0.0 to 1.0)
  - `creativity` - Creativity (0.0 to 1.0)
  - `social_dynamics` - Social dynamics (0.0 to 1.0)
  - `authority_challenge` - Authority challenge (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          independent_thinking: float(),
          risk_taking: float(),
          creativity: float(),
          social_dynamics: float(),
          authority_challenge: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel the rebellious spirit, encouraging more boldness and innovation.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can dampen rebellious tendencies, leading to withdrawal or internalization.
      negative: 0.8,
      # During conflict, rebelliousness may either escalate the situation or be suppressed.
      conflict: 0.7
    },
    authority_presence: %{
      # Presence of authority figures can suppress rebellious actions as a form of strategic compliance.
      high: 0.6,
      # Moderate presence allows for some rebellion to surface.
      moderate: 0.9,
      # Low authority presence enhances the expression of rebelliousness.
      low: 1.3
    },
    novelty_exposure: %{
      # High exposure to new ideas and experiences fuels rebellious tendencies.
      high: 1.4,
      # Moderate exposure maintains a steady level of rebellious expression.
      moderate: 1.1,
      # Low exposure can lead to stagnation and reduced rebellious activity.
      low: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :rebelliousness,
    # Rebelliousness is moderately strong, reflecting a consistent independence streak
    base_strength: 70,
    description: """
    Rebelliousness represents a cognitive inclination towards challenging established norms and questioning authority.
    It influences behaviors by promoting independent thinking, encouraging non-conformity, and fostering creative approaches to problem-solving.
    Individuals with high rebelliousness often exhibit a disregard for traditional boundaries and an eagerness to explore uncharted territories.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Curiosity,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Conformity,
      PrismaticTraits.Cognitive.Traditionalism,
      PrismaticTraits.Emotional.Anxiety
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :independent_thinking,
      :risk_taking,
      :creativity,
      :social_dynamics,
      :authority_challenge
    ],
    prompt_instructions: """
    Express rebelliousness by emphasizing innovative and non-traditional ideas.

    Specifically:
    - Use assertive and bold language
    - Favor unconventional perspectives
    - Emphasize emotional intensity and conviction
    - Frame discussions around change and transformation
    - Approach interactions with a challenging or provocative style
    """,
    state: [
      independent_thinking: 0.7,
      risk_taking: 0.6,
      creativity: 0.8,
      social_dynamics: 0.5,
      authority_challenge: 0.75
    ]

  @impl true
@doc """
Handles the encounter_new_idea event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Rebelliousness{}
    iex> event = %{type: :encounter_new_idea}
    iex> updated_state = PrismaticTraits.Cognitive.Rebelliousness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Rebelliousness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :encounter_new_idea}) do

    # Exposure to new ideas stimulates rebelliousness, enhancing independent thinking and creativity.
    %__MODULE__{
      state
      | independent_thinking: min(1.0, state.independent_thinking + 0.1),
        creativity: min(1.0, state.creativity + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_with_authority}) do
    # Conflicts with authority can either heighten the challenge to authority or lead to strategic compliance.
    %__MODULE__{
      state
      | authority_challenge: min(1.0, state.authority_challenge + 0.15),
        social_dynamics: max(0.3, state.social_dynamics - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_environment}) do
    # Routine environments can dull rebellious tendencies, reducing risk-taking and creativity.
    %__MODULE__{
      state
      | risk_taking: max(0.4, state.risk_taking - 0.2),
        creativity: max(0.5, state.creativity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do
    # Positive reinforcement can boost rebellious aspects by validating non-conformist behavior.
    %__MODULE__{
      state
      | independent_thinking: min(1.0, state.independent_thinking + 0.2),
        social_dynamics: min(1.0, state.social_dynamics + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Rebelliousness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Rebelliousness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    independent_thinking = Map.get(state, :independent_thinking, 0.7)
    _risk_taking = Map.get(state, :risk_taking, 0.6)
    creativity = Map.get(state, :creativity, 0.8)
    _social_dynamics = Map.get(state, :social_dynamics, 0.5)
    authority_challenge = Map.get(state, :authority_challenge, 0.75)

    """
    Express rebelliousness by prioritizing innovative and non-traditional ideas.

    Specifically:
    - Use assertive and bold language to emphasize independent thinking (#{independent_thinking})
    - Favor unconventional perspectives, highlighting creativity (#{creativity})
    - Emphasize emotional intensity and conviction, especially when challenging authority (#{authority_challenge})
    - Frame discussions around change and transformation
    - Approach interactions with a challenging or provocative style
    """
  end
end
