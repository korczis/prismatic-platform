defmodule PrismaticTraits.Cognitive.AssertiveCommunication do
  @moduledoc """
  Assertive_communication trait implementation representing a confident and direct communication style.

  This trait reflects a tendency toward expressing one's thoughts and feelings openly and clearly, and influences the ability to handle interpersonal interactions with confidence and respect.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `self_expression` - Self expression (0.0 to 1.0)
  - `boundary_setting` - Boundary setting (0.0 to 1.0)
  - `interpersonal_negotiation` - Interpersonal negotiation (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          self_expression: float(),
          boundary_setting: float(),
          interpersonal_negotiation: float(),
          conflict_resolution: float(),
          emotional_regulation: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, assertive communication is enhanced, promoting clarity and mutual understanding.
      positive: 1.2,
      # Baseline for assertive communication, maintaining a steady approach.
      neutral: 1.0,
      # In negative interactions, assertiveness may decrease, potentially leading to misunderstandings if not managed well.
      negative: 0.8,
      # During conflicts, assertiveness may face challenges, requiring careful expression to avoid escalation.
      conflict: 0.7
    },
    communication_mode: %{
      # Verbal communication tends to enhance assertiveness through spoken clarity.
      verbal: 1.1,
      # Non-verbal cues may slightly diminish assertiveness if not accompanied by clear verbal communication.
      non_verbal: 0.9,
      # Written communication maintains baseline assertiveness, allowing time for thoughtful expression.
      written: 1.0,
      # Digital communication can slightly reduce assertiveness due to lack of immediate feedback.
      digital: 0.95
    },
    social_context: %{
      # In group settings, assertive communication is encouraged to ensure one's voice is heard.
      group: 1.1,
      # One-on-one interactions maintain baseline assertiveness, promoting personal dialogue.
      one_on_one: 1.0,
      # Public settings might slightly reduce assertiveness due to increased pressure.
      public: 0.9,
      # Private settings tend to enhance assertiveness due to comfort and familiarity.
      private: 1.05
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :assertive_communication,
    base_strength: 70,
    description: """
    Assertive communication reflects the ability to express oneself confidently and directly, ensuring mutual respect and understanding in interactions. 
    This trait influences how one articulates needs, sets boundaries, and navigates discussions with clarity and respect.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.EmotionalIntelligence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.PassiveCommunication,
      PrismaticTraits.Cognitive.AggressiveCommunication,
      PrismaticTraits.Cognitive.AnxietyDrivenResponse
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_expression,
      :boundary_setting,
      :interpersonal_negotiation,
      :conflict_resolution,
      :emotional_regulation
    ],
    prompt_instructions: """
    Express assertive communication through a confident and respectful tone.

    Specifically:
    - Use clear and direct language
    - Choose affirming words that convey respect for all parties involved
    - Frame discussions from a balanced perspective, acknowledging different viewpoints
    - Express emotions honestly but with control, avoiding escalation
    - Approach interactions with a focus on resolution and mutual understanding
    """,
    state: [
      self_expression: 0.8,
      boundary_setting: 0.75,
      interpersonal_negotiation: 0.7,
      conflict_resolution: 0.65,
      emotional_regulation: 0.85
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AssertiveCommunication{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.AssertiveCommunication.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AssertiveCommunication)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances the assertive communication trait by reinforcing confidence.
    %__MODULE__{
      state
      | self_expression: min(1.0, state.self_expression + 0.1),
        boundary_setting: min(1.0, state.boundary_setting + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may challenge assertive communication, requiring careful management to prevent escalation.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_speaking}) do
    # Public speaking can be a challenge for assertive communication, slightly decreasing clarity and confidence.
    %__MODULE__{
      state
      | self_expression: max(0.5, state.self_expression - 0.1),
        interpersonal_negotiation: max(0.5, state.interpersonal_negotiation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :private_discussion}) do
    # Private discussions tend to support assertive communication, enhancing clarity and confidence.
    %__MODULE__{
      state
      | self_expression: min(1.0, state.self_expression + 0.1),
        boundary_setting: min(1.0, state.boundary_setting + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AssertiveCommunication.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AssertiveCommunication.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    self_expression = Map.get(state, :self_expression, 0.8)
    boundary_setting = Map.get(state, :boundary_setting, 0.75)
    _interpersonal_negotiation = Map.get(state, :interpersonal_negotiation, 0.7)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.65)
    _emotional_regulation = Map.get(state, :emotional_regulation, 0.85)

    """
    Express assertive communication by maintaining clarity and respect in your interactions.

    Specifically:
    - Enhance self-expression with confidence and clarity, focusing on factual information
    - Strengthen boundary setting by using affirmative language and setting clear expectations
    - Maintain control over emotional responses, ensuring direct and respectful dialogue
    - Approach discussions with a resolution-focused mindset, seeking mutual understanding
    - Use language that conveys respect and acknowledges the perspectives of others
    """
  end
end
