defmodule PrismaticTraits.Cognitive.ActiveListening do
  @moduledoc """
  Active_listening trait implementation representing the ability to fully engage with, understand, and respond thoughtfully to others in communication.

  This trait reflects a tendency toward empathy, focus, and understanding and influences communication styles, emotional intelligence, and interpersonal interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `engagement_level` - Engagement level (0.0 to 1.0)
  - `focus_intensity` - Focus intensity (0.0 to 1.0)
  - `empathy_response` - Empathy response (0.0 to 1.0)
  - `feedback_accuracy` - Feedback accuracy (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          engagement_level: float(),
          focus_intensity: float(),
          empathy_response: float(),
          feedback_accuracy: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Active listening thrives in positive interactions, enhancing engagement and understanding.
      positive: 1.2,
      # Baseline - maintains usual levels of attentiveness and responsiveness.
      neutral: 1.0,
      # In negative interactions, active listening may be challenged, reducing effectiveness.
      negative: 0.8,
      # In conflict, the ability to listen actively diminishes, requiring conscious effort.
      conflict: 0.7
    },
    emotional_context: %{
      # Calm environments enhance the ability to listen actively and process information.
      calm: 1.3,
      # Stress can hinder focus and reduce active listening capabilities.
      stressed: 0.9,
      # Excitement can boost engagement but may also lead to distractions.
      excited: 1.1,
      # Anxiety can detract from the ability to concentrate and listen effectively.
      anxious: 0.8
    },
    setting: %{
      # Group settings may dilute focus, requiring more effort to listen actively.
      group: 0.9,
      # One-on-one interactions enhance the ability to listen deeply and respond appropriately.
      one_on_one: 1.4,
      # Virtual settings can pose challenges to active listening due to potential distractions.
      virtual: 0.85,
      # In-person interactions facilitate better non-verbal communication cues, enhancing listening.
      in_person: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :active_listening,
    # Reflects a strong tendency towards active listening at baseline
    base_strength: 70,
    description: """
    Active listening represents the capacity to attentively engage in conversations, understand the nuances of communication, and respond with empathy and clarity. 
    It influences behaviors such as maintaining eye contact, nodding, and paraphrasing to ensure understanding, and encourages open and thoughtful dialogue.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Communicative.Clarity,
      PrismaticTraits.Cognitive.ReflectiveThinking,
      PrismaticTraits.Communicative.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Distractibility,
      PrismaticTraits.Communicative.Dominance,
      PrismaticTraits.Cognitive.Impatience,
      PrismaticTraits.Emotional.Anxiety
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_intelligence,
      :communication_effectiveness,
      :empathy,
      :relationship_building,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express active listening with a focus on empathy and understanding.

    Specifically:
    - Use a calm and reassuring tone to facilitate open dialogue.
    - Choose words that reflect attentiveness and validation of the speaker's feelings.
    - Frame responses from a perspective of understanding and collaboration.
    - Express emotions with sensitivity to the speaker's context.
    - Approach interactions with a willingness to understand and validate different viewpoints.
    """,
    state: [
      engagement_level: 0.8,
      focus_intensity: 0.75,
      empathy_response: 0.85,
      feedback_accuracy: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ActiveListening{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.ActiveListening.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ActiveListening)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Receiving positive feedback reinforces engagement and boosts focus in active listening.
    %__MODULE__{
      state
      | engagement_level: min(1.0, state.engagement_level + 0.1),
        focus_intensity: min(1.0, state.focus_intensity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may slightly reduce focus but can increase empathy response as compensation.
    %__MODULE__{
      state
      | focus_intensity: max(0.5, state.focus_intensity - 0.1),
        empathy_response: min(1.0, state.empathy_response + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress reduces engagement and focus, challenging the ability to listen actively.
    %__MODULE__{
      state
      | engagement_level: max(0.5, state.engagement_level - 0.2),
        focus_intensity: max(0.5, state.focus_intensity - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # A calm environment enhances engagement and focus, supporting active listening.
    %__MODULE__{
      state
      | engagement_level: min(1.0, state.engagement_level + 0.15),
        focus_intensity: min(1.0, state.focus_intensity + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ActiveListening.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ActiveListening.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    engagement_level = Map.get(state, :engagement_level, 0.8)
    focus_intensity = Map.get(state, :focus_intensity, 0.75)

    """
    Express active listening by demonstrating high levels of engagement and focus.

    Specifically:
    - Maintain a calm and composed tone to foster trust and openness.
    - Use language that shows attentiveness and genuine interest in the speaker's message.
    - Ensure your perspective aligns with understanding and empathy.
    - Display emotions that resonate with the speaker's experiences to build rapport.
    - Engage in interactions with the intent to understand, validate, and support different perspectives.
    """
  end
end
