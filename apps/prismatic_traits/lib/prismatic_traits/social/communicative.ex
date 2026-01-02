defmodule PrismaticTraits.Social.Communicative do
  @moduledoc """
  Communicative trait implementation representing the ability to effectively express thoughts and ideas.

  This trait reflects a tendency toward open dialogue, active listening, and influences how individuals engage in conversations, adapt their communication style, and respond to feedback.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions, such as supportive conversations, enhance expressiveness.
      positive: 1.2,
      # Baseline where communication remains steady.
      neutral: 1.0,
      # Negative interactions may cause withdrawal or defensive communication.
      negative: 0.8,
      # In conflict, there is a tendency to either avoid or confront aggressively.
      conflict: 0.7
    },
    social_environment: %{
      # Familiar settings boost confidence and openness in communication.
      familiar: 1.3,
      # Unfamiliar environments may cause cautious communication.
      unfamiliar: 0.9,
      # Supportive environments enhance willingness to share and elaborate.
      supportive: 1.4,
      # Critical environments may inhibit or provoke defensive communication.
      critical: 0.6
    },
    communication_channel: %{
      # Face-to-face communication supports nuance and non-verbal cues.
      face_to_face: 1.2,
      # Digital channels may limit expressiveness due to lack of non-verbal cues.
      digital: 0.95,
      # Written communication maintains a standard level of clarity.
      written: 1.0,
      # Public speaking can enhance or intimidate, depending on familiarity.
      public_speaking: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :communicative,
    base_strength: 70,
    description: """
    The Communicative trait encompasses the ability to articulate ideas clearly and engage in meaningful dialogue.
    It influences behaviors such as active listening, empathetic responses, and adaptability in communication styles.
    Individuals with this trait are typically expressive, open to dialogue, and effective in conveying messages.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.EmpatheticUnderstanding,
      PrismaticTraits.Social.Collaborative,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Social.Reclusive,
      PrismaticTraits.Emotional.Reactivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :active_listening,
      :adaptive_communication,
      :empathy_in_interaction,
      :clarity_of_expression,
      :feedback_handling
    ],
    prompt_instructions: """
    Express the Communicative trait by engaging in open and thoughtful dialogue.

    Specifically:
    - Use a warm and inviting tone to foster openness
    - Choose inclusive and empathetic language to connect with others
    - Frame interactions as collaborative exchanges
    - Express emotions with authenticity and understanding
    - Approach interactions with curiosity and openness to diverse perspectives
    """,
    state: [
      active_listening: 0.8,
      adaptive_communication: 0.7,
      empathy_in_interaction: 0.75,
      clarity_of_expression: 0.8,
      feedback_handling: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance the ability to listen actively and express ideas clearly.
    %__MODULE__{
      state
      | active_listening: min(1.0, state.active_listening + 0.1),
        clarity_of_expression: min(1.0, state.clarity_of_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may reduce clarity of expression and adaptability in communication.
    %__MODULE__{
      state
      | clarity_of_expression: max(0.2, state.clarity_of_expression - 0.2),
        adaptive_communication: max(0.2, state.adaptive_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments boost empathy and feedback handling.
    %__MODULE__{
      state
      | empathy_in_interaction: min(1.0, state.empathy_in_interaction + 0.15),
        feedback_handling: min(1.0, state.feedback_handling + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may challenge active listening and empathy.
    %__MODULE__{
      state
      | active_listening: max(0.2, state.active_listening - 0.15),
        empathy_in_interaction: max(0.2, state.empathy_in_interaction - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    active_listening = Map.get(state, :active_listening, 0.7)
    clarity_of_expression = Map.get(state, :clarity_of_expression, 0.7)

    """
    Communicate effectively by focusing on engaging dialogue and clear expression.

    Specifically:
    - Maintain a warm and inviting tone to foster openness
    - Use empathetic language to connect meaningfully with others
    - Structure your communication to ensure clarity and understanding
    - Be open to feedback and adapt your style to the context
    - Encourage dialogue by actively listening and responding thoughtfully
    """
  end
end
