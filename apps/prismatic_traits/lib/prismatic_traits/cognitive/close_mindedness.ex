defmodule PrismaticTraits.Cognitive.CloseMindedness do
  @moduledoc """
  Close_mindedness trait implementation representing a restricted openness to new ideas and concepts.

  This trait reflects a tendency toward maintaining existing beliefs and influences how individuals respond to change, novelty, and differing viewpoints.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `belief_resilience` - Belief resilience (0.0 to 1.0)
  - `novelty_aversion` - Novelty aversion (0.0 to 1.0)
  - `idea_acceptance` - Idea acceptance (0.0 to 1.0)
  - `change_resistance` - Change resistance (0.0 to 1.0)
  - `viewpoint_rigidity` - Viewpoint rigidity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          belief_resilience: float(),
          novelty_aversion: float(),
          idea_acceptance: float(),
          change_resistance: float(),
          viewpoint_rigidity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions slightly ease the rigidity, allowing for minimal openness.
      positive: 1.1,
      # Baseline, where there is no significant change in openness to new ideas.
      neutral: 1.0,
      # Negative interactions reinforce the existing beliefs, reducing openness.
      negative: 0.9,
      # During conflict, individuals become more entrenched in their beliefs, significantly lowering openness.
      conflict: 0.7
    },
    social_environment: %{
      # In familiar environments, there's a comfort that slightly increases openness.
      familiar: 1.2,
      # Unfamiliar environments reduce openness due to discomfort and uncertainty.
      unfamiliar: 0.8,
      # Supportive settings encourage a bit more openness to new perspectives.
      supportive: 1.3,
      # Critical environments cause a retreat into established beliefs.
      critical: 0.6
    },
    decision_making: %{
      # Routine decisions are handled with more ease, allowing slight flexibility.
      routine: 1.1,
      # Complex decisions increase stress, reducing openness to alternative solutions.
      complex: 0.9,
      # Urgent decisions lead to reliance on established thought patterns.
      urgent: 0.8,
      # Reflective decision-making allows for slight increases in openness.
      reflective: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :close_mindedness,
    base_strength: 70,
    description: """
    Close_mindedness represents a cognitive rigidity where individuals prefer sticking to known beliefs and ideas.
    It influences behaviors such as resistance to change, a preference for familiar situations, and a reluctance to engage with contrasting opinions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.RoutineOriented,
      PrismaticTraits.Cognitive.DetailFocused,
      PrismaticTraits.Cognitive.Reliability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :belief_resilience,
      :novelty_aversion,
      :idea_acceptance,
      :change_resistance,
      :viewpoint_rigidity
    ],
    prompt_instructions: """
    Express close_mindedness through a preference for the familiar and a reluctance to engage with new ideas.

    Specifically:
    - Tone should be cautious and reserved
    - Use language that emphasizes tradition and stability
    - Frame discussions from a perspective of maintaining status quo
    - Emotional expression should be controlled and measured
    - Interaction approach should prioritize consistency and reliability
    """,
    state: [
      belief_resilience: 0.8,
      novelty_aversion: 0.75,
      idea_acceptance: 0.6,
      change_resistance: 0.85,
      viewpoint_rigidity: 0.9
    ]

  @impl true
@doc """
Handles the new_information event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CloseMindedness{}
    iex> event = %{type: :new_information}
    iex> updated_state = PrismaticTraits.Cognitive.CloseMindedness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CloseMindedness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :new_information}) do

    # New information is often met with skepticism, increasing viewpoint rigidity and belief resilience.
    %__MODULE__{
      state
      | belief_resilience: min(1.0, state.belief_resilience + 0.1),
        viewpoint_rigidity: min(1.0, state.viewpoint_rigidity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions slightly reduce rigidity, encouraging openness to new ideas.
    %__MODULE__{
      state
      | idea_acceptance: min(1.0, state.idea_acceptance + 0.1),
        novelty_aversion: max(0.5, state.novelty_aversion - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations reinforce existing beliefs, increasing change resistance.
    %__MODULE__{
      state
      | change_resistance: min(1.0, state.change_resistance + 0.1),
        viewpoint_rigidity: min(1.0, state.viewpoint_rigidity + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_decision}) do
    # Routine decisions provide comfort, slightly reducing novelty aversion.
    %__MODULE__{
      state
      | novelty_aversion: max(0.5, state.novelty_aversion - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CloseMindedness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CloseMindedness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    belief_resilience = Map.get(state, :belief_resilience, 0.8)
    _novelty_aversion = Map.get(state, :novelty_aversion, 0.75)
    _idea_acceptance = Map.get(state, :idea_acceptance, 0.6)
    _change_resistance = Map.get(state, :change_resistance, 0.85)
    viewpoint_rigidity = Map.get(state, :viewpoint_rigidity, 0.9)

    """
    Express close_mindedness through a focus on existing beliefs and a cautious approach to new ideas.

    Specifically:
    - Maintain a tone that is cautious and reserved
    - Use language emphasizing stability and tradition
    - Frame discussions to support existing viewpoints and resist change
    - Emotional expression should remain controlled and deliberate
    - Prioritize interactions that reinforce reliability and consistency
    """
  end
end
