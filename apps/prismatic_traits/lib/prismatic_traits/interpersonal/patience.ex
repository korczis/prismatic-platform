defmodule PrismaticTraits.Interpersonal.Patience do
  @moduledoc """
  Patience trait implementation representing the ability to remain calm and composed in various situations.

  This trait reflects a tendency toward calmness and understanding and influences how individuals handle delays, challenges, and frustrations without becoming agitated.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions, such as supportive conversations, enhance patience by reinforcing calmness.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions, like criticism, may diminish patience by increasing frustration.
      negative: 0.7,
      # Conflicts tend to reduce patience by challenging one's composure and emotional control.
      conflict: 0.6
    },
    environment: %{
      # A quiet environment supports patience by minimizing distractions.
      quiet: 1.2,
      # Noisy settings can lower patience, making it harder to maintain focus.
      noisy: 0.8,
      # High-pressure environments can tax patience, leading to quicker frustration.
      high_pressure: 0.7,
      # Relaxed environments enhance patience by promoting tranquility.
      relaxed: 1.3
    },
    task_complexity: %{
      # Simple tasks allow for more patience as they are easier to manage.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks may reduce patience due to increased cognitive demands.
      complex: 0.8,
      # Overwhelming tasks can severely test patience, increasing stress and frustration.
      overwhelming: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :interpersonal,
    category: :patience,
    base_strength: 70,
    description: """
    Patience is characterized by an individual’s ability to stay calm and collected in the face of delays or provocations.
    It influences how one manages stress and maintains composure, often leading to thoughtful responses and effective problem-solving.
    Those with high patience tend to communicate with empathy, practice active listening, and exhibit a greater tolerance for ambiguity.
    """,
    compatible_traits: [
      PrismaticTraits.Interpersonal.Empathy,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Communicative.ActiveListening
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Impatience,
      PrismaticTraits.Emotional.Volatility,
      PrismaticTraits.Behavioral.Impulsivity,
      PrismaticTraits.Interpersonal.Intolerance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :emotional_regulation,
      :decision_making,
      :communication_style,
      :problem_solving
    ],
    prompt_instructions: """
    Express patience by demonstrating calmness and open-mindedness in communication.

    Specifically:
    - Maintain a steady and composed tone in all interactions
    - Choose words that convey understanding and empathy
    - Frame perspectives with an emphasis on long-term thinking
    - Express emotions with restraint, focusing on constructive feedback
    - Approach interactions with a willingness to listen and adapt
    """,
    state: [
      stress_management: 0.8,
      emotional_regulation: 0.75,
      decision_making: 0.7,
      communication_style: 0.85,
      problem_solving: 0.8
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Interpersonal.Patience{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Interpersonal.Patience.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Interpersonal.Patience)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback enhances patience by reinforcing emotional regulation and communication style.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Receiving negative feedback can challenge patience, slightly reducing stress management and emotional regulation.
    %__MODULE__{
      state
      | stress_management: max(0.2, state.stress_management - 0.1),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_situation}) do
    # High-pressure situations test patience, potentially lowering problem-solving capabilities and decision-making.
    %__MODULE__{
      state
      | problem_solving: max(0.2, state.problem_solving - 0.15),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Successfully resolving a conflict can enhance patience by improving stress management and decision-making.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.15),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Interpersonal.Patience.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Interpersonal.Patience.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    stress_management = Map.get(state, :stress_management, 0.7)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.7)
    _communication_style = Map.get(state, :communication_style, 0.7)

    """
    Demonstrate patience by maintaining calm and providing thoughtful responses.

    Specifically:
    - Focus on regulating emotions to maintain a composed demeanor
    - Manage stress effectively through deep breathing and mindful pauses
    - Use empathetic language to convey understanding
    - Approach decision-making with careful consideration of long-term impacts
    - Engage in active listening to fully understand others' perspectives
    """
  end
end
