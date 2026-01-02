defmodule PrismaticTraits.Cognitive.Persuasiveness do
  @moduledoc """
  Persuasiveness trait implementation representing the ability to influence and motivate others through communication and reasoning.

  This trait reflects a tendency toward effective communication, emotional intelligence, and strategic thinking, and influences behaviors such as negotiation, leadership, and conflict resolution.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `communication_clarity` - Communication clarity (0.0 to 1.0)
  - `emotional_resonance` - Emotional resonance (0.0 to 1.0)
  - `negotiation_skill` - Negotiation skill (0.0 to 1.0)
  - `leadership_influence` - Leadership influence (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          communication_clarity: float(),
          emotional_resonance: float(),
          negotiation_skill: float(),
          leadership_influence: float(),
          conflict_resolution: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the trait, making persuasion more effective due to openness and receptivity.
      positive: 1.2,
      # Baseline, where the trait operates at its standard effectiveness.
      neutral: 1.0,
      # Negative interactions cause resistance, reducing persuasive impact due to defensiveness.
      negative: 0.8,
      # In conflict, the trait struggles as opposing ideologies hamper persuasive efforts.
      conflict: 0.7
    },
    audience_familiarity: %{
      # Familiarity with the audience boosts persuasiveness through trust and rapport.
      familiar: 1.3,
      # Lack of familiarity slightly reduces persuasiveness due to the need to build credibility.
      unfamiliar: 0.9,
      # Engaging experts can enhance persuasiveness by appealing to their knowledge base.
      expert: 1.1,
      # Baseline effect when engaging with novices who may be easily influenced.
      novice: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :persuasiveness,
    # An appropriate value between 50-80 reflecting a strong baseline intensity.
    base_strength: 70,
    description: """
    Persuasiveness is the cognitive ability to influence others through compelling arguments and emotional appeal.
    It enhances communication styles to adapt to different audiences, facilitating effective negotiation and leadership.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Cognitive.EmotionalIntelligence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Cognitive.Cynicism,
      PrismaticTraits.Cognitive.Apathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :communication_clarity,
      :emotional_resonance,
      :negotiation_skill,
      :leadership_influence,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express persuasiveness with poise and strategic intent.

    Specifically:
    - Use confident and assertive language
    - Choose words that resonate emotionally with the audience
    - Frame arguments from the audience's perspective, acknowledging their viewpoints
    - Express emotions that align with the desired response, such as enthusiasm or empathy
    - Approach interactions with a goal-oriented mindset, aiming for mutual understanding
    """,
    state: [
      communication_clarity: 0.8,
      emotional_resonance: 0.7,
      negotiation_skill: 0.75,
      leadership_influence: 0.8,
      conflict_resolution: 0.65
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Persuasiveness{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Persuasiveness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Persuasiveness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces persuasive efforts, enhancing clarity and emotional resonance.
    %__MODULE__{
      state
      | communication_clarity: min(1.0, state.communication_clarity + 0.1),
        emotional_resonance: min(1.0, state.emotional_resonance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback reduces persuasive effectiveness, decreasing clarity and resonance.
    %__MODULE__{
      state
      | communication_clarity: max(0.2, state.communication_clarity - 0.1),
        emotional_resonance: max(0.2, state.emotional_resonance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :successful_negotiation}) do
    # Successful negotiation boosts negotiation skills and leadership influence.
    %__MODULE__{
      state
      | negotiation_skill: min(1.0, state.negotiation_skill + 0.15),
        leadership_influence: min(1.0, state.leadership_influence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge persuasiveness, impacting conflict resolution abilities.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        leadership_influence: max(0.2, state.leadership_influence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Persuasiveness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Persuasiveness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    communication_clarity = Map.get(state, :communication_clarity, 0.8)
    emotional_resonance = Map.get(state, :emotional_resonance, 0.7)

    """
    Express persuasiveness by focusing on impactful and clear communication.

    Specifically:
    - Use a confident tone to convey authority and sincerity
    - Choose words that evoke emotional responses and connection
    - Present arguments from a perspective that aligns with the audience's interests
    - Demonstrate empathy by acknowledging and valuing different viewpoints
    - Maintain a collaborative approach, aiming for consensus and mutual benefit
    """
  end
end
