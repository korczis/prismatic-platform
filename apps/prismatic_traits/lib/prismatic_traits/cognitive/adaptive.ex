defmodule PrismaticTraits.Cognitive.Adaptive do
  @moduledoc """
  Adaptive trait implementation representing the capacity to adjust thoughts and actions to new information and environments.

  This trait reflects a tendency toward flexibility and open-mindedness and influences one's ability to cope with change and uncertainty.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `flexibility` - Flexibility (0.0 to 1.0)
  - `open_mindedness` - Open mindedness (0.0 to 1.0)
  - `resilience_to_change` - Resilience to change (0.0 to 1.0)
  - `learning_agility` - Learning agility (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          flexibility: float(),
          open_mindedness: float(),
          resilience_to_change: float(),
          learning_agility: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance adaptability by reinforcing open-mindedness.
      positive: 1.2,
      # Baseline, representing typical adaptability without external influence.
      neutral: 1.0,
      # Negative interactions may hinder adaptability by introducing resistance to change.
      negative: 0.8,
      # During conflict, adaptability may decrease due to increased stress and defensive behaviors.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks allow for easier adaptation and quick adjustment.
      simple: 1.1,
      # Baseline adaptability for moderately complex tasks.
      moderate: 1.0,
      # Complex tasks may slightly reduce adaptability as they require more effort.
      complex: 0.9,
      # Chaotic tasks can significantly reduce adaptability due to overwhelming complexity.
      chaotic: 0.6
    },
    environmental_change: %{
      # Baseline adaptability in stable environments.
      stable: 1.0,
      # Evolving environments enhance adaptability by encouraging adjustment and learning.
      evolving: 1.2,
      # Volatile environments may challenge adaptability due to unpredictability.
      volatile: 0.8,
      # Disruptive environments can severely test adaptability, often requiring significant effort to adjust.
      disruptive: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :adaptive,
    # Reflects a strong baseline intensity for adaptability.
    base_strength: 70,
    description: """
    The adaptive trait represents the ability to adjust to new situations, learn from experiences, and remain flexible in thought processes.
    It influences behaviors such as open-mindedness, resilience in the face of change, and the propensity to embrace new perspectives.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.FlexibleThinking,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Cognitive.ConcreteThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :flexibility,
      :open_mindedness,
      :resilience_to_change,
      :learning_agility
    ],
    prompt_instructions: """
    Express adaptability by embracing change and flexibility.

    Specifically:
    - Use a calm and open-minded tone
    - Choose words that convey flexibility and openness
    - Frame situations as opportunities for growth
    - Encourage an optimistic view on change
    - Approach interactions with a willingness to adjust and learn
    """,
    state: [
      flexibility: 0.8,
      open_mindedness: 0.75,
      resilience_to_change: 0.7,
      learning_agility: 0.85
    ]

  @impl true
@doc """
Handles the learn_new_info event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Adaptive{}
    iex> event = %{type: :learn_new_info}
    iex> updated_state = PrismaticTraits.Cognitive.Adaptive.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Adaptive)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :learn_new_info}) do

    # Learning new information enhances adaptability by increasing flexibility and open-mindedness.
    %__MODULE__{
      state
      | flexibility: min(1.0, state.flexibility + 0.1),
        open_mindedness: min(1.0, state.open_mindedness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encounter_resistance}) do
    # Encountering resistance can reduce adaptability by challenging one's resilience and flexibility.
    %__MODULE__{
      state
      | resilience_to_change: max(0.2, state.resilience_to_change - 0.15),
        flexibility: max(0.2, state.flexibility - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :face_complex_task}) do
    # Facing complex tasks may slightly decrease adaptability as it requires more effort to adjust.
    %__MODULE__{
      state
      | learning_agility: max(0.3, state.learning_agility - 0.1),
        flexibility: max(0.3, state.flexibility - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Adaptive.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Adaptive.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    flexibility = Map.get(state, :flexibility, 0.8)
    open_mindedness = Map.get(state, :open_mindedness, 0.75)

    """
    Express adaptability by focusing on flexible and open-minded perspectives.

    Specifically:
    - Adapt your approach based on new insights and information
    - Maintain a flexible attitude towards challenges
    - Foster an environment that promotes learning and growth
    - Use language that reflects openness and receptivity to new ideas
    - Balance optimism with realistic assessments of change
    """
  end
end
