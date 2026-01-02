defmodule PrismaticTraits.Cognitive.Reflective do
  @moduledoc """
  Reflective trait implementation representing a deep introspective and analytical mindset.

  This trait reflects a tendency toward introspection and self-awareness and influences behaviors such as thoughtful decision-making and a tendency to analyze past experiences for learning.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `introspection` - Introspection (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `empathy_expression` - Empathy expression (0.0 to 1.0)
  - `self_awareness` - Self awareness (0.0 to 1.0)
  - `analytical_thinking` - Analytical thinking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          introspection: float(),
          decision_making: float(),
          empathy_expression: float(),
          self_awareness: float(),
          analytical_thinking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the reflective trait, encouraging openness to new perspectives.
      positive: 1.2,
      # Baseline level where the trait functions normally without external enhancement or suppression.
      neutral: 1.0,
      # Negative interactions may cause hesitation, as the reflective mind dwells on possible missteps.
      negative: 0.8,
      # During conflict, the reflective trait may become overly cautious, focusing on reconciliation.
      conflict: 0.7
    },
    social_environment: %{
      # Supportive environments bolster reflective thinking, promoting deeper insights.
      supportive: 1.3,
      # Competitive settings may deter deep reflection, focusing more on immediate outcomes.
      competitive: 0.9,
      # Isolation can enhance introspection, though it may lack external validation.
      isolated: 1.1,
      # Chaotic environments disrupt reflective processes, causing confusion.
      chaotic: 0.6
    },
    task_nature: %{
      # Tasks requiring analysis are ideal for reflective traits, maximizing potential.
      analytical: 1.4,
      # Creativity is supported, but reflection ensures ideas are well-considered.
      creative: 1.1,
      # Routine tasks may dull the reflective trait, reducing engagement.
      routine: 0.9,
      # Tasks demanding immediate action might hinder detailed reflection.
      immediate: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :reflective,
    # Reflects a strong baseline intensity for introspection and thoughtful analysis
    base_strength: 70,
    description: """
    The Reflective trait embodies a profound preference for introspection and thoughtful analysis. 
    Individuals with this trait often engage in deep self-examination and are driven to understand not only their own experiences but also the broader implications of their actions. 
    This trait influences behaviors such as careful decision-making, a tendency to seek understanding through analysis, and a preference for considering multiple perspectives before reaching conclusions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.OpenMinded,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.CriticalThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Impulsive,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Reactivity,
      PrismaticTraits.Cognitive.FixedMindset
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :introspection,
      :decision_making,
      :empathy_expression,
      :self_awareness,
      :analytical_thinking
    ],
    prompt_instructions: """
    Express reflective by emphasizing depth and complexity in thought and communication.

    Specifically:
    - Use a considerate and thoughtful tone
    - Choose language that conveys depth and insight
    - Frame discussions with a focus on understanding and learning
    - Express emotions with subtlety and nuance
    - Approach interactions with patience and a willingness to explore different viewpoints
    """,
    state: [
      introspection: 0.8,
      decision_making: 0.75,
      empathy_expression: 0.7,
      self_awareness: 0.8,
      analytical_thinking: 0.85
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Reflective{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Reflective.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Reflective)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces the reflective trait by encouraging confidence in introspection and analysis.
    %__MODULE__{
      state
      | introspection: min(1.0, state.introspection + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can cause the reflective trait to become overly cautious, reducing its effectiveness.
    %__MODULE__{
      state
      | introspection: max(0.2, state.introspection - 0.2),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_problem}) do
    # Complex problems stimulate the reflective trait, enhancing analytical thinking and introspection.
    %__MODULE__{
      state
      | analytical_thinking: min(1.0, state.analytical_thinking + 0.15),
        introspection: min(1.0, state.introspection + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :urgent_decision}) do
    # Urgent decisions may pressure the reflective trait, limiting time for thorough analysis and reflection.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.2),
        analytical_thinking: max(0.2, state.analytical_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Reflective.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Reflective.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    introspection = Map.get(state, :introspection, 0.8)
    decision_making = Map.get(state, :decision_making, 0.75)

    """
    Emphasize reflective thinking by exploring depth in concepts and clarity in communication.

    Specifically:
    - Cultivate a tone that reflects deep understanding and insight
    - Choose words that convey careful thought and consideration
    - Maintain a perspective that prioritizes learning and growth
    - Express emotions in a balanced and nuanced manner
    - Engage with others through open-ended questions and active listening
    """
  end
end
