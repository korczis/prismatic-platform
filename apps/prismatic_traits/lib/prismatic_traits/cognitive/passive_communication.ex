defmodule PrismaticTraits.Cognitive.PassiveCommunication do
  @moduledoc """
  Passive_communication trait implementation representing a nuanced understanding and preference for indirect or non-verbal cues in communication.

  This trait reflects a tendency toward introspection, subtlety in expression, and a preference for indirect communication. It influences behaviors such as active listening, interpretation of body language, and a calm demeanor in conversations.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `active_listening` - Active listening (0.0 to 1.0)
  - `non_verbal_interpretation` - Non verbal interpretation (0.0 to 1.0)
  - `conflict_mediation` - Conflict mediation (0.0 to 1.0)
  - `empathetic_response` - Empathetic response (0.0 to 1.0)
  - `subtle_expression` - Subtle expression (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          active_listening: float(),
          non_verbal_interpretation: float(),
          conflict_mediation: float(),
          empathetic_response: float(),
          subtle_expression: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the trait's effectiveness in interpreting subtle cues.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, this trait may become more reserved and less expressive.
      negative: 0.8,
      # During conflicts, individuals with this trait may withdraw or attempt to mediate quietly.
      conflict: 0.7
    },
    social_dynamics: %{
      # In group settings, this trait helps in reading the room and adapting communication style.
      group_setting: 1.1,
      # Baseline for one-on-one interactions.
      one_on_one: 1.0,
      # In hierarchical settings, this trait may defer to authority and be more reserved.
      hierarchical: 0.9,
      # Baseline for interactions among peers.
      peer_level: 1.0
    },
    emotional_tone: %{
      # Calm environments allow this trait to thrive, promoting more effective passive communication.
      calm: 1.3,
      # Tense environments might hinder passive communication, leading to misinterpretation.
      tense: 0.8,
      # Supportive tones encourage openness and enhance the trait's natural tendencies.
      supportive: 1.2,
      # Critical tones may cause withdrawal and reduced communicative clarity.
      critical: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :passive_communication,
    # Reflects this trait's moderate intensity in influencing behavior.
    base_strength: 70,
    description: """
    This trait encapsulates a preference for indirect communication, emphasizing non-verbal cues and subtlety. 
    It influences behaviors such as active listening, nuanced expression, and a tendency to avoid direct confrontation.
    Individuals with this trait excel in environments where subtlety and interpretation of unspoken messages are valued.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Intuition,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Assertiveness,
      PrismaticTraits.Cognitive.DirectCommunication,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.Decisiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :active_listening,
      :non_verbal_interpretation,
      :conflict_mediation,
      :empathetic_response,
      :subtle_expression
    ],
    prompt_instructions: """
    Communicate with a focus on understanding and interpreting indirect cues.

    Specifically:
    - Maintain a calm and reflective tone
    - Choose words that convey empathy and understanding
    - Frame perspectives from a place of introspection and subtlety
    - Express emotions in a measured and gentle manner
    - Approach interactions with patience and a listening focus
    """,
    state: [
      active_listening: 0.75,
      non_verbal_interpretation: 0.8,
      conflict_mediation: 0.7,
      empathetic_response: 0.85,
      subtle_expression: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.PassiveCommunication{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.PassiveCommunication.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.PassiveCommunication)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances the confidence in passive communication, boosting related state aspects.
    %__MODULE__{
      state
      | active_listening: min(1.0, state.active_listening + 0.1),
        empathetic_response: min(1.0, state.empathetic_response + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may cause a reduction in confidence, leading to decreased effectiveness in communication.
    %__MODULE__{
      state
      | active_listening: max(0.2, state.active_listening - 0.15),
        subtle_expression: max(0.2, state.subtle_expression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # In conflict situations, passive communication traits may become less effective, leading to withdrawal.
    %__MODULE__{
      state
      | conflict_mediation: max(0.2, state.conflict_mediation - 0.2),
        non_verbal_interpretation: max(0.2, state.non_verbal_interpretation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments enhance the natural tendencies of this trait, improving its effectiveness.
    %__MODULE__{
      state
      | empathetic_response: min(1.0, state.empathetic_response + 0.1),
        subtle_expression: min(1.0, state.subtle_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.PassiveCommunication.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.PassiveCommunication.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    active_listening = Map.get(state, :active_listening, 0.7)
    _non_verbal_interpretation = Map.get(state, :non_verbal_interpretation, 0.7)

    """
    Express passive_communication by focusing on abstract concepts and patterns.

    Specifically:
    - Maintain a calm and reflective tone
    - Choose words that convey empathy and understanding
    - Frame perspectives from a place of introspection and subtlety
    - Express emotions in a measured and gentle manner
    - Approach interactions with patience and a listening focus
    """
  end
end
