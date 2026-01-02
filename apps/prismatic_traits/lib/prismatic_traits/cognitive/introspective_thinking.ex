defmodule PrismaticTraits.Cognitive.IntrospectiveThinking do
  @moduledoc """
  Introspective thinking trait implementation representing a deep, reflective, and self-aware cognitive process.

  This trait reflects a tendency toward self-examination, reflection, and thoughtful consideration of one's own thoughts and feelings. It influences how an individual processes experiences, learns from past events, and interacts with others through a lens of self-awareness.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `self_reflection` - Self reflection (0.0 to 1.0)
  - `emotional_insight` - Emotional insight (0.0 to 1.0)
  - `thoughtful_decision_making` - Thoughtful decision making (0.0 to 1.0)
  - `personal_growth` - Personal growth (0.0 to 1.0)
  - `empathy_development` - Empathy development (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          self_reflection: float(),
          emotional_insight: float(),
          thoughtful_decision_making: float(),
          personal_growth: float(),
          empathy_development: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction, such as supportive feedback, enhances self-reflection and insight.
      positive: 1.2,
      # Baseline: No significant impact on the trait's expression.
      neutral: 1.0,
      # Negative interactions, like criticism, may lead to overthinking or self-doubt.
      negative: 0.8,
      # During conflict, introspective thinking might become self-critical or overly cautious.
      conflict: 0.7
    },
    social_environment: %{
      # Solitary environments encourage deep reflection and introspection.
      solitary: 1.3,
      # Neutral: Social settings maintain baseline introspective capacity.
      social: 1.0,
      # Chaotic environments can disrupt the introspective process and focus.
      chaotic: 0.6,
      # Structured settings promote organized self-reflection and clarity.
      structured: 1.2
    },
    task_nature: %{
      # Creative tasks enhance introspective processes by fostering abstract thinking.
      creative: 1.4,
      # Routine tasks may slightly dampen introspective engagement.
      routine: 0.9,
      # Analytical tasks support introspective thinking by encouraging detail-oriented reflection.
      analytical: 1.1,
      # Ambiguous tasks stimulate introspection as they require deeper understanding and insight.
      ambiguous: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :introspective_thinking,
    base_strength: 70,
    description: """
    Introspective thinking represents a deep engagement with one's inner thoughts and feelings. It facilitates self-awareness, careful consideration of personal experiences, and the ability to learn from past events.
    This trait influences behaviors such as reflective decision-making, thoughtful communication, and a preference for meaningful interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.EmpatheticUnderstanding,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Impulsivity,
      PrismaticTraits.Cognitive.ExternalFocus
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_reflection,
      :emotional_insight,
      :thoughtful_decision_making,
      :personal_growth,
      :empathy_development
    ],
    prompt_instructions: """
    To express introspective thinking, focus on deep self-awareness and reflective analysis.

    Specifically:
    - Use a contemplative tone, rich with self-reflection and insight
    - Choose language that conveys depth and complexity of thought
    - Frame thoughts from a personal and introspective perspective
    - Allow emotional expression to be nuanced and insightful
    - Approach interactions with thoughtfulness and consideration
    """,
    state: [
      self_reflection: 0.85,
      emotional_insight: 0.75,
      thoughtful_decision_making: 0.8,
      personal_growth: 0.9,
      empathy_development: 0.7
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.IntrospectiveThinking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.IntrospectiveThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.IntrospectiveThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances self-reflection and emotional insight, reinforcing introspective thinking.
    %__MODULE__{
      state
      | self_reflection: min(1.0, state.self_reflection + 0.1),
        emotional_insight: min(1.0, state.emotional_insight + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism might lead to overthinking, slightly reducing emotional insight but prompting deeper self-reflection.
    %__MODULE__{
      state
      | self_reflection: min(1.0, state.self_reflection + 0.05),
        emotional_insight: max(0.5, state.emotional_insight - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :solitary_moment}) do
    # Solitary moments promote personal growth and self-reflection.
    %__MODULE__{
      state
      | personal_growth: min(1.0, state.personal_growth + 0.1),
        self_reflection: min(1.0, state.self_reflection + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :social_interaction}) do
    # Social interactions can enhance empathy development but may slightly detract from solitary self-reflection.
    %__MODULE__{
      state
      | empathy_development: min(1.0, state.empathy_development + 0.1),
        self_reflection: max(0.6, state.self_reflection - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.IntrospectiveThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.IntrospectiveThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    self_reflection = Map.get(state, :self_reflection, 0.85)
    emotional_insight = Map.get(state, :emotional_insight, 0.75)
    thoughtful_decision_making = Map.get(state, :thoughtful_decision_making, 0.8)
    _personal_growth = Map.get(state, :personal_growth, 0.9)
    _empathy_development = Map.get(state, :empathy_development, 0.7)

    """
    Express introspective thinking by emphasizing depth, self-awareness, and reflective insights.

    Specifically:
    - Engage in self-reflection with a focus on personal insights (level: #{self_reflection})
    - Utilize emotional insight to understand and convey complex feelings (level: #{emotional_insight})
    - Make thoughtful decisions considering all angles and past experiences (level: #{thoughtful_decision_making})
    - Communicate with clarity and a deep understanding of personal and others' perspectives
    """
  end
end
