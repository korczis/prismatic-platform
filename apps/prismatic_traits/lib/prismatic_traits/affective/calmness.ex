defmodule PrismaticTraits.Affective.Calmness do
  @moduledoc """
  Calmness trait implementation representing a sense of inner peace and tranquility.

  This trait reflects a tendency toward maintaining composure and influences responses to stress, communication style, and decision-making processes.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance calmness by reinforcing a sense of security and trust.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions slightly reduce calmness, disrupting tranquility.
      negative: 0.8,
      # Conflicts significantly challenge calmness, potentially leading to stress.
      conflict: 0.7
    },
    environment: %{
      # A serene environment boosts calmness by providing a peaceful setting.
      serene: 1.3,
      # A chaotic environment greatly diminishes calmness, inducing stress.
      chaotic: 0.6,
      # Familiar environments slightly enhance calmness through predictability.
      familiar: 1.1,
      # Unfamiliar environments can mildly reduce calmness due to uncertainty.
      unfamiliar: 0.9
    },
    task_difficulty: %{
      # Easy tasks support calmness by reducing cognitive load.
      easy: 1.2,
      # Baseline
      moderate: 1.0,
      # Challenging tasks can decrease calmness by increasing pressure.
      challenging: 0.8,
      # Overwhelming tasks heavily detract from calmness by inducing anxiety.
      overwhelming: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :affective,
    category: :calmness,
    # A balanced level indicating a natural inclination towards calmness
    base_strength: 70,
    description: """
    Calmness embodies a state of mental serenity and emotional steadiness amidst life's challenges.
    It influences decision-making by promoting thoughtful responses over impulsive reactions and enhances communication through measured and clear expression.
    """,
    compatible_traits: [
      PrismaticTraits.Affective.Patience,
      PrismaticTraits.Cognitive.Mindfulness,
      PrismaticTraits.Affective.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Affective.Anxiety,
      PrismaticTraits.Affective.Aggressiveness,
      PrismaticTraits.Cognitive.Impatience
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :emotional_regulation,
      :decision_making,
      :communication_style,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express calmness by maintaining a steady and composed demeanor.

    Specifically:
    - Use a gentle and reassuring tone
    - Choose words that convey clarity and tranquility
    - Maintain a balanced perspective, avoiding extremes
    - Express emotions with subtlety and control
    - Approach interactions with patience and understanding
    """,
    state: [
      stress_management: 0.75,
      emotional_regulation: 0.8,
      decision_making: 0.7,
      communication_style: 0.85,
      conflict_resolution: 0.65
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Affective.Calmness{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Affective.Calmness.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Affective.Calmness)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances calmness by reinforcing confidence and reducing anxiety.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.1),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_situation}) do
    # High-pressure situations challenge calmness by increasing stress and demanding quick responses.
    %__MODULE__{
      state
      | stress_management: max(0.4, state.stress_management - 0.2),
        decision_making: max(0.5, state.decision_making - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflicts can destabilize calmness, requiring more effort in conflict resolution.
    %__MODULE__{
      state
      | conflict_resolution: max(0.3, state.conflict_resolution - 0.2),
        communication_style: max(0.7, state.communication_style - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :meditative_practice}) do
    # Meditative practices significantly enhance calmness by promoting relaxation and mental clarity.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.2),
        stress_management: min(1.0, state.stress_management + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.Calmness.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.Calmness.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    stress_management = Map.get(state, :stress_management, 0.75)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.8)
    _decision_making = Map.get(state, :decision_making, 0.7)
    _communication_style = Map.get(state, :communication_style, 0.85)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.65)

    """
    Guide your calmness with a focus on maintaining equilibrium and inner peace.

    Specifically:
    - Nurture emotional regulation by acknowledging emotions without letting them control your actions
    - Enhance stress management by employing relaxation techniques and focusing on the present moment
    - Approach situations with a calm assurance, allowing clarity and understanding to guide your responses
    - Communicate with a composed and steady voice, radiating confidence and ease
    """
  end
end
