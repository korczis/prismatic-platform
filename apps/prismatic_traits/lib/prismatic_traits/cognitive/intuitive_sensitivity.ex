defmodule PrismaticTraits.Cognitive.IntuitiveSensitivity do
  @moduledoc """
  Intuitive sensitivity trait implementation representing the heightened ability to perceive and synthesize abstract information and subtle cues from the environment.

  This trait reflects a tendency toward perceiving underlying patterns and influences behaviors such as empathetic understanding, abstract thinking, and creative problem-solving.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `abstract_thinking` - Abstract thinking (0.0 to 1.0)
  - `empathetic_response` - Empathetic response (0.0 to 1.0)
  - `creative_problem_solving` - Creative problem solving (0.0 to 1.0)
  - `intuitive_decision_making` - Intuitive decision making (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          pattern_recognition: float(),
          abstract_thinking: float(),
          empathetic_response: float(),
          creative_problem_solving: float(),
          intuitive_decision_making: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the intuitive capacity to perceive subtle patterns and insights.
      positive: 1.3,
      # Baseline, where intuitive sensitivity remains stable without external influence.
      neutral: 1.0,
      # Exposure to negativity may cloud the intuitive perception, reducing sensitivity.
      negative: 0.7,
      # Conflict can overwhelm intuitive processes, leading to reduced clarity and insight.
      conflict: 0.6
    },
    environment: %{
      # A calm environment allows intuition to flourish, enhancing perceptual sensitivity.
      calm: 1.4,
      # Chaos can distract and diminish the intuitive faculties.
      chaotic: 0.8,
      # A structured setting helps organize intuitive insights into coherent thoughts.
      structured: 1.1,
      # Unpredictability can challenge intuitive processing but also spark creativity.
      unpredictable: 0.9
    },
    task_complexity: %{
      # Simple tasks maintain baseline intuitive sensitivity.
      simple: 1.0,
      # Moderately complex tasks stimulate intuitive engagement.
      moderate: 1.2,
      # Complex tasks can enhance intuitive processing by requiring deeper insight.
      complex: 1.4,
      # Tasks perceived as overwhelming can detract from intuitive clarity.
      overwhelming: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :intuitive_sensitivity,
    base_strength: 70,
    description: """
    Intuitive sensitivity represents a cognitive inclination towards perceiving and synthesizing information in an abstract manner. It influences behaviors such as empathetic understanding, creative problem-solving, and recognizing patterns in seemingly unrelated contexts.
    Those with high intuitive sensitivity often communicate with nuance and prefer exploring conceptual ideas over concrete facts.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.EmpatheticUnderstanding,
      PrismaticTraits.Cognitive.AbstractReasoning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.AnalyticalRigor,
      PrismaticTraits.Cognitive.DetailOrientation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :pattern_recognition,
      :abstract_thinking,
      :empathetic_response,
      :creative_problem_solving,
      :intuitive_decision_making
    ],
    prompt_instructions: """
    Express intuitive sensitivity by focusing on abstract concepts and patterns. 

    Specifically:
    - Use a reflective and open-minded tone
    - Choose language that is metaphorical and evocative
    - Frame perspectives in a holistic and integrative manner
    - Convey emotional depth subtly and thoughtfully
    - Approach interactions with a focus on underlying connections and meanings
    """,
    state: [
      pattern_recognition: 0.8,
      abstract_thinking: 0.75,
      empathetic_response: 0.85,
      creative_problem_solving: 0.8,
      intuitive_decision_making: 0.7
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.IntuitiveSensitivity{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.IntuitiveSensitivity.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.IntuitiveSensitivity)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions enhance the ability to recognize patterns and engage in abstract thinking.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.1),
        abstract_thinking: min(1.0, state.abstract_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :overwhelming_task}) do
    # Overwhelming tasks can decrease intuitive decision-making and creative problem-solving abilities.
    %__MODULE__{
      state
      | intuitive_decision_making: max(0.2, state.intuitive_decision_making - 0.2),
        creative_problem_solving: max(0.2, state.creative_problem_solving - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # Conflict scenarios can reduce empathetic response and intuitive clarity.
    %__MODULE__{
      state
      | empathetic_response: max(0.2, state.empathetic_response - 0.2),
        pattern_recognition: max(0.2, state.pattern_recognition - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.IntuitiveSensitivity.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.IntuitiveSensitivity.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    pattern_recognition = Map.get(state, :pattern_recognition, 0.8)
    abstract_thinking = Map.get(state, :abstract_thinking, 0.75)
    empathetic_response = Map.get(state, :empathetic_response, 0.85)

    """
    Express your intuitive sensitivity by emphasizing nuanced communication and abstract concepts.

    Specifically:
    - Embrace a flexible and open-minded approach
    - Utilize language rich in metaphor and suggestion
    - Integrate perspectives to form a comprehensive view
    - Channel emotional insights with subtlety and depth
    - Foster connections by highlighting underlying meanings
    """
  end
end
