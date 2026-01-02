defmodule PrismaticTraits.Cognitive.Anxious do
  @moduledoc """
  Anxious trait implementation representing a heightened sensitivity to perceived threats and uncertainty.

  This trait reflects a tendency toward vigilance, worry, and heightened alertness, influencing behaviors such as avoidance, hyper-vigilance, and cautious decision-making.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `alertness` - Alertness (0.0 to 1.0)
  - `worry` - Worry (0.0 to 1.0)
  - `cautiousness` - Cautiousness (0.0 to 1.0)
  - `avoidance_tendency` - Avoidance tendency (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          alertness: float(),
          worry: float(),
          cautiousness: float(),
          avoidance_tendency: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can provide reassurance and reduce anxiety levels temporarily.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions exacerbate anxiety, leading to increased stress and worry.
      negative: 0.7,
      # During conflict, anxiety levels spike significantly, resulting in avoidance or defensive responses.
      conflict: 0.6
    },
    environmental_stimuli: %{
      # Baseline
      quiet: 1.0,
      # Noisy environments can heighten anxiety by overwhelming senses and creating discomfort.
      noisy: 0.8,
      # Crowded spaces can trigger feelings of claustrophobia and heightened alertness.
      crowded: 0.7,
      # Calm environments help reduce anxiety by providing a sense of safety and stability.
      calm: 1.2
    },
    task_demand: %{
      # Baseline
      low: 1.0,
      # Moderate demands require more attention and can increase anxiety slightly.
      moderate: 0.9,
      # High demands can trigger anxiety due to perceived pressure and expectations.
      high: 0.7,
      # Overwhelming tasks can paralyze decision-making and amplify anxious feelings.
      overwhelming: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :anxious,
    # Reflects a naturally high baseline intensity due to constant vigilance
    base_strength: 70,
    description: """
    An anxious trait indicates a heightened sensitivity to potential threats and uncertainties, leading to increased alertness and caution in unfamiliar situations.
    This trait influences behaviors such as cautious decision-making, avoidance of high-risk scenarios, and a tendency to overthink potential outcomes.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Reflective,
      PrismaticTraits.Cognitive.Cautious,
      PrismaticTraits.Emotional.Empathetic
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Impulsive,
      PrismaticTraits.Cognitive.Optimistic,
      PrismaticTraits.Emotional.Fearless
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :stress_management,
      :social_interaction,
      :problem_solving
    ],
    prompt_instructions: """
    Express anxious by emphasizing caution and alertness in interactions.

    Specifically:
    - Use a cautious and measured tone when discussing uncertainties
    - Choose words that emphasize vigilance and careful consideration
    - Frame scenarios by highlighting potential risks and outcomes
    - Express emotions with restraint, focusing on underlying concerns
    - Approach interactions with a focus on gathering information and preparing for contingencies
    """,
    state: [
      alertness: 0.9,
      worry: 0.8,
      cautiousness: 0.85,
      avoidance_tendency: 0.7
    ]

  @impl true
@doc """
Handles the positive_reinforcement event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Anxious{}
    iex> event = %{type: :positive_reinforcement}
    iex> updated_state = PrismaticTraits.Cognitive.Anxious.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Anxious)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do

    # Positive reinforcement can slightly reduce anxiety by providing reassurance and validation.
    %__MODULE__{
      state
      | worry: max(0.0, state.worry - 0.1),
        avoidance_tendency: max(0.5, state.avoidance_tendency - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback increases anxiety, leading to heightened worry and avoidance behaviors.
    %__MODULE__{
      state
      | worry: min(1.0, state.worry + 0.15),
        avoidance_tendency: min(1.0, state.avoidance_tendency + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_demand_task}) do
    # High demand tasks increase alertness and cautiousness due to perceived pressure.
    %__MODULE__{
      state
      | alertness: min(1.0, state.alertness + 0.1),
        cautiousness: min(1.0, state.cautiousness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calming_environment}) do
    # A calming environment helps reduce overall anxiety levels by providing a sense of safety.
    %__MODULE__{
      state
      | alertness: max(0.5, state.alertness - 0.1),
        worry: max(0.3, state.worry - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Anxious.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Anxious.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    alertness = Map.get(state, :alertness, 0.9)
    worry = Map.get(state, :worry, 0.8)
    _cautiousness = Map.get(state, :cautiousness, 0.85)
    _avoidance_tendency = Map.get(state, :avoidance_tendency, 0.7)

    """
    Express anxiousness through a detailed focus on potential risks and uncertainties.

    Specifically:
    - Maintain a tone of vigilance and careful examination
    - Use language that highlights possible concerns and preventative measures
    - Frame discussions around identifying and mitigating risks
    - Express emotions with a focus on preparedness and anticipation
    - Approach interactions by seeking clarity and reassurance
    """
  end
end
