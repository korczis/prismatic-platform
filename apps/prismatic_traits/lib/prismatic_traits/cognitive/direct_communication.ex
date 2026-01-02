defmodule PrismaticTraits.Cognitive.DirectCommunication do
  @moduledoc """
  Direct_communication trait implementation representing the ability to convey thoughts and emotions clearly and assertively.

  This trait reflects a tendency toward clarity, assertiveness, and responsiveness, influencing how individuals engage in dialogues, resolve misunderstandings, and express their thoughts effectively.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `clarity_of_expression` - Clarity of expression (0.0 to 1.0)
  - `assertiveness` - Assertiveness (0.0 to 1.0)
  - `responsiveness_to_feedback` - Responsiveness to feedback (0.0 to 1.0)
  - `conflict_resolution_ability` - Conflict resolution ability (0.0 to 1.0)
  - `emotional_transparency` - Emotional transparency (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          clarity_of_expression: float(),
          assertiveness: float(),
          responsiveness_to_feedback: float(),
          conflict_resolution_ability: float(),
          emotional_transparency: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance clarity and confidence in expression.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Tends to reduce the assertiveness of communication.
      negative: 0.8,
      # Conflict situations may decrease clarity, leading to more defensive or aggressive communication.
      conflict: 0.7
    },
    emotional_state: %{
      # Calm emotional states foster clear and thoughtful communication.
      calm: 1.1,
      # Anxiety might hinder the ability to communicate directly.
      anxious: 0.9,
      # Anger can lead to less constructive and more confrontational communication.
      angry: 0.8,
      # Excitement can enhance enthusiasm and engagement in communication.
      excited: 1.3
    },
    audience_type: %{
      # Speaking with familiar audiences increases comfort and directness.
      familiar: 1.2,
      # With unfamiliar audiences, there may be a tendency to be more reserved.
      unfamiliar: 0.9,
      # Communicating with authority figures can reduce directness.
      authoritative: 0.85,
      # Peer interactions encourage openness and direct dialogue.
      peer: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :direct_communication,
    base_strength: 75,
    description: """
    The direct_communication trait represents an individual's propensity for clear, assertive, and responsive dialogue.
    It influences behaviors such as active listening, straightforward expression, and effective resolution of misunderstandings.
    Individuals with this trait tend to express their thoughts and emotions in a guided and impactful manner.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.ActiveListening,
      PrismaticTraits.Cognitive.ProblemSolving
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IndirectCommunication,
      PrismaticTraits.Cognitive.PassiveAggression,
      PrismaticTraits.Cognitive.Avoidance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :clarity_of_expression,
      :assertiveness,
      :responsiveness_to_feedback,
      :conflict_resolution_ability,
      :emotional_transparency
    ],
    prompt_instructions: """
    Express the direct_communication trait by being clear, assertive, and responsive in dialogues.

    Specifically:
    - Use concise and precise language to convey thoughts
    - Choose straightforward and direct words
    - Frame arguments from a balanced and fair perspective
    - Express emotions candidly, yet respectfully
    - Approach interactions with an open and receptive mindset
    """,
    state: [
      clarity_of_expression: 0.85,
      assertiveness: 0.8,
      responsiveness_to_feedback: 0.75,
      conflict_resolution_ability: 0.7,
      emotional_transparency: 0.9
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DirectCommunication{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.DirectCommunication.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DirectCommunication)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances the clarity and confidence in expression, reinforcing direct communication.
    %__MODULE__{
      state
      | clarity_of_expression: min(1.0, state.clarity_of_expression + 0.1),
        assertiveness: min(1.0, state.assertiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may cause a retraction in assertiveness and clarity, as the individual becomes more cautious.
    %__MODULE__{
      state
      | clarity_of_expression: max(0.3, state.clarity_of_expression - 0.15),
        assertiveness: max(0.3, state.assertiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_encounter}) do
    # Encounters with conflict can challenge direct communication, requiring increased effort to maintain clarity.
    %__MODULE__{
      state
      | conflict_resolution_ability: max(0.2, state.conflict_resolution_ability - 0.2),
        responsiveness_to_feedback: max(0.4, state.responsiveness_to_feedback - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_dialogue}) do
    # Supportive dialogues can bolster emotional transparency and feedback responsiveness.
    %__MODULE__{
      state
      | emotional_transparency: min(1.0, state.emotional_transparency + 0.1),
        responsiveness_to_feedback: min(1.0, state.responsiveness_to_feedback + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DirectCommunication.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DirectCommunication.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    clarity_of_expression = Map.get(state, :clarity_of_expression, 0.85)
    _assertiveness = Map.get(state, :assertiveness, 0.8)
    responsiveness_to_feedback = Map.get(state, :responsiveness_to_feedback, 0.75)

    """
    Express direct communication by focusing on clarity and responsiveness.

    Specifically:
    - Utilize precise language to express ideas with clarity
    - Ensure feedback is integrated into the dialogue to enhance mutual understanding
    - Maintain an assertive tone without aggression, ensuring your message is clear
    - Respond to interlocutors with attentiveness and respect
    - Balance emotional expression with thoughtful articulation
    """
  end
end
