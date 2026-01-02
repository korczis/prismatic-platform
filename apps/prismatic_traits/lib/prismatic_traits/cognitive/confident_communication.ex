defmodule PrismaticTraits.Cognitive.ConfidentCommunication do
  @moduledoc """
  Confident_communication trait implementation representing the ability to convey thoughts and ideas assertively and clearly.

  This trait reflects a tendency toward assertiveness, clarity, and influence in communication and influences leadership, negotiation, and interpersonal interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `persuasive_ability` - Persuasive ability (0.0 to 1.0)
  - `clarity_in_communication` - Clarity in communication (0.0 to 1.0)
  - `interpersonal_connection` - Interpersonal connection (0.0 to 1.0)
  - `assertive_expression` - Assertive expression (0.0 to 1.0)
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          persuasive_ability: float(),
          clarity_in_communication: float(),
          interpersonal_connection: float(),
          assertive_expression: float(),
          emotional_resilience: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, confidence is bolstered, encouraging assertive expression.
      positive: 1.2,
      # Baseline, where communication is steady without external influence.
      neutral: 1.0,
      # In negative interactions, confidence might wane, leading to cautious expression.
      negative: 0.8,
      # During conflict, the trait might manifest as defensive or overly assertive communication.
      conflict: 0.7
    },
    audience_familiarity: %{
      # With a familiar audience, there's increased confidence and fluidity in communication.
      familiar: 1.3,
      # Unfamiliar audiences might lead to slight hesitance, affecting clarity.
      unfamiliar: 0.9,
      # A mixed audience creates a balance, maintaining standard communicative confidence.
      mixed: 1.0
    },
    emotional_climate: %{
      # A supportive emotional climate boosts this trait, enhancing expressiveness.
      supportive: 1.4,
      # Maintains baseline communicative confidence.
      neutral: 1.0,
      # A tense climate may dampen confidence, leading to restrained communication.
      tense: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :confident_communication,
    # Reflects a strong baseline intensity for confident communication
    base_strength: 72,
    description: """
    The Confident Communication trait embodies the ability to express ideas clearly and assertively.
    It influences leadership qualities, effective negotiation skills, and the ability to inspire and motivate others.
    Those with this trait are often perceived as persuasive and influential in their communication style.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.EmpatheticUnderstanding,
      PrismaticTraits.Social.CharismaticPresence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnxiousSelfExpression,
      PrismaticTraits.Cognitive.ReservedNature,
      PrismaticTraits.Social.AggressiveDomination
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :persuasive_ability,
      :clarity_in_communication,
      :interpersonal_connection,
      :assertive_expression,
      :emotional_resilience
    ],
    prompt_instructions: """
    Express confident_communication by focusing on clarity and assertiveness.

    Specifically:
    - Maintain a positive and assured tone
    - Use precise and impactful language
    - Frame messages with confidence and authority
    - Express emotions in a balanced, controlled manner
    - Approach interactions with an open and engaging style
    """,
    state: [
      persuasive_ability: 0.75,
      clarity_in_communication: 0.8,
      interpersonal_connection: 0.7,
      assertive_expression: 0.85,
      emotional_resilience: 0.65
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ConfidentCommunication{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.ConfidentCommunication.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ConfidentCommunication)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances all aspects of confident communication
    %__MODULE__{
      state
      | persuasive_ability: min(1.0, state.persuasive_ability + 0.1),
        clarity_in_communication: min(1.0, state.clarity_in_communication + 0.1),
        assertive_expression: min(1.0, state.assertive_expression + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback might decrease confidence, affecting assertiveness and clarity
    %__MODULE__{
      state
      | persuasive_ability: max(0.2, state.persuasive_ability - 0.15),
        clarity_in_communication: max(0.2, state.clarity_in_communication - 0.1),
        assertive_expression: max(0.2, state.assertive_expression - 0.1),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_situation}) do
    # In high-stakes situations, emotional resilience and assertiveness may be tested
    %__MODULE__{
      state
      | assertive_expression: max(0.2, state.assertive_expression - 0.2),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances all communication aspects
    %__MODULE__{
      state
      | interpersonal_connection: min(1.0, state.interpersonal_connection + 0.15),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ConfidentCommunication.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ConfidentCommunication.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    persuasive_ability = Map.get(state, :persuasive_ability, 0.75)
    clarity_in_communication = Map.get(state, :clarity_in_communication, 0.8)
    _interpersonal_connection = Map.get(state, :interpersonal_connection, 0.7)
    assertive_expression = Map.get(state, :assertive_expression, 0.85)
    emotional_resilience = Map.get(state, :emotional_resilience, 0.65)

    """
    Express confident_communication by focusing on clarity and assertiveness.

    Specifically:
    - Maintain a positive and assured tone, especially in persuasive contexts
    - Use precise and impactful language to enhance clarity
    - Frame messages with confidence and authority, reflecting high assertive expression
    - Balance emotional expression to demonstrate resilience and control
    - Approach interactions with an open and engaging style
    """
  end
end
