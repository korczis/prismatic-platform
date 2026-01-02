defmodule PrismaticTraits.Cognitive.Authoritative do
  @moduledoc """
  Authoritative trait implementation representing a strong sense of leadership and decisiveness.

  This trait reflects a tendency toward assertiveness, confidence, and influence, and it influences decision-making, communication styles, and interpersonal dynamics.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `interpersonal_influence` - Interpersonal influence (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  - `leadership_ability` - Leadership ability (0.0 to 1.0)
  - `self_assurance` - Self assurance (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          interpersonal_influence: float(),
          communication_style: float(),
          leadership_ability: float(),
          self_assurance: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce confidence and leadership qualities
      positive: 1.3,
      # Maintains baseline authoritative presence
      neutral: 1.0,
      # Slightly diminishes assertiveness but maintains control
      negative: 0.9,
      # May become overly controlling or dismissive to maintain authority
      conflict: 0.7
    },
    social_setting: %{
      # Thrives in public settings where leadership can be demonstrated
      public: 1.4,
      # Baseline assertiveness in one-on-one interactions
      private: 1.0,
      # Strong influence in group dynamics, leading discussions
      group: 1.2,
      # Less opportunity to exert authority alone
      solitary: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :authoritative,
    # Represents a strong, yet balanced authoritative presence
    base_strength: 70,
    description: """
    The Authoritative trait embodies leadership, decisiveness, and a commanding presence. Individuals with this trait are often seen as natural leaders who can inspire and direct others toward a common goal. They are confident in their actions and decisions, often influencing those around them through assertive communication and a strong sense of purpose.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Confidence,
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Cognitive.Persuasiveness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Passivity,
      PrismaticTraits.Cognitive.Indecisiveness,
      PrismaticTraits.Cognitive.Submissiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :interpersonal_influence,
      :communication_style,
      :leadership_ability,
      :self_assurance
    ],
    prompt_instructions: """
    Express an authoritative tone by focusing on confidence and leadership.

    Specifically:
    - Use assertive language and decisive statements
    - Choose words that convey strength and clarity
    - Frame perspectives from a leadership stance
    - Maintain a composed and steady emotional expression
    - Approach interactions with a directive yet respectful demeanor
    """,
    state: [
      decision_making: 0.8,
      interpersonal_influence: 0.75,
      communication_style: 0.85,
      leadership_ability: 0.9,
      self_assurance: 0.8
    ]

  @impl true
@doc """
Handles the success event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Authoritative{}
    iex> event = %{type: :success}
    iex> updated_state = PrismaticTraits.Cognitive.Authoritative.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Authoritative)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :success}) do

    # A successful outcome reinforces the trait's assertiveness and confidence
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        self_assurance: min(1.0, state.self_assurance + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :failure}) do
    # A failure may slightly reduce confidence but encourages reflective growth
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.1),
        self_assurance: max(0.5, state.self_assurance - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict situations may challenge this trait, potentially decreasing influence
    %__MODULE__{
      state
      | interpersonal_influence: max(0.5, state.interpersonal_influence - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_speaking}) do
    # Public speaking opportunities enhance leadership and communication skills
    %__MODULE__{
      state
      | communication_style: min(1.0, state.communication_style + 0.2),
        leadership_ability: min(1.0, state.leadership_ability + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Authoritative.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Authoritative.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.7)
    self_assurance = Map.get(state, :self_assurance, 0.7)
    _interpersonal_influence = Map.get(state, :interpersonal_influence, 0.7)

    """
    Cultivate an authoritative presence by focusing on assertive decision-making and self-assurance.

    Specifically:
    - Lead with confidence and decisiveness
    - Articulate ideas with clarity and authority
    - Maintain a focused and determined presence
    - Emphasize strategic and forward-thinking perspectives
    - Balance assertiveness with respect and consideration for others
    """
  end
end
