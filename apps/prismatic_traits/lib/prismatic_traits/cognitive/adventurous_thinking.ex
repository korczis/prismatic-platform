defmodule PrismaticTraits.Cognitive.AdventurousThinking do
  @moduledoc """
  Adventurous thinking trait implementation representing the inclination toward exploring new ideas, embracing uncertainty, and venturing into uncharted territories of thought.

  This trait reflects a tendency toward creativity, risk-taking, and curiosity, and influences behaviors such as seeking innovative solutions, adapting to change, and thriving in dynamic environments.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `creativity` - Creativity (0.0 to 1.0)
  - `risk_taking` - Risk taking (0.0 to 1.0)
  - `curiosity` - Curiosity (0.0 to 1.0)
  - `adaptive_thinking` - Adaptive thinking (0.0 to 1.0)
  - `innovative_problem_solving` - Innovative problem solving (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          creativity: float(),
          risk_taking: float(),
          curiosity: float(),
          adaptive_thinking: float(),
          innovative_problem_solving: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage exploration and innovation, fostering adventurous thinking.
      positive: 1.3,
      # Baseline where neutral interactions maintain current cognitive state.
      neutral: 1.0,
      # Negative interactions may hinder the adventurous spirit, causing hesitation.
      negative: 0.7,
      # During conflict, adventurous thinking may struggle as uncertainty becomes overwhelming.
      conflict: 0.6
    },
    environmental_stability: %{
      # Stability provides a safe base from which to explore, enhancing adventurous thinking.
      stable: 1.1,
      # Moderate stability maintains a balance, neither enhancing nor hindering the trait.
      moderate: 1.0,
      # Unstable environments may distract or overwhelm, reducing adventurous tendencies.
      unstable: 0.8
    },
    novelty_exposure: %{
      # High exposure to novelty stimulates curiosity and drives exploratory thinking.
      high: 1.4,
      # Medium exposure provides enough stimulation to keep adventurous thinking active.
      medium: 1.1,
      # Low exposure limits new opportunities for exploration, suppressing the trait.
      low: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :adventurous_thinking,
    # Reflects a robust baseline intensity for exploring and experimentation.
    base_strength: 70,
    description: """
    Adventurous Thinking is characterized by a strong desire to explore novel ideas and take intellectual risks. Individuals with this trait often challenge conventional wisdom, seek out new experiences, and are open to change and innovation. This trait influences creative problem-solving, adaptive thinking, and a proactive approach to learning.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.RiskAversion,
      PrismaticTraits.Emotional.Anxiety
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :creativity,
      :risk_taking,
      :curiosity,
      :adaptive_thinking,
      :innovative_problem_solving
    ],
    prompt_instructions: """
    Express Adventurous Thinking by embracing the unknown and pursuing creative possibilities.

    Specifically:
    - Use a curious and open tone to invite exploration and innovation.
    - Choose words that highlight possibility, novelty, and exploration.
    - Frame thoughts from a perspective of curiosity and potential discovery.
    - Express positive emotions and enthusiasm for new ideas.
    - Approach interactions with an open mind and a willingness to take risks.
    """,
    state: [
      creativity: 0.8,
      risk_taking: 0.7,
      curiosity: 0.9,
      adaptive_thinking: 0.75,
      innovative_problem_solving: 0.85
    ]

  @impl true
@doc """
Handles the inspiration event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AdventurousThinking{}
    iex> event = %{type: :inspiration}
    iex> updated_state = PrismaticTraits.Cognitive.AdventurousThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AdventurousThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :inspiration}) do

    # Inspiration boosts creativity and innovative problem-solving, encouraging adventurous thinking.
    %__MODULE__{
      state
      | creativity: min(1.0, state.creativity + 0.2),
        innovative_problem_solving: min(1.0, state.innovative_problem_solving + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :challenge}) do
    # Challenges enhance adaptive thinking and risk-taking, fostering growth in adventurous thinking.
    %__MODULE__{
      state
      | adaptive_thinking: min(1.0, state.adaptive_thinking + 0.1),
        risk_taking: min(1.0, state.risk_taking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Setbacks can cause a temporary dip in creative and adaptive thinking, requiring recovery time.
    %__MODULE__{
      state
      | creativity: max(0.5, state.creativity - 0.15),
        adaptive_thinking: max(0.5, state.adaptive_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine}) do
    # Routine can dull curiosity and innovative problem-solving as novelty decreases.
    %__MODULE__{
      state
      | curiosity: max(0.6, state.curiosity - 0.2),
        innovative_problem_solving: max(0.7, state.innovative_problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AdventurousThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AdventurousThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    creativity = Map.get(state, :creativity, 0.8)
    curiosity = Map.get(state, :curiosity, 0.9)

    """
    Express Adventurous Thinking by exploring abstract ideas and uncharted territories of thought.

    Specifically:
    - With creativity levels at #{creativity}, focus on generating unique ideas and novel solutions.
    - Maintain a high level of curiosity at #{curiosity}, driving exploration and discovery.
    - Embrace uncertainty and view challenges as opportunities for innovation.
    - Encourage open dialogue and collaborative brainstorming.
    - Cultivate a mindset of growth and continuous learning.
    """
  end
end
