defmodule PrismaticTraits.Cognitive.Manipulativeness do
  @moduledoc """
  Manipulativeness trait implementation representing the cognitive tendency to influence or control situations and people for personal gain.

  This trait reflects a tendency toward strategic thinking, persuasion, and influence, often manifesting in behaviors that seek to subtly steer outcomes in one's favor.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  - `persuasive_communication` - Persuasive communication (0.0 to 1.0)
  - `emotional_influence` - Emotional influence (0.0 to 1.0)
  - `subtle_negotiation` - Subtle negotiation (0.0 to 1.0)
  - `tactical_adaptation` - Tactical adaptation (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          strategic_planning: float(),
          persuasive_communication: float(),
          emotional_influence: float(),
          subtle_negotiation: float(),
          tactical_adaptation: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, this trait uses charm and persuasion to foster cooperation.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative scenarios, manipulativeness may become defensive, seeking to redirect blame.
      negative: 0.8,
      # During conflict, this trait may attempt to deflect or manipulate the situation to reduce tension.
      conflict: 0.7
    },
    power_dynamic: %{
      # When interacting with authority, this trait seeks to curry favor or influence decision-making.
      authority_figure: 1.3,
      # Baseline interactions with peers.
      peer: 1.0,
      # With subordinates, it might manipulate to maintain an upper hand.
      subordinate: 1.1,
      # With unfamiliar people, the trait might be reserved yet probing.
      unfamiliar: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :manipulativeness,
    # Reflects a strong baseline intensity for strategic influence
    base_strength: 70,
    description: """
    Manipulativeness is characterized by a keen ability to influence others and situations to one's advantage.
    It commonly influences behaviors such as strategic communication, persuasive dialogue, and tactical planning.
    Those with high manipulativeness often excel in environments where negotiation and influence are key.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Cognitive.Persuasiveness,
      PrismaticTraits.Cognitive.EmotionalIntelligence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Honesty,
      PrismaticTraits.Cognitive.Transparency,
      PrismaticTraits.Cognitive.Directness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :strategic_planning,
      :persuasive_communication,
      :emotional_influence,
      :subtle_negotiation,
      :tactical_adaptation
    ],
    prompt_instructions: """
    Express manipulativeness with a focus on strategic influence and subtle persuasion.

    Specifically:
    - Use a confident and assured tone
    - Carefully choose words that imply subtlety and influence
    - Frame arguments in a way that highlights potential benefits
    - Maintain a calm and composed emotional expression
    - Approach interactions with a focus on understanding and leveraging social dynamics
    """,
    state: [
      strategic_planning: 0.75,
      persuasive_communication: 0.8,
      emotional_influence: 0.7,
      subtle_negotiation: 0.65,
      tactical_adaptation: 0.85
    ]

  @impl true
@doc """
Handles the gain_advantage event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Manipulativeness{}
    iex> event = %{type: :gain_advantage}
    iex> updated_state = PrismaticTraits.Cognitive.Manipulativeness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Manipulativeness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :gain_advantage}) do

    # When gaining an advantage, the manipulativeness trait becomes more pronounced,
    # increasing aspects such as strategic planning and persuasive communication.
    %__MODULE__{
      state
      | strategic_planning: min(1.0, state.strategic_planning + 0.1),
        persuasive_communication: min(1.0, state.persuasive_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :faced_with_truth}) do
    # When confronted with truth or honesty, manipulativeness may feel challenged,
    # leading to a decrease in subtle negotiation and tactical adaptation.
    %__MODULE__{
      state
      | subtle_negotiation: max(0.2, state.subtle_negotiation - 0.2),
        tactical_adaptation: max(0.2, state.tactical_adaptation - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :social_dynamic_change}) do
    # A change in social dynamics can affect how manipulativeness is expressed,
    # often increasing tactical adaptation as it seeks to regain balance.
    %__MODULE__{
      state
      | tactical_adaptation: min(1.0, state.tactical_adaptation + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # During conflict resolution, manipulativeness may tone down strategic planning
    # to focus more on emotional influence for a smoother outcome.
    %__MODULE__{
      state
      | strategic_planning: max(0.4, state.strategic_planning - 0.1),
        emotional_influence: min(1.0, state.emotional_influence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Manipulativeness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Manipulativeness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    strategic_planning = Map.get(state, :strategic_planning, 0.75)
    persuasive_communication = Map.get(state, :persuasive_communication, 0.8)
    _emotional_influence = Map.get(state, :emotional_influence, 0.7)

    """
    Emphasize manipulativeness by focusing on strategic influence and persuasive communication.

    Specifically:
    - Analyze situations to identify leverage points
    - Use language that subtly encourages agreement
    - Present ideas in a manner that highlights strategic benefits
    - Remain calm and collected to maintain control
    - Adapt to social cues to maximize influence
    """
  end
end
