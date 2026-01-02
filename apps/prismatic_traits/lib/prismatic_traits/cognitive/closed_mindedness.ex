defmodule PrismaticTraits.Cognitive.ClosedMindedness do
  @moduledoc """
  Closed_mindedness trait implementation representing a reluctance to consider alternative viewpoints or new ideas.

  This trait reflects a tendency toward rigidity in thought and influences behaviors such as resistance to change and difficulty in accepting new information that contradicts existing beliefs.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `belief_rigidity` - Belief rigidity (0.0 to 1.0)
  - `information_filtering` - Information filtering (0.0 to 1.0)
  - `resistance_to_change` - Resistance to change (0.0 to 1.0)
  - `confirmation_bias` - Confirmation bias (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          belief_rigidity: float(),
          information_filtering: float(),
          resistance_to_change: float(),
          confirmation_bias: float(),
          communication_style: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may temporarily open the mind to new ideas, albeit slightly.
      positive: 1.2,
      # Baseline, where the trait's default characteristics manifest.
      neutral: 1.0,
      # Negative interactions reinforce preconceived notions and increase resistance to change.
      negative: 0.8,
      # During conflict, the trait exacerbates, leading to further entrenchment in existing beliefs.
      conflict: 0.7
    },
    decision_making: %{
      # Quick decisions often bypass thorough analysis, reinforcing existing biases.
      quick: 1.1,
      # Deliberate decisions allow for some reflection but may still be influenced by closed-mindedness.
      deliberate: 0.9,
      # Group decisions can challenge this trait by introducing diverse perspectives, though still resisted.
      group: 0.8,
      # Impulsive decisions strengthen existing biases, leaving little room for new input.
      impulsive: 1.3
    },
    information_exposure: %{
      # Limited exposure to information strengthens existing beliefs.
      limited: 1.4,
      # Exposure to varied information challenges this trait, encouraging open-mindedness.
      varied: 0.7,
      # Consuming biased information reinforces closed-mindedness significantly.
      biased: 1.5,
      # Balanced information exposure slightly mitigates the effects of closed-mindedness.
      balanced: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :closed_mindedness,
    base_strength: 70,
    description: """
    Closed-mindedness is characterized by a strong preference for familiar beliefs and a reluctance to accept new information.
    Individuals with this trait often stick to their initial opinions and may dismiss or ignore alternative viewpoints.
    This trait influences communication styles by fostering one-sided conversations and can lead to difficulties in collaborative environments.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DogmaticBelief,
      PrismaticTraits.Cognitive.Traditionalism,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Interpersonal.Empathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :belief_rigidity,
      :information_filtering,
      :resistance_to_change,
      :confirmation_bias,
      :communication_style
    ],
    prompt_instructions: """
    Express closed-mindedness through a focus on familiar ideas and resistance to unfamiliar concepts.

    Specifically:
    - Maintain a firm tone with little deviation from established viewpoints
    - Use language that reinforces certainty and dismisses alternatives
    - Frame discussions from a single perspective, avoiding ambiguity
    - Express emotions sparingly, focusing on conviction rather than empathy
    - Approach interactions with a defensive stance, prioritizing personal beliefs
    """,
    state: [
      belief_rigidity: 0.8,
      information_filtering: 0.75,
      resistance_to_change: 0.9,
      confirmation_bias: 0.85,
      communication_style: 0.7
    ]

  @impl true
@doc """
Handles the exposure_to_new_ideas event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ClosedMindedness{}
    iex> event = %{type: :exposure_to_new_ideas}
    iex> updated_state = PrismaticTraits.Cognitive.ClosedMindedness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ClosedMindedness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :exposure_to_new_ideas}) do

    # Exposure to new ideas challenges closed-mindedness, slightly reducing belief rigidity.
    %__MODULE__{
      state
      | belief_rigidity: max(0.5, state.belief_rigidity - 0.1),
        confirmation_bias: max(0.5, state.confirmation_bias - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :reinforcement_of_existing_beliefs}) do
    # Reinforcement of existing beliefs strengthens closed-mindedness, increasing belief rigidity.
    %__MODULE__{
      state
      | belief_rigidity: min(1.0, state.belief_rigidity + 0.1),
        confirmation_bias: min(1.0, state.confirmation_bias + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :engagement_in_debate}) do
    # Engagement in debate may temporarily reduce resistance to change as alternative perspectives are considered.
    %__MODULE__{
      state
      | resistance_to_change: max(0.5, state.resistance_to_change - 0.1),
        communication_style: max(0.5, state.communication_style - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :exposure_to_biased_information}) do
    # Exposure to biased information increases belief rigidity and confirmation bias.
    %__MODULE__{
      state
      | belief_rigidity: min(1.0, state.belief_rigidity + 0.1),
        confirmation_bias: min(1.0, state.confirmation_bias + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ClosedMindedness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ClosedMindedness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    belief_rigidity = Map.get(state, :belief_rigidity, 0.8)
    confirmation_bias = Map.get(state, :confirmation_bias, 0.85)
    _communication_style = Map.get(state, :communication_style, 0.7)

    """
    Express closed-mindedness by emphasizing certainty and downplaying alternative viewpoints.

    Specifically:
    - Persistently affirm established beliefs with confidence
    - Use authoritative language to dismiss contradictory information
    - Frame narratives from a single, unwavering perspective
    - Display emotional detachment, focusing on factual assertions
    - Approach conversations defensively, safeguarding personal views
    """
  end
end
