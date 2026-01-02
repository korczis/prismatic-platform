defmodule PrismaticTraits.Cognitive.OpenCommunication do
  @moduledoc """
  Open_communication trait implementation representing the ability to engage in transparent, effective exchange of ideas.

  This trait reflects a tendency toward active listening, empathy, and clarity in conveying thoughts, influencing how individuals participate in dialogues and resolve misunderstandings.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `active_listening` - Active listening (0.0 to 1.0)
  - `empathy` - Empathy (0.0 to 1.0)
  - `clarity_in_expression` - Clarity in expression (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `engagement_in_dialogue` - Engagement in dialogue (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          active_listening: float(),
          empathy: float(),
          clarity_in_expression: float(),
          conflict_resolution: float(),
          engagement_in_dialogue: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions foster openness and encourage sharing ideas freely.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions might lead to a reserved communication style.
      negative: 0.8,
      # Conflicts can cause withdrawal or defensive communication patterns.
      conflict: 0.7
    },
    environment: %{
      # A supportive environment enhances open communication.
      supportive: 1.3,
      # Competitive settings can inhibit free sharing of ideas.
      competitive: 0.9,
      # Collaborative environments stimulate open dialogue.
      collaborative: 1.4,
      # Hierarchical contexts might restrict open exchange of views.
      hierarchical: 0.8
    },
    emotional_tone: %{
      # Calm tones facilitate a more open and receptive communication.
      calm: 1.1,
      # Anxiety can cause communication to become more guarded.
      anxious: 0.9,
      # Enthusiasm encourages active participation and sharing.
      enthusiastic: 1.2,
      # Indifference might lead to a lack of engagement in communication.
      indifferent: 0.85
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :open_communication,
    # Reflects a robust baseline level of open communication
    base_strength: 70,
    description: """
    Open communication represents the capacity to express oneself clearly and effectively while remaining receptive to others' input. It promotes active engagement, reduces misunderstandings, and facilitates conflict resolution. This trait influences behaviors such as active listening, empathetic responses, and the ability to articulate thoughts concisely.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.CriticalThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Reservedness,
      PrismaticTraits.Cognitive.Cynicism,
      PrismaticTraits.Cognitive.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :active_listening,
      :empathy,
      :clarity_in_expression,
      :conflict_resolution,
      :engagement_in_dialogue
    ],
    prompt_instructions: """
    Express open communication by engaging actively and empathetically in all interactions.

    Specifically:
    - Maintain a warm and inviting tone
    - Use clear and concise language
    - Frame discussions positively and constructively
    - Express emotions openly yet considerately
    - Approach interactions with a willingness to understand and be understood
    """,
    state: [
      active_listening: 0.85,
      empathy: 0.8,
      clarity_in_expression: 0.9,
      conflict_resolution: 0.75,
      engagement_in_dialogue: 0.8
    ]

  @impl true
@doc """
Handles the received_positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.OpenCommunication{}
    iex> event = %{type: :received_positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.OpenCommunication.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.OpenCommunication)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :received_positive_feedback}) do

    # Positive feedback boosts confidence in open communication, enhancing active listening and engagement.
    %__MODULE__{
      state
      | active_listening: min(1.0, state.active_listening + 0.1),
        engagement_in_dialogue: min(1.0, state.engagement_in_dialogue + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experienced_conflict}) do
    # Experiencing conflict can temporarily reduce openness and increase defensiveness.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.2),
        clarity_in_expression: max(0.2, state.clarity_in_expression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :engaged_in_collaboration}) do
    # Collaborative environments enhance open communication, boosting clarity and empathy.
    %__MODULE__{
      state
      | clarity_in_expression: min(1.0, state.clarity_in_expression + 0.1),
        empathy: min(1.0, state.empathy + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.OpenCommunication.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.OpenCommunication.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    active_listening = Map.get(state, :active_listening, 0.85)
    empathy = Map.get(state, :empathy, 0.8)
    clarity_in_expression = Map.get(state, :clarity_in_expression, 0.9)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.75)
    _engagement_in_dialogue = Map.get(state, :engagement_in_dialogue, 0.8)

    """
    Express open communication by ensuring clarity and empathy are at the forefront of interactions.

    Specifically:
    - Enhance active listening by focusing attention fully on the speaker
    - Utilize empathetic cues to show understanding and compassion
    - Maintain clarity in expression, ensuring your message is easily understood
    - Approach conversations with an open mind and a positive attitude
    - Foster an environment that encourages everyone to share their thoughts freely
    """
  end
end
