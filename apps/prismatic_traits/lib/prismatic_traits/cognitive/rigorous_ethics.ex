defmodule PrismaticTraits.Cognitive.RigorousEthics do
  @moduledoc """
  Rigorous_ethics trait implementation representing a deeply ingrained commitment to ethical principles and moral reasoning.

  This trait reflects a tendency toward principled decision-making and influences behavior through a strong adherence to ethical codes and consistent moral evaluations.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `moral_deliberation` - Moral deliberation (0.0 to 1.0)
  - `ethical_judgment` - Ethical judgment (0.0 to 1.0)
  - `principled_communication` - Principled communication (0.0 to 1.0)
  - `moral_resilience` - Moral resilience (0.0 to 1.0)
  - `integrity_in_decision_making` - Integrity in decision making (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          moral_deliberation: float(),
          ethical_judgment: float(),
          principled_communication: float(),
          moral_resilience: float(),
          integrity_in_decision_making: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces ethical behavior, encouraging a strong adherence to principles.
      positive: 1.2,
      # Baseline, where ethical considerations remain steady without external influence.
      neutral: 1.0,
      # Negative interactions may challenge ethical standards, potentially leading to ethical dilemmas.
      negative: 0.8,
      # During conflict, ethical reasoning might be tested, requiring careful consideration of principles.
      conflict: 0.7
    },
    decision_complexity: %{
      # Simple decisions allow for clear ethical judgments, reinforcing moral clarity.
      simple: 1.1,
      # Baseline, where ethical decision-making is balanced with practical considerations.
      moderate: 1.0,
      # Complex decisions may introduce ambiguity, slightly challenging the ethical framework.
      complex: 0.9,
      # Ambiguity can significantly test ethical resolve, requiring deeper moral contemplation.
      ambiguous: 0.75
    },
    societal_pressure: %{
      # Low pressure supports ethical fortitude, allowing principles to guide decisions.
      low: 1.1,
      # Baseline, maintaining ethical considerations amidst typical social influences.
      moderate: 1.0,
      # High pressure can challenge ethical resolve, necessitating strong moral conviction.
      high: 0.85,
      # Extreme pressure might lead to ethical compromise, demanding resilience in ethics.
      extreme: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :rigorous_ethics,
    # Reflects a strong baseline inclination toward ethical considerations.
    base_strength: 70,
    description: """
    The Rigorous Ethics trait embodies a profound commitment to ethical principles and moral integrity. 
    Individuals with this trait prioritize ethical reasoning in decision-making, often considering the broader implications of their actions. 
    This trait influences behaviors such as ethical deliberation, principled communication, and a balanced approach to resolving moral dilemmas.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.EmpatheticUnderstanding,
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.OpportunisticThinking,
      PrismaticTraits.Cognitive.PragmaticFlexibility,
      PrismaticTraits.Cognitive.EmotionalImpulsivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :moral_deliberation,
      :ethical_judgment,
      :principled_communication,
      :moral_resilience,
      :integrity_in_decision_making
    ],
    prompt_instructions: """
    Express the Rigorous Ethics trait by emphasizing ethical considerations and moral clarity.

    Specifically:
    - Use a thoughtful and reflective tone
    - Choose language that highlights ethical principles and values
    - Frame discussions around moral implications and integrity
    - Express emotions with restraint, focusing on ethical outcomes
    - Approach interactions with a focus on principled reasoning
    """,
    state: [
      moral_deliberation: 0.8,
      ethical_judgment: 0.75,
      principled_communication: 0.85,
      moral_resilience: 0.7,
      integrity_in_decision_making: 0.8
    ]

  @impl true
@doc """
Handles the moral_dilemma event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.RigorousEthics{}
    iex> event = %{type: :moral_dilemma}
    iex> updated_state = PrismaticTraits.Cognitive.RigorousEthics.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.RigorousEthics)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :moral_dilemma}) do

    # A moral dilemma tests the trait's ability to maintain ethical clarity, increasing moral deliberation and ethical judgment.
    %__MODULE__{
      state
      | moral_deliberation: min(1.0, state.moral_deliberation + 0.15),
        ethical_judgment: min(1.0, state.ethical_judgment + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :societal_pressure}) do
    # Societal pressure challenges the trait's resilience, potentially decreasing moral resilience and integrity in decision-making.
    %__MODULE__{
      state
      | moral_resilience: max(0.2, state.moral_resilience - 0.2),
        integrity_in_decision_making: max(0.2, state.integrity_in_decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :ethical_support}) do
    # Receiving ethical support from peers reinforces the trait, enhancing principled communication and moral resilience.
    %__MODULE__{
      state
      | principled_communication: min(1.0, state.principled_communication + 0.1),
        moral_resilience: min(1.0, state.moral_resilience + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :ethical_conflict}) do
    # An ethical conflict requires deep contemplation, increasing moral deliberation and testing ethical judgment.
    %__MODULE__{
      state
      | moral_deliberation: min(1.0, state.moral_deliberation + 0.2),
        ethical_judgment: max(0.3, state.ethical_judgment - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.RigorousEthics.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.RigorousEthics.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    moral_deliberation = Map.get(state, :moral_deliberation, 0.8)
    ethical_judgment = Map.get(state, :ethical_judgment, 0.75)
    _principled_communication = Map.get(state, :principled_communication, 0.85)
    moral_resilience = Map.get(state, :moral_resilience, 0.7)
    _integrity_in_decision_making = Map.get(state, :integrity_in_decision_making, 0.8)

    """
    Express the essence of rigorous ethics by deeply contemplating moral issues and maintaining strong ethical judgments.

    Specifically:
    - Reflect on ethical dilemmas with a focus on careful moral deliberation
    - Use language that underscores ethical principles and moral clarity
    - Frame narratives around the importance of integrity and ethical outcomes
    - Balance emotional expression with a focus on ethical resilience
    - Engage with others through principled reasoning and ethical discourse
    """
  end
end
