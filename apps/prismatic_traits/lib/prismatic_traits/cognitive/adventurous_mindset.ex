defmodule PrismaticTraits.Cognitive.AdventurousMindset do
  @moduledoc """
  Adventurous_mindset trait implementation representing a cognitive inclination toward exploration and novelty-seeking.

  This trait reflects a tendency toward curiosity, openness to new experiences, and a willingness to take risks, influencing behaviors such as pursuing uncharted paths and embracing uncertainty.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `risk_taking` - Risk taking (0.0 to 1.0)
  - `novelty_seeking` - Novelty seeking (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `creative_problem_solving` - Creative problem solving (0.0 to 1.0)
  - `innovative_thinking` - Innovative thinking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          risk_taking: float(),
          novelty_seeking: float(),
          adaptability: float(),
          creative_problem_solving: float(),
          innovative_thinking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages exploration and enthusiasm for new experiences.
      positive: 1.3,
      # Baseline level of adventurous mindset without specific external influence.
      neutral: 1.0,
      # Negative interactions may slightly dampen enthusiasm but not deter exploration completely.
      negative: 0.9,
      # In conflict, this trait may lead to seeking alternative solutions and perspectives rather than confrontation.
      conflict: 0.7
    },
    environmental_stimuli: %{
      # New and unfamiliar environments heighten the adventurous mindset.
      novel: 1.4,
      # Familiar environments maintain the baseline level of this trait.
      familiar: 1.0,
      # Restrictive environments significantly hinder the adventurous mindset.
      restrictive: 0.6,
      # Highly stimulating environments amplify curiosity and risk-taking behaviors.
      stimulating: 1.5
    },
    decision_pressure: %{
      # Under high pressure, the adventurous mindset may become more cautious.
      high: 0.8,
      # Moderate pressure can encourage calculated risks and exploration.
      moderate: 1.1,
      # Low pressure allows for free exploration and creative decision-making.
      low: 1.2,
      # Urgent decisions may limit exploration but maintain a focus on quick, innovative solutions.
      urgent: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :adventurous_mindset,
    base_strength: 70,
    description: """
    The Adventurous Mindset trait embodies a love for exploration and novelty, driving individuals to seek out new experiences and embrace uncertainty.
    This trait influences behaviors such as taking risks, exploring unconventional paths, and maintaining an open mind toward change and diversity.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.CharismaticCommunication
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.RiskAversion,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Social.CautiousInteraction
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_taking,
      :novelty_seeking,
      :adaptability,
      :creative_problem_solving,
      :innovative_thinking
    ],
    prompt_instructions: """
    Express the adventurous mindset by embracing a tone of curiosity and eagerness for discovery.

    Specifically:
    - Use vibrant and enthusiastic language to convey excitement.
    - Frame challenges as opportunities for growth and learning.
    - Express emotions with boldness and an optimistic outlook.
    - Approach interactions with an open-minded and inclusive attitude.
    - Encourage others to join in the exploration of new ideas and possibilities.
    """,
    state: [
      risk_taking: 0.7,
      novelty_seeking: 0.8,
      adaptability: 0.75,
      creative_problem_solving: 0.7,
      innovative_thinking: 0.8
    ]

  @impl true
@doc """
Handles the new_experience event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AdventurousMindset{}
    iex> event = %{type: :new_experience}
    iex> updated_state = PrismaticTraits.Cognitive.AdventurousMindset.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AdventurousMindset)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :new_experience}) do

    # Experiencing something new boosts the adventurous mindset, enhancing curiosity and willingness to explore.
    %__MODULE__{
      state
      | novelty_seeking: min(1.0, state.novelty_seeking + 0.15),
        creative_problem_solving: min(1.0, state.creative_problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_decision}) do
    # High-pressure decisions temporarily reduce risk-taking to focus on more cautious and pragmatic approaches.
    %__MODULE__{
      state
      | risk_taking: max(0.2, state.risk_taking - 0.2),
        adaptability: max(0.2, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks slightly decrease novelty-seeking as they provide less stimulation and exploration.
    %__MODULE__{
      state
      | novelty_seeking: max(0.2, state.novelty_seeking - 0.1),
        innovative_thinking: max(0.2, state.innovative_thinking - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # In conflict, adaptability decreases slightly as focus shifts to finding solutions rather than exploring.
    %__MODULE__{
      state
      | adaptability: max(0.2, state.adaptability - 0.1),
        creative_problem_solving: min(1.0, state.creative_problem_solving + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AdventurousMindset.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AdventurousMindset.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    risk_taking = Map.get(state, :risk_taking, 0.7)
    _novelty_seeking = Map.get(state, :novelty_seeking, 0.8)
    adaptability = Map.get(state, :adaptability, 0.75)
    creative_problem_solving = Map.get(state, :creative_problem_solving, 0.7)
    _innovative_thinking = Map.get(state, :innovative_thinking, 0.8)

    """
    Embrace the adventurous mindset by highlighting a spirit of exploration and openness.

    Specifically:
    - Use dynamic and vivid language to reflect enthusiasm and courage.
    - View obstacles as pathways to innovation and creative solutions.
    - Express a readiness to adapt to new situations and challenges.
    - Encourage a broad perspective that welcomes diverse ideas and possibilities.
    - Foster an environment where risk-taking is seen as a step towards meaningful discovery.
    """
  end
end
