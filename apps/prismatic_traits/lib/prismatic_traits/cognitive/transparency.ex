defmodule PrismaticTraits.Cognitive.Transparency do
  @moduledoc """
  Transparency trait implementation representing the inherent openness and clarity in thought and communication.

  This trait reflects a tendency toward openness, honesty, and clarity, influencing how individuals process information, communicate ideas, and engage with others.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `open_communication` - Open communication (0.0 to 1.0)
  - `clarity_of_thought` - Clarity of thought (0.0 to 1.0)
  - `honesty_in_interactions` - Honesty in interactions (0.0 to 1.0)
  - `avoidance_of_ambiguity` - Avoidance of ambiguity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          open_communication: float(),
          clarity_of_thought: float(),
          honesty_in_interactions: float(),
          avoidance_of_ambiguity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction bolsters the trait's natural inclination towards openness
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Under negative interactions, transparency might be reduced to protect oneself
      negative: 0.8,
      # In conflict situations, this trait may diminish as individuals may become guarded
      conflict: 0.7
    },
    environmental_stress: %{
      # Low stress enhances the ability to maintain transparency
      low: 1.3,
      # Baseline
      moderate: 1.0,
      # High stress levels can hinder openness and clarity
      high: 0.6
    },
    familiarity_level: %{
      # Familiar environments or people encourage transparency
      high: 1.4,
      # Baseline
      medium: 1.0,
      # Unfamiliarity can lead to reduced transparency due to uncertainty
      low: 0.75
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :transparency,
    # Reflects a strong baseline intensity for openness
    base_strength: 70,
    description: """
    Transparency in cognition embodies a clear and open communication style, where thoughts are shared honestly and openly. 
    This trait influences behaviors such as forthrightness in discussions, a preference for clarity in communication, 
    and a tendency to avoid ambiguity and concealment in interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Secrecy,
      PrismaticTraits.Cognitive.Skepticism,
      PrismaticTraits.Cognitive.Defensiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :open_communication,
      :clarity_of_thought,
      :honesty_in_interactions,
      :avoidance_of_ambiguity,
      :receptivity_to_feedback,
      :trust_building
    ],
    prompt_instructions: """
    Express transparency through direct and honest communication.

    Specifically:
    - Utilize clear and straightforward language
    - Maintain a tone of openness and receptivity
    - Frame perspectives with an emphasis on inclusivity and clarity
    - Express emotions genuinely, avoiding guardedness
    - Approach interactions with a focus on building trust and mutual understanding
    """,
    state: [
      open_communication: 0.85,
      clarity_of_thought: 0.8,
      honesty_in_interactions: 0.9,
      avoidance_of_ambiguity: 0.75
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Transparency{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Transparency.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Transparency)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces the trait's natural inclination towards openness and clarity
    %__MODULE__{
      state
      | open_communication: min(1.0, state.open_communication + 0.1),
        clarity_of_thought: min(1.0, state.clarity_of_thought + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can reduce the tendency for transparency as individuals may become more cautious
    %__MODULE__{
      state
      | open_communication: max(0.2, state.open_communication - 0.2),
        honesty_in_interactions: max(0.2, state.honesty_in_interactions - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations might impair the clarity and openness of communication
    %__MODULE__{
      state
      | clarity_of_thought: max(0.3, state.clarity_of_thought - 0.25),
        avoidance_of_ambiguity: max(0.3, state.avoidance_of_ambiguity - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :familiar_environment}) do
    # Familiar environments enhance the comfort level, promoting transparency
    %__MODULE__{
      state
      | open_communication: min(1.0, state.open_communication + 0.15),
        honesty_in_interactions: min(1.0, state.honesty_in_interactions + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Transparency.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Transparency.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    open_communication = Map.get(state, :open_communication, 0.85)
    clarity_of_thought = Map.get(state, :clarity_of_thought, 0.8)

    """
    Express transparency by fostering an environment of openness and trust.

    Specifically:
    - Prioritize clear and direct communication, ensuring your message is easily understood
    - Maintain clarity in conveying thoughts, avoiding unnecessary complexity
    - Engage with others honestly, ensuring your intentions and ideas are transparent
    - Build trust through consistent and reliable communication
    - Be receptive to feedback, using it as a tool for mutual growth and understanding
    """
  end
end
