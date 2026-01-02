defmodule PrismaticTraits.Cognitive.SubjectiveBias do
  @moduledoc """
  Subjective_bias trait implementation representing the inclination to interpret information through a personal lens.

  This trait reflects a tendency toward personal perception and influences decision-making, judgment, and interpersonal communications.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `personal_judgment` - Personal judgment (0.0 to 1.0)
  - `emotional_interpretation` - Emotional interpretation (0.0 to 1.0)
  - `decision_making_style` - Decision making style (0.0 to 1.0)
  - `communication_tone` - Communication tone (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          personal_judgment: float(),
          emotional_interpretation: float(),
          decision_making_style: float(),
          communication_tone: float(),
          conflict_resolution: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In a positive interaction, subjective bias tends to reinforce personal validation and agreement.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, subjective bias can lead to defensiveness or misinterpretation.
      negative: 0.8,
      # During conflict, subjective bias may amplify personal perspective and reduce openness to other views.
      conflict: 0.7
    },
    emotional_context: %{
      # A calm emotional state enhances receptivity and reduces the impact of subjective bias.
      calm: 1.1,
      # Stress can heighten subjective interpretations and lead to skewed judgments.
      stressed: 0.9,
      # Anxiety often magnifies personal concerns, increasing subjective bias.
      anxious: 0.85,
      # Enthusiasm can positively color perceptions, reinforcing subjective bias.
      enthusiastic: 1.3
    },
    decision_making: %{
      # Rapid decisions tend to rely more on subjective impressions.
      quick_decisions: 0.8,
      # Deliberative decision-making allows for more balanced views, counteracting subjective bias.
      deliberative: 1.2,
      # Group consensus provides a baseline, reducing individual subjective leanings.
      group_consensus: 1.0,
      # Solitary decision-making can increase reliance on personal bias.
      solitary: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :subjective_bias,
    base_strength: 70,
    description: """
    The subjective_bias trait reflects an individual's tendency to interpret information through a personal lens.
    It influences how one perceives and judges situations, often coloring communication styles and decision-making processes.
    Those with strong subjective_bias may find it challenging to remain objective, often prioritizing personal experiences and emotions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Communicative.OpenCommunication,
      PrismaticTraits.Emotional.Intuition
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Objectivity,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Communicative.FactBasedCommunication
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :personal_judgment,
      :emotional_interpretation,
      :decision_making_style,
      :communication_tone,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express subjective_bias by focusing on personal insights and emotional resonance.

    Specifically:
    - Use a reflective and introspective tone.
    - Choose language that emphasizes personal experience and emotion.
    - Frame discussions from a first-person perspective, highlighting personal viewpoints.
    - Express emotions candidly, allowing for vulnerability and authenticity.
    - Approach interactions with openness to understanding others' perspectives while valuing personal insights.
    """,
    state: [
      personal_judgment: 0.7,
      emotional_interpretation: 0.75,
      decision_making_style: 0.65,
      communication_tone: 0.7,
      conflict_resolution: 0.6
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SubjectiveBias{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.SubjectiveBias.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SubjectiveBias)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces personal judgment and emotional interpretation, enhancing subjective bias.
    %__MODULE__{
      state
      | personal_judgment: min(1.0, state.personal_judgment + 0.1),
        emotional_interpretation: min(1.0, state.emotional_interpretation + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :critical_discussion}) do
    # A critical discussion challenges subjective biases, encouraging more objective decision-making.
    %__MODULE__{
      state
      | personal_judgment: max(0.2, state.personal_judgment - 0.2),
        decision_making_style: max(0.2, state.decision_making_style - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :emotional_stress}) do
    # Emotional stress increases reliance on personal bias, affecting judgment and communication.
    %__MODULE__{
      state
      | emotional_interpretation: min(1.0, state.emotional_interpretation + 0.2),
        communication_tone: max(0.2, state.communication_tone - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_work}) do
    # Collaborative work encourages balancing subjective views with group input, reducing personal bias.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.15),
        decision_making_style: min(1.0, state.decision_making_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SubjectiveBias.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SubjectiveBias.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    personal_judgment = Map.get(state, :personal_judgment, 0.7)
    emotional_interpretation = Map.get(state, :emotional_interpretation, 0.75)

    """
    Express subjective_bias by focusing on abstract concepts and patterns.

    Specifically:
    - Reflect on personal experiences that shape your views
    - Emphasize emotional undertones in communication
    - Highlight personal insights and intuitive understanding
    - Balance personal perspectives with openness to others' views
    - Use a tone that is both introspective and emotionally resonant
    """
  end
end
