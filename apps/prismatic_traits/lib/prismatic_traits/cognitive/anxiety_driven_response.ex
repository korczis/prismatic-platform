defmodule PrismaticTraits.Cognitive.AnxietyDrivenResponse do
  @moduledoc """
  Anxiety_driven_response trait implementation representing a cognitive pattern heavily influenced by anxiety.

  This trait reflects a tendency toward heightened sensitivity to perceived threats and influences the likelihood of stress responses, hyper-vigilance, and avoidance behaviors.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `stress_response` - Stress response (0.0 to 1.0)
  - `vigilance` - Vigilance (0.0 to 1.0)
  - `avoidance` - Avoidance (0.0 to 1.0)
  - `emotional_sensitivity` - Emotional sensitivity (0.0 to 1.0)
  - `decision_caution` - Decision caution (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          stress_response: float(),
          vigilance: float(),
          avoidance: float(),
          emotional_sensitivity: float(),
          decision_caution: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions help mitigate anxiety by providing reassurance and support.
      positive: 1.2,
      # Baseline interactions do not significantly alter anxiety levels.
      neutral: 1.0,
      # Negative interactions can heighten anxiety, leading to increased stress responses.
      negative: 0.8,
      # Conflicts exacerbate anxiety, often resulting in avoidance or defensive behaviors.
      conflict: 0.7
    },
    environmental_stimuli: %{
      # Calm environments help reduce anxiety levels, promoting relaxation and clarity.
      calm: 1.3,
      # Chaotic environments increase anxiety, triggering stress responses.
      chaotic: 0.6,
      # Familiar settings provide comfort, slightly reducing anxiety.
      familiar: 1.1,
      # Unfamiliar environments can provoke anxiety due to uncertainty and unpredictability.
      unfamiliar: 0.75
    },
    task_difficulty: %{
      # Easy tasks can reduce anxiety by boosting confidence and assurance.
      easy: 1.1,
      # Moderate tasks are neutral, with no significant impact on anxiety.
      moderate: 1.0,
      # Challenging tasks may increase anxiety due to perceived risk of failure.
      challenging: 0.9,
      # Overwhelming tasks significantly heighten anxiety, often leading to avoidance.
      overwhelming: 0.65
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :anxiety_driven_response,
    # Reflects a higher-than-average baseline intensity for anxiety-driven responses
    base_strength: 72,
    description: """
    This trait is characterized by a pronounced sensitivity to stressors and a tendency to react defensively under pressure. It influences behaviors such as avoidance, hyper-vigilance, and cautious decision-making. Individuals with this trait may exhibit heightened worry and a proclivity for anticipating worst-case scenarios.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.EmpatheticUnderstanding,
      PrismaticTraits.Cognitive.CautiousDecisionMaking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.OptimisticOutlook,
      PrismaticTraits.Cognitive.ResilientAdaptation,
      PrismaticTraits.Cognitive.RiskTaking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_response,
      :decision_making,
      :problem_solving,
      :emotional_regulation,
      :social_interaction
    ],
    prompt_instructions: """
    When expressing the anxiety_driven_response trait, focus on the nuances of emotional sensitivity and cautious interaction.

    Specifically:
    - Use a tone that reflects underlying tension and vigilance.
    - Select words that convey caution, concern, and a focus on potential risks.
    - Frame perspectives with a focus on anticipating and mitigating potential problems.
    - Express emotions with a degree of restraint, emphasizing underlying concerns.
    - Approach interactions with a careful, measured manner, prioritizing safety and security.
    """,
    state: [
      stress_response: 0.8,
      vigilance: 0.75,
      avoidance: 0.7,
      emotional_sensitivity: 0.85,
      decision_caution: 0.9
    ]

  @impl true
@doc """
Handles the positive_reinforcement event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AnxietyDrivenResponse{}
    iex> event = %{type: :positive_reinforcement}
    iex> updated_state = PrismaticTraits.Cognitive.AnxietyDrivenResponse.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnxietyDrivenResponse)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do

    # Positive reinforcement can reduce anxiety by building confidence and reassurance.
    %__MODULE__{
      state
      | stress_response: max(0.0, state.stress_response - 0.2),
        emotional_sensitivity: max(0.0, state.emotional_sensitivity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations tend to increase anxiety, heightening stress response and vigilance.
    %__MODULE__{
      state
      | stress_response: min(1.0, state.stress_response + 0.25),
        vigilance: min(1.0, state.vigilance + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unfamiliar_environment}) do
    # Being in an unfamiliar environment can increase anxiety due to unpredictability.
    %__MODULE__{
      state
      | avoidance: min(1.0, state.avoidance + 0.2),
        decision_caution: min(1.0, state.decision_caution + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions can alleviate anxiety by providing emotional comfort and security.
    %__MODULE__{
      state
      | stress_response: max(0.0, state.stress_response - 0.15),
        emotional_sensitivity: max(0.0, state.emotional_sensitivity - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AnxietyDrivenResponse.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AnxietyDrivenResponse.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    stress_response = Map.get(state, :stress_response, 0.8)
    decision_caution = Map.get(state, :decision_caution, 0.9)

    """
    Express anxiety_driven_response by focusing on emotional sensitivity and cautiousness in decision-making.

    Specifically:
    - Use a tone that reflects concern and meticulous consideration.
    - Choose words that highlight potential risks and the need for careful planning.
    - Frame perspectives by emphasizing the importance of safety and preemptive measures.
    - Express emotions with a focus on underlying worries and careful deliberation.
    - Approach interactions with a calm yet alert demeanor, prioritizing thoughtful engagement.
    """
  end
end
