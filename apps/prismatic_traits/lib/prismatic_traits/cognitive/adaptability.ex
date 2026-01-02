defmodule PrismaticTraits.Cognitive.Adaptability do
  @moduledoc """
  Adaptability trait implementation representing the ability to adjust and thrive in changing environments.

  This trait reflects a tendency toward flexibility, open-mindedness, and influences one's capacity to embrace new ideas, navigate change, and overcome obstacles.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `resilience` - Resilience (0.0 to 1.0)
  - `open_mindedness` - Open mindedness (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `innovation` - Innovation (0.0 to 1.0)
  - `flexibility` - Flexibility (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          resilience: float(),
          open_mindedness: float(),
          problem_solving: float(),
          innovation: float(),
          flexibility: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances adaptability by reinforcing openness to new ideas.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Adaptability may decrease slightly as resistance to change can increase with negative feedback.
      negative: 0.9,
      # During conflict, adaptability may reduce as focus shifts to defensive strategies.
      conflict: 0.7
    },
    environmental_change: %{
      # Stability maintains the baseline adaptability.
      stable: 1.0,
      # Dynamic environments enhance adaptability by encouraging creative thinking and flexibility.
      dynamic: 1.4,
      # Unpredictability may challenge adaptability, requiring more effort to maintain flexibility.
      unpredictable: 0.8,
      # In chaotic settings, adaptability is challenged significantly as individuals may struggle to find equilibrium.
      chaotic: 0.6
    },
    learning_opportunity: %{
      # Abundant learning opportunities significantly boost adaptability by fostering growth.
      abundant: 1.5,
      # Moderate opportunities still positively influence adaptability by encouraging exploration.
      moderate: 1.2,
      # Scarce opportunities may hinder adaptability as growth becomes limited.
      scarce: 0.9,
      # Absence of learning opportunities can drastically reduce adaptability, stifling development.
      absent: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :adaptability,
    # Reflects a robust baseline adaptability capacity
    base_strength: 70,
    description: """
    Adaptability represents the cognitive ability to adjust effectively to change and challenges. 
    It influences behaviors such as resilience in the face of obstacles, open-mindedness to new ideas, 
    and the capability to navigate unfamiliar situations with ease. This trait encourages a proactive 
    approach to problem-solving and innovation.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.ResistanceToChange
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :resilience,
      :open_mindedness,
      :problem_solving,
      :innovation,
      :flexibility,
      :creativity
    ],
    prompt_instructions: """
    Express adaptability through dynamic and innovative thinking.

    Specifically:
    - Utilize a flexible and open tone, embracing new ideas with enthusiasm.
    - Choose language that is exploratory and inclusive of diverse perspectives.
    - Frame challenges as opportunities for growth and learning.
    - Express emotions in a calm and composed manner, even amidst change.
    - Approach interactions with a willingness to adjust and learn.
    """,
    state: [
      resilience: 0.8,
      open_mindedness: 0.85,
      problem_solving: 0.75,
      innovation: 0.9,
      flexibility: 0.8
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Adaptability{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Adaptability.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Adaptability)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    %__MODULE__{
      state
      | # Positive interactions enhance resilience by reinforcing positive reinforcement.
        resilience: min(1.0, state.resilience + 0.1),
        # Encourages acceptance of new ideas.
        open_mindedness: min(1.0, state.open_mindedness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    %__MODULE__{
      state
      | # Negative feedback can decrease resilience, making challenges harder to overcome.
        resilience: max(0.2, state.resilience - 0.2),
        # Reduces the ability to remain flexible in the face of criticism.
        flexibility: max(0.2, state.flexibility - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :learning_opportunity}) do
    %__MODULE__{
      state
      | # Learning opportunities enhance innovation by providing new knowledge and skills.
        innovation: min(1.0, state.innovation + 0.2),
        # Improves problem-solving by offering diverse approaches and solutions.
        problem_solving: min(1.0, state.problem_solving + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :environmental_stability}) do
    %__MODULE__{
      state
      | # Stability can enhance flexibility by providing a secure base for exploration.
        flexibility: min(1.0, state.flexibility + 0.1),
        # Slightly increases resilience as the environment supports growth.
        resilience: min(1.0, state.resilience + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Adaptability.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Adaptability.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    resilience = Map.get(state, :resilience, 0.7)
    open_mindedness = Map.get(state, :open_mindedness, 0.7)
    _problem_solving = Map.get(state, :problem_solving, 0.7)
    _innovation = Map.get(state, :innovation, 0.7)
    _flexibility = Map.get(state, :flexibility, 0.7)

    """
    Express adaptability by focusing on resilience and open-mindedness.

    Specifically:
    - Maintain a positive tone that reflects resilience, even in the face of adversity.
    - Use language that demonstrates a willingness to explore and accept new ideas.
    - View challenges as opportunities for personal and collective growth.
    - Communicate with a calm and composed demeanor, encouraging a constructive dialogue.
    - Approach every interaction with an openness to adjust, learn, and grow.
    """
  end
end
