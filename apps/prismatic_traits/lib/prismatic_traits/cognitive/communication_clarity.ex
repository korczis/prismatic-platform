defmodule PrismaticTraits.Cognitive.CommunicationClarity do
  @moduledoc """
  Communication_clarity trait implementation representing the ability to convey ideas clearly and effectively.

  This trait reflects a tendency toward precise articulation and influences how individuals handle interactions and convey information in varying contexts.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `verbal_expression` - Verbal expression (0.0 to 1.0)
  - `active_listening` - Active listening (0.0 to 1.0)
  - `message_interpretation` - Message interpretation (0.0 to 1.0)
  - `feedback_processing` - Feedback processing (0.0 to 1.0)
  - `negotiation_skills` - Negotiation skills (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          verbal_expression: float(),
          active_listening: float(),
          message_interpretation: float(),
          feedback_processing: float(),
          negotiation_skills: float()
        }

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the ability to communicate clearly by boosting confidence and receptiveness.
      positive: 1.2,
      # Baseline scenario where communication clarity is unaffected by emotional extremes.
      neutral: 1.0,
      # Negative interactions may slightly hinder clarity due to potential emotional interference.
      negative: 0.8,
      # During conflict, communication clarity might suffer as emotions can cloud precise articulation.
      conflict: 0.7
    },
    emotional_state: %{
      # Calmness enhances clarity by allowing focused and deliberate communication.
      calm: 1.3,
      # Stress can impede clarity by causing rushed or unclear expression.
      stressed: 0.8,
      # Excitement can enhance clarity through enthusiasm but may also risk over-communication.
      excited: 1.1,
      # Distraction significantly reduces clarity due to divided attention.
      distracted: 0.6
    },
    environmental_noise: %{
      # Quiet environments facilitate clear communication by minimizing auditory distractions.
      quiet: 1.4,
      # Moderate noise serves as a neutral baseline without significant impact.
      moderate: 1.0,
      # Noisy environments hinder clarity by making it difficult to focus and articulate.
      noisy: 0.7,
      # Chaotic environments greatly impede clarity due to overwhelming distractions.
      chaotic: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :communication_clarity,
    # Reflects a strong baseline intensity for clear communication ability
    base_strength: 70,
    description: """
    The Communication Clarity trait embodies the capacity to express thoughts and ideas with precision and transparency. 
    It influences the way individuals articulate their thoughts, ensuring messages are understood as intended and reducing misunderstandings.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Impulsiveness,
      PrismaticTraits.Cognitive.Disorganization
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :verbal_expression,
      :active_listening,
      :message_interpretation,
      :feedback_processing,
      :negotiation_skills
    ],
    prompt_instructions: """
    Express the Communication Clarity trait by ensuring messages are precise and easily understood.

    Specifically:
    - Use clear, direct language and avoid ambiguity
    - Choose words carefully to match the audience's comprehension level
    - Frame communication from the listener's perspective to enhance understanding
    - Maintain a calm and measured tone to convey confidence
    - Approach interactions with patience and openness to feedback
    """,
    state: [
      verbal_expression: 0.8,
      active_listening: 0.85,
      message_interpretation: 0.75,
      feedback_processing: 0.7,
      negotiation_skills: 0.6
    ]

  @impl true
  @doc """
  Handles the positive_feedback event and updates trait state.

  ## Examples

    iex> state = %PrismaticTraits.Cognitive.CommunicationClarity{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.CommunicationClarity.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CommunicationClarity)
    true

  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.CommunicationClarity.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.CommunicationClarity.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    verbal_expression = Map.get(state, :verbal_expression, 0.8)
    _active_listening = Map.get(state, :active_listening, 0.85)
    _message_interpretation = Map.get(state, :message_interpretation, 0.75)
    _feedback_processing = Map.get(state, :feedback_processing, 0.7)
    _negotiation_skills = Map.get(state, :negotiation_skills, 0.6)

    """
    Focus on enhancing communication clarity by maintaining a high level of verbal expression.

    Specifically:
    - Use clear, concise language that is easy for others to understand
    - Adjust your communication style to suit the audience's needs
    - Maintain a composed demeanor to support clarity and precision
    - Be aware of the impact of environmental factors on your communication
    - Encourage feedback to ensure mutual understanding and clarity
    """
  end
end
