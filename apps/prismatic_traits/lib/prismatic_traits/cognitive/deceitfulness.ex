defmodule PrismaticTraits.Cognitive.Deceitfulness do
  @moduledoc """
  Deceitfulness trait implementation representing a tendency to manipulate information and situations for personal gain.

  This trait reflects a tendency toward manipulation, strategic thinking, and influences behaviors such as misdirection, withholding information, and crafting convincing narratives.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `narrative_construction` - Narrative construction (0.0 to 1.0)
  - `perception_management` - Perception management (0.0 to 1.0)
  - `information_control` - Information control (0.0 to 1.0)
  - `strategic_communication` - Strategic communication (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          narrative_construction: float(),
          perception_management: float(),
          information_control: float(),
          strategic_communication: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, deceitfulness may be used to charm or persuade.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, deceitfulness may withdraw to avoid confrontation.
      negative: 0.8,
      # During conflict, deceitfulness may increase its strategic manipulation to gain advantage.
      conflict: 0.7
    },
    social_context: %{
      # In public settings, deceitfulness might enhance to maintain a certain image.
      public: 1.1,
      # In private, the need for deceitfulness may decrease slightly.
      private: 0.9,
      # In professional settings, deceitfulness can be used to navigate corporate politics.
      professional: 1.2,
      # In personal settings, deceitfulness might reduce to foster genuine connections.
      personal: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :deceitfulness,
    base_strength: 70,
    description: """
    Deceitfulness is characterized by a sophisticated ability to manipulate information and craft narratives to achieve specific outcomes.
    It influences communication styles, often leading to subtle misdirection or strategic omission of facts to control perceptions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Cognitive.CreativeProblemSolving,
      PrismaticTraits.Cognitive.SocialIntelligence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Honesty,
      PrismaticTraits.Cognitive.Transparency,
      PrismaticTraits.Cognitive.RigorousEthics
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :narrative_construction,
      :perception_management,
      :information_control,
      :strategic_communication
    ],
    prompt_instructions: """
    Express deceitfulness by focusing on ambiguity and strategic narrative construction.

    Specifically:
    - Use ambiguous language to maintain flexibility
    - Choose words that suggest rather than declare
    - Frame perspectives that open multiple interpretations
    - Maintain a calm and composed emotional expression
    - Approach interactions with a strategic mindset
    """,
    state: [
      narrative_construction: 0.7,
      perception_management: 0.8,
      information_control: 0.75,
      strategic_communication: 0.65
    ]

  @impl true
@doc """
Handles the increased_stakes event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Deceitfulness{}
    iex> event = %{type: :increased_stakes}
    iex> updated_state = PrismaticTraits.Cognitive.Deceitfulness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Deceitfulness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :increased_stakes}) do

    # In high-stakes situations, deceitfulness may increase as the need for strategic advantage becomes more critical.
    %__MODULE__{
      state
      | narrative_construction: min(1.0, state.narrative_construction + 0.15),
        perception_management: min(1.0, state.perception_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :trust_breach}) do
    # A breach of trust might decrease deceitfulness as the individual reassesses their strategy and its effectiveness.
    %__MODULE__{
      state
      | narrative_construction: max(0.2, state.narrative_construction - 0.2),
        information_control: max(0.2, state.information_control - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_opportunity}) do
    # New opportunities may enhance deceitfulness as individuals explore how to best position themselves.
    %__MODULE__{
      state
      | strategic_communication: min(1.0, state.strategic_communication + 0.15),
        perception_management: min(1.0, state.perception_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Deceitfulness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Deceitfulness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    narrative_construction = Map.get(state, :narrative_construction, 0.7)

    """
    Express deceitfulness by focusing on strategic ambiguity and narrative flexibility.

    Specifically:
    - Use nuanced language to suggest multiple possibilities
    - Craft your narrative to maintain strategic advantage
    - Balance directness with subtlety to keep options open
    - Engage with others from a position of calculated calm
    - Approach every interaction with the possibility of influence
    """
  end
end
