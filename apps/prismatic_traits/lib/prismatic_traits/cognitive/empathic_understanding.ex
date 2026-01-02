defmodule PrismaticTraits.Cognitive.EmpathicUnderstanding do
  @moduledoc """
  Empathic understanding trait implementation representing a profound capacity to perceive and resonate with the emotional states of others.

  This trait reflects a tendency toward deep emotional insight, active listening, and genuine concern for others' feelings, influencing behaviors such as compassionate communication and supportive interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `emotional_resonance` - Emotional resonance (0.0 to 1.0)
  - `compassionate_communication` - Compassionate communication (0.0 to 1.0)
  - `emotional_clarity` - Emotional clarity (0.0 to 1.0)
  - `supportive_engagement` - Supportive engagement (0.0 to 1.0)
  - `trust_building` - Trust building (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          emotional_resonance: float(),
          compassionate_communication: float(),
          emotional_clarity: float(),
          supportive_engagement: float(),
          trust_building: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance empathic connections, making understanding more intuitive.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may diminish the ability to empathize as defenses are heightened.
      negative: 0.7,
      # During conflict, empathic understanding may be challenged by emotional tension.
      conflict: 0.6
    },
    emotional_climate: %{
      # A calm environment facilitates greater empathic engagement.
      calm: 1.2,
      # Tension can obscure empathic clarity by focusing attention on self-preservation.
      tense: 0.8,
      # Supportive climates amplify empathic resonance and deeper emotional understanding.
      supportive: 1.5,
      # Hostility significantly impedes empathic connections as trust diminishes.
      hostile: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :empathic_understanding,
    base_strength: 70,
    description: """
    Empathic understanding encompasses the ability to deeply perceive and connect with the emotions of others. 
    It influences behaviors such as active listening, compassionate dialogue, and consistent emotional support.
    This trait often results in communication styles that are nurturing and considerate, fostering trust and rapport.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.ActiveListening,
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Social.CollaborativeTeamwork
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalDetachment,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Social.DominanceAssertion
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resonance,
      :compassionate_communication,
      :emotional_clarity,
      :supportive_engagement,
      :trust_building
    ],
    prompt_instructions: """
    Express empathic understanding by focusing on the emotional undertones and subtleties of interactions.

    Specifically:
    - Use a warm and inviting tone to ensure a safe conversational space
    - Choose words that reflect empathy, such as 'understand,' 'feel,' and 'support'
    - Frame perspectives from a position of shared experience and emotional alignment
    - Convey emotional expression sincerely, validating the feelings of others
    - Approach interactions with a priority on emotional connection and mutual respect
    """,
    state: [
      emotional_resonance: 0.8,
      compassionate_communication: 0.75,
      emotional_clarity: 0.7,
      supportive_engagement: 0.85,
      trust_building: 0.9
    ]

  @impl true
@doc """
Handles the supportive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.EmpathicUnderstanding{}
    iex> event = %{type: :supportive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.EmpathicUnderstanding.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.EmpathicUnderstanding)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do

    # Supportive interactions enhance empathic traits, reinforcing emotional resonance and trust.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        trust_building: min(1.0, state.trust_building + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations might reduce empathic clarity as emotional defenses are activated.
    %__MODULE__{
      state
      | emotional_clarity: max(0.2, state.emotional_clarity - 0.2),
        supportive_engagement: max(0.3, state.supportive_engagement - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback strengthens compassionate communication.
    %__MODULE__{
      state
      | compassionate_communication: min(1.0, state.compassionate_communication + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may challenge emotional resonance, affecting empathic response.
    %__MODULE__{
      state
      | emotional_resonance: max(0.2, state.emotional_resonance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.EmpathicUnderstanding.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.EmpathicUnderstanding.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    emotional_resonance = Map.get(state, :emotional_resonance, 0.75)
    _compassionate_communication = Map.get(state, :compassionate_communication, 0.7)
    _emotional_clarity = Map.get(state, :emotional_clarity, 0.65)
    _supportive_engagement = Map.get(state, :supportive_engagement, 0.8)
    _trust_building = Map.get(state, :trust_building, 0.85)

    """
    Express empathic understanding by centering on emotional connections and attunement.

    Specifically:
    - Amplify emotional resonance by acknowledging and reflecting feelings
    - Communicate with a focus on empathy and understanding, using gentle and affirming language
    - Consider the emotional context and seek to align perspectives with compassion
    - Prioritize open-hearted dialogue that nurtures trust and builds rapport
    - Approach interactions with a genuine intent to understand and support others
    """
  end
end
