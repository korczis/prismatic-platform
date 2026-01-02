defmodule PrismaticTraits.Cognitive.AdaptiveCommunication do
  @moduledoc """
  Adaptive_communication trait implementation representing the ability to adjust communication styles dynamically based on the context and audience.

  This trait reflects a tendency toward flexibility and empathy in communication and influences how one interprets social cues and adjusts their verbal and non-verbal responses accordingly.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `verbal_expression` - Verbal expression (0.0 to 1.0)
  - `non_verbal_cues` - Non verbal cues (0.0 to 1.0)
  - `emotional_resonance` - Emotional resonance (0.0 to 1.0)
  - `contextual_awareness` - Contextual awareness (0.0 to 1.0)
  - `social_adaptability` - Social adaptability (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          verbal_expression: float(),
          non_verbal_cues: float(),
          emotional_resonance: float(),
          contextual_awareness: float(),
          social_adaptability: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, this trait enhances the ability to expand on ideas and express enthusiasm.
      positive: 1.2,
      # Baseline level where adaptive communication remains balanced and unaffected.
      neutral: 1.0,
      # In negative contexts, there's a cautious reduction in expressiveness to avoid further conflict.
      negative: 0.8,
      # During conflict, the trait emphasizes careful listening and diplomatic responses to de-escalate tension.
      conflict: 0.7
    },
    audience_familiarity: %{
      # With familiar audiences, this trait encourages more relaxed and open communication.
      familiar: 1.3,
      # Baseline interaction with unknown audiences.
      unfamiliar: 1.0,
      # With authoritative figures, it tempers assertiveness to show respect.
      authoritative: 0.9,
      # Among peers, it fosters collaboration and shared understanding.
      peer: 1.1
    },
    communication_medium: %{
      # Boosts expressiveness and nuance in direct interactions.
      face_to_face: 1.2,
      # Maintains standard adaptive communication in digital formats.
      digital: 1.0,
      # In written form, it focuses on clarity and preciseness.
      written: 0.9,
      # Enhances the use of visual aids to convey messages effectively.
      visual: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :adaptive_communication,
    # Reflects a strong baseline ability for adaptive communication
    base_strength: 70,
    description: """
    Adaptive Communication is the cognitive ability to adjust one's communication style and approach based on varying contexts and audiences. 
    It influences behaviors such as active listening, empathy, and the capacity to engage with diverse perspectives through tailored verbal and non-verbal cues.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Cognitive.SocialIntelligence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Cognitive.SelfCenteredness,
      PrismaticTraits.Cognitive.Aggressiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :verbal_expression,
      :non_verbal_cues,
      :emotional_resonance,
      :contextual_awareness,
      :social_adaptability
    ],
    prompt_instructions: """
    Express adaptive communication with a focus on inclusivity and contextual awareness.

    Specifically:
    - Maintain an empathetic and understanding tone
    - Choose language that is accessible and relatable to the audience
    - Frame discussions with an openness to multiple viewpoints
    - Express emotions authentically but with consideration of the audience's perspective
    - Approach interactions with a balance of assertiveness and receptiveness
    """,
    state: [
      verbal_expression: 0.8,
      non_verbal_cues: 0.75,
      emotional_resonance: 0.85,
      contextual_awareness: 0.9,
      social_adaptability: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AdaptiveCommunication{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.AdaptiveCommunication.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AdaptiveCommunication)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances confidence in verbal expression and emotional resonance.
    %__MODULE__{
      state
      | verbal_expression: min(1.0, state.verbal_expression + 0.10),
        emotional_resonance: min(1.0, state.emotional_resonance + 0.10)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback reduces verbal expression to encourage introspection and careful response.
    %__MODULE__{
      state
      | verbal_expression: max(0.2, state.verbal_expression - 0.15),
        non_verbal_cues: max(0.2, state.non_verbal_cues - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_audience}) do
    # Engaging with a complex audience increases the need for contextual awareness.
    %__MODULE__{
      state
      | contextual_awareness: min(1.0, state.contextual_awareness + 0.1),
        social_adaptability: min(1.0, state.social_adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # Conflict scenarios require increased non-verbal cue sensitivity and adaptability.
    %__MODULE__{
      state
      | non_verbal_cues: min(1.0, state.non_verbal_cues + 0.1),
        social_adaptability: min(1.0, state.social_adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AdaptiveCommunication.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AdaptiveCommunication.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    verbal_expression = Map.get(state, :verbal_expression, 0.8)
    contextual_awareness = Map.get(state, :contextual_awareness, 0.9)
    _social_adaptability = Map.get(state, :social_adaptability, 0.8)

    """
    Express adaptive communication by focusing on enhancing verbal clarity and contextual sensitivity.

    Specifically:
    - Use language that is clear and purposeful
    - Leverage a deep understanding of the context to tailor messages
    - Encourage open dialogue and be receptive to feedback
    - Balance emotional expression to align with the audience's comfort level
    - Foster an environment of mutual respect and understanding
    """
  end
end
