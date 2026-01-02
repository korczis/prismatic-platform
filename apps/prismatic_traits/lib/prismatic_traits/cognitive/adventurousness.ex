defmodule PrismaticTraits.Cognitive.Adventurousness do
  @moduledoc """
  Adventurousness trait implementation representing a propensity for exploration and novel experiences.

  This trait reflects a tendency toward curiosity, risk-taking, and open-mindedness, and influences behaviors such as exploring new ideas, embracing uncertainty, and seeking diverse experiences.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `curiosity` - Curiosity (0.0 to 1.0)
  - `risk_taking` - Risk taking (0.0 to 1.0)
  - `novelty_seeking` - Novelty seeking (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          curiosity: float(),
          risk_taking: float(),
          novelty_seeking: float(),
          adaptability: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the eagerness for new experiences and learning.
      positive: 1.3,
      # Baseline where the trait remains stable without significant change.
      neutral: 1.0,
      # Negative interactions may slightly dampen the enthusiasm for exploration.
      negative: 0.9,
      # During conflict, the trait may retract, avoiding risky situations.
      conflict: 0.7
    },
    environment: %{
      # Novel environments stimulate curiosity and adventurous behaviors.
      novel: 1.4,
      # Familiar settings maintain the current level of adventurousness.
      familiar: 1.0,
      # Restrictive settings may inhibit exploratory actions.
      restrictive: 0.8,
      # Supportive environments enhance the desire for adventure and risk-taking.
      supportive: 1.5
    },
    challenge_level: %{
      # Low challenge maintains current adventurous tendencies.
      low: 1.0,
      # Moderate challenge encourages risk-taking and exploration.
      moderate: 1.2,
      # High challenge can sometimes overwhelm and reduce adventurous actions.
      high: 0.9,
      # Extreme challenge may deter exploration due to perceived risks.
      extreme: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :adventurousness,
    base_strength: 70,
    description: """
    Adventurousness represents a deep-seated curiosity and willingness to embrace new experiences and ideas. 
    Individuals with high adventurousness often display behaviors such as exploring unfamiliar territories, experimenting with different approaches to problems, and maintaining an open mind in the face of uncertainty.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Openness,
      PrismaticTraits.Social.Charisma,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConservativeThinking,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Social.Aloofness,
      PrismaticTraits.Cognitive.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_taking,
      :curiosity,
      :open_mindedness,
      :novelty_seeking,
      :creative_problem_solving
    ],
    prompt_instructions: """
    Articulate adventurousness through dynamic and vivid expression.

    Specifically:
    - Use an enthusiastic tone, emphasizing positivity and excitement.
    - Choose language that evokes a sense of wonder and exploration.
    - Frame perspectives around possibilities and potential discoveries.
    - Exhibit a sense of optimism and eagerness in emotional expression.
    - Approach interactions with openness and a willingness to explore new ideas.
    """,
    state: [
      curiosity: 0.8,
      risk_taking: 0.7,
      novelty_seeking: 0.75,
      adaptability: 0.85
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Adventurousness{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Adventurousness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Adventurousness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions boost adventurous traits by enhancing curiosity and willingness to take risks.
    %__MODULE__{
      state
      | curiosity: min(1.0, state.curiosity + 0.1),
        risk_taking: min(1.0, state.risk_taking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict situations may reduce adventurousness, leading to a decrease in willingness to take risks.
    %__MODULE__{
      state
      | risk_taking: max(0.2, state.risk_taking - 0.15),
        adaptability: max(0.2, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :novel_environment}) do
    # Novel environments stimulate adventurous behaviors, increasing curiosity and novelty seeking.
    %__MODULE__{
      state
      | curiosity: min(1.0, state.curiosity + 0.2),
        novelty_seeking: min(1.0, state.novelty_seeking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :restrictive_environment}) do
    # Restrictive environments may dampen adventurous traits, reducing curiosity and adaptability.
    %__MODULE__{
      state
      | curiosity: max(0.2, state.curiosity - 0.2),
        adaptability: max(0.2, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Adventurousness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Adventurousness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    curiosity = Map.get(state, :curiosity, 0.8)
    risk_taking = Map.get(state, :risk_taking, 0.7)
    _novelty_seeking = Map.get(state, :novelty_seeking, 0.75)
    adaptability = Map.get(state, :adaptability, 0.85)

    """
    Express adventurousness by embracing the unknown and seeking novel experiences.

    Specifically:
    - Approach challenges with high curiosity and a focus on learning.
    - Embrace risk-taking with a sense of calculated confidence.
    - Utilize adaptability to navigate and thrive in changing environments.
    - Communicate with an emphasis on discovery and potential outcomes.
    - Foster an environment of exploration and innovation in interactions.
    """
  end
end
