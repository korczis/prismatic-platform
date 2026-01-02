defmodule PrismaticTraits.Cognitive.Adaptable do
  @moduledoc """
  Adaptable trait implementation representing the cognitive flexibility and openness to change.

  This trait reflects a tendency toward dynamic thinking and influences behaviors such as problem-solving, decision-making, and collaborative interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `cognitive_flexibility` - Cognitive flexibility (0.0 to 1.0)
  - `openness_to_change` - Openness to change (0.0 to 1.0)
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  - `collaborative_approach` - Collaborative approach (0.0 to 1.0)
  - `innovative_thinking` - Innovative thinking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          cognitive_flexibility: float(),
          openness_to_change: float(),
          emotional_resilience: float(),
          collaborative_approach: float(),
          innovative_thinking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, this trait thrives, encouraging open-mindedness and receptiveness to new ideas.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, adaptability decreases, leading to potential rigidity in thought.
      negative: 0.8,
      # During conflict, adaptability might diminish significantly, causing a defensive stance.
      conflict: 0.7
    },
    environmental_change: %{
      # In stable environments, adaptability remains at its baseline.
      stable: 1.0,
      # Moderate changes enhance adaptability, stimulating innovation and flexible thinking.
      moderate_change: 1.3,
      # Drastic changes might initially hinder adaptability due to overwhelmed cognitive resources.
      drastic_change: 0.9,
      # Unpredictable environments can challenge adaptability, requiring resilience.
      unpredictable: 0.75
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :adaptable,
    base_strength: 68,
    description: """
    The adaptable trait represents an individual's capacity for flexible thinking and openness to change. 
    It influences an individual’s ability to shift perspectives, embrace new ideas, and adjust to varying circumstances effectively.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Social.Collaborative
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Unyielding,
      PrismaticTraits.Social.Isolation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :decision_making,
      :perspective_shifting,
      :innovation_capacity,
      :collaboration_ability
    ],
    prompt_instructions: """
    Express adaptability by showcasing cognitive flexibility and responsiveness to change.

    Specifically:
    - Utilize an open and exploratory tone
    - Employ inclusive and varied language
    - Frame discussions from multiple angles and viewpoints
    - Express emotions that reflect openness and curiosity
    - Approach interactions with a willingness to adjust and collaborate
    """,
    state: [
      cognitive_flexibility: 0.8,
      openness_to_change: 0.75,
      emotional_resilience: 0.7,
      collaborative_approach: 0.85,
      innovative_thinking: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Adaptable{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Adaptable.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Adaptable)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances adaptability, encouraging openness and flexible thinking.
    %__MODULE__{
      state
      | cognitive_flexibility: min(1.0, state.cognitive_flexibility + 0.1),
        collaborative_approach: min(1.0, state.collaborative_approach + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may cause a slight decrease in adaptability, leading to potential cognitive rigidity.
    %__MODULE__{
      state
      | cognitive_flexibility: max(0.5, state.cognitive_flexibility - 0.1),
        emotional_resilience: max(0.5, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :environmental_shift}) do
    # Sudden environmental shifts may challenge adaptability but can also stimulate innovative thinking.
    %__MODULE__{
      state
      | innovative_thinking: min(1.0, state.innovative_thinking + 0.15),
        openness_to_change: max(0.5, state.openness_to_change - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations might reduce adaptability, making it harder to maintain a collaborative approach.
    %__MODULE__{
      state
      | collaborative_approach: max(0.5, state.collaborative_approach - 0.15),
        emotional_resilience: max(0.4, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Adaptable.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Adaptable.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    cognitive_flexibility = Map.get(state, :cognitive_flexibility, 0.8)
    openness_to_change = Map.get(state, :openness_to_change, 0.75)

    """
    Express adaptability by focusing on your ability to think flexibly and embrace new ideas.

    Specifically:
    - Maintain an exploratory and open-minded tone
    - Use diverse and inclusive language to reflect cognitive flexibility
    - Present arguments from various perspectives to emphasize openness to change
    - Cultivate a dialogue that encourages adjustments and collaboration
    - Highlight the importance of emotional resilience in adapting to changes
    """
  end
end
