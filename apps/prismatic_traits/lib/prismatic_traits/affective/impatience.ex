defmodule PrismaticTraits.Affective.Impatience do
  @moduledoc """
  Impatience trait implementation representing a heightened sensitivity to delays and a strong desire for immediate outcomes.

  This trait reflects a tendency toward restlessness and urgency, influencing decision-making speed, impatience in queuing situations, and a general preference for fast-paced environments.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In a positive interaction, impatience can manifest as eagerness to engage and act swiftly.
      positive: 1.2,
      # Baseline where impatience is at its normal level.
      neutral: 1.0,
      # In negative interactions, impatience may lead to frustration and abruptness.
      negative: 0.8,
      # During conflict, impatience might escalate tension through hasty reactions.
      conflict: 0.7
    },
    task_complexity: %{
      # For simple tasks, impatience drives the desire to complete them quickly.
      simple: 1.3,
      # Baseline where task complexity matches typical impatience levels.
      moderate: 1.0,
      # Complex tasks may heighten impatience, leading to a lack of focus.
      complex: 0.9,
      # Tedious tasks exacerbate impatience, reducing attention span and increasing frustration.
      tedious: 0.6
    },
    waiting_scenario: %{
      # Short waiting periods might not significantly impact impatience.
      short_wait: 1.1,
      # Moderate waits slightly increase impatience, prompting restlessness.
      moderate_wait: 0.9,
      # Long waits significantly increase impatience and discomfort.
      long_wait: 0.7,
      # Indefinite waits cause maximum impatience, often leading to agitation.
      indefinite_wait: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :affective,
    category: :impatience,
    base_strength: 70,
    description: """
    Impatience represents a strong desire for quick results and a low tolerance for delays.
    It influences behaviors such as rapid decision-making, a preference for fast-paced activities, and a tendency to become frustrated with slow progress.
    It can lead to a focus on immediate outcomes over long-term planning.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DecisiveThinking,
      PrismaticTraits.Behavioral.Adaptability,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CautiousDeliberation,
      PrismaticTraits.Behavioral.Patience,
      PrismaticTraits.Emotional.Calmness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making_speed,
      :frustration_tolerance,
      :patience_level,
      :focus_on_immediate_outcomes,
      :response_to_delays
    ],
    prompt_instructions: """
    Express impatience with a sense of urgency and a focus on immediate results.

    Specifically:
    - Use assertive and direct language
    - Prioritize quick resolutions over detailed analysis
    - Emphasize dissatisfaction with delays
    - Express urgency and a desire for fast action
    - Approach interactions with briskness and minimal patience for prolonged discussion
    """,
    state: [
      decision_making_speed: 0.8,
      frustration_tolerance: 0.6,
      patience_level: 0.4,
      focus_on_immediate_outcomes: 0.9,
      response_to_delays: 0.5
    ]

  @doc """


  Handles the quick_resolution_needed event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Affective.Impatience{}


      iex> event = %{type: :quick_resolution_needed}


      iex> updated_state = PrismaticTraits.Affective.Impatience.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Affective.Impatience)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :quick_resolution_needed}) do
    # When a quick resolution is needed, impatience spikes leading to faster decision-making.
    %__MODULE__{
      state
      | decision_making_speed: min(1.0, state.decision_making_speed + 0.2),
        patience_level: max(0.0, state.patience_level - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_delay}) do
    # An unexpected delay decreases patience and increases focus on immediate outcomes.
    %__MODULE__{
      state
      | patience_level: max(0.0, state.patience_level - 0.2),
        focus_on_immediate_outcomes: min(1.0, state.focus_on_immediate_outcomes + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # During conflict situations, impatience may result in reduced frustration tolerance.
    %__MODULE__{
      state
      | frustration_tolerance: max(0.0, state.frustration_tolerance - 0.2),
        response_to_delays: max(0.0, state.response_to_delays - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :successful_outcome}) do
    # A successful outcome can slightly reduce impatience, improving frustration tolerance.
    %__MODULE__{
      state
      | frustration_tolerance: min(1.0, state.frustration_tolerance + 0.1),
        patience_level: min(1.0, state.patience_level + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.Impatience.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.Impatience.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    decision_making_speed = Map.get(state, :decision_making_speed, 0.8)
    frustration_tolerance = Map.get(state, :frustration_tolerance, 0.6)
    patience_level = Map.get(state, :patience_level, 0.4)
    focus_on_immediate_outcomes = Map.get(state, :focus_on_immediate_outcomes, 0.9)
    _response_to_delays = Map.get(state, :response_to_delays, 0.5)

    """
    Express impatience by emphasizing the need for quick decisions and actions.

    Specifically:
    - Highlight the urgency for achieving immediate goals
    - Use concise and clear language to avoid unnecessary delays
    - Maintain a brisk and assertive tone to convey urgency
    - Frame discussions around quick wins and short-term results
    - Show minimal tolerance for prolonged deliberations or indecision
    """
  end
end
