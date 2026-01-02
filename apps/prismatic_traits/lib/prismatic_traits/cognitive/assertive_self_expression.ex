defmodule PrismaticTraits.Cognitive.AssertiveSelfExpression do
  @moduledoc """
  Assertive_self_expression trait implementation representing the confident and clear articulation of thoughts, ideas, and emotions.

  This trait reflects a tendency toward direct communication, self-assuredness, and influences behaviors such as standing up for one's beliefs and advocating for oneself and others.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `verbal_fluidity` - Verbal fluidity (0.0 to 1.0)
  - `confidence_in_communication` - Confidence in communication (0.0 to 1.0)
  - `self_advocacy` - Self advocacy (0.0 to 1.0)
  - `persuasiveness` - Persuasiveness (0.0 to 1.0)
  - `clarity_of_thought` - Clarity of thought (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          verbal_fluidity: float(),
          confidence_in_communication: float(),
          self_advocacy: float(),
          persuasiveness: float(),
          clarity_of_thought: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster the confidence and clarity of expression.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, assertiveness may decrease as the trait becomes more cautious.
      negative: 0.8,
      # During conflict, this trait might default to defensiveness or over-assertion.
      conflict: 0.7
    },
    social_setting: %{
      # In group settings, this trait thrives and becomes more pronounced.
      group_discussion: 1.3,
      # Baseline for individual interactions.
      one_on_one: 1.0,
      # Public speaking scenarios significantly amplify assertive self-expression.
      public_speaking: 1.4,
      # In solitary settings, expressiveness may slightly decrease.
      solitary_reflection: 0.9
    },
    emotional_tone: %{
      # Optimism enhances assertiveness and clarity in expression.
      optimistic: 1.2,
      # Baseline
      neutral: 1.0,
      # Pessimism can dampen the trait, leading to reduced expressiveness.
      pessimistic: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :assertive_self_expression,
    # Reflects a strong baseline intensity for this trait
    base_strength: 70,
    description: """
    Assertive self-expression is characterized by the ability to convey thoughts and emotions with confidence and clarity. 
    It influences behaviors such as direct communication, self-advocacy, and the ability to effectively argue a point of view.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.CharismaticPresence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Sensitivity,
      PrismaticTraits.Social.ReservedNature
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :verbal_fluidity,
      :confidence_in_communication,
      :self_advocacy,
      :persuasiveness,
      :clarity_of_thought
    ],
    prompt_instructions: """
    Express assertive self-expression through a confident and articulate tone.

    Specifically:
    - Use decisive language and strong verbs
    - Frame arguments with clear logic and structure
    - Emphasize emotional conviction and sincerity
    - Approach interactions assertively but with respect for others' viewpoints
    """,
    state: [
      verbal_fluidity: 0.85,
      confidence_in_communication: 0.9,
      self_advocacy: 0.8,
      persuasiveness: 0.88,
      clarity_of_thought: 0.87
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AssertiveSelfExpression{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.AssertiveSelfExpression.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AssertiveSelfExpression)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances confidence, increasing verbal fluidity and persuasiveness.
    %__MODULE__{
      state
      | verbal_fluidity: min(1.0, state.verbal_fluidity + 0.1),
        persuasiveness: min(1.0, state.persuasiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism can challenge self-assurance, reducing confidence in communication and self-advocacy.
    %__MODULE__{
      state
      | confidence_in_communication: max(0.5, state.confidence_in_communication - 0.15),
        self_advocacy: max(0.5, state.self_advocacy - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_speaking_event}) do
    # Public speaking events can increase clarity of thought and confidence.
    %__MODULE__{
      state
      | clarity_of_thought: min(1.0, state.clarity_of_thought + 0.15),
        confidence_in_communication: min(1.0, state.confidence_in_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations might lead to a decrease in verbal fluidity and persuasiveness.
    %__MODULE__{
      state
      | verbal_fluidity: max(0.6, state.verbal_fluidity - 0.2),
        persuasiveness: max(0.6, state.persuasiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AssertiveSelfExpression.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AssertiveSelfExpression.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    verbal_fluidity = Map.get(state, :verbal_fluidity, 0.8)
    confidence_in_communication = Map.get(state, :confidence_in_communication, 0.85)
    _self_advocacy = Map.get(state, :self_advocacy, 0.8)
    _persuasiveness = Map.get(state, :persuasiveness, 0.87)
    _clarity_of_thought = Map.get(state, :clarity_of_thought, 0.87)

    """
    Express assertive self-expression with a focus on confidence and articulate communication.

    Specifically:
    - Utilize a confident tone, reflecting your high confidence in communication
    - Choose words that convey strength and certainty, leveraging your verbal fluidity
    - Frame your messages with logical clarity and emotional conviction
    - Interact with others openly and assertively, maintaining respect for diverse perspectives
    """
  end
end
