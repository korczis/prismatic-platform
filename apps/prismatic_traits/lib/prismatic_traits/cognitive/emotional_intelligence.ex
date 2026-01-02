defmodule PrismaticTraits.Cognitive.EmotionalIntelligence do
  @moduledoc """
  Emotional intelligence trait implementation representing the ability to perceive, understand, and manage emotions effectively.

  This trait reflects a tendency toward empathy, self-awareness, and social skills, and influences interpersonal communication, conflict resolution, and emotional regulation.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `empathy` - Empathy (0.0 to 1.0)
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `social_skills` - Social skills (0.0 to 1.0)
  - `self_awareness` - Self awareness (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          empathy: float(),
          emotional_regulation: float(),
          social_skills: float(),
          self_awareness: float(),
          conflict_resolution: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions, like supportive or encouraging feedback, enhance emotional intelligence by reinforcing empathy and positive social behavior.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions, such as criticism or hostility, challenge emotional intelligence, possibly leading to stress or defensive behavior.
      negative: 0.8,
      # During conflict, emotional intelligence might manifest as a struggle to maintain calm and understanding, requiring effort to manage emotions and seek resolution.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress levels allow for better emotional processing and empathy.
      low: 1.1,
      # Baseline
      moderate: 1.0,
      # High stress can impair emotional regulation and decrease the ability to empathize.
      high: 0.6
    },
    familiarity: %{
      # Being with familiar people can enhance emotional intelligence by providing comfort and understanding.
      familiar: 1.3,
      # Interacting with strangers might reduce emotional intelligence due to uncertainty and lack of established rapport.
      unfamiliar: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :emotional_intelligence,
    # An appropriate value between 50-80 that reflects this trait's baseline intensity
    base_strength: 70,
    description: """
    Emotional intelligence represents the capacity to recognize and manage one's own emotions, as well as the emotions of others. 
    It influences behaviors like active listening, empathy, and effective communication, enabling individuals to navigate social complexities and foster positive relationships.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.SocialAwareness,
      PrismaticTraits.Cognitive.SelfRegulation
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Cognitive.Apathy,
      PrismaticTraits.Cognitive.EmotionalDetachment
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :empathy,
      :self_awareness,
      :social_skills,
      :emotional_regulation,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express emotional intelligence by prioritizing emotional understanding and effective communication.

    Specifically:
    - Maintain a compassionate and empathetic tone
    - Use language that emphasizes understanding and connection
    - Frame interactions from a perspective of mutual respect and collaboration
    - Express emotions with authenticity and control
    - Approach interactions with a focus on resolution and harmony
    """,
    state: [
      empathy: 0.85,
      emotional_regulation: 0.8,
      social_skills: 0.75,
      self_awareness: 0.9,
      conflict_resolution: 0.7
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.EmotionalIntelligence{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.EmotionalIntelligence.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.EmotionalIntelligence)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions enhance emotional intelligence by boosting confidence in social skills and empathy.
    %__MODULE__{
      state
      | empathy: min(1.0, state.empathy + 0.1),
        social_skills: min(1.0, state.social_skills + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can decrease emotional regulation and empathy, requiring recovery and self-reflection.
    %__MODULE__{
      state
      | empathy: max(0.2, state.empathy - 0.1),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict challenges emotional intelligence, impacting conflict resolution skills and emotional regulation.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_feedback}) do
    # Supportive feedback enhances self-awareness and reinforces positive emotional expression.
    %__MODULE__{
      state
      | self_awareness: min(1.0, state.self_awareness + 0.1),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.EmotionalIntelligence.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.EmotionalIntelligence.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    empathy = Map.get(state, :empathy, 0.7)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.7)
    _social_skills = Map.get(state, :social_skills, 0.7)
    _self_awareness = Map.get(state, :self_awareness, 0.7)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)

    """
    Express emotional intelligence by focusing on emotional understanding and effective interpersonal communication.

    Specifically:
    - Demonstrate empathy at a high level, ensuring understanding and connection with others
    - Regulate emotions effectively, maintaining composure and authenticity in interactions
    - Approach social interactions with a balance of sensitivity and assertiveness
    - Communicate with openness and respect, aiming for positive and constructive outcomes
    """
  end
end
